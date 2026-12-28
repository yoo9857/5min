"""시공의 틈의 그림 (game/battle/night_rift.gd). 원화 지시문과 원화는 art/fx/rift_raw/ (게임에는 안 들어간다).

    python tools/art/gen_rift.py draw castle       # 원화 하나를 그린다 (사용자의 구독 한도를 쓴다, 있으면 다시 그리지 않는다. --again = 다시)
    python tools/art/gen_rift.py bake              # 원화 → 게임용 파일

  art/fx/rift_worlds.png   틈 너머의 시대 여섯 (가로 한 줄, 칸 순서 = data/source/endless_rifts.csv 의 view)
  art/fx/rift_scar.png     갈라진 땅: 바위와 어두운 골 (골의 빛은 rift_veins.png 로 셰이더가 흘린다)
  art/fx/rift_veins.png    갈라진 골을 흐르는 빛의 길. 색이 아니라 값이다: R = 골까지의 거리, G = 구멍에서 골을 따라 온 거리, B = 골의 깊이
  art/fx/rift_stones.png   땅에서 들린 바위 여덟 (4 × 2 칸). 갈라진 땅(rift_scar.png)의 바위와 같은 빛깔로 맞춘다
  art/fx/rift_grounds.png  틈에서 번져 나오는 그 시대의 땅 여섯 (3 × 2 칸, 다른 장의 바닥 그림을 물들였다. 알파 = 땅이 바뀌는 차례)
  art/fx/rift_cracks.png   허공의 유리에 간 금 (rift_crack.gdshader). 색이 아니라 값이다: R = 조각이 갈라져 나오는 때, G = 가장 가까운 금이 닿는 때, B = 조각의 번호, A = 금까지의 거리. rift_cracks.json = 조각마다의 자리와 윤곽
바꾸면 godot --headless --path . --import.
"""
import json
import math
import pathlib
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import ConvexHull

import gen_terrain

ROOT = pathlib.Path(__file__).resolve().parents[2]
RAW = ROOT / "art/fx/rift_raw"
PLAN = json.loads((RAW / "prompts.json").read_text(encoding="utf-8"))


FX = ROOT / "art/fx"
VIEW = (384, 576)
PAD = 4
PANE = (640, 960)
SCAR = 768
STONE = 160
# 원화의 열두 칸에서 쓰는 것: 풀 · 톱니바퀴 · 시계 없이 바위만
ROCKS = (1, 2, 7, 4, 8, 9, 10, 11)


def draw(name, again):
    out = RAW / f"{name}.png"
    if out.exists() and not again:
        print("이미 있다:", out.relative_to(ROOT))
        return 0
    if name in PLAN["views"]:
        spec = PLAN["views"][name]
        ask = ["--kind", "key", "--style", "world", "--aspect", "portrait", "--ref", str(ROOT / spec["ref"])]
        text = PLAN["view"] + spec["prompt"]
    else:
        spec = PLAN["pieces"][name]
        ask = ["--kind", spec["kind"], "--aspect", spec["aspect"], "--ref", str(ROOT / spec["ref"])]
        text = spec["prompt"]
    return subprocess.run([sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), text] + ask, cwd=ROOT).returncode


def views():
    """칸 순서는 prompts.json 의 views 차례. 칸 가장자리는 서로 스미지 않게 PAD 만큼 자기 그림을 늘려 두른다"""
    sheet = Image.new("RGB", (VIEW[0] * len(PLAN["views"]), VIEW[1]))
    for i, name in enumerate(PLAN["views"]):
        art = Image.open(RAW / f"{name}.png").convert("RGB")
        high = min(art.height, round(art.width * VIEW[1] / VIEW[0]))
        wide = round(high * VIEW[0] / VIEW[1])
        left, top = (art.width - wide) // 2, (art.height - high) // 2
        inner = art.crop((left, top, left + wide, top + high)).resize((VIEW[0] - PAD * 2, VIEW[1] - PAD * 2), Image.LANCZOS)
        cell = inner.resize(VIEW)
        cell.paste(inner, (PAD, PAD))
        sheet.paste(cell, (i * VIEW[0], 0))
    sheet.save(FX / "rift_worlds.png", optimize=True)
    print("rift_worlds", sheet.size)


def scar():
    art = gen_terrain.lift(RAW / "scar.png").convert("RGBA")
    art = art.crop(art.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox())
    side = max(art.size)
    room = Image.new("RGBA", (side, side))
    room.paste(art, ((side - art.width) // 2, (side - art.height) // 2))
    # 한낮의 황토빛을 밤 전장의 탄 흙으로: 흰 금만 그대로 두고 어둡고 덜 붉게
    a = np.asarray(room, np.float32).copy()
    white = np.clip((a[..., :3].min(-1) - 150) / 60, 0, 1)[..., None]
    # 흰 선은 색이 없고, 햇빛 받은 바위는 밝아도 붉다
    chalk = np.clip((a[..., :3].min(-1) - 85) / 40, 0, 1) * np.clip((62 - (a[..., :3].max(-1) - a[..., :3].min(-1))) / 24, 0, 1) * (a[..., 3] > 60)
    gray = a[..., :3] @ np.array([0.33, 0.5, 0.17], np.float32)
    earth = (a[..., :3] * 0.5 + gray[..., None] * 0.5) * np.array([0.74, 0.68, 0.70], np.float32)
    a[..., :3] = earth * (1 - white) + a[..., :3] * white
    room = np.asarray(Image.fromarray(a.clip(0, 255).astype(np.uint8)).resize((SCAR, SCAR), Image.LANCZOS)).astype(np.float32).copy()
    veins(room, np.asarray(Image.fromarray((chalk * 255).astype(np.uint8)).resize((SCAR, SCAR), Image.LANCZOS)) > 90)
    Image.fromarray(room.clip(0, 255).astype(np.uint8)).save(FX / "rift_scar.png", optimize=True)
    print("rift_scar", SCAR)


def veins(room, chalk):
    """원화의 흰 테두리 선을 어두운 골로 바꾸고, 그 속을 흐를 빛의 길을 따로 굽는다 (rift_veins.png, 값이 든 그림): R = 골의 한가운데까지의 거리, G = 구멍에서 골을 따라 온 거리, B = 골의 깊이(굵기). 색으로 칠한 선은 네온 테두리로 보였다"""
    n = SCAR
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / (n - 1) * 2 - 1
    r = np.hypot(x, y)
    line = ndimage.binary_closing(chalk, iterations=2)
    names, many = ndimage.label(line, np.ones((3, 3)))
    size = ndimage.sum_labels(line, names, np.arange(many + 1))
    line = size[names] > 60
    # 골을 따라 구멍에서부터 번져 가며 걸음을 센다. 떨어진 토막은 구멍에서의 거리로 대신한다
    walk = np.full((n, n), np.inf, np.float32)
    front = line & (r < 0.40)
    walk[front] = r[front] * n * 0.5
    seen, step = front.copy(), 0
    while front.any() and step < 900:
        step += 1
        front = ndimage.binary_dilation(front, np.ones((3, 3))) & line & ~seen
        walk[front] = 0.30 * n * 0.5 + step
        seen |= front
    lost = line & ~seen
    walk[lost] = r[lost] * n * 0.5 * 1.15
    # 굵기: 구멍 가까이는 넓고 끝으로 갈수록 가늘며, 마디마다 다르다
    rng = np.random.default_rng(21)
    cloud = ndimage.gaussian_filter(rng.standard_normal((n, n)), 9, mode="wrap")
    cloud /= np.abs(cloud).max()
    deep = np.clip(1.10 - r * 1.05 + 0.75 * cloud, 0.06, 1.0)
    spine = ndimage.distance_transform_edt(line)
    middle = line & (spine >= ndimage.maximum_filter(spine, 3) - 0.01)
    far, (iy, ix) = ndimage.distance_transform_edt(~middle, return_indices=True)
    far = ndimage.gaussian_filter(far, 0.8)
    out = np.dstack([np.clip(far / 48, 0, 1), np.clip(walk[iy, ix] / n, 0, 1), deep[iy, ix]])
    Image.fromarray((out * 255).round().astype(np.uint8)).save(FX / "rift_veins.png", optimize=True)
    # 흰 선을 지운다: 둘레의 흙빛으로 메우고, 골의 한가운데로 갈수록 어둡게 판다
    wide = ndimage.binary_dilation(line, iterations=2)
    solid = (~wide & (room[..., 3] > 120)).astype(np.float32)
    weight = ndimage.gaussian_filter(solid, 4) + 1e-4
    for c in range(3):
        soil = ndimage.gaussian_filter(room[..., c] * solid, 4) / weight
        room[..., c] = np.where(wide, soil, room[..., c])
    dig = np.exp(-(far / (2.0 + 4.0 * deep[iy, ix])) ** 2) * (room[..., 3] > 60)
    room[..., :3] *= (1 - 0.90 * dig)[..., None]
    # 끝에 남은 흰 실금도 가는 골로
    room[..., :3] *= np.where(chalk & ~wide, 0.22, 1.0)[..., None]


def stones():
    """들린 바위. 밝기 · 색의 평균과 폭을 갈라진 땅의 바위와 같게 한다: 원화의 금빛 그대로면 전장에서 혼자 튄다"""
    cells = gen_terrain.slice_cells(RAW / "stones.png", [4, 3])
    land = np.asarray(Image.open(FX / "rift_scar.png").convert("RGBA"), np.float32)
    rock = land[(land[..., 3] > 240) & (land[..., :3].mean(2) > 45)][:, :3]
    sheet = Image.new("RGBA", (STONE * 4, STONE * 2))
    for i, pick in enumerate(ROCKS):
        cell = cells[pick]
        k = (STONE - 6) / max(cell.size)
        small = np.asarray(cell.resize((max(1, round(cell.width * k)), max(1, round(cell.height * k))), Image.LANCZOS), np.float32)
        solid = (small[..., 3] > 200) & (small[..., :3].mean(2) > 45)
        own = small[solid][:, :3]
        rgb = (small[..., :3] - own.mean(0)) / own.std(0) * rock.std(0) + rock.mean(0)
        # 먹선은 검게 남긴다
        ink = np.clip((small[..., :3].mean(2) - 14) / 34, 0, 1)[..., None]
        rgb = rgb * ink + small[..., :3] * (1 - ink)
        done = Image.fromarray(np.dstack([rgb, small[..., 3]]).clip(0, 255).astype(np.uint8), "RGBA")
        sheet.paste(done, (i % 4 * STONE + (STONE - done.width) // 2, i // 4 * STONE + (STONE - done.height) // 2))
    sheet.save(FX / "rift_stones.png", optimize=True)
    print("rift_stones", sheet.size, "땅의 바위", rock.mean(0).round(), rock.std(0).round())


GROUND = 640
# 시대마다의 땅: 다른 장에서 그린 바닥 그림, 밝기 · 채도, 물들일 색과 몫, 골(어두운 틈)에서 새는 빛
GROUNDS = [
    ("isle/ashen", 1.30, 0.35, (196, 226, 250), 0.55, None),
    ("grave/moss", 1.55, 0.55, (120, 104, 176), 0.45, None),
    ("sluice/rock", 1.35, 0.35, (92, 54, 44), 0.55, (255, 128, 40)),
    ("forest/lush", 1.12, 0.85, (70, 190, 120), 0.18, None),
    ("cathedral/court", 0.82, 0.90, (232, 186, 96), 0.35, None),
    ("sluice/slab", 0.80, 0.30, (104, 92, 104), 0.40, (150, 14, 26)),
]


# 땅의 평균 밝기(선형). 전장의 밤빛 아래 놓이므로 시대마다 같게 하고, 눈과 대리석만 조금 밝다
LIGHT = {"isle/ashen": 0.33, "cathedral/court": 0.25, "forest/lush": 0.19, "sluice/slab": 0.17}
# 남기는 채도
CALM = 0.72


def settle(art, light):
    """그 시대의 땅을 전장의 밤에 앉힌다: 색을 누르고 평균 밝기를 맞춘다. 원화의 밝기 그대로면 오려 붙인 것처럼 뜬다"""
    line = np.clip(art, 0, 1) ** 2.2
    grey = (line @ np.array([0.21, 0.72, 0.07]))[..., None]
    line = grey + (line - grey) * CALM
    line *= light / max(1e-4, float(grey.mean()))
    # 튀는 밝은 점은 눌러 담는다
    line = line / (1 + np.maximum(line - light * 2.2, 0) / (light * 2.2))
    return np.clip(line, 0, 1) ** (1 / 2.2)


def grounds():
    """틈에서 번져 나오는 그 시대의 땅 여섯 칸 (3 × 2). 알파 = 땅이 바뀌는 차례 (낮을수록 먼저): 가운데에서 바깥으로, 골을 따라 먼저 스민다"""
    n = GROUND
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / (n - 1) * 2 - 1
    r = np.hypot(x, y)
    turn = np.arctan2(y, x)
    sheet = Image.new("RGBA", (n * 3, n * 2))
    for i, (name, bright, rich, dye, share, vein) in enumerate(GROUNDS):
        rng = np.random.default_rng(40 + i)
        tile = Image.open(ROOT / f"art/terrain/{name}.png").convert("RGB")
        wide = Image.new("RGB", (2048, 2048))
        for k in range(4):
            wide.paste(tile, (k % 2 * 1024, k // 2 * 1024))
        art = np.asarray(wide.crop((200, 260, 200 + 1500, 260 + 1500)).resize((n, n), Image.LANCZOS)).astype(np.float32) / 255
        light = art.mean(2)
        rank = (light - np.percentile(light, 2)) / max(1e-3, np.percentile(light, 98) - np.percentile(light, 2))
        rank = np.clip(rank, 0, 1)
        grey = light[..., None]
        out = (grey + (art - grey) * rich) * bright
        out = out * (1 - share) + share * grey / max(0.05, light.mean()) * np.array(dye) / 255 * 0.8
        if vein:
            deep = np.clip((0.30 - ndimage.gaussian_filter(rank, 1.0)) / 0.30, 0, 1) ** 1.6
            out = out * (1 - deep[..., None] * 0.6) + deep[..., None] * np.array(vein) / 255 * 1.15
        out = settle(out, LIGHT.get(name, 0.15))
        cloud = sum(ndimage.gaussian_filter(rng.standard_normal((n, n)), s, mode="wrap") * s * w for s, w in ((46, 1.0), (18, 0.55), (7, 0.3)))
        cloud /= np.abs(cloud).max()
        spokes = sum(np.sin(turn * k + rng.uniform(0, 6.3)) / k for k in (3, 5, 8, 13)) * 0.10
        when = r * 1.02 + 0.20 * cloud + spokes * r + 0.10 * (rank - 0.5)
        when = np.where(r > 0.97, 1.2, when)
        cell = np.dstack([np.clip(out, 0, 1), np.clip(when, 0.04, 1.0)])
        sheet.paste(Image.fromarray((cell * 255).round().astype(np.uint8)), (i % 3 * n, i // 3 * n))
    sheet.save(FX / "rift_grounds.png", optimize=True)


CRACK = 1024
# 금 그림의 한 변(칸) · 땅의 높이 · 처음 부딪힌 자리의 높이 (night_rift.gd 의 CRACK_SIZE · CRACK_FOOT · HEART 와 같다)
BOARD = 8.8
FOOT = 0.4
HEART = 7.2 * (0.47 - 0.04)
# 거리 값의 범위 (px): A = (거리 + NEAR) / SPAN
NEAR = 8.0
SPAN = 72.0
# 따로 날아가는 조각의 수 (번호가 한 바이트에 든다)
PANES = 130


def cracks():
    """유리가 깨지는 차례대로 금을 긋는다: 땅에서 하늘로 치솟는 큰 금 → 부딪힌 자리에서 뻗는 살과 가지 → 살 사이를 잇는 금 → 가운데의 잔금"""
    rng = np.random.default_rng(11)
    n = CRACK * 2
    unit = n / BOARD
    # 겹마다 따로 긋는다: 나중에 온 가는 금이 먼저 온 굵은 금을 끊지 않게 (0 = 큰 금 … 4 = 잔금)
    soils = [Image.new("I", (n, n), 0) for _ in range(5)]
    pens = [ImageDraw.Draw(soil) for soil in soils]
    facts = [(0.0, 0.0)]

    def px(q):
        return (n / 2 + q[0] * unit, n - (q[1] + FOOT) * unit)

    def stroke(layer, path, times, widths):
        for a, b, ta, tb, wa, wb in zip(path, path[1:], times, times[1:], widths, widths[1:]):
            steps = max(1, int(math.dist(a, b) * unit / 7))
            for k in range(steps):
                u, v = k / steps, (k + 1) / steps
                facts.append((ta + (tb - ta) * v, wa + (wb - wa) * v))
                pens[layer].line([px([a[i] + (b[i] - a[i]) * u for i in (0, 1)]), px([a[i] + (b[i] - a[i]) * v for i in (0, 1)])], fill=len(facts) - 1, width=2)

    def reach(turn):
        up = math.sin(turn)
        return 1 / math.hypot(math.cos(turn) / 3.0, up / (4.3 if up > 0 else 3.0))

    # 큰 금: 벼락처럼. 큰 꺾임 사이를 다시 작은 꺾임으로 쪼개고, 마디마다 굵기가 다르고, 가지가 다시 가지를 친다
    knees, y, side = [(0.12, 0.0)], 0.0, 1
    while y < 7.9:
        y = min(7.9, y + rng.uniform(0.55, 1.15))
        side = -side if rng.random() < 0.8 else side
        knees.append((0.0 if abs(y - HEART) < 0.45 else float(side * rng.uniform(0.12, 0.62)), y))
    knees = sorted(knees + [(0.0, HEART)], key=lambda q: q[1])
    spine = [knees[0]]
    for a, b in zip(knees, knees[1:]):
        parts = max(2, int((b[1] - a[1]) / 0.17))
        for k in range(1, parts + 1):
            u = k / parts
            stray = 0.0 if k == parts else rng.uniform(-0.10, 0.10)
            spine.append((a[0] + (b[0] - a[0]) * u + stray, a[1] + (b[1] - a[1]) * u))
    rise = [0.30 * (q[1] / 7.9) ** 0.8 for q in spine]
    stroke(0, spine, rise, [(4.6 * (1 - 0.88 * abs(q[1] - HEART) / 4.9) + 0.5) * rng.uniform(0.45, 1.15) for q in spine])

    def twig(q, turn, long, when, wide, depth):
        path = [q]
        for _ in range(5):
            turn += rng.uniform(-0.42, 0.42)
            path.append((path[-1][0] + math.cos(turn) * long / 5, path[-1][1] + math.sin(turn) * long / 5))
        stroke(1, path, [when + 0.03 * k for k in range(6)], [wide * (1 - 0.15 * k) for k in range(6)])
        if depth and rng.random() < 0.75:
            twig(path[rng.integers(2, 5)], turn + rng.choice([-1, 1]) * rng.uniform(0.5, 0.9), long * rng.uniform(0.4, 0.65), when + 0.09, wide * 0.6, depth - 1)

    for q, when in list(zip(spine, rise))[2:-1]:
        if abs(q[1] - HEART) < 0.8 or rng.random() > 0.38:
            continue
        side = rng.choice([-1, 1])
        twig(q, math.pi / 2 - side * rng.uniform(0.45, 0.95), rng.uniform(0.6, 1.9), when + 0.02, rng.uniform(1.0, 2.2), 2)

    # 살: 부딪힌 자리에서 바깥으로. 마디마다 조금씩 꺾이고, 바깥에서 둘로 갈라진다
    count = 15
    rays = []
    for i in range(count):
        turn = (i + rng.uniform(-0.30, 0.30)) / count * math.tau + 0.2
        far = reach(turn) * rng.uniform(0.76, 1.08)
        r = rng.uniform(0.02, 0.30)
        path = [(math.cos(turn) * r, HEART + math.sin(turn) * r)]
        while r < far:
            step = rng.uniform(0.22, 0.50) * (0.6 + 0.8 * r)
            r = min(far, r + max(0.16, step))
            turn += rng.uniform(-0.11, 0.11)
            path.append((math.cos(turn) * r, HEART + math.sin(turn) * r))
        spans = [math.dist(q, (0.0, HEART)) for q in path]
        times = [0.32 + 0.62 * (s / reach(turn)) ** 0.85 for s in spans]
        thick = rng.uniform(1.6, 3.4)
        stroke(2, path, times, [thick * max(0.0, 1 - s / far) ** 0.7 * min(1.0, 0.25 + s / 0.9) + 0.4 for s in spans])
        rays.append((path, spans, times, far))
        for k in range(2, len(path) - 1):
            if rng.random() > 0.42:
                continue
            bend = turn + rng.choice([-1, 1]) * rng.uniform(0.35, 0.65)
            long, twig = (far - spans[k]) * rng.uniform(0.35, 0.75), [path[k]]
            for _ in range(3):
                bend += rng.uniform(-0.16, 0.16)
                twig.append((twig[-1][0] + math.cos(bend) * long / 3, twig[-1][1] + math.sin(bend) * long / 3))
            stroke(3, twig, [times[k] + 0.03 + 0.045 * j for j in range(4)], [thick * 0.55, thick * 0.4, 1.0, 0.5])

    def along(ray, r):
        path, spans, _, _ = ray
        k = max(0, min(len(spans) - 2, int(np.searchsorted(spans, r)) - 1))
        u = np.clip((r - spans[k]) / (spans[k + 1] - spans[k]), 0, 1)
        return tuple(float(path[k][i] + (path[k + 1][i] - path[k][i]) * u) for i in (0, 1))

    # 살 사이를 잇는 금: 가운데는 촘촘하고 바깥은 성기다. 이웃과 어긋나게 이어 거미줄처럼 고르지 않다
    for i in range(count):
        a, b = rays[i], rays[(i + 1) % count]
        r = rng.uniform(0.18, 0.30)
        while r < min(a[3], b[3]) * 1.02:
            ends = [along(ray, min(ray[3], r * rng.uniform(0.86, 1.18))) for ray in (a, b)]
            if rng.random() < 0.94 - 0.06 * r:
                mid = tuple((ends[0][k] + ends[1][k]) / 2 + rng.uniform(-0.05, 0.05) * r for k in (0, 1))
                at = 0.36 + 0.62 * (r / 4.0) ** 0.8
                wide = rng.uniform(1.0, 2.3) * (1 - 0.12 * r)
                stroke(3, [ends[0], mid, ends[1]], [at, at + 0.03, at + 0.06], [wide, max(0.5, wide * 0.7), wide])
            r *= rng.uniform(1.38, 1.85)
    # 부딪힌 자리의 잔금
    for _ in range(22):
        turn, r = rng.uniform(0, math.tau), 0.42 * math.sqrt(rng.random())
        q = (math.cos(turn) * r, HEART + math.sin(turn) * r)
        bend, long = rng.uniform(0, math.tau), rng.uniform(0.08, 0.26)
        stroke(4, [q, (q[0] + math.cos(bend) * long, q[1] + math.sin(bend) * long)], [0.31, 0.34], [1.6, 0.6])

    facts = np.array(facts, np.float32)
    away, when = np.full((n, n), 1e6, np.float32), np.ones((n, n), np.float32)
    for soil in soils:
        line = np.asarray(soil)
        far, (iy, ix) = ndimage.distance_transform_edt(line == 0, return_indices=True)
        mine = facts[line[iy, ix]]
        gap = (far / 2 - mine[..., 1]).astype(np.float32)
        take = (away > 0.8) & (gap < away)
        away, when = np.where(take, gap, away), np.where(take, mine[..., 0], when)
    panes, many = ndimage.label(away > 0.4)
    # 마디마다 끊긴 굵기를 고르게: 그냥 두면 금이 구슬을 꿴 것처럼 오톨도톨하다
    away = np.where(away < 40, ndimage.gaussian_filter(np.minimum(away, 60), 2.6), away)
    ids = np.arange(many + 1)
    late = ndimage.maximum(np.where(away < 3, when, 0), panes, ids)
    size = ndimage.sum_labels(np.ones_like(away), panes, ids)
    edge = np.unique(np.concatenate([panes[0], panes[-1], panes[:, 0], panes[:, -1]]))
    late[edge] = 1.0
    late[0] = 1.0
    late = np.clip(late, 0, 0.98)
    late[edge] = 1.0
    own = ndimage.distance_transform_edt(panes == 0, return_distances=False, return_indices=True)
    panes = panes[own[0], own[1]]
    # 따로 날아가는 조각: 큰 것부터 번호를 준다 (0 = 너무 작아 가루가 된 것). 그물은 넉넉하게 두르고 번호로 정확히 오린다 (rift_pane.gdshader)
    size[edge] = 0
    size[0] = 0
    big = [int(k) for k in np.argsort(-size)[:PANES] if size[k] > 300]
    number = np.zeros(many + 1)
    number[big] = (np.arange(len(big)) + 1) / 255
    table = []
    for k in big:
        ys, xs = np.nonzero(panes == k)
        pts = np.stack([xs, ys], 1).astype(np.float32)
        middle = pts.mean(0)
        rim = [pts[i] for i in ConvexHull(pts).vertices]
        while len(rim) > 7:
            loss = [abs(np.cross(rim[i] - rim[i - 1], rim[(i + 1) % len(rim)] - rim[i - 1])) for i in range(len(rim))]
            rim.pop(int(np.argmin(loss)))
        put = lambda q: [round(float((q[0] - n / 2) / unit), 3), round(float((n - q[1]) / unit - FOOT), 3)]
        table.append({"at": put(middle), "rim": [put(middle + (q - middle) * 1.08) for q in rim], "born": round(float(late[k]), 3)})
    (FX / "rift_cracks.json").write_text(json.dumps({"board": BOARD, "foot": FOOT, "panes": table}, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
    out = np.dstack([late[panes], when, number[panes], np.clip((away + NEAR) / SPAN, 1 / 255, 1)])
    out[..., 3] = ndimage.uniform_filter(out[..., 3], 2)
    out = out[::2, ::2]
    Image.fromarray((np.clip(out, 0, 1) * 255).round().astype(np.uint8)).save(FX / "rift_cracks.png", optimize=True)
    print("날아가는 조각", len(big), "금 조각", many, "가장 큰 조각", int(np.sort(size)[-2]), "바깥", len(edge))


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "bake":
        for step in (views, scar, stones, grounds, cracks):
            if len(sys.argv) < 3 or step.__name__ in sys.argv[2:]:
                step()
        return
    if len(sys.argv) > 2 and sys.argv[1] == "draw":
        for name in [a for a in sys.argv[2:] if not a.startswith("--")]:
            if draw(name, "--again" in sys.argv):
                sys.exit(1)
        return
    sys.exit(__doc__)


if __name__ == "__main__":
    main()
