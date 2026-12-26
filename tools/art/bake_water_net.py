"""3장 물의 그물 무늬 (art/terrain/water_net.png) 를 굽는다: 햇빛이 물결에 모여 생기는 굽은 그물.
사방으로 이어지는 512 한 장. R = 굵은 그물, G = 잔 그물. 물 셰이더(court_water.gdshader)가 두 장을 서로 다른 쪽으로 흘려 겹친다.
python tools/art/bake_water_net.py"""
import numpy as np
from pathlib import Path
from PIL import Image

from gen_terrain import ROOT, write_import

SIZE = 512


def wave(x, y, rng, low, high, count):
    """이음매 없는 잔물결의 합 (주기 = 그림 한 장)"""
    out = np.zeros_like(x)
    for _ in range(count):
        kx, ky = rng.integers(-high, high + 1, 2)
        if abs(kx) + abs(ky) < low:
            continue
        out += np.sin(2 * np.pi * (kx * x + ky * y) + rng.uniform(0, 2 * np.pi)) / np.hypot(kx, ky)
    return out / max(1e-6, np.abs(out).max())


def net(cells, seed, thin, thick, bend):
    """가장 가까운 두 점까지의 거리가 같은 자리 = 그물의 실. 실은 굽고 굵기가 고르지 않다"""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    x, y = x + bend * wave(x, y, rng, 2, 5, 18), y + bend * wave(x, y, rng, 2, 5, 18)
    spots = (np.stack(np.meshgrid(np.arange(cells), np.arange(cells)), -1).reshape(-1, 2) + rng.uniform(0.08, 0.92, (cells * cells, 2))) / cells
    first, second = np.full(x.shape, 9.0), np.full(x.shape, 9.0)
    for sx, sy in spots:
        dx, dy = (x - sx + 0.5) % 1 - 0.5, (y - sy + 0.5) % 1 - 0.5
        d = np.hypot(dx, dy) * cells
        second = np.where(d < first, first, np.minimum(second, d))
        first = np.minimum(first, d)
    wide = thin + (thick - thin) * (0.5 + 0.5 * wave(x, y, rng, 2, 5, 16))
    return np.clip(1 - (second - first) / wide, 0, 1) ** 1.3


out = np.stack([net(5, 7, 0.07, 0.24, 0.062), net(9, 19, 0.08, 0.18, 0.040), np.zeros((SIZE, SIZE))], -1)
png = ROOT / "art/terrain/water_net.png"
Image.fromarray((out * 255).round().astype(np.uint8)).save(png)
write_import(png)
print(png.relative_to(ROOT))
