"""소환 연출의 입체 재료를 굽는다 (그림 생성 없이 계산만): python tools/art/bake_summon.py [chain|star|ring|cracks|rims]

  art/gacha/chain_poses.png  사슬 고리 12자세 × 2줄. 윗줄 = 짧은 축으로 넘어지는 자세(끊겨 날아갈 때), 아랫줄 = 긴 축으로 구르는 자세(걸려 있을 때)
  art/gacha/star_poses.png   봉인된 별 결정 16자세 (세로축으로 90도, 네 번 되풀이하면 한 바퀴)
  art/gacha/shock_ring.png   충격 고리 (결이 있는 빛)
  art/gacha/card_rim.png     카드 뒷면의 실제 외곽을 따라가는 빛 (둘레 여백 RIM_PAD) · card_shape.png = 그 외곽 안쪽을 채운 모양
  art/gacha/face_rim.png     앞면 틀(모서리를 깎은 네모)의 빛, 9분할. 1 단위 = 2 점, 여백 18 · 모서리 16 단위
  data/config/summon_cracks.json  깨진 조각의 모양: pane = 유리판(반지름 1 기준), card = 봉인 카드(가로 1 기준, 둥근 외곽 안쪽만. 셋째 값 1 = 카드 외곽이라 금이 아닌 변). 가운데일수록 잘고 바깥으로 길쭉하다
사슬 · 별은 색이 아니라 면의 방향을 담는다: R · G = 화면 좌우 · 위아래 기울기, B = 사슬은 틈의 그늘 · 별은 두께, A = 모양. 색과 빛은 셰이더(summon_chain · summon_star.gdshader)가 준다.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "art/gacha"
SS = 3
VIEW = 0.86   # 고리 한 칸이 담는 반지름 (고리 단위)
LINK = (0.30, 0.30, 0.118)  # 곧은 부분의 절반 · 끝 반지름 · 굵기


def rot(axis, a):
    c, s = np.cos(a), np.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis])


def grid(px, reach):
    n = px * SS
    v = (np.arange(n) + 0.5) / n * 2 - 1
    x, y = np.meshgrid(v * reach, v * reach)
    return n, x, y


def pack(px, normal, extra, hit):
    """여러 번 뽑은 점을 한 점으로 모은다. 모양 밖은 가장자리 값을 번지게 해 두어 테두리에 검은 물이 들지 않는다"""
    n = px * SS
    box = lambda a: a.reshape(px, SS, px, SS, -1).mean((1, 3))
    w = box(hit[..., None].astype(float))
    data = box(np.dstack([normal[..., 0] * 0.5 + 0.5, normal[..., 1] * 0.5 + 0.5, extra]) * hit[..., None])
    full = np.where(w > 0, data / np.maximum(w, 1e-6), 0)
    known = w > 0
    for _ in range(6):
        total, count = np.zeros_like(full), np.zeros_like(w)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            total += np.roll(full * known, (dy, dx), (0, 1))
            count += np.roll(known.astype(float), (dy, dx), (0, 1))
        grow = (~known) & (count > 0)
        full = np.where(grow, total / np.maximum(count, 1), full)
        known = known | grow
    return np.dstack([full, w])


def link_sdf(p):
    le, big, r = LINK
    qx = np.maximum(np.abs(p[..., 0]) - le, 0)
    ring = np.sqrt(qx ** 2 + p[..., 1] ** 2) - big
    # 단면을 살짝 눌러 두드려 만든 쇠처럼
    return (np.abs(ring) ** 2.5 + np.abs(p[..., 2]) ** 2.5) ** 0.4 - r


def link(m, px):
    n, x, y = grid(px, VIEW)
    inv = m.T
    o = np.dstack([x, y, np.full_like(x, 1.2)])
    d = np.array([0, 0, -1.0])
    t = np.zeros_like(x)
    for _ in range(70):
        t += 0.8 * link_sdf((o + d * t[..., None]) @ inv.T)
    p = o + d * t[..., None]
    hit = np.abs(link_sdf(p @ inv.T)) < 0.004
    e = 0.002
    g = np.dstack([link_sdf((p + np.eye(3)[i] * e) @ inv.T) - link_sdf((p - np.eye(3)[i] * e) @ inv.T) for i in range(3)])
    g /= np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-9)
    shade = np.ones_like(x)
    for step in (0.05, 0.12, 0.22):
        shade -= 0.42 * np.clip(step - link_sdf((p + g * step) @ inv.T), 0, step) / step * (0.7 if step > 0.1 else 1)
    return pack(px, g, np.clip(shade, 0, 1), hit)


def chain():
    px, cols = 128, 12
    sheet = np.zeros((px * 2, px * cols, 4))
    for i in range(cols):
        a = np.pi * i / cols
        sheet[:px, i * px:(i + 1) * px] = link(rot("y", a) @ rot("x", 0.32), px)
        sheet[px:, i * px:(i + 1) * px] = link(rot("x", a), px)
    save(sheet, "chain_poses.png")


# 별의 가시: (방향, 길이, 굵기)
SPIKES = [((0, 1, 0), 1.0, 0.19), ((1, 0, 0), 0.74, 0.165), ((0, 0, 1), 0.74, 0.165),
          ((1, 1, 0), 0.43, 0.135), ((1, -1, 0), 0.43, 0.135), ((0, 1, 1), 0.43, 0.135), ((0, 1, -1), 0.43, 0.135)]


def spike_frame(axis):
    a = np.array(axis, float) / np.linalg.norm(axis)
    side = np.cross(a, [0.0, 0.0, 1.0] if abs(a[2]) < 0.9 else [1.0, 0.0, 0.0])
    side /= np.linalg.norm(side)
    return np.array([a, side, np.cross(a, side)])


def star_pose(turn, px):
    n, x, y = grid(px, 1.06)
    o = np.dstack([x, y, np.full_like(x, 2.0)])
    d = np.array([0, 0, -1.0])
    m = rot("x", 0.16) @ rot("y", turn)
    near, far = np.full_like(x, 99.0), np.full_like(x, -99.0)
    face = np.zeros(x.shape + (3,))
    for axis, length, thick in SPIKES:
        f = spike_frame(axis) @ m.T
        lo, ld = o @ f.T, f @ d
        enter, leave = np.full_like(x, -99.0), np.full_like(x, 99.0)
        norm = np.zeros(x.shape + (3,))
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    k = np.array([sx / length, sy / thick, sz / thick])
                    speed = ld @ k
                    t = (1 - lo @ k) / (speed if abs(speed) > 1e-9 else 1e-9)
                    if speed < 0:
                        norm = np.where((t > enter)[..., None], (k / np.linalg.norm(k)) @ f, norm)
                        enter = np.maximum(enter, t)
                    else:
                        leave = np.minimum(leave, t)
        ok = enter < leave
        first = ok & (enter < near)
        face = np.where(first[..., None], norm, face)
        near = np.where(first, enter, near)
        far = np.where(ok, np.maximum(far, leave), far)
    hit = near < 90
    return pack(px, face, np.clip((far - near) / 0.9, 0, 1) * hit, hit)


def star():
    px, cols = 256, 4
    sheet = np.zeros((px * cols, px * cols, 4))
    for i in range(cols * cols):
        r, c = divmod(i, cols)
        sheet[r * px:(r + 1) * px, c * px:(c + 1) * px] = star_pose(np.pi * 0.5 * i / (cols * cols), px)
    save(sheet, "star_poses.png")


def ring():
    px = 512
    v = (np.arange(px) + 0.5) / px * 2 - 1
    x, y = np.meshgrid(v, v)
    r, a = np.hypot(x, y), np.arctan2(y, x)
    rng = np.random.default_rng(5)
    wisp = sum(rng.uniform(0.4, 1) / k ** 0.6 * np.sin(k * a + rng.uniform(0, 6.3)) for k in (3, 5, 9, 14, 23, 37, 61))
    wisp = (wisp - wisp.min()) / (wisp.max() - wisp.min())
    edge = 0.86 + 0.004 * np.sin(5 * a + 1) + 0.003 * np.sin(11 * a)
    crest = np.exp(-((r - edge) / 0.012) ** 2)
    inside = np.exp(-np.clip(edge - r, 0, 9) / (0.05 + 0.24 * wisp ** 2)) * (r < edge)
    outside = np.exp(-np.clip(r - edge, 0, 9) / 0.02) * (r >= edge)
    streak = 0.35 + 0.65 * wisp
    power = np.clip(crest * (0.55 + 0.45 * wisp) + 0.62 * streak * (inside + outside), 0, 1) * np.clip((0.99 - r) / 0.06, 0, 1)
    save(np.dstack([np.ones((px, px, 3)), power]), "shock_ring.png")


RIM_PAD = 48
FACE_PAD, FACE_CORNER, FACE_CUT = 18, 16, 5


def rim(mask, fine, line, inner, outer, pad):
    """mask(fine 배 크기)의 외곽선을 따라 가장 밝고 안팎으로 사라지는 빛"""
    from scipy.ndimage import distance_transform_edt as edt
    d = (edt(~mask) - edt(mask)) / fine
    light = np.exp(-((d + line * 0.4) / line) ** 2) + np.where(d > 0, 0.55 * np.exp(-d / outer), 0.42 * np.exp(d / inner))
    light *= 1 - np.clip((d - pad * 0.55) / (pad * 0.42), 0, 1) ** 2 * (3 - 2 * np.clip((d - pad * 0.55) / (pad * 0.42), 0, 1))
    h, w = light.shape[0] // fine, light.shape[1] // fine
    light = np.clip(light, 0, 1).reshape(h, fine, w, fine).mean((1, 3))
    return np.dstack([np.ones((h, w, 3)), light])


def rims():
    from scipy.ndimage import distance_transform_edt as edt
    back = Image.open(OUT / "card_back.png").getchannel("A")
    fine = 3
    big = np.asarray(back.resize((back.width * fine, back.height * fine), Image.BICUBIC)) > 127
    mask = np.pad(big, RIM_PAD * fine)
    save(rim(mask, fine, 2.6, 9.0, 11.0, RIM_PAD), "card_rim.png")
    inside = np.clip(edt(big) / fine - 5.0, 0, 1).reshape(back.height, fine, back.width, fine).mean((1, 3))
    save(np.dstack([np.ones((back.height, back.width, 3)), inside]), "card_shape.png")
    unit, fine = 2, 4
    half = (FACE_CORNER + 2) * unit
    n = (half + FACE_PAD * unit) * 2 * fine
    y, x = np.abs((np.mgrid[0:n, 0:n] + 0.5) / fine - n / fine / 2)
    mask = (x < half) & (y < half) & (x + y < 2 * half - FACE_CUT * unit)
    save(rim(mask, fine, 1.9, 7.0, 8.0, FACE_PAD * unit), "face_rim.png")


def shards(seed, count, box, round_by=0.0):
    """충격점에서 멀어질수록 크고 바깥으로 길쭉한 조각. 휘어진 자리에서 보로노이를 나눈 뒤 되돌린다"""
    from scipy.spatial import Voronoi
    rng = np.random.default_rng(seed)
    reach = float(np.hypot(*box)) * 1.02
    pts = []
    while len(pts) < count:
        r = reach * rng.uniform(0.02, 1.0) ** 1.5
        a = rng.uniform(0, 2 * np.pi)
        p = np.array([np.cos(a), np.sin(a)]) * r
        # 방사 방향 간격은 넉넉히, 옆 간격은 좁게 → 길쭉한 조각
        def far(q):
            rq = np.hypot(*q) + 1e-6
            along = (rq - r) / (0.62 * max(r, 0.05) + 0.05)
            side = ((np.arctan2(q[1], q[0]) - a + np.pi) % (2 * np.pi) - np.pi) / 0.42
            return along ** 2 + side ** 2
        if all(far(q) > 0.30 for q in pts):
            pts.append(p)
        elif rng.random() < 0.02:
            pts.append(p * rng.uniform(0.9, 1.1))
    pts = np.array(pts)
    frame = [np.array([np.cos(a), np.sin(a)]) * reach * 6 for a in np.linspace(0, 2 * np.pi, 24, endpoint=False)]
    warp = lambda p: p * (np.hypot(p[..., 0], p[..., 1])[..., None] + 1e-9) ** -0.45
    back = lambda p: p * (np.hypot(p[..., 0], p[..., 1])[..., None] + 1e-9) ** (0.45 / 0.55)
    v = Voronoi(warp(np.vstack([pts, frame])))
    out = []
    for i in range(len(pts)):
        ids = v.regions[v.point_region[i]]
        if -1 in ids or not ids:
            continue
        poly = clip(back(v.vertices[ids]), box, round_by)
        if len(poly) >= 3 and area(poly) > 1e-4 * box[0]:
            rows = []
            for a, b in zip(poly, poly[1:] + poly[:1]):
                row = [round(float(a[0]), 4), round(float(a[1]), 4)]
                if round_by and border(a, box, round_by) > -0.002 and border(b, box, round_by) > -0.002:
                    row.append(1)
                rows.append(row)
            out.append(rows)
    return out


def area(p):
    p = np.asarray(p)
    return abs(np.sum(p[:, 0] * np.roll(p[:, 1], -1) - p[:, 1] * np.roll(p[:, 0], -1))) / 2


def border(p, box, r):
    """모서리가 둥근 네모까지의 거리 (안쪽이 음수)"""
    q = np.abs(p) - np.array(box) + r
    return float(np.hypot(*np.maximum(q, 0)) + min(max(q[0], q[1]), 0) - r)


def clip(poly, box, r=0.0):
    """네모(모서리 반지름 r) 안쪽만 남긴다"""
    planes = [(np.array(n, float), n[0] * n[0] * box[0] + n[1] * n[1] * box[1]) for n in ((1, 0), (-1, 0), (0, 1), (0, -1))]
    if r:
        for a in np.radians(np.arange(0, 360, 11.25)):
            n = np.array([np.cos(a), np.sin(a)])
            planes.append((n, float(np.abs(n) @ (np.array(box) - r) + r)))
    poly = [np.array(p) for p in poly]
    for n, far in planes:
        new = []
        for a, b in zip(poly, poly[1:] + poly[:1]):
            da, db = far - n @ a, far - n @ b
            if da >= 0:
                new.append(a)
            if (da >= 0) != (db >= 0):
                new.append(a + (b - a) * da / (da - db))
        poly = new
        if not poly:
            return []
    return poly


def cracks():
    data = {"_comment": "소환 연출의 깨진 조각 (python tools/art/bake_summon.py cracks 가 만든다, 손으로 고치지 않는다)",
            "pane": shards(12, 120, (1.05, 1.05)), "card": shards(7, 70, (0.4925, 0.7025), 0.105)}
    path = OUT.parents[1] / "data/config/summon_cracks.json"
    path.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
    print("구움:", path.name, {k: len(v) for k, v in data.items() if k[0] != "_"})


def save(data, name):
    Image.fromarray(np.round(np.clip(data, 0, 1) * 255).astype("uint8")).save(OUT / name, optimize=True)
    print("구움:", (OUT / name).name, data.shape[1], "×", data.shape[0])


if __name__ == "__main__":
    for name in sys.argv[1:] or ["chain", "star", "ring", "cracks", "rims"]:
        {"chain": chain, "star": star, "ring": ring, "cracks": cracks, "rims": rims}[name]()
