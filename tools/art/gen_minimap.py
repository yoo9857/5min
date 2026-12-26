"""전투 미니맵의 손그림 바탕 (art/ui/minimap/<전장>.jpg, game/ui/minimap.gd 가 깐다).
전장마다 실제 땅을 위에서 찍은 밑그림(minimap_guide.tscn)을 ChatGPT 에 주고, 길 · 강 · 다리 자리는 그대로 둔 채 그림만 새로 그리게 한다. 한 장에 세 전장씩.
    godot --path . --resolution 600x600 res://tools/art/minimap_guide.tscn      # 밑그림 → art/build/minimap/
    python tools/art/gen_minimap.py generate [전장 …]                            # 원본이 없는 묶음만 (전장 이름을 주면 그 전장이 든 묶음을 다시)
    python tools/art/gen_minimap.py process                                     # 자르고 줄여 게임용으로 + 지문(baked.json)
    python tools/art/gen_minimap.py check                                       # 밑그림과 나란히 붙인 비교표 → art/build/minimap/_check.jpg
전장(data/config/maps)을 고치면 지문이 어긋나 시험이 알린다 → 밑그림부터 다시."""
import hashlib, json, subprocess, sys
from pathlib import Path

from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
GUIDE = ROOT / "art/build/minimap"
OUT = ROOT / "art/ui/minimap"
RAW = OUT / "raw"
MAPS = [f"forest_{i}" for i in range(1, 11)] + ["long_night"] + [f"pass_{i}" for i in range(1, 11)]
PER = 3
SHEET = (1536, 1024)
CELL = (512, 683)
TOP = (SHEET[1] - CELL[1]) // 2
SIZE = (480, 640)
BAR = (28, 24, 38)
STYLE = ROOT / "art/ui/battle/raw/_hud_concept.png"
PROMPT = (
    "Repaint the THREE upright map panels of the first attached image as three finished hand-painted MINIMAPS. Same canvas, same three "
    "panels side by side, same panel edges, and the same plain dark bars above and below them. In every panel EVERY road, fork, river, "
    "bridge, pond, clump of trees and the round stone plaza stays EXACTLY at the same place with the same course: the game lays moving "
    "markers over it. Do not add, remove, straighten or shift any road. What changes is the painting: a clear, charming miniature "
    "storybook map that reads at the size of a postage stamp. Roads: clean smooth ribbons, clearly lighter than the land and a little "
    "wider than in the guide, warm cream sand with a thin dark brown edge (on snow panels: warm honey-tan trodden paths with a dark blue-"
    "grey edge; on the burnt night panel: pale ash-rose paths). Water: smooth saturated ribbon with a light shore line; bridges are small "
    "clear wooden planks. Land: calm, softly painted, few details, keep each panel's own season and colour mood (spring green, autumn "
    "rust, teal, moonlit blue, snow, pink dusk snow, burnt night) but cleaner and richer. Trees: small plump rounded clumps with a soft "
    "shadow, the outer forest a soft darker border of the same clumps. Centre plaza: a small round pale stone disc with one tiny glowing "
    "teal tree. No fog patches, no noise, no scattered specks, no characters, no gates, no icons, no frame, no letters. ")


def sheets() -> list[tuple[str, list[str]]]:
    return [(f"maps_{i // PER + 1}", MAPS[i:i + PER]) for i in range(0, len(MAPS), PER)]


def box(i: int) -> tuple[int, int, int, int]:
    return (i * CELL[0], TOP, (i + 1) * CELL[0], TOP + CELL[1])


def generate(only: list[str]) -> int:
    RAW.mkdir(parents=True, exist_ok=True)
    (RAW / ".gdignore").touch()
    failed = 0
    for name, maps in sheets():
        out = RAW / f"{name}.png"
        if (only and not set(only) & set(maps)) or (not only and out.exists()):
            continue
        guide = Image.new("RGB", SHEET, BAR)
        for i, m in enumerate(maps):
            guide.paste(Image.open(GUIDE / f"{m}.png").convert("RGB").resize(CELL, Image.LANCZOS), box(i)[:2])
        sheet = GUIDE / f"_{name}.png"
        guide.save(sheet)
        cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), PROMPT, "--kind", "minimap", "--aspect", "landscape", "--ref", str(sheet), "--ref", str(STYLE)]
        failed += subprocess.run(cmd, cwd=ROOT, stdin=subprocess.DEVNULL).returncode
    return failed


def process() -> int:
    for name, maps in sheets():
        if not (RAW / f"{name}.png").exists():
            print("원본 없음", name)
            continue
        sheet = Image.open(RAW / f"{name}.png").convert("RGB").resize(SHEET, Image.LANCZOS)
        for i, m in enumerate(maps):
            sheet.crop(box(i)).resize(SIZE, Image.LANCZOS).save(OUT / f"{m}.jpg", quality=90, optimize=True)
    prints = {m: hashlib.md5((ROOT / f"data/config/maps/{m}.json").read_bytes().replace(b"\r", b"")).hexdigest() for m in MAPS if (OUT / f"{m}.jpg").exists()}
    prints = json.loads((OUT / "baked.json").read_text(encoding="utf-8")) | prints  # 3장은 court_minimap.py 가 적는다
    (OUT / "baked.json").write_text(json.dumps(prints, indent="\t") + "\n", encoding="utf-8", newline="\n")
    print(len(prints), "장")
    return 0


def check() -> int:
    made = [m for m in MAPS if (OUT / f"{m}.jpg").exists()]
    w, h = 240, 320
    table = Image.new("RGB", (w * 7, h * 3 * -(-len(made) // 7)))
    for i, m in enumerate(made):
        a = Image.open(GUIDE / f"{m}.png").convert("RGB").resize((w, h), Image.LANCZOS)
        b = Image.open(OUT / f"{m}.jpg").convert("RGB").resize((w, h), Image.LANCZOS)
        for j, im in enumerate([a, b, Image.blend(a, b, 0.5)]):
            table.paste(im, (i % 7 * w, (i // 7 * 3 + j) * h))
    table.save(GUIDE / "_check.jpg", quality=88)
    print(GUIDE / "_check.jpg")
    return 0


if __name__ == "__main__":
    step = sys.argv[1] if len(sys.argv) > 1 else ""
    if step not in ("generate", "process", "check"):
        sys.exit(__doc__)
    sys.exit(generate(sys.argv[2:]) if step == "generate" else {"process": process, "check": check}[step]())
