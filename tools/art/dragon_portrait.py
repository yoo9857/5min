"""잿불룡의 초상과 전투 화면 얼굴 표시 → 화면(2D)용 작은 그림. 전투 자세 묶음(acts)에서 잘라 만든다.
python tools/art/dragon_portrait.py

  art/raid/portrait.png   온몸 두 칸 (서 있는 자세 · 역린을 맞은 자세). 준비 화면 · 결과 창 · 창 머리 (game/battle/raid_dragon_view.gd)
  art/raid/seal.png       얼굴 다섯 칸 (지켜봄 · 껍질이 깨짐 · 성남 · 포효 · 불). 전투 화면 위의 용 표시 (game/ui/hud/hud_raid_meter.gd)
                          둥글게 오려 테 안에 들어가게 하고, 정면 얼굴은 두 눈이 늘 같은 자리에 오게 맞춘다 (눈빛을 그 자리에 얹는다).
  art/raid/portrait.json  칸 크기, 발 · 역린의 자리(칸의 0~1), 눈빛을 얹을 칸
자세 묶음을 다시 만들면 (tools/art/dragon_acts.py) 이것도 다시 돌린다. 그 뒤 <godot> --headless --path . --import.
"""
import json, os, sys
import numpy as np
import cv2

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "art", "sprites", "raid_dragon")
OUT = os.path.join(ROOT, "art", "raid")
BODY_X = 449          # ready 컷에서 몸의 가운데 (game/battle/raid_dragon.gd 와 같다)
FRAME = 760           # 온몸 칸이 담는 범위 (컷 px, 정사각형)
FEET = (0.5, 0.78)    # 그 칸에서 발이 놓이는 자리
CELL = 512
## 온몸: (자세, 몸의 가운데 x)
BODIES = [("ready", BODY_X), ("stagger", 432)]
SEAL = 128
EYE_AT = (0.5, 0.492)  # 얼굴 칸에서 두 눈 사이가 놓이는 자리 (HUD 가 눈빛을 얹는 높이)
EYE_GAP = 0.277       # 두 눈 사이 거리 / 칸 너비
ROUND = 0.43          # 둥글게 오리는 반지름 / 칸 너비
## 얼굴: (자세, 컷 번호, 정면인가). 정면이 아니면 (머리 가운데에서의 어긋남 px, 담는 범위 px) 를 손으로 준다.
FACES = [("ready", 0, True, None), ("stagger", 0, False, ((6, 4), 150)), ("coil", 0, True, None),
         ("recover", 0, True, None), ("breath", 0, False, ((-8, 14), 150))]


def load():
    meta = json.load(open(os.path.join(SRC, "acts.json"), encoding="utf-8"))
    sheets = [cv2.imread(os.path.join(SRC, f"acts_{i}.png"), cv2.IMREAD_UNCHANGED) for i in range(meta["sheets"])]
    cw, ch = meta["cell"]
    per = meta["grid"][0] * meta["grid"][1]

    def cel(name, frame=0):
        i = int(meta["clips"][name]["first"]) + frame
        k = i % per
        x, y = (k % meta["grid"][0]) * cw, (k // meta["grid"][0]) * ch
        im = sheets[i // per][y:y + ch, x:x + cw].astype(np.float32)
        im[..., :3] *= im[..., 3:4] / 255.0          # 미리 곱한 알파로 줄인다 (가장자리에 검은 테가 끼지 않게)
        return im
    return meta, cel


def unpremultiply(im):
    a = np.maximum(im[..., 3:4], 1e-3) / 255.0
    out = im.copy()
    out[..., :3] = np.clip(im[..., :3] / a, 0, 255)
    return np.clip(out, 0, 255).astype(np.uint8)


def eyes(im, head, mouth):
    """머리 꼭대기와 입 사이에서 노란 두 눈을 찾는다 (가슴의 노란 비늘과 헷갈리지 않게) → (두 눈 사이의 자리, 거리)."""
    x0, y0 = int(head[0] - 80), int(head[1] - 34)
    part = im[max(0, y0):int(mouth[1]) + 4, max(0, x0):x0 + 160]
    b, g, r, a = [part[..., i] for i in range(4)]
    mask = ((r > 215) & (g > 150) & (b < 110) & (g - b > 90) & (a > 200)).astype(np.uint8)
    n, _, stats, cents = cv2.connectedComponentsWithStats(mask, 8)
    blobs = sorted([(stats[i, cv2.CC_STAT_AREA], cents[i]) for i in range(1, n) if stats[i, cv2.CC_STAT_AREA] >= 6], key=lambda t: -t[0])
    best = None
    for i in range(len(blobs)):
        for j in range(i + 1, len(blobs)):
            (sa, ca), (sb, cb) = blobs[i], blobs[j]
            if abs(ca[1] - cb[1]) < 8 and 18 < abs(ca[0] - cb[0]) < 90 and min(sa, sb) / max(sa, sb) > 0.4:
                score = sa + sb
                if best is None or score > best[0]:
                    best = (score, ca, cb)
    if best is None:
        raise SystemExit("두 눈을 찾지 못했다")
    _, ca, cb = best
    mid = (ca + cb) / 2 + np.array([max(0, x0), max(0, y0)])
    return mid, abs(ca[0] - cb[0])


def main():
    meta, cel = load()
    ax, ay = meta["anchor"]
    os.makedirs(OUT, exist_ok=True)
    s = CELL / FRAME
    sheet = np.zeros((CELL, CELL * len(BODIES), 4), np.float32)
    hearts = []
    for k, (name, cx) in enumerate(BODIES):
        M = np.float32([[s, 0, FEET[0] * CELL - cx * s], [0, s, FEET[1] * CELL - ay * s]])
        sheet[:, k * CELL:(k + 1) * CELL] = cv2.warpAffine(cel(name), M, (CELL, CELL), flags=cv2.INTER_AREA, borderMode=cv2.BORDER_CONSTANT, borderValue=0)
        chest = meta["clips"][name]["chest"]
        hearts.append([round(FEET[0] + (ax + chest[0] - cx) / FRAME, 4), round(FEET[1] + chest[1] / FRAME, 4)])
    cv2.imwrite(os.path.join(OUT, "portrait.png"), unpremultiply(sheet), [cv2.IMWRITE_PNG_COMPRESSION, 9])

    seal = np.zeros((SEAL, SEAL * len(FACES), 4), np.float32)
    yy, xx = np.mgrid[0:SEAL, 0:SEAL].astype(np.float32)
    ring = np.clip((ROUND * SEAL - np.hypot(xx - SEAL / 2 + 0.5, yy - SEAL / 2 + 0.5)) / 1.5, 0, 1)[..., None]
    for k, (name, frame, front, hand) in enumerate(FACES):
        im = cel(name, frame)
        head = np.array([ax + meta["clips"][name]["head"][0], ay + meta["clips"][name]["head"][1]], np.float32)
        if front:
            mid, gap = eyes(im, head, (ax + meta["clips"][name]["mouth"][0], ay + meta["clips"][name]["mouth"][1]))
            span = gap / EYE_GAP
            at = EYE_AT
        else:
            mid, span, at = head + np.array(hand[0], np.float32), float(hand[1]), (0.5, 0.5)
        z = SEAL / span
        M = np.float32([[z, 0, at[0] * SEAL - mid[0] * z], [0, z, at[1] * SEAL - mid[1] * z]])
        face = cv2.warpAffine(im, M, (SEAL, SEAL), flags=cv2.INTER_AREA, borderMode=cv2.BORDER_CONSTANT, borderValue=0)
        seal[:, k * SEAL:(k + 1) * SEAL] = face * ring
        print(f"얼굴 {name}: 담는 범위 {span:.0f}px" + ("" if front else " (손으로 맞춤)"))
    cv2.imwrite(os.path.join(OUT, "seal.png"), unpremultiply(seal), [cv2.IMWRITE_PNG_COMPRESSION, 9])
    with open(os.path.join(OUT, "portrait.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump({"_comment": "tools/art/dragon_portrait.py 가 만든다. cell = 온몸 한 칸(px), feet · hearts = 발과 역린의 자리(칸의 0~1, 칸마다)",
                   "cell": CELL, "feet": list(FEET), "hearts": hearts}, f, ensure_ascii=False, indent="\t")
        f.write("\n")
    print(f"초상 {len(BODIES)}칸 → portrait.png ({sheet.shape[1]}x{sheet.shape[0]}), 얼굴 {len(FACES)}칸 → seal.png ({seal.shape[1]}x{seal.shape[0]}), portrait.json")


if __name__ == "__main__":
    main()
