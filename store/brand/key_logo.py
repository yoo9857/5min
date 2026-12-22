"""로고 시안: 초록 바탕 → 투명 PNG (final/<이름>.png, 4배로 키운 뒤 긴 쪽 2400). 이어서 밝은 · 어두운 바탕 비교판(board_logos.jpg).
  python store/brand/key_logo.py logo_4 logo_4_en …   [--board = 처음 시안 1~3 비교판도]"""
import subprocess, sys
import cv2, numpy as np
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
Image.MAX_IMAGE_PIXELS = None
H = Path(__file__).resolve().parent; OUT = H / 'final'; OUT.mkdir(exist_ok=True); sys.path.insert(0, str(H.parent / 'web_kv'))
from build_atlas import green
ESR = 'C:/Users/hanbi/AppData/Local/Programs/realesrgan-ncnn-vulkan/realesrgan-ncnn-vulkan.exe'
NAMES = [a for a in sys.argv[1:] if a != '--board'] or ['logo_1', 'logo_2', 'logo_3', 'logo_1_en', 'logo_2_en', 'logo_3_en']
for n in NAMES:
    big = H / f'{n}_x4.png'
    subprocess.run([ESR, '-i', str(H / f'{n}.png'), '-o', str(big), '-n', 'realesrgan-x4plus-anime', '-s', '4'], check=True, capture_output=True)
    im = green(cv2.imdecode(np.fromfile(big, np.uint8), 1)); a = im[:, :, 3]
    k, lab, st, _ = cv2.connectedComponentsWithStats((a > 40).astype(np.uint8), 8)  # 떠다니는 얼룩 지우기
    for i in range(1, k):
        if st[i][4] < 4000: a[lab == i] = 0
    ys, xs = np.nonzero(a > 20); im = im[max(ys.min() - 8, 0):ys.max() + 8, max(xs.min() - 8, 0):xs.max() + 8]
    s = 2400 / max(im.shape[:2]); im = cv2.resize(im, None, fx=s, fy=s, interpolation=cv2.INTER_AREA); cv2.imencode('.png', im)[1].tofile(OUT / f'{n}.png'); big.unlink(); print(n, im.shape)
if '--board' not in sys.argv: sys.exit()
F = lambda s: ImageFont.truetype('C:/Windows/Fonts/malgunbd.ttf', s)
R = 740; o = Image.new('RGB', (1920, R * 2), (247, 240, 228)); d = ImageDraw.Draw(o); d.rectangle((0, R, 1920, R * 2), fill=(16, 22, 52))
for r, suffix in enumerate(('', '_en')):
    for i in range(3):
        l = Image.open(OUT / f'logo_{i + 1}{suffix}.png'); t = l.copy(); t.thumbnail((560, 470), Image.LANCZOS); x = i * 640 + 320; y = r * R + 300; o.paste(t, (x - t.width // 2, y - t.height // 2), t)
        for j, w in enumerate((160, 90)): s = l.copy(); s.thumbnail((w, w), Image.LANCZOS); o.paste(s, (i * 640 + 190 + j * 190, r * R + 560), s)
        d.text((i * 640 + 24, r * R + 16), f'로고 {i + 1}' + (' 영어' if suffix else ' 한국어'), font=F(22), fill=(90, 70, 40) if r == 0 else (216, 176, 99))
o.save(H / 'board_logos.jpg', quality=93)
