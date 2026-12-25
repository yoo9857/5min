"""조립형 타워 부품 그림 가공 (docs/DESIGN_TOWER_CRAFT.md 3장).

  python tools/art/gen_parts.py process          # art/parts/raw/*.png → art/parts/<부품 id>.png (+ 무기는 방향별) + art/parts/parts.json
  python tools/art/gen_parts.py preview          # 모든 조합을 한 장에 합쳐 확인 (art/build/parts_preview.png)
  node tools/art/parts_atlas.cjs                # 확장 시트 5장만 다시 임포트

원본 시트 (tools/art/gen_image.py --kind sprites --style world 로 생성, 지시문은 art/parts/prompts.json):
  bases.png / bodies.png / runes.png : 한 줄에 3개 (tower_parts.csv 순서)
  weapons.png : 3줄 × 5칸 — 줄 = 무기, 칸 = 방향 (아래 · 오른아래 · 오른쪽 · 오른위 · 위). 왼쪽 3방향은 게임이 좌우 반전.
가공: 초록 배경 지우기 → 내용만 오리기 → 부위별 기준 너비로 맞춤 → 이음점(아래 표) 계산 → parts.json.
이음점은 그림 바닥에서 위로 잰 픽셀. 맞물림이 어색하면 ANCHORS 비율이나 parts.json 숫자만 고치면 된다.
"""
import argparse, json, subprocess, sys
from pathlib import Path
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "art/parts"
RAW = BASE / "raw"
sys.path.insert(0, str(Path(__file__).parent))
from slice_sprites import chroma_key  # noqa: E402

SHEETS = {
    "base": ("bases.png", ["base_oak", "base_stone", "base_crystal"]),
    "body": ("bodies.png", ["body_fire", "body_frost", "body_storm"]),
    "rune": ("runes.png", ["rune_chain", "rune_blast", "rune_crit"]),
}
WEAPONS = ("weapons.png", ["weapon_crossbow", "weapon_cannon", "weapon_crystal"], 5)
DIRS = ["s", "se", "e", "ne", "n"]
MOUNT_BAND = 0.14
## 몸체 윗면 타원: 세로/가로 비 (카메라 기울기), 바닥 돌판(안쪽) 크기 비 — 앞 난간을 오릴 때 쓴다
RIM_FLATTEN = 0.36
RIM_INNER = 0.8
## 무기 받침대가 앉는 깊이: 윗면 타원 중심에서 앞쪽으로 (세로 반지름 배수). 받침대 맨 아랫줄이 바닥 돌판(RIM_INNER) 앞 끝에 닿아
## 무기가 바닥 한가운데 선다. 1 을 넘기면 난간 밖으로 나와 몸통보다 앞에 뜬 것처럼 보인다 (2026-12-23 까지 1.1 이었다)
SEAT = 0.82
## 받침 윗면 타원의 가로 = 받침 너비 × 이 비율 (테두리 장식 제외). 몸체 바닥 타원 중심을 받침 윗면 타원 중심에 앉힌다
BASE_TOP_WIDTH = 0.92
## 몸체를 받침 윗면에 박는 깊이 (바닥 타원 세로 반지름 배수). 1 = 바닥 타원 중심이 받침 윗면 중심에 딱 맞음
BODY_SINK = 1.0
## 기둥 가운데를 잴 높이 범위 (비율) — 장식이 덜한 몸통 구간
CORE_ROWS = {"base": (0.45, 0.95), "body": (0.25, 0.9), "rune": (0.1, 0.9)}
## 기둥 폭이 기준 너비(WIDTH)의 몇 배가 되게 맞출지 — 장식이 튀어나온 부품도 기둥 크기는 똑같이
CORE_FILL = {"base": 0.98, "body": 0.95, "rune": 1.0}
## 부위별 기준 너비 (픽셀). 받침이 기준, 나머지는 받침 대비 비율로 맞물리게.
WIDTH = {"base": 420, "body": 320, "weapon": 250, "rune": 120}
## 이음점 비율 — sit: 이 부품이 앉는 점(바닥에서 위로, 너비 대비), top: 다음 부품이 앉을 점(꼭대기에서 아래로, 너비 대비)
ANCHORS = {
    "base": {"sit": 0.0, "top": 0.16},
    "body": {"sit": 0.13, "top": 0.21, "rune": 0.52},
    "weapon": {"sit": 0.0},
    "rune": {"sit": 0.0},
}


def components(im: Image.Image, count: int, rows: int = 1):
    """초록 배경을 지운 시트에서 덩어리 count 개를 (줄 우선, 왼→오) 순서로. 작은 조각은 가장 가까운 덩어리에 합침."""
    a = im.getchannel("A").point(lambda v: 255 if v > 40 else 0)
    small = a.resize((a.width // 4, a.height // 4), Image.NEAREST)
    w, h = small.size
    px = small.load()
    seen = [[False] * w for _ in range(h)]
    blobs = []
    for y in range(h):
        for x in range(w):
            if px[x, y] and not seen[y][x]:
                stack, pts = [(x, y)], []
                seen[y][x] = True
                while stack:
                    cx, cy = stack.pop()
                    pts.append((cx, cy))
                    for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                        if 0 <= nx < w and 0 <= ny < h and px[nx, ny] and not seen[ny][nx]:
                            seen[ny][nx] = True
                            stack.append((nx, ny))
                xs, ys = [p[0] for p in pts], [p[1] for p in pts]
                blobs.append([min(xs), min(ys), max(xs) + 1, max(ys) + 1, len(pts)])
    blobs.sort(key=lambda b: -b[4])
    main, bits = blobs[:count], blobs[count:]
    for b in bits:
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
        m = min(main, key=lambda k: ((k[0] + k[2]) / 2 - cx) ** 2 + ((k[1] + k[3]) / 2 - cy) ** 2)
        m[0], m[1], m[2], m[3] = min(m[0], b[0]), min(m[1], b[1]), max(m[2], b[2]), max(m[3], b[3])
    main.sort(key=lambda b: ((b[1] + b[3]) / 2) // (h / rows) * 10000 + b[0])
    return [im.crop((b[0] * 4, b[1] * 4, b[2] * 4, b[3] * 4)) for b in main]


def mount_x(im: Image.Image) -> int:
    """무기 받침대(회전축)의 가로 중심: 그림 아래 MOUNT_BAND 높이 안의 불투명 픽셀 평균 x. 옆을 보는 무기는 그림 중심과 다르다."""
    a = im.getchannel("A")
    band = max(1, round(im.height * MOUNT_BAND))
    xs = [x for y in range(im.height - band, im.height) for x in range(im.width) if a.getpixel((x, y)) > 128]
    return round(sum(xs) / len(xs)) if xs else im.width // 2


def core_width(im: Image.Image, lo: float, hi: float) -> float:
    """기둥 폭: lo~hi 높이 줄마다 불투명 구간 폭의 중앙값 (장식 제외)"""
    a = im.getchannel("A")
    widths = []
    for y in range(round(im.height * lo), round(im.height * hi), 3):
        xs = [x for x in range(0, im.width, 2) if a.getpixel((x, y)) > 128]
        if xs:
            widths.append(max(xs) - min(xs))
    widths.sort()
    return widths[len(widths) // 2] if widths else im.width


def core_center_x(im: Image.Image, lo: float, hi: float) -> float:
    """기둥 가운데: lo~hi 높이(비율) 줄마다 불투명 구간의 가운데를 재서 중앙값. 일부 높이에만 튀어나온 장식(얼음 결정·깃발)은 걸러진다."""
    a = im.getchannel("A")
    centers = []
    for y in range(round(im.height * lo), round(im.height * hi), 3):
        xs = [x for x in range(0, im.width, 2) if a.getpixel((x, y)) > 128]
        if xs:
            centers.append((min(xs) + max(xs)) / 2)
    centers.sort()
    return centers[len(centers) // 2] if centers else im.width / 2


def first_opaque_row(im: Image.Image) -> int:
    a = im.getchannel("A")
    for y in range(im.height):
        if any(a.getpixel((x, y)) > 128 for x in range(0, im.width, 2)):
            return y
    return 0


def rim_ellipse(im: Image.Image, top_from_top: int):
    """몸체 윗면 타원: 중심 y(위에서), 가로 반지름. 그 높이 줄에서 불투명한 가장 왼쪽·오른쪽으로 잰다 (장식이 삐져나와도 윗면 줄은 몸통 폭)."""
    a = im.getchannel("A")
    xs = [x for x in range(im.width) if a.getpixel((x, top_from_top)) > 128]
    if not xs:
        return top_from_top, im.width * 0.45, im.width / 2
    return top_from_top, (max(xs) - min(xs)) / 2, (max(xs) + min(xs)) / 2


def front_overlay(im: Image.Image, cy: int, rx: float, cx: float) -> Image.Image:
    """앞 난간 + 앞벽만 남긴 그림: 윗면 타원 중심보다 아래이면서 바닥 안쪽 타원 밖. 무기 위에 그려 받침대가 성벽 안에 앉게."""
    ry = rx * RIM_FLATTEN
    irx, iry = rx * RIM_INNER, ry * RIM_INNER
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            inside_floor = ((x - cx) / irx) ** 2 + ((y - cy) / iry) ** 2 <= 1.0
            if y < cy or inside_floor:
                r, g, b, _ = px[x, y]
                px[x, y] = (r, g, b, 0)
    return out


def fit(im: Image.Image, width: int, scale: float = None):
    im = im.crop(im.getbbox())
    k = scale if scale is not None else width / im.width
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS), k


def process():
    BASE.mkdir(exist_ok=True)
    meta = {}
    for slot, (sheet, ids) in SHEETS.items():
        for pid, part in zip(ids, components(chroma_key(Image.open(RAW / sheet), despill=True), len(ids))):
            part = part.crop(part.getbbox())
            k = WIDTH[slot] * CORE_FILL.get(slot, 1.0) / max(1.0, core_width(part, *CORE_ROWS.get(slot, (0.0, 1.0))))
            im, _ = fit(part, 0, k)
            im.save(BASE / f"{pid}.png")
            a = ANCHORS[slot]
            entry = {"slot": slot, "files": [f"{pid}.png"], "size": [im.width, im.height], "sit": round(a["sit"] * im.width),
                     "center_x": round(core_center_x(im, *CORE_ROWS.get(slot, (0.0, 1.0))), 1)}
            if "top" in a:
                entry["top"] = round(im.height - a["top"] * im.width)
            if "rune" in a:
                entry["rune"] = round(a["rune"] * im.height)
            if slot == "base":
                top_row = first_opaque_row(im)
                rx = im.width * 0.5 * BASE_TOP_WIDTH
                entry["top"] = round(im.height - (top_row + rx * RIM_FLATTEN))
            if slot == "body":
                cy, rx, cx = rim_ellipse(im, round(a["top"] * im.width))
                front_overlay(im, cy, rx, cx).save(BASE / f"{pid}_front.png")
                entry["front"] = f"{pid}_front.png"
                entry["top"] = round(im.height - (cy + SEAT * rx * RIM_FLATTEN))
                entry["sit"] = round(rx * RIM_FLATTEN * BODY_SINK)
            meta[pid] = entry
    sheet, ids, ndir = WEAPONS
    frames = components(chroma_key(Image.open(RAW / sheet), despill=True), len(ids) * ndir, rows=len(ids))
    for r, pid in enumerate(ids):
        row = frames[r * ndir:(r + 1) * ndir]
        _, k = fit(row[0], WIDTH["weapon"])
        files, sizes, mounts = [], [], []
        for d, fr in zip(DIRS, row):
            im, _ = fit(fr, 0, k)
            im.save(BASE / f"{pid}_{d}.png")
            files.append(f"{pid}_{d}.png")
            sizes.append([im.width, im.height])
            mounts.append(mount_x(im))
        meta[pid] = {"slot": "weapon", "files": files, "dirs": DIRS, "size": sizes[0], "sizes": sizes, "mount_x": mounts,
                     "sit": round(ANCHORS["weapon"]["sit"] * sizes[0][0])}
    expansion = json.loads((RAW / "expansion.json").read_text(encoding="utf-8"))
    if set(meta) & set(expansion):
        raise ValueError("확장 부품 ID가 기존 부품 ID와 중복됩니다.")
    meta.update(expansion)
    (BASE / "parts.json").write_text(json.dumps(meta, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    print(f"부품 {len(meta)}개 → art/parts/ + parts.json")


def layout(meta, base, body, weapon, rune):
    """조립 위치 (그림 바닥 y, 바닥에서 위로 픽셀). 게임의 TowerArt.layout 과 같은 식."""
    y_body = meta[base]["top"] - meta[body]["sit"]
    y_weapon = y_body + meta[body]["top"] - meta[weapon]["sit"]
    y_rune = y_body + meta[body]["rune"]
    return {"base": 0, "body": y_body, "weapon": y_weapon, "rune": y_rune}


def compose(meta, base, body, weapon, rune, d=0):
    lay = layout(meta, base, body, weapon, rune)
    files = {"base": meta[base]["files"][0], "body": meta[body]["files"][0], "weapon": meta[weapon]["files"][d],
             "front": meta[body]["front"], "rune": meta[rune]["files"][0]}
    lay["front"] = lay["body"]
    ims = {k: Image.open(BASE / f) for k, f in files.items()}
    top = max(lay[k] + ims[k].height for k in ims if k not in ("rune", "front"))
    W = 520
    canvas = Image.new("RGBA", (W, top + 20), (0, 0, 0, 0))
    for k in ["base", "body", "weapon", "front", "rune"]:
        im = ims[k]
        y = top + 10 - lay[k] - (im.height if k != "rune" else im.height // 2)
        center = {"weapon": meta[weapon]["mount_x"][d], "base": meta[base]["center_x"], "body": meta[body]["center_x"],
                  "front": meta[body]["center_x"], "rune": meta[rune]["center_x"]}[k]
        x = round(W // 2 - center)
        canvas.alpha_composite(im, (x, y))
    return canvas


def preview():
    meta = json.loads((BASE / "parts.json").read_text(encoding="utf-8"))
    combos = [("base_oak", "body_fire", "weapon_crossbow", "rune_chain"), ("base_stone", "body_frost", "weapon_cannon", "rune_blast"),
              ("base_crystal", "body_storm", "weapon_crystal", "rune_crit")]
    cells = [compose(meta, *c, d=d) for c in combos for d in (0, 2, 4)]
    cw, ch = max(c.width for c in cells), max(c.height for c in cells)
    sheet = Image.new("RGB", (cw * 3, ch * 3), (40, 44, 36))
    for i, c in enumerate(cells):
        sheet.paste(c, ((i % 3) * cw, (i // 3) * ch + ch - c.height), c)
    out = ROOT / "art/build/parts_preview.png"
    sheet.save(out)
    print(f"미리보기 → {out.relative_to(ROOT).as_posix()}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["process", "preview"])
    a = ap.parse_args()
    process() if a.cmd == "process" else preview()


if __name__ == "__main__":
    main()
