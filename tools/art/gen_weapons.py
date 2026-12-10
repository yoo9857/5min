"""용사 무기 그림 가공 (docs/DESIGN_HERO_EQUIP.md 2.2).

  python tools/art/gen_weapons.py process     # art/weapons/<그림>.png (아이콘, 대각선) → art/weapons/held/<그림>.png (끝이 위로 선 그림)
                                              #   + held/<그림>_glow.png (빛 번짐) + art/weapons/weapons.json (이음점)
  python tools/art/gen_weapons.py preview     # 모든 무기를 세워 손잡이 표시와 함께 → art/build/weapons_preview.png
  python tools/art/gen_weapons.py cut <시트> <id...>   # 생성 시트를 아이콘으로 오리기 (cut_items.py 와 같음)

아이콘 그리는 규칙: 초록 배경, 손잡이 왼쪽 아래 → 끝 오른쪽 위 대각선 (gen_image.py --kind icons).
가공: 불투명 픽셀의 주성분 축 → 위쪽 끝 = 무기 끝 → 축이 세로가 되게 돌림 → 축을 따라 잰 폭 단면으로
가드(아래쪽 절반의 가장 넓은 곳)를 찾고, 가드 아래 좁은 구간 가운데 = 손잡이. 가드가 없으면(지팡이) weapon_types.csv 의 grip 비율.
이음점은 세운 그림의 픽셀 (왼쪽 위 기준). 숫자가 어긋나면 art/weapons/weapons_fix.json 에 { 그림: { 키: 값 } } — process 가 덮어쓰지 않는다.
"""
import argparse, csv, hashlib, json, math, sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / "art/weapons"
HELD = DIR / "held"
META = DIR / "weapons.json"
FIX = DIR / "weapons_fix.json"
SOURCE = ROOT / "data/source"

ALPHA_MIN = 40
PAD = 8
## 가드 찾기: 아래쪽(손잡이 쪽) 이 구간에서 가장 넓은 줄. 그 폭이 이 구간 폭 중앙값의 이 배수 이상이고, 아래 좁은 손잡이가 길이의 GRIP_MIN_LEN 이상이어야 가드
## (지팡이처럼 고르게 가는 자루는 끝이 둥글게 좁아져도 가드로 오인하지 않는다)
GUARD_ZONE = (0.45, 0.95)
GUARD_RATIO = 1.6
## 손잡이: 가드 아래에서 폭이 가드의 이 비율 미만인 줄들 (폼멜 둥근 끝은 마지막 이 비율만큼 뺀다)
GRIP_NARROW = 0.6
GRIP_MIN_LEN = 0.06
POMMEL_SKIP = 0.25
## 빛 번짐: 실루엣을 키우고 흐리게 (세운 그림 대비 픽셀)
GLOW_GROW = 10
GLOW_BLUR = 31
GLOW_PAD = 40


def read_csv(name: str) -> list[dict]:
    path = SOURCE / f"{name}.csv"
    if not path.exists():
        return []
    lines = [l for l in path.read_text(encoding="utf-8-sig").splitlines() if l.strip() and not l.startswith("#")]
    return list(csv.DictReader(lines))


def weapon_rows() -> list[dict]:
    types = {r["id"]: r for r in read_csv("weapon_types")}
    out = []
    for r in read_csv("weapons"):
        art = (r.get("art") or "").strip() or r["id"]
        out.append({"id": r["id"], "art": art, "type": types.get((r.get("type") or "").strip(), {})})
    return out


def upright(rgba: np.ndarray) -> tuple[np.ndarray, float]:
    """주성분 축으로 세운다 (끝이 위). 돌린 그림과 원래 축 각도(도, 화면 좌표 atan2)."""
    a = rgba[:, :, 3] > ALPHA_MIN
    ys, xs = np.nonzero(a)
    pts = np.stack([xs, ys], 1).astype(np.float64)
    c = pts.mean(0)
    _, vecs = np.linalg.eigh(np.cov((pts - c).T))
    ax = vecs[:, -1]
    t = (pts - c) @ ax
    end_a, end_b = c + ax * t.min(), c + ax * t.max()
    tip, pommel = (end_a, end_b) if end_a[1] < end_b[1] else (end_b, end_a)
    d = tip - pommel
    axis_deg = math.degrees(math.atan2(d[1], d[0]))
    rot = axis_deg + 90.0
    h, w = a.shape
    diag = int(math.ceil(math.hypot(w, h))) + 2 * PAD
    m = cv2.getRotationMatrix2D((float(c[0]), float(c[1])), rot, 1.0)
    m[0, 2] += diag / 2 - c[0]
    m[1, 2] += diag / 2 - c[1]
    out = cv2.warpAffine(rgba, m, (diag, diag), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
    out[:, :, :3] = np.where(out[:, :, 3:4] > 0, out[:, :, :3], 0)
    ys, xs = np.nonzero(out[:, :, 3] > ALPHA_MIN)
    y0, y1, x0, x1 = max(0, ys.min() - PAD), min(diag, ys.max() + PAD + 1), max(0, xs.min() - PAD), min(diag, xs.max() + PAD + 1)
    return out[y0:y1, x0:x1].copy(), axis_deg


def axis_x(rgba: np.ndarray) -> float:
    a = rgba[:, :, 3] > ALPHA_MIN
    xs = np.nonzero(a)[1]
    return float(np.median(xs))


def find_grip(rgba: np.ndarray, grip_ratio: float) -> tuple[float, str]:
    """손잡이 가운데 y (세운 그림 픽셀). 가드를 찾으면 'guard', 아니면 종류 비율 'ratio'."""
    a = rgba[:, :, 3] > ALPHA_MIN
    rows = np.nonzero(a.any(1))[0]
    top, bottom = int(rows.min()), int(rows.max())
    length = bottom - top
    widths = a.sum(1).astype(np.float64)
    z0, z1 = top + int(length * GUARD_ZONE[0]), top + int(length * GUARD_ZONE[1])
    g = z0 + int(np.argmax(widths[z0:z1]))
    below = widths[g + 1:bottom + 1]
    narrow = np.nonzero(below < widths[g] * GRIP_NARROW)[0]
    zone = widths[z0:z1]
    if narrow.size >= length * GRIP_MIN_LEN and widths[g] >= GUARD_RATIO * float(np.median(zone[zone > 0])):
        start = g + 1 + int(narrow[0])
        end = bottom - int((bottom - start) * POMMEL_SKIP)
        return (start + end) * 0.5, "guard"
    return bottom - length * grip_ratio, "ratio"


def glow(rgba: np.ndarray) -> np.ndarray:
    a = (rgba[:, :, 3] > ALPHA_MIN).astype(np.uint8) * 255
    a = np.pad(a, GLOW_PAD)
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * GLOW_GROW + 1, 2 * GLOW_GROW + 1))
    a = cv2.dilate(a, k)
    a = cv2.GaussianBlur(a, (GLOW_BLUR, GLOW_BLUR), 0)
    out = np.zeros((a.shape[0], a.shape[1], 4), np.uint8)
    out[:, :, :3] = 255
    out[:, :, 3] = a
    return out


def process() -> None:
    fix = json.loads(FIX.read_text(encoding="utf-8")) if FIX.exists() else {}
    meta = {}
    HELD.mkdir(parents=True, exist_ok=True)
    done = set()
    for row in weapon_rows():
        art = row["art"]
        if art in done:
            continue
        src = DIR / f"{art}.png"
        if not src.exists():
            print(f"  -- {art}: 아이콘 없음 ({src.relative_to(ROOT)}) → 게임은 기본 무기 그림으로 대신")
            continue
        done.add(art)
        held, axis_deg = upright(np.array(Image.open(src).convert("RGBA")))
        ratio = float(row["type"].get("grip") or 0.2)
        grip_y, how = find_grip(held, ratio)
        a = held[:, :, 3] > ALPHA_MIN
        rows = np.nonzero(a.any(1))[0]
        Image.fromarray(held, "RGBA").save(HELD / f"{art}.png")
        Image.fromarray(glow(held), "RGBA").save(HELD / f"{art}_glow.png")
        entry = {
            "held": f"held/{art}.png", "glow": f"held/{art}_glow.png", "glow_pad": GLOW_PAD,
            "size": [int(held.shape[1]), int(held.shape[0])],
            "grip": [round(axis_x(held), 1), round(grip_y, 1)],
            "tip_y": int(rows.min()), "end_y": int(rows.max()), "axis_deg": round(axis_deg, 1), "grip_from": how,
            "source_md5": hashlib.md5(src.read_bytes()).hexdigest(), "grip_ratio": ratio,
        }
        entry.update(fix.get(art, {}))
        meta[art] = entry
        print(f"  ok {art}: {entry['size']} 손잡이 {entry['grip']} ({how}) 길이 {entry['end_y'] - entry['tip_y']}")
    META.write_text(json.dumps(meta, ensure_ascii=False, indent="\t"), encoding="utf-8")
    print(f"→ {META.relative_to(ROOT)} ({len(meta)})")


def preview() -> None:
    meta = json.loads(META.read_text(encoding="utf-8"))
    h = 420
    tiles = []
    for art, e in meta.items():
        im = Image.open(DIR / e["held"]).convert("RGBA")
        s = h / im.height
        im = im.resize((max(1, int(im.width * s)), h))
        tile = Image.new("RGBA", (im.width + 40, h + 20), (110, 150, 110, 255))
        tile.alpha_composite(im, (20, 10))
        px = tile.load()
        gx, gy = 20 + e["grip"][0] * s, 10 + e["grip"][1] * s
        for dx in range(-12, 13):
            for dy in (-1, 0, 1):
                for x, y in ((gx + dx, gy + dy), (gx + dy, gy + dx)):
                    if 0 <= int(x) < tile.width and 0 <= int(y) < tile.height:
                        px[int(x), int(y)] = (255, 0, 255, 255)
        tiles.append(tile)
    out = Image.new("RGBA", (sum(t.width for t in tiles), h + 20), (110, 150, 110, 255))
    x = 0
    for t in tiles:
        out.alpha_composite(t, (x, 0))
        x += t.width
    (ROOT / "art/build").mkdir(parents=True, exist_ok=True)
    out.save(ROOT / "art/build/weapons_preview.png")
    print("→ art/build/weapons_preview.png")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["process", "preview", "cut"])
    ap.add_argument("rest", nargs="*")
    a = ap.parse_args()
    if a.cmd == "process":
        process()
    elif a.cmd == "preview":
        preview()
    else:
        import subprocess
        subprocess.run([sys.executable, str(ROOT / "tools/art/cut_items.py"), a.rest[0], str(DIR)] + a.rest[1:], check=True)


if __name__ == "__main__":
    main()
