"""용사 도감(가로 캐릭터 화면)의 책 · 물감 단추 · 금박 테 · 봉인 · 채색 아이콘 · 금니 문양을 원본에서 잘라 게임용으로 만든다.

  python tools/art/gen_album.py        # art/collection/raw/album/{book_clean,bars,scroll,slips,wash,plate,seal,icons,gilt,draft,gilt_draft}.png → art/collection/album/*.png

원본은 gen_image.py(--engine codex, --ref book.png)로 뽑았다. 원칙: 종이에 붙인 물건(금속 액자 · 가죽 단추)이 아니라 종이에 칠하고 인쇄한 것 — 두께 · 검은 외곽선 · 그림자가 없다.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "art/collection/raw/album"
OUT = ROOT / "art/collection/album"
# 종이에 칠한 물감 조각: 이름 → (원본, 왼, 위, 오른, 아래)
WASH = {"dye_red": ("bars", 26, 116, 754, 298), "dye_blue": ("bars", 784, 116, 1512, 298), "dye_rest": ("bars", 26, 426, 754, 606),
        "dye_tab": ("bars", 874, 430, 1430, 602), "dye_pill": ("bars", 522, 740, 1012, 908),
        "dye_label": ("wash", 182, 744, 600, 912)}
CELL = 128


def cut(im: Image.Image) -> np.ndarray:
    a = np.asarray(im.convert("RGB")).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    over = g - np.maximum(r, b)
    alpha = 1 - np.clip((over - 40) / 110, 0, 1)
    teal = (b > 60) & (g - b < 70) & (r < 120)
    alpha = np.where(teal, 1, alpha)
    g = np.where(teal, g, np.minimum(g, np.maximum(r, b)))
    return np.dstack([r, g, b, alpha * 255])


def line_only(a: np.ndarray, mask: np.ndarray, wash: float) -> np.ndarray:
    """바탕을 비우고 선만 갈색 잉크로 남긴다 (고르지 않은 탭 · 쉬는 단추). wash = 바탕에 남기는 아주 옅은 물감."""
    out = np.zeros_like(a)
    out[..., :3] = (122, 78, 40)
    out[..., 3] = np.maximum(np.clip(mask, 0, 1) * 235, a[..., 3] * wash)
    return out


def save(a: np.ndarray, name: str) -> None:
    im = Image.fromarray(a.clip(0, 255).astype("uint8"), "RGBA")
    im.save(OUT / f"{name}.png", optimize=True)
    print(name, im.size)


def pages() -> None:
    """책 종이를 글이 읽히게: 얼룩은 줄이고 밝힌다. 가죽 · 금장식 · 종이 가장자리(어두운 곳)는 그대로."""
    a = np.asarray(Image.open(RAW / "book_clean.png").convert("RGBA")).astype(float)
    rgb = a[..., :3]
    calm = np.asarray(Image.fromarray(rgb.astype("uint8")).filter(ImageFilter.GaussianBlur(26))).astype(float)
    paper = np.clip((rgb.mean(2) - 172) / 34, 0, 1) * (rgb[..., 0] - rgb[..., 2] < 110)
    paper = np.asarray(Image.fromarray((paper * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(5))).astype(float)[..., None] / 255
    page = calm * 0.72 + rgb * 0.28
    page = page + (np.array([255.0, 243.0, 214.0]) - page) * 0.5
    a[..., :3] = rgb * (1 - paper) + page * paper
    save(a, "book")


def lively(im: Image.Image, light: float) -> Image.Image:
    """30px 로 줄어도 문장이 보이게 밝기 · 채도를 올린다."""
    alpha = im.getchannel("A")
    out = ImageEnhance.Color(ImageEnhance.Brightness(im.convert("RGB")).enhance(light)).enhance(1.2).convert("RGBA")
    out.putalpha(alpha)
    return out


def grades() -> None:
    """등급 = 밀랍 봉인 (한 장에 넷)."""
    sheet = Image.open(RAW / "seal.png")
    seals = Image.new("RGBA", (CELL * 4, CELL))
    for i, middle in enumerate((203, 580, 955, 1331)):
        im = Image.fromarray(cut(sheet.crop((middle - 160, 78, middle + 160, 398))).clip(0, 255).astype("uint8"), "RGBA")
        seals.paste(lively(im.resize((CELL, CELL), Image.LANCZOS), 1.55 if i == 3 else 1.4), (i * CELL, 0))
    seals.save(OUT / "seals.png", optimize=True)


def washes() -> None:
    for name, (sheet, *box) in WASH.items():
        a = cut(Image.open(RAW / f"{sheet}.png").crop(box))
        ys, xs = np.nonzero(a[..., 3] > 128)
        a = a[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1]
        if name == "dye_rest":
            a = line_only(a, (196 - a[..., :3].mean(2)) / 60 * (a[..., 3] > 250), 0.10)
        elif name == "dye_tab":  # 양 끝의 잎은 아이콘과 부딪힌다 → 바로 옆 바탕으로 덮는다
            high = slice(a.shape[0] // 2 - 16, a.shape[0] // 2 + 17)
            a[high, 20:66] = a[high, 66:112][:, ::-1]
            a[high, -66:-20] = a[high, -112:-66][:, ::-1]
        save(a, name)
        if name == "dye_tab":
            inner = np.zeros(a.shape[:2])
            inner[6:-6, 6:-6] = 1
            line = np.clip((a[..., 0] - a[..., 2] - 10) / 70, 0, 1) * inner
            line = (line + line[:, ::-1]) / 2  # 좌우를 맞추고, 곧은 변은 고르게 편다 (붓결이 남으면 작은 단추에서 삐죽거린다)
            line[:, 66:-66] = line[:, 66:-66].mean(1, keepdims=True)
            save(line_only(a, line * 1.25, 0.0), "dye_tab_off")
            save(short(a, 195, 60), "dye_tag")
            save(short(a, 150, 66), "dye_token")


def short(a: np.ndarray, side: int, seam: int) -> np.ndarray:
    """양 끝만 이어 붙인 짧은 판: 이음새는 서로 녹인다."""
    blend = np.linspace(0, 1, seam)[None, :, None]
    left, right = a[:, :side], a[:, -side:]
    return np.hstack([left[:, :-seam], left[:, -seam:] * (1 - blend) + right[:, :seam] * blend, right[:, seam:]])


def rail() -> None:
    """도감 스크롤바: 홈(긴 줄)과 손잡이. 위아래 끝만 제 모양이고 가운데는 코드가 늘인다."""
    sheet = Image.open(RAW / "scroll.png")
    for name, box in (("dye_rail", (233, 99, 299, 1437)), ("dye_thumb", (670, 99, 834, 1437))):
        a = cut(sheet.crop(box))
        ys, xs = np.nonzero(a[..., 3] > 128)
        im = Image.fromarray(a[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1].clip(0, 255).astype("uint8"), "RGBA")
        im.resize((im.width // 2, im.height // 2), Image.LANCZOS).save(OUT / f"{name}.png", optimize=True)


def slips() -> None:
    """정렬 목록의 종이 쪽지 · 강화 결과 띠 (남색 = 성공, 붉은색 = 모자람)."""
    sheet = Image.open(RAW / "slips.png")
    for name, box, k in (("dye_slip", (54, 186, 520, 805), 0.55), ("dye_band", (536, 248, 1497, 454), 0.75), ("dye_band_red", (536, 568, 1497, 774), 0.75)):
        a = cut(sheet.crop(box))
        ys, xs = np.nonzero(a[..., 3] > 128)
        im = Image.fromarray(a[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1].clip(0, 255).astype("uint8"), "RGBA")
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
        im.save(OUT / f"{name}.png", optimize=True)
        print(name, im.size)


def emblems(raw: str, rows: int, name: str) -> None:
    """한 장에 4열로 놓인 아이콘을 같은 크기 칸으로."""
    ink = Image.open(RAW / f"{raw}.png")
    w, h = ink.width / 4, ink.height / rows
    sheet = Image.new("RGBA", (CELL * 4, CELL * rows))
    for i in range(4 * rows):
        a = cut(ink.crop((int(i % 4 * w), int(i // 4 * h), int((i % 4 + 1) * w), int((i // 4 + 1) * h))))
        im = Image.fromarray(a.clip(0, 255).astype("uint8"), "RGBA")
        im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 60 else 0).getbbox())
        im.thumbnail((CELL - 6, CELL - 6), Image.LANCZOS)
        sheet.paste(im, (i % 4 * CELL + (CELL - im.width) // 2, i // 4 * CELL + (CELL - im.height) // 2))
    sheet.save(OUT / f"{name}.png", optimize=True)


def draft() -> None:
    """타워 책의 도면: 흰 바탕의 펜 그림에서 잉크만 남긴다 (책 종이가 그대로 비친다). 옅은 남색 보조선은 진하게. 도르래 바퀴는 코드가 돌리므로 따로 뗀다."""
    a = np.asarray(Image.open(RAW / "draft.png").convert("RGB")).astype(float)
    white = np.percentile(a.reshape(-1, 3), 60, axis=0)
    a = np.clip(a / white, 0, 1)
    alpha = 1 - a.min(2)
    blue = a[..., 2] - a[..., 0] > 0.012
    alpha = np.clip((alpha - 0.035) * 1.08, 0, 1)
    raw = 1 - a.min(2)
    alpha = np.where(blue, np.clip((raw - 0.02) * 3.0, 0, 0.62), alpha)
    ink = np.where(blue[..., None], np.array([0.27, 0.36, 0.56]), np.clip((a - (1 - raw[..., None])) / np.maximum(raw[..., None], 1e-3), 0, 1))
    out = np.dstack([ink * 255, alpha * 255])
    x, y, r = 628, 162, 31
    wheel = out[y - r: y + r, x - r: x + r].copy()
    yy, xx = np.mgrid[-r:r, -r:r] + 0.5
    away = np.hypot(xx, yy)
    # 바퀴의 왼쪽은 들보가 덮고 있다 → 오른쪽 반을 반 바퀴 돌려 채운다
    turned = wheel[::-1, ::-1]
    wheel = np.where((xx < 2)[..., None], turned, wheel)
    wheel[..., 3] *= np.clip(r - 1.5 - away, 0, 1)
    im = Image.fromarray(wheel.clip(0, 255).astype("uint8"), "RGBA").resize((CELL, CELL), Image.LANCZOS)
    im.save(OUT / "draft_wheel.png", optimize=True)
    gone = np.hypot(np.arange(a.shape[1])[None, :] - x, np.arange(a.shape[0])[:, None] - y) < r
    gone &= np.arange(a.shape[1])[None, :] > x - 4
    out[..., 3] = np.where(gone, 0, out[..., 3])
    im = Image.fromarray(out.clip(0, 255).astype("uint8"), "RGBA").resize((1100, 1100), Image.LANCZOS)
    im.save(OUT / "draft.png", optimize=True)
    print("draft", im.size)


def ring() -> None:
    """도면의 돌판(기초)을 탑 부품 그림이 내려다본 각도로 편다: 윗면만 세로로 늘이고 옆면의 두께는 거의 그대로 둔다."""
    cx, cy, wide, deep = 538.5, 993.5, 226.5, 53.5  # draft.png 에서 윗면 바깥 타원의 가운데 · 반지름 (px)
    ratio, side, left, right, fine, scale = 0.36, 1.15, 286, 792, 3, 1.6
    a = np.asarray(Image.open(OUT / "draft.png").convert("RGBA")).astype(np.float32).copy()
    a[1040:, :335, 3] = a[1072:, :, 3] = a[:930, :, 3] = 0  # 곁의 삼각자 · 돌판 바깥
    a[a[..., 2] > a[..., 0] + 4, 3] = 0  # 남색 중심선
    a[..., :3] *= a[..., 3:] / 255
    def resize(im: np.ndarray, size: tuple) -> np.ndarray:
        return np.stack([np.asarray(Image.fromarray(im[..., c].astype(np.float32)).resize(size, Image.LANCZOS)) for c in range(4)], -1)
    big = resize(a, (a.shape[1] * fine, a.shape[0] * fine))
    grow = ratio * wide / deep
    w, top, low = right - left, int(deep * grow + 8), int(deep * grow + (1072 - cy - deep) * side + 8)
    x, y = np.meshgrid((np.arange(w * fine) + 0.5) / fine + left, (np.arange((top + low) * fine) + 0.5) / fine - top)
    edge = deep * np.sqrt(np.clip(1 - ((x - cx) / wide) ** 2, 0, 1))
    sx, sy = x * fine, (np.where(y <= edge * grow, y / grow, edge + (y - edge * grow) / side) + cy) * fine
    ix, iy = np.clip(sx.astype(int), 0, big.shape[1] - 2), np.clip(sy.astype(int), 0, big.shape[0] - 2)
    fx, fy = (sx - ix)[..., None], np.clip(sy - iy, 0, 1)[..., None]
    out = (big[iy, ix] * (1 - fx) + big[iy, ix + 1] * fx) * (1 - fy) + (big[iy + 1, ix] * (1 - fx) + big[iy + 1, ix + 1] * fx) * fy
    out = resize(out, (int(w * scale), int((top + low) * scale)))
    alpha = np.clip(out[..., 3:], 0, 255)
    rgb = np.where(alpha > 1, out[..., :3] * 255 / np.maximum(alpha, 1), [74, 44, 23])
    Image.fromarray(np.concatenate([rgb.clip(0, 255), alpha], -1).astype("uint8")).save(OUT / "draft_ring.png", optimize=True)


def parts() -> None:
    """타워 책의 작은 부품 그림 한 장: 위 절반 = 채색, 아래 절반 = 도면의 잉크 그림 (아직 없는 부품). 칸의 차례 = art/parts/parts.json 의 차례.
    큰 원본을 카드마다 줄여 쓰면 테두리가 거칠고, 부위를 처음 열 때 열세 장을 읽느라 멈칫한다. 부품 그림을 바꾸면 다시 돌린다."""
    import json
    side, columns = 144, 8
    folder = ROOT / "art/parts"
    meta = json.loads((folder / "parts.json").read_text(encoding="utf-8"))
    rows = -(-len(meta) // columns)
    sheet = Image.new("RGBA", (side * columns, side * rows * 2))
    for i, part in enumerate(meta.values()):
        files = part["files"]
        im = Image.open(folder / files[min(1, len(files) - 1)]).convert("RGBA")
        im.thumbnail((side - 8, side - 8), Image.LANCZOS)
        for half, small in enumerate((im, pencil(im))):
            at = (i % columns * side + (side - small.width) // 2, (i // columns + rows * half) * side + (side - small.height) // 2)
            sheet.paste(small, at)
    sheet.save(OUT / "parts.png", optimize=True)
    print("parts", sheet.size, len(meta))


def pencil(im: Image.Image) -> Image.Image:
    """채색 그림 → 남색 펜 선 (game/ui/draft_ink.gdshader 의 dye = 0 과 같은 말)."""
    a = np.asarray(im).astype(float)
    alpha = a[..., 3:] / 255
    light = (a[..., :3] @ np.array([0.30, 0.59, 0.11])) / 255
    flat = light * alpha[..., 0] + (1 - alpha[..., 0])
    flat = np.asarray(Image.fromarray((flat * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(1.2))).astype(float) / 255
    dy, dx = np.gradient(flat, 1.0)
    line = np.clip((np.hypot(dx, dy) * 3.2 - 0.10) / 0.34, 0, 1)
    line = np.maximum(line, 1 - np.clip((light - 0.05) / 0.19, 0, 1))[..., None]
    bare = np.array([252.0, 243.0, 223.0]) * 0.86 + a[..., :3] * 0.14
    out = bare + (np.array([43.0, 64.0, 107.0]) - bare) * line * 0.92
    return Image.fromarray(np.dstack([out, a[..., 3] * (0.80 + 0.20 * line[..., 0])]).clip(0, 255).astype("uint8"), "RGBA")


def bonds() -> None:
    """탑 뒤 종이에 찍히는 조합 그림 한 장 (game/app/pages/tower_bond.gd): 검은 바탕의 원화에서 바탕을 걷어 내고, 어두운 곳은 갈색 잉크로 돌린다. 칸의 차례 = combo_fx.gd 의 MOTIFS."""
    from scipy import ndimage
    side, columns = 312, 4
    spots = [(154, 155, 166), (473, 154, 143), (788, 157, 172), (1100, 154, 163), (157, 465, 155), (472, 465, 144), (788, 464, 143), (1098, 465, 164),
             (158, 776, 174), (472, 777, 151), (784, 776, 149), (1098, 777, 170), (158, 1089, 145)]
    raw = np.asarray(Image.open(ROOT / "art/collection/raw/combo_illuminations.png").convert("RGB")).astype(float) / 255
    sheet = Image.new("RGBA", (side * columns, side * -(-len(spots) // columns)))
    for i, (x, y, reach) in enumerate(spots):
        half = 157
        a = np.zeros((half * 2, half * 2, 3))
        top, left = max(0, y - half), max(0, x - half)
        piece = raw[top:min(raw.shape[0], y + half), left:min(raw.shape[1], x + half)]
        a[top - y + half:top - y + half + piece.shape[0], left - x + half:left - x + half + piece.shape[1]] = piece
        glow = a.max(axis=2)
        body = np.pad(glow > 0.30, 12)
        body = ndimage.binary_closing(body, iterations=4)[12:-12, 12:-12]
        names, count = ndimage.label(~body)
        body |= np.isin(names, 1 + np.flatnonzero(ndimage.sum_labels(np.ones_like(names), names, np.arange(1, count + 1)) < 90))
        solid = ndimage.gaussian_filter(ndimage.binary_erosion(body).astype(float), 0.9)
        alpha = np.maximum(np.clip((glow - 0.10) / 0.70, 0, 1) ** 1.2, solid)
        names, count = ndimage.label(alpha > 0.10)
        sizes = ndimage.sum_labels(np.ones_like(names), names, np.arange(1, count + 1))
        alpha *= np.isin(names, 1 + np.flatnonzero(sizes > 60))
        paint = a / np.maximum(np.maximum(glow, 0.0), 0.02)[..., None] * np.clip(glow / np.maximum(alpha, 0.05), 0, 1)[..., None]
        light = paint @ np.array([0.30, 0.59, 0.11])
        ink = (1 - np.clip((light - 0.04) / 0.26, 0, 1))[..., None]
        paint = paint * (1 - ink * 0.9) + np.array([0.30, 0.17, 0.09]) * ink * 0.9
        im = Image.fromarray((np.dstack([paint, alpha]) * 255).clip(0, 255).astype("uint8"), "RGBA")
        fit = (side * 0.5 - 6) / reach
        im = im.resize((round(im.width * fit), round(im.height * fit)), Image.LANCZOS)
        at = (side - im.width) // 2
        cell = Image.new("RGBA", (side, side))
        cell.paste(im, (at, at))
        sheet.paste(cell, (i % columns * side, i // columns * side))
    sheet.save(OUT / "bonds.png", optimize=True)
    print("bonds", sheet.size, len(spots))


def gilt_plan() -> None:
    """금니 문양 셋째 줄: 조립(망치) · 추천(컴퍼스) · 되돌리기 · 도면."""
    emblems("gilt_draft", 1, "dye_gilt_row")
    row = Image.open(OUT / "dye_gilt_row.png")
    top = Image.open(OUT / "dye_gilt.png").crop((0, 0, CELL * 4, CELL * 2))
    sheet = Image.new("RGBA", (CELL * 4, CELL * 3))
    sheet.paste(top, (0, 0))
    sheet.paste(row, (0, CELL * 2))
    sheet.save(OUT / "dye_gilt.png", optimize=True)
    (OUT / "dye_gilt_row.png").unlink()


def fibre() -> None:
    """이음매 없는 종이결 (셰이더 collection_print): r = 넓은 얼룩, g = 종이 알갱이, b = 긴 붓결."""
    n = 256
    rng = np.random.default_rng(11)

    def noise(fx: float, fy: float) -> np.ndarray:
        wave = np.fft.fft2(rng.normal(size=(n, n)))
        y, x = np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n, indexing="ij")
        out = np.fft.ifft2(wave * np.exp(-((x / fx) ** 2 + (y / fy) ** 2))).real
        lo, hi = np.percentile(out, (1, 99))
        return np.clip((out - lo) / (hi - lo), 0, 1)

    r = noise(7, 7) * 0.7 + noise(22, 22) * 0.3
    g = noise(70, 70) * 0.6 + noise(28, 28) * 0.4
    b = noise(4, 60) * 0.75 + noise(9, 110) * 0.25
    Image.fromarray((np.dstack([r, g, b]) * 255).astype("uint8"), "RGB").save(OUT / "fibre.png")


def stroke() -> None:
    """능력치 밑줄의 붓 자국 (흰색, 코드가 색을 입힌다): 고르지 않은 가장자리, 끝에서 갈라지는 마른 붓."""
    w, h = 1024, 32
    rng = np.random.default_rng(11)
    def noise(n: int, high: float) -> np.ndarray:
        return np.interp(np.arange(w), np.linspace(0, w, n), rng.uniform(-high, high, n))
    y = np.arange(h)[:, None]
    top, low = 6 + noise(60, 1.7), 26 + noise(60, 1.7)
    a = np.clip(y - top + 0.5, 0, 1) * np.clip(low - y + 0.5, 0, 1)
    hair = np.interp(np.arange(h), np.linspace(0, h, 11), rng.uniform(0, 1, 11))[:, None]
    dry = np.clip((np.arange(w) - (w - 118)) / 118, 0, 1)
    a = a * np.clip((1.12 - dry - hair * 0.75 * (dry > 0)) * 5, 0, 1) * np.clip(np.arange(w) / 5, 0, 1)
    out = np.full((h, w, 4), 255.0)
    out[..., 3] = a * 255 * (0.9 + noise(140, 0.1))
    Image.fromarray(out.clip(0, 255).astype("uint8"), "RGBA").save(OUT / "stroke.png", optimize=True)


def main() -> None:
    fibre()
    pages()
    grades()
    washes()
    stroke()
    rail()
    slips()
    plate = Image.open(RAW / "plate.png").convert("RGB")
    plate.resize((720, round(plate.height * 720 / plate.width)), Image.LANCZOS).save(OUT / "plate.jpg", quality=90)
    emblems("icons", 3, "dye_icons")
    emblems("gilt", 2, "dye_gilt")
    gilt_plan()
    draft()
    ring()
    parts()
    bonds()


if __name__ == "__main__":
    main()
