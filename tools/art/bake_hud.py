"""전투 화면의 머리 장식과 건설 터를 원화에서 잘라 굽는다 (game/ui/hud/*). 두 원화는 ChatGPT 가 전장과 같은 손으로 그린 것이고 지시문은 art/ui/battle/prompts.json 에 있다.

  raw/crest.png = 머리 장식 한 장: 시계 · 막대 · 얼굴 자리 · 진홍 띠 · 남색 쪽지 · 단추 · 지도 테. 초록 바탕을 걷고, 늘여 쓸 조각은 이음매 없이 되풀이되게 다듬고, 옅은 그림자를 깐다.
  raw/yard.png  = 건설 터: 돌 받침 다섯 · 문 · 금화 상자
  python tools/art/bake_hud.py          # art/ui/battle/plate_*.png · crest_*.png · yard.png
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from slice_sprites import chroma_key  # noqa: E402

OUT = Path(__file__).resolve().parents[2] / "art/ui/battle"
## 조각 둘레의 그림자 자리 (px) · 늘이지 않는 양끝 (px, 오목한 모서리와 안쪽 가는 선이 끝나는 데까지)
EDGE, CORNER = 24, 84
## 원화에서의 자리 (px). 띠의 장식 못은 따로 떼어 늘어나지 않게 한다
CLOCK, BAR = (533, 78, 1003, 330), (330, 150, 502, 294)
SOCKETS = {"ally": (168, 222), "foe": (1368, 222)}
RADIUS, ENAMEL = 130, 105
BANNER, TAG, KEY, FRAME = (69, 470, 772, 623), (859, 480, 1281, 613), (78, 740, 280, 941), (398, 700, 640, 992)
STUD, STUD_ALIKE = (87, 526, 127, 566), 46


def shadowed(im: Image.Image, pad: int, drop: int, blur: float, dark: float) -> Image.Image:
    size = (im.width + pad * 2, im.height + pad * 2)
    base = Image.new("RGBA", size)
    shade = Image.new("L", size)
    shade.paste(im.getchannel("A"), (pad, pad + drop))
    shade = shade.filter(ImageFilter.GaussianBlur(blur)).point(lambda v: round(v * dark))
    base.paste(Image.new("RGBA", size, (7, 10, 24, 255)), (0, 0), shade)
    layer = Image.new("RGBA", size)
    layer.paste(im, (pad, pad))
    return Image.alpha_composite(base, layer)


def endless(im: Image.Image, corner: int, fade: int) -> Image.Image:
    """가운데를 옆으로 되풀이해도 이음매가 없게: 오른쪽 끝을 왼쪽 끝의 바로 앞 결로 서서히 바꾼다"""
    a = np.asarray(im).astype(float).copy()
    end = a.shape[1] - corner
    mix = np.linspace(0, 1, fade + 1)[1:][None, :, None]
    a[:, end - fade:end] = a[:, end - fade:end] * (1 - mix) + a[:, corner - fade:corner] * mix
    return Image.fromarray(a.round().astype("uint8"))


def save(im: Image.Image, name: str) -> None:
    """늘 들고 있는 그림은 그래픽 메모리에 압축해 두므로 가로 · 세로를 4의 배수로 (모자란 만큼 오른쪽 · 아래에 빈 줄). 아홉 조각으로 늘이는 판은 그대로"""
    if not name.startswith("plate_"):
        whole = Image.new("RGBA", (-(-im.width // 4) * 4, -(-im.height // 4) * 4))
        whole.paste(im, (0, 0))
        im = whole
    im.save(OUT / name, optimize=True)
    print(f"{name} {im.size}")


def crest() -> None:
    im = chroma_key(Image.open(OUT / "raw/crest.png"), True)
    stud = im.crop(STUD)
    mask = Image.new("L", stud.size)
    w, h = stud.size
    ImageDraw.Draw(mask).polygon([(w / 2, 1), (w - 1, h / 2), (w / 2, h - 1), (1, h / 2)], fill=255)
    stud.putalpha(mask.filter(ImageFilter.GaussianBlur(0.6)))
    save(stud, "crest_stud.png")
    x0, y0, x1, y1 = STUD
    im.paste(im.crop((x0 + STUD_ALIKE, y0, x1 + STUD_ALIKE, y1)), (x0, y0))
    right = 772 + 69 - x1
    im.paste(im.crop((right - STUD_ALIKE, y0, right - STUD_ALIKE + w, y1)), (right, y0))
    for name, box in (("plate_wine", BANNER), ("plate_navy", TAG)):
        save(endless(shadowed(im.crop(box), EDGE, 6, 7, 0.55), EDGE + CORNER, 22), name + ".png")
    save(shadowed(im.crop(KEY), EDGE, 6, 7, 0.55), "plate_key.png")
    save(shadowed(im.crop(FRAME), EDGE, 6, 7, 0.55), "plate_frame.png")
    save(shadowed(im.crop(CLOCK), EDGE, 6, 8, 0.62), "crest_clock.png")
    bar = Image.new("RGBA", (BAR[2] - BAR[0], BAR[3] - BAR[1] + EDGE * 2))
    whole = shadowed(im.crop((BAR[0] - 40, BAR[1], BAR[2] + 40, BAR[3])), EDGE, 6, 7, 0.55)
    bar.paste(whole.crop((40 + EDGE, 0, 40 + EDGE + bar.width, whole.height)), (0, 0))
    save(bar, "crest_bar.png")
    for name, (x, y) in SOCKETS.items():
        one = im.crop((x - RADIUS - 2, y - RADIUS - 2, x + RADIUS + 2, y + RADIUS + 2))
        big = Image.new("L", (one.width * 4, one.height * 4))
        ImageDraw.Draw(big).ellipse([8, 8, big.width - 8, big.height - 8], fill=255)
        alpha = np.minimum(np.asarray(one.getchannel("A")), np.asarray(big.resize(one.size, Image.LANCZOS)))
        one.putalpha(Image.fromarray(alpha))
        save(shadowed(one, EDGE, 5, 7, 0.60), f"crest_{name}.png")
        if name == "foe":
            a = np.asarray(one).astype(float).copy()
            yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
            inside = np.clip(ENAMEL + 1 - np.hypot(xx - a.shape[1] / 2, yy - a.shape[0] / 2), 0, 1)[..., None]
            light = a[..., :3].max(axis=2, keepdims=True) / 255
            a[..., :3] = a[..., :3] * (1 - inside) + np.clip(light * np.array([196, 142, 70]), 0, 255) * inside
            save(shadowed(Image.fromarray(a.round().astype("uint8")), EDGE, 5, 7, 0.60), "crest_next.png")


def yard() -> None:
    im = chroma_key(Image.open(OUT / "raw/yard.png"), True)
    save(im.crop(im.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox()), "yard.png")


if __name__ == "__main__":
    crest()
    yard()
