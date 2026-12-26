"""로비 [가이드] 바로 가기 그림: 도감 책 그림(art/collection/album/book.png)을 비스듬히 세우고 별과 붉은 갈피를 얹는다.
새로 그리지 않고 게임에 있는 손그림을 오려 쓴다.   python tools/art/guide_icon.py"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SIDE = 152
BIG = 1216
OUTLINE = (52, 28, 16)


def warp(src: Image.Image, corners: list[tuple[float, float]]) -> Image.Image:
    """네 귀퉁이를 옮긴 그림 (왼위 · 오른위 · 오른아래 · 왼아래)"""
    w, h = src.size
    rows = []
    for (x, y), (u, v) in zip(corners, [(0, 0), (w, 0), (w, h), (0, h)]):
        rows.append([x, y, 1, 0, 0, 0, -u * x, -u * y])
        rows.append([0, 0, 0, x, y, 1, -v * x, -v * y])
    goal = np.array([0, 0, w, 0, w, h, 0, h], float)
    k = np.linalg.solve(np.array(rows, float), goal)
    return src.transform((BIG, BIG), Image.PERSPECTIVE, k, Image.BICUBIC)


def ink_lines(book: Image.Image) -> Image.Image:
    """작은 크기에서도 글이 적힌 책으로 보이게 굵은 잉크 줄을 적는다"""
    from PIL import ImageDraw

    page = book.copy()
    draw = ImageDraw.Draw(page)
    for i, length in enumerate([0.27, 0.24, 0.27, 0.19]):
        y = int(book.height * (0.24 + i * 0.15))
        draw.line([(int(book.width * 0.10), y), (int(book.width * (0.10 + length)), y)], fill=(139, 98, 56, 235), width=40)
    return page


def main() -> None:
    book = ink_lines(Image.open(ROOT / "art/collection/album/book.png").convert("RGBA"))
    art = warp(book, [(60, 330), (1110, 170), (1180, 900), (150, 1080)])
    star = Image.open(ROOT / "art/story/star_on.png").convert("RGBA").resize((470, 470), Image.LANCZOS).rotate(-8, Image.BICUBIC, expand=True)
    art.alpha_composite(star, (650, 300))
    alpha = art.getchannel("A")
    rim = alpha.filter(ImageFilter.MaxFilter(23)).filter(ImageFilter.GaussianBlur(3))
    out = Image.new("RGBA", (BIG, BIG), OUTLINE + (0,))
    out.putalpha(rim)
    out.alpha_composite(art)
    box = out.getbbox()
    side = max(box[2] - box[0], box[3] - box[1])
    cx, cy = (box[0] + box[2]) // 2, (box[1] + box[3]) // 2
    pad = side // 2 + side // 40
    whole = Image.new("RGBA", (pad * 2, pad * 2), OUTLINE + (0,))
    whole.paste(out.crop(box), (pad - (cx - box[0]), pad - (cy - box[1])))
    small = whole.resize((SIDE, SIDE), Image.LANCZOS)
    target = ROOT / "art/ui/shortcuts/guide.png"
    small.save(target, optimize=True)
    print(target, small.size, target.stat().st_size)


if __name__ == "__main__":
    main()
