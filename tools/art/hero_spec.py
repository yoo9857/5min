"""용사 그림 규격서 (docs/DESIGN_HERO_EQUIP.md 2.5): 대기 원본 한 장에서 부위 색(hex) · 크기를 재서 생성 지시문에 넣고,
생성된 프레임을 검사하고 색을 규격으로 되돌린다. AI 는 hex · 비율을 정확히 지키지 않으므로 지시문만이 아니라 기계가 검사 · 고정한다.

  python tools/art/hero_spec.py extract <class>          # 대기 원본(무장 frame_00) → 색 무리(Lab k-평균) · 크기 → art/sprites/raw/<class>_spec.json
                                                         #   + 색표 art/build/spec_<class>.png (사람이 보고 무리마다 "name" 을 붙인다, 다시 extract 해도 이름 유지)
  python tools/art/hero_spec.py prompt  <class>          # 직접 생성 · 편집에도 붙이는 부위별 HEX와 크기 지시문
  python tools/art/hero_spec.py check   <class> [번호…]   # 프레임마다 부위 색 차이(ΔE) · 부위 크기 비율 → 통과/탈락. 탈락은 다음 생성(무기 · 머리 지우기)으로 보내지 않는다
  python tools/art/hero_spec.py lock    <class> [번호…]   # 부위마다 평균 색을 규격 색으로 옮긴다 (질감 · 명암은 그대로) → 무장 프레임 덮어쓰기 + prepare

번호를 안 주면 무장 json 의 "directions" 부터 끝까지 (idle-dirs 로 붙인 방향 대기 프레임). 달리기는 hero_run.py 가 같은 식으로 색을 고정 · 검수한다.
"""
import argparse, json, sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
SPRITES = ROOT / "art/sprites"
RAW = SPRITES / "raw"

## 색 무리 수 (대기 원본 한 장), 불투명으로 볼 알파
CLUSTERS = 12
OPAQUE = 200
## 규격 검사에 쓰는 무리: 원본에서 이 비율 이상 차지하는 것만 (작은 무리는 포즈에 따라 크게 출렁인다)
MAJOR_SHARE = 0.03
## 탈락 기준: 부위 평균 색 차이(ΔE, CIE76)
TOL_DE = 8.0
## 크기 검사 (대기 원본 대비, 시트 전체가 한 배율이라 그대로 비교): 위 띠(머리) 너비 · 키 · 아래 띠(다리 · 장화) 넓이.
## 다리 띠는 넉넉히(키의 45%) — 좁으면 한 발을 접어 올린 달리기 자세에서 다리 크기와 상관없이 작게 나온다
HEAD_BAND = 0.3
LEG_BAND = 0.45
SIZE_RANGES = {"머리 너비": (0.9, 1.12), "키": (0.85, 1.1), "다리 넓이": (0.72, 1.3)}
## 색 고정: 규격 색에서 이 거리(ΔE) 안의 픽셀만, 가까울수록 많이 옮긴다
LOCK_RADIUS = 28.0


def spec_path(cls: str) -> Path:
    return RAW / f"{cls}_spec.json"


def armed(cls: str, n: int) -> np.ndarray:
    return np.array(Image.open(SPRITES / cls / f"frame_{n:02d}.png").convert("RGBA"))


def to_lab(rgb: np.ndarray) -> np.ndarray:
    return cv2.cvtColor(rgb.reshape(-1, 1, 3).astype(np.float32) / 255.0, cv2.COLOR_RGB2LAB).reshape(-1, 3)


def to_rgb(lab: np.ndarray) -> np.ndarray:
    rgb = cv2.cvtColor(lab.reshape(-1, 1, 3).astype(np.float32), cv2.COLOR_LAB2RGB).reshape(-1, 3)
    return np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)


def hex_of(lab: list[float]) -> str:
    r, g, b = to_rgb(np.array([lab], np.float32))[0]
    return f"#{r:02x}{g:02x}{b:02x}"


def opaque_lab(img: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    mask = img[:, :, 3] >= OPAQUE
    return mask, to_lab(img[:, :, :3][mask])


def assign(lab: np.ndarray, centers: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    d = np.linalg.norm(lab[:, None, :] - centers[None, :, :], axis=2)
    idx = d.argmin(axis=1)
    return idx, d[np.arange(len(idx)), idx]


def extract(cls: str) -> None:
    img = armed(cls, 0)
    mask, lab = opaque_lab(img)
    crit = (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 50, 0.2)
    cv2.setRNGSeed(7)
    _, labels, centers = cv2.kmeans(lab.astype(np.float32), CLUSTERS, None, crit, 5, cv2.KMEANS_PP_CENTERS)
    labels = labels.ravel()
    old = json.loads(spec_path(cls).read_text(encoding="utf-8")) if spec_path(cls).exists() else {}
    old_parts = old.get("palette", [])
    ys, _ = np.nonzero(mask)
    height = int(ys.max() - ys.min() + 1)
    parts = []
    for k in np.argsort(-np.bincount(labels, minlength=CLUSTERS)):
        c = centers[k]
        share = float((labels == k).mean())
        name = ""
        if old_parts:
            near = min(old_parts, key=lambda p: float(np.linalg.norm(np.array(p["lab"]) - c)))
            if np.linalg.norm(np.array(near["lab"]) - c) < 6.0:
                name = near.get("name", "")
        rows = ys[labels == k]
        parts.append({"name": name, "hex": hex_of(c.tolist()), "lab": [round(float(v), 2) for v in c], "share": round(share, 4),
                      "rows": [round(float((rows.min() - ys.min()) / height), 3), round(float((rows.max() - ys.min()) / height), 3)]})
    spec = {"source": f"art/sprites/{cls}/frame_00.png", "height_px": height, "palette": parts,
            "size_parts": old.get("size_parts", []), "proportions": old.get("proportions", {})}
    spec_path(cls).write_text(json.dumps(spec, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    swatch(cls, spec)
    print(f"→ {spec_path(cls).relative_to(ROOT)}: 색 무리 {len(parts)} · 키 {height}px")
    for i, p in enumerate(parts):
        print(f"  {i:2d} {p['hex']} {p['share'] * 100:5.1f}%  세로 {p['rows'][0]:.2f}~{p['rows'][1]:.2f}  {p['name'] or '(이름 없음)'}")


def swatch(cls: str, spec: dict) -> None:
    """색표: 무리마다 색 칸 + 원본에서 그 무리 자리만 칠한 그림 (어느 부위인지 사람이 알아보게)"""
    img = armed(cls, 0)
    mask, lab = opaque_lab(img)
    centers = np.array([p["lab"] for p in spec["palette"]], np.float32)
    idx, _ = assign(lab, centers)
    h, w = img.shape[:2]
    tiles = []
    for k, p in enumerate(spec["palette"]):
        t = np.full((h, w, 3), 235, np.uint8)
        t[mask] = (img[:, :, :3][mask] * 0.25 + 180).astype(np.uint8)
        sel = np.zeros(len(idx), bool)
        sel[idx == k] = True
        full = np.zeros((h, w), bool)
        full[mask] = sel
        t[full] = img[:, :, :3][full]
        tile = Image.fromarray(t).crop(Image.fromarray(img).getbbox())
        tile = tile.resize((int(tile.width * 220 / tile.height), 220))
        canvas = Image.new("RGB", (tile.width, 260), "white")
        canvas.paste(tile, (0, 40))
        d = ImageDraw.Draw(canvas)
        d.rectangle((0, 0, 40, 36), fill=p["hex"])
        d.text((46, 4), f"{k} {p['hex']}", fill="black")
        d.text((46, 20), f"{p['share'] * 100:.1f}% {p['name']}", fill="black")
        tiles.append(canvas)
    cols = 6
    tw, th = max(t.width for t in tiles), 260
    sheet = Image.new("RGB", (cols * tw, ((len(tiles) + cols - 1) // cols) * th), "white")
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % cols) * tw, (i // cols) * th))
    out = ROOT / "art/build" / f"spec_{cls}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(f"  색표 → {out.relative_to(ROOT)}")


def load_spec(cls: str) -> dict:
    if not spec_path(cls).exists():
        sys.exit(f"규격서 없음: {spec_path(cls)} — extract {cls} 먼저")
    return json.loads(spec_path(cls).read_text(encoding="utf-8"))


def measure(img: np.ndarray, spec: dict) -> dict:
    """프레임의 부위별 평균 색(Lab) · 넓이(규격 키 기준 배율로 맞춘 픽셀 수)"""
    centers = np.array([p["lab"] for p in spec["palette"]], np.float32)
    mask, lab = opaque_lab(img)
    idx, _ = assign(lab, centers)
    out = {}
    for k in range(len(centers)):
        sel = idx == k
        out[k] = {"n": int(sel.sum()), "mean": lab[sel].mean(axis=0) if sel.any() else centers[k]}
    return out


def shape(img: np.ndarray, height: int) -> dict:
    """크기 지표: 머리 너비(위 띠 안 불투명 너비), 키, 다리 넓이(아래 띠 불투명 픽셀 수). 띠 높이는 대기 원본 키 기준"""
    ys, xs = np.nonzero(img[:, :, 3] >= OPAQUE)
    top, bottom = ys.min(), ys.max()
    head = xs[ys < top + int(height * HEAD_BAND)]
    return {"머리 너비": float(head.max() - head.min() + 1), "키": float(bottom - top + 1),
            "다리 넓이": float((ys > bottom - int(height * LEG_BAND)).sum())}


def check_frame(cls: str, n: int, spec: dict, base: dict) -> tuple[bool, list[str]]:
    return check_image(cls, armed(cls, n), spec)


def check_image(cls: str, img: np.ndarray, spec: dict) -> tuple[bool, list[str]]:
    """그림 한 장 규격 검사 (무장 프레임이든 방향 그림이든, 대기 원본과 같은 배율 · 캔버스여야 한다)"""
    m = measure(img, spec)
    notes, ok = [], True
    for k, p in enumerate(spec["palette"]):
        if p["share"] < MAJOR_SHARE:
            continue
        de = float(np.linalg.norm(m[k]["mean"] - np.array(p["lab"])))
        if de > TOL_DE:
            ok = False
            notes.append(f"{p['name'] or k} 색 ΔE {de:.1f}")
    ref = shape(armed(cls, 0), int(spec["height_px"]))
    now = shape(img, int(spec["height_px"]))
    for key, (lo, hi) in SIZE_RANGES.items():
        r = now[key] / max(1.0, ref[key])
        bad = not lo <= r <= hi
        ok = ok and not bad
        notes.append(f"{key} ×{r:.2f}{' !!' if bad else ''}")
    return ok, notes


def targets(cls: str, given: list[int]) -> list[int]:
    if given:
        return given
    meta = json.loads((SPRITES / cls / f"{cls}.json").read_text(encoding="utf-8"))
    first = int(meta.get("directions", 0))
    count = len(sorted((SPRITES / cls).glob("frame_[0-9][0-9].png")))
    return list(range(first, count)) if first else []


def check(cls: str, frames: list[int]) -> bool:
    spec = load_spec(cls)
    base = measure(armed(cls, 0), spec)
    all_ok = True
    for n in targets(cls, frames):
        ok, notes = check_frame(cls, n, spec, base)
        all_ok = all_ok and ok
        print(f"  {'ok' if ok else '!!'} frame_{n:02d}: " + (" · ".join(notes) or "-"))
    print("규격 통과" if all_ok else "규격 미달 프레임 있음 — lock 으로 색을 되돌리거나, 크기 미달이면 그 프레임을 다시 뽑는다")
    return all_ok


def lock(cls: str, frames: list[int]) -> None:
    from rig_heroes import prepare
    spec = load_spec(cls)
    centers = np.array([p["lab"] for p in spec["palette"]], np.float32)
    done = []
    for n in targets(cls, frames):
        img = armed(cls, n)
        mask, lab = opaque_lab(img)
        idx, dist = assign(lab, centers)
        out = lab.copy()
        for k in range(len(centers)):
            sel = idx == k
            if not sel.any():
                continue
            shift = centers[k] - lab[sel].mean(axis=0)
            w = np.clip(1.0 - dist[sel] / LOCK_RADIUS, 0.0, 1.0)[:, None]
            out[sel] = lab[sel] + shift * w
        res = img.copy()
        res[:, :, :3][mask] = to_rgb(out)
        Image.fromarray(res, "RGBA").save(SPRITES / cls / f"frame_{n:02d}.png")
        done.append(n)
        print(f"  frame_{n:02d}: 부위 색 고정")
    if done:
        prepare(cls, done)


def spec_text(cls: str) -> str:
    """생성 지시문에 붙일 규격 (이름 붙은 부위 색 · 비율). 규격서가 없으면 빈 문자열"""
    if not spec_path(cls).exists():
        return ""
    spec = json.loads(spec_path(cls).read_text(encoding="utf-8"))
    cols = [f"{p['name'].replace('_', ' ')} {p['hex']}" for p in spec["palette"] if p["name"]]
    props = spec.get("proportions", {})
    parts = []
    if cols:
        parts.append("EXACT COLOUR SPEC (use these hex colours for these parts in EVERY frame, never more or less saturated, no recolouring): "
                     + ", ".join(cols) + ".")
    if props:
        parts.append("SIZE SPEC (identical in EVERY frame): " + "; ".join(f"{k.replace('_', ' ')} {v}" for k, v in props.items()) + ".")
    return " ".join(parts)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["extract", "prompt", "check", "lock"])
    ap.add_argument("cls")
    ap.add_argument("frames", nargs="*", type=int)
    a = ap.parse_args()
    if a.cmd == "extract":
        extract(a.cls)
    elif a.cmd == "prompt":
        prompt = spec_text(a.cls)
        if not prompt or "#" not in prompt:
            ap.error(f"{a.cls}: 대표색이 없습니다. extract 후 규격서의 부위 이름을 확인하세요.")
        print(prompt)
    elif a.cmd == "check":
        sys.exit(0 if check(a.cls, a.frames) else 1)
    else:
        lock(a.cls, a.frames)


if __name__ == "__main__":
    main()
