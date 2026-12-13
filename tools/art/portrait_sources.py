"""용사 카드 초상 규격의 지문 (portrait_norm.py · lint.py 공용). 표준 라이브러리만 쓴다 — lint 는 OpenCV 없이도(CI) 돌아야 한다.

portrait_norm.py 가 초상을 규격대로 놓고 눈 위치까지 재는 정밀 검사(OpenCV)를 통과하면, 그때의 원본 · 초상 · 규격 값의 지문을
art/sprites/portraits/norm.json 에 남긴다(stamp). lint 는 이 지문만 확인한다 → 원본을 바꾸고 다시 안 돌렸거나 초상을 손으로 고친 것을 잡는다.
"""
import hashlib, json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/sprites/portraits"
STD = OUT / "standard.json"
NORM = OUT / "norm.json"
## 지문에 넣는 규격 값 (이 값이 바뀌면 모든 초상을 다시 놓아야 한다)
PARAM_KEYS = ("canvas", "baseline", "feet_to_eye", "tolerance_px")


def source(cid: str) -> Path | None:
	"""초상 원본: 몸 세트가 있는 용사는 art/sprites/<id>_body/portrait.png, 없는 용사는 art/sprites/raw/portrait_<id>.png"""
	if cid in ("swordsman", "mage"):
		body = ROOT / "art/sprites" / f"{cid}_body" / "portrait.png"
		if body.exists():
			return body
	raw = ROOT / "art/sprites/raw" / f"portrait_{cid}.png"
	return raw if raw.exists() else None


def params_md5(std: dict) -> str:
	return hashlib.md5(json.dumps({k: std.get(k) for k in PARAM_KEYS}, sort_keys=True).encode()).hexdigest()


def _md5(path: Path) -> str:
	return hashlib.md5(path.read_bytes()).hexdigest()


def png_size(path: Path) -> tuple[int, int]:
	"""PNG 머리(IHDR)에서 가로 · 세로"""
	head = path.read_bytes()[:24]
	return int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big")


def stamp(std: dict) -> None:
	"""지금 원본 · 초상 · 규격 값의 지문을 norm.json 에 (정밀 검사를 통과한 뒤에만 부른다)"""
	heroes = {}
	for cid in std["heroes"]:
		src = source(cid)
		heroes[cid] = {"source": src.relative_to(ROOT).as_posix() if src else "", "source_md5": _md5(src) if src else "",
		               "out_md5": _md5(OUT / f"{cid}.png")}
	NORM.write_text(json.dumps({"params_md5": params_md5(std), "heroes": heroes}, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")


def verify(std: dict) -> list[tuple[str, str]]:
	"""지문으로 본 규격 위반: [(id, 이유)]"""
	fix = "python tools/art/portrait_norm.py (그림 도구 필요)"
	if not NORM.exists():
		return [("*", f"초상 지문(norm.json)이 없다 → {fix}")]
	norm = json.loads(NORM.read_text(encoding="utf-8"))
	if norm.get("params_md5") != params_md5(std):
		return [("*", f"규격 값(standard.json)이 바뀌었는데 초상은 예전 규격 → {fix}")]
	bad = []
	cw, ch = std["canvas"]
	for cid in std["heroes"]:
		out, src, seen = OUT / f"{cid}.png", source(cid), norm["heroes"].get(cid)
		if not out.exists():
			bad.append((cid, f"초상 없음 → {fix}"))
		elif png_size(out) != (cw, ch):
			bad.append((cid, f"캔버스 {png_size(out)} ≠ {(cw, ch)} → {fix}"))
		elif seen is None:
			bad.append((cid, f"규격에 맞춘 기록이 없다 → {fix}"))
		elif src is None or seen["source"] != src.relative_to(ROOT).as_posix() or seen["source_md5"] != _md5(src):
			bad.append((cid, f"원본 초상이 바뀌었는데 규격 초상은 예전 것 → {fix}"))
		elif seen["out_md5"] != _md5(out):
			bad.append((cid, f"규격 초상을 도구 밖에서 고쳤다 → {fix}"))
	return bad
