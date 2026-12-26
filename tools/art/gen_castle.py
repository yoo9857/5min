"""3장 성의 마물 그림을 그린다. 지시문은 art/sprites/raw/castle/prompts.json (사용자의 구독 한도를 쓴다: 한 번에 하나씩)

  python tools/art/gen_castle.py [이름 …] [--force]     raw/castle/<이름>.png 이 없는 것만
기준 그림: style = 이 게임의 마물 모음 (골렘 · 오크 · 종탑 골렘), kin = 숲 마물과 이미 맞춰 둔 성의 무리, 그 밖의 이름 = 먼저 그린 raw/castle/<이름>.png
"""
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "art/sprites/raw/castle"
STYLE = ("art/sprites/golem_boss/frame_00.png", "art/sprites/orc_elite/frame_00.png", "art/sprites/goblin/frame_00.png", "art/sprites/frost/belfry/frame_00.png")
KIN = ("art/sprites/goblin/frame_00.png", "art/sprites/castle/skeleton/frame_00.png", "art/sprites/orc_elite/frame_00.png", "art/sprites/castle/bulwark/frame_00.png")


def style(name, pictures) -> Path:
    """마물 넷을 초록 바탕에 나란히 놓은 그림체 기준"""
    out = ROOT / f"art/build/terrain_refs/castle_{name}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    cels = [Image.open(ROOT / p).convert("RGBA") for p in pictures]
    page = Image.new("RGBA", (460 * len(cels), 460), (0, 255, 0, 255))
    for i, im in enumerate(cels):
        im = im.resize((round(im.width * 400 / im.height), 400), Image.LANCZOS)
        page.alpha_composite(im, (460 * i + (460 - im.width) // 2, 30))
    page.convert("RGB").save(out)
    return out


def main():
    spec = json.loads((RAW / "prompts.json").read_text(encoding="utf-8"))
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or [k for k in spec if not k.startswith("_")]
    for name in names:
        out, job = RAW / f"{name}.png", spec[name]
        if out.exists() and "--force" not in sys.argv:
            continue
        cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), job["prompt"], "--kind", job["kind"], "--aspect", job["aspect"]]
        for ref in job["refs"]:
            cmd += ["--ref", str(style(ref, {"style": STYLE, "kin": KIN}[ref]) if ref in ("style", "kin") else RAW / f"{ref}.png")]
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
        print(("ok   " if r.returncode == 0 else "FAIL ") + name, ((r.stdout + r.stderr).strip().splitlines() or [""])[-1][:200], flush=True)
        if r.returncode:
            sys.exit(1)


if __name__ == "__main__":
    main()
