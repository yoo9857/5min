"""맵 굽기: 맵 json(data/config/maps/<id>.json)의 길·지형 좌표 → 바닥 재질 스플랫맵 + 확인용 배치도.
맵 json 을 고치면 반드시 다시 굽는다 (안 구우면 tools/lint.py 가 잡는다).

  python tools/art/map_guide.py                # 모든 맵
  python tools/art/map_guide.py forest_edge    # → art/map/forest_edge/splat_a.png, splat_b.png, splat.json, guide.png

구역(ZONES)을 PAINT_PPU 로 칠한 뒤 SPLAT_PPU 로 줄이며 평균 → 재질 8종의 섞는 비율(RGBA 2장).
게임(MapView + ground.gdshader)이 지형 세트(data/config/terrain/<set>.json)의 재질 텍스처를 이 비율대로 섞어 그린다.
길·강·연못·언덕 좌표는 게임과 같은 곡선(smooth)을 쓰므로 바닥 그림과 몬스터가 걷는 길이 어긋나지 않는다.

좌표: 이미지 왼쪽 위 = (x=-extent.x, z=-extent.z). 오른쪽 = +x, 아래 = +z(남쪽).
"""
import argparse, hashlib, json, math, random, sys
import numpy as np
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]

# 칠하는 구역: (이름, 배치도 색, 스플랫 재질). 재질 = data/config/terrain/<set>.json 의 layers 이름.
ZONES = [
    ("grass", (126, 196, 92), "grass"), ("lush", (92, 166, 80), "lush"), ("sunny", (168, 214, 104), "sunny"),
    ("flowers", (206, 160, 196), "flowers"), ("forest", (40, 110, 48), "forest"), ("road", (214, 178, 120), "road"),
    ("path", (190, 160, 110), "path"), ("bank", (222, 204, 150), "bank"), ("border", (34, 92, 40), "forest"),
    ("hill", (168, 176, 92), "grass"), ("hill_top", (196, 196, 120), "sunny"), ("river", (60, 140, 220), "bank"),
    ("ford", (150, 205, 235), "bank"), ("bridge", (140, 90, 50), "bank"), ("plaza", (176, 176, 186), "road"),
    ("cave", (70, 60, 60), "forest"),
]
ZONE = {name: i for i, (name, _, _) in enumerate(ZONES)}
# 스플랫 채널 순서 (splat_a RGBA, splat_b RGBA). 게임은 splat.json 의 layers 로 읽으므로 여기만 바꾸면 된다.
LAYERS = ["grass", "lush", "sunny", "flowers", "forest", "road", "path", "bank"]
PAINT_PPU = 32     # 구역을 칠하는 해상도 (월드 1칸당 픽셀)
SPLAT_PPU = 8      # 스플랫 해상도. 칠한 그림을 이만큼 줄이며 평균 → 경계가 부드러운 비율
GUIDE_PPU = 16
BANK_WIDTH = 1.1   # 강·연못 둘레 모래톱 폭 (map_layout.gd BANK_SLOPE 비탈 안쪽)
# 들판 얼룩: 게임 좌표와 상관없는 장식이라 고정 시드 노이즈로 깐다 (같은 맵은 항상 같은 모양)
SEED = 20261210
MAIN_ROAD = 1.1    # 관문 → 마법진 최단 길 폭 배율의 기본값 (맵 json road_scale.main 이 우선)
SIDE_ROAD = 0.72   # 나머지 샛길 폭 배율의 기본값 (road_scale.side)
WIDTH_WOBBLE = 0.16  # 길 폭이 길을 따라 출렁이는 정도
JUNCTION_SIZE = 0.66  # 갈림목의 트인 흙 반지름 (road_width 배)
# 경계 흐림 (월드 칸, 가우시안 시그마). 들판 얼룩끼리는 넓게 스며들고, 길·모래톱은 좁게 — 칼로 자른 듯한 가장자리를 없앤다
MEADOW = ["grass", "lush", "sunny", "flowers"]
MEADOW_SOFT = 0.7
EDGE_SOFT = {"road": 0.2, "path": 0.24, "bank": 0.22, "forest": 0.5}
EDGE_SOFT_DEFAULT = 0.25
FOREST_WOBBLE = 0.28  # 숲 바닥 가장자리 들쭉날쭉 (나무는 원 안에만 심기므로 바닥만 번진다)


def source_md5(map_def) -> str:
    """맵 정의의 지문. tools/lint.py 가 같은 식으로 계산해 스플랫이 맵보다 오래됐는지 잡는다."""
    return hashlib.md5(json.dumps(map_def, sort_keys=True, ensure_ascii=False).encode("utf-8")).hexdigest()


def smooth(points, n):
    """Catmull-Rom (uniform) 으로 조절점 사이를 n 등분. game/battle/map_layout.gd 의 smooth() 와 같은 식."""
    pts = [tuple(map(float, p)) for p in points]
    if n <= 1 or len(pts) < 3:
        return pts
    out = []
    for i in range(len(pts) - 1):
        p0 = pts[i - 1] if i > 0 else pts[i]
        p1, p2 = pts[i], pts[i + 1]
        p3 = pts[i + 2] if i + 2 < len(pts) else pts[i + 1]
        for k in range(n):
            s = k / n
            s2, s3 = s * s, s * s * s
            out.append(tuple(0.5 * (2 * p1[j] + (-p0[j] + p2[j]) * s + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * s2
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * s3) for j in range(2)))
    out.append(pts[-1])
    return out


def _cross(a, b, c, d):
    """선분 ab 와 cd 의 교점 (없으면 None)"""
    r = (b[0] - a[0], b[1] - a[1]); s = (d[0] - c[0], d[1] - c[1])
    den = r[0] * s[1] - r[1] * s[0]
    if abs(den) < 1e-9:
        return None
    t = ((c[0] - a[0]) * s[1] - (c[1] - a[1]) * s[0]) / den
    u = ((c[0] - a[0]) * r[1] - (c[1] - a[1]) * r[0]) / den
    return (a[0] + t * r[0], a[1] + t * r[1]) if 0 <= t <= 1 and 0 <= u <= 1 else None


def roads(map_def):
    """도로망의 길마다 곡선 [(x, z)...]. map_layout.gd 의 _edge_points() 와 같은 규칙 (from 노드 + via + to 노드)."""
    n = int(map_def.get("road_smooth", 1))
    nodes = map_def["nodes"]
    return [smooth([nodes[r["from"]]] + r.get("via", []) + [nodes[r["to"]]], n) for r in map_def["roads"]]


def gate_roads(map_def):
    """관문 노드에서 시작하는 길 (관문 밖으로 길을 이어 그리기 위해). 틈(rift)과 보스만 서는 안쪽 관문(inner)은 맵 안이라 뺀다"""
    gate_nodes = {g["node"] for g in map_def["gates"].values() if not g.get("rift") and not g.get("inner")}
    return [path for r, path in zip(map_def["roads"], roads(map_def)) if r["from"] in gate_nodes]


def river_path(map_def):
    return smooth(map_def["terrain"]["river"]["path"], int(map_def.get("road_smooth", 1)))


def bridges(map_def):
    """길이 강을 건너는 곳마다 다리 [(중심, 길 방향 단위벡터)]. map_layout.gd 의 bridges() 와 같은 규칙."""
    river = river_path(map_def)
    out = []
    for path in roads(map_def):
        for i in range(len(path) - 1):
            for j in range(len(river) - 1):
                hit = _cross(path[i], path[i + 1], river[j], river[j + 1])
                if hit:
                    dx, dz = path[i + 1][0] - path[i][0], path[i + 1][1] - path[i][1]
                    n = math.hypot(dx, dz) or 1
                    out.append((hit, (dx / n, dz / n)))
    return out


class Canvas:
    def __init__(self, extent, ppu):
        self.ex, self.ez = extent
        self.ppu = ppu
        self.im = Image.new("L", (round(self.ex * 2 * ppu), round(self.ez * 2 * ppu)), ZONE["border"])
        self.d = ImageDraw.Draw(self.im)

    def px(self, p):
        return ((p[0] + self.ex) * self.ppu, (p[1] + self.ez) * self.ppu)

    def circle(self, c, r, color):
        x, y = self.px(c)
        rr = r * self.ppu
        self.d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=color)

    def polyline(self, pts, width, color):
        w = width * self.ppu
        xy = [self.px(p) for p in pts]
        self.d.line(xy, fill=color, width=round(w))
        for p in pts:
            self.circle(p, width / 2, color)

    def band(self, a, b, width, color):
        dx, dz = b[0] - a[0], b[1] - a[1]
        n = math.hypot(dx, dz) or 1
        ox, oz = -dz / n * width / 2, dx / n * width / 2
        quad = [(a[0] + ox, a[1] + oz), (b[0] + ox, b[1] + oz), (b[0] - ox, b[1] - oz), (a[0] - ox, a[1] - oz)]
        self.d.polygon([self.px(p) for p in quad], fill=color)


def main_roads(map_def):
    """관문마다 마법진까지 가장 짧은 길에 든 roads 번호 집합 (큰길). 나머지는 샛길."""
    paths = roads(map_def)
    length = [sum(math.dist(p[i], p[i + 1]) for i in range(len(p) - 1)) for p in paths]
    adj = {}
    for k, r in enumerate(map_def["roads"]):
        adj.setdefault(r["from"], []).append((r["to"], k))
        adj.setdefault(r["to"], []).append((r["from"], k))
    out = set()
    for g in map_def["gates"].values():
        if g.get("rift"):
            continue
        best = {g["node"]: (0.0, [])}
        todo = [g["node"]]
        while todo:
            todo.sort(key=lambda n: best[n][0])
            n = todo.pop(0)
            for m, k in adj.get(n, []):
                d = best[n][0] + length[k]
                if m not in best or d < best[m][0] - 1e-9:
                    best[m] = (d, best[n][1] + [k])
                    todo.append(m)
        out.update(best.get(map_def["core"], (0, []))[1])
    return out


def _wave(rng, n=4):
    """매끄러운 1차원 출렁임 f(t) ∈ 약 [-1, 1] (사인 몇 개 합, 무작위 위상)"""
    terms = [(rng.uniform(0.6, 2.2) * (k + 1), rng.uniform(0, math.tau), 1 / (k + 1)) for k in range(n)]
    total = sum(a for *_, a in terms)
    return lambda t: sum(a * math.sin(f * t + p) for f, p, a in terms) / total


def _densify(pts, step):
    out = [pts[0]]
    for a, b in zip(pts, pts[1:]):
        n = max(1, math.ceil(math.dist(a, b) / step))
        out += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(1, n + 1)]
    return out


def wobbly_road(c, pts, width, color, rng):
    """폭이 길을 따라 출렁이는 길: 촘촘한 점마다 원을 찍는다 (가장자리에 잔 떨림도 조금)"""
    wave, jitter = _wave(rng), _wave(rng, 6)
    dense = _densify(pts, 0.25)
    s = 0.0
    for i, p in enumerate(dense):
        if i:
            s += math.dist(dense[i - 1], p)
        w = width * (1 + WIDTH_WOBBLE * wave(s * 0.12) + 0.05 * jitter(s * 0.9))
        c.circle(p, w / 2, color)


def blob(c, center, r, color, rng, wobble):
    """반지름이 각도에 따라 출렁이는 덩어리 (원 대신)"""
    wave = _wave(rng, 5)
    off = rng.uniform(0, 100)
    pts = []
    for k in range(72):
        a = math.tau * k / 72
        rr = r * (1 + wobble * wave(off + a * 1.6))
        pts.append(c.px((center[0] + math.cos(a) * rr, center[1] + math.sin(a) * rr)))
    c.d.polygon(pts, fill=color)


def meadow_patches(c, hx, hz):
    """들판 얼룩: 짙은 풀·마른 풀·꽃밭 (저주파 노이즈 문턱값) — 온통 같은 연두색이 되지 않게"""
    rng = np.random.default_rng(SEED)
    w, h = round(c.ex * 2 * 3), round(c.ez * 2 * 3)

    def field(cell):
        g = rng.random((h // cell + 3, w // cell + 3)).astype(np.float32)
        small = Image.fromarray((g * 255).astype(np.uint8)).resize((w + cell * 2, h + cell * 2), Image.BICUBIC)
        return np.asarray(small, np.float32)[cell:cell + h, cell:cell + w] / 255

    base = field(30) * 0.75 + field(12) * 0.25
    flower = field(10)
    layers = [(base > 0.6, "lush"), (base < 0.4, "sunny"), ((flower > 0.72) & (base >= 0.4), "flowers")]
    for mask, name in layers:
        m = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.5))
        m = m.resize(c.im.size, Image.BICUBIC).point(lambda v: 255 if v > 127 else 0)
        c.im.paste(ZONE[name], (0, 0), m)
    c.d.rectangle((0, 0, c.im.width, round(c.px((0, -hz - 1))[1])), fill=ZONE["border"])
    c.d.rectangle((0, round(c.px((0, hz + 1))[1]), c.im.width, c.im.height), fill=ZONE["border"])
    c.d.rectangle((0, 0, round(c.px((-hx - 1, 0))[0]), c.im.height), fill=ZONE["border"])
    c.d.rectangle((round(c.px((hx + 1, 0))[0]), 0, c.im.width, c.im.height), fill=ZONE["border"])


def rounded(ring, n):
    """닫힌 선을 부드럽게. game/battle/court_plan.gd 의 rounded() 와 같은 식 (Vector2.cubic_interpolate = Catmull-Rom)."""
    out = []
    k = len(ring)
    for i in range(k):
        p0, p1, p2, p3 = (ring[(i + d) % k] for d in (-1, 0, 1, 2))
        for s in range(n):
            t = s / n
            out.append(tuple(0.5 * (2 * p1[j] + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t * t
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t ** 3) for j in range(2)))
    return out


def area(ring):
    """둘레의 넓이: + = 바깥 둘레, - = 속의 빈 곳"""
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(ring, ring[1:] + ring[:1])) / 2


def road_shape(map_def, flare=2.8, soften=0.6):
    """3장 길 전체의 모양 (shapely): 갈림길은 안쪽 모서리가 둥글게 벌어지고, 폭이 바뀌는 턱은 부드럽게 이어진다"""
    from shapely.geometry import LineString, Point
    from shapely.ops import unary_union
    scale, main = map_def.get("road_scale", {}), main_roads(map_def)
    half = {k: map_def["road_width"] * float(scale.get(k, d)) / 2 for k, d in (("main", MAIN_ROAD), ("side", SIDE_ROAD))}
    parts = [LineString(p).buffer(half["main" if k in main else "side"]) for k, p in enumerate(roads(map_def))]
    for (x0, z0), (x1, z1) in (p[:2] for p in gate_roads(map_def)):
        n = math.hypot(x0 - x1, z0 - z1) or 1
        parts.append(LineString([(x0, z0), (x0 + (x0 - x1) / n * 24, z0 + (z0 - z1) / n * 24)]).buffer(half["main"], cap_style=2))
    x, z, r = map_def["terrain"]["plaza"]
    whole = unary_union(parts + [Point(x, z).buffer(r, 24)])
    return whole.buffer(flare).buffer(-flare - soften).buffer(soften).simplify(0.03)


def fray(c, big=0.85, small=0.34):
    """풀 · 재 · 이끼의 매끈한 가장자리를 해지게 한다: 큰 굽이와 잔 톱니만큼 그림을 비튼다"""
    a = np.asarray(c.im)
    h, w = a.shape
    rng = np.random.default_rng(SEED)

    def field(cell, reach):
        n = max(4, int(max(h, w) / (cell * c.ppu)))
        raw = Image.fromarray(((rng.random((n, n))) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        return ((np.asarray(raw, np.float32) / 255 - 0.5) * 2 * reach * c.ppu).astype(np.int32)
    ys, xs = np.ogrid[0:h, 0:w]
    dx, dy = (field(1.5, big) + field(0.42, small) for _ in range(2))
    c.im.paste(Image.fromarray(a[np.clip(ys + dy, 0, h - 1), np.clip(xs + dx, 0, w - 1)]))


def paint_court(map_def, c):
    """3장의 땅: 섬은 물 위의 뭍, 던전은 바위 속의 방. 돌길은 폭이 고르다 (테두리 돌이 그 끝을 따라 놓인다)"""
    t = map_def["terrain"]
    court = t["court"]
    rng = random.Random(SEED)

    def fill(key, zone):
        for row in court.get(key, []):
            ring = rounded(row["rim"], int(row.get("smooth", 5))) if isinstance(row, dict) else row
            c.d.polygon([c.px(p) for p in ring], fill=ZONE[zone])

    isle = court["kind"] == "isle"
    c.d.rectangle((0, 0, *c.im.size), fill=ZONE["river" if isle else "border"])
    fill("lands" if isle else "halls", "grass")
    for x, z, r in court.get("ash", []):
        blob(c, (x, z), r, ZONE["forest"], rng, 0.22)
    for x, z, r, kind in court.get("beds", []):
        blob(c, (x, z), r * 1.1, ZONE["forest" if kind == "ash" else "lush"], rng, 0.2)
    fray(c)
    if isle:  # 재와 풀은 뭍 위에만
        water = Canvas(t["extent"], c.ppu)
        water.d.rectangle((0, 0, *water.im.size), fill=255)
        for row in court["lands"]:
            water.d.polygon([water.px(p) for p in rounded(row["rim"], int(row.get("smooth", 5)))], fill=0)
        c.im.paste(ZONE["river"], (0, 0), water.im.point(lambda v: 255 if v == 255 else 0))
    fill("pools", "river")
    fill("paved", "path")
    lane = Canvas(t["extent"], c.ppu)
    lane.d.rectangle((0, 0, *lane.im.size), fill=0)
    for ring in sorted(court["road"], key=lambda r: -abs(area(r))):  # 바깥 둘레 → 속의 빈 곳
        lane.d.polygon([lane.px(p) for p in ring], fill=255 if area(ring) > 0 else 0)
    c.im.paste(ZONE["road"], (0, 0), lane.im)
    return c.im


def paint(map_def, ppu=PAINT_PPU):
    """구역 번호(ZONES 순서)를 칠한 L 그림. 나중 것이 앞의 것을 덮는다."""
    t = map_def["terrain"]
    c = Canvas(t["extent"], ppu)
    if "court" in t:
        return paint_court(map_def, c)
    hx, hz = map_def["half_size"]
    road_w = map_def["road_width"]
    rng = random.Random(SEED)
    c.d.rectangle((*c.px((-hx - 1, -hz - 1)), *c.px((hx + 1, hz + 1))), fill=ZONE["grass"])
    meadow_patches(c, hx, hz)
    for x, z, r in t.get("forests", []):
        blob(c, (x, z), r * 1.15, ZONE["forest"], rng, FOREST_WOBBLE)
    for x, z, r, _h in t.get("hills", []):
        c.circle((x, z), r, ZONE["hill"])
        blob(c, (x - r * 0.12, z - r * 0.12), r * 0.42, ZONE["hill_top"], rng, 0.2)
    river = t.get("river")
    if river:
        c.polyline(river_path(map_def), river["width"] + BANK_WIDTH * 2, ZONE["bank"])
        c.polyline(river_path(map_def), river["width"], ZONE["river"])
    for x, z, r in t.get("ponds", []):
        blob(c, (x, z), r + BANK_WIDTH, ZONE["bank"], rng, 0.12)
        c.circle((x, z), r, ZONE["river"])
    for x, z, r in t.get("fords", []):
        c.circle((x, z), r, ZONE["ford"])
    if t.get("cave"):
        x, z, r = t["cave"]
        c.circle((x, z), r, ZONE["cave"])
    scale = map_def.get("road_scale", {})
    main_w, side_w = road_w * float(scale.get("main", MAIN_ROAD)), road_w * float(scale.get("side", SIDE_ROAD))
    main = main_roads(map_def)
    all_roads = roads(map_def)
    for k, path in enumerate(all_roads):  # 샛길 먼저, 큰길이 위에
        if k not in main:
            wobbly_road(c, path, side_w, ZONE["path"], rng)
    for k, path in enumerate(all_roads):
        if k in main:
            wobbly_road(c, path, main_w, ZONE["road"], rng)
    for path in gate_roads(map_def):
        first, second = path[0], path[1]
        dx, dz = first[0] - second[0], first[1] - second[1]
        n = math.hypot(dx, dz) or 1
        wobbly_road(c, [(first[0] + dx / n * 6, first[1] + dz / n * 6), first], main_w, ZONE["road"], rng)
    degree = {}
    for r in map_def["roads"]:
        for key in ("from", "to"):
            degree[r[key]] = degree.get(r[key], 0) + 1
    for name, deg in degree.items():  # 갈림목은 밟혀서 조금 넓게 트인 흙
        if deg >= 3 and name != map_def["core"]:
            blob(c, map_def["nodes"][name], road_w * JUNCTION_SIZE, ZONE["road"], rng, 0.12)
    if river:
        half = (river["width"] + 1.6) / 2
        for (bx, bz), (dx, dz) in bridges(map_def):
            c.band((bx - dx * half, bz - dz * half), (bx + dx * half, bz + dz * half), road_w + 0.5, ZONE["bridge"])
    if t.get("plaza"):
        x, z, r = t["plaza"]
        c.circle((x, z), r + 0.6, ZONE["plaza"])
    return c.im


def guide(zones: Image.Image, scale: int) -> Image.Image:
    """구역 그림 → 색 배치도 (사람이 보는 확인용)"""
    small = zones.resize((zones.width // scale, zones.height // scale), Image.NEAREST)
    pal = Image.new("P", (1, 1))
    pal.putpalette([v for _, col, _ in ZONES for v in col] + [0] * (768 - 3 * len(ZONES)))
    p = small.copy()
    p.putpalette(pal.getpalette())
    return p.convert("RGB")


def _blur(a, sigma):
    """가우시안 흐림 (가로·세로 따로). 가장자리는 끝 값을 이어 붙여 어두워지지 않게."""
    if sigma <= 0:
        return a
    r = max(1, int(math.ceil(sigma * 3)))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2).astype(np.float32)
    k /= k.sum()
    for axis in (0, 1):
        pad = [(r, r) if ax == axis else (0, 0) for ax in range(a.ndim)]
        padded = np.pad(a, pad, mode="edge")
        a = sum(k[i] * np.take(padded, range(i, i + a.shape[axis]), axis=axis) for i in range(2 * r + 1))
    return a


def splat(zones: Image.Image, scale: int, meadow_soft=MEADOW_SOFT):
    """구역 그림 → 재질 비율 RGBA 두 장 (LAYERS 순서). 합은 항상 255 근처.
    경계가 칼로 자른 듯 보이지 않게 비율을 흐린다: 길·모래톱·숲 바닥은 EDGE_SOFT 만큼(좁게),
    들판 얼룩(MEADOW)끼리는 MEADOW_SOFT 만큼(넓게) 서로 스며든다. 들판 얼룩의 흐림은 들판 안에서만 계산해
    (정규화 합성곱) 길 옆 풀 색이 길 쪽으로 끌려가지 않는다."""
    idx = np.asarray(zones)
    h, w = idx.shape[0] // scale, idx.shape[1] // scale
    idx = idx[:h * scale, :w * scale]
    layer_of = np.array([LAYERS.index(layer) for _, _, layer in ZONES], np.uint8)
    lay = layer_of[idx]
    out = np.zeros((h, w, len(LAYERS)), np.float32)
    for i in range(len(LAYERS)):
        out[..., i] = (lay == i).reshape(h, scale, w, scale).mean(axis=(1, 3))
    ppu = PAINT_PPU / scale
    meadow = [LAYERS.index(n) for n in MEADOW]
    hard = [i for i in range(len(LAYERS)) if i not in meadow]
    soft = np.zeros_like(out)
    for i in hard:
        soft[..., i] = _blur(out[..., i], EDGE_SOFT.get(LAYERS[i], EDGE_SOFT_DEFAULT) * ppu)
    hard_sum = soft[..., hard].sum(axis=2)
    soft[..., hard] /= np.maximum(1.0, hard_sum)[..., None]
    room = 1.0 - np.minimum(1.0, hard_sum)
    share = np.stack([_blur(out[..., i], meadow_soft * ppu) for i in meadow], axis=2)
    total = share.sum(axis=2)
    share[..., 0] += np.where(total < 1e-4, 1.0, 0.0)
    share /= np.maximum(share.sum(axis=2), 1e-4)[..., None]
    for k, i in enumerate(meadow):
        soft[..., i] = share[..., k] * room
    out = np.round(soft * 255).astype(np.uint8)
    return [Image.fromarray(out[..., k:k + 4], "RGBA") for k in range(0, len(LAYERS), 4)]


SPLAT_IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{path}"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""


def bake(map_id):
    map_def = json.loads((ROOT / "data/config/maps" / f"{map_id}.json").read_text(encoding="utf-8"))
    out = ROOT / "art/map" / map_id
    out.mkdir(parents=True, exist_ok=True)
    zones = paint(map_def)
    guide(zones, PAINT_PPU // GUIDE_PPU).save(out / "guide.png")
    files = []
    for k, im in enumerate(splat(zones, PAINT_PPU // SPLAT_PPU, 0.16 if "court" in map_def["terrain"] else MEADOW_SOFT)):
        name = f"splat_{'ab'[k]}.png"
        im.save(out / name)
        imp = out / (name + ".import")
        text = SPLAT_IMPORT.format(path=(out / name).relative_to(ROOT).as_posix())
        if imp.exists():  # uid 는 살린다
            uid = next((l for l in imp.read_text(encoding="utf-8").splitlines() if l.startswith("uid=")), None)
            if uid:
                text = text.replace('type="CompressedTexture2D"\n', f'type="CompressedTexture2D"\n{uid}\n', 1)
        imp.write_text(text, encoding="utf-8")
        files.append(name)
    meta = {"extent": map_def["terrain"]["extent"], "ppu": SPLAT_PPU, "layers": LAYERS, "files": files,
            "source_md5": source_md5(map_def)}
    (out / "splat.json").write_text(json.dumps(meta, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    print(f"{map_id}: splat {zones.width // (PAINT_PPU // SPLAT_PPU)}x{zones.height // (PAINT_PPU // SPLAT_PPU)} "
          f"({len(LAYERS)} 재질) + guide.png → {out.relative_to(ROOT).as_posix()}/")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("map_ids", nargs="*", help="비우면 data/config/maps 의 모든 맵")
    a = ap.parse_args()
    ids = a.map_ids or sorted(p.stem for p in (ROOT / "data/config/maps").glob("*.json"))
    for map_id in ids:
        bake(map_id)


if __name__ == "__main__":
    main()
