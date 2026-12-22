"""로고의 글자 뼈대: 진짜 글꼴로 크기 · 간격 · 기울기를 먼저 정한다 (그림 AI 는 이 위에 칠만 한다 — 글자 모양을 맡기면 뭉툭해진다).
  python store/brand/logo_guide.py <나갈 그림> <글꼴 파일> ko|en"""
import sys
from pathlib import Path
import cv2, numpy as np
from PIL import Image, ImageDraw, ImageFont

W, H = 1536, 1024


def glyphs(text, font, size, track=0):
    """글자 하나씩 여백 없이 잘라 [(그림, 기준선에서 위)] — 사이 간격은 눈으로 맞춘 track"""
    f = ImageFont.truetype(font, size); out = []
    for ch in text:
        im = Image.new('L', (size * 2, size * 2), 0); ImageDraw.Draw(im).text((size // 2, size // 4), ch, font=f, fill=255); b = im.getbbox(); out.append(im.crop(b) if b else None)
    return out


def line(items, gap, tilts, rises, base, x):
    """아래선을 맞춰 늘어놓기 → 캔버스(L)"""
    c = Image.new('L', (W * 2, H * 2), 0)
    for im, t, r in zip(items, tilts, rises):
        if im is None: x += gap * 4; continue
        g = im.rotate(t, Image.BICUBIC, expand=True); c.paste(255, (round(x), round(base - g.height - r)), g); x += g.width + gap
    return c, x


def fit(c, box):
    b = c.getbbox(); g = c.crop(b); x0, y0, x1, y1 = box; return g.resize((x1 - x0, y1 - y0), Image.LANCZOS), (x0, y0)


def arch(mask, lift):
    """가운데가 살짝 솟은 곡선 (아래선도 같이)"""
    a = np.asarray(mask); h, w = a.shape; xx, yy = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32)); u = (xx / w - .5) * 2
    return Image.fromarray(cv2.remap(a, xx, yy + lift * (1 - u * u), cv2.INTER_CUBIC))


def build(font, lang):
    m = Image.new('L', (W, H), 0)
    def put(text, size, gap, tilts, rises, box):
        c, _ = line(glyphs(text, font, size), gap, tilts, rises, H, 200); g, p = fit(c, box); m.paste(255, p, g)
    if lang == 'ko':
        put('5', 900, 0, [4], [0], (190, 190, 560, 800)); put('분만', 420, 22, [2, -2], [0, 6], (600, 190, 1130, 452)); put('버텨!', 560, 20, [1, -1, -6], [0, 0, 0], (585, 480, 1370, 835))
    else:
        put('5', 900, 0, [4], [0], (140, 300, 440, 800)); put('HOLD OUT', 420, 16, [2, 0, 0, -2, 0, 2, 0, -2], [0] * 8, (330, 190, 1080, 372)); put('MINUTES!', 560, 14, [0] * 7 + [-6], [0] * 8, (465, 420, 1420, 790))
    m = arch(m, 34).rotate(3.2, Image.BICUBIC, center=(W / 2, H / 2)); return m


def grow(m, r): return Image.fromarray(cv2.dilate(np.asarray(m), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))))


def paint(m):
    o = Image.new('RGB', (W, H), (0, 255, 0)); o.paste((232, 178, 72), mask=grow(m, 44)); o.paste((62, 28, 12), mask=grow(m, 33)); o.paste((255, 246, 226), mask=m); return o


if __name__ == '__main__':
    out, font, lang = sys.argv[1:4]; paint(build(font, lang)).save(out); print(out)
