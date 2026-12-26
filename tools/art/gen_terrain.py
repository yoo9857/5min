"""지형 세트(바닥 재질·스탬프·바닥 무늬)를 만든다. 지시문은 art/terrain/<set>/prompts.json.

  python tools/art/gen_terrain.py generate forest            # raw/ 에 없는 원본만 ChatGPT 로 생성 (동시에 --jobs 개)
  python tools/art/gen_terrain.py generate forest --only road plaza --force   # 골라서 다시 생성
  python tools/art/gen_terrain.py process  forest            # raw/ → 게임용 텍스처 (+ .import 설정)

process 가 하는 일
  tiles   이음새 없는 반복 텍스처로: 반 칸 밀어 둔 그림과 '밝은 쪽이 이기는' 방식으로 섞어 겹친 흔적(유령)이 없게.
  stamps  가운데 원만 남기고 가장자리를 부드럽게 투명하게 (광장·여울·동굴처럼 바닥에 한 번 찍는 그림).
  decals  초록 배경 시트를 잘라(slice_sprites.py) 같은 크기 칸의 아틀라스 한 장(decals.png)으로 묶음.
  sheets  (있으면) 서 있는 소품 시트를 잘라 art/sprites/<이름>/ 의 소품 세트로 — 지형 세트가 props · details 로 고른다.
  atlas   (있으면) 큰 물건 시트를 투명 배경 한 장으로 (game/battle/field_art.gd 가 칸을 적는다).
게임은 data/config/terrain/<set>.json 으로 이 파일들을 찾는다.
"""
import argparse, json, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
TILE_SIZE = 1024
STAMP_SIZE = 1024
STAMP_FEATHER = 0.08   # 원 가장자리에서 투명해지는 폭 (반지름 비율)
SEAM_BAND = 0.22
DECAL_FEATHER = 0.4    # 바닥 무늬가 투명해지기 시작하는 곳 (가장자리에서 반지름 비율)       # 이음새 제거 때 원본을 유지하는 가운데 영역의 경계 폭 (그림 비율)

VRAM_IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{path}"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""


def write_import(png: Path, template=VRAM_IMPORT):
    """Godot 가는 3D 용 설정(VRAM 압축 + 밉맵)을 처음부터 쓰게. 이미 있으면 uid 를 살린 채 [params] 만 바꾼다."""
    imp = png.with_name(png.name + ".import")
    text = template.format(path=png.relative_to(ROOT).as_posix())
    if imp.exists():
        old = imp.read_text(encoding="utf-8")
        uid = next((l for l in old.splitlines() if l.startswith("uid=")), None)
        if uid:
            text = text.replace('type="CompressedTexture2D"\n', f'type="CompressedTexture2D"\n{uid}\n', 1)
    imp.write_text(text, encoding="utf-8")


def load_set(name):
    base = ROOT / "art/terrain" / name
    return json.loads((base / "prompts.json").read_text(encoding="utf-8")), base


def jobs(spec, base):
    """[(이름, raw 경로, kind, aspect, 지시문)]"""
    raw = base / "raw"
    out = [(k, raw / f"{k}.png", "tile", "square", v) for k, v in spec["tiles"].items()]
    out += [(k, raw / f"{k}.png", "map", "square", v) for k, v in spec.get("stamps", {}).items()]
    if "decals" in spec:
        out.append(("decals", raw / "decals.png", "decals", "landscape", spec["decals"]["prompt"]))
    for k, v in spec.get("strips", {}).items():
        out.append((k, raw / f"{k}.png", v.get("kind", "strips"), "landscape", v["prompt"]))
    for k, v in standing(spec).items():
        out.append((k, raw / f"{k}.png", "sprites", v.get("aspect", "landscape"), v["prompt"]))
    return out


def standing(spec):
    """서 있는 물건의 시트들: 소품 세트(sheets) + 거기에 이어 붙이는 칸(more) + 큰 물건(atlas)"""
    return {**spec.get("sheets", {}), **spec.get("more", {}), **spec.get("atlas", {})}


def despill(im: Image.Image, holes=()) -> Image.Image:
    """자홍 배경이 비친 테두리를 뺀다: 빈 곳에서 네 점 안쪽까지, 자홍이 뚜렷한 만큼만 (보랏빛 꽃은 남는다).
    holes = 얇은 천처럼 속까지 배경이 비친 자리 [x0, y0, x1, y1] (그림의 0 ~ 1)"""
    from scipy import ndimage
    a = np.asarray(im, np.float32).copy()
    near = ndimage.distance_transform_edt(a[..., 3] > 30) < 5
    h, w = near.shape
    for x0, y0, x1, y1 in holes:
        near[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)] = True
    high, low = np.minimum(a[..., 0], a[..., 2]), a[..., 1]
    over = np.clip(high - low, 0, None)
    share = np.clip((over / np.maximum(high, 1) - 0.06) / 0.22, 0, 1) * near
    for k in (0, 2):
        a[..., k] -= over * share * (1.0 if k == 2 else 0.8)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def lift(raw_sheet: Path, key="green") -> Image.Image:
    """시트에서 배경을 걷는다. magenta = 풀 · 꽃 · 잎이 많은 세트: 초록을 누르지 않고, 가장자리에 번진 자홍만 뺀다"""
    from slice_sprites import chroma_key
    if key != "magenta":
        return chroma_key(Image.open(raw_sheet), True)
    a = np.asarray(Image.open(raw_sheet).convert("RGB"), np.float32)
    back = np.median(np.concatenate([a[:6].reshape(-1, 3), a[-6:].reshape(-1, 3)]), 0)
    # 배경이 섞인 몫: 자홍은 초록이 가장 약하다 — 분홍 꽃은 초록도 밝아서 남는다
    spill = np.clip((np.minimum(a[..., 0], a[..., 2]) - a[..., 1]) / max(1.0, min(back[0], back[2]) - back[1]), 0, 1)
    near = 1 - np.clip((np.linalg.norm(a - back, axis=-1) - 60) / 110, 0, 1)
    share = np.maximum(near, np.where(spill > 0.80, spill, 0))
    ink = 1 - share
    rgb = np.where(ink[..., None] > 0.05, (a - back * share[..., None]) / np.maximum(ink[..., None], 0.05), 0)
    return Image.fromarray(np.dstack([rgb, ink * 255]).clip(0, 255).astype(np.uint8), "RGBA")


def on_green(src: Path) -> Path:
    """투명 배경 기준 그림을 초록 배경에 얹은 사본 (생성 엔진이 투명한 곳을 검정으로 읽지 않게)"""
    im = Image.open(src).convert("RGBA")
    im.thumbnail((1536, 1536))
    back = Image.new("RGBA", im.size, (0, 255, 0, 255))
    back.alpha_composite(im)
    out = ROOT / "art/build/terrain_refs" / src.name
    out.parent.mkdir(parents=True, exist_ok=True)
    back.convert("RGB").save(out)
    return out


def generate(name, only, force, n_jobs):
    spec, base = load_set(name)
    todo = [j for j in jobs(spec, base) if (not only or j[0] in only) and (force or not j[1].exists())]
    ref = ROOT / spec["style_ref"] if spec.get("style_ref") else None

    def run(j):
        key, out, kind, aspect, prompt = j
        cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), prompt, "--kind", kind, "--aspect", aspect]
        if kind in ("sprites", "strips", "masonry", "decals"):
            cmd += ["--backdrop", spec.get("key", "green")]
        if kind == "sprites":
            cmd += ["--style", "world", "--ref", str(on_green(ROOT / standing(spec)[key]["ref"]))]
        elif ref and ref.exists() and kind not in ("decals", "strips"):
            cmd += ["--ref", str(ref)]
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
        lines = (r.stdout + r.stderr).strip().splitlines()
        notes = [l for l in lines if l.startswith("!!")]
        return key, r.returncode, [" ".join(notes + lines[-1:])] if lines else [""]

    print(f"생성 {len(todo)}개: {' '.join(j[0] for j in todo)}")
    with ThreadPoolExecutor(n_jobs) as ex:
        results = list(ex.map(run, todo))
    for key, code, last in results:
        print(("ok   " if code == 0 else "FAIL ") + key + "  " + last[0])
    return 0 if all(code == 0 for _, code, _ in results) else 1


def make_tileable(im: Image.Image) -> Image.Image:
    """반 칸 굴린 그림(가장자리가 원본 가운데라 이어짐)을 가장자리 쪽에 깐다. 경계는 밝기+노이즈로 골라 겹침 없이 맞물림."""
    a = np.asarray(im.convert("RGB").resize((TILE_SIZE, TILE_SIZE), Image.LANCZOS), np.float32)
    n = TILE_SIZE
    b = np.roll(a, (n // 2, n // 2), (0, 1))
    t = np.abs(np.linspace(-1, 1, n, dtype=np.float32))
    edge = np.maximum(t[:, None], t[None, :])
    rng = np.random.default_rng(7)
    noise = np.asarray(Image.fromarray((rng.random((n // 32, n // 32)) * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC),
                       np.float32) / 255
    lum_a, lum_b = a.mean(2) / 255, b.mean(2) / 255
    keep_a = (1 - edge) * 2.4 + (noise - 0.5) * 0.5 + (lum_a - lum_b) * 0.8 - (1 - SEAM_BAND * 2.4) * 0.5
    w = np.clip(keep_a * 6 + 0.5, 0, 1)
    w = np.asarray(Image.fromarray((w * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), np.float32)[..., None] / 255
    w[edge > 0.97] = 0
    return Image.fromarray((a * w + b * (1 - w)).clip(0, 255).astype(np.uint8))


def make_stamp(im: Image.Image) -> Image.Image:
    im = im.convert("RGB").resize((STAMP_SIZE, STAMP_SIZE), Image.LANCZOS)
    n = STAMP_SIZE
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    r = np.hypot(x - n / 2 + 0.5, y - n / 2 + 0.5) / (n / 2)
    alpha = np.clip((1 - r) / STAMP_FEATHER, 0, 1)
    out = im.convert("RGBA")
    out.putalpha(Image.fromarray((alpha * 255).astype(np.uint8)))
    return out


def feather(im: Image.Image) -> Image.Image:
    """바닥 무늬 가장자리를 원형으로 서서히 투명하게 → 동그란 스티커가 아니라 바닥에 스민 것처럼"""
    a = np.asarray(im, np.float32)
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    r = np.hypot((x - w / 2 + 0.5) / (w / 2), (y - h / 2 + 0.5) / (h / 2))
    a[..., 3] *= np.clip((1 - r) / DECAL_FEATHER, 0, 1)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def wither(im: Image.Image) -> Image.Image:
    """살아 있는 풀 · 꽃 색을 마른 짚 색으로 (생성 엔진이 둘레에 풀과 꽃을 붙여 그린다 — 전쟁터에는 없다)"""
    a = np.asarray(im.convert("RGBA"), np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    lum = 0.3 * r + 0.59 * g + 0.11 * b
    green = np.clip((g - np.maximum(r, b)) / 20, 0, 1)
    petal = np.clip((np.minimum(r, b) - g) / 22, 0, 1)
    k = np.maximum(green, petal)[..., None]
    straw = np.stack([lum * 0.98, lum * 0.82, lum * 0.60], -1)
    a[..., :3] = a[..., :3] * (1 - k) + straw * k
    # 노란 기가 도는 풀 · 이끼 · 담쟁이까지: 따뜻한 색에서 초록을 짚 색만큼으로 누른다 (금 · 나무 · 돌은 이미 그 아래다)
    a[..., 1] = np.where(a[..., 2] < a[..., 0] * 0.72, np.minimum(a[..., 1], a[..., 0] * 0.83), a[..., 1])
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def pluck(im: Image.Image) -> Image.Image:
    """바닥 무늬에 섞여 그려진 흰 꽃을 뽑는다: 노란 꽃술을 흰 꽃잎이 둘러싼 작은 덩이만 찾아 둘레의 흙으로 메운다 (돌 · 화살 깃은 꽃술이 없어 그대로다)"""
    import cv2
    a = np.asarray(im.convert("RGBA")).copy()
    rgb = a[..., :3].astype(np.int16)
    unit = max(im.size) / 256
    white = ((rgb.min(-1) > 175) & (rgb.max(-1) - rgb.min(-1) < 60) & (a[..., 3] > 120)).astype(np.uint8)
    heart = ((rgb[..., 0] > 150) & (rgb[..., 0] - rgb[..., 2] > 90) & (a[..., 3] > 120)).astype(np.uint8)
    count, _, stats, middle = cv2.connectedComponentsWithStats(heart)
    mask = np.zeros(white.shape, np.uint8)
    found = 0
    for i in range(1, count):
        if not 2 * unit <= stats[i, cv2.CC_STAT_AREA] <= 40 * unit * unit:
            continue
        x, y = (int(round(v)) for v in middle[i])
        ring = np.zeros(white.shape, np.uint8)
        cv2.circle(ring, (x, y), max(3, round(5.5 * unit)), 1, -1)
        cv2.circle(ring, (x, y), max(1, round(2.0 * unit)), 0, -1)
        if white[ring > 0].mean() > 0.42:
            cv2.circle(mask, (x, y), round(10 * unit), 1, -1)
            found += 1
    if found:
        a[..., :3] = cv2.inpaint(a[..., :3], mask, 5 * unit, cv2.INPAINT_TELEA)
    print(f"  꽃 {found}송이 뽑음")
    return Image.fromarray(a)


def bare(im: Image.Image, what: str) -> Image.Image:
    """전쟁터의 바닥 무늬에서 그림에 붙어 온 노란 흙을 걷어 낸다 (둥근 흙이 남으면 스티커처럼 뜬다).
    burn = 그을음 · 갈라진 금: 어두운 곳만, water = 물만, things = 화살 · 돌: 밝거나 잿빛인 물건만, ash = 재 전체를 어둡게 (불씨는 그대로)"""
    import cv2
    a = np.asarray(im.convert("RGBA"), np.float32).copy()
    rgb, unit = a[..., :3], max(im.size) / 256
    lum = rgb @ np.array([0.3, 0.59, 0.11], np.float32)
    top = rgb.max(-1)
    sat = (top - rgb.min(-1)) / np.maximum(top, 1)
    size = tuple(max(3, int(v / (22 * unit))) for v in im.size)
    rough = cv2.resize(np.random.default_rng(7).random(size[::-1]).astype(np.float32), im.size, interpolation=cv2.INTER_CUBIC)
    y, x = np.mgrid[0:im.height, 0:im.width]
    far = np.hypot((x / im.width - 0.5) * 2, (y / im.height - 0.5) * 2)
    torn = np.clip((1.02 - far - 0.62 * rough) / 0.30, 0, 1)
    if what == "burn":
        soft = cv2.GaussianBlur(lum, (0, 0), 1.2 * unit)
        share = np.clip((92 - soft) / 46, 0, 1) * 0.86
        rgb = np.stack([lum * 0.30, lum * 0.25, lum * 0.31], -1)
    elif what == "ash":
        ember = np.clip((rgb[..., 0] - rgb[..., 2] - 70) / 60, 0, 1)[..., None]
        rgb = np.stack([lum * 0.46, lum * 0.42, lum * 0.50], -1) * (1 - ember) + rgb * ember
        share = np.maximum(torn * 0.80, ember[..., 0])
    else:
        keep = (rgb[..., 2] > rgb[..., 0] * 1.12) if what == "water" else (lum > 128) | ((sat < 0.24) & (lum > 58))
        keep = cv2.morphologyEx(keep.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
        reach = int(2 * round((3 if what == "water" else 2) * unit) + 1)
        share = cv2.GaussianBlur(cv2.dilate(keep, np.ones((reach, reach), np.uint8)).astype(np.float32), (0, 0), 1.4 * unit)
        tone = np.array([0.50, 0.50, 0.72] if what == "water" else [0.74, 0.66, 0.70], np.float32)
        rgb = (rgb * (0.30 if what == "water" else 0.45) + lum[..., None] * (0.70 if what == "water" else 0.55)) * tone
    return Image.fromarray(np.dstack([rgb, a[..., 3] * share]).clip(0, 255).astype(np.uint8))


def ashen(im: Image.Image, share: float, top: float = 0.0) -> Image.Image:
    """누런 풀 · 이끼를 재 묻은 색으로 share 만큼 (top = 이 높이 아래만: 큰 물건의 금장식은 두고 발치만). 전쟁터에 금빛 풀밭은 없다"""
    a = np.asarray(im.convert("RGBA"), np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    lum = 0.3 * r + 0.59 * g + 0.11 * b
    k = np.clip((g / np.maximum(r, 1) - 0.70) / 0.06, 0, 1) * np.clip((0.74 - b / np.maximum(r, 1)) / 0.14, 0, 1) * share
    k = (k * (np.arange(a.shape[0])[:, None] >= a.shape[0] * top))[..., None]
    a[..., :3] = a[..., :3] * (1 - k) + np.stack([lum * 0.66, lum * 0.55, lum * 0.52], -1) * k
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def make_atlas(raw_sheet: Path, key="green", cols=3, rows=2) -> tuple[Image.Image, list]:
    """큰 물건 시트 → 투명 배경 한 장과 물건마다의 자리 [x, y, 너비, 높이] (왼 → 오, 위 → 아래)"""
    im = lift(raw_sheet, key)
    owner = cell_owner(im, cols, rows)
    boxes = []
    for i in range(cols * rows):
        y, x = np.nonzero(owner == i)
        boxes.append([int(x.min()), int(y.min()), int(x.max() - x.min() + 1), int(y.max() - y.min() + 1)])
    return im, boxes


def cell_owner(im: Image.Image, cols: int, rows: int) -> np.ndarray:
    """픽셀마다 어느 칸의 물건인가 (-1 = 빈 곳). 칸의 선이 아니라 이어진 덩어리의 가운데로 정한다:
    선대로 자르면 넘어온 뿌리 끝이 잘려 옆 칸 물건의 머리 위에 붙는다 (2026-12-24)"""
    from scipy import ndimage
    ink = np.asarray(im.getchannel("A")) > 40
    blobs, n = ndimage.label(ink, np.ones((3, 3)))
    if n == 0:
        return np.full(ink.shape, -1)
    centers = ndimage.center_of_mass(ink, blobs, range(1, n + 1))
    sizes = ndimage.sum(ink, blobs, range(1, n + 1))
    home = np.full(n + 1, -1)
    for k, ((y, x), size) in enumerate(zip(centers, sizes), 1):
        if size >= 24:
            home[k] = min(rows - 1, int(y / im.height * rows)) * cols + min(cols - 1, int(x / im.width * cols))
    return home[blobs]


def slice_cells(raw_sheet: Path, grid: list, key="green") -> list:
    """칸이 정해진 시트 → 칸마다 물건 하나 (떨어져 선 창 두 자루처럼 한 칸에 덩어리가 여럿이어도 된다)"""
    im = lift(raw_sheet, key)
    cols, rows = grid
    owner = cell_owner(im, cols, rows)
    a = np.asarray(im)
    frames = []
    for i in range(cols * rows):
        mine = a.copy()
        mine[owner != i] = 0
        y, x = np.nonzero(owner == i)
        frames.append(Image.fromarray(mine[y.min():y.max() + 1, x.min():x.max() + 1]))
    return frames


def pack_sheet(frames: list, out: Path, cell_from: int):
    """소품 세트를 한 장에: 칸은 앞의 cell_from 개(첫 시트)의 가장 큰 물건에 맞추고, 더 큰 것(이어 세우는 벽)은 줄여 넣는다.
    게임은 이 한 장을 한 번에 그린다 (prop_batches.gd) — 물건 종류가 늘어도 그리기 호출은 그대로다"""
    pad = 4
    w = -(-(max(f.width for f in frames[:cell_from]) + pad * 2) // 4) * 4
    h = -(-(max(f.height for f in frames[:cell_from]) + pad * 2) // 4) * 4
    cols = min(6, len(frames))
    rows = -(-len(frames) // cols)
    sheet = Image.new("RGBA", (w * cols, h * rows), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        if f.width > w - pad * 2 or f.height > h - pad * 2:
            f = f.copy()
            f.thumbnail((w - pad * 2, h - pad * 2), Image.LANCZOS)
        sheet.paste(f, (i % cols * w + (w - f.width) // 2, (i // cols + 1) * h - pad - f.height), f)
    out.mkdir(parents=True, exist_ok=True)
    sheet.save(out / f"{out.name}_sheet.png")
    meta = {"name": out.name, "frame_w": w, "frame_h": h, "frame_count": len(frames), "sheet": f"{out.name}_sheet.png", "cols": cols, "rows": rows, "pivot": "bottom_center"}
    (out / f"{out.name}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8", newline="\n")
    write_import(out / f"{out.name}_sheet.png", VRAM_IMPORT.replace("high_quality=false", "high_quality=true"))
    print(f"  {out.name}: {len(frames)}칸 ({cols}x{rows}), 칸 {w}x{h}")


def make_strips(raw_sheet: Path, base: Path, rows: list, tight=False, over=72) -> list:
    """바닥 띠 시트 → 띠마다 한 장. 오른쪽 끝을 왼쪽 끝에 겹쳐 녹여 가로로 끝없이 이어지게 한다 (over = 겹치는 너비, 널빤지처럼 양 끝이 통째로 끝나는 그림은 0). 빈 이름의 줄은 쓰지 않는다"""
    from slice_sprites import chroma_key
    a = np.asarray(chroma_key(Image.open(raw_sheet), True), np.float32)
    filled = (a[..., 3] > 40).mean(1) > 0.5
    edges = np.flatnonzero(np.diff(np.concatenate([[0], filled.astype(int), [0]])))
    bands = [(s, e) for s, e in zip(edges[::2], edges[1::2]) if e - s > 40]
    if len(bands) != len(rows):
        sys.exit(f"띠 {len(rows)}줄을 기대했는데 {len(bands)}줄을 찾음: {bands}")
    for name, (s, e) in zip(rows, bands):
        if not name:
            continue
        band = a[s + 2:e - 2] if tight else a[max(0, s - 22):e + 22]
        if tight:
            band[..., 3] = 255
        band[..., :3] *= band[..., 3:] / 255
        out = band[:, :band.shape[1] - over].copy()
        if over:
            ramp = np.linspace(0, 1, over, dtype=np.float32)[None, :, None]
            out[:, :over] = band[:, -over:] * (1 - ramp) + band[:, :over] * ramp
        out[..., :3] = np.where(out[..., 3:] > 0, out[..., :3] * 255 / np.maximum(out[..., 3:], 1), 0)
        im = Image.fromarray(out.clip(0, 255).astype(np.uint8))
        im.resize((1024, max(64, round(im.height * 1024 / im.width / 4) * 4)), Image.LANCZOS).save(base / f"{name}.png")
        write_import(base / f"{name}.png", VRAM_IMPORT.replace("high_quality=false", "high_quality=true"))
        print(f"  {name}: 띠 {im.width}x{im.height}")
    return [name for name in rows if name]


def make_decal_atlas(raw_sheet: Path, base: Path, count: int, cell: int, dry: bool, kinds: dict) -> Image.Image:
    sliced = base / "raw" / "decals_sliced"
    subprocess.run([sys.executable, str(ROOT / "tools/art/slice_sprites.py"), str(raw_sheet), str(sliced),
                    "--anims", f"idle:0-{count - 1}", "--despill"], cwd=ROOT, check=True)
    cols = (count + 1) // 2
    atlas = Image.new("RGBA", (cell * cols, cell * 2), (0, 0, 0, 0))
    for i in range(count):
        fr = Image.open(sliced / f"frame_{i:02d}.png").convert("RGBA")
        fr = feather(wither(pluck(fr.crop(fr.getbbox()))) if dry else fr.crop(fr.getbbox()))
        if str(i) in kinds:
            fr = bare(fr, kinds[str(i)])
        s = (cell - 8) / max(fr.size)
        fr = fr.resize((max(1, round(fr.width * s)), max(1, round(fr.height * s))), Image.LANCZOS)
        atlas.alpha_composite(fr, ((i % cols) * cell + (cell - fr.width) // 2, (i // cols) * cell + (cell - fr.height) // 2))
    return atlas


def stamp_from_decal(base: Path, frame: int, kind: str) -> Image.Image:
    """바닥 무늬 하나를 크게 찍는 스탬프로 (포탄 구덩이 · 그을음)"""
    im = Image.open(base / "raw" / "decals_sliced" / f"frame_{frame:02d}.png").convert("RGBA")
    im = feather(wither(pluck(im.crop(im.getbbox()))))
    if kind:
        return bare(im, kind).resize((STAMP_SIZE // 2, STAMP_SIZE // 2), Image.LANCZOS)
    a = np.asarray(im, np.float32).copy()
    lum = (a[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32))[..., None]
    # 갓 구운 흙처럼 주황빛이던 테두리를 식은 진흙 빛으로
    a[..., :3] = (a[..., :3] * 0.48 + lum * np.array([0.60, 0.47, 0.45], np.float32)) * 0.92
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    return im.resize((STAMP_SIZE // 2, STAMP_SIZE // 2), Image.LANCZOS)


def process(name):
    spec, base = load_set(name)
    made = []
    for key in spec["tiles"]:
        src = base / "raw" / f"{key}.png"
        if src.exists():
            make_tileable(Image.open(src)).save(base / f"{key}.png")
            made.append(key)
    for key in spec.get("stamps", {}):
        src = base / "raw" / f"{key}.png"
        if src.exists():
            make_stamp(Image.open(src)).save(base / f"{key}.png")
            made.append(key)
    dec = spec.get("decals")
    if dec and (base / "raw" / "decals.png").exists():
        make_decal_atlas(base / "raw" / "decals.png", base, dec["count"], dec["cell"], dec.get("wither", False), dec.get("bare", {})).save(base / "decals.png")
        made.append("decals")
        for key, frame in dec.get("stamps", {}).items():
            stamp_from_decal(base, frame, dec.get("bare", {}).get(str(frame), "")).save(base / f"{key}.png")
            write_import(base / f"{key}.png")
    for key in made:
        write_import(base / f"{key}.png")
    for key, strip in spec.get("strips", {}).items():
        if (base / "raw" / f"{key}.png").exists():
            make_strips(base / "raw" / f"{key}.png", base, strip["rows"], strip.get("kind") == "masonry", strip.get("over", 72))
            made.append(key)
    for key, sheet in spec.get("atlas", {}).items():
        src = base / "raw" / f"{key}.png"
        if src.exists():
            made.append(key)
            out = ROOT / sheet["out"]
            im, boxes = make_atlas(src, spec.get("key", "green"), *sheet.get("grid", [3, 2]))
            if spec.get("key") == "magenta":
                im = despill(im, sheet.get("holes", []))
            if len(boxes) == 1 and not sheet.get("boxes"):  # 한 장에 물건 하나: 빈 둘레를 잘라 그림이 곧 물건이 되게
                x, y, w, h = boxes[0]
                im = im.crop((x, y, x + w, y + h)).resize((1024, 1024), Image.LANCZOS)
            if sheet.get("wither"):
                im = wither(im)
                for i, (x, y, w, h) in enumerate(boxes):
                    im.paste(ashen(im.crop((x, y, x + w, y + h)), 0.9, 0.0 if i in sheet.get("ivy", []) else 0.62), (x, y))
            im.save(out)
            if sheet.get("boxes"):
                out.with_suffix(".json").write_text(json.dumps({"boxes": boxes}) + "\n", encoding="utf-8", newline="\n")
            write_import(out, VRAM_IMPORT.replace("high_quality=false", "high_quality=true"))
            print(f"  {key}: 물건 {len(boxes)}개 {boxes}  → game/battle/field_art.gd REGIONS")
    for key, sheet in spec.get("sheets", {}).items():
        parts = [(k, v) for k, v in {key: sheet, **{k: v for k, v in spec.get("more", {}).items() if v["into"] == key}}.items()
                 if (base / "raw" / f"{k}.png").exists()]
        if not parts:
            continue
        frames = []
        for k, v in parts:
            cut = slice_cells(base / "raw" / f"{k}.png", v["grid"], spec.get("key", "green"))
            if spec.get("key") == "magenta":
                cut = [despill(f) for f in cut]
            if v.get("dry", True):
                cut = [ashen(wither(f), float(v.get("ashen", {}).get(str(i), 0.0))) for i, f in enumerate(cut)]
            frames += cut
            made.append(k)
        pack_sheet(frames, ROOT / "art/sprites" / key, sheet["grid"][0] * sheet["grid"][1])
    missing = [j[0] for j in jobs(spec, base) if j[0] not in made]
    print(f"처리 {len(made)}개 → art/terrain/{name}/" + (f"   (원본 없음: {' '.join(missing)})" if missing else ""))
    return 1 if missing else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["generate", "process"])
    ap.add_argument("set")
    ap.add_argument("--only", nargs="*", default=[])
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--jobs", type=int, default=4)
    a = ap.parse_args()
    sys.exit(generate(a.set, set(a.only), a.force, a.jobs) if a.cmd == "generate" else process(a.set))


if __name__ == "__main__":
    main()
