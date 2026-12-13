"""몸 세트가 아직 없는 용사의 카드 초상 · 새 무기 아이콘을 만든다 (같은 화풍: 기존 검사 · 마법사 초상과 무기 아이콘을 기준 그림으로).

  python tools/art/gen_portraits.py heroes [id …] [--force]    # art/sprites/raw/hero_portraits.json → art/sprites/portraits/<id>.png
  python tools/art/gen_portraits.py weapons [--force]          # art/weapons/raw/new_weapons.json → 6개씩 시트 → art/weapons/<id>.png

초상: 초록 배경 한 장 → 배경을 지우고 오려 가운데에 둔다 (검사 · 마법사 portrait.png 와 같은 크기).
무기: 초록 배경에 손잡이 왼쪽 아래 → 끝 오른쪽 위 대각선 (gen_weapons.py 의 규칙) → cut_items.py 로 오리고 그다음 gen_weapons.py process.
"""
import argparse, json, subprocess, sys
from pathlib import Path

from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
from slice_sprites import chroma_key  # noqa: E402
from gen_ui import despill_edge  # noqa: E402

HERO_SPEC = ROOT / "art/sprites/raw/hero_portraits.json"
WEAPON_SPEC = ROOT / "art/weapons/raw/new_weapons.json"
OUT = ROOT / "art/sprites/portraits"
STYLE_REFS = ["art/sprites/swordsman_body/portrait.png", "art/sprites/mage_body/portrait.png"]
WEAPON_REFS = ["art/weapons/obsidian_greatsword.png", "art/weapons/starlight_staff.png"]
PER_SHEET = 6


def gen(out: Path, prompt: str, kind: str, aspect: str, refs: list) -> bool:
	cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), prompt, "--kind", kind, "--aspect", aspect, "--engine", "codex"]
	for ref in refs:
		cmd += ["--ref", str(ROOT / ref)]
	r = subprocess.run(cmd, cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding="utf-8", errors="replace")
	ok = r.returncode == 0 and out.exists()
	print(("ok   " if ok else "FAIL ") + out.name, flush=True)
	return ok


def heroes(names: list, force: bool) -> None:
	spec = json.loads(HERO_SPEC.read_text(encoding="utf-8"))["heroes"]
	OUT.mkdir(parents=True, exist_ok=True)
	size = Image.open(ROOT / STYLE_REFS[0]).size
	for hid, item in spec.items():
		if names and hid not in names:
			continue
		raw = ROOT / "art/sprites/raw" / f"portrait_{hid}.png"
		if force or not raw.exists():
			prompt = ("ONE single full-body chibi hero character for the same game as the reference images: EXACTLY the same drawing style, proportions (big head, small body), "
					  "thick dark outline, soft cel shading, colour saturation and three-quarter front view standing idle pose as the references. "
					  f"Character: {item['look']}, holding {item['weapon']} in one hand. Plain flat pure green (#00FF00) background, no shadow, no ground, no text, centred, whole body visible.")
			if not gen(raw, prompt, "ui", "portrait", STYLE_REFS):
				continue
		im = despill_edge(chroma_key(Image.open(raw)))
		im = im.crop(im.getbbox())
		k = min((size[0] - 8) / im.width, (size[1] - 8) / im.height)
		im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
		canvas = Image.new("RGBA", size, (0, 0, 0, 0))
		canvas.alpha_composite(im, ((size[0] - im.width) // 2, size[1] - im.height - 4))
		canvas.save(OUT / f"{hid}.png")
		print(f"  → art/sprites/portraits/{hid}.png", flush=True)


def weapons(force: bool) -> None:
	spec = json.loads(WEAPON_SPEC.read_text(encoding="utf-8"))["weapons"]
	ids = list(spec)
	for start in range(0, len(ids), PER_SHEET):
		group = ids[start:start + PER_SHEET]
		if not force and all((ROOT / "art/weapons" / f"{i}.png").exists() for i in group):
			continue
		sheet = ROOT / "art/weapons/raw" / f"new_sheet_{start // PER_SHEET}.png"
		lines = " ".join(f"({n + 1}) {spec[i]}." for n, i in enumerate(group))
		prompt = (f"Exactly {len(group)} separate fantasy game WEAPON ICONS in ONE horizontal row with wide empty green gaps, left to right in this order: {lines} "
				  "Every weapon is drawn DIAGONALLY with the handle at the lower left and the tip at the upper right, all the same length, "
				  "EXACTLY the same hand-painted cartoon style, outline thickness and shading as the reference weapon icons. Flat pure green (#00FF00) background, no text.")
		if not gen(sheet, prompt, "icons", "landscape", WEAPON_REFS):
			continue
		r = subprocess.run([sys.executable, str(ROOT / "tools/art/cut_items.py"), str(sheet), str(ROOT / "art/weapons"), *group],
						   cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
		print(((r.stdout or "") + (r.stderr or "")).strip().splitlines()[-1] if (r.stdout or r.stderr) else "", flush=True)


def main() -> None:
	ap = argparse.ArgumentParser()
	ap.add_argument("what", choices=["heroes", "weapons"])
	ap.add_argument("names", nargs="*")
	ap.add_argument("--force", action="store_true")
	a = ap.parse_args()
	heroes(a.names, a.force) if a.what == "heroes" else weapons(a.force)


if __name__ == "__main__":
	main()
