"""초록(#00FF00) 배경 스프라이트 시트 → 투명 PNG 프레임 + 가로 스트립 + Godot용 메타데이터(JSON).

  # 한 캐릭터: 프레임 순서대로 애니메이션 이름 지정 (행 우선: 왼→오, 위→아래)
  python tools/art/slice_sprites.py art/sprites/raw/swordsman_sprites.png art/sprites/swordsman --anims idle:0-1,run:2-5,attack:6-7

  # 여러 몬스터가 열별로: 열 = 몬스터, 행 = 애니메이션
  python tools/art/slice_sprites.py art/sprites/raw/monsters_sprites.png art/sprites --columns slime,goblin,bat,orc_elite,golem_boss --rows idle,attack

처리: 크로마키(초록 번짐 제거) → 덩어리 찾기(작은 조각은 가까운 몸통에 합침) → 행/열 정렬
     → 모든 프레임을 같은 칸 크기로, 발밑(아래 가운데) 기준 정렬 → frame_00.png.., <name>_strip.png, <name>.json
기대한 프레임 수와 찾은 수가 다르면 오류로 멈춘다 (잘못 잘린 아트가 게임에 들어가는 것 방지).
"""
import argparse, json, sys
from pathlib import Path
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
SCALE = 4          # 덩어리 찾기용 축소 배율
MIN_AREA = 40      # 축소 격자 기준 최소 덩어리 크기 (이보다 작으면 조각으로 보고 합침)
PAD = 6


KEY_CLEAR = 45     # 배경색과 이 거리 이내 → 완전 투명
KEY_SOFT = 95      # 이 거리까지 → 반투명 가장자리 (초록 번짐 제거)


def chroma_key(im: Image.Image, despill: bool = False) -> Image.Image:
    """'초록이 강한가'가 아니라 '이 시트의 실제 배경색과 가까운가'로 지운다.
    그래야 슬라임·이끼처럼 초록인 몬스터가 지워지지 않는다. 배경색은 네 모서리에서 잰다."""
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    corners = [px[x, y][:3] for x in (2, w - 3) for y in (2, h - 3)]
    bg = tuple(sorted(c[i] for c in corners)[1] for i in range(3))
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            d = ((r - bg[0]) ** 2 + (g - bg[1]) ** 2 + (b - bg[2]) ** 2) ** 0.5
            if d < KEY_CLEAR:
                px[x, y] = (0, 0, 0, 0)
                continue
            if d < KEY_SOFT:
                k = max(0.05, (d - KEY_CLEAR) / (KEY_SOFT - KEY_CLEAR))
                r, g, b = (max(0, min(255, int((c - (1 - k) * bc) / k))) for c, bc in zip((r, g, b), bg))
                a = min(a, int(255 * k))
            if despill:
                g = min(g, max(r, b))
            px[x, y] = (r, g, b, a)
    return im


def find_blobs(im: Image.Image):
    w, h = im.size
    sw, sh = w // SCALE, h // SCALE
    alpha = im.getchannel("A").resize((sw, sh), Image.BOX).load()
    seen = [[False] * sw for _ in range(sh)]
    blobs = []
    for y in range(sh):
        for x in range(sw):
            if seen[y][x] or alpha[x, y] < 40:
                continue
            stack, area = [(x, y)], 0
            x0, y0, x1, y1 = x, y, x, y
            seen[y][x] = True
            while stack:
                cx, cy = stack.pop()
                area += 1
                x0, y0, x1, y1 = min(x0, cx), min(y0, cy), max(x1, cx), max(y1, cy)
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < sw and 0 <= ny < sh and not seen[ny][nx] and alpha[nx, ny] >= 40:
                        seen[ny][nx] = True
                        stack.append((nx, ny))
            blobs.append({"box": [x0 * SCALE, y0 * SCALE, (x1 + 1) * SCALE, (y1 + 1) * SCALE], "area": area})
    big = [b for b in blobs if b["area"] >= MIN_AREA]
    for s in (b for b in blobs if b["area"] < MIN_AREA):   # 조각(이펙트·무기 끝)은 가장 가까운 몸통에 합침
        if not big:
            break
        cx, cy = (s["box"][0] + s["box"][2]) / 2, (s["box"][1] + s["box"][3]) / 2
        near = min(big, key=lambda b: _dist(b["box"], cx, cy))
        if _dist(near["box"], cx, cy) < 60:
            bb = near["box"]
            near["box"] = [min(bb[0], s["box"][0]), min(bb[1], s["box"][1]), max(bb[2], s["box"][2]), max(bb[3], s["box"][3])]
    return [b["box"] for b in big]


def _dist(box, x, y):
    dx = max(box[0] - x, 0, x - box[2])
    dy = max(box[1] - y, 0, y - box[3])
    return (dx * dx + dy * dy) ** 0.5


def sort_rows(boxes):
    """세로 중심이 겹치는 것끼리 한 행으로 묶고, 행 안에서는 왼→오."""
    rows = []
    for b in sorted(boxes, key=lambda b: (b[1] + b[3]) / 2):
        cy = (b[1] + b[3]) / 2
        for row in rows:
            if row["y0"] <= cy <= row["y1"]:
                row["items"].append(b)
                row["y0"], row["y1"] = min(row["y0"], b[1]), max(row["y1"], b[3])
                break
        else:
            rows.append({"y0": b[1], "y1": b[3], "items": [b]})
    return [sorted(r["items"], key=lambda b: b[0]) for r in rows]


def assign_columns(rows, n):
    """격자 시트: 덩어리가 정확히 n개인 행에서 열 중심을 잡고, 모든 행의 덩어리를 가장 가까운 열에 합친다.
    이펙트·파편이 떨어져 있어도 몸통과 같은 칸으로 들어간다."""
    cx = lambda b: (b[0] + b[2]) / 2
    ref = next((r for r in rows if len(r) == n), None)
    if ref is None:
        sys.exit(f"!! 덩어리가 정확히 {n}개인 행이 없어 열 위치를 정할 수 없음: {[len(r) for r in rows]}")
    centers = [cx(b) for b in ref]
    out = []
    for row in rows:
        cols = [None] * n
        for b in row:
            k = min(range(n), key=lambda i: abs(centers[i] - cx(b)))
            c = cols[k]
            cols[k] = list(b) if c is None else [min(c[0], b[0]), min(c[1], b[1]), max(c[2], b[2]), max(c[3], b[3])]
        if any(c is None for c in cols):
            sys.exit(f"!! 비어 있는 열이 있음 (행 {rows.index(row) + 1}) — 시트를 확인하세요")
        out.append(cols)
    return out


def export(frames, out_dir: Path, name: str, anims: dict, fps: int):
    """frames: 잘라낸 RGBA 이미지들 → 같은 칸 크기·발밑 정렬로 저장."""
    out_dir.mkdir(parents=True, exist_ok=True)
    cw = max(f.width for f in frames) + PAD * 2
    ch = max(f.height for f in frames) + PAD * 2
    strip = Image.new("RGBA", (cw * len(frames), ch), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        cell = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        cell.paste(f, ((cw - f.width) // 2, ch - PAD - f.height), f)
        cell.save(out_dir / f"frame_{i:02d}.png")
        strip.paste(cell, (i * cw, 0))
    strip.save(out_dir / f"{name}_strip.png")
    meta = {"name": name, "frame_w": cw, "frame_h": ch, "frame_count": len(frames), "pivot": "bottom_center",
            "anims": {k: {"frames": v, "fps": fps, "loop": k != "attack"} for k, v in anims.items()}}
    (out_dir / f"{name}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"  {name}: {len(frames)}프레임, 칸 {cw}x{ch} → {out_dir}")


def parse_anims(spec: str):
    anims = {}
    for part in spec.split(","):
        k, rng = part.split(":")
        a, _, b = rng.partition("-")
        anims[k] = list(range(int(a), int(b or a) + 1))
    return anims


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet"); ap.add_argument("out")
    ap.add_argument("--anims", help="한 캐릭터: idle:0-1,run:2-5,attack:6-7")
    ap.add_argument("--columns", help="열별 캐릭터 이름 (쉼표)")
    ap.add_argument("--rows", help="행별 애니메이션 이름 (쉼표), --columns 와 함께. 같은 이름을 반복하면 한 애니메이션의 연속 프레임")
    ap.add_argument("--fps", type=int, default=8)
    ap.add_argument("--despill", action="store_true",
                    help="초록이 없어야 하는 그림(주인공·타워): 빛·이펙트에 묻은 초록 번짐 제거. 초록 몬스터에는 쓰지 말 것")
    a = ap.parse_args()
    src = Path(a.sheet)
    if not src.exists():
        sys.exit(f"시트 없음: {src}")
    im = chroma_key(Image.open(src), a.despill)
    rows = sort_rows(find_blobs(im))
    print(f"{src.name}: 찾은 덩어리 {len(rows)}행 × {[len(r) for r in rows]}")
    if a.columns:
        rows = assign_columns(rows, len(a.columns.split(",")))
        print(f"  열 기준으로 합친 뒤 {[len(r) for r in rows]}")
    crops = [[im.crop(tuple(b)) for b in row] for row in rows]
    out = Path(a.out)
    if a.columns:
        names, anim_names = a.columns.split(","), (a.rows or "idle").split(",")
        if len(rows) != len(anim_names) or any(len(r) != len(names) for r in rows):
            sys.exit(f"!! 기대 {len(anim_names)}행 × {len(names)}열 인데 찾은 건 {[len(r) for r in rows]} — 시트를 다시 생성하거나 MIN_AREA 조정")
        for ci, n in enumerate(names):
            anims = {}
            for ri, an in enumerate(anim_names):
                anims.setdefault(an, []).append(ri)
            export([crops[ri][ci] for ri in range(len(rows))], out / n, n, anims, a.fps)
    else:
        flat = [c for r in crops for c in r]
        anims = parse_anims(a.anims) if a.anims else {"idle": list(range(len(flat)))}
        need = max(i for v in anims.values() for i in v) + 1
        if len(flat) != need:
            sys.exit(f"!! 프레임 {need}개를 기대했는데 {len(flat)}개를 찾음 — 시트를 다시 생성하거나 MIN_AREA 조정")
        export(flat, out, out.name, anims, a.fps)


if __name__ == "__main__":
    main()
