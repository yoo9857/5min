"""강화 숫자의 룬 글자 (그림 생성 없이 계산만): python tools/art/bake_digits.py

마법진의 룬과 같은 손으로 새긴 숫자. 넓은 펜촉(35도)을 각진 획에 따라 움직여 굵고 가는 데가 저절로 생기고 끝이 비스듬히 깎인다.
  art/fx/rite_digits.png   +0123456789 (6 × 2 칸, 한 칸 192 × 264). r = 글자, g = 새긴 깊이 (가장자리 0 → 가운데 1), b = 획을 긋는 차례, a = 번지는 빛
쓰는 곳: game/app/pages/enhance_sigil.gd
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter

ROOT = Path(__file__).resolve().parents[2]
CELL = (192, 264)
CAP = 172  # 글자의 키 (px)
OVER = 4  # 크게 그려 줄인다
NIB = (0.158, 0.046, np.radians(35))  # 펜촉의 너비 · 두께 (키의 배수) · 기울기
FULL = 0.066  # 깊이가 다 찬 데 (키의 배수)

# 획 = 꺾이는 점들 (키의 배수, 왼쪽 위가 0). 셋째 값이 있으면 그 모서리를 둥글리는 몫 (없으면 0.30)
GLYPHS = {
    "+": [[(0.02, 0.56), (0.58, 0.56)], [(0.30, 0.28), (0.30, 0.84)]],
    "0": [[(0.07, 0.50), (0.07, 0.68), (0.32, 0.98), (0.59, 0.68), (0.59, 0.34), (0.33, 0.02), (0.07, 0.33), (0.07, 0.52)]],
    "1": [[(0.06, 0.24, 0.1), (0.31, 0.03, 0.08), (0.31, 0.97)], [(0.10, 0.97), (0.52, 0.97)]],
    "2": [[(0.07, 0.26), (0.30, 0.03), (0.56, 0.22), (0.50, 0.46), (0.07, 0.96, 0.05), (0.62, 0.96)]],
    "3": [[(0.07, 0.05, 0.0), (0.56, 0.05, 0.06), (0.27, 0.41, 0.06), (0.57, 0.62), (0.52, 0.86), (0.28, 0.98), (0.04, 0.82)]],
    "4": [[(0.43, 0.02), (0.03, 0.68, 0.05), (0.64, 0.68)], [(0.45, 0.40), (0.45, 0.99)]],
    "5": [[(0.57, 0.05), (0.15, 0.05, 0.05), (0.11, 0.45, 0.06), (0.34, 0.38), (0.58, 0.58), (0.54, 0.84), (0.28, 0.98), (0.04, 0.82)]],
    "6": [[(0.52, 0.03), (0.20, 0.27), (0.07, 0.56), (0.10, 0.82), (0.33, 0.98), (0.58, 0.78), (0.56, 0.56), (0.34, 0.42), (0.10, 0.62)]],
    "7": [[(0.05, 0.19, 0.05), (0.08, 0.05, 0.05), (0.60, 0.05, 0.06), (0.36, 0.48), (0.26, 0.99)]],
    "8": [[(0.13, 0.25), (0.16, 0.34), (0.52, 0.60), (0.58, 0.80), (0.33, 0.98), (0.07, 0.80), (0.13, 0.60), (0.48, 0.34), (0.53, 0.17), (0.33, 0.02), (0.12, 0.17), (0.135, 0.27)]],
    "9": [[(0.56, 0.38), (0.32, 0.58), (0.10, 0.44), (0.08, 0.22), (0.33, 0.02), (0.56, 0.18), (0.59, 0.44), (0.46, 0.73), (0.14, 0.97)]],
}


def road(stroke):
    """꺾이는 점들을 촘촘한 길로: 모서리마다 조금씩 둥글린다"""
    pts = [np.array(p[:2], float) for p in stroke]
    ease = [p[2] if len(p) > 2 else 0.30 for p in stroke]
    out = [pts[0]]
    for i in range(1, len(pts) - 1):
        a, b, c = pts[i - 1], pts[i], pts[i + 1]
        before, after = b + (a - b) * ease[i], b + (c - b) * ease[i]
        for t in np.linspace(0, 1, 14):
            out.append((1 - t) ** 2 * before + 2 * t * (1 - t) * b + t * t * after)
    out.append(pts[-1])
    dense = []
    for a, b in zip(out[:-1], out[1:]):
        n = max(1, int(np.hypot(*(b - a)) * 220))
        dense += [a + (b - a) * k / n for k in range(n)]
    return np.array(dense + [out[-1]])


def width_of(strokes):
    xs = np.concatenate([road(s)[:, 0] for s in strokes])
    return xs.min(), xs.max()


def bake(strokes):
    w, h = CELL[0] * OVER, CELL[1] * OVER
    cap = CAP * OVER
    lo, hi = width_of(strokes)
    left, top = w / 2 - (lo + hi) / 2 * cap, (h - cap) / 2
    wide, thin, lean = NIB
    u = np.array([np.cos(lean), -np.sin(lean)]) * wide / 2 * cap
    v = np.array([np.sin(lean), np.cos(lean)]) * thin / 2 * cap
    nib = [u + v, u - v, -u - v, -u + v]
    shape = np.zeros((h, w), np.uint8)
    turn = np.full((h, w), 2.0, np.float32)
    lengths = [len(road(s)) for s in strokes]
    done = 0
    for stroke in strokes:
        path = road(stroke) * cap + (left, top)
        for i in range(0, len(path) - 1, 2):
            a, b = path[i], path[min(i + 2, len(path) - 1)]
            corners = np.array([a + n for n in nib] + [b + n for n in nib])
            x0, y0 = np.floor(corners.min(0)).astype(int) - 1
            x1, y1 = np.ceil(corners.max(0)).astype(int) + 2
            bit = Image.new("L", (x1 - x0, y1 - y0))
            pen = ImageDraw.Draw(bit)
            for n in range(4):  # 네 변이 훑은 자리와 두 끝을 모두 칠하면 볼록한 자국이 된다
                m = (n + 1) % 4
                pen.polygon([tuple(p - (x0, y0)) for p in (a + nib[n], b + nib[n], b + nib[m], a + nib[m])], fill=255)
            for end in (a, b):
                pen.polygon([tuple(end + n - (x0, y0)) for n in nib], fill=255)
            mark = np.asarray(bit) > 0
            ys, xs = slice(y0, y1), slice(x0, x1)
            fresh = mark & (turn[ys, xs] > 1.5)
            turn[ys, xs][fresh] = (done + i) / sum(lengths)
            shape[ys, xs][mark] = 255
        done += len(path)
    solid = shape > 0
    # 펜이 지나간 차례를 글자 밖으로도 번지게 해 줄일 때 가장자리에서 섞이지 않게
    rows, cols = distance_transform_edt(~solid, return_distances=False, return_indices=True)
    turn = turn[rows, cols]
    deep = np.clip(distance_transform_edt(solid) / (FULL * cap), 0, 1)
    small = lambda a: np.asarray(Image.fromarray(a.astype(np.float32)).resize(CELL, Image.BOX))
    ink = small(solid * 1.0)
    halo = np.clip(gaussian_filter(ink, 5) * 0.75 + gaussian_filter(ink, 14) * 0.85, 0, 1)
    edge = np.minimum(1, np.minimum.reduce([np.arange(CELL[0])[None, :] + np.zeros((CELL[1], 1)), np.arange(CELL[0])[None, ::-1] + np.zeros((CELL[1], 1)),
                                            np.arange(CELL[1])[:, None] + np.zeros((1, CELL[0])), np.arange(CELL[1])[::-1, None] + np.zeros((1, CELL[0]))]) / 14)
    return np.dstack([ink, gaussian_filter(small(deep), 1.1), small(turn), halo * edge]), (hi - lo + NIB[0] * np.cos(NIB[2]))


def main():
    sheet = np.zeros((CELL[1] * 2, CELL[0] * 6, 4), np.float32)
    widths = []
    for i, key in enumerate(GLYPHS):
        cell, wide = bake(GLYPHS[key])
        row, col = divmod(i, 6)
        sheet[row * CELL[1]:(row + 1) * CELL[1], col * CELL[0]:(col + 1) * CELL[0]] = cell
        widths.append(round(float(wide), 3))
    # 깊이만 곱게 남기고 나머지는 거칠게 셈해 파일을 작게 (무손실로 싣는 그림이다)
    for channel, steps in ((0, 32), (2, 48), (3, 48)):
        sheet[..., channel] = np.round(sheet[..., channel].clip(0, 1) * steps) / steps
    Image.fromarray((sheet.clip(0, 1) * 255 + 0.5).astype(np.uint8)).save(ROOT / "art/fx/rite_digits.png", optimize=True)
    print("rite_digits.png", sheet.shape[1], "×", sheet.shape[0], "· 너비", widths)


if __name__ == "__main__":
    main()
