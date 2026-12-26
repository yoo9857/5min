"""전투 보급 카드 그림 14장, 가로 화면 금고 칸, 결과 창 테두리 장식을 만든다. 지시문은 art/ui/supply/prompts.json · art/ui/battle/prompts.json.
    python tools/art/gen_supply.py generate   # raw/ 에 없는 원본만 ChatGPT 로 생성 (gen_image.py, 동시에)
    python tools/art/gen_supply.py process    # raw/ → art/ui/supply/<카드 id>.png · art/ui/battle/<이름>.png
시트는 칸 순서대로 자른다: 초록 배경을 지우고(slice_sprites.chroma_key) 덩어리마다 가장 가까운 칸에 붙여, 튄 불꽃 · 얼음 조각도 제 그림에 남는다."""
import argparse, json, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
SUPPLY = ROOT / "art/ui/supply"
BATTLE = ROOT / "art/ui/battle"
sys.path.insert(0, str(Path(__file__).parent))
from slice_sprites import chroma_key  # noqa: E402

SIZE = 384
MARGIN = 8
DUST = 24
MIDDLE = 24
SEAM = 24


def load(folder: Path) -> dict:
    return json.loads((folder / "prompts.json").read_text(encoding="utf-8"))


def generate(force: bool, only: list[str]) -> int:
    todo = []
    supply = load(SUPPLY)
    for name, s in supply["sheets"].items():
        todo.append((SUPPLY / "raw" / f"{name}.png", s["prompt"], "icons", s["aspect"], supply["style_ref"]))
    battle = load(BATTLE)
    for name, s in battle["pieces"].items():
        todo.append((BATTLE / "raw" / f"{name}.png", s["prompt"], "ui", s["aspect"], s.get("style_ref", battle["style_ref"])))
    for name, s in battle["sheets"].items():
        todo.append((BATTLE / "raw" / f"{name}.png", s["prompt"], "icons", s["aspect"], s["style_ref"]))
    todo = [t for t in todo if (force or not t[0].exists()) and (not only or t[0].stem in only)]

    def run(job):
        out, prompt, kind, aspect, ref = job
        cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), prompt, "--kind", kind, "--aspect", aspect, "--ref", str(ROOT / ref)]
        r = subprocess.run(cmd, cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding="utf-8", errors="replace")
        return out.name, r.returncode, (r.stdout + r.stderr).strip().splitlines()[-1:]

    print(f"생성 {len(todo)}장: {' '.join(t[0].stem for t in todo)}")
    with ThreadPoolExecutor(max(1, len(todo))) as pool:
        results = list(pool.map(run, todo))
    for name, code, last in results:
        print("ok  " if code == 0 else "FAIL", name, last)
    return 0 if all(code == 0 for _, code, _ in results) else 1


def fade_beam(im: Image.Image, sides: list[float]) -> Image.Image:
    """배경의 초록과 섞이며 흐려지는 빛줄기 끝(왼쪽 · 오른쪽 폭 비율 sides)을 제 색 그대로 투명하게 바꾼다"""
    a = np.array(im).astype(np.float32)
    x0, _, x1, _ = im.getbbox()
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    ends = np.zeros(a.shape[:2], bool)
    ends[:, x0:int(x0 + (x1 - x0) * sides[0])] = True
    ends[:, int(x1 - (x1 - x0) * sides[1]):x1] = True
    glow = np.clip((np.minimum(r, b) - g) / 90.0, 0.0, 1.0)
    a[..., 3] = np.where(ends, a[..., 3] * glow, a[..., 3])
    for c, v in enumerate((255.0, 120.0, 205.0)):
        a[..., c] = np.where(ends, a[..., c] * glow + v * (1.0 - glow), a[..., c])
    return Image.fromarray(a.astype(np.uint8))


def tight(im: Image.Image) -> Image.Image:
    """크기를 바꾸지 않고 둘레만 MARGIN 남기고 자른다 (한 장의 조각들이 같은 배율로 남아야 할 때)"""
    x0, y0, x1, y1 = im.getchannel("A").point(lambda v: 255 if v > DUST else 0).getbbox()
    return im.crop((x0 - MARGIN, y0 - MARGIN, x1 + MARGIN, y1 + MARGIN))


def squeeze(im: Image.Image, cap: int) -> Image.Image:
    """양 끝 cap 픽셀만 남기고 늘어날 가운데를 MIDDLE 폭의 평균 색으로 줄인다. 이음매는 SEAM 폭으로 서서히 섞는다"""
    a = np.array(im).astype(np.float32)
    mean = a[:, cap:-cap].mean(axis=1, keepdims=True)
    left, right = a[:, :cap].copy(), a[:, -cap:].copy()
    w = np.linspace(0, 1, SEAM)[None, :, None]
    left[:, -SEAM:] = left[:, -SEAM:] * (1 - w) + mean * w
    right[:, :SEAM] = mean * (1 - w) + right[:, :SEAM] * w
    return Image.fromarray(np.concatenate([left, np.repeat(mean, MIDDLE, axis=1), right], axis=1).round().astype(np.uint8))


def hollow(im: Image.Image) -> Image.Image:
    """금테만 남기고 안쪽 바탕을 비운다 (바탕색은 게임이 결과에 맞춰 칠한다): 한가운데와 이어진, 금빛이 아닌 곳"""
    a = np.array(im).astype(np.float32)
    parts, _ = ndimage.label((a[..., 0] < 150) & (a[..., 3] > 250))
    face = ndimage.binary_erosion(parts == parts[im.height // 2, im.width // 2])
    a[..., 3] *= 1 - np.clip(ndimage.gaussian_filter(face.astype(np.float32), 1.2), 0, 1)
    return Image.fromarray(a.round().astype(np.uint8))


def lift(folder: Path, card: str, gem: str) -> None:
    """틀의 위 가운데 보석을 따로 떼고(늘어나는 자리라 함께 두면 번진다) 그 자리를 옆의 테로 메운다"""
    a = np.array(Image.open(folder / f"{card}.png"))
    mid, half, deep = a.shape[1] // 2, 34, a.shape[0] // 5
    one = np.zeros_like(a)
    one[:deep, mid - half:mid + half] = a[:deep, mid - half:mid + half]
    rail = a[:deep, mid - half - 6].copy()
    a[:deep, mid - half:mid + half] = rail[:, None]
    top = one[:deep, mid - half:mid + half]
    top[(np.abs(top.astype(int) - rail[:, None].astype(int)).sum(axis=2) < 24)] = 0
    Image.fromarray(a).save(folder / f"{card}.png", optimize=True)
    tight(Image.fromarray(one)).save(folder / f"{gem}.png", optimize=True)


def fit(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    im = im.crop(im.getchannel("A").point(lambda v: 255 if v > DUST else 0).getbbox())
    k = min((size[0] - MARGIN * 2) / im.width, (size[1] - MARGIN * 2) / im.height)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    out = Image.new("RGBA", size)
    out.paste(im, ((size[0] - im.width) // 2, (size[1] - im.height) // 2))
    return out


def cut(folder: Path, side: int, only: list[str]) -> None:
    for name, s in load(folder)["sheets"].items():
        if s.get("baked") or (only and name not in only):
            continue
        im = chroma_key(Image.open(folder / "raw" / f"{name}.png"), True)
        a = np.array(im)
        # rows = 줄마다 칸 수가 다른 장 (긴 띠 한 줄, 작은 조각 네 개 한 줄), 아니면 grid = 가로 · 세로 칸 수
        lines = s.get("rows") or [s["grid"][0]] * s["grid"][1]
        places = [(r, c) for r, wide in enumerate(lines) for c in range(wide)]
        blobs, count = ndimage.label(a[..., 3] > DUST, structure=np.ones((3, 3)))
        middles = np.array(ndimage.center_of_mass(a[..., 3] > DUST, blobs, range(1, count + 1)))
        sizes = ndimage.sum(a[..., 3] > DUST, blobs, range(1, count + 1))
        down = np.clip((middles[:, 0] / im.height * len(lines)).astype(int), 0, len(lines) - 1)
        cells = [(r, min(int(x / im.width * lines[r]), lines[r] - 1)) for r, x in zip(down, middles[:, 1])]
        for i, card in enumerate(s["cells"]):
            mine = [k + 1 for k in range(count) if sizes[k] > DUST and cells[k] == places[i]]
            one = a.copy()
            one[~np.isin(blobs, mine)] = 0
            picture = Image.fromarray(one)
            if card in s.get("beams", {}):
                picture = fade_beam(picture, s["beams"][card])
            if card in s.get("caps", {}):
                picture = squeeze(tight(picture), s["caps"][card])
            (tight(picture) if s.get("tight") else fit(picture, (s.get("size", side),) * 2)).save(folder / f"{card}.png", optimize=True)
            print(card, len(mine), "덩어리")
        for card, gem in s.get("jewel", {}).items():
            lift(folder, card, gem)
        for empty, card in s.get("hollow", {}).items():
            hollow(Image.open(folder / f"{card}.png")).save(folder / f"{empty}.png", optimize=True)


def process(only: list[str]) -> int:
    cut(SUPPLY, SIZE, only)
    cut(BATTLE, SIZE, only)
    for name, s in load(BATTLE)["pieces"].items():
        if only and name not in only:
            continue
        fit(chroma_key(Image.open(BATTLE / "raw" / f"{name}.png"), True), tuple(s["size"])).save(BATTLE / f"{name}.png", optimize=True)
        print(name, s["size"])
    return 0


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("step", choices=["generate", "process"])
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--only", nargs="*", default=[], help="원본 이름만 (예: result_trim)")
    args = ap.parse_args()
    sys.exit(generate(args.force, args.only) if args.step == "generate" else process(args.only))
