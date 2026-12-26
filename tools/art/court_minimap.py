"""3장 전장의 미니맵 바탕 (art/ui/minimap/isle_*.jpg): 땅의 도형과 전장의 그림을 그대로 써서 손그림 지도처럼 짓는다 (그림 생성 한도를 쓰지 않는다).
길 = 어두운 테를 두른 크림색 띠, 물 = 밝은 물가 선, 나무와 집 = 전장의 그림을 크게 몇 채만, 가운데 원판 = 숲 가장자리 지도의 것.
    godot --path . --resolution 600x600 res://tools/art/minimap_guide.tscn -- isle_1 …      # 땅 빛깔을 재는 밑그림 → art/build/minimap/
    python tools/art/court_minimap.py [전장 …]                                              # → art/ui/minimap + 지문(baked.json)
전장(data/config/maps)을 고치면 다시 짓는다 (시험이 지문으로 알린다)."""
import hashlib, json, sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import map_guide

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/ui/minimap"
GUIDE = ROOT / "art/build/minimap"
SIZE = (480, 640)
K = 3
W, H = SIZE[0] * K, SIZE[1] * K
INK = (58, 38, 30)
LANE = np.array([250, 219, 160], np.float32)
WATER = {"isle": np.array([52, 160, 186], np.float32), "sluice": np.array([48, 176, 190], np.float32)}
SHORE = np.array([214, 238, 220], np.float32)
TREES = (0, 1, 2, 3)
TREE_WIDE = {0: 40, 1: 19, 2: 40, 3: 36}
HOUSE_GROW = (2.5, 2.1, 1.7, 1.4)
# 이보다 너른 그림(성문 · 대성당)은 그 판의 얼굴이라 길에 걸쳐도 세운다
FACE_WIDE = 11.0
CORE = ("forest_1", (0.5, 0.5015), 0.066)


def soft(mask, sigma):
    return ndimage.gaussian_filter(mask.astype(np.float32), sigma)


def tone(photo, mask, lift, rich):
    """밑그림에서 이 땅의 빛깔을 재어 지도답게 밝고 맑게"""
    small = np.asarray(photo.resize((W // K, H // K)), np.float32)
    here = small[mask[::K, ::K]]
    c = np.median(here, axis=0) if len(here) > 40 else np.array([120, 150, 80], np.float32)
    grey = c.mean()
    rich = min(rich, 0.6) if grey < 55 else rich  # 어두운 땅은 밝히면 빛깔만 튄다
    c = grey + (c - grey) * rich
    return np.clip(c * lift / max(grey, 1), 0, 255)


def brush(rng, power):
    """붓결: 가로로 누운 옅은 얼룩"""
    out = np.zeros((H, W), np.float32)
    for cell, share in ((70, 0.6), (26, 0.4)):
        raw = rng.standard_normal((H // (cell // 3) + 2, W // cell + 2)).astype(np.float32)
        out += np.asarray(Image.fromarray(raw).resize((W, H), Image.BICUBIC)) * share
    return (out * power)[..., None]


def cut(sheet, box):
    im = sheet.crop(box)
    tight = im.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
    return im.crop(tight) if tight else im


def inked(im, wide, thin=False):
    """그림을 지도 크기로 줄이고 어두운 테와 발밑 그늘을 두른다"""
    tall = max(4, round(im.height * wide / im.width))
    im = im.resize((wide, tall), Image.LANCZOS)
    pad = 9
    base = Image.new("RGBA", (wide + pad * 2, tall + pad * 2))
    alpha = Image.new("L", base.size)
    alpha.paste(im.getchannel("A"), (pad, pad))
    rim = alpha.filter(ImageFilter.MaxFilter(3 if thin else 5)).filter(ImageFilter.GaussianBlur(0.8))
    shade = Image.new("L", base.size)
    ImageDraw.Draw(shade).ellipse((pad + wide * 0.08, pad + tall - wide * 0.16, pad + wide * 0.98, pad + tall + 8), fill=120)
    base.paste((24, 26, 40), (0, 0), shade.filter(ImageFilter.GaussianBlur(3)))
    base.paste(INK, (0, 0), rim.point(lambda v: v // 2) if thin else rim)
    px = np.asarray(im, np.float32).copy()
    px[..., :3] = np.clip((px[..., :3] - 128) * 1.06 + (176 if thin else 142), 0, 255)
    lit = Image.fromarray(px.astype(np.uint8))
    base.paste(lit.convert("RGB"), (pad, pad), lit.getchannel("A"))
    return base, pad


def shapes(t, court, key):
    """섬의 뭍 · 던전의 방과 못 (화면 크기의 참 / 거짓)"""
    c = map_guide.Canvas(t["extent"], 8)
    c.d.rectangle((0, 0, *c.im.size), fill=0)
    for row in court.get(key, []):
        ring = map_guide.rounded(row["rim"], int(row.get("smooth", 5))) if isinstance(row, dict) else row
        c.d.polygon([c.px(p) for p in ring], fill=255)
    return np.asarray(c.im.resize((W, H), Image.NEAREST)) > 0


def build(name):
    raw = (ROOT / f"data/config/maps/{name}.json").read_bytes()
    map_def = json.loads(raw)
    t, court = map_def["terrain"], map_def["terrain"]["court"]
    ex, ez = t["extent"]
    isle = court["kind"] == "isle"
    rng = np.random.default_rng(map_guide.SEED)
    zone = np.asarray(map_guide.paint(map_def, 8).resize((W, H), Image.NEAREST))
    if not isle:  # 이끼는 방 안에만
        rooms = shapes(t, court, "halls") | (zone == map_guide.ZONE["road"])
        zone = np.where(rooms, zone, map_guide.ZONE["border"])
    at = {k: zone == v for k, v in map_guide.ZONE.items()}
    photo = Image.open(GUIDE / f"{name}.png").convert("RGB")
    spot = lambda x, z: ((x + ex) / (2 * ex) * W, (z + ez) / (2 * ez) * H)

    void = at["border"]
    water = at["river"]
    lane = at["road"]
    ground = np.zeros((H, W, 3), np.float32)
    ground[:] = tone(photo, at["grass"] | at["lush"], 132 if isle else 104, 1.35 if isle else 1.2)
    for zones, lift, rich in ((("lush",), 122, 1.5), (("forest",), 124, 1.25), (("path",), 158 if isle else 128, 1.15)):
        mask = np.any([at[z] for z in zones], axis=0)
        if mask.sum() > 400:
            m = soft(mask, 5)[..., None]
            ground = ground * (1 - m) + tone(photo, mask, lift, rich) * m
    ground += brush(rng, 7.0)
    if void.any():
        m = soft(void, 1.4)[..., None]
        near = np.exp(-ndimage.distance_transform_edt(void) / 14.0)[..., None]
        ground = ground * (1 - m) + (np.array([22, 28, 44], np.float32) + near * np.array([44, 48, 58], np.float32)) * m
        wall = soft(np.abs(ndimage.distance_transform_edt(void) - 3) < 3, 0.8)[..., None] * void[..., None]
        ground = ground * (1 - wall) + np.array([150, 160, 172], np.float32) * wall
    if water.any():
        body = soft(water, 3.0) > 0.5
        deep = np.clip(ndimage.distance_transform_edt(body) / 46.0, 0, 1)[..., None]
        blue = WATER[court["kind"]] * (1.12 - 0.34 * deep) + brush(rng, 5.0)
        out = ndimage.distance_transform_edt(~body)
        ink = soft((out > 5) & (out < 9), 0.9)[..., None] * 0.7
        rim = soft(out < 5.5, 0.9)[..., None]
        m = soft(body, 1.0)[..., None]
        ground = ground * (1 - ink) + np.array(INK, np.float32) * ink
        ground = ground * (1 - rim) + SHORE * rim
        ground = ground * (1 - m) + blue * m
    whole = soft(lane, 3.0) > 0.42
    away = ndimage.distance_transform_edt(~whole)
    edge = soft(away < 8.5, 0.9)[..., None]
    m = soft(away < 4.0, 0.9)[..., None]
    ground = ground * (1 - edge) + np.array(INK, np.float32) * edge
    inner = np.clip(ndimage.distance_transform_edt(away < 4.0) / 12.0, 0, 1)[..., None]
    ground = ground * (1 - m) + (LANE * (0.9 + 0.1 * inner) + brush(rng, 4.0)) * m
    page = Image.fromarray(np.clip(ground, 0, 255).astype(np.uint8))

    over = lane & (~shapes(t, court, "lands") if isle else shapes(t, court, "pools"))
    page = planks(page, over, map_def, spot)

    keep = ndimage.binary_dilation(whole, iterations=9)
    wet = ndimage.binary_dilation(water, iterations=3)
    boxes, jobs = {}, []
    for a in sorted(court["art"], key=lambda a: -a[4]):
        sheet = a[0]
        if sheet not in boxes:
            path = ROOT / f"art/terrain/landmarks/{sheet}"
            boxes[sheet] = (Image.open(f"{path}.png").convert("RGBA"), json.loads(Path(f"{path}.json").read_text(encoding="utf-8"))["boxes"])
        im, rects = boxes[sheet]
        b = rects[a[1]]
        art = cut(im, (int(b[0]), int(b[1]), int(b[0] + b[2]), int(b[1] + b[3])))
        art = art.transpose(Image.FLIP_LEFT_RIGHT) if len(a) > 5 and a[5] else art
        jobs.append((art, a[2], a[3], [a[4] / (2 * ex) * W * g for g in ((1.7, 1.4) if a[4] >= FACE_WIDE else HOUSE_GROW)], 0.0, 2 if a[4] >= FACE_WIDE else 1))
    sheet = Image.open(ROOT / "art/sprites/props_isle/props_isle_sheet.png").convert("RGBA")
    cells = {i: cut(sheet, (i % 6 * 368, i // 6 * 356, i % 6 * 368 + 368, i // 6 * 356 + 356)) for i in TREES}
    trees = [p for p in court["props"] if p[0] in TREES]
    rng.shuffle(trees)
    for i, x, z, s in (p[:4] for p in trees if isle):
        jobs.append((cells[int(i)], x, z, [TREE_WIDE[int(i)] * K * (0.8 + 0.3 * rng.random())], 0.0, 0))
    taken, put = [], []
    for art, x, z, wides, _, kind in jobs:
        cx, foot = spot(x, z)
        if not (-10 < cx < W + 10 and 0 < foot < H + 30):
            continue
        for wide in wides:
            wide = max(12, min(wide, 330 if kind == 2 else 200))
            tall = art.height * wide / art.width
            box = (cx - wide * 0.46, foot - tall * 0.9, cx + wide * 0.46, foot)
            low = (slice(int(max(0, foot - min(tall, wide) * 0.75)), int(max(1, min(H, foot + 3)))), slice(int(max(0, box[0])), int(max(1, min(W, box[2])))))
            blocked = keep[low]
            if blocked.size == 0 or blocked.mean() > (0.0, 0.03, 0.6)[kind] or kind == 0 and wet[low].mean() > 0.12:
                continue
            if any(min(box[2], o[2]) - max(box[0], o[0]) > min(wide, o[2] - o[0]) * (0.42 if kind == o[4] == 0 else 0.24)
                   and abs(foot - o[3]) < min(tall, o[3] - o[1]) * (0.5 if kind == o[4] == 0 else 0.74) for o in taken):
                continue
            up = (slice(int(max(0, box[1])), int(max(1, foot))), low[1])
            if kind < 2 and keep[up].mean() > 0.16:
                continue
            taken.append((*box, kind))
            put.append((foot, art, cx, round(wide)))
            break
    for foot, art, cx, wide in sorted(put, key=lambda p: p[0]):
        done, pad = inked(art, wide, art is cells[3])
        page.paste(done, (round(cx - wide / 2) - pad, round(foot) - done.height + pad), done)

    source, (u, v), r = CORE
    old = Image.open(OUT / f"{source}.jpg").convert("RGB")
    rr = r * old.width
    disc = old.crop((round(u * old.width - rr), round(v * old.height - rr), round(u * old.width + rr), round(v * old.height + rr)))
    wide = round(2 * r * W)
    disc = disc.resize((wide, wide), Image.LANCZOS)
    hole = Image.new("L", disc.size)
    ImageDraw.Draw(hole).ellipse((wide * 0.05, wide * 0.05, wide * 0.95, wide * 0.95), fill=255)
    cx, cy = spot(*map_def["nodes"][map_def["core"]])
    page.paste(disc, (round(cx - wide / 2), round(cy - wide / 2)), hole.filter(ImageFilter.GaussianBlur(2)))
    page.resize(SIZE, Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.0, 60, 2)).save(OUT / f"{name}.jpg", quality=90, optimize=True)
    return hashlib.md5(raw.replace(b"\r", b"")).hexdigest()


def planks(page, over, map_def, spot):
    """길이 물 위를 지나는 토막마다 나무 다리"""
    d = ImageDraw.Draw(page)
    marks, count = ndimage.label(ndimage.binary_closing(over, iterations=6))
    lines = map_guide.roads(map_def)
    for i in range(1, count + 1):
        ys, xs = np.nonzero(marks == i)
        if len(xs) < 260:
            continue
        c = np.array([xs.mean(), ys.mean()])
        best = min(((abs(np.hypot(*(np.array(spot(*p)) - c))), np.array(spot(*q)) - np.array(spot(*p))) for line in lines for p, q in zip(line, line[1:])), key=lambda e: e[0])
        way = best[1] / max(1e-6, np.hypot(*best[1]))
        side = np.array([-way[1], way[0]])
        rel = np.stack([xs, ys], 1) - c
        long, wide = np.percentile(np.abs(rel @ way), 97) + 9, 19
        quad = lambda a, b, w: [tuple(c + way * a + side * w), tuple(c + way * b + side * w), tuple(c + way * b - side * w), tuple(c + way * a - side * w)]
        d.polygon(quad(-long - 3, long + 3, wide + 6), fill=INK)
        n = max(3, round(long * 2 / 11))
        for k in range(n):
            a, b = -long + k * 2 * long / n, -long + (k + 1) * 2 * long / n - 3
            d.polygon(quad(a, b, wide), fill=(226, 146, 66) if k % 2 else (238, 162, 80))
        for s in (-1, 1):
            d.line([tuple(c - way * long + side * s * wide), tuple(c + way * long + side * s * wide)], fill=(170, 98, 44), width=6)
    return page


def main():
    names = sys.argv[1:] or [f"isle_{i}" for i in range(1, 11)]
    path = OUT / "baked.json"
    prints = json.loads(path.read_text(encoding="utf-8"))
    for name in names:
        prints[name] = build(name)
        print(name)
    path.write_text(json.dumps(prints, indent="\t") + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
