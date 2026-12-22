"""아이콘이 게임과 같은 그림인지: 실제 전투 화면 · 실제 캐릭터 그림 옆에 나란히 놓는다.
  python store/brand/match_test.py <나갈 그림> <아이콘> …"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
H = Path(__file__).resolve().parent; R = H.parents[1]; names = sys.argv[2:]; F = ImageFont.truetype('C:/Windows/Fonts/malgunbd.ttf', 22)
S = 430; o = Image.new('RGB', (560 + len(names) * (S + 20), 1010), (245, 245, 247)); d = ImageDraw.Draw(o)
b = Image.open(R / 'web/landing/img/shot-battle.jpg').convert('RGB').resize((540, 960), Image.LANCZOS); o.paste(b, (10, 40)); d.text((10, 8), '실제 게임 화면', font=F, fill=(30, 30, 30))
for i, n in enumerate(names):
    x = 570 + i * (S + 20); im = Image.open(H / f'{n}.png').convert('RGB').resize((S, S), Image.LANCZOS); m = Image.new('L', (S * 2, S * 2), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, S * 2 - 1, S * 2 - 1), S * .45, fill=255)
    o.paste(im, (x, 40), m.resize((S, S), Image.LANCZOS)); d.text((x, 8), n, font=F, fill=(30, 30, 30))
d.text((570, 500), '게임 속 캐릭터 (실제 파일)', font=F, fill=(30, 30, 30)); x = 570
for h in ('swordsman', 'pyromancer', 'frost_witch'):
    im = Image.open(R / f'art/sprites/portraits/{h}.png').convert('RGBA'); im = im.crop(im.getbbox()); s = 460 / im.height; im = im.resize((round(im.width * s), 460), Image.LANCZOS); o.paste(im, (x, 535), im); x += im.width + 30
o.save(sys.argv[1], quality=93)
