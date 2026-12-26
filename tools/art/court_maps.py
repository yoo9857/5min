"""3장 전장의 지도 (data/config/maps/isle_*.json) 를 짓는다. 땅 · 길 · 볼거리의 자리는 손으로 적고, 물건은 장면 단위로 놓는다 (court_scenes.py).

규칙 (2026-12-26 사용자):
- 길을 막거나 가리는 것은 놓지 않는다. 서 있는 그림은 뿌리의 북쪽을 키만큼 덮으므로 그 자리까지 잰다
- 물가에 걸치지 않는다: 집은 뭍 안쪽 1.1칸부터, 배는 물 안쪽에만. 다리는 곧다 (check_bridges)
- 벽에 걸린 것은 벽면에 붙인다 (terrain.court.hung)
손으로 적은 것이 규칙에 걸려 빠지면 까닭을 화면에 알린다.

사용: python tools/art/court_maps.py [isle_1 …]   → 이어서 python tools/art/map_guide.py isle_1 … 로 바닥을 굽는다
"""
import json
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).parent))
import map_guide as G  # noqa: E402
from court_scenes import *  # noqa: E402,F403
from court_scenes import DRESS, DRIFTS, PIECES  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
# 소품의 (너비, 키). 없는 것은 1.9 x 1.5
TALL = {TREE: (3.0, 3.6), CYPRESS: (1.4, 3.8), BLOOM: (3.4, 3.6), BARE: (3.4, 3.6), SHRUB: (2.2, 2.6), ROSE: (2.2, 2.6), LAMP: (0.8, 3.0), CATTAIL: (1.6, 2.2)}
GROVE = {"green": (TREE, TREE, CYPRESS, SHRUB, SHRUB, ROSE, FERN, HYDRANGEA), "bloom": (BLOOM, TREE, ROSE, HYDRANGEA, SHRUB, LILAC, FERN),
         "ash": (BARE, BARE, BARE, BOULDER, CLUSTER), "yew": (YEW, YEW, BARE, PALE_ROSE, FERN, HEDGE),
         "poor": (BARE, SCARF_TREE, TREE, SHRUB, FERN, RUBBLE, BOULDER),
         "close": (CYPRESS, TREE, CYPRESS, BLOOM, C_HYDRANGEA, SHRUB, ROSE, FERN), "wither": (BARE, BARE, BARE, K_ROSE, BOULDER, K_RUBBLE, CLUSTER),
         "faded": (TREE, BARE, CYPRESS, K_ROSE, SHRUB, FERN, LILAC)}
# 땅을 차지하는 것: [가로 절반, 깊이 절반] (너비의 몫). 배 · 나무다리 · 빨랫줄은 지나다닌다
SOLID = {"village": {0: (.33, .13), 1: (.33, .13), 2: (.34, .16), 3: (.36, .09), 4: (.26, .12), 5: (.36, .20)},
         "harbour": {0: (.36, .16), 2: (.38, .22), 3: (.34, .08), 4: (.26, .15), 5: (.30, .10)},
         "vault": {1: (.38, .12), 4: (.44, .07)}, "vault_c": {0: (.38, .15), 1: (.38, .16), 2: (.42, .08), 3: (.40, .12), 4: (.36, .13), 5: (.36, .24)},
         "vault_d": {0: (.44, .20), 1: (.36, .16), 2: (.42, .14), 3: (.42, .14), 4: (.42, .18), 5: (.40, .12)},
         "bazaar": {0: (.42, .10), 1: (.38, .11), 2: (.42, .10), 3: (.40, .10), 4: (.38, .14), 5: (.40, .12)},
         "country": {0: (.28, .14), 1: (.38, .14), 2: (.42, .22), 3: (.38, .14), 4: (.40, .10), 5: (.40, .10)},
         "slum": {0: (.36, .13), 1: (.38, .13), 2: (.40, .12), 4: (.38, .12), 5: (.38, .12)},
         "grave": {0: (.32, .16), 1: (.14, .08), 2: (.24, .12), 4: (.38, .14), 5: (.34, .20)},
         "minster": {0: (.42, .16)}, "gate": {0: (.44, .10)},
         "cathedral": {0: (.34, .20), 1: (.34, .18), 2: (.42, .10), 3: (.42, .24), 4: (.40, .10), 5: (.42, .16)},
         "keep": {0: (.36, .20), 1: (.40, .10), 2: (.44, .10), 3: (.42, .18), 4: (.36, .20), 5: (.36, .16)},
         "garden": {0: (.42, .24), 1: (.34, .26), 2: (.36, .22), 3: (.42, .26), 4: (.38, .22), 5: (.20, .12)}}
FLOATS = {("harbour", 1), ("vault", 5)}
R = lambda v: round(v, 2)


def inside(p, ring):
    odd = False
    for (x1, z1), (x2, z2) in zip(ring, ring[1:] + ring[:1]):
        if (z1 > p[1]) != (z2 > p[1]) and p[0] < (x2 - x1) * (p[1] - z1) / (z2 - z1) + x1:
            odd = not odd
    return odd


def to_segment(p, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / ((dx * dx + dz * dz) or 1)))
    return math.hypot(p[0] - a[0] - dx * t, p[1] - a[1] - dz * t)


class Gauge:
    """선까지의 거리 · 둘레의 안팎을 한 번 재어 둔 격자 (자리마다 다시 재면 한 판에 몇 분이 걸린다)"""
    CELL = 0.125

    def __init__(self, half, rings=(), lines=()):
        self.x, self.z = half[0] + 24.0, half[1] + 28.0
        im = Image.new("L", (int(self.x * 2 / self.CELL), int(self.z * 2 / self.CELL)), 0)
        solid, edge = im.copy(), im
        for r in rings:
            ImageDraw.Draw(solid).polygon([self.px(p) for p in r], fill=1)
            ImageDraw.Draw(edge).line([self.px(p) for p in r + r[:1]], fill=1)
        for line in lines:
            ImageDraw.Draw(edge).line([self.px(p) for p in line], fill=1)
        self.solid = np.asarray(solid)
        self.far = ndimage.distance_transform_edt(np.asarray(edge) == 0) * self.CELL if rings or lines else np.full(self.solid.shape, 99.0)

    def px(self, p):
        return (p[0] + self.x) / self.CELL, (p[1] + self.z) / self.CELL

    def at(self, p):
        x, z = self.px(p)
        return min(self.far.shape[0] - 1, max(0, int(z))), min(self.far.shape[1] - 1, max(0, int(x)))


def road(a, b, *via):
    return {"from": a, "to": b, "via": [list(v) for v in via]}


MARK_WIDE = (1.9, 3.0, 2.9, 2.8, 1.7, 2.6)  # 바닥 장식의 너비: 배수구 · 깨진 돌 · 분필 지도 · 이끼 · 밧줄 · 배수로 덮개


class Court:
    def __init__(self, map_id, name, kind, terrain_set, prefix, half, nodes, roads, gates, seed=31):
        self.id, self.rng = map_id, random.Random(seed)
        self.court = {"kind": kind, "art": [], "props": [], "solids": []}
        self.map = {"_comment": f"3장 {name}. python tools/art/court_maps.py {map_id} 가 짓는다 (여기를 직접 고치지 않는다) → python tools/art/map_guide.py {map_id}",
                    "name": name, "gate_prefix": prefix, "half_size": list(half), "camera_range": [[-half[0] + 7, half[0] - 7], [-half[1] + 5, half[1] - 5]],
                    "road_width": 2.9, "road_smooth": 9, "road_scale": {"main": 1.12, "side": 0.86}, "core": "core",
                    "nodes": {"core": [0, 0], **nodes}, "roads": roads,
                    "gates": {k: {"name": v[0], "common": len(v) < 3, "node": v[1], **({"inner": True} if len(v) > 2 else {})} for k, v in gates.items()},
                    "terrain": {"set": terrain_set, "extent": [half[0] + 22, half[1] + 20], "plaza": [0, 0, 4.5], "landmarks": [], "forests": [], "court": self.court}}
        self.half = half
        self.doors = [nodes[v[1]] for v in gates.values()]
        self.lanes = G.roads(self.map)
        for path in G.gate_roads(self.map):
            (x0, z0), (x1, z1) = path[0], path[1]
            n = math.hypot(x0 - x1, z0 - z1) or 1
            self.lanes.append([(x0 + (x0 - x1) / n * 24, z0 + (z0 - z1) / n * 24), (x0, z0)])
        self.boxes = {}
        self.road_gauge = Gauge(half, lines=self.lanes)

    def shape(self, **shapes):
        self.court.update(shapes)
        self.lands = [G.rounded(r["rim"], int(r.get("smooth", 5))) for r in shapes.get("lands", [])]
        self.halls = shapes.get("halls", [])
        self.pools = shapes.get("pools", [])
        self.paved = [G.rounded(r["rim"], int(r.get("smooth", 5))) if isinstance(r, dict) else r for r in shapes.get("paved", [])]
        self.piers = []
        self.land_gauge, self.hall_gauge, self.pool_gauge = Gauge(self.half, self.lands), Gauge(self.half, self.halls), Gauge(self.half, self.pools)

        self.bars = []
        self.dressing = False
        if self.lands:
            self.straighten()
        else:
            self.quarry(shapes.get("walls", []))

    def quarry(self, walls, clear=0.85):
        """던전: 꽉 찬 바위에서 방을 파낸다. 벽 · 바위를 한 덩어리로 합쳐 겹치는 면도 빈틈도 없고, 길에는 clear 칸 안으로 들어오지 않는다"""
        from shapely.affinity import translate
        from shapely.geometry import LineString, Point, Polygon, box
        from shapely.ops import unary_union
        high, wide = float(self.court["high"]), 1.2
        far = (self.half[0] + 34.0, self.half[1] + 34.0)
        rooms = unary_union([Polygon(h) for h in self.halls])
        rock = box(-far[0], -far[1], *far).difference(rooms)
        half = self.map["road_width"] * self.map["road_scale"]["main"] / 2 + clear
        lanes = unary_union([LineString(q).buffer(half) for q in self.lanes] + [Point(0, 0).buffer(self.map["terrain"]["plaza"][2] + clear * 0.6)])
        # 길 남쪽의 벽은 화면에서 제 높이만큼 위로 올라와 길을 덮는다: 그만큼 더 물린다
        tall_lanes = unary_union([lanes] + [translate(lanes, 0, (high + 0.5) * 0.9 * k / 3) for k in (1, 2, 3)])
        caps, posts, bulk = [], [], {high: [rock], 1.15: []}

        def add(path, closed, tall, broad):
            caps.append({"path": [[R(x), R(z)] for x, z in path], "closed": closed, "high": tall, "wide": broad})

        for body in getattr(rooms, "geoms", [rooms]):
            for k, ring in enumerate([body.exterior, *body.interiors]):
                shell = Polygon(ring).buffer(wide / 2 if k == 0 else -wide / 2, join_style=2).exterior
                line = list(shell.simplify(0.05).coords)[:-1]
                add(line, True, high, wide)
                posts += [[R(x), R(z), wide + 0.34, high + 0.30] for x, z in line if abs(x) < far[0] - 4 and abs(z) < far[1] - 4]
        for w in walls:
            tall, broad = float(w["high"]), float(w["wide"])
            path = [tuple(q) for q in G.smooth([list(q) for q in w["path"]], int(w.get("smooth", 1)))] if int(w.get("smooth", 1)) > 1 else [tuple(q) for q in w["path"]]
            left = LineString(path).difference((tall_lanes if tall == high else lanes).buffer(broad / 2 + 0.17)).difference(rock.buffer(-0.1))
            for piece in getattr(left, "geoms", [left]):
                if piece.length < 1.6:
                    continue
                line = list(piece.coords)
                add(line, False, tall, broad)
                bulk[high if tall == high else 1.15].append(piece.buffer(broad / 2, cap_style=2, join_style=2))
                corners = [line[0], line[-1]] if int(w.get("smooth", 1)) > 1 else line
                posts += [[R(x), R(z), broad + 0.34, tall + (0.5 if (x, z) in (line[0], line[-1]) else 0.3)] for x, z in corners if not rock.contains(Point(x, z)) and all(math.dist((x, z), q[:2]) > 1.2 for q in posts)]
        tall = unary_union(bulk[high])
        masses = []
        for level, solid in ((high, tall), (1.15, unary_union(bulk[1.15]).difference(tall))):
            rings = []
            for body in getattr(solid, "geoms", [solid]):
                for k, ring in enumerate([body.exterior, *body.interiors] if not body.is_empty else []):
                    line = [[R(x), R(z)] for x, z in list(ring.simplify(0.02).coords)[:-1]]
                    if k == 0 and level == high and max(abs(q[0]) for q in line) > far[0] - 1:
                        continue  # 바위 덩어리의 바깥 끝은 보이지 않는다
                    rings.append(line if (G.area(line) > 0) == (k == 0) else line[::-1])
            masses.append({"high": level, "rings": rings})
        xs, zs = (sorted({-far[a], far[a]} | {min(max(p[a], -far[a]), far[a]) for h in self.halls for p in h}) for a in (0, 1))
        tops = []
        for z0, z1 in zip(zs, zs[1:]):
            run = None
            for x0, x1 in zip(xs, xs[1:]):
                if rooms.contains(Point((x0 + x1) / 2, (z0 + z1) / 2)):
                    run = None
                elif run:
                    run[2] = x1
                else:
                    run = [x0, z0, x1, z1, high]
                    tops.append(run)
        self.court.update(caps=caps, posts=posts, masses=masses, tops=tops)
        self.bars = [(a, b, c["wide"] / 2, c["high"]) for c in caps for a, b in zip(c["path"], c["path"][1:] + (c["path"][:1] if c["closed"] else []))]

    def buried(self, x, z, wide, high):
        """그림이 벽에 묻히거나 가리는가. 서 있는 그림은 뒤로 누우므로 (카메라 48도) 북쪽 벽에서는 누운 만큼, 남쪽 벽에서는 벽이 가리는 만큼 떨어져야 온전히 보인다"""
        for a, b, half, tall in self.bars:
            x0, x1 = min(a[0], b[0]) - half, max(a[0], b[0]) + half
            z0, z1 = min(a[1], b[1]) - half, max(a[1], b[1]) + half
            if x + wide * 0.46 < x0 or x - wide * 0.46 > x1:
                continue
            if z0 - min(tall * 0.8, 1.6) < z < z1 + min(high * 0.75, tall * 1.12) + 0.12:
                return True
        return False

    def spans(self, path):
        """길이 물을 건너는 구간마다 (첫 점, 끝 점) 의 번호"""
        out, first, last = [], -1, -1
        for i, p in enumerate(path):
            if not self.dry(p, 0.35):
                first, last = i if first < 0 else first, i
            elif first >= 0 and math.dist(p, path[last]) > 3:
                out.append((first, last))
                first = -1
        return out + ([(first, last)] if first >= 0 else [])

    def straighten(self, reach=2.6):
        """다리는 곧다: 물을 건너는 구간과 그 앞뒤 reach 칸의 길을 곧게 편다 (상판 · 난간 · 길의 테두리가 한 줄로 이어진다)"""
        for r, path in zip(self.map["roads"], G.roads(self.map)):
            dense = [(a[0] + (b[0] - a[0]) * i / 16, a[1] + (b[1] - a[1]) * i / 16) for a, b in zip(path, path[1:]) for i in range(16)] + [path[-1]]
            far = [0.0]
            for a, b in zip(dense, dense[1:]):
                far.append(far[-1] + math.dist(a, b))
            fixed = []
            for first, last in self.spans(dense):
                i = next(k for k in range(len(far)) if far[k] >= far[first] - reach)
                j = next((k for k in range(len(far)) if far[k] >= far[last] + reach), len(far) - 1)
                fixed.append((i, j))
                for k, q in ((first, i), (last, j)):
                    self.piers.append(dense[k])
            if not fixed:
                continue
            via, k = [], 0
            while k < len(dense) - 1:
                span = next((q for q in fixed if q[0] <= k < q[1]), None)
                if span:
                    a, b = dense[span[0]], dense[span[1]]
                    via += [[R(a[0] + (b[0] - a[0]) * t), R(a[1] + (b[1] - a[1]) * t)] for t in (0, 0.08, 0.3, 0.5, 0.7, 0.92, 1)]
                    k = span[1]
                    step = far[k] + 2.4
                else:
                    if k > 0:
                        via.append([R(dense[k][0]), R(dense[k][1])])
                    step = far[k] + 2.4
                ahead = min([q[0] for q in fixed if q[0] > k] + [len(dense) - 1])
                k = min(ahead, next((n for n in range(k + 1, len(far)) if far[n] >= step), len(dense) - 1))
            nodes = self.map["nodes"]
            r["via"] = [v for v in via if math.dist(v, nodes[r["to"]]) > 1.2 and math.dist(v, nodes[r["from"]]) > 1.2]
        self.lanes = G.roads(self.map) + self.lanes[len(self.map["roads"]):]
        self.road_gauge = Gauge(self.half, lines=self.lanes)

    def road_gap(self, p):
        return self.road_gauge.far[self.road_gauge.at(p)]

    def rim(self, p):
        """물가까지의 거리 (안팎 모두 +)"""
        gauge = self.land_gauge if self.lands else self.pool_gauge
        return gauge.far[gauge.at(p)]

    def dry(self, p, edge=0.0):
        g = self.land_gauge
        if self.lands:
            return bool(g.solid[g.at(p)]) and self.rim(p) >= edge
        return bool(self.hall_gauge.solid[g.at(p)]) and not self.pool_gauge.solid[g.at(p)] and self.rim(p) >= edge

    def ashen(self, p):
        return any(math.hypot(p[0] - x, p[1] - z) < r for x, z, r in self.court.get("ash", []))

    def art_gap(self, p):
        return min([math.hypot(p[0] - a[2], p[1] - a[3]) - a[4] * 0.42 for a in self.court["art"]] + [99])

    def covers(self, x, z, wide, high):
        """서 있는 그림이 화면에서 길이나 수호석을 덮나 (키 1 은 뒤쪽 땅 1.2 를 덮는다)"""
        for i in range(5):
            for k in range(6):
                p = (x + wide * (i / 4 - 0.5) * 0.9, z + 0.25 - high * 1.2 * k / 5)
                if self.road_gap(p) < 1.75 or math.hypot(*p) < 5.0:
                    return True
        return False

    def high(self, sheet, index, wide):
        if sheet not in self.boxes:
            path = ROOT / f"art/terrain/landmarks/{sheet}.json"
            self.boxes[sheet] = json.loads(path.read_text(encoding="utf-8"))["boxes"] if path.exists() else [[0, 0, 1, 1]] * 6
        b = self.boxes[sheet][index]
        return wide * b[3] / b[2]

    def fault(self, a):
        """이 그림을 여기 놓으면 안 되는 까닭 ("" = 놓아도 된다)"""
        sheet, index, x, z, wide = a[:5]
        if any(math.hypot(x - o[2], (z - o[3]) * 1.25) < (wide + o[4]) * 0.45 for o in self.court["art"]):
            return "다른 물건"
        if self.covers(x, z, wide, self.high(sheet, index, wide)):
            return "길을 가림"
        if any(math.hypot(x - g[0], z - g[1] + 1.5) < 4.8 + wide * 0.5 for g in self.doors):
            return "문 앞"
        feet = [(x + wide * s, z + d) for s in (-0.40, 0, 0.40) for d in (-0.5, 0.2)]
        if (sheet, index) in FLOATS:
            if any(self.dry(p, 0) or self.rim(p) < 0.35 for p in feet):
                return "뭍에 걸림"
        elif not all(self.dry(p, 1.1 if self.lands else 0.7) for p in feet) or self.lands and self.rim((x, z)) < 1.4:
            return "물에 닿음"
        if self.buried(x, z, wide, self.high(sheet, index, wide)):
            return "벽에 묻힘"
        return ""

    def art(self, rows, must=True):
        for a in rows:
            why = self.fault(a)
            if why:
                if must:
                    print(f"    뺌 {self.id}: {a} — {why}")
                continue
            self.court["art"].append(a)
            s = SOLID.get(a[0], {}).get(a[1])
            if s:
                back = R(a[3] - a[4] * s[1] * 0.7)
                self.court["solids"].append([a[2], back, R(a[4] * s[0]), R(max(0.3, a[4] * s[1]))])
                self.map["terrain"]["landmarks"].append([a[2], back])

    def scene(self, name, x, z, flip=None, roam=7):
        """묶음 하나를 (x, z) 둘레에서 가장 온전히 들어가는 자리에 놓는다"""
        flip = self.rng.random() < 0.5 if flip is None else flip

        def rows(cx, cz):
            return [[a[0], a[1], R(cx + (-a[2] if flip else a[2])), R(cz + a[3]), a[4], bool(len(a) > 5 and a[5]) != flip] for a in PIECES[name]]
        spots = sorted(((i, k) for i in range(-roam, roam + 1) for k in range(-roam, roam + 1)), key=lambda q: math.hypot(*q))
        best = max(spots, key=lambda q: (sum(not self.fault(a) for a in rows(x + q[0], z + q[1])), -math.hypot(*q)))
        had = len(self.court["art"])
        self.art(rows(x + best[0], z + best[1]), must=False)
        if len(self.court["art"]) - had < len(PIECES[name]):
            print(f"    {self.id}: 묶음 {name} ({x}, {z}) — {len(self.court['art']) - had}/{len(PIECES[name])}")

    def seat(self, *kinds, corner=1.1):
        """방바닥 무늬를 물건에 맞춰 깐다: 물건이 한가운데 서고 곁들이는 살림까지 테두리 안에 들어온다"""
        for a in self.court["art"]:
            if (a[0], a[1]) in kinds:
                w, n, s, c = a[4] * 0.72 + 1.0, a[3] - 2.5, a[3] + 2.0, corner
                self.paved.append([[a[2] + x, z] for x, z in ((-w + c, n), (w - c, n), (w, n + c), (w, s - c), (w - c, s), (-w + c, s), (-w, s - c), (-w, n + c))])

    def on_rug(self, x, z, room=0.8):
        return self.halls and any(min(q[0] for q in p) - room < x < max(q[0] for q in p) + room and min(q[1] for q in p) - room < z < max(q[1] for q in p) + room for p in self.paved)

    def dress(self):
        """큰 물건마다 곁들이는 살림"""
        self.dressing = True
        for a in list(self.court["art"]):
            for frame, dx, dz, size in DRESS.get((a[0], a[1]), []):
                flip = len(a) > 5 and a[5]
                self.prop(self.rng.choice(frame) if isinstance(frame, tuple) else frame, a[2] + (-dx if flip else dx) * a[4], a[3] + dz, size, 0.55)
        self.dressing = False

    def prop(self, frame, x, z, size, gap=0.0):
        wide, high = TALL.get(frame, (1.9, 1.5) if frame < 100 or frame >= 104 else (2.2, 3.4))
        if self.halls and high * size > 2.0 and any(TALL.get(q[0], (0, 0))[1] * q[3] > 2.0 and abs(x - q[1]) < 1.3 and abs(z - q[2]) < 3.4 for q in self.court["props"]):  # 기둥이 기둥을 가리지 않는다
            return False
        if not self.dry((x, z), 0.9 if self.lands else 1.0) or self.road_gap((x, z)) < 2.15 or self.covers(x, z, wide * size * 0.7, high * size * 0.8):
            return False
        if any(math.hypot(x - q[1], z - q[2]) < max(gap, 0.5) for q in self.court["props"]) or any(math.hypot(x - g[0], z - g[1] + 1.5) < 4.8 for g in self.doors):
            return False
        if any(abs(x - o[0]) < o[2] + 0.35 and -0.9 < z - o[1] - 0.2 < o[3] + 0.25 for o in self.court["solids"]) or gap >= 1.0 and self.art_gap((x, z)) < 0.9:
            return False
        if self.buried(x, z, wide * size, high * size) or not self.dressing and self.on_rug(x, z):
            return False
        if self.lands and frame in (LAMP, STREET_LAMP, PENNANT) and any(math.dist((x, z), p) < 5.0 for p in self.piers):  # 다리 어귀에는 이미 등이 넷 선다
            return False
        self.court["props"].append([frame, R(x), R(z), R(size)])
        return True

    def props(self, rows):
        for f, x, z, s in rows:
            self.prop(f, x, z, s)

    def groves(self, rows):
        """나무숲. 바닥도 그 자리만 짙은 풀(재 = 잿빛)로 칠해진다 (court.beds, map_guide.py)"""
        self.court.setdefault("beds", []).extend([list(q) for q in rows])
        for x, z, r, kind in rows:
            for _ in range(int(r * r * 5)):
                a, d = self.rng.uniform(0, math.tau), r * math.sqrt(self.rng.random())
                f = self.rng.choice(GROVE[kind])
                self.prop(f, x + math.cos(a) * d, z + math.sin(a) * d, self.rng.uniform(0.8, 1.08) if f in TALL else self.rng.uniform(0.5, 0.75), 1.5)

    def line(self, picks, a, b, step, size, gap=0.9):
        """한 줄로 세운다 (가로등 · 산울타리 · 비석 · 과수원)"""
        n = max(1, int(math.dist(a, b) / step))
        for i in range(n + 1):
            self.prop(picks[i % len(picks)], a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n, size * self.rng.uniform(0.95, 1.05), gap)

    def plot(self, picks, x, z, wide, deep, step, size):
        """네모난 밭 · 묘역: 줄과 칸을 맞춘다"""
        for i in range(int(deep / step[1]) + 1):
            row = [self.rng.choice(picks) for _ in range(7)]
            self.line(row, (x - wide / 2, z - deep / 2 + i * step[1]), (x + wide / 2, z - deep / 2 + i * step[1]), step[0], size, 1.2)

    def drifts(self, count, kind, apart=5.2, keep=(9, 8), only=None, near=None):
        """어울리는 것끼리 한 무더기씩. 무더기 사이는 비워 둔다 (타워 자리 · 쉬는 눈). near = 벽 · 물에서 이만큼 안쪽 (던전의 잡동사니)"""
        homes = []
        for _ in range(count * 50):
            if count <= 0:
                break
            p = (self.rng.uniform(-self.half[0] - 6, self.half[0] + 6), self.rng.uniform(-self.half[1] - 6, self.half[1] + 6))
            if abs(p[0]) < keep[0] and abs(p[1]) < keep[1] or not self.dry(p, 1.4 if self.lands else 0.8) or only and not only(p) or any(math.dist(p, q) < apart for q in homes) or self.art_gap(p) < 1.4:
                continue
            if near:
                d = min([self.rim(p)] + [to_segment(p, a, b) - half for a, b, half, _ in self.bars])
                if d < 0.8 or d > near:
                    continue
            picks, had = self.rng.choice(DRIFTS["ash" if self.ashen(p) else kind]), len(self.court["props"])
            turn = self.rng.uniform(0, math.tau)
            for i, f in enumerate(picks):
                a = turn + math.tau * i / max(2, len(picks) - 1)
                q = p if i == 0 else (p[0] + math.cos(a) * 1.35, p[1] + 0.35 + abs(math.sin(a)) * 0.9)
                size = self.rng.uniform(0.84, 1.0) if TALL.get(f, (0, 0))[1] > 3 else self.rng.uniform(0.54, 0.72)
                self.prop(f, *q, size, 0.7)
            if len(self.court["props"]) > had:
                homes.append(p)
                count -= 1

    def belt(self, kind, deep=21, step=2.7):
        """맵 바깥을 두르는 숲. 문 뒤가 휑하지 않고, 넓은 화면에서도 끝이 보이지 않는다"""
        picks = GROVE[kind]
        big = tuple(f for f in picks if TALL.get(f, (0, 0))[1] > 3 or f in (YEW, SCARF_TREE) and f == picks[1])
        x = -self.half[0] - deep
        while x < self.half[0] + deep:
            z = -self.half[1] - deep
            while z < self.half[1] + deep:
                p = (x + self.rng.uniform(-0.9, 0.9), z + self.rng.uniform(-0.9, 0.9))
                out = max(abs(p[0]) - self.half[0], abs(p[1]) - self.half[1])
                if out > 1.6 and not self.ashen(p) or out > 1.6 and kind == "ash":
                    f = self.rng.choice(big if self.rng.random() < 0.72 else picks)
                elif out > 1.6:
                    f = self.rng.choice(GROVE["ash"])
                else:
                    f = -1
                if f >= 0:
                    self.prop(f, *p, self.rng.uniform(0.9, 1.15) if f in big or f == BARE else self.rng.uniform(0.6, 0.8), 1.7)
                z += step
            x += step

    def mottle(self, count, kind="green"):
        """바닥에 풀이 돋은 자리를 군데군데"""
        self.court.setdefault("beds", [])
        for _ in range(count):
            p = (self.rng.uniform(-self.half[0], self.half[0]), self.rng.uniform(-self.half[1], self.half[1]))
            if self.dry(p, 1.0) and math.hypot(*p) > 7:
                self.court["beds"].append([R(p[0]), R(p[1]), R(self.rng.uniform(1.4, 3.6)), kind])

    def damp(self, count):
        """던전의 물가와 벽 발치에 이끼 낀 젖은 돌"""
        beds = self.court.setdefault("beds", [])
        for _ in range(count * 40):
            p = (self.rng.uniform(-self.half[0], self.half[0]), self.rng.uniform(-self.half[1], self.half[1]))
            wall = min(to_segment(p, a, b) - half for a, b, half, _ in self.bars)
            if count > 0 and min(self.rim(p), wall) < 1.3 and self.hall_gauge.far[self.hall_gauge.at(p)] > 0.6 and all(math.dist(p, b[:2]) > 5.5 for b in beds):
                beds.append([R(p[0]), R(p[1]), R(self.rng.uniform(1.6, 3.0)), "damp"])
                count -= 1

    def marks(self, count, apart=8.5):
        """넓은 빈 바닥에 누운 장식 (타워를 막지 않는다). 그림의 칸은 floor_marks.json 에서 읽는다"""
        sheet = ROOT / "art/terrain/landmarks/floor_marks.png"
        if not sheet.exists():
            return
        from PIL import Image
        (w, h), boxes, homes = Image.open(sheet).size, json.loads(sheet.with_suffix(".json").read_text(encoding="utf-8"))["boxes"], []
        order = []
        for _ in range(count * 60):
            p = (self.rng.uniform(-self.half[0] + 4, self.half[0] - 4), self.rng.uniform(-self.half[1] + 4, self.half[1] - 4))
            wall = min(to_segment(p, a, b) - half for a, b, half, _ in self.bars)
            if len(homes) >= count or math.hypot(*p) < 8 or self.road_gap(p) < 4.2 or not self.dry(p, 2.4) or wall < 1.9 or self.art_gap(p) < 2.2 or any(math.dist(p, q) < apart for q in homes):
                continue
            if any(math.dist(p, q[1:3]) < 1.9 for q in self.court["props"]) or any(math.dist(p, q[:2]) < q[2] + 1.6 for q in self.court.get("medals", [])) or self.on_rug(*p, 1.9) or self.buried(p[0], p[1] + 1.2, 2.6, 0.1):
                continue
            if not order:
                order = self.rng.sample(range(len(boxes)), len(boxes))
            i = order.pop()
            x, y, bw, bh = boxes[i]
            wide = MARK_WIDE[i] * self.rng.uniform(0.92, 1.08)
            self.court.setdefault("marks", []).append([R(p[0]), R(p[1]), R(wide), R(wide * bh / bw)] + [round(v, 4) for v in (x / w, y / h, (x + bw) / w, (y + bh) / h)])
            homes.append(p)

    def verge(self, along, pairs, step=1.75, every=6.5, size=0.62):
        """길가: 가로로 난 길은 북쪽에 along 을 줄지어, 세로로 난 길은 pairs 를 양쪽에 마주 세운다"""
        for path in self.lanes:
            line = [(a[0] + (b[0] - a[0]) * i / 12, a[1] + (b[1] - a[1]) * i / 12) for a, b in zip(path, path[1:]) for i in range(12)]
            run = far = 0.0
            for k, (a, b) in enumerate(zip(line, line[1:])):
                d = math.dist(a, b)
                if d < 1e-6:
                    continue
                run, far = run + d, far + d
                tx, tz = (b[0] - a[0]) / d, (b[1] - a[1]) / d
                if along and abs(tx) > 0.86 and run >= step:
                    run = 0.0
                    side = -1 if tx > 0 else 1
                    f = along[int(far / step) % len(along)]
                    if f in (FENCE, HEDGE) and abs(tx) < 0.975:  # 비스듬한 길에 네모난 울타리를 이으면 계단이 된다
                        f = DAISY if f == FENCE else PALE_ROSE
                        if self.rng.random() < 0.5:
                            continue
                    self.prop(f, a[0] - tz * side * 2.55, a[1] + tx * side * 2.55, size, 0.9)
                elif pairs and abs(tz) > 0.72 and run >= every:
                    run = 0.0
                    f = pairs[int(far / every) % len(pairs)]
                    for side in (-1, 1):
                        self.prop(f, a[0] - tz * side * 2.7, a[1] + tx * side * 2.7, 0.84 if TALL.get(f, (0, 0))[1] > 2.4 or f >= 100 and f < 104 else size, 1.0)

    def hang(self, pattern, step=3.0, high=2.2):
        """카메라가 보는 벽면(남쪽을 보는 앞면)마다 등 · 뿌리를 벽에 붙인다. lit 은 바닥도 비춘다"""
        hung, lamps, k = self.court.setdefault("hung", []), self.court.setdefault("lamps", []), 0
        for ring in next(m["rings"] for m in self.court["masses"] if m["high"] == high):
            for a, b in zip(ring, ring[1:] + ring[:1]):
                n = int(math.dist(a, b) / step)
                if n < 1 or abs(b[1] - a[1]) > 0.1 or b[0] > a[0]:  # 남쪽 면은 오른쪽 → 왼쪽으로 돈다
                    continue
                for i in range(n):
                    x, z = a[0] + (b[0] - a[0]) * (i + 0.5) / n, a[1]
                    if self.road_gap((x, z)) < 3.0 or abs(x) > self.half[0] + 14 or any(abs(x - q[2]) < (q[4] + 1.6) * 0.5 and abs(z - q[3]) < 1 for q in hung):
                        continue
                    kind = pattern[k % len(pattern)]
                    k += 1
                    if kind == "root":
                        hung.append(["vault_b", 5, R(x), R(z + 0.05), 1.7, R(high - 2.0), k % 4 == 1])
                    else:
                        hung.append(["vault_b", 3 if kind == "lit" else 4, R(x), R(z + 0.05), 0.92, 0.72, k % 3 == 0])
                        if kind == "lit":
                            lamps.append([R(x), R(z + 1.2), 4.4, 0.62])

    def check_nodes(self):
        """길의 꺾임점이 물 위에 있으면 다리 하나가 두 토막이 된다"""
        for name, p in self.map["nodes"].items() if self.lands else []:
            if not self.dry(p, 1.4) and self.half[0] > abs(p[0]) and self.half[1] > abs(p[1]):
                print(f"    점 {self.id}.{name}: {p} 이 물 위 · 물가에 있다")

    def check_bridges(self):
        """다리는 곧다: 물을 건너는 동안 길이 휘면 상판과 길이 어긋나 보인다. 굽은 곳 · 너무 긴 곳을 알린다"""
        for path in self.lanes if self.lands else []:
            dense = [(a[0] + (b[0] - a[0]) * i / 20, a[1] + (b[1] - a[1]) * i / 20) for a, b in zip(path, path[1:]) for i in range(20)] + [path[-1]]
            wet = [i for i, p in enumerate(dense) if not self.dry(p, 0.35)]
            while wet:
                last = next((k for k, i in enumerate(wet) if k + 1 == len(wet) or math.dist(dense[i], dense[wet[k + 1]]) > 3), 0)
                a, b = dense[max(0, wet[0] - 4)], dense[min(len(dense) - 1, wet[last] + 4)]
                bow = max(to_segment(p, a, b) for p in dense[wet[0]:wet[last] + 1])
                if bow > 0.32 or math.dist(a, b) > 13:
                    print(f"    다리 {self.id}: ({a[0]:.1f}, {a[1]:.1f}) → ({b[0]:.1f}, {b[1]:.1f}) 길이 {math.dist(a, b):.1f} · 휨 {bow:.2f}")
                wet = wet[last + 1:]

    def pave(self):
        """길의 둘레 · 판돌 마당의 테두리를 재어 적는다 (게임과 바닥 그림이 같은 선을 쓴다)"""
        from shapely.geometry import LineString, Polygon
        from shapely.ops import linemerge, unary_union
        whole = G.road_shape(self.map)
        rings = []

        def supple(line):
            """마디마다 살짝 꺾이던 길의 둘레를 고르게 편다 (곧은 다리는 곧은 채로)"""
            n = len(line)
            even = [p for a, b in zip(line, line[1:] + line[:1]) for m in [max(1, round(math.dist(a, b) / 0.5))] for p in [(a[0] + (b[0] - a[0]) * i / m, a[1] + (b[1] - a[1]) * i / m) for i in range(m)]]
            for _ in range(7):
                n = len(even)
                even = [((even[i - 1][0] + 2 * even[i][0] + even[(i + 1) % n][0]) / 4, (even[i - 1][1] + 2 * even[i][1] + even[(i + 1) % n][1]) / 4) for i in range(n)]
            return list(Polygon(even).exterior.simplify(0.012).coords)

        for body in getattr(whole, "geoms", [whole]):
            for k, ring in enumerate([body.exterior, *body.interiors]):
                spots = [[R(x), R(z)] for x, z in supple([tuple(q) for q in ring.coords][:-1])[:-1]]
                rings.append(spots if (G.area(spots) > 0) == (k == 0) else spots[::-1])
        self.court["road"] = rings
        if self.paved and self.halls:  # 방바닥 무늬는 물길 · 벽을 비켜 깔린다
            clear = unary_union([Polygon(p).buffer(1.0, join_style=2) for p in self.pools] + [LineString([a, b]).buffer(half + 0.7, cap_style=3) for a, b, half, _ in self.bars] + [whole.buffer(0.6)])
            for p in self.paved:
                if Polygon(p).intersection(clear).area > 0.6:
                    print(f"    방바닥 {self.id}: ({sum(q[0] for q in p) / len(p):.1f}, {sum(q[1] for q in p) / len(p):.1f}) 이 길 · 물 · 벽에 {Polygon(p).intersection(clear).area:.1f} 칸 걸린다")
            self.paved = [list(body.exterior.coords)[:-1] for p in self.paved for whole_room in [Polygon(p).difference(clear).buffer(-0.8, join_style=2).buffer(0.8, join_style=2)] for body in getattr(whole_room, "geoms", [whole_room]) if body.area > 6]
            self.court["paved"] = [[[R(x), R(z)] for x, z in p] for p in self.paved]
        if self.paved:
            yards = unary_union([Polygon(p) for p in self.paved]).boundary.difference(whole.buffer(0.1))
            yards = linemerge(yards) if yards.geom_type == "MultiLineString" else yards
            self.court["rims"] = [[[R(x), R(z)] for x, z in line.simplify(0.04).coords] for line in getattr(yards, "geoms", [yards]) if line.length > 0.8]

    def save(self):
        self.check_nodes()
        self.check_bridges()
        self.pave()
        path = ROOT / f"data/config/maps/{self.id}.json"
        path.write_text(shown(self.map) + "\n", encoding="utf-8", newline="\n")
        print(f"{self.id} {self.map['name']}: 큰 물건 {len(self.court['art'])} · 소품 {len(self.court['props'])} · 벽에 걸린 것 {len(self.court.get('hung', []))}")


def shown(v, depth=0):
    tab = "\t" * depth
    if isinstance(v, dict) and any(isinstance(x, (dict, list)) for x in v.values()):
        return "{\n" + ",\n".join(f"{tab}\t{json.dumps(k, ensure_ascii=False)}: {shown(x, depth + 1)}" for k, x in v.items()) + f"\n{tab}}}"
    if isinstance(v, list) and len(json.dumps(v, ensure_ascii=False)) > 150:
        return "[\n" + ",\n".join(f"{tab}\t{shown(x, depth + 1)}" for x in v) + f"\n{tab}]"
    return json.dumps(v, ensure_ascii=False)


def land(*rim, smooth=5):
    return {"rim": [list(p) for p in rim], "smooth": smooth}


def wall(*path, high=2.2, wide=1.2, smooth=1):
    return {"path": [list(p) for p in path], "high": high, "wide": wide, "smooth": smooth}


HOMES = {("village", 0), ("village", 1), ("village", 2), ("harbour", 0), ("harbour", 4), ("country", 0), ("country", 1), ("bazaar", 4)}


def isle_1():
    m = Court("isle_1", "물밑 등불길", "sluice", "sluice", "sluice_", (56, 62),
              {"c_nw": [-12.6, -8.2], "c_ne": [11.6, -7.8], "c_s": [0, 13.5], "g_w": [-61, -22], "w_fork": [-31, -20], "g_n": [6, -67], "n_fork": [17, -30], "g_e": [61, 5], "e_fork": [33, -3],
               "g_s": [-9, 67], "s_fork": [0, 32], "sw": [-32, 19], "se": [31, 25], "g_sw": [-61, 37]},
              [road("g_w", "w_fork", (-52, -22), (-41, -21)), road("w_fork", "c_nw", (-24, -17), (-18, -11.5)), road("c_nw", "core", (-8, -5), (-4, -2.4)),
               road("g_n", "n_fork", (6, -56), (9, -42)), road("n_fork", "c_ne", (20, -22), (17, -12.6)), road("n_fork", "w_fork", (4, -33), (-14, -33), (-25, -28)),
               road("g_e", "e_fork", (52, 5), (42, 1)), road("e_fork", "c_ne", (25, -6), (18, -8.6)), road("c_ne", "core", (8, -5), (4, -2.4)),
               road("g_s", "s_fork", (-9, 56), (-4, 43)), road("s_fork", "c_s", (0, 26), (0, 20)), road("c_s", "core", (0, 8), (0, 4)), road("g_sw", "sw", (-51, 37), (-40, 31)),
               road("w_fork", "sw", (-35, -8), (-36, 6)), road("sw", "s_fork", (-26, 29), (-12, 33)), road("e_fork", "se", (37, 6), (36, 17)), road("se", "s_fork", (23, 32), (11, 34))],
              {"west": ("서쪽 등불굴", "g_w"), "north": ("북쪽 수문", "g_n"), "east": ("동쪽 수로", "g_e"), "south": ("남쪽 계단", "g_s"), "southwest": ("남서 물길", "g_sw")})
    both = [wall((s * 5.6, 0.7), (s * 5.6, 2.4), (s * 3.5, 5.2), (s * 3.4, 7.4), (s * 5.2, 9.6), (s * 5.6, 12.8), smooth=4, high=1.15, wide=0.95) for s in (-1, 1)]
    m.shape(high=2.2,
            halls=[[[-16, -10], [16, -10], [16, 13], [-16, 13]], [[-46, -34], [-15.4, -34], [-15.4, 30], [-46, 30]], [[-17, -45], [34, -45], [34, -9.4], [-17, -9.4]],
                   [[15.4, -24], [48, -24], [48, 34], [15.4, 34]], [[-40, 12.4], [42, 12.4], [42, 46], [-40, 46]], [[-86, -30], [-44, -30], [-44, -14], [-86, -14]],
                   [[-3, -92], [15, -92], [15, -43], [-3, -43]], [[46, -4], [86, -4], [86, 14], [46, 14]], [[-18, 44], [1, 44], [1, 92], [-18, 92]], [[-86, 30], [-38, 30], [-38, 45], [-86, 45]]],
            pools=[[[-15.0, 0.4], [-11.6, 0.4], [-10.2, 2.0], [-6.9, 2.0], [-6.9, 3.6], [-10.8, 3.6], [-12.6, 1.9], [-15.0, 1.9]], [[-14.0, 6.8], [-8.8, 6.8], [-8.8, 10.6], [-14.0, 10.6]],
                   [[8.8, 6.6], [10.8, 6.6], [10.8, 8.6], [14.2, 8.6], [14.2, 10.6], [8.8, 10.6]], [[11.6, -1.0], [14.6, -1.0], [14.6, 3.0], [11.6, 3.0]],
                   [[-29, -9], [-20, -9], [-20, -6], [-26, -6], [-26, 5], [-29, 5]], [[-45, -10], [-41.5, -10], [-41.5, 22], [-45, 22]], [[-12, -28], [3, -28], [3, -25], [-5, -25], [-5, -17], [-12, -17]],
                   [[-16.2, -44.6], [-11.0, -44.6], [-11.0, -38.6], [-16.2, -38.6]], [[25, -44.6], [33, -44.6], [33, -28], [30, -28], [30, -40.4], [25, -40.4]],
                   [[22, 3], [30, 3], [30, 6], [25, 6], [25, 14], [22, 14]], [[38, -23.6], [46.6, -23.6], [46.6, -10], [43, -10], [43, -18], [38, -18]], [[42, 18], [46.6, 18], [46.6, 31], [42, 31]],
                   [[-38, 39], [-29, 39], [-29, 44.6], [-38, 44.6]], [[13, 39], [31, 39], [31, 42], [19, 42], [19, 44.6], [13, 44.6]], [[8, 18], [16, 18], [16, 25], [13, 25], [13, 21], [8, 21]], [[-16, 17], [-8, 17], [-8, 20], [-13, 20], [-13, 25], [-16, 25]]],
            walls=both + [wall((-10.6, -10.6), (9.0, -10.6)), wall((-15.6, -4.6), (-15.6, 13.4), (-5.0, 13.4)), wall((15.6, -4.4), (15.6, 13.4), (5.0, 13.4)), wall((24.4, -24.4), (34.6, -24.4)), wall((34, -24.4), (34, -9.0))])
    shields = [0.14, 0.34, 0.84, 0.72]  # 그림에서 방패 다섯 개만
    m.court["hung"] = [["vault", 3, 0.0, -9.95, 6.0, 0.42, False, *shields], ["vault_b", 5, -7.9, -9.95, 1.7, 0.2, False], ["vault_b", 3, -4.6, -9.95, 0.92, 0.72, False], ["vault_b", 4, 4.7, -9.95, 0.92, 0.72, True], ["vault_b", 3, 7.6, -9.95, 0.92, 0.72, False],
                       ["vault", 3, 29.4, -23.75, 5.6, 0.42, False, *shields], ["vault", 3, -36.0, -33.95, 6.0, 0.42, False, *shields]] + [["vault_b", 2, x, z, 2.6, 0.0, False, 0.20, 0.26, 0.80, 1.0] for x, z in ((-13.6, -44.95), (29.0, -44.95), (42.3, -23.95))]
    m.court["lamps"] = [[-4.6, -8.8, 4.4, 0.6], [7.6, -8.8, 4.2, 0.55], [-7.0, 0.4, 4.0, 0.55], [14.9, 5.4, 4.2, 0.55], [-9.8, 9.0, 3.4, 0.5]]
    m.court["planks"] = [[-8.5, 2.8, 90, 1.6], [-43.25, 5.0, 0, 3.5], [-27.5, -1.0, 0, 3.0], [23.5, 10.4, 0, 3.0], [-1.0, -26.5, 90, 3.0], [24.6, 40.5, 90, 3.0], [31.5, -34.0, 0, 3.0]]
    m.art([["vault", 4, 0.0, -8.5, 3.6], ["vault", 5, -11.2, 8.8, 3.0], ["vault", 1, 24.0, -34.6, 6.6],
           # 석상은 둘씩, 북쪽과 남쪽 들머리의 양옆을 지킨다
           ["vault_c", 0, -5.4, -38.6, 5.0], ["vault_c", 0, 18.6, -38.6, 5.0, True], ["vault_c", 0, -22.6, 43.4, 5.0], ["vault_c", 0, 5.6, 43.4, 5.0, True],
           # 서쪽 = 샘터, 북서 = 등불 작업장, 북 = 수문 조종실, 동 = 버섯 정원, 북동 = 배 고치는 곳, 남 = 쉼터와 지도 탁자
           ["vault_c", 5, -21.4, 11.4, 5.0], ["vault_d", 3, -18.4, -22.0, 5.4], ["vault_c", 2, -38.6, -30.4, 4.6], ["vault_c", 4, -46.6, -27.2, 4.0], ["vault_d", 0, 7.4, -21.4, 5.0], ["vault_d", 4, 28.8, 14.4, 4.8],
           ["vault_c", 4, 38.4, -11.8, 4.2], ["vault_c", 2, 28.8, -19.6, 4.4], ["vault_c", 3, 42.6, 13.4, 4.4], ["vault_c", 1, 38.8, 26.6, 4.6], ["vault_d", 1, 9.4, 28.6, 4.4], ["vault_d", 2, -9.4, 28.6, 4.8], ["vault_c", 3, 35.4, 40.0, 4.6], ["vault_c", 3, -42.6, 26.4, 4.4],
           ["vault_d", 4, -34.6, 35.4, 4.4], ["vault", 5, -13.6, -41.2, 2.8], ["vault", 5, 44.3, 25.6, 3.0], ["vault", 5, -33.6, 42.2, 3.0], ["vault", 5, 40.8, -20.8, 2.9]])
    m.props([[9, -10.6, -6.9, 0.44], [9, 3.2, -8.8, 0.4], [2, -7.2, -0.9, 0.62], [3, 7.2, -0.9, 0.62], [3, -14.0, 5.2, 0.6], [8, -7.4, 9.9, 0.64], [7, -6.8, 11.4, 0.58], [8, 7.6, 5.6, 0.6], [7, 12.6, 6.0, 0.62], [10, -7.9, 7.4, 0.46], [6, 9.6, -4.6, 0.5],
             [6, -9.8, 5.4, 0.4], [6, 8.2, 2.6, 0.4], [4, 13.8, 5.4, 0.56], [2, 7.0, 11.4, 0.6]])
    m.seat(("vault_d", 3), ("vault_d", 0), ("vault_d", 2), ("vault_d", 1), ("vault_c", 2))
    m.court["medals"] = [[a[2], R(a[3] + 0.4), R(a[4] * 0.72)] for a in m.court["art"] if a[0] == "vault_c" and a[1] in (0, 5)][:12]
    m.dress()
    m.court["beds"] = [[a[2], R(a[3] - 0.6), R(a[4] * 0.62), "damp"] for a in m.court["art"] if (a[0], a[1]) in (("vault_c", 1), ("vault_c", 3), ("vault_c", 4), ("vault_c", 5), ("vault_d", 4), ("vault", 1))]
    m.damp(60)
    m.verge((), (LIT, DEAD), every=8.5)
    m.drifts(58, "cellar", 4.6, (15.5, 13.5), near=2.8)
    m.marks(20)
    m.hang(("dead", "root", "lit", "dead", "root", "dead", "root", "lit"))
    m.court["lamps"] += [[R(p[1] + 0.8), R(p[2] + 0.7), 4.6, 0.6] for p in m.court["props"] if p[0] == LIT and math.hypot(p[1], p[2]) > 14]
    m.court["days"], m.court["rays"] = [[22.6, -32.2, 8, 0.9]], [[22.0, -32.8, 4.2, 8.5]]
    return m


MAPS = [isle_1]


def main():
    from court_castle import CASTLE
    from court_places import PLACES
    for build in MAPS + PLACES + CASTLE:
        if len(sys.argv) < 2 or build.__name__ in sys.argv[1:]:
            build().save()


if __name__ == "__main__":
    main()
