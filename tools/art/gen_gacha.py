"""뽑기 화면 그림을 만든다. 지시문은 art/gacha/prompts.json.

  python tools/art/gen_gacha.py generate [이름 …] [--force] [--engine agy|codex]   # 원본 → art/gacha/raw/<이름>.png (한 번에 하나씩)
  python tools/art/gen_gacha.py process                                          # 원본 → art/gacha/<이름>.jpg (배너) · <이름>.png (조각)

배너: 가로 그림을 BANNER 크기 비율로 가운데 잘라 줄인다 (왼쪽은 글자 자리). 조각: 초록 배경을 지우고 테두리의 초록 물을 뺀 뒤 size 로 줄인다.
게임은 그림이 있으면 그림, 없으면 코드 도형이라 일부만 있어도 된다.
"""
import argparse, json, os, subprocess, sys
from pathlib import Path

from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "art/gacha"
sys.path.insert(0, str(Path(__file__).parent))
from slice_sprites import chroma_key  # noqa: E402
from gen_ui import despill_edge  # noqa: E402

BANNER = (1344, 612)


def spec() -> dict:
    return json.loads((BASE / "prompts.json").read_text(encoding="utf-8"))


def jobs(s: dict) -> dict:
    out = {}
    for name, item in s["banners"].items():
        out[name] = {"kind": "key", "aspect": "landscape", "prompt": s["banner_style"] + item["prompt"], "refs": item.get("refs", [])}
    for name, item in s.get("backgrounds", {}).items():
        out[name] = {"kind": "key", "aspect": "portrait", "prompt": item["prompt"], "refs": item.get("refs", [])}
    for name, item in s.get("glows", {}).items():
        out[name] = {"kind": "key", "aspect": "square", "prompt": item["prompt"], "refs": item.get("refs", [])}
    for name, item in s["pieces"].items():
        out[name] = {"kind": item["kind"], "aspect": item["aspect"], "prompt": item["prompt"], "refs": item.get("refs", [])}
    return out


def generate(names: list, force: bool, engine: str) -> int:
    todo = jobs(spec())
    failed = 0
    for name, job in todo.items():
        if names and name not in names:
            continue
        out = BASE / "raw" / f"{name}.png"
        if out.exists() and not force:
            print(f"이미 있음: {name}")
            continue
        cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), job["prompt"], "--kind", job["kind"], "--aspect", job["aspect"], "--engine", engine]
        for ref in job["refs"]:
            if (ROOT / ref).exists():
                cmd += ["--ref", str(ROOT / ref)]
        r = subprocess.run(cmd, cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding="utf-8", errors="replace")
        lines = ((r.stdout or "") + (r.stderr or "")).strip().splitlines()
        print(("ok   " if r.returncode == 0 and out.exists() else "FAIL ") + name + "  " + (lines[-1] if lines else ""), flush=True)
        failed += 0 if r.returncode == 0 and out.exists() else 1
    return failed


## 검은 배경으로 보는 밝기 (이보다 어두운 것은 완전히 투명)
GLOW_FLOOR = 10


def glow_to_alpha(im: Image.Image, size: tuple) -> Image.Image:
    """검은 배경의 빛나는 그림 → 투명 배경. 투명도 = 가장 밝은 색 채널, 색 = 흰색 (게임이 입히는 색이 그대로 나온다).
    가운데에 맞춰 정사각형으로 자르고 size 로 줄인다."""
    import numpy as np
    im = im.convert("RGB")
    side = min(im.size)
    im = im.crop(((im.width - side) // 2, (im.height - side) // 2, (im.width - side) // 2 + side, (im.height - side) // 2 + side)).resize(size, Image.LANCZOS)
    rgb = np.asarray(im).astype(np.float64)
    alpha = np.clip((rgb.max(axis=2) - GLOW_FLOOR) / (255.0 - GLOW_FLOOR), 0.0, 1.0)
    color = np.full_like(rgb, 255.0)
    out = np.dstack([color, alpha * 255.0]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def process() -> int:
    s = spec()
    made = []
    for name in s["banners"]:
        src = BASE / "raw" / f"{name}.png"
        if not src.exists():
            continue
        im = Image.open(src).convert("RGB")
        want = BANNER[0] / BANNER[1]
        if im.width / im.height > want:
            w = round(im.height * want)
            im = im.crop(((im.width - w) // 2, 0, (im.width - w) // 2 + w, im.height))
        else:
            h = round(im.width / want)
            top = (im.height - h) // 2
            im = im.crop((0, top, im.width, top + h))
        im.resize(BANNER, Image.LANCZOS).save(BASE / f"{name}.jpg", quality=90)
        made.append(name)
    for name, item in s["pieces"].items():
        src = BASE / "raw" / f"{name}.png"
        if not src.exists():
            continue
        im = despill_edge(chroma_key(Image.open(src)))
        im = im.crop(im.getbbox())
        im.resize(tuple(item["size"]), Image.LANCZOS).save(BASE / f"{name}.png")
        made.append(name)
    for name, item in s.get("backgrounds", {}).items():
        src = BASE / "raw" / f"{name}.png"
        if not src.exists():
            continue
        im = Image.open(src).convert("RGB")
        w, h = item["size"]
        k = max(w / im.width, h / im.height)
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
        left, top = (im.width - w) // 2, (im.height - h) // 2
        im.crop((left, top, left + w, top + h)).save(BASE / f"{name}.jpg", quality=90)
        made.append(name)
    for name, item in s.get("glows", {}).items():
        src = BASE / "raw" / f"{name}.png"
        if not src.exists():
            continue
        glow_to_alpha(Image.open(src), tuple(item["size"])).save(BASE / f"{name}.png")
        made.append(name)
    missing = [n for n in list(s["banners"]) + list(s.get("backgrounds", {})) + list(s.get("glows", {})) + list(s["pieces"]) if n not in made]
    print(f"처리 {len(made)}개: {' '.join(made)}" + (f"   (원본 없음: {' '.join(missing)})" if missing else ""))
    return 0


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["generate", "process"])
    ap.add_argument("names", nargs="*")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--engine", choices=["codex", "agy"], default=os.environ.get("GEN_IMAGE_ENGINE", "codex"))
    a = ap.parse_args()
    sys.exit(generate(a.names, a.force, a.engine) if a.cmd == "generate" else process())


if __name__ == "__main__":
    main()
