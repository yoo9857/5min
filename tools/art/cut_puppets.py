"""신의 축복 의식의 용 · 불사조 · 사자, 용사 강화의 연기 용: 큰 원화를 배경에서 오려 낸다 (그림 생성 없이 계산만): python tools/art/cut_puppets.py

작게 줄여 둔 게임용 그림을 화면 가득 늘리면 흐릿하다 → 원화에서 바로 만든다. 날개 · 꼬리는 게임이 그물로 휘어 움직인다 (game/app/radiance_puppet.gd).
  art/fx/rite_dragon.png    잿불룡의 정면   ← art/raid/raw/_dragon.png
  art/fx/rite_phoenix.png · rite_lion.png   황금 불사조 · 황금 사자   ← art/fx/spirit.png 의 한 칸 (두 배로 키우며 테두리를 다시 세운다)
  art/fx/rite_serpent.png   연기 용의 머리 · 몸통 · 발톱 · 꼬리   ← 같은 그림의 먹으로 그린 용
  art/fx/rite_runes.png     룬 글자 열두 개 (4 × 3)   ← 소환의 룬 마법진 가운데 겹 (art/gacha/circle_mid.png)
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.interpolate import CubicSpline
from scipy.ndimage import binary_dilation, binary_erosion, distance_transform_edt, gaussian_filter, label, map_coordinates, zoom

ROOT = Path(__file__).resolve().parents[2]


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def spread(rgb, solid):
    """불투명한 곳의 색을 바깥으로 번지게 채운다: 반투명한 테두리에 배경의 색이 남지 않는다"""
    rows, cols = distance_transform_edt(~solid, return_distances=False, return_indices=True)
    return rgb[rows, cols]


def save(rgb, alpha, name):
    out = np.dstack([rgb, alpha])
    Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8)).save(ROOT / "art/fx" / name, optimize=True)
    print(name, out.shape[1], "×", out.shape[0])


def dragon():
    a = np.asarray(Image.open(ROOT / "art/raid/raw/_dragon.png").convert("RGB")).astype(np.float32) / 255
    back = np.median(np.concatenate([a[:20].reshape(-1, 3), a[-20:].reshape(-1, 3)]), 0)
    near = np.sqrt(((a - back) ** 2).sum(-1)) < 0.20
    # 배경 = 그림의 바깥에서 이어진 곳 + 뿔 · 날개 사이에 갇힌 배경. 색만 보고 지우면 뿔의 밝은 면과 발톱의 윤이 뜯겨 나간다 (그쪽은 따뜻한 상아색, 배경은 푸른 회색)
    parts, count = label(near)
    outside = np.unique(np.concatenate([parts[0], parts[-1], parts[:, 0], parts[:, -1]]))
    empty = np.isin(parts, outside[outside > 0])
    for i in range(1, count + 1):
        spot = parts == i
        if spot.sum() > 5 and np.mean(a[spot][:, 2] - a[spot][:, 0]) > 0.6 * (back[2] - back[0]):
            empty |= spot
    # 원화의 테두리는 톱니처럼 거칠다: 한 번 뭉갠 뒤 다시 세워 매끈한 선으로 만든다
    alpha = 1 - smooth(gaussian_filter(empty.astype(np.float32), 1.8), 0.02, 0.30)
    solid = binary_erosion(~empty, iterations=3)
    rgb = spread(a, solid)
    keep = gaussian_filter(solid.astype(np.float32), 0.8)[..., None]
    h, w = alpha.shape
    save((a * keep + rgb * (1 - keep))[:h // 4 * 4, :w // 4 * 4], alpha[:h // 4 * 4, :w // 4 * 4], "rite_dragon.png")


def spirit(column, name):
    a = np.asarray(Image.open(ROOT / "art/fx/spirit.png").convert("RGBA").crop((column * 384, 0, column * 384 + 384, 384))).astype(np.float32) / 255
    rgb = spread(a[..., :3], a[..., 3] > 0.9)
    ink = np.stack([zoom(rgb[..., i], 2, order=3) for i in range(3)], -1)
    # 원화의 초록 배경이 비친 가장자리를 금빛으로 되돌린다
    ink[..., 1] = np.minimum(ink[..., 1], 0.66 * ink[..., 0] + 0.34 * ink[..., 2])
    save(ink, smooth(gaussian_filter(zoom(a[..., 3], 2, order=1), 1.6), 0.34, 0.70), name)


def runes():
    """룬 마법진 가운데 겹의 글자 열두 개를 똑바로 세워 한 장씩 오린다. 테두리 · 잔글씨 · 별가루는 버린다"""
    a = np.asarray(Image.open(ROOT / "art/gacha/circle_mid.png").convert("RGBA"))[..., 3].astype(np.float32) / 255
    side, cell = a.shape[0], 128
    heart = np.array([0.4863, 0.4961]) * side
    v, u = np.mgrid[0:cell, 0:cell].astype(np.float32)
    u, v = (u + 0.5) / cell - 0.5, (v + 0.5) / cell - 0.5
    sheet = np.zeros((cell * 3, cell * 4), np.float32)
    for i in range(12):
        turn = i * np.pi / 6
        # 글자가 꼭 30도마다 서 있지는 않다: 한 번 오려 보고 벗어난 만큼 돌려 가운데에 다시 오린다
        for _ in range(4):
            out, along = 0.309 * side - v * 0.150 * side, u * 0.150 * side
            y = heart[0] - np.cos(turn) * out + np.sin(turn) * along
            x = heart[1] + np.sin(turn) * out + np.cos(turn) * along
            far = np.hypot(x - heart[1], y - heart[0]) / side
            clean = map_coordinates(a, [y, x], order=1) * smooth(far, 0.2560, 0.2620) * (1 - smooth(far, 0.3530, 0.3580))
            spots, count = label(clean > 0.45)
            big = np.isin(spots, [k for k in range(1, count + 1) if (spots == k).sum() > 90])
            cols = np.nonzero(big.any(0))[0]
            turn += ((cols.min() + cols.max() + 1) / 2 / cell - 0.5) * 0.150 / 0.309
        keep = gaussian_filter(binary_dilation(big, iterations=5).astype(np.float32), 1.6)
        row, col = divmod(i, 4)
        sheet[row * cell:(row + 1) * cell, col * cell:(col + 1) * cell] = clean * keep
    save(np.ones(sheet.shape + (3,), np.float32), sheet.clip(0, 1), "rite_runes.png")


# 연기 용의 등뼈: 그림을 세 배로 키운 자리 (px), 목에서 꼬리로
SPINE = [(585, 300), (588, 385), (660, 450), (770, 495), (850, 560), (868, 640), (800, 705), (680, 745), (575, 800), (545, 870), (590, 935), (645, 985)]


def serpent():
    """먹으로 그린 용을 날 수 있게 나눈다: 머리 · 곧게 편 몸통 한 바퀴 · 발톱 · 꼬리. 밝기만 남겨 게임이 단계의 빛으로 물들인다 (enhance_serpent)"""
    cell = Image.open(ROOT / "art/fx/spirit.png").convert("RGBA").crop((768, 384, 1152, 768)).resize((1152, 1152), Image.LANCZOS)
    a = np.asarray(cell).astype(np.float32) / 255
    lum, body = a[..., :3].mean(-1), a[..., 3]
    out = np.zeros((848, 1024, 2), np.float32)

    def put(x, y, box, keep=None):
        l, t, r, b = box
        m = body[t:b, l:r].copy()
        if keep is not None:
            v, u = np.mgrid[t:b, l:r].astype(np.float32)
            m *= keep(u, v)
        out[y:y + b - t, x:x + r - l] = np.dstack([spread(lum[t:b, l:r], m > 0.5), m])

    # 머리: 목의 밑동과 앞 발은 뺀다
    put(8, 8, (205, 14, 1140, 344), lambda u, v: 1 - (1 - smooth(u, 680, 800)) * smooth(v - 0.12 * np.abs(u - 610), 246, 296))
    # 발톱: 왼쪽 앞발
    put(520, 356, (276, 434, 600, 640), lambda u, v: (1 - smooth(u + 0.55 * (v - 490), 548, 586)) * (1 - smooth(u, 450, 462) * (1 - smooth(v, 476, 488))))
    # 꼬리의 술
    put(520, 570, (52, 680, 500, 950), lambda u, v: (1 - smooth(u - 0.9 * np.maximum(0, v - 850), 408, 422)) * (1 - smooth(v, 915, 945)))
    # 몸통: 등뼈를 따라 곧게 펴고 (배의 가운데 → 등), 비늘 마디가 이어지게 한 바퀴를 맞춘다
    pts = np.array(SPINE, float)
    long = np.r_[0, np.cumsum(np.hypot(*np.diff(pts, axis=0).T))]
    line = CubicSpline(long, pts)
    walk = np.arange(250, 800)
    at, way = line(walk), line(walk, 1)
    side = np.c_[-way[:, 1], way[:, 0]] / np.hypot(*way.T)[:, None]
    reach = np.arange(-80, 130)
    ys, xs = at[:, 1][:, None] + side[:, 1][:, None] * reach, at[:, 0][:, None] + side[:, 0][:, None] * reach
    flat = map_coordinates(spread(lum, body > 0.5), [ys, xs], order=1)
    # 줄마다 밝은 배의 두 가장자리를 찾아 가운데를 맞춘다: 등뼈를 눈으로 그어 조금씩 어긋나 있다
    pale = gaussian_filter(flat, (9, 2))[:, :140] > 0.52
    ends = np.array([(np.nonzero(row)[0][0], np.nonzero(row)[0][-1]) for row in pale], float)
    ends = np.dstack([gaussian_filter(ends[:, k], 16) for k in range(2)])[0]
    mid, edge = ends.mean(1)[:, None], ends[:, 1][:, None]
    share = np.linspace(0, 1, 80)[None]
    where = np.where(share < 0.44, mid + (edge - mid) * share / 0.44, edge + (share - 0.44) / 0.56 * 62)
    strip = map_coordinates(flat, [np.arange(len(walk))[:, None] + np.zeros_like(where), where], order=1)
    fade = 70
    turn = min(range(400, 480), key=lambda n: np.abs(strip[:fade] - strip[n:n + fade])[:, :34].mean())
    mix = np.linspace(0, 1, fade)[:, None]
    loop = strip[:turn].copy()
    loop[:fade] = strip[turn:turn + fade] * (1 - mix) + strip[:fade] * mix
    half = np.asarray(Image.fromarray(loop).resize((80, 480), Image.LANCZOS))
    around = np.concatenate([half[:, ::-1], half], 1).T
    out[356:516, 8:488] = np.dstack([around, np.ones_like(around)])
    save(np.repeat(out[..., :1], 3, -1), out[..., 1], "rite_serpent.png")


if __name__ == "__main__":
    dragon()
    spirit(0, "rite_lion.png")
    spirit(2, "rite_phoenix.png")
    serpent()
    runes()
