"""유닛 시트의 빈 여백을 잘라 촘촘히 다시 붙인다. 그림은 한 점도 바꾸지 않고 자리만 옮긴다.
사용: python tools/art/pack_sheets.py [시트가 든 폴더 ...] 뒤에 godot --headless --path . --import   (폴더가 없으면 전부. 이미 붙인 시트는 건너뛴다)

칸 번호(cells) · 칸 크기(cell) · 줄 수(columns)는 자르기 전 그대로 두고, 칸마다 새 자리를 atlas.rects 에 더한다:
  rects[칸] = [시트에서의 x, y, 너비, 높이, 원래 칸 안에서의 x, y]   (게임은 SpriteVisual._atlas_frames 가 읽는다)
시트를 새로 만드는 도구(forest_frames.gd · frost_frames.gd · build_hero_motion.py)는 여백 있는 시트를 쓰므로 그 뒤에 이것을 돌린다 (린트 sheet-margin).

- 몬스터는 옆모습 한 장을 뒤집어 쓴다. 엔진의 3D 그림판은 뒤집을 때 여백 자리를 뒤집지 않으므로 좌우를 같은 만큼만 자른다.
- 용사는 여덟 방향 그림이 따로 있어 뒤집지 않는다 → 네 변을 바짝 자른다.
- 압축 블록(4점)과 축소판의 블록이 그대로 유지되게, 옮긴 자리를 원래 자리와 같은 격자에 맞춘다 → 압축된 그림까지 같다.
- 축소해서 읽을 때 옆 칸이 스미지 않게 둘레를 남긴다 (공격 시트는 두 배 크기라 더 넓게).
"""
import io
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SPRITES = ROOT / "art/sprites"
LIMIT = 4096
Image.MAX_IMAGE_PIXELS = None


def pages():
    """(json 경로, 그 안의 atlas, 좌우 대칭인가, 격자, 둘레)"""
    for meta in sorted(SPRITES.rglob("*.json")):
        rel = meta.relative_to(SPRITES).parts
        if rel[0] in ("raw", "raid_dragon") or "raw" in rel:
            continue
        data = json.loads(meta.read_text(encoding="utf-8"))
        if not isinstance(data, dict):
            continue
        hero = meta.name == "stride.json" or rel[0] == "portrait_motion"
        for atlas in (data.get("atlas"), *data.get("atlas_more", []), (data.get("attack") or {}).get("atlas") if meta.name == "stride.json" else None):
            if atlas and "cells" in atlas:
                big = atlas["file"] == "attack.png"
                yield meta, atlas, not hero, 16 if big else 8 if hero else 4, 16 if big else 8 if hero else 2


def place(sizes, width):
    """높은 것부터 가장 낮은 빈자리에 놓는다 (스카이라인). 반환: 자리, 높이"""
    sky, spots, top = [(0, 0, width)], {}, 0
    for i, (w, h) in sorted(enumerate(sizes), key=lambda s: (-s[1][1], -s[1][0], s[0])):
        best = None
        for k, (x, _, _) in enumerate(sky):
            if x + w > width:
                break
            y, j, right = 0, k, x + w
            while j < len(sky) and sky[j][0] < right:
                y = max(y, sky[j][1])
                j += 1
            if best is None or (y + h, x) < best[:2]:
                best = (y + h, x, y)
        end, x, y = best
        spots[i], top = (x, y), max(top, end)
        cut = [(x, end, w)]
        for a, b, c in sky:
            if a < x:
                cut.append((a, b, min(c, x - a)))
            if a + c > x + w:
                start = max(a, x + w)
                cut.append((start, b, a + c - start))
        sky = []
        for seg in sorted(cut):
            if sky and sky[-1][1] == seg[1] and sky[-1][0] + sky[-1][2] == seg[0]:
                sky[-1] = (sky[-1][0], seg[1], sky[-1][2] + seg[2])
            else:
                sky.append(seg)
    return spots, top


def pack(meta, atlas, even, grid, pad):
    path = meta.parent / atlas["file"]
    art = np.asarray(Image.open(path).convert("RGBA"))
    cw, ch = (int(v) for v in atlas["cell"])
    cols = int(atlas["columns"])
    boxes = {}
    for slot in sorted({int(v) for v in atlas["cells"].values()}):
        x0, y0 = slot % cols * cw, slot // cols * ch
        ink = art[y0:y0 + ch, x0:x0 + cw, 3] > 0
        if not ink.any():
            sys.exit(f"{path}: {slot}번 칸이 비어 있다")
        xs, ys = np.where(ink.any(0))[0], np.where(ink.any(1))[0]
        left, right, top, bottom = int(xs[0]) - pad, int(xs[-1]) + 1 + pad, int(ys[0]) - pad, int(ys[-1]) + 1 + pad
        if even:
            left = min(left, cw - right)
            right = cw - left
        # 원래 시트에서의 자리를 격자에 맞춘 상자 (칸 밖으로 나간 둘레는 빈칸으로 남긴다)
        ax, ay = (x0 + left) // grid * grid, (y0 + top) // grid * grid
        bx, by = -(-(x0 + right) // grid) * grid, -(-(y0 + bottom) // grid) * grid
        inside = max(0, left), max(0, top), min(cw, right), min(ch, bottom)
        boxes[slot] = (x0, y0, ax, ay, bx - ax, by - ay, inside)
    order = list(boxes)
    sizes = [boxes[s][4:6] for s in order]
    found = []
    for width in range(max(512, max(w for w, _ in sizes)) // 64 * 64, LIMIT + 1, 64):
        if width >= max(w for w, _ in sizes):
            spots, height = place(sizes, width)
            if height <= LIMIT:
                found.append((width * height * (1.0 if max(width, height) <= 2048 else 1.03), width, height, spots))
    if not found:
        sys.exit(f"{path}: {LIMIT} 안에 들어가지 않는다")
    _, width, height, spots = min(found, key=lambda f: f[:3])
    out = np.zeros((height, width, 4), np.uint8)
    rects = [None] * (max(order) + 1)
    for n, slot in enumerate(order):
        x0, y0, ax, ay, _, _, (left, top, right, bottom) = boxes[slot]
        x, y = spots[n][0] + x0 + left - ax, spots[n][1] + y0 + top - ay
        out[y:y + bottom - top, x:x + right - left] = art[y0 + top:y0 + bottom, x0 + left:x0 + right]
        rects[slot] = [x, y, right - left, bottom - top, left, top]
    for slot, r in enumerate(rects):
        if r is None:
            continue
        x0, y0 = slot % cols * cw, slot // cols * ch
        back = np.zeros((ch, cw, 4), np.uint8)
        back[r[5]:r[5] + r[3], r[4]:r[4] + r[2]] = out[r[1]:r[1] + r[3], r[0]:r[0] + r[2]]
        old = art[y0:y0 + ch, x0:x0 + cw]
        seen = old[..., 3] > 0
        if not (np.array_equal(back[..., 3], old[..., 3]) and np.array_equal(back[seen], old[seen])):
            sys.exit(f"{path}: {slot}번 칸이 달라졌다")
    text = meta.read_bytes().decode("utf-8")
    mark = re.search(r'([ \t]*)"file": ?"' + re.escape(atlas["file"]) + '"', text)
    if mark is None or text.count(mark.group(0).strip()) != 1:
        sys.exit(f"{meta}: atlas 자리를 찾지 못했다")
    line = '"rects": ' + json.dumps(rects, separators=(",", ":")) + ","
    text = text[:mark.start()] + mark.group(1) + line + "\n" + text[mark.start():]
    json.loads(text)
    Image.fromarray(out).save(path, optimize=True)
    meta.write_bytes(text.encode("utf-8"))
    was = art.shape[0] * art.shape[1]
    print(f"{path.relative_to(SPRITES).as_posix():46} {art.shape[1]}×{art.shape[0]} → {width}×{height}  {width * height / was:.0%}")
    return was, width * height


def pack_dragon(name, count):
    """잿불룡의 컷 묶음 (name_N.png · name.json): 컷을 차례로 count 장에 나눠 붙인다.
    rects[컷] = [묶음, x, y, 너비, 높이, 칸 안에서의 x, y]   (RaidDragon._place 가 읽는다)"""
    folder = SPRITES / "raid_dragon"
    meta = folder / f"{name}.json"
    data = json.loads(meta.read_text(encoding="utf-8"))
    if "rects" in data:
        return 0, 0
    (cw, ch), (cols, rows) = data["cell"], data["grid"]
    old = [np.asarray(Image.open(folder / f"{name}_{i}.png").convert("RGBA")) for i in range(data["sheets"])]
    cels, boxes, grid, pad = [], [], 4, 4
    for i in range(max(c["first"] + c["count"] for c in data["clips"].values())):
        k = i % (cols * rows)
        cel = old[i // (cols * rows)][k // cols * ch:(k // cols + 1) * ch, k % cols * cw:(k % cols + 1) * cw]
        ink = cel[..., 3] > 0
        xs, ys = np.where(ink.any(0))[0], np.where(ink.any(1))[0]
        left, top = max(0, int(xs[0]) - pad) // grid * grid, max(0, int(ys[0]) - pad) // grid * grid
        right, bottom = min(cw, -(-(int(xs[-1]) + 1 + pad) // grid) * grid), min(ch, -(-(int(ys[-1]) + 1 + pad) // grid) * grid)
        cels.append(cel)
        boxes.append((left, top, right - left, bottom - top))
    rects, area = [], 0
    for page in range(count):
        part = range(page * len(cels) // count, (page + 1) * len(cels) // count)
        sizes = [boxes[i][2:] for i in part]
        found = []
        for width in range(-(-max(w for w, _ in sizes) // 64) * 64, LIMIT + 1, 64):
            spots, height = place(sizes, width)
            if height <= LIMIT:
                found.append((width * height, width, height, spots))
        if not found:
            sys.exit(f"{meta}: {LIMIT} 안에 들어가지 않는다")
        size, width, height, spots = min(found, key=lambda f: f[:3])
        out = np.zeros((height, width, 4), np.uint8)
        for n, i in enumerate(part):
            (x, y), (left, top, w, h) = spots[n], boxes[i]
            out[y:y + h, x:x + w] = cels[i][top:top + h, left:left + w]
            rects.append([page, x, y, w, h, left, top])
        Image.fromarray(out).save(folder / f"{name}_{page}.png", optimize=True)
        area += size
    for i in range(count, data["sheets"]):
        (folder / f"{name}_{i}.png").unlink()
        (folder / f"{name}_{i}.png.import").unlink(missing_ok=True)
    text = meta.read_bytes().decode("utf-8")
    mark = f'\t"sheets": {data["sheets"]},\n'
    if text.count(mark) != 1:
        sys.exit(f"{meta}: sheets 자리를 찾지 못했다")
    text = text.replace(mark, f'\t"sheets": {count},\n\t"rects": ' + json.dumps(rects, separators=(",", ":")) + ",\n")
    json.loads(text)
    meta.write_bytes(text.encode("utf-8"))
    was = sum(a.shape[0] * a.shape[1] for a in old)
    print(f"raid_dragon/{name} {len(cels)}컷  {data['sheets']}장 → {count}장  {area / was:.0%}")
    return was, area


def dragon_cel(meta, sheets, i):
    """용의 컷 하나를 원래 칸 크기로 되돌린다 (sheets = 묶음 그림 배열들)"""
    page, x, y, w, h, left, top = meta["rects"][i]
    out = np.zeros((meta["cell"][1], meta["cell"][0], 4), sheets[page].dtype)
    out[top:top + h, left:left + w] = sheets[page][y:y + h, x:x + w]
    return out


def grid_sheet(meta):
    """여백을 되돌린 바둑판 시트 (PNG 바이트). 칸 번호로 자리를 계산하는 검수 도구용"""
    atlas = json.loads(Path(meta).read_text(encoding="utf-8"))["atlas"]
    path = Path(meta).parent / atlas["file"]
    if "rects" not in atlas:
        return path.read_bytes()
    page, (cw, ch), cols = Image.open(path).convert("RGBA"), atlas["cell"], atlas["columns"]
    out = Image.new("RGBA", (cw * cols, ch * -(-len(atlas["rects"]) // cols)))
    for slot, r in enumerate(atlas["rects"]):
        if r:
            out.paste(page.crop((r[0], r[1], r[0] + r[2], r[1] + r[3])), (slot % cols * cw + r[4], slot // cols * ch + r[5]))
    raw = io.BytesIO()
    out.save(raw, "PNG")
    return raw.getvalue()


def main():
    picked = [Path(a).resolve() for a in sys.argv[1:]]
    total = [0, 0]
    for meta, atlas, even, grid, pad in list(pages()):
        if "rects" in atlas or (picked and not any(p == meta.parent or p in meta.parents for p in picked)):
            continue
        was, now = pack(meta, atlas, even, grid, pad)
        total[0] += was
        total[1] += now
    if not picked or SPRITES / "raid_dragon" in picked:
        for name, count in (("acts", 3), ("entry", 1)):
            was, now = pack_dragon(name, count)
            total[0] += was
            total[1] += now
    print(f"점 수 {total[0] / 1e6:.1f}M → {total[1] / 1e6:.1f}M")


if __name__ == "__main__":
    main()
