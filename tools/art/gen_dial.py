"""긴 밤의 돌시계 그림 (game/battle/night_dial.gd): 시각 하나만큼의 돌 띠 · 황금 바늘 · 로마 숫자.
돌은 숲 광장 그림(art/terrain/forest/raw/plaza.png)의 고리를 곧게 편 것이고, 청동과 금은 모양에서 두께를 재어 빛을 계산해 새긴다.
생성 엔진을 쓰지 않으므로 언제 돌려도 같은 그림이 나온다.   python tools/art/gen_dial.py"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).parent))
from gen_terrain import ROOT, VRAM_IMPORT, ashen, wither, write_import  # noqa: E402

OUT = ROOT / "art/terrain/battlefield"
PLAZA = ROOT / "art/terrain/forest/raw/plaza.png"
W, H = 1024, 472
GOLD = [(0.0, (44, 22, 16)), (0.28, (112, 62, 24)), (0.55, (196, 132, 48)), (0.80, (247, 205, 104)), (1.0, (255, 246, 206))]
BRONZE = [(0.0, (30, 19, 20)), (0.35, (84, 54, 34)), (0.65, (146, 100, 54)), (0.88, (198, 152, 88)), (1.0, (232, 202, 142))]


def noise(shape, cell, seed):
    """가로로 이어지는 부드러운 잡음 0 ~ 1"""
    rng = np.random.default_rng(seed)
    rows, cols = max(2, shape[0] // cell + 2), max(2, round(shape[1] / cell))
    grid = rng.random((rows, cols))
    y, x = np.mgrid[0:shape[0], 0:shape[1]]
    return ndimage.map_coordinates(grid, [y / cell, x / shape[1] * cols], order=3, mode="grid-wrap").clip(0, 1)


def ramp(value, stops):
    at = [s for s, _ in stops]
    return np.stack([np.interp(value, at, [c[k] for _, c in stops]) for k in range(3)], -1)


def forge(mask, bevel, stops, seed, wear=0.16):
    """모양 → 모서리가 둥근 금속: 가장자리에서 잰 두께의 기울기에 왼쪽 위의 빛을 비춘다"""
    solid = mask > 0.5
    depth = np.minimum(ndimage.distance_transform_edt(solid), bevel) / bevel
    height = ndimage.gaussian_filter(np.sqrt(depth * (2 - depth)), bevel * 0.16) * bevel
    height += noise(mask.shape, 9, seed) * bevel * 0.10
    gy, gx = np.gradient(height)
    normal = np.stack([-gx, -gy, np.ones_like(gx) * 0.85], -1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    light = np.array([-0.50, -0.62, 0.60])
    shade = normal @ (light / np.linalg.norm(light))
    value = 0.12 + 0.72 * np.clip(shade, 0, 1) + 0.55 * np.clip(shade, 0, 1) ** 14
    value -= wear * (noise(mask.shape, 26, seed + 1) > 0.60) * noise(mask.shape, 7, seed + 2)
    return ramp(np.clip(value, 0, 1), stops), ndimage.gaussian_filter(mask, 0.7)


def over(base, color, alpha):
    return base * (1 - alpha[..., None]) + color * alpha[..., None]


def drop(base, mask, blur, move, dark):
    """물건 밑의 그늘"""
    shade = ndimage.shift(ndimage.gaussian_filter(mask, blur), move, mode="nearest")
    return base * (1 - dark * shade[..., None])


def drawn(draw, size=(W, H), scale=3):
    im = Image.new("L", (size[0] * scale, size[1] * scale))
    draw(ImageDraw.Draw(im), scale)
    return np.asarray(im.resize(size, Image.LANCZOS), np.float64) / 255


def unwrap():
    """광장의 바깥 고리 → 곧은 띠. 두 줄의 돌과 새김무늬 한 줄이 들어온다"""
    src = ashen(wither(Image.open(PLAZA).convert("RGB").resize((1254, 1254), Image.LANCZOS)), 1.0)
    a = np.asarray(src.convert("RGB"), np.float64)
    c = 627.0
    over_px = 90
    arc = 2 * np.pi / 5.0
    v = np.linspace(0.945, 0.470, H)[:, None] * c
    u = (np.arange(W + over_px) / W * arc + 0.33)[None, :]
    rows = [ndimage.map_coordinates(a[..., k], [c + v * np.sin(u), c + v * np.cos(u)], order=3) for k in range(3)]
    band = np.stack(rows, -1)
    mix = np.linspace(0, 1, over_px)[None, :, None]
    out = band[:, :W].copy()
    out[:, :over_px] = band[:, W:] * (1 - mix) + band[:, :over_px] * mix
    return out.clip(0, 255)


def band():
    rock = unwrap()
    lum = rock @ np.array([0.3, 0.59, 0.11]) / 255
    detail = lum - ndimage.gaussian_filter(lum, 60, mode=("nearest", "wrap"))
    tone = np.clip(0.30 + 1.15 * detail + 0.10 * (noise((H, W), 90, 3) - 0.5), 0.02, 1)
    paint = ramp(tone, [(0.0, (14, 12, 20)), (0.18, (40, 37, 50)), (0.34, (74, 70, 86)), (0.55, (116, 110, 122)), (1.0, (196, 186, 184))])
    # 금: 굵은 금에서 가는 금이 갈라진다
    rng = np.random.default_rng(11)

    def cracks(d, s):
        for start in [(130, 90), (300, 380), (720, 70), (880, 330)]:
            x, y, way = *start, rng.random() * 6.28
            for part in range(34):
                nx, ny = x + np.cos(way) * 9, y + np.sin(way) * 9
                d.line([(x * s, y * s), (nx * s, ny * s)], fill=255, width=max(1, int(s * (2.6 - part * 0.06))))
                x, y, way = nx, ny, way + rng.normal(0, 0.42)
    crack = drawn(cracks)
    paint = over(paint, np.array([10, 8, 15.0]), crack * 0.85)
    paint += np.roll(crack, (1, 2), (0, 1))[..., None] * 16

    # 청동 줄 둘씩 · 분침 자리의 징 · 숫자가 놓일 둥근 판의 테
    y0, y1 = H * 0.135, H * 0.865

    def lines(d, s):
        for y in (y0, y1):
            d.rectangle([0, (y - 5.5) * s, W * s, (y + 5.5) * s], fill=255)
            y += 14 if y < H / 2 else -14
            d.rectangle([0, (y - 1.6) * s, W * s, (y + 1.6) * s], fill=255)
    worn = (noise((H, W), 34, 21) * 0.6 + noise((H, W), 12, 22) * 0.4) > 0.26
    inlay = drawn(lines) * worn

    def studs(d, s):
        for k in range(5):
            x = ((k + 0.5) / 5.0 + 0.0) * W
            if k == 2:
                continue
            for y in (y0, y1):
                d.polygon([((x + px) * s, (y + py) * s) for px, py in [(-17, 0), (0, -17), (17, 0), (0, 17)]], fill=255)
            d.rounded_rectangle([(x - 5) * s, (H * 0.36) * s, (x + 5) * s, (H * 0.64) * s], radius=5 * s, fill=255)
    stud = drawn(studs)
    cx, cy, r = W / 2, H / 2, H * 0.315

    def ring(inner, outer):
        return drawn(lambda d, s: (d.ellipse([(cx - outer) * s, (cy - outer) * s, (cx + outer) * s, (cy + outer) * s], fill=255),
                                   d.ellipse([(cx - inner) * s, (cy - inner) * s, (cx + inner) * s, (cy + inner) * s], fill=0)))
    plate = ring(0, r)
    paint = drop(paint, ring(0, r + 14), 13, (9, 7), 0.75)
    face = np.clip(0.20 + 0.75 * detail + 0.12 * (noise((H, W), 40, 5) - 0.5), 0, 1)
    paint = over(paint, ramp(face, [(0.0, (12, 11, 19)), (0.25, (46, 42, 58)), (0.6, (92, 86, 100)), (1.0, (150, 142, 146))]), plate)
    rim = np.maximum(ring(r - 1, r + 13), ring(r - 17, r - 11))
    for mask, bevel, seed in [(inlay, 5, 31), (stud, 8, 41), (rim, 7, 51)]:
        paint = drop(paint, mask, 3.2, (3, 2), 0.7)
        metal, alpha = forge(mask, bevel, BRONZE, seed)
        paint = over(paint, metal, alpha)

    # 양 끝은 흙에 잠긴다: 돌 모서리가 울퉁불퉁하게 끊기고 흙이 앉는다
    y = np.arange(H)[:, None] / H
    edge = np.minimum(y, 1 - y)
    ragged = edge + 0.055 * (noise((H, W), 46, 61) - 0.5) + 0.030 * (noise((H, W), 13, 62) - 0.5)
    alpha = np.clip((ragged - 0.022) / 0.016, 0, 1)
    soil = np.clip((0.115 - ragged + 0.05 * noise((H, W), 9, 63)) / 0.08, 0, 1)
    paint = over(paint, np.array([33, 23, 27.0]) * (0.7 + 0.7 * noise((H, W), 8, 64))[..., None], soil * 0.86)
    drift = np.clip((noise((H, W), 120, 71) * 0.65 + noise((H, W), 24, 72) * 0.35 - 0.60) / 0.13, 0, 1) * (1 - plate)
    paint = over(paint, np.array([42, 29, 32.0]) * (0.7 + 0.6 * noise((H, W), 7, 73))[..., None], drift * 0.62)
    save(np.dstack([paint, alpha * 255]), "dial_band")


def hand():
    """별 모양 축 · 덩굴이 감긴 가는 자루 · 초승달 · 속을 뚫은 잎 모양 날"""
    size = (1024, 192)
    m = 96.0

    def shape(d, s):
        def put(points, fill=255):
            d.polygon([(x * s, y * s) for x, y in points], fill=fill)

        def disc(x, y, r, fill=255):
            d.ellipse([(x - r) * s, (y - r) * s, (x + r) * s, (y + r) * s], fill=fill)
        star = []
        for k in range(16):
            a = k * np.pi / 8
            r = 60 if k % 4 == 0 else (40 if k % 2 == 0 else 26)
            star.append((72 + r * np.cos(a), m + r * np.sin(a)))
        put(star)
        disc(72, m, 33), disc(72, m, 21, 0), disc(72, m, 12)
        put([(100, m - 9), (560, m - 6), (560, m + 6), (100, m + 9)])
        for way in (-1, 1):
            vine = [(x, m + way * (26 * np.sin((x - 150) / 330 * np.pi * 2.5) * np.sin((x - 150) / 330 * np.pi) ** 0.5)) for x in np.linspace(150.5, 479.5, 90)]
            for (x, y), (x2, y2) in zip(vine, vine[1:]):
                d.line([(x * s, y * s), (x2 * s, y2 * s)], fill=255, width=int(6 * s))
            for x, y in vine[8::13]:
                put([(x - 11, y), (x, y - 7), (x + 13, y + way * 3), (x, y + 7)])
        for x in (150, 480):
            disc(x, m, 15)
        disc(590, m, 62), disc(612, m, 53, 0)
        put([(560, m - 6), (700, m - 6), (700, m + 6), (560, m + 6)])
        put([(520, m), (545, m - 14), (572, m), (545, m + 14)])
        blade = [(680, m)] + [(680 + 330 * t, m - 58 * np.sin(np.pi * t ** 0.62) * (1 - 0.35 * t)) for t in np.linspace(0.02, 1, 40)]
        put(blade + [(x, 2 * m - y) for x, y in blade[::-1]])
        for way in (-1, 1):
            hole = [(712 + 190 * t, m + way * (7 + 27 * np.sin(np.pi * t ** 0.7) * (1 - 0.45 * t))) for t in np.linspace(0, 1, 30)]
            put(hole + [(x, m + way * 6) for x, _ in hole[::-1]], 0)
    mask = drawn(shape, size, 4)
    metal, alpha = forge(mask, 9, GOLD, 81, 0.10)
    outline = np.clip(ndimage.gaussian_filter(ndimage.grey_dilation(mask, size=(7, 7)), 0.8), 0, 1)
    paint = over(np.zeros((*mask.shape, 3)) + np.array([34, 17, 16.0]), metal, alpha)
    save(np.dstack([paint, outline * 255]), "dial_hand")


def numerals(cell=128):
    """로마 숫자 열둘 (XII · I … XI, 4 x 3칸). 빨강 = 새김, 초록 = 그 둘레의 번짐. 끌로 새긴 모양이라 글꼴을 쓰지 않는다"""
    names = ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
    wide = {"I": 0.17, "V": 0.40, "X": 0.42}
    big = cell * 4
    sheet = Image.new("RGB", (cell * 4, cell * 3))
    for n, name in enumerate(names):
        im = Image.new("L", (big, big))
        d = ImageDraw.Draw(im)
        total = sum(wide[c] for c in name)
        k = min(1.0, 0.92 / total)
        x = 0.5 - total * k / 2

        def bar(x0, y0, x1, y1, w0, w1):
            d.polygon([((x0 - w0) * big, y0 * big), ((x0 + w0) * big, y0 * big), ((x1 + w1) * big, y1 * big), ((x1 - w1) * big, y1 * big)], fill=255)

        def serif(at, y, w):
            d.polygon([((at - w) * big, (y - 0.018) * big), ((at + w) * big, (y - 0.018) * big),
                       ((at + w * 0.8) * big, (y + 0.018) * big), ((at - w * 0.8) * big, (y + 0.018) * big)], fill=255)
        for c in name:
            w = wide[c] * k
            m = x + w / 2
            legs = {"I": [(0, 0, 0.036, 0.036)], "V": [(-0.36, 0, 0.042, 0.028), (0.36, 0, 0.022, 0.022)],
                    "X": [(-0.36, 0.36, 0.042, 0.042), (0.36, -0.36, 0.020, 0.020)]}[c]
            for a, b, w0, w1 in legs:
                bar(m + a * w, 0.20, m + b * w, 0.80, w0 * k, w1 * k)
                serif(m + a * w, 0.20, 0.075 * k)
                if c != "V":
                    serif(m + b * w, 0.80, 0.075 * k)
            x += w
        cut = im.resize((cell, cell), Image.LANCZOS)
        glow = im.filter(ImageFilter.GaussianBlur(big * 0.045)).resize((cell, cell), Image.LANCZOS).point(lambda v: min(255, int(v * 1.5)))
        sheet.paste(Image.merge("RGB", (cut, glow, Image.new("L", (cell, cell)))), (n % 4 * cell, n // 4 * cell))
    sheet.save(OUT / "dial_numerals.png")
    write_import(OUT / "dial_numerals.png", VRAM_IMPORT.replace("high_quality=false", "high_quality=true"))


def save(a, name):
    Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(OUT / f"{name}.png")
    write_import(OUT / f"{name}.png", VRAM_IMPORT.replace("high_quality=false", "high_quality=true"))
    print(f"  {name}: {a.shape[1]}x{a.shape[0]}")


if __name__ == "__main__":
    band()
    hand()
    numerals()
