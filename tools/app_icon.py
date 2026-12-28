"""앱 아이콘 한 장 → 앱 · 스토어 · 홈페이지의 모든 크기, 로고 그림 → 브라우저 탭. 원본을 바꾸면 다시 돌린다.

사용: python tools/app_icon.py

원본 (art/app/raw, 내보내기에서 빠진다):
  icon_square.png   네모 아이콘 (iOS · 스토어 · 홈페이지). 모서리는 기기가 둥글린다 — 둥글리거나 투명하게 두지 않는다
  icon_wide.png     같은 그림을 바깥으로 넓힌 것 (Android). 기기마다 동그라미 · 둥근 네모로 자르고 가운데 2/3 만 보인다
  logo_pia.png      로고 그림. 브라우저 탭(favicon)만 이것으로 만든다 — 앱 아이콘은 두 명이라 16px 에서 뭉갠다
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "art/app/raw"
WEB = ROOT / "web/landing/img"

# 로고 그림(1254px)에서 탭에 쓸 네모: 얼굴과 5 가 꽉 차게
TAB_BOX = (120, 80, 1240, 1200)
# 네모 아이콘에서 「5」 의 안쪽 한 점 (비율): 여기서 번져 나가 글자만 오린다
FIVE_AT = (0.70, 0.18)
# 작게 보면 얼룩이 되는 고블린 자리 — 바탕 초록으로 덮는다
TAB_GOBLINS = [(728, 1092), (850, 1052), (1254, 1052), (1254, 1254), (700, 1254)]


def save(im: Image.Image, size: int, dst: Path, sharpen: int = 0) -> None:
    out = im.resize((size, size), Image.LANCZOS)
    if sharpen:  # 작은 크기에서 얼굴과 5 의 윤곽이 흐려지지 않게
        out = out.filter(ImageFilter.UnsharpMask(radius=0.6, percent=sharpen, threshold=0))
    dst.parent.mkdir(parents=True, exist_ok=True)
    out.save(dst, optimize=True)
    print(f"{dst.relative_to(ROOT).as_posix()}  {size}px  {dst.stat().st_size / 1024:.0f}KB")


def tab_icon(logo: Image.Image, size: int, sharpen: int) -> Image.Image:
    """모서리가 둥근 탭 아이콘. 탭은 앱과 달리 알아서 둥글려 주지 않는다."""
    out = logo.crop(TAB_BOX).resize((size, size), Image.LANCZOS)
    out = out.filter(ImageFilter.UnsharpMask(radius=0.6, percent=sharpen, threshold=0)).convert("RGBA")
    big = size * 8
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), radius=round(big * 0.2), fill=255)
    out.putalpha(mask.resize((size, size), Image.LANCZOS))
    return out


def mono(square: Image.Image, size: int) -> Image.Image:
    """테마 아이콘 (Android 13+ 가 배경화면의 색으로 칠한다): 아이콘에 그린 「5」 를 그대로 오려 시계 고리 안에. 색은 버리고 모양만 쓴다"""
    spot = tuple(round(v * square.width) for v in FIVE_AT)
    light = square.convert("RGB").split()[2].point(lambda v: 255 if v > 190 else 0)
    ImageDraw.floodfill(light, spot, 128)
    five = light.point(lambda v: 255 if v == 128 else 0).filter(ImageFilter.GaussianBlur(3)).point(lambda v: 255 if v > 127 else 0)
    five = five.crop(five.getbbox())
    big = size * 4
    out = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(out)
    ring, thick, mid = big * 0.29, round(big * 0.022), big / 2
    draw.ellipse((mid - ring, mid - ring, mid + ring, mid + ring), outline=255, width=thick)
    for hour in range(12):
        way = math.radians(hour * 30)
        near, far = ring * (0.80 if hour % 3 == 0 else 0.87), ring * 0.97
        draw.line([(mid + math.sin(way) * r, mid - math.cos(way) * r) for r in (near, far)], fill=255, width=thick)
    tall = round(big * 0.34)
    five = five.resize((round(five.width * tall / five.height), tall), Image.LANCZOS)
    out.paste(five, (round(mid - five.width / 2), round(mid - tall / 2)), five)
    icon = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    icon.putalpha(out.resize((size, size), Image.LANCZOS))
    return icon


def save_tab_icons() -> None:
    logo = Image.open(RAW / "logo_pia.png").convert("RGB")
    ImageDraw.Draw(logo).polygon(TAB_GOBLINS, fill=logo.getpixel((1150, 1060)))
    ico = ROOT / "web/landing/favicon.ico"
    small = [tab_icon(logo, n, p) for n, p in ((16, 90), (32, 90), (48, 70))]
    small[-1].save(ico, sizes=[im.size for im in small], append_images=small[:-1])
    png = WEB / "favicon-96.png"
    tab_icon(logo, 96, 50).save(png, optimize=True)
    for f in (ico, png):
        print(f"{f.relative_to(ROOT).as_posix()}  {f.stat().st_size / 1024:.0f}KB")


def main() -> int:
    square = Image.open(RAW / "icon_square.png").convert("RGB")
    wide = Image.open(RAW / "icon_wide.png").convert("RGB")
    save(square, 1024, ROOT / "art/app/icon_1024.png")
    save(square, 192, ROOT / "art/app/android_192.png", 40)
    save(wide, 432, ROOT / "art/app/android_background_432.png", 30)
    # 앞장은 비워 둔다: 그림을 나누지 않고 뒷장 한 장으로 (둘 다 있어야 Android 가 동그라미 · 네모로 바르게 자른다)
    clear = ROOT / "art/app/android_foreground_432.png"
    Image.new("RGBA", (432, 432), (0, 0, 0, 0)).save(clear, optimize=True)
    mono(square, 432).save(ROOT / "art/app/android_mono_432.png", optimize=True)
    save(square, 512, ROOT / "store/draft/icon_512.png")
    for size, sharpen in ((512, 0), (192, 40), (180, 40), (64, 80), (32, 110)):
        save(square, size, WEB / f"icon-{size}.png", sharpen)
    save_tab_icons()
    return 0


if __name__ == "__main__":
    sys.exit(main())
