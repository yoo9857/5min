"""잿불룡 자세 컷 → 게임용 묶음 (art/sprites/raid_dragon/acts_N.png + acts.json).
python tools/art/dragon_acts.py [--src evidence/boss/acts_proof] [--out 검수폴더]

원본: <src>/cels/<자세>.png (ChatGPT 자세 시트를 오린 투명 그림, cels/meta.json 에 발 기준선)
      <src>/frames/<자세>/NNN.png (Gemini 영상에서 뽑은 살아 있는 컷, meta.json 에 컷 좌표계로의 어긋남)
모든 컷을 같은 크기 칸에 넣고, 칸 안의 같은 자리(ANCHOR)에 발 기준점을 둔다. 게임(RaidDragon)은 칸 번호만 바꿔 가며 그린다.
묶음을 다시 만든 뒤에는 python tools/art/pack_sheets.py (여백 자르기, 이때 묶음이 3장으로 준다), python tools/art/dragon_portrait.py (초상 · 전투 화면의 얼굴을 이 묶음에서 자른다), <godot> --headless --path . --import,
그리고 .import 의 compress/mode=2 를 확인한다 (lint battle-vram).
"""
import argparse, json, os, sys
import numpy as np
import cv2

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "art", "sprites", "raid_dragon")
CELL = (864, 480)          # 칸 크기 (컷 픽셀)
ANCHOR = (432, 478)        # 칸 안에서 발 기준점이 놓이는 자리
GRID = (2, 4)              # 묶음 한 장의 칸 수 (가로, 세로) → 1728x1920

# (원본 영상 컷 번호, 입 안, 머리, 가슴 역린). frames 폴더의 픽셀 좌표라서 배치할 때만 offset을 뺀다.
# 들숨은 날개가 가장 많이 접히는 구간을 촘촘히 쓴다. 불길은 20번 이후 꼬리가 둘로 갈라져 19번에서 되돌린다.
TRACKS = {
    "inhale": [
        (0,  (441, 199), (441, 187), (448, 294)),
        (9,  (441, 198), (441, 186), (448, 293)),
        (13, (441, 197), (441, 184), (448, 292)),
        (17, (441, 196), (441, 183), (448, 291)),
        (22, (441, 194), (441, 180), (448, 289)),
        (24, (441, 193), (441, 178), (448, 289)),
        (26, (441, 192), (441, 177), (448, 288)),
        (29, (441, 190), (441, 175), (448, 287)),
        (31, (441, 189), (441, 174), (448, 286)),
        (33, (441, 188), (441, 173), (448, 286)),
        (35, (441, 187), (441, 172), (448, 285)),
        (39, (441, 185), (441, 170), (448, 284)),
        (41, (441, 184), (441, 169), (448, 284)),
        (44, (441, 182), (441, 167), (448, 284)),
        (46, (441, 181), (441, 167), (448, 284)),
        (48, (441, 180), (441, 166), (448, 284)),
    ],
    "breath": [
        (0,  (333, 434), (352, 390), (445, 424)),
        (6,  (332, 435), (352, 392), (445, 425)),
        (10, (332, 435), (352, 393), (445, 426)),
        (11, (332, 435), (352, 392), (445, 426)),
        (12, (331, 433), (351, 391), (445, 425)),
        (13, (331, 431), (351, 389), (445, 424)),
        (14, (330, 429), (351, 386), (445, 423)),
        (15, (329, 426), (350, 384), (444, 422)),
        (16, (328, 423), (349, 381), (444, 421)),
        (17, (327, 421), (349, 378), (444, 420)),
        (18, (326, 419), (348, 376), (444, 419)),
        (19, (326, 417), (347, 374), (443, 418)),
    ],
}

## 자세: 발 기준점 x, 입 · 가슴 역린 · 머리 (원본 컷 픽셀), 배율, 쓸 영상 컷 번호(없으면 그림 한 장), 초당 컷 수, 되풀이 방식
CLIPS = {
    "ready":      dict(ax=342, mouth=(358, 235), chest=(358, 292), head=(358, 205)),
    "coil_tight": dict(ax=393, mouth=(405, 320), chest=(400, 300), head=(400, 265), sc=0.56),
    "coil":       dict(ax=392, mouth=(400, 690), chest=(400, 660), head=(400, 635), sc=0.56),
    "inhale":     dict(ax=365, mouth=(370, 178), chest=(378, 270), head=(370, 165),
                       pick=[row[0] for row in TRACKS["inhale"]], fps=8.0, loop="once"),
    "breath":     dict(ax=352, mouth=(255, 412), chest=(368, 400), head=(275, 370),
                       pick=[row[0] for row in TRACKS["breath"]], fps=16.0, loop="ping"),
    "hit":        dict(ax=350, mouth=(393, 201), chest=(356, 290), head=(390, 190)),
    "stagger":    dict(ax=298, mouth=(345, 140), chest=(295, 216), head=(345, 127)),
    "exposed":    dict(ax=360, mouth=(390, 90), chest=(360, 153), head=(387, 71),
                       pick=[0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65], fps=7.0, loop="ping"),
    "recover":    dict(ax=372, mouth=(375, 268), chest=(375, 338), head=(375, 251)),
    "coil_fan":   dict(ax=308, mouth=(310, 250), chest=(309, 215), head=(309, 218)),
    # L/R은 화면 기준. claw는 뻗는 팔의 가운데 발톱 끝이다.
    "swipeL_up":   dict(ax=356, mouth=(369, 263), chest=(356, 319), head=(393, 228), claw=(328, 61), sc=0.94),
    "swipeL_down": dict(ax=360, mouth=(352, 365), chest=(318, 381), head=(374, 308), claw=(86, 488), sc=0.94),
    "swipeR_up":   dict(ax=357, mouth=(366, 261), chest=(369, 316), head=(337, 226), claw=(412, 36), sc=0.94),
    "swipeR_down": dict(ax=332, mouth=(330, 345), chest=(296, 374), head=(318, 285), claw=(603, 494), sc=0.94),
}


def bleed(img):
    """투명한 곳의 색을 가장자리 색으로 채운다 (선형 필터가 테두리에 어두운 띠를 만들지 않게)."""
    a = img[..., 3:4].astype(np.float32) / 255.0
    pre = img[..., :3].astype(np.float32) * a
    for k in (5, 15, 45):
        w = cv2.blur(a, (k, k))[..., None] if a.ndim == 3 else cv2.blur(a, (k, k))
        w = w.reshape(a.shape)
        c = cv2.blur(pre, (k, k)) / np.maximum(w, 1e-4)
        hole = (a < 0.02) & (w > 0.002)
        img[..., :3] = np.where(hole, np.clip(c, 0, 255), img[..., :3])
        a_fill = np.where(hole, 1.0, a)
        pre = img[..., :3].astype(np.float32) * a_fill
        a = np.maximum(a, np.where(hole, 0.001, 0))
    return img


def place(src, ax, foot, sc):
    """원본 컷을 칸에 놓는다: (ax, foot) → ANCHOR."""
    M = np.float32([[sc, 0, ANCHOR[0] - ax * sc], [0, sc, ANCHOR[1] - foot * sc]])
    pre = src.astype(np.float32)
    pre[..., :3] *= pre[..., 3:4] / 255.0
    out = cv2.warpAffine(pre, M, CELL, flags=cv2.INTER_AREA if sc < 1 else cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=0)
    a = np.maximum(out[..., 3:4], 1e-3) / 255.0
    out[..., :3] = out[..., :3] / a
    out = np.clip(out, 0, 255).astype(np.uint8)
    alpha = out[..., 3]
    if alpha[:, 0].max() > 40 or alpha[:, -1].max() > 40 or alpha[0].max() > 40:
        print("   !! 칸 밖으로 잘린다")
    return bleed(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.join(ROOT, "evidence", "boss", "acts_proof"))
    ap.add_argument("--out", default=OUT)
    a = ap.parse_args()
    meta = json.load(open(os.path.join(a.src, "cels", "meta.json")))
    cells, clips = [], {}
    for name, c in CLIPS.items():
        sc = c.get("sc", 1.0)
        foot = meta[name]["foot_y"]
        first = len(cells)
        if "pick" in c:
            fdir = os.path.join(a.src, "frames", name)
            ox, oy = json.load(open(os.path.join(fdir, "meta.json")))["offset"]
            for i in c["pick"]:
                im = cv2.imread(os.path.join(fdir, f"{i:03d}.png"), cv2.IMREAD_UNCHANGED)
                cells.append(place(im, c["ax"] + ox, foot + oy, sc))
        else:
            im = cv2.imread(os.path.join(a.src, "cels", name + ".png"), cv2.IMREAD_UNCHANGED)
            cells.append(place(im, c["ax"], foot, sc))
        rel = lambda p: [round((p[0] - c["ax"]) * sc, 1), round((p[1] - foot) * sc, 1)]
        clips[name] = {"first": first, "count": len(cells) - first, "fps": c.get("fps", 0.0), "loop": c.get("loop", "hold"),
                       "mouth": rel(c["mouth"]), "chest": rel(c["chest"]), "head": rel(c["head"])}
        if "claw" in c:
            clips[name]["claw"] = rel(c["claw"])
        if name in TRACKS:
            clips[name]["frames"] = [
                {key: rel((x - ox, y - oy)) for key, (x, y) in zip(("mouth", "head", "chest"), points)}
                for _, *points in TRACKS[name]
            ]
        print(f"{name:11s} 칸 {first}~{len(cells) - 1}")
    per = GRID[0] * GRID[1]
    sheets = (len(cells) + per - 1) // per
    os.makedirs(a.out, exist_ok=True)
    for s in range(sheets):
        sheet = np.zeros((CELL[1] * GRID[1], CELL[0] * GRID[0], 4), np.uint8)
        for k, cel in enumerate(cells[s * per:(s + 1) * per]):
            x, y = (k % GRID[0]) * CELL[0], (k // GRID[0]) * CELL[1]
            sheet[y:y + CELL[1], x:x + CELL[0]] = cel
        path = os.path.join(a.out, f"acts_{s}.png")
        if not cv2.imwrite(path, sheet, [cv2.IMWRITE_PNG_COMPRESSION, 9]):
            raise OSError(path)
    data = {"cell": list(CELL), "anchor": list(ANCHOR), "grid": list(GRID), "sheets": sheets, "clips": clips}
    with open(os.path.join(a.out, "acts.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent="\t")
        f.write("\n")
    print(f"컷 {len(cells)}장 → 묶음 {sheets}장 ({CELL[0] * GRID[0]}x{CELL[1] * GRID[1]}), acts.json")


if __name__ == "__main__":
    main()
