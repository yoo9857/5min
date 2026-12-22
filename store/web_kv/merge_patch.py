"""ChatGPT 가 다시 그린 부분 그림을 넓은 그림(4배)에 합친다. 위치 · 배율은 특징점으로 맞추고, 바꿀 곳만 부드러운 가장자리로 덮는다.

  python merge_patch.py <바탕 x4> <부분 원본> <고친 부분> <고친 부분 x4> <결과> <x> <y> <폭> <덮을 다각형 x,y x,y …>
x y 폭 = 부분 원본이 바탕(1672 기준)에서 차지하는 자리. 다각형은 고친 부분(1536×1024)의 좌표.
"""
import sys
import cv2, numpy as np
base, src, fix, big, dst = [cv2.imread(p) if i < 4 else p for i, p in enumerate(sys.argv[1:6])]
x0, y0, w = [float(v) for v in sys.argv[6:9]]; pts = [tuple(float(c) for c in p.split(',')) for p in sys.argv[9:]]
H, W = fix.shape[:2]; x0, y0, w0, h0 = round(x0 * 4), round(y0 * 4), round(w * 4), round(w * 4 * H / W)
sift = cv2.SIFT_create(6000); (ka, da), (kb, db) = [sift.detectAndCompute(cv2.cvtColor(i, 6), None) for i in (fix, src)]
m = [a for a, b in cv2.BFMatcher().knnMatch(da, db, 2) if a.distance < .7 * b.distance]
M, inl = cv2.estimateAffinePartial2D(np.float32([ka[i.queryIdx].pt for i in m]), np.float32([kb[i.trainIdx].pt for i in m]), ransacReprojThreshold=3)
k = w0 / W; s = big.shape[1] / W
A = np.float64([[M[0, 0] * k / s, M[0, 1] * k / s, M[0, 2] * k], [M[1, 0] * k / s, M[1, 1] * k / s, M[1, 2] * k]])
p = cv2.warpAffine(big, A, (w0, h0), flags=cv2.INTER_AREA, borderMode=cv2.BORDER_REFLECT)
box = np.zeros((H, W), np.uint8); cv2.fillPoly(box, [np.int32(pts)], 255)
a = cv2.GaussianBlur(cv2.resize(box, (w0, h0)).astype(np.float32) / 255, (0, 0), 14 if w < 500 else 22)[:, :, None]
h1, w1 = min(h0, base.shape[0] - y0), min(w0, base.shape[1] - x0); a, p = a[:h1, :w1], p[:h1, :w1]
roi = base[y0:y0 + h1, x0:x0 + w1].astype(np.float32); ring = (a[:, :, 0] > .2) & (a[:, :, 0] < .8)
print('맞춤 배율', round(float(np.hypot(M[0, 0], M[0, 1])), 4), '이동', M[:, 2].round(1), int(inl.sum()), '/', len(m), '· 이음매 차이', round(float(np.abs(roi - p)[ring].mean()), 1))
base[y0:y0 + h1, x0:x0 + w1] = np.clip(roi * (1 - a) + p * a, 0, 255).astype(np.uint8); cv2.imwrite(dst, base)
