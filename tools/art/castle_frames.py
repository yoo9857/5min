"""3장 성의 무리: art/sprites/raw/castle/*.png (gen_castle.py 가 그린 초록 바탕 원화) → art/sprites/castle/<종>/ (moves.png · <종>.json · frame_00.png)
사용: python tools/art/castle_frames.py [종 ...] → python tools/art/pack_sheets.py art/sprites/castle/<종> → godot --headless --path . --import

- 칸 번호: 옆 걷기 · 앞 걷기 · 뒤 걷기 · (치켜들기, 내려치기) × 옆 · 앞 · 뒤 · 서 있는 모습 (있으면)
- 칸을 네모로 자르지 않고 이어진 덩어리째 담는다 (옆 칸으로 넘어간 창끝도 제 몸에 붙는다)
- 발 높이는 그 줄의 가운데 값에 (뛰는 컷은 뜨고, 바닥을 찍은 무기는 발보다 내려간다 = foot), 좌우는 윗몸의 가운데에 맞춘다. content = 서 있는 키 (게임의 visual_height 가 이 높이다)
- 원화의 테두리는 숲 · 설원 마물보다 두 배 굵고 거의 검다 → thin(px)만큼 바깥을 깎고, 먹빛을 짙은 갈색으로 올리고, 색을 조금 살려 같은 급의 기존 마물과 맞춘다
- 기사단장은 중갑 기사의 원화를 크게 굽고 천만 진홍으로 바꾼다
"""
import json, sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
RAW, OUT = ROOT / "art/sprites/raw/castle", ROOT / "art/sprites/castle"
FOOT = 8  # monster.gd 가 그림 바닥에서 이만큼 위를 발로 본다
# tall = 서 있는 앞모습의 키(px), stand = 게임 키에 대한 몸의 비율(1보다 크면 더 크게 보인다)
FOES = {
    "skeleton": {"tall": 132, "stand": 1.12, "thin": 2.0, "sat": 1.12, "lift": 0.92}, "hound": {"tall": 118, "stand": 0.86, "thin": 1.4, "sat": 1.12, "lift": 0.97}, "helm": {"tall": 124, "stand": 1.22, "air": True, "thin": 0.5, "sat": 1.14, "lift": 0.94},
    "gargoyle": {"tall": 136, "stand": 1.42, "air": True, "thin": 0.4, "sat": 1.25, "lift": 0.90}, "bulwark": {"tall": 196, "stand": 1.0, "thin": 1.7, "sat": 1.0, "lift": 0.95}, 
    "candle": {"tall": 146, "stand": 1.08, "thin": 0.0, "sat": 1.06, "lift": 0.94}, "topiary": {"tall": 150, "stand": 1.08, "thin": 1.0, "sat": 1.0, "lift": 0.86, "leaf": True}, "mimic": {"tall": 122, "stand": 0.78, "thin": 0.4, "sat": 1.06, "lift": 0.94},
    "rogue": {"tall": 140, "stand": 1.04, "thin": 1.3, "sat": 1.06, "lift": 0.94}, "tome": {"tall": 124, "stand": 1.0, "air": True, "thin": 0.0, "sat": 1.06, "lift": 0.94},
    "rider": {"tall": 208, "stand": 1.0, "bone": True, "thin": 0.4, "sat": 1.04, "lift": 0.95}, "jailer": {"tall": 208, "stand": 1.0, "thin": 1.8, "sat": 1.06, "lift": 0.90},
}


def cut(path, cols, rows, leaf=False):
    """초록을 걷어 내고 [줄][칸] = (그림, 원화 속 왼쪽 위 자리). leaf = 잎이 있는 마물: 바탕의 형광 초록만 걷고 잎의 초록은 둔다"""
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    other = np.maximum(a[..., 0], a[..., 2])
    alpha = np.clip(1.0 - (a[..., 1] - other - 22.0) / 96.0, 0.0, 1.0)
    rgb = a.copy()
    if leaf:
        alpha = np.clip(1.0 - (a[..., 1] - other - 112.0) / 80.0, 0.0, 1.0)
    rgb[..., 1] = np.where(alpha < 0.98, np.minimum(a[..., 1], other * 1.1), a[..., 1]) if leaf else np.where(alpha < 0.98, np.minimum(a[..., 1], other * 0.94), np.minimum(a[..., 1], other + 26))
    if not leaf:
        # 몸 안쪽은 비치지 않는다: 청록 눈빛은 그대로 두고, 섞여 든 초록만 뺀다
        over = a[..., 1] - other
        inner = ndimage.distance_transform_edt(over < 150.0) > 4.0
        teal = a[..., 2] * 1.3 >= a[..., 1]
        rgb[..., 1] = np.where(inner, np.where(teal | (over < 24.0), a[..., 1], other * 1.06), rgb[..., 1])
        alpha = np.where(inner, 1.0, alpha)
    alpha[alpha < 0.06] = 0.0
    lab, n = ndimage.label(alpha > 0.25)
    grow = ndimage.grey_dilation(lab, size=(5, 5))
    h, w = alpha.shape
    owner = np.zeros(n + 1, int) - 1
    area = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    mid = ndimage.center_of_mass(np.ones_like(lab), lab, range(1, n + 1))
    for k in range(n):
        if area[k] >= 24:
            owner[k + 1] = min(rows - 1, int(mid[k][0] / h * rows)) * cols + min(cols - 1, int(mid[k][1] / w * cols))
    cells = [[None] * cols for _ in range(rows)]
    for c in range(cols * rows):
        mine = np.isin(grow, np.flatnonzero(owner == c)) & (grow > 0)
        ys, xs = np.where(mine & (alpha > 0.06))
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        part = np.dstack([rgb[y0:y1, x0:x1], (alpha * mine)[y0:y1, x0:x1] * 255.0])
        cells[c // cols][c % cols] = (part, x0 - (c % cols) * w / cols, y0 - (c // cols) * h / rows)
    return cells


def finish(part, x, y, thin, sat, lift):
    """테두리를 깎고 먹빛을 짙은 갈색으로, 가운데 톤을 밝고 진하게"""
    a = np.pad(part[..., 3] / 255.0, 2)
    deep = ndimage.distance_transform_edt(a > 0.5)[2:-2, 2:-2]
    alpha = np.minimum(part[..., 3] / 255.0, np.clip(deep - thin + 0.5, 0.0, 1.0)) if thin > 0 else part[..., 3] / 255.0
    rgb = np.clip(part[..., :3] / 255.0, 0, 1)
    ink = np.clip(1.0 - rgb.max(2) / 0.34, 0.0, 1.0)[..., None]
    rgb = rgb ** lift
    grey = rgb.mean(2, keepdims=True)
    rgb = np.clip(grey + (rgb - grey) * sat, 0, 1)
    rgb = rgb + ink * np.array([0.125, 0.085, 0.062])
    ys, xs = np.where(alpha > 0.06)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    out = np.dstack([np.clip(rgb, 0, 1), alpha]) * 255.0
    return out[y0:y1, x0:x1], x + x0, y + y0


def sized(part, k):
    """곱해 둔 알파로 줄이고 늘린다 (가장자리에 바탕색이 배지 않게)"""
    a = part[..., 3:] / 255.0
    pre = np.dstack([part[..., :3] * a, part[..., 3:]])
    size = (max(1, round(part.shape[1] * k)), max(1, round(part.shape[0] * k)))
    ch = [np.asarray(Image.fromarray(pre[..., i].astype(np.float32), "F").resize(size, Image.LANCZOS)) for i in range(4)]
    al = np.clip(ch[3], 0, 255)
    rgb = np.dstack(ch[:3]) / np.maximum(al[..., None] / 255.0, 1e-3)
    im = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), al]).astype(np.uint8), "RGBA")
    if k > 1.05:
        soft = im.filter(ImageFilter.UnsharpMask(radius=1.6 * k / 1.5, percent=90, threshold=2))
        soft.putalpha(im.getchannel("A"))
        im = soft
    return im


def torso(im):
    """좌우를 맞출 자리: 윗몸(위에서 30~70%)의 무게 중심"""
    a = np.asarray(im)[..., 3].astype(float)
    h = a.shape[0]
    band = a[int(h * 0.3):int(h * 0.72)].sum(0)
    return float((band * np.arange(len(band))).sum() / max(1.0, band.sum()))


def write(name, frames, anims, content):
    """frames = [(그림, 가운데 x, 발에서 아래 끝까지의 거리)]"""
    half = max(max(cx, im.width - cx) for im, cx, _ in frames) + 6
    up = max(im.height - low for im, _, low in frames) + 6
    down = max(low for _, _, low in frames)
    foot = max(FOOT, int(np.ceil(down)) + 2)
    w, h = int(np.ceil(half * 2 / 8) * 8), int(np.ceil((up + foot) / 8) * 8)
    columns = 6
    sheet = Image.new("RGBA", (w * columns, h * ((len(frames) + columns - 1) // columns)))
    for k, (im, cx, low) in enumerate(frames):
        y = h - foot - im.height + round(low)
        cellim = Image.new("RGBA", (w, h))
        cellim.alpha_composite(im, (round(w / 2 - cx), max(0, y)))
        sheet.paste(cellim, ((k % columns) * w, (k // columns) * h))
    folder = OUT / name
    folder.mkdir(parents=True, exist_ok=True)
    sheet.save(folder / "moves.png")
    meta = {"anims": anims, "atlas": {"cell": [w, h], "cells": {str(i): i for i in range(len(frames))}, "columns": columns, "file": "moves.png"},
            "frame_count": len(frames), "frame_h": h, "frame_w": w, "name": name, "pad": [0, max(0, h - round(content) - FOOT)], "pivot": "bottom_center", **({"foot": foot} if foot != FOOT else {})}
    (folder / f"{name}.json").write_text(json.dumps(meta, indent="\t") + "\n", encoding="utf-8", newline="\n")
    im = frames[anims["idle"]["frames"][0]][0]
    side = max(im.size) + 8
    face = Image.new("RGBA", (side, side))
    face.alpha_composite(im, ((side - im.width) // 2, side - 4 - im.height))
    face.save(folder / "frame_00.png")
    print(f"{name}: {len(frames)}컷, 칸 {w}x{h}, 키 {round(content)}")


def moves(walk, load, blow, idle):
    """방향(옆 · 앞 · 뒤)마다 걷기 · 치켜들기 · 치기 · 서기의 칸 번호"""
    out = {}
    for k, way in enumerate(("side", "down", "up")):
        out["walk_" + way] = {"fps": 10, "frames": walk[k], "loop": True}
        out["load_" + way] = {"fps": 10, "frames": load[k], "loop": False}
        out["attack_" + way] = {"fps": 10, "frames": blow[k], "hit": 0, "loop": False}
        out["idle_" + way] = {"fps": 8, "frames": [idle[k]], "loop": True}
    out["attack"], out["idle"] = dict(out["attack_down"]), dict(out["idle_down"])
    return dict(sorted(out.items()))


def lined(row, k, air):
    """한 줄의 컷들을 줄이고 발 높이를 맞춘다"""
    base = float(np.median([y + part.shape[0] for part, _, y in row]))
    out = []
    for part, _, y in row:
        im = sized(part, k)
        low = (y + part.shape[0] - base) * k
        out.append((im, torso(im), low if air or abs(low) > 3 else 0.0))
    return out


def foe(name):
    d = FOES[name]
    cells = cut(RAW / f"{name}.png", 6, 4, d.get("leaf", False))
    if d.get("bone"):
        # 원화에 초록으로 물들어 그려진 다리를 뼈 빛으로
        for part, _, _ in (c for row in cells for c in row):
            r, g, b = part[..., 0], part[..., 1], part[..., 2]
            sick = (g > r * 1.03) & (g > b * 1.2)
            part[..., 0], part[..., 2] = np.where(sick, g * 1.12, r), np.where(sick, g * 0.72, b)
    cells = [[finish(p, x, y, d["thin"], d["sat"], d["lift"]) for p, x, y in row] for row in cells]
    k = d["tall"] / cells[1][0][0].shape[0]
    air = d.get("air", False)
    frames = [f for row in cells[:3] for f in lined(row, k, air)] + lined(cells[3], k, air)
    anims = moves([list(range(s, s + 6)) for s in (0, 6, 12)], [[18], [20], [22]], [[19, 19, 0], [21, 21, 6], [23, 23, 12]], [0, 6, 12])
    write(name, frames, anims, d["tall"] / d["stand"])


def knight():
    """문지기: 시트마다 그린 크기가 달라 투구 뿔 너비로 맞춘다"""
    front, side = cut(RAW / "knight_front.png", 4, 2), cut(RAW / "knight_side.png", 3, 2)
    strike, pose = cut(RAW / "knight_strike.png", 3, 3), cut(RAW / "knight.png", 3, 1)
    look = lambda cells, thin: [[finish(p, x, y, thin, 1.04, 0.90) for p, x, y in row] for row in cells]
    front, side, strike, pose = look(front, 0.3), look(side, 0.4), look(strike, 0.0), look(pose, 0.4)
    k = 0.76
    frames = [f for row in side for f in lined(row, k * 0.87, False)]
    frames += [f for row in front for f in lined(row, k, False)] + [f for row in strike for f in lined(row, k * 1.32, False)] + lined([pose[0][1], pose[0][0], pose[0][2]], k * 0.72, False)
    anims = moves([list(range(6)), list(range(6, 10)), list(range(10, 14))], [[14], [17], [20]], [[15, 15, 16], [18, 18, 19], [21, 21, 22]], [23, 24, 25])
    write("knight", frames, anims, 318)


# 보스 둘: 시트마다 그린 크기가 달라 설계 그림(서 있는 앞 · 옆 · 뒤)의 키에 맞춘다. strike = 치는 시트의 배율 (웅크려서 키로 못 맞춘다), thins = 시트마다 테두리를 깎는 폭
BOSSES = {"captain": {"sat": 1.04, "lift": 0.93, "tall": 300, "stand": 1.0, "strike": 2.0, "thins": (1.6, 0.8, 0.8, 0.3)}, "bishop": {"sat": 1.04, "lift": 0.93, "tall": 306, "stand": 1.0, "strike": 2.09, "thins": (1.6, 0.8, 0.8, 0.3)}}


def boss(name):
    d = BOSSES[name]
    look = lambda part, cols, rows, thin: [[finish(p, x, y, thin, d["sat"], d["lift"]) for p, x, y in row] for row in cut(RAW / f"{name}{part}.png", cols, rows)]
    pose, side, front, strike = (look(part, *grid, thin) for (part, *grid), thin in zip((("", 3, 1), ("_side", 3, 2), ("_front", 4, 2), ("_strike", 3, 3)), d["thins"]))
    pose = pose[0]
    k = d["tall"] / pose[0][0].shape[0]
    tall = lambda row: float(np.median([part.shape[0] for part, _, _ in row]))
    ks, kf, kb = (k * pose[i][0].shape[0] / tall(row) * d.get(key, 1.0) for i, row, key in ((1, side[0] + side[1], "side"), (0, front[0], "front"), (2, front[1], "back")))
    frames = [f for row in side for f in lined(row, ks, False)] + lined(front[0], kf, False) + lined(front[1], kb, False)
    frames += [f for row in strike for f in lined(row, k * d["strike"], False)] + lined([pose[1], pose[0], pose[2]], k, False)
    print(f"{name}: 배율 옆 {ks / k:.2f} · 앞 {kf / k:.2f} · 뒤 {kb / k:.2f}")
    anims = moves([list(range(6)), list(range(6, 10)), list(range(10, 14))], [[14], [17], [20]], [[15, 15, 16], [18, 18, 19], [21, 21, 22]], [23, 24, 25])
    write(name, frames, anims, d["tall"] / d["stand"])


# 전투 위쪽 줄 · 보스 메달의 얼굴: 앞모습에서 머리의 가운데(너비 · 키의 비율)와 한 변(키의 비율)
FACES = {"skeleton": (0.47, 0.27, 0.60), "hound": (0.50, 0.47, 0.66), "helm": (0.50, 0.42, 0.84), "gargoyle": (0.50, 0.44, 0.62), "bulwark": (0.50, 0.20, 0.44), "candle": (0.52, 0.36, 0.50), "topiary": (0.5, 0.3, 0.55), "mimic": (0.5, 0.5, 1.0), "rogue": (0.5, 0.28, 0.56), "tome": (0.5, 0.45, 0.9), "rider": (0.5, 0.32, 0.52), "jailer": (0.5, 0.25, 0.5), "bishop": (0.5, 0.25, 0.5), "captain": (0.5, 0.25, 0.44), "knight": (0.525, 0.30, 0.45)}


def face(name):
    """머리를 네모로 따고 아래쪽은 메달의 둥근 테를 따라 자른다 → art/ui/battle/foe_castle/<종>.png"""
    if name == "knight":
        part, x, y = finish(*cut(RAW / "knight.png", 3, 1)[0][0], 0.6, 1.04, 0.90)
    elif name in BOSSES:
        part, x, y = finish(*cut(RAW / f"{name}.png", 3, 1)[0][0], BOSSES[name]["thins"][0], BOSSES[name]["sat"], BOSSES[name]["lift"])
    else:
        part, x, y = finish(*cut(RAW / f"{name}.png", 6, 4, FOES[name].get("leaf", False))[1][0], FOES[name]["thin"], FOES[name]["sat"], FOES[name]["lift"])
    cx, cy, side = FACES[name]
    h, w = part.shape[:2]
    half = side * h / 2
    pad = int(half) + 2
    big = np.pad(part, ((pad, pad), (pad, pad), (0, 0)))
    y0, x0 = int(cy * h + pad - half), int(cx * w + pad - half)
    im = sized(big[y0:y0 + int(half * 2), x0:x0 + int(half * 2)], 184 / int(half * 2))
    yy, xx = np.mgrid[0:im.height, 0:im.width] - (im.width - 1) / 2
    round_edge = np.clip(im.width / 2 - 1 - np.hypot(xx, np.maximum(yy, 0)), 0, 1)
    a = np.asarray(im).copy()
    a[..., 3] = (a[..., 3] * round_edge).astype(np.uint8)
    out = Image.new("RGBA", (192, 192))
    out.alpha_composite(Image.fromarray(a, "RGBA"), (4, 4))
    folder = ROOT / "art/ui/battle/foe_castle"
    folder.mkdir(parents=True, exist_ok=True)
    out.save(folder / f"{name}.png")


if __name__ == "__main__":
    for want in sys.argv[1:] or FACES:
        face(want)
    for want in sys.argv[1:] or [*FOES, *BOSSES, "knight"]:
        knight() if want == "knight" else boss(want) if want in BOSSES else foe(want)
