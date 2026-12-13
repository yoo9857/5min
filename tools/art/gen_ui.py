"""UI 키트(아이콘 · 패널 테두리 · 버튼 · 재화 칩 · 메달 · 탭바)를 만든다. 지시문은 art/ui/prompts.json.

  python tools/art/gen_ui.py generate            # raw/ 에 없는 원본만 ChatGPT 로 생성 (동시에 --jobs 개)
  python tools/art/gen_ui.py generate --only panel chip --force
  python tools/art/gen_ui.py process             # raw/ → icons/<이름>.png, kit/<이름>.png + kit/kit.json
  python tools/art/gen_ui.py generate --set battle   # 전투 HUD 전용 세트 (prompts.json 의 battle_kit → raw/battle/)
  python tools/art/gen_ui.py process --set battle    # raw/battle/ → kit_battle/<이름>.png + kit_battle/kit.json

부품마다 "ref"(기준 그림: 같은 재질로 맞출 때)와 "kind"(기본 ui, edit = ref 그림을 고쳐 그리기 → 상태만 다른 짝을 같은 모양으로)를 줄 수 있다.
process: 초록 배경 지우기(slice_sprites.chroma_key) → 내용만 오리기 → 목표 크기로 → 9분할 여백(margin × 짧은 변)을 kit.json 에.
게임(UiTheme · IconView)은 파일이 있으면 그 그림을, 없으면 코드로 그린 모양을 쓴다 → 직접 산 UI 팩도 같은 이름으로 넣으면 바로 교체.
"""
import argparse, json, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "art/ui"
sys.path.insert(0, str(Path(__file__).parent))
from slice_sprites import chroma_key  # noqa: E402

ICON_SIZE = 256
# 세트 이름 → (prompts.json 의 칸, 결과 폴더, 원본 폴더, 아이콘 시트도 만드는지)
SETS = {"lobby": ("kit", "kit", "raw", True), "battle": ("battle_kit", "kit_battle", "raw/battle", False)}


def spec():
    return json.loads((BASE / "prompts.json").read_text(encoding="utf-8"))


def jobs(s, kit_set="lobby"):
    """생성할 것만 (from_sheet 로 시안에서 오리는 부품은 생성하지 않는다)"""
    key, _, raw, with_icons = SETS[kit_set]
    out = [("icons", BASE / "raw/icons.png", "icons", "landscape", s["icons"]["prompt"] + " " + s["palette"], None)] if with_icons else []
    for name, k in s[key].items():
        if "from_sheet" not in k:
            out.append((name, BASE / raw / f"{name}.png", k.get("kind", "ui"), k["aspect"], k["prompt"] + " " + s["palette"], k.get("ref")))
    return out


def generate(only, force, n_jobs, kit_set="lobby"):
    s = spec()
    todo = [j for j in jobs(s, kit_set) if (not only or j[0] in only) and (force or not j[1].exists())]
    ref = ROOT / s["style_ref"] if s.get("style_ref") else None

    def run(j):
        name, out, kind, aspect, prompt, own_ref = j
        out.parent.mkdir(parents=True, exist_ok=True)
        cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), prompt, "--kind", kind, "--aspect", aspect]
        use_ref = ROOT / own_ref if own_ref else ref
        if use_ref is not None and use_ref.exists():
            cmd += ["--ref", str(use_ref)]
        r = subprocess.run(cmd,
                           cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding="utf-8", errors="replace")
        lines = (r.stdout + r.stderr).strip().splitlines()
        return name, r.returncode, " ".join([l for l in lines if l.startswith("!!")] + lines[-1:])

    print(f"생성 {len(todo)}개: {' '.join(j[0] for j in todo)}")
    with ThreadPoolExecutor(max(1, n_jobs)) as ex:
        results = list(ex.map(run, todo))
    for name, code, last in results:
        print(("ok   " if code == 0 else "FAIL ") + name + "  " + last)
    return 0 if all(code == 0 for _, code, _ in results) else 1


def flatten_middle(im: Image.Image, mx: int, my: int, axes: str) -> Image.Image:
    """9분할로 늘어나는 테두리 띠에서 장식(가운데 보석·방패·인장 등)을 지운다. 안쪽은 그대로 둔다.
    x: 위·아래 띠(높이 my)의 가운데 구간을 그 구간의 행별 중앙값으로 채움 (장식은 일부 열에만 있어 중앙값에서 빠짐).
    y: 왼·오른 띠(너비 mx)의 가운데 구간을 열별 중앙값으로 채움 (옆면이 곧은 패널용)."""
    a = np.asarray(im.convert("RGBA")).copy()
    h, w = a.shape[:2]
    if "x" in axes and w > mx * 2 + 4:
        for rows in (slice(0, my), slice(h - my, h)):
            band = a[rows, mx:w - mx, :]
            a[rows, mx:w - mx, :] = np.median(band, axis=1, keepdims=True).astype(np.uint8)
    if "y" in axes and h > my * 2 + 4:
        for cols in (slice(0, mx), slice(w - mx, w)):
            band = a[my:h - my, cols, :]
            a[my:h - my, cols, :] = np.median(band, axis=0, keepdims=True).astype(np.uint8)
    return Image.fromarray(a, "RGBA")


## 가장자리에서 이만큼(px) 안쪽까지 배경색(초록) 물을 뺀다
EDGE_DESPILL = 4


def despill_edge(im: Image.Image) -> Image.Image:
    """배경을 지운 뒤 테두리에 남는 초록 물만 뺀다: 투명한 곳에서 EDGE_DESPILL px 안쪽까지만 초록을 max(빨강, 파랑) 으로 누른다.
    그림 전체에 하면 청록 보석 색이 바뀌므로 가장자리만."""
    a = np.asarray(im.convert("RGBA")).copy()
    solid = Image.fromarray(((a[:, :, 3] > 40) * 255).astype(np.uint8))
    inner = np.asarray(solid.filter(ImageFilter.MinFilter(EDGE_DESPILL * 2 + 1))) > 0
    edge = ~inner
    a[:, :, 1] = np.where(edge, np.minimum(a[:, :, 1], np.maximum(a[:, :, 0], a[:, :, 2])), a[:, :, 1])
    return Image.fromarray(a, "RGBA")


def cut(path: Path) -> Image.Image:
    im = despill_edge(chroma_key(Image.open(path)))
    box = im.getbbox()
    return im.crop(box) if box else im


def process(kit_set="lobby"):
    s = spec()
    key, out_dir, raw, with_icons = SETS[kit_set]
    made = []
    raw_icons = BASE / "raw/icons.png"
    if with_icons and raw_icons.exists():
        sliced = BASE / "raw/icons_sliced"
        names = s["icons"]["names"]
        subprocess.run([sys.executable, str(ROOT / "tools/art/slice_sprites.py"), str(raw_icons), str(sliced),
                        "--anims", f"idle:0-{len(names) - 1}"], cwd=ROOT, check=True, stdin=subprocess.DEVNULL)
        (BASE / "icons").mkdir(exist_ok=True)
        for i, name in enumerate(names):
            fr = Image.open(sliced / f"frame_{i:02d}.png").convert("RGBA")
            fr = fr.crop(fr.getbbox())
            k = (ICON_SIZE - 8) / max(fr.size)
            fr = fr.resize((max(1, round(fr.width * k)), max(1, round(fr.height * k))), Image.LANCZOS)
            canvas = Image.new("RGBA", (ICON_SIZE, ICON_SIZE), (0, 0, 0, 0))
            canvas.alpha_composite(fr, ((ICON_SIZE - fr.width) // 2, (ICON_SIZE - fr.height) // 2))
            out = BASE / "icons" / f"{name}.png"
            canvas.save(out)
            made.append(f"icons/{name}")
    kit_meta = {}
    (BASE / out_dir).mkdir(exist_ok=True)
    for old in (BASE / out_dir).glob("*.png"):
        if old.stem not in s[key]:
            old.unlink()
            Path(str(old) + ".import").unlink(missing_ok=True)
    sheets = {}
    for name, k in s[key].items():
        if "from_sheet" in k:
            sheet_path, box = k["from_sheet"]
            if sheet_path not in sheets:
                sheets[sheet_path] = chroma_key(Image.open(ROOT / sheet_path))
            im = sheets[sheet_path].crop(tuple(box))
            im = im.crop(im.getbbox())
        else:
            src = BASE / raw / f"{name}.png"
            if not src.exists():
                continue
            im = cut(src)
        w, h = k["size"]
        im = im.resize((w, h), Image.LANCZOS)
        mx, my = k["margin_px"]
        if k.get("flatten"):
            im = flatten_middle(im, mx, my, k["flatten"])
        out = BASE / out_dir / f"{name}.png"
        im.save(out)
        kit_meta[name] = {"margin_x": mx, "margin_y": my, "size": [w, h]}
        made.append(f"kit/{name}")
    (BASE / out_dir / "kit.json").write_text(json.dumps(kit_meta, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    missing = [j[0] for j in jobs(s, kit_set) if not any(m.endswith("/" + j[0]) or (j[0] == "icons" and m.startswith("icons/")) for m in made)]
    missing += [n for n, k in s[key].items() if "from_sheet" in k and f"kit/{n}" not in made]
    print(f"처리 {len(made)}개" + (f"   (원본 없음: {' '.join(missing)})" if missing else ""))
    return 1 if missing else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["generate", "process"])
    ap.add_argument("--only", nargs="*", default=[])
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--jobs", type=int, default=7)
    ap.add_argument("--set", dest="kit_set", choices=list(SETS), default="lobby", help="lobby = 로비 키트(kit/), battle = 전투 HUD 키트(kit_battle/)")
    a = ap.parse_args()
    sys.exit(generate(set(a.only), a.force, a.jobs, a.kit_set) if a.cmd == "generate" else process(a.kit_set))


if __name__ == "__main__":
    main()
