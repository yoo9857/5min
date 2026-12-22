"""용사 카드 초상 규격 맞추기 (art/sprites/portraits/standard.json):
  모든 초상을 같은 캔버스에, 발바닥은 같은 기준선(baseline)에, 크기는 발바닥 → 두 눈 높이(feet_to_eye)로 맞추고,
  가로 가운데는 무기 · 방패가 아니라 몸(발 가운데와 얼굴 가운데의 평균)을 캔버스 가운데에 둔다.
  발을 겹쳐 놓으면 눈 높이가 한 줄이다. 머리 꼭대기로 재면 모자 · 머리 장식에 따라 달라지고, 발 크기는 신발 그림(로브 · 장화)마다 달라 더 들쭉날쭉했다.

  python tools/art/portrait_norm.py            # 원본 → art/sprites/portraits/<id>.png
  python tools/art/portrait_norm.py check      # 재기만 (그림 도구가 있으면 lint portrait 도 이 정밀 검사를 같이 돈다)
  python tools/art/portrait_norm.py stamp      # 정밀 검사를 통과하면 지금 원본 · 초상의 지문만 norm.json 에 (초상은 다시 안 만든다)
  맞추기 · stamp 는 정밀 검사를 통과했을 때만 지문을 남긴다 → lint 는 OpenCV 없이 지문으로 확인한다 (portrait_sources.py)

원본: 몸 세트가 있는 용사는 art/sprites/<id>_body/portrait.png, 없는 용사는 art/sprites/raw/portrait_<id>.png (gen_portraits.py, 초록 배경).
얼굴 가운데 = 두 눈 가운데 (살색으로 찾으면 털 · 깃털 · 은발에 속는다 → 이 화풍의 크고 진한 눈 한 쌍을 찾는다). 못 찾으면 알린다 (눈으로 확인).
"""
import json, math, sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
from portrait_sources import source, stamp  # noqa: E402 — 원본 찾기 · 지문 기록은 lint 와 같이 쓴다 (표준 라이브러리만)
OUT = ROOT / "art/sprites/portraits"
STD = OUT / "standard.json"
SOLID = 40
## 발바닥으로 보는 맨 아래 띠 (그림 높이 비율) · 눈을 찾는 위쪽 범위 · 눈으로 보는 어두움(차례로 느슨하게 — 밝은 갈색 눈도)
FEET_BAND = 0.06
EYE_TOP_SHARE = 0.42
EYE_DARK = (75, 100, 125)
## 눈 찾기는 생성 원본과 비슷한 크기에서 맞춰 두었다 → 작은 그림은 이 키로 키워서 잰다 (작으면 외곽선이 상대적으로 굵어 눈 후보가 넘친다)
MEASURE_HEIGHT = 1300


def cutout(path: Path) -> Image.Image:
	im = Image.open(path).convert("RGBA")
	if "raw" in path.parts:
		from slice_sprites import chroma_key
		from gen_ui import despill_edge
		im = despill_edge(chroma_key(im))
	box = im.getbbox()
	out = im.crop(box) if box else im
	out.info["box"] = box or (0, 0, im.width, im.height)
	return out


def measure(im: Image.Image) -> dict | None:
	"""잘라 낸 그림에서 발바닥 y · 발 가운데 x · 두 눈 가운데 (face_x, face_y). 눈을 못 찾으면 None"""
	a = np.array(im)
	alpha = a[:, :, 3] > SOLID
	h, w = alpha.shape
	ys, _ = np.nonzero(alpha)
	feet_y = ys.max()
	band = alpha[int(feet_y - h * FEET_BAND):feet_y + 1]
	feet_x = float(np.nonzero(band.any(axis=0))[0].mean())
	for limit in EYE_DARK:
		pair = _eyes(a, alpha, limit)
		if pair is not None:
			return {"feet_y": int(feet_y), "feet_x": feet_x, "face_x": pair[0], "face_y": pair[1], "eye_gap": pair[2]}
	return None


def _eyes(a: np.ndarray, alpha: np.ndarray, limit: int) -> tuple | None:
	"""두 눈: 위쪽(EYE_TOP_SHARE)에서 진한 덩어리(가는 외곽선은 걸러 냄) 중 같은 높이 · 비슷한 크기 · 사이가 살색인 한 쌍 → 두 눈 가운데 (x, y)"""
	h, w = alpha.shape
	dark = (alpha & (a[:, :, :3].max(axis=2) < limit)).astype(np.uint8)
	k = max(3, int(min(w, h) * 0.012))
	dark = cv2.morphologyEx(dark, cv2.MORPH_OPEN, np.ones((k, k), np.uint8))
	dark[int(h * EYE_TOP_SHARE):] = 0
	n, _, st, ce = cv2.connectedComponentsWithStats(dark, connectivity=8)
	blobs = [(st[i], ce[i]) for i in range(1, n)
			 if w * h * 0.0004 <= st[i][4] <= w * h * 0.012 and 0.3 < st[i][2] / max(1, st[i][3]) < 1.6]
	best = None
	for i in range(len(blobs)):
		for j in range(i + 1, len(blobs)):
			a1, a2 = blobs[i][0][4], blobs[j][0][4]
			dy = abs(blobs[i][1][1] - blobs[j][1][1])
			dx = abs(blobs[i][1][0] - blobs[j][1][0])
			if min(a1, a2) / max(a1, a2) < 0.45 or dy > h * 0.03 or not (w * 0.06 < dx < w * 0.35):
				continue
			x0, x1 = sorted([int(blobs[i][1][0]), int(blobs[j][1][0])])
			yy = int((blobs[i][1][1] + blobs[j][1][1]) / 2)
			strip = a[max(0, yy - 3):yy + 4, x0 + int((x1 - x0) * 0.3):x1 - int((x1 - x0) * 0.3), :3]
			if strip.size == 0:
				continue
			hsv = cv2.cvtColor(np.ascontiguousarray(strip.astype(np.uint8)), cv2.COLOR_RGB2HSV).astype(int)
			if ((hsv[:, :, 0] <= 25) & (hsv[:, :, 2] >= 150) & (hsv[:, :, 1] >= 25)).mean() < 0.5:
				continue
			score = min(a1, a2) - dy * 5
			if best is None or score > best[0]:
				best = (score, (blobs[i][1][0] + blobs[j][1][0]) / 2, (blobs[i][1][1] + blobs[j][1][1]) / 2, dx)
	return None if best is None else (float(best[1]), float(best[2]), float(best[3]))


def measure_canvas(im: Image.Image) -> dict | None:
	"""캔버스(여백 포함) 위에서 잰다: 그림 부분만 잘라 재고 캔버스 좌표로 되돌린다 (여백이 크면 눈 크기 기준이 틀어진다)"""
	box = im.getbbox()
	if box is None:
		return None
	fig = im.crop(box)
	up = MEASURE_HEIGHT / max(1, fig.height)
	m = measure(fig.resize((max(1, round(fig.width * up)), MEASURE_HEIGHT), Image.LANCZOS))
	if m is None:
		return None
	for key in ("feet_x", "face_x", "feet_y", "face_y", "eye_gap"):
		m[key] /= up
	for key in ("feet_x", "face_x"):
		m[key] += box[0]
	for key in ("feet_y", "face_y"):
		m[key] += box[1]
	return m


def placement(cid: str, std: dict) -> tuple | None:
	"""원본에서 재서 규격 자리를 계산한다 → (잘라 낸 원본, 배율, 왼쪽, 위, 측정값). 원본 · 눈이 없으면 None"""
	src = source(cid)
	if src is None:
		return None
	im = cutout(src)
	m = measure(im)
	# 눈이 밝아(호박색 눈동자) 머리카락을 눈으로 잡는 그림: standard.json "eyes" 에 원본 픽셀의 두 눈 가운데 [x, y]
	fix = std.get("eyes", {}).get(cid)
	if fix is not None and m is not None:
		box = im.info["box"]
		m["face_x"], m["face_y"] = float(fix[0]) - box[0], float(fix[1]) - box[1]
	if m is None:
		return None
	cw, _ = std["canvas"]
	k = std["feet_to_eye"] / max(1.0, m["feet_y"] - m["face_y"])
	body_x = (m["feet_x"] + m["face_x"]) * 0.5 * k
	return im, k, round(cw * 0.5 - body_x), round(std["baseline"] - m["feet_y"] * k), m


def normalize(cid: str, std: dict) -> bool:
	got = placement(cid, std)
	if got is None:
		print(f"!! {cid}: 원본 초상이 없거나 눈을 못 찾음 — 눈으로 확인")
		return False
	im, k, left, top, _ = got
	cw, ch = std["canvas"]
	im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
	canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
	canvas.paste(im, (left, top), im)
	canvas.save(OUT / f"{cid}.png")
	clipped = left < 0 or top < 0 or left + im.width > cw or top + im.height > ch
	print(f"{cid}: ×{k:.2f}" + ("  (무기 · 모자 끝이 캔버스 밖으로 조금 잘림)" if clipped else ""))
	return True


def check(std: dict) -> list:
	"""규격에서 벗어난 초상: [(id, 이유)]. 눈은 원본에서 재고(작은 그림에서는 외곽선 때문에 흔들린다),
	초상 파일이 그 계산대로 놓였는지(캔버스 · 발바닥 · 그림의 자리)를 본다 → 원본을 바꾸고 다시 안 돌렸거나 손으로 고친 초상을 잡는다"""
	bad = []
	cw, ch = std["canvas"]
	tol = std["tolerance_px"]
	for cid in std["heroes"]:
		path = OUT / f"{cid}.png"
		if not path.exists():
			bad.append((cid, "초상 없음 → python tools/art/portrait_norm.py"))
			continue
		im = Image.open(path).convert("RGBA")
		if list(im.size) != [cw, ch]:
			bad.append((cid, f"캔버스 {im.size} ≠ {(cw, ch)}"))
			continue
		got = placement(cid, std)
		if got is None:
			bad.append((cid, "원본이 없거나 원본에서 눈을 못 찾음"))
			continue
		src, k, left, top, _ = got
		box = im.getbbox()
		want = (max(0, left), max(0, top), min(cw, left + round(src.width * k)), min(ch, top + round(src.height * k)))
		if box is None or any(abs(a - b) > tol for a, b in zip(box, want)):
			bad.append((cid, f"자리 {box} ≠ 규격 {want} → python tools/art/portrait_norm.py"))
	return bad


FACES = OUT / "faces.json"


def write_faces(std: dict) -> None:
	"""초상 캔버스 위 두 눈 가운데 (px) → faces.json. 게임은 이 점을 가운데로 얼굴만 잘라 쓴다 (로비 왼쪽 위 프로필 칩)"""
	faces = {}
	for cid in std["heroes"]:
		got = placement(cid, std)
		if got is not None:
			_, k, left, top, m = got
			faces[cid] = [round(m["face_x"] * k + left), round(m["face_y"] * k + top)]
	FACES.write_text(json.dumps({"_comment": "tools/art/portrait_norm.py 가 만든다. 초상 캔버스 위 두 눈 가운데 [x, y] px", "faces": faces}, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")


def main() -> None:
	std = json.loads(STD.read_text(encoding="utf-8"))
	if len(sys.argv) > 1 and sys.argv[1] == "stamp":
		bad = check(std)
		for cid, why in bad:
			print(f"!! {cid}: {why}")
		if bad:
			sys.exit(f"초상 규격 위반 {len(bad)}건 — 지문을 남기지 않는다 (먼저 python tools/art/portrait_norm.py)")
		stamp(std)
		write_faces(std)
		print("초상 규격 통과 → art/sprites/portraits/norm.json")
		return
	if len(sys.argv) > 1 and sys.argv[1] == "check":
		bad = check(std)
		for cid, why in bad:
			print(f"!! {cid}: {why}")
		print("초상 규격 통과" if not bad else f"초상 규격 위반 {len(bad)}건")
		sys.exit(1 if bad else 0)
	for cid in std["heroes"]:
		normalize(cid, std)
	write_faces(std)
	bad = check(std)
	for cid, why in bad:
		print(f"!! {cid}: {why}")
	if not bad:
		stamp(std)
		print("초상 규격 통과 → art/sprites/portraits/norm.json")


if __name__ == "__main__":
	main()
