"""용사 그림의 모든 장에서 등(몸통)이 서 있는 그림보다 얼마나 움직였는지 잰다 → data/config/wing_drift.json (game/progression/wing_seats.gd 가 읽는다).

날개가 몸과 따로 놀지 않게 하는 표다: 어깨 선은 서 있는 그림에만 긋고(tools/wing_marks.tscn), 달리기 · 공격은 장마다 이 거리만큼 옮겨 붙인다.
머리 꼭대기로 재면 안 된다 — 팔이나 무기를 들면 꼭대기가 바뀌고, 머리는 몸과 반대로 기울 때가 있다. 그래서 몸통(어깨 ~ 허리)의 무늬를 겹쳐 맞추고,
한 장만 크게 틀리지 않게 이웃한 장끼리 이어지는 길을 고른다.
용사 → top = 서 있는 앞모습의 머리 꼭대기, "동작/방향" = [장마다 오른쪽, 아래, ...] (모두 프레임 px).
용사 그림(몸 시트)을 새로 만들었으면 다시 돌린다.
사용: python tools/art/wing_drift.py --godot <godot> [--frames <이미 뽑아 둔 폴더>]
"""
import argparse
import json
import subprocess
import sys
import tempfile
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data/config/wing_drift.json"
SHRINK = 4
SIDEWAYS, UPDOWN = 16, 11  # 찾는 범위 (줄인 px)
TORSO = (0.46, 0.76)  # 몸통 띠: 머리 꼭대기에서 잰 키의 비율
STEP = 0.012  # 이웃한 장 사이가 1 px 벌어질 때의 벌 (몸통 넓이에 견준 값)
FAR = 0.004  # 제자리에서 1 px 멀어질 때의 벌


def load(path):
    a = np.asarray(Image.open(path).convert("RGBA"), dtype=np.float32) / 255.0
    a[..., :3] *= a[..., 3:]
    return a


def crown(a):
    rows = np.nonzero((a[..., 3] > 0.5).sum(1) > 2)[0]
    return int(rows[0]), int(rows[-1])


def track(rest, poses, span):
    """장마다 (오른쪽, 아래). 휘두르는 팔 · 날리는 머리카락에 끌려가지 않게 큰 차이는 잘라 본다"""
    top, foot = span
    a, b = (top + int((foot - top) * k) for k in TORSO)
    cols = np.nonzero((rest[a:b, :, 3] > 0.5).sum(0) > 2)[0]
    middle, half = (cols[0] + cols[-1]) / 2, max(8, (cols[-1] - cols[0]) * 0.32)
    left, right = int(middle - half), int(middle + half) + 1
    torso = rest[a:b, left:right]
    moves = np.array([(dx, dy) for dx in range(-SIDEWAYS, SIDEWAYS + 1) for dy in range(-UPDOWN, UPDOWN + 1)])
    ink = max(1.0, float(torso[..., 3].sum()))
    cost = np.empty((len(poses), len(moves)), np.float32)
    for i, pose in enumerate(poses):
        wide = np.pad(pose, ((UPDOWN, UPDOWN), (SIDEWAYS, SIDEWAYS), (0, 0)))
        for m, (dx, dy) in enumerate(moves):
            part = wide[a + dy + UPDOWN:b + dy + UPDOWN, left + dx + SIDEWAYS:right + dx + SIDEWAYS]
            cost[i, m] = np.minimum(np.abs(part - torso), 0.35).sum() / ink
    cost += FAR * np.abs(moves).sum(1)
    jump = STEP * np.abs(moves[:, None] - moves[None]).sum(2)
    best, back = cost[0], []
    for row in cost[1:]:
        ways = best[:, None] + jump
        back.append(ways.argmin(0))
        best = ways.min(0) + row
    path = [int(best.argmin())]
    for step in reversed(back):
        path.append(int(step[path[-1]]))
    return [int(v) * SHRINK for m in reversed(path) for v in moves[m]]


def job(task):
    hero, name, rest, paths, span = task
    return hero, name, track(load(rest), [load(p) for p in paths], span)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot", required=True)
    ap.add_argument("--frames")
    args = ap.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(args.frames or tmp)
        if not args.frames:
            subprocess.run([args.godot, "--path", str(ROOT), "res://tools/wing_marks.tscn", "--", "frames", folder.as_posix()], check=True, capture_output=True, timeout=180)
        shots = defaultdict(list)
        for path in sorted(folder.glob("*.png")):
            hero, motion, sector, _ = path.stem.split("__")
            shots[(hero, motion, sector)].append(str(path))
        spans = {hero: crown(load(paths[0])) for (hero, motion, sector), paths in shots.items() if (motion, sector) == ("idle", "down")}
        tasks = [(hero, f"{motion}/{sector}", shots[(hero, "idle", sector)][0], paths, spans[hero])
                 for (hero, motion, sector), paths in sorted(shots.items()) if (hero, "idle", sector) in shots]
        out = {hero: {"top": span[0] * SHRINK} for hero, span in sorted(spans.items())}
        with ProcessPoolExecutor(6) as pool:
            for hero, name, moves in pool.map(job, tasks, chunksize=4):
                out[hero][name] = moves
    if not out:
        sys.exit("wing_drift: 그림을 하나도 받지 못함")
    OUT.write_bytes((json.dumps(out, ensure_ascii=False, separators=(",", ":")).replace('},"', '},\n"') + "\n").encode())
    print(f"{OUT.relative_to(ROOT)}: 용사 {len(out)} · 동작 {len(tasks)}")


if __name__ == "__main__":
    main()
