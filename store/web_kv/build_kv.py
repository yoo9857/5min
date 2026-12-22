"""홈페이지 키 비주얼 만들기: 4배로 키운 그림 → 3840 원본 + 같은 자리의 잉크 스케치(색이 번지기 전 화면).

  python store/web_kv/build_kv.py <4배 그림> <이름>      → store/web_kv/final/<이름>.png · <이름>_ink.jpg
웹용 크기 · WebP 는 tools/web_img.py 가 만든다.
"""
import sys
import cv2, numpy as np
from pathlib import Path
HERE = Path(__file__).parent
src, name = sys.argv[1:3]
im = cv2.imdecode(np.fromfile(src, np.uint8), 1)
print('ok', name, im.shape, out.shape)
