"""오려 낸 아이콘에서 옆 그림의 부스러기를 지운다: 가장 큰 덩어리와, 그 가까이(NEAR px)에 붙은 덩어리만 남긴다.
(대각선 무기는 테두리 상자가 그림 전체를 덮어서 "상자 안"으로는 부스러기를 못 가른다.)

  python tools/art/clean_icon.py art/weapons/<id>.png …
"""
import sys

import cv2
import numpy as np
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
## 이 투명도보다 진한 것을 그림으로 본다 · 가장 큰 덩어리에서 이 거리(px) 안에 닿는 덩어리만 같은 그림으로 남긴다 (반짝이 · 떨어진 장식)
SOLID = 40
NEAR = 14


def clean(path: str) -> int:
	im = np.array(Image.open(path).convert("RGBA"))
	mask = (im[:, :, 3] > SOLID).astype(np.uint8)
	n, labels, stats, cents = cv2.connectedComponentsWithStats(mask, connectivity=8)
	if n <= 2:
		return 0
	main = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
	near = cv2.dilate((labels == main).astype(np.uint8), np.ones((NEAR * 2 + 1, NEAR * 2 + 1), np.uint8)) > 0
	keep = np.zeros(n, bool)
	keep[main] = True
	for i in range(1, n):
		keep[i] |= bool(np.any(near & (labels == i)))
	drop = ~keep[labels] & (labels > 0)
	soft = cv2.dilate(drop.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
	im[soft & ~keep[labels], 3] = 0
	Image.fromarray(im).save(path)
	return int((~keep[1:]).sum())


if __name__ == "__main__":
	for p in sys.argv[1:]:
		removed = clean(p)
		if removed:
			print(f"{p}: 부스러기 {removed}개 지움")
