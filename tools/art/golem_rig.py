"""고대 골렘을 큰 원화(raw/forest/golem_hd/*.png)에서 조립한다. 걷기는 자른 돌을 forest_stride.gd 와 같은 걸음으로 잇고, 공격은 원화에 그려진 자세를 쓴다.
사용: python tools/art/golem_rig.py   그 뒤에 godot --headless --path . --import

moves.png = 작은 시트(휴대폰), moves_hd_N.png = 두 배 시트(PC, game/entities/sharp_sheet.gd). 컷 번호와 순서는 같다.
좌표는 원화 단위(256칸, 바닥 y = 235)다. 큰 원화는 raw/forest/golem_boss.png 의 칸을 한 변 1024로 살려 손발의 좌우만 고친 것이다 (만든 글: golem_hd/prompts.json).
  오른팔 = 어깨의 마름모 + 짧은 번개 룬 + 팔뚝의 넓은 갈매기 룬. 왼팔 = 어깨의 번개 룬 하나 + 손목의 가는 띠. 정면에서는 오른팔이 화면 왼쪽, 뒤에서는 화면 오른쪽이다.
  왼쪽으로 걸을 때는 가까운 팔이 왼팔이므로 오른쪽 그림을 뒤집지 않고 왼팔 룬을 그린 원화(이름 끝 L)로 따로 굽는다 (동작 이름 끝 _left, 이미 왼쪽을 본다).
  발은 안쪽이 길고 네모난 돌판, 바깥쪽이 짧고 비스듬한 돌판이다. 정면 · 뒤에서는 뒤집어 반대 발을 만들고, 옆에서는 두 발을 따로 그린다.
"""
import json
import math
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage

from pack_sheets import pack

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "art/sprites/raw/forest/golem_hd"
OUT = ROOT / "art/sprites/golem_boss"
TALL, BODY = 184, 216
FINE = 4
K = TALL / BODY * FINE         # 조립 판의 px / 원화 1 단위
SIDE = 1024                    # 큰 원화 한 칸의 px
H = SIDE / 256.                # 큰 원화의 px / 원화 1 단위
TAU = math.tau
HIP, STEP, RISE, REACH, RADIUS = 139., 27., 23., 38., 26.
EDGE = np.float32([0x25, 0x1b, 0x18]) / 255.
# 다리를 뺀 온전한 몸통: 회전축, 그리고 다리 뒤로 보낼 골반 돌의 자리
COATS = [
    ("body00", 130, 138, [104, 153, 115, 156, 130, 156, 142, 152, 152, 150, 165, 153, 172, 153, 169, 162, 160, 174, 140, 182, 116, 181, 103, 172]),
    ("body06", 128, 141, [104, 146, 127, 161, 150, 147, 164, 131, 173, 136, 173, 153, 160, 174, 128, 182, 94, 171, 102, 158]),
    ("body12", 132, 137, [89, 145, 108, 148, 122, 147, 135, 144, 150, 144, 160, 147, 174, 146, 175, 160, 160, 176, 100, 176, 88, 158])]
PARTS = {
    "plant": ("08", 153, 181, [128, 163, 138, 146, 161, 140, 176, 151, 179, 172, 177, 195, 184, 230, 123, 231, 127, 204]),
    "toe": ("06", 161, 179, [132, 170, 143, 157, 160, 150, 177, 151, 187, 175, 204, 221, 195, 237, 130, 237, 131, 193]),
    "heel": ("14", 153, 179, [132, 152, 152, 139, 166, 140, 181, 153, 188, 192, 188, 227, 121, 226, 125, 187]),
    "sole": ("12", 153, 179, [117, 186, 119, 165, 121, 146, 134, 134, 160, 133, 176, 144, 185, 163, 193, 228, 128, 232]),
    "haunch": ("12", 112, 144, [96, 138, 106, 130, 121, 129, 129, 134, 126, 148, 117, 162, 105, 161, 95, 151]),
    "slab_far": ("02f", 129, 205, [104, 209, 109, 202, 128, 199, 151, 197, 164, 204, 174, 217, 170, 229, 99, 231, 102, 219]),
    "slab_foot": ("02", 129, 205, [104, 209, 109, 202, 128, 199, 151, 197, 164, 204, 174, 217, 170, 229, 99, 231, 102, 219]),
    "cap": ("02", 128, 181, [98, 184, 105, 173, 117, 166, 133, 160, 145, 163, 157, 175, 159, 185, 153, 198, 132, 201, 111, 204, 101, 198]),
}


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0., 1.)
    return t * t * (3. - 2. * t)


def lerp(a, b, t):
    return a + (b - a) * t


def turn(v, a):
    c, s = math.cos(a), math.sin(a)
    return np.float64([c * v[0] - s * v[1], s * v[0] + c * v[1]])


def vec(*v):
    return np.float64(v)


def read(name):
    """색을 맞춰 둔 큰 원화 (미리 곱한 rgba)"""
    img = cv2.imread(str(RAW / f"{name}.png"), cv2.IMREAD_UNCHANGED)[..., [2, 1, 0, 3]].astype(np.float32) / 255.
    img[..., :3] *= img[..., 3:]
    return img


def disc(r):
    n = 2 * round(r * H) + 1
    return cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (n, n))


class Piece:
    """원화에서 잘라 낸 조각. 어두운 줄눈을 따라 돌 단위로 자르므로 이웃 돌의 부스러기가 남지 않는다"""

    def __init__(self, img, pivot, points=(), snap=True, rock=False, under=3.8):
        if not len(points):
            self.tex, self.pivot = img, (vec(*pivot) + 0.5) * H
            return
        poly = np.zeros(img.shape[:2], np.uint8)
        cv2.fillPoly(poly, [np.int32((np.float32(points).reshape(-1, 2) + 0.5) * H)], 1)
        mask = poly.astype(np.float32)
        if snap:
            lum = img[..., :3] @ np.float32([0.299, 0.587, 0.114])
            label, count = ndimage.label((img[..., 3] > 0.9) & (lum > 0.245))
            area = np.bincount(label.ravel(), minlength=count + 1)
            inside = np.bincount(label.ravel(), poly.ravel(), minlength=count + 1) / np.maximum(area, 1)
            keep = np.where(inside > 0.72, 1., np.where(inside < 0.2, 0., 2.))
            keep[0] = 0.
            stones = keep[label]
            stones = np.where(stones == 2., poly, stones).astype(np.uint8)
            others = (label > 0) & (stones == 0) & (area[label] > 40)
            # 외곽선은 더 가까운 돌에 딸려 간다
            mine, theirs = ndimage.distance_transform_edt(stones == 0) / H, ndimage.distance_transform_edt(~others) / H
            line = ~others & ((mine <= 1.1) | ((mine <= 2.3) & (mine <= theirs)) | ((mine <= 3.8) & (theirs > mine + 2.)))
            # 발의 어두운 밑면은 밝은 돌에서 멀어도 발의 것이다
            line |= ~others & (poly > 0) & (mine <= under) & (theirs > mine)
            # 돌 사이의 깊은 틈은 자르는 선 안에서만 메우고, 떼어 낸 돌에 붙어 있던 가는 외곽선은 버린다
            mask = (cv2.morphologyEx(stones, cv2.MORPH_CLOSE, disc(4.)) > 0) & (poly > 0) & ~others
            solid = (cv2.morphologyEx((mask | line).astype(np.uint8), cv2.MORPH_OPEN, disc(2.2)) > 0) | (line & (mine <= 1.1))
            pieces, n = ndimage.label(solid)
            if n > 1:
                size = np.bincount(pieces.ravel())
                size[0] = 0
                solid = size[pieces] > 0.02 * size.max()
            solid = cv2.GaussianBlur(ndimage.binary_fill_holes(solid).astype(np.float32), (0, 0), 2. * H) > 0.5
            # 이웃 외곽선에서 딸려 온 가시를 뗀다
            body = cv2.morphologyEx((solid & (img[..., 3] > 0.5)).astype(np.uint8), cv2.MORPH_OPEN, disc(3.4))
            mask = cv2.dilate(body, disc(0.7)).astype(np.float32)
        mask = cv2.GaussianBlur(mask, (0, 0), 0.7)
        art = img * mask[..., None]
        ys, xs = np.nonzero(art[..., 3] > 0.01)
        x0, y0 = max(0, xs.min() - 2), max(0, ys.min() - 2)
        self.tex = art[y0:ys.max() + 3, x0:xs.max() + 3].copy()
        self.pivot = (vec(*pivot) + 0.5) * H - vec(x0, y0)
        if rock:
            self._quiet()

    def _quiet(self):
        """옆에 있던 룬의 빛이 발과 무릎에 비친 자리를 돌 색으로 돌린다"""
        c = self.tex
        glow = np.clip((np.minimum(c[..., 1], c[..., 2]) - c[..., 0] * 0.93) / 0.08, 0, 1) * (c[..., 3] > 0.05)
        glow = cv2.GaussianBlur(cv2.dilate(glow, np.ones((7, 7))), (0, 0), 1.5)[..., None]
        lum = (c[..., :3] @ np.float32([0.299, 0.587, 0.114]))[..., None]
        self.tex[..., :3] = c[..., :3] * (1 - glow) + np.float32([0.63, 0.48, 0.31]) * (0.35 + 0.8 * lum) * c[..., 3:] * glow

    def lowest(self, tilt, flip):
        """기울인 조각의 가장 낮은 점 (회전축 기준, 원화 단위)"""
        ys, xs = np.nonzero(self.tex[..., 3] > 0.6)
        x = (xs - self.pivot[0]) * (-1. if flip else 1.)
        return float((math.sin(tilt) * x + math.cos(tilt) * (ys - self.pivot[1])).max()) / H


def split(img, pivot, points):
    """몸통에서 골반 돌을 떼어 낸다: (골반을 뺀 몸통, 골반). 둘 다 제 외곽선을 가진다"""
    poly = np.zeros(img.shape[:2], np.uint8)
    cv2.fillPoly(poly, [np.int32((np.float32(points).reshape(-1, 2) + 0.5) * H)], 1)
    lum = img[..., :3] @ np.float32([0.299, 0.587, 0.114])
    label, count = ndimage.label((img[..., 3] > 0.9) & (lum > 0.235))
    share = np.bincount(label.ravel(), poly.ravel(), minlength=count + 1) / np.maximum(np.bincount(label.ravel(), minlength=count + 1), 1)
    share[0] = 0.
    low = ndimage.binary_closing(share[label] > 0.6, iterations=round(1.5 * H)) & (poly > 0)
    high = (label > 0) & ~low & (np.bincount(label.ravel(), minlength=count + 1)[label] > 60) & (poly == 0)
    to_low, to_high = ndimage.distance_transform_edt(~low) / H, ndimage.distance_transform_edt(~high) / H
    pieces = []
    for mask in (~low & ((to_high <= 2.3) | (to_high <= to_low)), ~high & (to_low <= 2.6)):
        mask = cv2.GaussianBlur(ndimage.binary_opening(mask, iterations=round(0.6 * H)).astype(np.float32), (0, 0), 0.8)
        pieces.append(Piece(img * mask[..., None], pivot))
    return pieces


class Board:
    """조립 판 한 장 (원화 단위로 가로 세로 · 원점)"""

    def __init__(self, size=(256, 256), pad=(0., 0.)):
        self.pad = vec(*pad)
        self.art = np.zeros((round(size[1] * K), round(size[0] * K), 4), np.float32)

    def like(self):
        other = Board.__new__(Board)
        other.pad, other.art = self.pad, np.zeros_like(self.art)
        return other

    def over(self, layer):
        self.art = layer + self.art * (1. - layer[..., 3:])

    def limb(self, part, at, angle=0., light=1., flip=False, scale=(1., 1.)):
        c, s = math.cos(angle), math.sin(angle)
        sx, sy = scale[0] * (-1. if flip else 1.) * K / H, scale[1] * K / H
        m = np.float64([[c * sx, -s * sy, 0.], [s * sx, c * sy, 0.]])
        m[:, 2] = (vec(*at) + self.pad + 0.5) * K - m[:, :2] @ part.pivot
        h, w = part.tex.shape[:2]
        corners = np.float64([[0, 0, 1], [w, 0, 1], [0, h, 1], [w, h, 1]]) @ m.T
        lo = np.maximum(np.floor(corners.min(0)).astype(int) - 2, 0)
        hi = np.minimum(np.ceil(corners.max(0)).astype(int) + 3, self.art.shape[1::-1])
        if (hi <= lo).any():
            return
        m[:, 2] -= lo
        layer = cv2.warpAffine(part.tex, m, tuple(int(v) for v in hi - lo), flags=cv2.INTER_LINEAR)
        layer[..., :3] = np.minimum(layer[..., :3] * light, layer[..., 3:])
        box = np.s_[lo[1]:hi[1], lo[0]:hi[0]]
        self.art[box] = layer + self.art[box] * (1. - layer[..., 3:])

    def link(self, surface, origin, swatch, a, b, r, value):
        """조각 사이를 잇는 어두운 돌기둥. 돌 표면의 작은 자리를 늘여 칠한다"""
        a, b = vec(*a), vec(*b)
        h, w = self.art.shape[:2]
        lo = np.floor((np.minimum(a, b) - r + self.pad) * K).astype(int)
        hi = np.ceil((np.maximum(a, b) + r + self.pad) * K).astype(int) + 1
        lo, hi = np.maximum(lo, 0), np.minimum(hi, (w, h))
        x, y = np.meshgrid(np.arange(lo[0], hi[0]) / K - self.pad[0], np.arange(lo[1], hi[1]) / K - self.pad[1])
        d = b - a
        size = float(np.hypot(*d))
        axis = d / max(size, 1e-6)
        t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / max(size * size, 1e-6), 0., 1.)
        away = np.hypot(x - a[0] - d[0] * t, y - a[1] - d[1] * t)
        mid = (a + b) / 2.
        u = (axis[1] * (x - mid[0]) - axis[0] * (y - mid[1])) / r
        v = (axis[0] * (x - mid[0]) + axis[1] * (y - mid[1])) / (r + size / 2.)
        tone = cv2.remap(surface, np.float32((origin[0] + swatch[0] * u + 0.5) * H), np.float32((origin[1] + swatch[1] * v + 0.5) * H), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
        rgb = tone[..., :3] + np.float32([0.47, 0.31, 0.14]) * (1. - tone[..., 3:])
        rgb = rgb * (value * (0.83 - v * 0.14 - u * 0.07))[..., None]
        rim = smooth(r - 2.35, r - 0.38, away)[..., None]
        rgb = np.clip(rgb * (1. - rim) + EDGE * value * rim, 0, 1)
        alpha = np.clip((r - away) * K + 0.5, 0, 1)[..., None]
        box = np.s_[lo[1]:hi[1], lo[0]:hi[0]]
        self.art[box] = np.dstack([rgb * alpha, alpha]).astype(np.float32) + self.art[box] * (1. - alpha.astype(np.float32))

    def shade_under(self, under, weight):
        """이 판을 under 위에 얹는다. 앞의 형태는 뒤에 있는 형태에만 짧은 그림자를 드리운다"""
        a = self.art[..., 3]
        h, w = a.shape
        drop = np.zeros_like(a)
        for share, dx, dy in ((0.52, 0., 3.), (0.25, 3., 3.), (0.23, -2., 5.)):
            drop += share * cv2.warpAffine(a, np.float32([[1, 0, dx * K], [0, 1, dy * K]]), (w, h))
        drop = cv2.GaussianBlur(drop, (0, 0), 0.7 * K)
        back = under.art.copy()
        back[..., :3] *= (1. - weight * np.clip(drop, 0, 1))[..., None]
        self.art = self.art + back * (1. - self.art[..., 3:])


class Golem:
    def __init__(self, left=False):
        self.left = left
        self.src = {n: read(n) for n in ("02", "02f", "06", "08", "12", "14")}
        self.coats, self.pelvis = zip(*[split(read(c + "L" if left and c == "body00" else c), (x, y), p) for c, x, y, p in COATS])
        self.parts = {k: Piece(self.src[c], (x, y), p, snap=k != "sole", rock=True, under=16. if k in ("plant", "toe", "heel") else 3.8) for k, (c, x, y, p) in PARTS.items()}
        self.surface = self.src["08"]
        self.contacts = []

    def link(self, board, a, b, r, value, swatch=(13., 8.)):
        board.link(self.surface, (123., 146.), swatch, a, b, r, value)

    # ── 다리 ─────────────────────────────────────────
    def stone_step(self, board, root, sole, arc, tilt, near, light):
        p = self.parts
        scale = vec(1., 1.) if near else vec(0.9, 0.92)
        foot = p["slab_foot"] if near or "slab_far" not in p else p["slab_far"]
        ankle = sole - vec(0, foot.lowest(tilt, False) * scale[1])
        knee = lerp(root, ankle, 0.66) + vec(4. + arc * (16. if near else 43.), (-2. if near else 7.) * arc)
        bend = math.atan2(*(knee - root)[::-1]) - math.pi / 2
        knuckle = math.atan2(*(ankle - knee)[::-1]) - math.pi / 2
        self.link(board, root, knee, 16., light * 0.71)
        self.link(board, knee, ankle, 14., light * 0.65)
        board.limb(p["haunch"], lerp(root, knee, 0.43), bend, light * 0.91, False, (1.22, 1.12))
        board.limb(p["haunch"], lerp(knee, ankle, 0.63), knuckle, light * 0.77, False, scale * vec(1.15, 1.))
        board.limb(foot, ankle, tilt, light, False, scale)
        board.limb(p["cap"], knee, 0.32 * knuckle + 0.07 * tilt, light, False, scale)

    def leg(self, board, hip, row, phase, sign, anchor, amount, stance=0.):
        p = self.parts
        u = max(0., 2. * phase - 1.)
        arc = math.sin(math.pi * u) * amount
        drive = (0.5 - min(1., phase * 2.) + float(smooth(0., 1., u))) * amount
        rise = RISE * arc
        root = hip + vec(sign * STEP, 0.)
        shadow = 1. if anchor else lerp(0.72, 0.61, amount)
        roll = 0.
        flip = False
        if row == 0:
            root = hip + vec(sign * 10., -3.)
            sole = vec(126. + sign * lerp(STEP, 11., amount) + drive * 2. * REACH, 235. - rise - (0. if anchor else lerp(6., 14., amount)))
            if amount > 0.:
                follow = float(smooth(0.18, 0.72, u))
                sole[0] -= (5. if anchor else lerp(22., 2., follow)) * arc
                sole[1] += (-9. if anchor else 11.) * arc
                if not anchor:
                    shadow += 0.10 * arc
            tilt = (0.47 * math.cos(math.pi * u) + 0.10) * arc
        else:
            depth = drive * (1. if row == 1 else -1.)
            shadow = 0.89 + 0.22 * depth
            sole = vec(128. + sign * (STEP + 3. + 2. * arc), 235. - 11. * amount + depth * 22. - rise * 0.69)
            lifted = row == 1 and amount > 0.5 and phase > 0.75
            if row == 2:
                roll = arc * (1. - float(smooth(0.45, 0.94, u)))
                sole[0] += sign * (3. + 2. * roll)
                sole[1] += 0.18 * rise
            if row == 2:
                lifted = roll > 0.42
            part = p[("toe" if lifted else "plant") if row == 1 else ("sole" if lifted else "heel")]
            flip = sign < 0.
            tilt = sign * 0.065 * arc
        sole = sole + vec(sign * stance, 0.)
        self.contacts.append([row, phase, sign, float(sole[0]), float(sole[1]), arc])
        if row == 0:
            self.stone_step(board, root, sole, arc, tilt, anchor, shadow)
            return
        scale = vec(1., 1.) if anchor else vec(1., 1.) * (1. - 0.075 * amount)
        if row == 2:
            scale = vec(0.84, 0.70 + 0.22 * roll) if lifted else vec(0.87 + 0.035 * roll, 1. - 0.13 * roll)
        ankle = sole - vec(0., 0. if row == 2 and lifted else roll * 11.) - vec(0., part.lowest(tilt, flip) * scale[1])
        self.link(board, root, ankle, RADIUS * (0.72 if row == 1 else 0.6), shadow * 0.74)
        board.limb(p["haunch"], lerp(root, ankle, 0.42), math.atan2(*(ankle - root)[::-1]) - 1.5, shadow, flip, (1., 1.15))
        board.limb(part, ankle, tilt, shadow, flip, scale)

    # ── 상체 ─────────────────────────────────────────
    def coat(self, board, row, hip, tilt, swing):
        """어깨 · 팔 · 주먹까지 원화 한 장이다. 가장자리(팔)가 가운데보다 크게 흔들린다"""
        part = self.coats[row]
        sway = (1. if row != 2 else -1.) * swing
        h, w = board.art.shape[:2]
        x, y = np.meshgrid(np.arange(w) / K - board.pad[0] - hip[0], np.arange(h) / K - board.pad[1] - hip[1])
        near = 1. - smooth(-15., 35., x)
        bend = smooth(-52., 16., y) * sway
        edge = smooth(21., 55., np.abs(x)) * (2. * near - 1.) * bend
        dx, dy = (12., -3. * sway) if row == 0 else (1.5, 6.)
        c, s = math.cos(-tilt), math.sin(-tilt)
        u = (c * x - s * y - dx * edge) * H + part.pivot[0]
        v = (s * x + c * y - dy * edge) * H + part.pivot[1]
        board.over(cv2.remap(part.tex, np.float32(u), np.float32(v), cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT))

    def pose(self, row, phase, amount=1., size=((256, 256), (0., 0.))):
        swing = math.cos(TAU * phase) * amount
        dip = math.cos(TAU * 2. * phase - 0.46) * amount
        shift = (1. if row == 1 else -1.) * swing
        hip = vec(128. + (1.4 if row == 0 else 3.) * shift, HIP + 3.9 * dip)
        other = (phase + 0.5) % 1.
        legs = Board(*size)
        self.link(legs, hip - vec(12, 7), hip + vec(12, -2), 22., 0.70, (16., 11.))
        if row != 2:                                       # 앞 · 옆에서는 골반이 허벅지 뒤에 있다
            legs.limb(self.pelvis[row], hip - vec(0., 3.), 0.01 * shift, 0.74, False, (0.96, 0.96))
        if row == 0:
            self.leg(legs, hip, row, phase, 1., False, amount)
            front = legs.like()
            self.leg(front, hip, row, other, -1., True, amount)
            front.shade_under(legs, 0.34)
            legs = front
        else:
            right = 1. if row == 1 else -1.
            self.leg(legs, hip, row, phase, right, True, amount)
            if row == 2 and phase >= 0.5:
                trail = legs.like()
                self.leg(trail, hip, row, other, -right, True, amount)
                legs.shade_under(trail, 0.18)
            else:
                self.leg(legs, hip, row, other, -right, True, amount)
        if row == 2:                                       # 뒤에서는 엉덩이 돌이 허벅지 앞에 있다
            seat = legs.like()
            seat.limb(self.pelvis[row], hip - vec(0., 2.), 0.01 * shift, 0.90, False, (0.88, 0.74))
            seat.shade_under(legs, 0.3)
            legs = seat
        if row == 1:                                       # 배와 왼손 사이로 비치던 검은 틈
            self.link(legs, hip + vec(20., -7.), hip + vec(40., -9.), 14., 0.72)
        body = legs.like()
        self.coat(body, row, hip, 0.027 * shift, math.cos(TAU * phase - 0.22) * amount)
        body.shade_under(legs, 0.32)
        return body.art


# ── 공격 ─────────────────────────────────────────
# 원화의 공격 자세 여섯 장(18~23)과 그 사이를 이은 여섯 장(mid). [가로 옮김, 세로 옮김, 크기]: 발 자리와 몸집을 걷기에 맞춘다
STAND = {
    "18": (14., 0.98), "mid18": (14., 0.98), "19": (16., 0.98), "mid19": (16., 0.98),
    "20": (13., 1.09), "mid20": (13., 1.09), "21": (14., 1.09), "mid21": (14., 1.09),
    "22": (0., 1.10), "mid22": (0., 1.10), "23": (5., 1.10), "mid23": (5., 1.10),
}
STAND |= {f"{n}L": STAND[n] for n in ("18", "mid18", "19", "mid19")}
# [그림, 앞으로 기운 정도, 세로 눌림]. 준비 9장: 웅크림 → 팔을 올림 → 머리 위에서 버팀 → 앞으로 쏠림. 타격 뒤: 눌렸다가 천천히 일어난다
LOAD = [("crouch", -0.01, 0.985), ("crouch", -0.03, 0.955), ("mid", -0.015, 0.965), ("mid", -0.03, 1.0),
        ("up", -0.02, 0.975), ("up", -0.045, 1.015), ("up", -0.055, 1.005), ("up", -0.045, 1.0), ("up", 0.03, 1.01)]
HIT = [("hit", 0.03, 0.965), ("hit", 0.02, 0.945), ("hit", 0.01, 0.975), ("hit", 0., 1.), ("back", 0.01, 0.975), ("back", -0.01, 1.01)]
LONG_HIT = HIT[:3] + [("hit", 0.005, 0.99), ("hit", 0., 1.), ("back", 0.015, 0.965), ("back", 0., 0.99), ("back", -0.01, 1.01), ("back", -0.015, 1.0)]
WIDE = (400, 320)
PAD = (72., 64.)


class Striker:
    def __init__(self, golem):
        self.golem = golem
        self.art = {n: read(n) for n in STAND}
        self.floor = {n: float(np.nonzero((a[..., 3] > 0.6).any(1))[0].max()) / H for n, a in self.art.items()}

    def frame(self, row, name, lean, squash):
        """발바닥을 바닥에 붙인 채 기울이고 누른다"""
        board = Board(WIDE, PAD)
        if name == "crouch":
            still = Board(WIDE, PAD)
            still.art = self.golem.pose(row, 0., 0., (WIDE, PAD))
            m = np.float64([[1., 0.], [0., 1.]])
            src, pivot = still.art, (vec(128., 235.) + PAD + 0.5) * K
        else:
            key = {"up": str(18 + row * 2), "hit": str(19 + row * 2), "mid": f"mid{18 + row * 2}", "back": f"mid{19 + row * 2}"}[name] + ("L" if self.golem.left else "")
            shift, size = STAND[key]
            src, pivot = self.art[key], (vec(128. - shift, self.floor[key]) + 0.5) * H
            m = np.eye(2) * size * K / H
        push = lean if row == 0 else 0.
        sway = lean if row != 0 else 0.
        m = np.float64([[1. + 0.25 * (1. - squash), -push], [0., squash - (sway if row == 1 else -sway) * 0.6]]) @ m
        at = (vec(128., 235.) + PAD + 0.5) * K
        full = np.hstack([m, np.zeros((2, 1))])
        full[:, 2] = at - m @ pivot
        board.art = cv2.warpAffine(src, full, board.art.shape[1::-1], flags=cv2.INTER_LINEAR)
        return board.art

    def swing(self, row):
        return [self.frame(row, *k) for k in LOAD], [self.frame(row, *k) for k in (LONG_HIT if row == 2 else HIT)]


# ── 시트 ─────────────────────────────────────────
CELL = (292, 236)              # 휴대폰 시트의 칸 (팔을 치켜든 자세까지)
FOOT = 8                       # 칸 아래에서 바닥까지 (몬스터가 그림을 8px 내려 놓는다)
DIRS = ("side", "down", "up", "left")


def bake(golem, rows):
    """걷기 · 멈춤 · 다시 걷기 · 공격의 모든 컷과 재생 순서 (이름과 순서의 약속은 forest_frames.gd 와 같다)"""
    frames, anims = [], {}
    striker = Striker(golem)

    def add(art):
        frames.append(art)
        return len(frames) - 1
    for row in rows:
        name = "left" if golem.left else DIRS[row]
        steps = 36 if row == 0 else 18
        size = (WIDE, PAD)
        anims["plant_" + name] = {"frames": [add(golem.pose(row, k * 0.25, 0.48, size)) for k in range(4)], "fps": 12, "loop": False}
        idle = add(golem.pose(row, 0., 0., size))
        golem.contacts.clear()
        stride = [add(golem.pose(row, k / steps, 1., size)) for k in range(steps)]
        check_feet(name, steps, golem.contacts)
        anims["stride_" + name] = {"frames": stride, "fps": steps, "loop": True}
        anims["walk_" + name] = {"frames": stride[::steps // 6], "fps": 12, "loop": True}
        resume = [add(golem.pose(row, 0.5 * foot + (k + 0.5) / 36., (0.18, 0.49, 0.80)[k], size)) for foot in range(2) for k in range(3)]
        anims["resume_" + name] = {"frames": resume, "fps": steps, "loop": False}
        load, hit = striker.swing(row)
        anims["load_" + name] = {"frames": [idle] + [add(f) for f in load], "fps": 17, "loop": False}
        anims["attack_" + name] = {"frames": [add(f) for f in hit] + [idle], "fps": 17, "loop": False, "hit": 0}
        anims["idle_" + name] = {"frames": [idle], "fps": 8, "loop": True}
    return frames, anims


def check_feet(name, steps, feet):
    """두 발이 반 주기 어긋나고, 들린 때가 같으며, 한 발은 늘 땅에 있어야 한다"""
    left = right = 0
    for k in range(steps):
        a, b = feet[2 * k], feet[2 * k + 1]
        if a[2] != -b[2] or abs(abs(a[1] - b[1]) - 0.5) > 0.001 or min(a[5], b[5]) > 0.001:
            sys.exit(f"{name} {k}: 발이 땅을 놓쳤다")
        left, right = left + (a[5] > 0.01), right + (b[5] > 0.01)
    if left != right or left != steps // 2 - 1:
        sys.exit(f"{name}: 두 발의 걸음 수가 다르다 {left} {right}")


def cell_of(art, times):
    """조립 판 → 시트의 칸 (times = 휴대폰 시트의 몇 배)"""
    w, h = CELL[0] * times, CELL[1] * times
    k = K / (TALL / BODY * times)
    soft = art if k <= 1. else cv2.GaussianBlur(art, (0, 0), 0.42 * k)
    m = np.float64([[k, 0., (128 + PAD[0] + 0.5) * K - w / 2 * k], [0., k, (235 + PAD[1] + 0.5) * K - (h - FOOT * times) * k]])
    out = cv2.warpAffine(soft, m, (round(w), round(h)), flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP)
    a = out[..., 3:]
    rgb = np.where(a > 0.004, out[..., :3] / np.maximum(a, 0.004), 0.)
    out = (np.clip(np.dstack([rgb, np.where(a > 0.012, a, 0.)]), 0, 1) * 255. + 0.5).astype(np.uint8)
    if (out[:2, :, 3].any() or out[:, :2, 3].any() or out[:, -2:, 3].any()):
        sys.exit("칸 밖으로 나간 컷이 있다")
    return out


def sheet(cells, times, folder, name, files, data):
    """칸을 바둑판으로 늘어놓은 시트를 쓰고 pack_sheets 로 여백을 자른다. files 가 둘이면 넓이가 비슷하게 나눈다"""
    ink = np.cumsum([int((c[..., 3] > 0).any(0).sum()) * int((c[..., 3] > 0).any(1).sum()) for c in cells])
    pages = [int(np.searchsorted(ink, ink[-1] * (k + 1) / len(files))) + 1 for k in range(len(files))]
    pages[-1] = len(cells)
    (cw, ch), columns, atlases, first = cells[0].shape[1::-1], 14, [], 0
    for file, last in zip(files, pages):
        part = cells[first:last]
        grid = np.zeros((ch * -(-len(part) // columns), cw * columns, 4), np.uint8)
        for i, c in enumerate(part):
            grid[i // columns * ch:(i // columns + 1) * ch, i % columns * cw:(i % columns + 1) * cw] = c
        Image.fromarray(grid).save(folder / file)
        atlases.append({"file": file, "columns": columns, "cell": [cw, ch], "cells": {str(first + i): i for i in range(len(part))}})
        first = last
    meta = folder / f"{name}.json"
    info = {"name": "golem_boss", "frame_w": cw, "frame_h": ch, "frame_count": len(cells), "pivot": "bottom_center", "scale": times,
            "pad": [0, ch - TALL * times], "atlas": atlases[0], **({"atlas_more": atlases[1:]} if atlases[1:] else {}), "anims": data}
    meta.write_bytes((json.dumps(info, indent="\t", ensure_ascii=False) + "\n").encode("utf-8"))
    for atlas in atlases:
        pack(meta, atlas, True, 4, 2)


def row_job(name):
    left = name == "left"
    frames, anims = bake(Golem(left), [0 if left else DIRS.index(name)])
    return {times: [cell_of(f, times)[:, ::-1 if left else 1].copy() for f in frames] for times in (1, 2)}, anims


def main():
    cells, anims = {1: [], 2: []}, {}
    with ProcessPoolExecutor(4) as pool:
        for part, names in pool.map(row_job, DIRS):
            for key, a in names.items():
                anims[key] = {**a, "frames": [len(cells[1]) + i for i in a["frames"]]}
            for times in cells:
                cells[times] += part[times]
    anims["idle"], anims["attack"] = anims["idle_down"], anims["attack_down"]
    anims = dict(sorted(anims.items()))
    # 다 만든 뒤에 파일을 통째로 바꿔 끼운다: 돌고 있는 게임이 쓰다 만 시트를 읽지 않게
    desk = RAW / "out"
    desk.mkdir(exist_ok=True)
    sheet(cells[1], 1, desk, "golem_boss", ["moves.png"], anims)
    sheet(cells[2], 2, desk, "golem_boss_hd", ["moves_hd_0.png", "moves_hd_1.png", "moves_hd_2.png"], anims)
    for made in sorted(desk.iterdir()):
        os.replace(made, OUT / made.name)
    desk.rmdir()


if __name__ == "__main__":
    main()
