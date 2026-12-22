"""얼굴 검사표: 장면마다 얼굴을 같은 크기로 오려 한 장에 모은다 (눈 높이 · 시선 · 입 모양 · 턱선을 나란히 본다).

  python store/web_kv/faces.py <나올 그림> [장면 이름 …]      좌표는 원본(1672×941 · 1086×1448) 기준: x, y, 반지름
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
HERE = Path(__file__).parent
FACES = {
    'b_0': [('미아', 1005, 395, 85), ('리오', 1450, 400, 95), ('피아', 800, 235, 55), ('엘린', 1040, 85, 50), ('네바', 1240, 85, 50), ('테오', 1395, 160, 50)],
    'b_1': [('리오', 1035, 290, 95), ('미아', 1370, 665, 80), ('네바', 590, 705, 45), ('테오', 465, 730, 45), ('피아', 975, 760, 45), ('엘린', 1110, 730, 45)],
    'b_2': [('피아', 1235, 145, 85), ('리오', 875, 280, 50), ('미아', 500, 505, 35), ('엘린', 565, 430, 35), ('네바', 665, 460, 35), ('테오', 605, 515, 35)],
    'b_3': [('테오', 1065, 400, 85), ('네바', 810, 405, 75), ('리오', 1145, 115, 60), ('오크', 1480, 215, 110)],
    'b_4': [('테오', 455, 575, 60), ('미아', 745, 745, 60)],
    'b_5': [('미아', 1135, 375, 90), ('피아', 590, 235, 50), ('엘린', 840, 260, 50), ('네바', 360, 470, 55), ('테오', 675, 410, 50)],
    'm_story': [('리오', 365, 310, 90), ('미아', 570, 450, 90)],
    'm_night': [('피아', 600, 240, 80), ('네바', 260, 660, 70), ('테오', 720, 640, 80)],
}
out, names = sys.argv[1], sys.argv[2:] or list(FACES)
S, font = 300, ImageFont.truetype('C:/Windows/Fonts/malgunbd.ttf', 20)
rows = [(n, FACES[n]) for n in names if (HERE / f'{n}.png').exists()]
sheet = Image.new('RGB', (S * max(len(f) for _, f in rows), S * len(rows)), '#222'); d = ImageDraw.Draw(sheet)
for r, (n, faces) in enumerate(rows):
    im = Image.open(HERE / f'{n}.png').convert('RGB')
    for c, (who, x, y, k) in enumerate(faces):
        sheet.paste(im.crop((x - k, y - k, x + k, y + k)).resize((S, S), Image.LANCZOS), (c * S, r * S))
        d.rectangle([c * S, r * S, c * S + 110, r * S + 26], fill='#000'); d.text((c * S + 4, r * S), f'{n} {who}', font=font, fill='#fff')
sheet.save(out); print(sheet.size)
