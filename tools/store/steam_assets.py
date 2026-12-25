"""스팀 상점 · 라이브러리 그림을 키 아트와 언어별 로고로 만든다 (새 그림을 생성하지 않는다). 규격과 쓰는 곳은 docs/STEAM.md.

  python tools/store/steam_assets.py      → store/steam/<언어>/*.png + store/steam/common/*.png + store/steam/sheet_<언어>.jpg (한눈에 보기)
"""
import sys
from pathlib import Path
from PIL import Image, ImageFilter

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "store/steam"
WIDE = ROOT / "store/web_kv/final/kv_wide.png"
TALL = ROOT / "store/web_kv/final/kv_tall.png"
LOGO = {"ko": "art/app/logo_ko.png", "en": "art/app/raw/logo_en.png", "ja": "art/app/raw/logo_ja.png", "zh": "art/app/raw/logo_zh.png"}
# 이름: (너비, 높이, 원본, 자를 곳 [가운데 x, 가운데 y, 너비] 비율, 로고 [가운데 x, 가운데 y] 비율, 로고 크기 [너비, 높이] 상한 비율)
ART = {
    "header_capsule": (920, 430, "wide", (0.5, 0.5, 1.0), (0.235, 0.5), (0.45, 0.94)),
    "small_capsule": (462, 174, "wide", (0.62, 0.47, 0.76), (0.27, 0.5), (0.52, 1.0)),
    "main_capsule": (1232, 706, "wide", (0.5, 0.5, 1.0), (0.2, 0.36), (0.375, 0.64)),
    "vertical_capsule": (748, 896, "tall", (0.5, 0.0, 1.0), (0.67, 0.84), (0.62, 0.31)),
    "library_capsule": (600, 900, "tall", (0.5, 0.0, 1.0), (0.5, 0.82), (0.8, 0.36)),
    "library_header": (920, 430, "wide", (0.5, 0.5, 1.0), (0.235, 0.5), (0.45, 0.94)),
}


def crop(src: Image.Image, w: int, h: int, at: tuple) -> Image.Image:
    cw = src.width * at[2]
    ch = cw * h / w
    if ch > src.height:
        cw, ch = src.height * w / h, src.height
    x = min(max(0, src.width * at[0] - cw / 2), src.width - cw)
    y = min(max(0, src.height * at[1] - ch / 2), src.height - ch)
    return src.resize((w, h), Image.LANCZOS, box=(x, y, x + cw, y + ch))


def put_logo(base: Image.Image, logo: Image.Image, at: tuple, room: tuple) -> None:
    k = min(base.width * room[0] / logo.width, base.height * room[1] / logo.height)
    mark = logo.resize((round(logo.width * k), round(logo.height * k)), Image.LANCZOS)
    x, y = round(base.width * at[0] - mark.width / 2), round(base.height * at[1] - mark.height / 2)
    x, y = max(0, x), max(0, y)
    blur = max(3, base.width // 70)
    shade = Image.new("RGBA", base.size)
    shade.paste((22, 16, 40, 190), (x, y), mark.getchannel("A"))
    base.alpha_composite(shade.filter(ImageFilter.GaussianBlur(blur)))
    base.alpha_composite(mark, (x, y))


def main() -> None:
    kv = {"wide": Image.open(WIDE).convert("RGBA"), "tall": Image.open(TALL).convert("RGBA")}
    common = OUT / "common"
    common.mkdir(parents=True, exist_ok=True)
    crop(kv["wide"], 3840, 1240, (0.5, 0.42, 1.0)).convert("RGB").save(common / "library_hero.png")
    back = crop(kv["wide"], 1438, 810, (0.5, 0.5, 1.0)).filter(ImageFilter.GaussianBlur(5))
    back.alpha_composite(Image.new("RGBA", back.size, (18, 20, 46, 165)))
    back.convert("RGB").save(common / "page_background.png")
    for lang, path in LOGO.items():
        logo = Image.open(ROOT / path).convert("RGBA")
        folder = OUT / lang
        folder.mkdir(parents=True, exist_ok=True)
        logo.resize((1280, round(logo.height * 1280 / logo.width)), Image.LANCZOS).crop((0, 0, 1280, round(logo.height * 1280 / logo.width))).save(folder / "library_logo.png")
        sheet = Image.new("RGB", (2220, 1660), (27, 40, 56))
        spots = {"main_capsule": (20, 20), "header_capsule": (20, 746), "small_capsule": (960, 746), "vertical_capsule": (1452, 20), "library_capsule": (960, 940)}
        for name, (w, h, src, at, logo_at, room) in ART.items():
            img = crop(kv[src], w, h, at)
            put_logo(img, logo, logo_at, room)
            img = img.convert("RGB")
            img.save(folder / f"{name}.png")
            if name in spots:
                x, y = spots[name]
                part = img if name != "library_capsule" else img.resize((466, 700), Image.LANCZOS)
                sheet.paste(part, (x, y))
        tiny = Image.open(folder / "small_capsule.png")
        sheet.paste(tiny.resize((184, 69), Image.LANCZOS), (1450, 950))
        sheet.paste(tiny.resize((120, 45), Image.LANCZOS), (1650, 950))
        sheet.save(OUT / f"sheet_{lang}.jpg", quality=88)
        print(lang, "→", folder.relative_to(ROOT))


if __name__ == "__main__":
    main()
