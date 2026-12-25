"""잿불룡 등장 장면의 그림 → 게임용 묶음.
python tools/art/dragon_entry.py [--src evidence/boss/landing_proof]

  착지 · 포효 컷  <src>/baked/<자세>.png + meta.json  →  art/sprites/raid_dragon/entry_N.png + entry.json
      자세 묶음(acts)과 같은 칸 · 같은 발 기준점이라 RaidDragon 이 같은 판에 그린다. 등장 동안만 읽고 끝나면 놓는다.
      .import 는 compress/mode=2 · high_quality=true (lint battle-vram).
  비행 실루엣     <src>/flight/NNN.png + meta.json   →  art/raid/flight.png + flight.json
      칸마다 윤곽까지의 거리(0.5 = 윤곽, 흑백)만 담는다. 화면(2D)에 어두운 몸과 테두리 빛으로 그리므로 색이 필요 없고,
      작은 칸을 크게 늘려도 윤곽이 또렷하다. 화면 위의 길(track)은 시안과 같은 식을 1/60 초마다 구운 것.
      .import 는 compress/mode=1 · lossy_quality=0.92 (lint screen-lossy).
원본 폴더를 만드는 방법은 <src>/tools/export_game.py. 묶음을 다시 만든 뒤에는 python tools/art/pack_sheets.py (여백 자르기), <godot> --headless --path . --import.
"""
import argparse, json, os, sys
import numpy as np
import cv2

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "art", "sprites", "raid_dragon")
CELL = (864, 480)          # 칸 크기 (자세 묶음과 같다)
ANCHOR = (432, 478)        # 칸 안에서 발 기준점이 놓이는 자리
GRID = (2, 4)              # 묶음 한 장의 칸 수 (가로, 세로) → 1728x1920
## 장면 순서. 그림 한 장이 한 자세다.
ORDER = ["dive", "brake", "mid", "down", "impact", "fold_half", "fold_shut", "half", "rise", "slam", "ready", "r_inhale", "r_start", "r_peak", "r_end"]
FLIGHT_COLS = 8
FLIGHT_OUT = os.path.join(ROOT, "art", "raid")


def write_json(path, data):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent="\t")
        f.write("\n")


def entry(src):
    meta = json.load(open(os.path.join(src, "baked", "meta.json")))
    cells, clips = [], {}
    for name in ORDER:
        im = cv2.imread(os.path.join(src, "baked", name + ".png"), cv2.IMREAD_UNCHANGED)
        if im is None or im.shape[:2] != (CELL[1], CELL[0]) or im.shape[2] != 4:
            raise SystemExit(f"{name}: {CELL[0]}x{CELL[1]} 투명 그림이 아니다")
        clips[name] = {"first": len(cells), "count": 1, "fps": 0.0, "loop": "hold", **meta[name]}
        cells.append(im)
    per = GRID[0] * GRID[1]
    sheets = (len(cells) + per - 1) // per
    for old in os.listdir(OUT):
        if old.startswith("entry_") and old.endswith(".png"):
            os.remove(os.path.join(OUT, old))
    for s in range(sheets):
        sheet = np.zeros((CELL[1] * GRID[1], CELL[0] * GRID[0], 4), np.uint8)
        for k, cel in enumerate(cells[s * per:(s + 1) * per]):
            x, y = (k % GRID[0]) * CELL[0], (k // GRID[0]) * CELL[1]
            sheet[y:y + CELL[1], x:x + CELL[0]] = cel
        cv2.imwrite(os.path.join(OUT, f"entry_{s}.png"), sheet, [cv2.IMWRITE_PNG_COMPRESSION, 9])
    write_json(os.path.join(OUT, "entry.json"), {"cell": list(CELL), "anchor": list(ANCHOR), "grid": list(GRID), "sheets": sheets, "clips": clips})
    print(f"등장 컷 {len(cells)}장 → 묶음 {sheets}장 ({CELL[0] * GRID[0]}x{CELL[1] * GRID[1]}), entry.json")


def flight(src):
    meta = json.load(open(os.path.join(src, "flight", "meta.json")))
    w, h = meta["cell"]
    n = len(meta["frames"])
    rows = (n + FLIGHT_COLS - 1) // FLIGHT_COLS
    sheet = np.zeros((h * rows, w * FLIGHT_COLS), np.uint8)
    for i in range(n):
        im = cv2.imread(os.path.join(src, "flight", f"{i:03d}.png"), cv2.IMREAD_GRAYSCALE)
        x, y = (i % FLIGHT_COLS) * w, (i // FLIGHT_COLS) * h
        sheet[y:y + h, x:x + w] = im
    os.makedirs(FLIGHT_OUT, exist_ok=True)
    cv2.imwrite(os.path.join(FLIGHT_OUT, "flight.png"), sheet, [cv2.IMWRITE_PNG_COMPRESSION, 9])
    write_json(os.path.join(FLIGHT_OUT, "flight.json"), {
        "_comment": "비행 실루엣 묶음 (game/battle/raid_entry_fx.gd). frames = 칸마다 [영상 1px 당 칸 px, 무게중심 x, y (칸 px)]. "
                    "track = first 초부터 1/hz 초마다 [화면 x, y (가로 720 기준 px), 영상 1px 의 화면 px, 기울기(rad), 칸 번호, 용의 크기(px)]. "
                    "turn 초부터는 화면을 덮쳐 온다. spread = 칸의 밝기 0.5 에서 0 · 1 까지의 거리(칸 px).",
        "cell": [w, h], "cols": FLIGHT_COLS, "spread": meta["spread"], "first": meta["first"], "turn": round(meta["turn"], 4), "hz": 60,
        "frames": [[f["scale"], f["center"][0], f["center"][1]] for f in meta["frames"]], "track": meta["track"]})
    print(f"비행 실루엣 {n}칸 → flight.png ({sheet.shape[1]}x{sheet.shape[0]}, 흑백), 길 {len(meta['track'])}점, flight.json")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.join(ROOT, "evidence", "boss", "landing_proof"))
    a = ap.parse_args()
    entry(a.src)
    flight(a.src)
