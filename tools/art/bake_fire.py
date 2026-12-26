"""옆으로 끝없이 이어지는 불의 띠를 물리로 굽는다 (그림 생성 없이 계산만): python tools/art/bake_fire.py [wall|column|breath|ribbon] [--look <폴더>]

뜨거운 공기가 떠오르고 소용돌이치며 식는 것을 풀어 장마다 열의 세기만 남긴다. 색과 빛은 셰이더(radiance_flame.gdshader)가, 자리는 radiance_blaze.gd 가 준다.
띠의 왼쪽 끝과 오른쪽 끝, 마지막 장과 첫 장이 이어지므로 고리에 감아도 이음매가 없다. 화면에 놓이는 크기 그대로 굽는다: 큰 불을 줄이면 구겨진 종이가 되고, 작은 불을 늘리면 녹은 사탕이 된다.
불답게 보이는 까닭은 셋이다: 위로 갈수록 빨라지는 바람이 불을 잡아 늘이고(pull), 저마다 흔들리는 자리로 모이며(pinch), 얇은 곳이 먼저 식어(edge) 끝이 뾰족하게 갈라진다.
  art/fx/fire_wall.png   용사의 키만큼 솟는 불
  art/fx/fire_column.png  천장까지 솟는 불기둥 (위가 끊기지 않는다)
  art/fx/fire_breath.png  입에서 뿜는 불숨 (이것만 좌우가 이어지지 않는다). 모닥불을 길게 늘여 쓰면 갈라진 불꽃 끝이 찢긴 자국이 된다 → 좁은 데서 세차게 나와 원뿔로 벌어지며 가장자리가 뭉게뭉게 말린다
  art/fx/fire_ribbon.png  길을 따라 흐르는 긴 불줄기. 끝은 저절로 가늘어지며 조각조각 떨어져 나간다
그림 한 장은 칸을 위에서 아래로 쌓은 것이고, 한 칸의 빨강 · 초록 · 파랑 · 투명에 차례로 네 장이 들어 있다. 그래픽카드(torch · cuda)가 있으면 셋에 약 1분
"""
import math
import sys
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "art/fx"
DEVICE = "cuda" if torch.cuda.is_available() else "cpu"
FULL = 1.2    # 흰색(255)이 뜻하는 열
PAD = 2       # 칸마다 위아래로 비우는 줄: 옆 칸이 번지지 않는다

# size = 칸의 가로 · 세로, crop = 더 높이 풀고 잘라 버리는 위쪽, base = 칸 밑에서 뿌리까지, frames · blend · warm = 남기는 장 · 이어 붙이는 장 · 버리는 장, sub = 한 장을 푸는 걸음 수
# gusts = 바람의 결 (세로 · 가로 크기, 세기, 불을 따라 오르는 빠르기의 몫), tongues = 띠 하나에 서는 불꽃의 수, patch_size = 센 곳과 약한 곳의 크기 (가로 · 장)
KINDS = {
    "wall": dict(size=(1024, 512), base=22, frames=24, blend=10, warm=24, sub=6, seed=8, wind=4.8, pull=0.021, lift=0.020, cool=0.0152, edge=0.021, amp=1.65, high=230,
                 calm=0.09, pinch=0.86, tide=0.45, fuel=0.78, patch=0.34, root=25, curl=0.07, drag=0.05, thick=0.8, heat=0.42, tongues=13, patch_size=(34, 6),
                 gusts=((80, 34, 1.0, 0.75), (40, 19, 0.62, 0.84), (20, 10, 0.34, 0.92), (10, 5, 0.16, 1.0))),
    "column": dict(size=(768, 640), crop=130, base=22, frames=24, blend=10, warm=26, sub=7, seed=3, wind=6.2, pull=0.021, lift=0.004, cool=0.0088, edge=0.016, amp=1.45, high=330,
                   calm=0.10, pinch=1.05, tide=0.55, fuel=0.80, patch=0.34, root=30, curl=0.02, drag=0.07, thick=0.8, heat=0.42, tongues=9, patch_size=(26, 5),
                   gusts=((120, 34, 1.0, 0.75), (60, 18, 0.62, 0.84), (30, 9, 0.30, 0.92))),
    "breath": dict(size=(512, 576), base=22, frames=24, blend=10, warm=22, sub=6, seed=11, wind=9.2, slow=0.35, mouth=27, spread=150, fuel=1.46, streak=0.42, cool=0.0080, edge=0.0070, amp=0.78, high=330,
                   lift=0.0, calm=0.06, puff=0.12, curl=0.16, drag=0.02, thick=0.9, heat=0.5, gusts=((70, 26, 0.60, 0.62), (40, 15, 0.95, 0.72), (18, 9, 0.60, 0.85))),
    "ribbon": dict(size=(288, 1024), fit=680, base=22, frames=24, blend=10, warm=24, sub=6, seed=23, wind=10.8, slow=0.15, mouth=24, spread=66, fuel=1.30, streak=0.60, cool=0.0062, edge=0.0034, amp=0.47, high=420,
                   lift=0.0, calm=0.10, puff=0.10, curl=0.10, drag=0.02, thick=1.2, heat=0.7, gusts=((150, 34, 1.00, 0.62), (70, 18, 0.80, 0.74), (34, 10, 0.45, 0.86))),
}


class Band:
    """가로로 이어진 칸의 바람과 열. 위 = 음수. 압력은 물결수로 푼다"""

    def __init__(s, w, h, thick, heat, seed):
        s.w, s.h = w, h
        s.rng = torch.Generator(DEVICE).manual_seed(seed)
        s.u, s.v, s.t = (torch.zeros(h, w, device=DEVICE) for _ in range(3))
        s.y, s.x = torch.meshgrid(torch.arange(h, device=DEVICE).float(), torch.arange(w, device=DEVICE).float(), indexing="ij")
        s.kx, s.ky = torch.fft.rfftfreq(w, device=DEVICE)[None, :], torch.fft.fftfreq(h, device=DEVICE)[:, None]
        k2 = s.kx ** 2 + s.ky ** 2
        s.k2 = torch.where(k2 == 0, 1.0, k2)
        s.soft, s.heat_soft = (torch.exp(-k2 * (2 * math.pi * r) ** 2 * 0.5) for r in (thick, heat))
        s.wall = (s.y / 24).clamp(0, 1) * ((h - 1 - s.y) / 10).clamp(0, 1)

    def look(s, f, x, y, wrap=False):
        """(x, y) 의 값. 가로는 늘 이어지고, wrap 이면 세로도 이어진다"""
        f = torch.cat([f, f[:, :1]], 1)
        if wrap:
            f, y = torch.cat([f, f[:1]], 0), y % s.h
        at = torch.stack([(x % s.w) / s.w * 2 - 1, y / (s.h if wrap else s.h - 1) * 2 - 1], -1)
        return F.grid_sample(f[None, None], at[None], mode="bilinear", padding_mode="border", align_corners=True)[0, 0]

    def carry(s, f, mx, my):
        """실려 온 값. 한 번 되돌려 보아 번진 만큼 다시 날카롭게 한다"""
        one = s.look(f, s.x - mx, s.y - my)
        out = one + 0.5 * (f - s.look(one, s.x + mx, s.y + my))
        ring = F.pad(F.pad(f[None, None], (1, 1, 0, 0), mode="circular"), (0, 0, 1, 1), mode="replicate")
        most, least = F.max_pool2d(ring, 3, 1)[0, 0], -F.max_pool2d(-ring, 3, 1)[0, 0]
        return torch.minimum(torch.maximum(out, s.look(least, s.x - mx, s.y - my)), s.look(most, s.x - mx, s.y - my))

    def grain(s, rows, wide, tall):
        """가로 · 세로로 이어지는 부드러운 결 (rows 줄)"""
        kx, ky = torch.fft.rfftfreq(s.w, device=DEVICE)[None, :], torch.fft.fftfreq(rows, device=DEVICE)[:, None]
        a = torch.fft.rfft2(torch.randn(rows, s.w, device=DEVICE, generator=s.rng)) * torch.exp(-2 * math.pi ** 2 * ((kx * wide) ** 2 + (ky * tall) ** 2))
        a = torch.fft.irfft2(a, s=(rows, s.w))
        return a / a.std()

    def slope(s, f):
        gy = torch.zeros_like(f)
        gy[1:-1] = (f[2:] - f[:-2]) * 0.5
        return gy, (torch.roll(f, -1, 1) - torch.roll(f, 1, 1)) * 0.5

    def step(s, bu, bv, p):
        u, v = s.u + bu, s.v + bv
        hx, hy = s.x - 0.5 * u, s.y - 0.5 * v
        mx, my = s.look(u, hx, hy), s.look(v, hx, hy)
        u, v, t = s.carry(s.u, mx, my), s.carry(s.v, mx, my), s.carry(s.t, mx, my)
        t = torch.fft.irfft2(torch.fft.rfft2(t) * s.heat_soft, s=(s.h, s.w))
        t = t - p["cool"] * (0.4 + t) - p["edge"] * (1 - t / 0.55).clamp(0, 1) * (t * 6).clamp(0, 1)
        s.t = t.clamp(min=0) * (0.2 + 0.8 * s.wall)
        v = v - p["lift"] * s.t
        turn = s.slope(v)[1] - s.slope(u)[0]                      # 소용돌이를 되살린다
        gy, gx = s.slope(turn.abs())
        n = (gx * gx + gy * gy).sqrt() + 1e-4
        hold = s.wall * (1 - p["drag"])
        a, b = torch.fft.rfft2((u + p["curl"] * gy / n * turn) * hold) * s.soft, torch.fft.rfft2((v - p["curl"] * gx / n * turn) * hold) * s.soft
        d = (s.kx * a + s.ky * b) / s.k2
        s.u, s.v = torch.fft.irfft2(a - s.kx * d, s=(s.h, s.w)), torch.fft.irfft2(b - s.ky * d, s=(s.h, s.w))


def burn(p):
    w, h, sub = p["size"][0], p["size"][1] + p.get("crop", 0), p["sub"]
    s = Band(w, h, p["thick"], p["heat"], p["seed"])
    root = h - p["base"]
    rise = (root - s.y).clamp(min=0)
    winds = []
    for tall, wide, force, ride in p["gusts"]:
        g = s.grain(h, wide, tall)
        gy, gx = (torch.roll(g, -1, 0) - torch.roll(g, 1, 0)) * 0.5, (torch.roll(g, -1, 1) - torch.roll(g, 1, 1)) * 0.5
        winds.append((gy / gy.std(), -gx / gx.std(), force, ride))
    steps = (p["warm"] + p["frames"] + p["blend"]) * sub
    wide, long = p["patch_size"]
    fuel = 0.62 * s.grain(steps, wide, long * sub) + 0.38 * s.grain(steps, wide * 0.35, long * sub * 0.6)
    gap = w / p["tongues"]
    bend = s.grain(steps, gap * 1.4, 14 * sub)
    up, grow, gone, out = p["wind"] + p["pull"] * rise, (p["calm"] + rise / p["high"]).clamp(0, 1.5), 0.0, []
    for i in range(steps):
        power = (p["fuel"] + p["patch"] * fuel[i][None, :]).clamp(0, 1.15)
        s.t = torch.maximum(s.t, power * torch.exp(-((s.y - root) / torch.where(s.y > root, 5.0, float(p["root"]))) ** 2))
        turn = 2 * math.pi * s.x / gap + 2.2 * bend[i][None, :]
        bu = -p["pinch"] * p["pull"] * gap / math.pi * torch.sin(turn) * (rise / 40).clamp(0, 1)
        bv = -up * (1 + p["tide"] * torch.cos(turn))
        gone += p["wind"] + p["pull"] * p["high"] * 0.6
        for gu, gv, force, ride in winds:
            y = s.y + gone * ride
            bu = bu + p["amp"] * grow * force * s.look(gu, s.x, y, True)
            bv = bv + p["amp"] * grow * force * 0.5 * s.look(gv, s.x, y, True)
        s.step(bu, bv, p)
        if i >= p["warm"] * sub and (i + 1) % sub == 0:
            out.append(s.t.cpu().numpy())
    return np.array(out)


def blow(p):
    """입에서 뿜는 불숨: 원뿔로 벌어지는 바람에 크고 작은 소용돌이를 싣는다. 멀어질수록 느려지고 소용돌이가 커진다"""
    (w, h), sub = p["size"], p["sub"]
    s = Band(w, h, p["thick"], p["heat"], p["seed"])
    root = h - p["base"]
    rise, side = (root - s.y).clamp(min=0), s.x - w / 2
    winds = []
    for tall, wide, force, ride in p["gusts"]:
        g = s.grain(h, wide, tall)
        gy, gx = (torch.roll(g, -1, 0) - torch.roll(g, 1, 0)) * 0.5, (torch.roll(g, -1, 1) - torch.roll(g, 1, 1)) * 0.5
        winds.append((gy / gy.std(), -gx / gx.std(), force, ride))
    steps = (p["warm"] + p["frames"] + p["blend"]) * sub
    puff = s.grain(steps, w, 2.2 * sub)[:, 0]
    streak = 0.6 * s.grain(steps, 6, 5.0 * sub) + 0.4 * s.grain(steps, 2.5, 3.5 * sub)
    streak = streak / streak.std()
    speed = p["wind"] * (1 - p["slow"] * (rise / h))
    cone = p["mouth"] + rise * (p["spread"] - p["mouth"]) / h
    bu0 = speed * (p["spread"] - p["mouth"]) / h * (side / cone).clamp(-1.15, 1.15)
    near = torch.exp(-((side / (cone * 1.1)) ** 4))
    grow, gone, out = (p["calm"] + rise / p["high"]).clamp(0, 1.2), 0.0, []
    for i in range(steps):
        s.t = torch.maximum(s.t, (p["fuel"] + p["puff"] * puff[i] + p["streak"] * streak[i][None, :]).clamp(min=0.86) * torch.exp(-((side / p["mouth"]) ** 4)) * torch.exp(-((s.y - root) / torch.where(s.y > root, 13.0, 34.0)) ** 2))
        bu, bv = bu0, -speed * (0.35 + 0.65 * near) * (1 + 0.16 * puff[i] * torch.exp(-rise / 90))
        gone += p["wind"] * (1 - 0.5 * p["slow"])
        for gu, gv, force, ride in winds:
            y = s.y + gone * ride
            bu = bu + p["amp"] * grow * force * s.look(gu, s.x, y, True)
            bv = bv + p["amp"] * grow * force * 0.7 * s.look(gv, s.x, y, True)
        s.step(bu, bv, p)
        if i >= p["warm"] * sub and (i + 1) % sub == 0:
            out.append(s.t.cpu().numpy())
    return np.array(out)


def bake(kind, look):
    p = KINDS[kind]
    a, n = (blow if "mouth" in p else burn)(p), p["frames"]
    for i in range(p["blend"]):                                    # 끝을 처음에 겹쳐 잇는다
        k = (i + 0.5) / p["blend"]
        a[i] = a[i] * k + a[n + i] * (1 - k)
    (w, h), a = p["size"], a[:n, p.get("crop", 0):]
    if "fit" in p:                                                # 옛 폰은 한 변이 4096 을 넘는 그림을 못 띄운다
        a = F.interpolate(torch.tensor(a)[:, None], (p["fit"], w), mode="area")[:, 0].numpy()
    a, tall = (np.clip(a / FULL, 0, 1) * 255).astype(np.uint8), a.shape[1]
    a[:, :PAD] = 0
    a[:, tall - PAD:] = 0
    sheet = np.concatenate([np.stack([a[i + k] for k in range(4)], -1) for i in range(0, n, 4)], 0)
    Image.fromarray(sheet).save(OUT / f"fire_{kind}.png", optimize=True)
    if look:
        Image.fromarray(np.concatenate([a[1], a[n // 2]], 0)).save(Path(look) / f"fire_{kind}.png")
    rise, pull = p["wind"] * p["sub"] / h, p.get("pull", 0) * p["sub"]
    print(f"fire_{kind}.png {sheet.shape[1]}×{sheet.shape[0]} · {n}장 · 한 장에 오르는 만큼 rise {rise:.3f} pull {pull:.3f} · 뿌리 {1 - p['base'] / h:.3f}")


if __name__ == "__main__":
    words = sys.argv[1:]
    folder = words[words.index("--look") + 1] if "--look" in words else ""
    for name in [k for k in words if k in KINDS] or list(KINDS):
        bake(name, folder)
