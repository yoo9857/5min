"""불이 꺼진 자리에서 피어오르는 연기 한 뭉치를 입체로 굽는다 (그림 생성 없이 계산만): python tools/art/bake_smoke.py

둥근 덩이를 크고 작은 혹(세포 무늬)으로 부풀리고, 부푸는 동안 결이 밖으로 말려 나오며, 짙은 데부터 남기고 삭아 없어진다. 평면으로 풀면 뜯긴 천처럼 되어 입체로 굽는다.
아래에서 오는 불빛이 연기를 지나며 남은 만큼도 함께 풀어 밑은 불빛, 위는 그늘이 된다.
  art/fx/fire_smoke.png   한 뭉치의 일생 32장. 한 칸 = 두 장 (빨강 · 파랑 = 짙기, 초록 · 투명 = 불빛이 닿은 만큼), 위에서 아래로 쌓는다
색은 셰이더 (radiance_smoke.gdshader), 자리는 radiance_smoke.gd 가 준다. 그래픽카드(cuda)로 약 20초
"""
import numpy as np
import torch
from PIL import Image

from bake_fire import DEVICE, OUT

SIZE, DEPTH, FRAMES = 256, 112, 32
CELLS = 16


def lumps(p, seeds):
    """둥근 혹이 다닥다닥 붙은 무늬 0 ~ 1 (가장 가까운 씨앗까지의 거리를 뒤집은 것)"""
    base, best = torch.floor(p), torch.full(p.shape[1:], 9.0, device=DEVICE)
    for i in range(27):
        cell = base + torch.tensor([i % 3 - 1, i // 3 % 3 - 1, i // 9 - 1], device=DEVICE).float()[:, None, None, None]
        at = (cell % CELLS).long()
        gap = cell + seeds[:, at[0], at[1], at[2]] - p
        best = torch.minimum(best, (gap * gap).sum(0))
    return (1.0 - best.sqrt()).clamp(0, 1)


def soft(a, b, x):
    t = ((x - a) / (b - a)).clamp(0, 1)
    return t * t * (3 - 2 * t)


def render():
    torch.manual_seed(7)
    seeds = torch.rand(3, CELLS, CELLS, CELLS, device=DEVICE)
    line = lambda n, reach: torch.linspace(-reach, reach, n, device=DEVICE)
    z, y, x = torch.meshgrid(line(DEPTH, 0.9), line(SIZE, 1.0), line(SIZE, 1.0), indexing="ij")
    at = torch.stack([x, y, z])
    out = []
    for n in range(FRAMES):
        k = n / (FRAMES - 1)
        size = 0.36 + 0.40 * (1 - (1 - k) ** 2.2)
        q = at / size
        far = q.pow(2).sum(0).sqrt()
        roll = q * (1.0 - 0.30 * k) + torch.tensor([0.0, 0.55 * k, 0.35 * k], device=DEVICE)[:, None, None, None]   # 결이 위로 말려 나온다
        big = lumps(roll * 1.55 + 5.3, seeds)
        mid = lumps(roll * 3.3 + 2.1 + 0.35 * big, seeds)
        fine = lumps(roll * 7.0 + 8.7 + 0.5 * mid, seeds)
        bump = 0.56 * big + 0.29 * mid + 0.15 * fine
        shape = 1.0 - far + 0.95 * (bump - 0.34)
        worn = 0.04 + 0.62 * k ** 1.5
        dens = soft(worn, worn + 0.20 + 0.34 * k, shape) * (1.0 - 0.45 * k)
        beam = torch.exp(-0.085 * torch.flip(torch.cumsum(torch.flip(dens, [1]), 1), [1]))
        step = 0.10 * dens
        seen = torch.exp(-(torch.cumsum(step, 0) - step))
        gain = seen * (1.0 - torch.exp(-step))
        alpha = gain.sum(0)
        light = (gain * beam).sum(0) / alpha.clamp(min=1e-3)
        out.append((alpha.cpu().numpy(), light.cpu().numpy()))
    return out


if __name__ == "__main__":
    y, x = np.mgrid[0:SIZE, 0:SIZE] / (SIZE - 1) * 2 - 1
    rim = np.clip((1 - np.maximum(np.abs(x), np.abs(y))) / 0.12, 0, 1)
    shots = render()
    cells = [np.stack([shots[i][0] * rim, shots[i][1], shots[i + 1][0] * rim, shots[i + 1][1]], -1) for i in range(0, FRAMES, 2)]
    sheet = (np.clip(np.concatenate(cells, 0), 0, 1) * 255).astype(np.uint8)
    Image.fromarray(sheet).save(OUT / "fire_smoke.png", optimize=True)
    print(f"fire_smoke.png {sheet.shape[1]}×{sheet.shape[0]} · {FRAMES}장")
