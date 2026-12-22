"""앱 아이콘 시험: 실제 크기 · 흐림 · 흑백 · 검색 목록(밝은 · 어두운 바탕)에 놓고 본다.
  python store/brand/icon_test.py <나갈 그림> <아이콘> <아이콘> …     (store/brand/<이름>.png)"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont
H = Path(__file__).resolve().parent
names = sys.argv[2:]; F = lambda s: ImageFont.truetype('C:/Windows/Fonts/malgunbd.ttf', s)
def icon(n, s):
    im = Image.open(H / f'{n}.png').convert('RGB').resize((s, s), Image.LANCZOS); m = Image.new('L', (s * 4, s * 4), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, s * 4 - 1, s * 4 - 1), s * 4 * .225, fill=255); im.putalpha(m.resize((s, s), Image.LANCZOS)); return im
W = 620; o = Image.new('RGB', (W * len(names), 940), (245, 245, 247)); d = ImageDraw.Draw(o)
for i, n in enumerate(names):
    x = i * W + 20; a = icon(n, 340); o.paste(a, (x, 40), a); d.text((x, 8), n, font=F(20), fill=(30, 30, 30))
    b = Image.open(H / f'{n}.png').convert('RGB').resize((200, 200), Image.LANCZOS)
    o.paste(b.filter(ImageFilter.GaussianBlur(9)), (x + 360, 40)); o.paste(b.convert('L').convert('RGB'), (x + 360, 250)); d.text((x + 364, 222), '흐림', font=F(14), fill=(255, 255, 255)); d.text((x + 364, 430), '흑백', font=F(14), fill=(255, 255, 255))
    for k, (bg, fg) in enumerate((((255, 255, 255), (20, 20, 20)), ((20, 20, 22), (240, 240, 240)))):
        y = 470 + k * 230; d.rectangle((x, y, x + 580, y + 215), fill=bg)
        for j in range(2):  # 검색 목록: 위는 다른 앱 자리(회색), 아래가 우리
            yy = y + 12 + j * 98; t = icon(n, 84)
            if j == 0: d.rounded_rectangle((x + 14, yy, x + 98, yy + 84), 19, fill=(150, 150, 155)); d.text((x + 116, yy + 14), '다른 게임', font=F(20), fill=(140, 140, 145))
            else: o.paste(t, (x + 14, yy), t); d.text((x + 116, yy + 14), '5분만 버텨!', font=F(20), fill=fg); d.text((x + 116, yy + 44), '꼬마 용사들의 5분 디펜스', font=F(14), fill=(140, 140, 145))
        xx = x + 360
        for s in (60, 40, 29, 20): t = icon(n, s); o.paste(t, (xx, y + 130), t); xx += s + 14
o.save(sys.argv[1], quality=93)
