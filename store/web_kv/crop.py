"""4배 그림에서 한 부분을 1536×1024 로 오린다 (ChatGPT 에 얼굴 · 손만 다시 그리게 할 때). 되붙이기는 merge_patch.py

  python store/web_kv/crop.py <이름> <x> <y> <폭>      원본 좌표. 높이 = 폭 × 2/3  →  <이름>_crop.png
"""
import sys
from pathlib import Path
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
HERE = Path(__file__).parent
n, x, y, w = sys.argv[1], *map(float, sys.argv[2:5])
im = Image.open(HERE / f'{n}_x4.png').convert('RGB'); h = w * 2 / 3
im.crop((round(x * 4), round(y * 4), round((x + w) * 4), round((y + h) * 4))).resize((1536, 1024), Image.LANCZOS).save(HERE / f'{n}_crop.png')
print('ok', n, x, y, w, h)
