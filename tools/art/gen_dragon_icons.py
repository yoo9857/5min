"""잿불룡 재화 아이콘(용의 발톱 · 용의 비늘) · 오로라 단추을 그린다: 높이 지도를 만들고 빛을 계산해 코인 · 보석과 같은 금테 그림체로. 이미지 생성 한도를 쓰지 않는다.

  python tools/art/gen_dragon_icons.py      → art/ui/icons/claw.png · scale.png · aura.png (256)
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[2]
N, OUT = 1024, 256
Y, X = np.mgrid[0:N, 0:N] / N * 1.24 - 0.12  # 둘레에 여백을 두고 그린 뒤 finish 가 그림에 맞춰 자른다
RNG = np.random.default_rng(7)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(px, seed=0):
    r = np.random.default_rng(seed).standard_normal((N, N))
    g = nd.gaussian_filter(r, px)
    return g / np.abs(g).max()


def ramp(v, stops):
    v = np.clip(v, 0, 1)
    at = [s[0] for s in stops]
    return np.stack([np.interp(v, at, [s[1][k] for s in stops]) for k in range(3)], -1)


def lit(height, px=3.0, power=34.0):
    """높이 → 왼쪽 위에서 비춘 밝기 (0~1) 와 반짝임"""
    h = nd.gaussian_filter(height, px)
    gy, gx = np.gradient(h * N)
    n = np.stack([-gx, -gy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    light = np.array([-0.52, -0.66, 0.55]); light /= np.linalg.norm(light)
    half = light + np.array([0, 0, 1.0]); half /= np.linalg.norm(half)
    return np.clip(n @ light, 0, 1), np.clip(n @ half, 0, 1) ** power


def dome(mask, reach):
    d = nd.distance_transform_edt(mask) / N
    t = np.clip(d / reach, 0, 1)
    return np.sqrt(1 - (1 - t) ** 2) * reach


GOLD = [(0, (58, 27, 9)), (.3, (143, 78, 16)), (.55, (222, 146, 28)), (.78, (255, 205, 74)), (1, (255, 246, 190))]
CLAW = [(0, (28, 20, 32)), (.3, (76, 48, 56)), (.55, (150, 104, 88)), (.8, (232, 200, 160)), (1, (255, 250, 230))]
SCALE = [(0, (52, 6, 14)), (.3, (140, 20, 18)), (.55, (224, 62, 22)), (.8, (255, 142, 44)), (1, (255, 236, 160))]


def put(canvas, mask, color):
    a = nd.gaussian_filter(mask.astype(float), 1.2)[..., None]
    canvas[..., :3] = canvas[..., :3] * (1 - a) + color * a
    canvas[..., 3:] = np.maximum(canvas[..., 3:], a)


def paint(mask, height, stops, grain, gloss=0.5, base=0.16):
    shade, spec = lit(height)
    v = base + shade * 0.78 + grain
    edge = nd.distance_transform_edt(mask) / N
    v -= 0.30 * (1 - smooth(0, 0.022, edge))
    return np.clip(ramp(v, stops) + (spec * gloss * 255)[..., None], 0, 255)


def finish(canvas, name):
    solid = canvas[..., 3] > 0.5
    far = nd.distance_transform_edt(~solid) / N
    line = np.clip((0.017 - far) / 0.004, 0, 1)
    out = np.zeros_like(canvas)
    out[..., :3] = np.array([24, 13, 12])
    out[..., 3] = line
    a = canvas[..., 3:]
    out[..., :3] = out[..., :3] * (1 - a) + canvas[..., :3] * a
    out[..., 3:] = np.maximum(out[..., 3:], a)
    img = Image.fromarray(np.dstack([out[..., :3], out[..., 3] * 255]).clip(0, 255).astype(np.uint8))
    img = img.crop(img.getchannel("A").getbbox())
    k = (OUT - 8) / max(img.size)
    img = img.resize((round(img.width * k), round(img.height * k)), Image.LANCZOS)
    page = Image.new("RGBA", (OUT, OUT))
    page.paste(img, ((OUT - img.width) // 2, (OUT - img.height) // 2))
    page.save(ROOT / f"art/ui/icons/{name}.png")


def tube(points, radii, count=900):
    """굽은 길을 따라 가늘어지는 뿔: (가운데 선까지 거리/반지름, 길 위의 자리)"""
    t = np.linspace(0, 1, count)
    k = len(points) - 1
    from math import comb
    b = np.stack([comb(k, i) * t ** i * (1 - t) ** (k - i) for i in range(k + 1)], -1) @ np.array(points)
    r = np.interp(t, np.linspace(0, 1, len(radii)), radii)
    best = np.full((N, N), 9.0); where = np.zeros((N, N)); rad = np.ones((N, N)) * 1e-3
    for (px, py), rr, tt in zip(b, r, t):
        d = np.hypot(X - px, Y - py) / max(rr, 1e-3)
        hit = d < best
        best[hit] = d[hit]; where[hit] = tt; rad[hit] = rr
    return best, where, rad


def claw():
    c = np.zeros((N, N, 4))
    d, t, r = tube([(.36, .80), (.24, .42), (.50, .12), (.90, .15)], [.200, .186, .150, .098, .004])
    mask = (d < 1) & (Y < .84)
    height = np.sqrt(np.clip(1 - d * d, 0, 1)) * r
    # 뿌리에서 끝으로 흐르는 결 · 마디
    ridge = 0.012 * np.sin(t * 58 + d * 1.6) * smooth(.75, .15, t)
    grain = 0.05 * noise(5, 1) + 0.05 * np.sin(d * 9 + noise(26, 2) * 6) - 0.34 * smooth(.45, 1.0, t) + 0.05
    color = paint(mask, height + ridge * mask, CLAW, grain, 0.42)
    # 끝은 아직 식지 않은 불빛
    ember = (smooth(.52, 1.0, t) * smooth(1.0, .1, d))[..., None]
    color = np.clip(color + ember * np.array([210, 74, 12]), 0, 255)
    put(c, mask, color)
    # 금 물림쇠: 뿌리를 감싼 두 줄 띠 + 붉은 보석
    turn = np.deg2rad(-9)
    u = (X - .36) * np.cos(turn) - (Y - .81) * np.sin(turn)
    v = (X - .36) * np.sin(turn) + (Y - .81) * np.cos(turn) + 0.30 * u * u
    for wide, low, high in [(.255, -.105, .105)]:
        band = (np.abs(u) < wide) & (v > low) & (v < high)
        band = nd.binary_opening(band, iterations=26)
        h = dome(band, .05) + .018 * ((np.abs(v) > .062) & band)
        put(c, band, paint(band, h, GOLD, 0.06 * noise(7, 3) + 0.04 * noise(2.2, 4), 0.5))
    stone = (np.abs(u) / .078 + np.abs(v) / .078) < 1
    seat = (np.abs(u) / .112 + np.abs(v) / .112) < 1
    put(c, seat, paint(seat, dome(seat, .03), GOLD, 0.02 * noise(3, 5), 0.6))
    facet = np.where(u + v < 0, .28, 0) + np.where(u < v, .18, 0)
    put(c, stone, np.clip(ramp(.30 + facet, SCALE) * np.array([1, .55, .6]), 0, 255))
    finish(c, "claw")


def scale():
    c = np.zeros((N, N, 4))
    def leaf(cx, cy, w, h):
        y = (Y - cy) / h
        half = w * np.sqrt(np.clip(1 - np.clip(y, -1, 0) ** 2, 0, 1)) * np.where(y > 0, np.clip(1 - y, 0, 1) ** .62, 1)
        return (np.abs(X - cx) < half) & (np.abs(y) < 1), (X - cx) / np.maximum(half, 1e-3), y
    rim, _, _ = leaf(.5, .42, .40, .53)
    put(c, rim, paint(rim, dome(rim, .040), GOLD, 0.07 * noise(7, 8) + 0.04 * noise(2.2, 9), 0.5))
    face, u, v = leaf(.5, .415, .325, .445)
    ribs = 0.0036 * np.cos(u * 17) * smooth(-1, .2, v) * smooth(1.0, .3, np.abs(u))
    keel = 0.040 * np.exp(-(u / .16) ** 2)
    rings = 0.0042 * np.sin((v * 1.1 + u * u * .55) * 24)
    height = dome(face, .16) * .85 + keel + ribs + rings
    grain = 0.05 * noise(4, 10) + 0.10 * smooth(-.6, 1.0, v) - 0.03
    color = paint(face, height, SCALE, grain, 0.55)
    # 안쪽에서 비치는 불씨
    heart = np.exp(-((u / .42) ** 2 + ((v - .12) / .46) ** 2))[..., None]
    color = np.clip(color + heart * np.array([64, 44, 6]), 0, 255)
    inner = nd.distance_transform_edt(face) / N
    color *= (0.45 + 0.55 * smooth(0, .024, inner))[..., None]
    put(c, face, color)
    # 네 귀의 금 장식 (보석과 같은 모양)
    for px, py, s in [(.5, .035 + .045, .075), (.115, .40, .066), (.885, .40, .066), (.5, .925, .062)]:
        d = np.abs(X - px) + np.abs(Y - py)
        stud = d < s
        put(c, stud, paint(stud, np.clip(s - d, 0, 1) * .8, GOLD, 0.02 * noise(3, 12), 0.55))
    finish(c, "scale")


def aura():
    """오로라 단추: 겹쳐 솟는 빛 자락 (윤곽선 없는 빛, 날개 아이콘처럼)"""
    light = np.zeros((N, N, 3)); body = np.zeros((N, N))
    y = np.clip((.94 - Y) / .86, 0, 1.2)
    hues = [(0, (255, 214, 96)), (.25, (60, 255, 178)), (.6, (150, 110, 255)), (1, (255, 120, 190))]
    for middle, wide, top, turn in [(.27, .075, .62, .3), (.73, .075, .66, 2.2), (.40, .085, .86, 4.1), (.62, .085, .92, 1.2), (.50, .095, 1.02, 5.3)]:
        x = X - middle - .055 * np.sin(y * 5.2 + turn) - .16 * (middle - .5) * y
        d = x / (wide * (1.05 - .5 * y))
        fold = np.exp(-d * d * np.where(d > 0, 2.0, .5))
        lit = fold * smooth(0, .10, y) * (1 - smooth(top * .45, top, y))
        light += ramp(y / top, hues) / 255 * (lit * 1.05)[..., None] + (np.exp(-d * d * 14) * lit * .5)[..., None]
        body += lit
    a = np.clip(body * 1.25, 0, 1)
    rgb = np.clip(light / np.maximum(a, .02)[..., None], 0, 1)
    img = Image.fromarray((np.dstack([rgb, a]) * 255).astype(np.uint8)).resize((OUT, OUT), Image.LANCZOS)
    img.save(ROOT / "art/ui/icons/aura.png")


if __name__ == "__main__":
    claw(); scale(); aura()
