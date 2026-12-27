"""이야기 화면(로비 [전투] 탭)의 그림: 챕터 지도 · 스테이지 마디. 지시문은 art/story/prompts.json.

  python tools/art/gen_story.py guide               # 스테이지 자리(stages.csv x · y) → art/story/raw/guide_<챕터>.png (지도 생성의 배치 안내)
  python tools/art/gen_story.py generate [--only 이름…] [--force]   # raw/ 에 없는 것만 ChatGPT 로 생성 (지도 ch_* · 마디 시트 nodes)
  python tools/art/gen_story.py trails              # 지도 그림에서 스테이지 사이 모래길을 찾아 art/story/trails.json (process 가 끝에 같이 돌린다)
  python tools/art/gen_story.py process             # raw/ch_*.png → art/story/ch_*.jpg, 시트(names 가 있는 것: 마디 · 별 · 길 · 도장 · 상자) → <이름>.png

지도는 세로로 긴 그림(1024 × 1536, StageMap.MAP_ASPECT)이고 화면에서는 위아래로 넘겨 본다. 마디 자리는 그림 기준 0~1 이므로
안내 그림도 같은 크기로 그린다 → 그림 속 빈터와 게임의 마디가 같은 자리에 온다.
게임(BattlePage · StageMap)은 파일이 있으면 그 그림을, 없으면 임시 그림 · 도형을 쓴다.
"""
import argparse, csv, json, subprocess, sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "art/story"
RAW = BASE / "raw"
CHECK_DIR = ROOT / "art/build"
sys.path.insert(0, str(Path(__file__).parent))
from slice_sprites import chroma_key  # noqa: E402

## 지도 그림 크기 (세로로 길다 — game/app/pages/stage_map.gd MAP_ASPECT 와 같은 비율)
GEN_SIZE = (1024, 1536)
NODE_SIZE = 256
## 길 찾기: 격자 크기, 모래길 색 범위(PIL HSV 0~255: 색상 · 채도 · 최소 밝기), 길 밖 한 칸의 비용, 다듬는 폭 · 몇 칸마다 한 점
TRAIL_GRID = (256, 384)
ROAD_HUE = (20, 38)
ROAD_SAT = (70, 175)
ROAD_MIN_VALUE = 175
OFF_ROAD_COST = 40.0
TRAIL_SMOOTH = 3
TRAIL_EVERY = 4
## 테두리(frame): 잰 두께에 더하는 여유(px), 늘이지 않고 그대로 둘 모서리 크기(두께 배수 — 모서리 장식이 들어갈 만큼)
FRAME_EXTRA = 2
FRAME_CORNER = 3.2
## 시트에서 그림 사이로 보는 빈 세로줄 수 (px)
SHEET_GAP = 20
JPG_QUALITY = 92


def spec() -> dict:
    return json.loads((BASE / "prompts.json").read_text(encoding="utf-8"))


def stages(chapter: str) -> list[dict]:
    path = ROOT / "data/source/stages.csv"
    lines = [l for l in path.read_text(encoding="utf-8-sig").splitlines() if l.strip() and not l.startswith("#")]
    rows = [r for r in csv.DictReader(lines) if r["chapter"] == chapter]
    return sorted(rows, key=lambda r: int(r["order"]))


def guide(chapter: str) -> Path | None:
    rows = stages(chapter)
    if not rows:
        return None
    x0, y0, x1, y1 = 0, 0, GEN_SIZE[0], GEN_SIZE[1]
    img = Image.new("RGB", GEN_SIZE, (196, 170, 120))
    d = ImageDraw.Draw(img)
    pts = [(x0 + float(r["x"]) * (x1 - x0), y0 + float(r["y"]) * (y1 - y0)) for r in rows]
    d.line(pts, fill=(110, 110, 110), width=14, joint="curve")
    for (x, y), r in zip(pts, rows):
        rad = 62 if r.get("boss", "").strip().lower() == "true" else 46
        d.ellipse((x - rad, y - rad, x + rad, y + rad), fill=(255, 255, 255), outline=(60, 60, 60), width=4)
    out = RAW / f"guide_{chapter}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    return out


def generate(only: list[str], force: bool) -> bool:
    s = spec()
    ok = True
    for name, item in s["art"].items():
        out = RAW / f"{name}.png"
        if (only and name not in only) or (out.exists() and not force):
            continue
        cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), item["prompt"] + " " + s.get("palette", ""),
               "--kind", item["kind"], "--aspect", item.get("aspect", "portrait")]
        if item.get("chapter"):
            g = guide(item["chapter"])
            if g is not None:
                cmd += ["--ref", str(g)]
        for extra in item.get("refs", []):
            if (ROOT / extra).exists():
                cmd += ["--ref", str(ROOT / extra)]
        r = subprocess.run(cmd, cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding="utf-8", errors="replace")
        lines = (r.stdout + r.stderr).strip().splitlines()
        print(name, "→", " ".join([l for l in lines if l.startswith("!!")] + lines[-1:]))
        ok = ok and r.returncode == 0
    return ok


def process() -> None:
    for name in spec()["art"]:
        src = RAW / f"{name}.png"
        if not src.exists():
            print(f"-- {name}: 원본 없음 (generate)")
            continue
        if spec()["art"][name].get("frame"):
            img = np.array(chroma_key(Image.open(src), despill=True).convert("RGBA"))
            solid = img[:, :, 3] > 128
            ys, xs = np.nonzero(solid)
            img, solid = img[ys.min():ys.max() + 1, xs.min():xs.max() + 1], solid[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            # 그래픽 메모리 압축은 4의 배수라야 한다: 늘어나는 가운데 띠에서 한두 줄을 빼면 모서리 장식은 그대로다
            for axis in (0, 1):
                cut = np.arange(img.shape[axis] % 4) + img.shape[axis] // 2
                img, solid = np.delete(img, cut, axis), np.delete(solid, cut, axis)
            h, w = solid.shape
            mid_row, mid_col = _longest_gap(solid[h // 2]), _longest_gap(solid[:, w // 2])
            if mid_row is None or mid_col is None:
                print(f"!! {name}: 테두리 안쪽이 비어 있지 않다 — 다시 생성 (generate --force --only {name})")
                continue
            margin = [mid_row[0] + FRAME_EXTRA, mid_col[0] + FRAME_EXTRA, w - 1 - mid_row[1] + FRAME_EXTRA, h - 1 - mid_col[1] + FRAME_EXTRA]
            corner = max(margin) * FRAME_CORNER
            Image.fromarray(img).save(BASE / f"{name}.png")
            meta_path = BASE / "meta.json"
            meta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}
            meta[name] = {"margin": margin, "corner": int(corner), "size": [w, h]}
            meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent="	") + chr(10), encoding="utf-8")
            print(f"{name} → art/story/{name}.png ({w}×{h}) · 테두리 두께 {margin} · 모서리 {int(corner)}px")
            continue
        names = spec()["art"][name].get("names")
        if names:
            sheet = np.array(chroma_key(Image.open(src), despill=True).convert("RGBA"))
            cols = np.nonzero((sheet[:, :, 3] > 40).any(axis=0))[0]
            runs, start = [], cols[0]
            for a, b in zip(cols, cols[1:]):
                if b - a > SHEET_GAP:
                    runs.append((start, a))
                    start = b
            runs.append((start, cols[-1]))
            runs = sorted(runs, key=lambda r: r[1] - r[0], reverse=True)[:len(names)]
            if len(runs) < len(names):
                # 빛 번짐이 이웃 그림에 닿아 빈 줄이 없다 → 시트를 같은 너비 칸으로 나눈다 (지시문이 한 줄에 고르게 놓게 한다)
                cell = sheet.shape[1] / len(names)
                runs = [(int(i * cell), int((i + 1) * cell) - 1) for i in range(len(names))]
                print(f"   {name}: 그림 사이가 붙어 있어 같은 너비 {len(names)}칸으로 나눔 — 잘린 곳이 없는지 눈으로 확인")
            for out_name, (a, b) in zip(names, sorted(runs)):
                part = sheet[:, a:b + 1]
                ys = np.nonzero((part[:, :, 3] > 40).any(axis=1))[0]
                im = Image.fromarray(part[ys[0]:ys[-1] + 1])
                side = max(im.size)
                canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
                canvas.alpha_composite(im, ((side - im.width) // 2, (side - im.height) // 2))
                canvas.resize((NODE_SIZE, NODE_SIZE), Image.LANCZOS).save(BASE / f"{out_name}.png")
            print(f"{name} → " + " · ".join(f"{n}.png" for n in names))
        else:
            im = Image.open(src).convert("RGB").resize(GEN_SIZE, Image.LANCZOS)
            im.save(BASE / f"{name}.jpg", quality=JPG_QUALITY)
            stale = BASE / f"{name}.png"
            if stale.exists():
                stale.unlink()
                Path(str(stale) + ".import").unlink(missing_ok=True)
            print(f"{name} → art/story/{name}.jpg ({im.width}×{im.height})")


def _longest_gap(line: np.ndarray) -> tuple[int, int] | None:
    """한 줄에서 가장 긴 빈(투명) 구간의 (처음, 끝) — 테두리 안쪽 구멍"""
    best, start = None, None
    for i, filled in enumerate(list(line) + [True]):
        if not filled and start is None:
            start = i
        elif filled and start is not None:
            if best is None or i - start > best[1] - best[0] + 1:
                best = (start, i - 1)
            start = None
    return best


def road_mask(img: Image.Image) -> np.ndarray:
    """지도 그림에서 모래길로 보이는 픽셀 (밝고 누런 색)"""
    hsv = np.array(img.convert("HSV")).astype(int)
    h, sat, val = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]
    return (h >= ROAD_HUE[0]) & (h <= ROAD_HUE[1]) & (sat >= ROAD_SAT[0]) & (sat <= ROAD_SAT[1]) & (val >= ROAD_MIN_VALUE)


def trails() -> None:
    """챕터 지도마다 스테이지 사이의 길을 그림에서 찾는다: 모래길 픽셀은 싸고 나머지는 비싼 최단 경로 → 발자국 · 용사 말이 그림 속 길을 따라간다.
    결과 art/story/trails.json { 지도 이름: [ 구간마다 [[x, y], …] (0~1) ] } + 확인용 그림 art/build/trail_<지도>.png (저장소에 넣지 않는다)"""
    import heapq
    out = {}
    for name, item in spec()["art"].items():
        rows = stages(item["chapter"]) if item.get("chapter") else []
        src = BASE / f"{name}.jpg"
        if len(rows) < 2 or not src.exists():
            continue
        full = Image.open(src).convert("RGB")
        small = full.resize(TRAIL_GRID, Image.LANCZOS)
        mask = road_mask(small)
        cost = np.where(mask, 1.0, OFF_ROAD_COST)
        gw, gh = TRAIL_GRID
        nodes = [(min(gw - 1, int(float(r["x"]) * gw)), min(gh - 1, int(float(r["y"]) * gh))) for r in rows]
        segs, on_road = [], []
        for a, b in zip(nodes, nodes[1:]):
            dist = np.full((gh, gw), np.inf)
            prev = {}
            dist[a[1], a[0]] = 0.0
            heap = [(0.0, a)]
            while heap:
                d, (x, y) = heapq.heappop(heap)
                if (x, y) == b:
                    break
                if d > dist[y, x]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < gw and 0 <= ny < gh:
                        nd = d + cost[ny, nx] * (1.414 if dx and dy else 1.0)
                        if nd < dist[ny, nx]:
                            dist[ny, nx] = nd
                            prev[(nx, ny)] = (x, y)
                            heapq.heappush(heap, (nd, (nx, ny)))
            path, at = [b], b
            while at != a:
                at = prev[at]
                path.append(at)
            path.reverse()
            on_road.append(float(np.mean([mask[y, x] for x, y in path])))
            pts = np.array(path, float)
            k = TRAIL_SMOOTH
            pad = np.concatenate([np.repeat(pts[:1], k, 0), pts, np.repeat(pts[-1:], k, 0)])
            smooth = np.stack([np.convolve(pad[:, c], np.ones(2 * k + 1) / (2 * k + 1), mode="valid") for c in (0, 1)], 1)
            keep = list(range(0, len(smooth), TRAIL_EVERY))
            if keep[-1] != len(smooth) - 1:
                keep.append(len(smooth) - 1)
            seg = [[round(float(smooth[i][0] + 0.5) / gw, 4), round(float(smooth[i][1] + 0.5) / gh, 4)] for i in keep]
            seg[0] = [round(float(rows[len(segs)]["x"]), 4), round(float(rows[len(segs)]["y"]), 4)]
            seg[-1] = [round(float(rows[len(segs) + 1]["x"]), 4), round(float(rows[len(segs) + 1]["y"]), 4)]
            segs.append(seg)
        out[name] = segs
        check = full.copy()
        d = ImageDraw.Draw(check)
        for seg in segs:
            d.line([(x * full.width, y * full.height) for x, y in seg], fill=(255, 0, 255), width=5)
        CHECK_DIR.mkdir(parents=True, exist_ok=True)
        check.save(CHECK_DIR / f"trail_{name}.png")
        print(f"{name}: 구간 {len(segs)}개 · 길 위 비율 {min(on_road):.2f}~{max(on_road):.2f} → art/build/trail_{name}.png 로 확인")
    (BASE / "trails.json").write_text(json.dumps(out, ensure_ascii=False) + chr(10), encoding="utf-8")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["guide", "generate", "process", "trails"])
    ap.add_argument("--only", nargs="*", default=[])
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    if a.cmd == "guide":
        for name, item in spec()["art"].items():
            if item.get("chapter"):
                print(guide(item["chapter"]))
    elif a.cmd == "generate":
        sys.exit(0 if generate(a.only, a.force) else 1)
    elif a.cmd == "trails":
        trails()
    else:
        process()
        trails()


if __name__ == "__main__":
    main()
