"""홈페이지 아래 섹션의 그림(시계판 · 룬 카드 · 여섯 장면 · 타워 · 모드 · 테두리)을 ChatGPT 시트(4배)에서 잘라 final/ 로.

  python store/web_kv/build_atlas.py dial|cards|beats|modes|tower|frame …    → 이어서 python tools/web_img.py
"""
import sys
import cv2, numpy as np
from pathlib import Path
HERE = Path(__file__).parent; OUT = HERE / 'final'
read = lambda n: cv2.imdecode(np.fromfile(HERE / n, np.uint8), 1)
def save(name, im, w=None):
    if w: im = cv2.resize(im, (w, round(im.shape[0] * w / im.shape[1])), interpolation=cv2.INTER_AREA)
    cv2.imencode('.png', im)[1].tofile(OUT / name); print(name, im.shape)
def green(im):
    """초록 바탕 → 알파, 가장자리에 밴 초록 빼기"""
    f = im.astype(np.float32); b, g, r = cv2.split(f); sp = g - np.maximum(r, b)
    a = np.clip(1 - (sp - 30) / 110, 0, 1); f[:, :, 1] = np.where(sp > 0, np.maximum(r, b) + np.minimum(sp, 0), g)
    return np.dstack([f, a * 255]).clip(0, 255).astype(np.uint8)
def boxes(mask, least):
    n, _, st, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), 8)
    return sorted([tuple(int(v) for v in st[i][:4]) for i in range(1, n) if st[i][4] > least])
def dial():
    im = read('a_dial_x4.png'); g = cv2.cvtColor(im, cv2.COLOR_BGR2HSV); gold = (g[:, :, 2] > 110) & (g[:, :, 0] > 8) & (g[:, :, 0] < 35)
    ys, xs = np.nonzero(cv2.morphologyEx(gold.astype(np.uint8), cv2.MORPH_OPEN, np.ones((9, 9)))); x, y, w, h = xs.min(), ys.min(), xs.max() - xs.min(), ys.max() - ys.min(); r = (w + h) / 4; cx, cy = x + w / 2, y + h / 2; print('지름', w, h)
    k = int(r * 1.004); c = im[int(cy - k):int(cy + k), int(cx - k):int(cx + k)]; n = c.shape[0]; yy, xx = np.mgrid[0:n, 0:n]
    a = np.clip(r * .998 - np.hypot(xx - n / 2 + .5, yy - n / 2 + .5), 0, 3) / 3 * 255; save('dial.png', np.dstack([c, a.astype(np.uint8)]), 1400)
def cards():
    im = read('a_cards_x4.png'); f = im.astype(int); box = boxes(f[:, :, 1] - np.maximum(f[:, :, 0], f[:, :, 2]) < 60, 200000); print(box)
    for name, (x, y, w, h) in zip(('chain', 'blast', 'crit', 'back'), box): save(f'card_{name}.png', cv2.resize(green(im[y:y + h, x:x + w]), (800, 1200), interpolation=cv2.INTER_AREA))
def beats():
    """5분의 여섯 장면: 한 장씩 그린 b_<번호>_x4.png (없으면 건너뜀)"""
    for k in range(6):
        if (HERE / f'b_{k}_x4.png').exists(): save(f'beat_{k}.png', read(f'b_{k}_x4.png'), 2560)
def modes():
    """모드 두 장: 한 장씩 그린 m_<이름>_x4.png"""
    for n in ('story', 'night'): save(f'mode_{n}.png', read(f'm_{n}_x4.png'), 1600)
def tower():
    """받침 · 몸체 · 무기 · 룬을 같은 크기의 투명 그림으로 나눈다 (페이지에서 겹쳐 놓고 조립 · 들어 올린다). 수정은 룬마다 색을 바꾸려고 따로."""
    im = green(read('a_tower_x4.png')); ys, xs = np.nonzero(im[:, :, 3] > 40); im = im[ys.min():ys.max(), xs.min():xs.max()]
    im = cv2.resize(im, (1000, round(im.shape[0] * 1000 / im.shape[1])), interpolation=cv2.INTER_AREA)
    n, l, st, _ = cv2.connectedComponentsWithStats((im[:, :, 3] > 60).astype(np.uint8), 8)
    big = sorted((i for i in range(1, n) if st[i][4] > 30000), key=lambda i: st[i][1]); print([tuple(int(v) for v in st[i][:4]) for i in big])
    lab = {}                                                                   # 가까운 큰 덩이에 붙인다 (고리 안쪽 조각 · 화살촉)
    for i in range(1, n):
        x, y, w, h, s = st[i]
        if s < 400: continue
        c = y + h / 2; lab[i] = min(range(len(big)), key=lambda k: 0 if st[big[k]][1] - 8 <= c <= st[big[k]][1] + st[big[k]][3] + 8 else 1e9) if any(st[b][1] - 8 <= c <= st[b][1] + st[b][3] + 8 for b in big) else None
    for k, name in enumerate(('rune', 'weapon', 'body', 'base')):
        m = np.isin(l, [i for i, v in lab.items() if v == k]).astype(np.uint8); m = cv2.dilate(m, np.ones((5, 5)))
        p = im.copy(); p[:, :, 3] = (p[:, :, 3] * m); save(f'tower_{name}.png', p)
        if name == 'rune':
            h = cv2.cvtColor(p[:, :, :3], cv2.COLOR_BGR2HSV); c = ((h[:, :, 0] > 82) & (h[:, :, 0] < 120) & (h[:, :, 1] > 55)).astype(np.uint8); c[:, :360] = 0; c[:, 640:] = 0
            c = cv2.morphologyEx(c, cv2.MORPH_CLOSE, np.ones((15, 15))); q = p.copy(); q[:, :, 3] = (q[:, :, 3] * cv2.GaussianBlur(c.astype(np.float32), (0, 0), 1.2)).astype(np.uint8); save('tower_crystal.png', q)
def frame():
    """네 모서리 장식 + 가는 두 줄 → border-image 한 장 (모서리 하나를 네 번 뒤집어 완전한 대칭으로)"""
    im = green(read('a_frame_x4.png')); ys, xs = np.nonzero(im[:, :, 3] > 60); im = im[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    n = min(im.shape[:2]); k = int(n * .245); c = cv2.resize(im[:k, :k], (210, 210), interpolation=cv2.INTER_AREA); side = np.repeat(c[:, -2:-1], 180, 1)   # 가운데는 모서리 끝의 두 줄을 늘인다
    top = np.hstack([c, side, c[:, ::-1]]); left = np.repeat(c[-2:-1], 180, 0); mid = np.hstack([left, np.zeros((180, 180, 4), np.uint8), left[:, ::-1]])
    save('frame.png', np.vstack([top, mid, top[::-1]]))
if __name__ == '__main__':
    for job in sys.argv[1:]: globals()[job]()
