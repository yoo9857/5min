"""용사 8방향의 실제 합성 색 검사. hero_directions.tscn -- --strips 결과를 읽는다.

  python tools/verify/hero_colours.py evidence/hero_directions_<시각> [--csv colours.csv]
  또는 마지막에 /strips 를 붙인다. tools/art/requirements.txt 필요.

오른쪽 아래 대기 첫 장과 부위별 평균 Lab 차이(CIE76)를 비교한다. 장 번호는 동작 안에서 0부터.
CSV의 평균 HEX는 평균 Lab을 sRGB로 변환한 값이다. 표본이 부족한 칸의 색차는 비워 둔다.
종료 코드 0 = 통과, 1 = 허용 색차 초과, 2 = 입력 오류 또는 측정 누락.
"""
import argparse
import csv
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "art"))
import hero_spec as spec  # noqa: E402
from rig_sources import RUN_DIRS  # noqa: E402

MOTIONS = ("idle", "run", "attack")
PARTS = {"mage": ("hat", "braid"), "swordsman": ("hair", "cape")}
BASE = ("down_right", "idle", 0)
LABELS = {
    "mage": "마법사", "swordsman": "검사", "idle": "대기", "run": "달리기", "attack": "공격",
    "hat": "모자", "braid": "땋은 머리", "hair": "머리카락", "cape": "망토",
    "down_right": "오른쪽 아래", "down": "아래", "down_left": "왼쪽 아래", "left": "왼쪽",
    "up_left": "왼쪽 위", "up": "위", "up_right": "오른쪽 위", "right": "오른쪽",
}


def colours(cls: str, cell: np.ndarray) -> dict[str, np.ndarray]:
    """투명한 가장자리와 외곽선을 피한다. 높이 띠로 같은 갈색의 머리와 장화 등을 구분한다."""
    ys, xs = np.nonzero(cell[:, :, 3] >= 250)
    if not len(ys):
        raise ValueError("빈 장")
    lab = spec.to_lab(cell[ys, xs, :3])
    light, a, b = lab.T
    if cls == "mage":
        head = (a > 14) & (b < 13) & (light > 24)
    else:
        head = (a > 10) & (b > 18) & (light > 26) & (light < 74)
    # 한두 픽셀의 장식이 기준선을 옮기지 않게 머리색이 한 줄에 8px 이상인 첫 줄을 쓴다.
    rows = np.flatnonzero(np.bincount(ys[head]) >= 8)
    if not len(rows):
        return {}
    # 512px 촬영 칸에서 대기 자세의 모자/머리 꼭대기부터 발까지 약 275px.
    y = (ys - rows[0]) / (275 * cell.shape[0] / 512)
    if cls == "mage":
        masks = {
            "hat": head & (y < 0.30),
            "braid": (y > 0.38) & (y < 0.78) & (a > 29) & (b > 15) & (b < 41) & (light > 35) & (light < 80),
        }
    else:
        masks = {
            "hair": head & (y < 0.30),
            "cape": (y > 0.28) & (b < -3) & (a > -14) & (a < 7) & (light > 25) & (light < 71),
        }
    # 일부가 가려진 자세에서 작은 색 조각만으로 전체 부위의 색을 판정하지 않는다.
    minimum = max(100, round(500 * (cell.shape[0] / 512) ** 2))
    return {part: lab[mask].mean(axis=0, dtype=np.float64) for part, mask in masks.items() if mask.sum() >= minimum}


def read_frames(folder: Path, index: dict, cls: str) -> dict:
    w, h = index["cell_px"]
    frames = {}
    for direction in RUN_DIRS:
        file = f"{cls}_{direction}.png"
        clips = index["files"][file]
        sizes = {}
        for motion in MOTIONS:
            count = len(clips[motion]["duration_sec"])
            samples = clips[motion].get("samples", [1] * count)
            if not count or len(samples) != count or min(samples) < 1:
                raise ValueError(f"{file} {motion} 키별 장 수 오류")
            sizes[motion] = sum(samples)
        total = sum(sizes.values())
        columns = index.get("columns", total)
        rows = (total + columns - 1) // columns
        with Image.open(folder / file) as png:
            if png.mode != "RGBA" or png.size != (columns * w, rows * h):
                raise ValueError(f"{file} RGBA 또는 시트 크기 불일치")
            image = np.asarray(png)
        offset = 0
        for motion in MOTIONS:
            if clips[motion]["start"] != offset:
                raise ValueError(f"{file} {motion} 시작 칸 오류")
            for i in range(sizes[motion]):
                row, col = divmod(offset, columns)
                frames[direction, motion, i] = colours(cls, image[row*h:(row+1)*h, col*w:(col+1)*w])
                offset += 1
    return frames


def check(folder: Path, csv_path: Path | None = None) -> bool:
    if (folder / "strips").is_dir():
        folder = folder / "strips"
    index = json.loads((folder / "index.json").read_text(encoding="utf-8"))
    files = [f"{cls}_{direction}.png" for cls in PARTS for direction in RUN_DIRS]
    absent = [name for name in files if name not in index["files"] or not (folder / name).is_file()]
    if absent:
        raise ValueError("8방향 촬영 누락 (파일 또는 목록) " + ", ".join(absent))
    print(f"기준 down_right idle[0] · 허용 ΔE ≤ {spec.TOL_DE:g} · 동작별 최대 색차 · * 초과 · ! 측정 누락")
    ok = True
    missing = 0
    records = []
    for cls, parts in PARTS.items():
        frames = read_frames(folder, index, cls)
        print(f"\n{cls} · {len(RUN_DIRS)}방향 {len(frames)}장")
        for part in parts:
            ref = frames[BASE].get(part)
            ref_hex = spec.hex_of(ref) if ref is not None else ""
            delta = {k: float(np.linalg.norm(v[part] - ref)) for k, v in frames.items() if ref is not None and part in v}
            if csv_path is not None:
                for key, sample in frames.items():
                    direction, motion, i = key
                    file = f"{cls}_{direction}.png"
                    cell = index["files"][file][motion]["start"] + i
                    measured = spec.hex_of(sample[part]) if part in sample else ""
                    d = delta.get(key)
                    if d is None:
                        status = "기준색 누락" if ref is None else "표본 부족"
                    else:
                        status = "초과" if d > spec.TOL_DE else "통과"
                    records.append([LABELS[cls], LABELS[direction], LABELS[motion], i, LABELS[part],
                                    measured, ref_hex, f"{d:.4f}" if d is not None else "", status, file, cell])
            print(f"{part:<12} {'idle':>8} {'run':>8} {'attack':>8}")
            for direction in RUN_DIRS:
                row = []
                for motion in MOTIONS:
                    keys = [k for k in frames if k[:2] == (direction, motion)]
                    values = [delta[k] for k in keys if k in delta]
                    mark = "!" if len(values) < len(keys) else " "
                    if values:
                        peak = max(values)
                        row.append(f"{peak:6.2f}{'*' if peak > spec.TOL_DE else ' '}{mark}")
                    else:
                        row.append("     --!")
                print(f"{direction:<12} " + " ".join(row))
            missing += len(frames) - len(delta)
            if not delta:
                print(f"  ! {cls} {part} 기준색 누락 · 전 방향 측정 불가")
                continue
            worst = max(delta, key=delta.get)
            fail = sum(d > spec.TOL_DE for d in delta.values())
            ok = ok and not fail
            print(f"  최대 ΔE {delta[worst]:.2f} · {cls}_{worst[0]}.png {worst[1]}[{worst[2]}] "
                  f"{ref_hex} → {spec.hex_of(frames[worst][part])} · 초과(*) {fail}/{len(delta)}장 "
                  f"· 측정 누락(!) {len(frames) - len(delta)}장")
    if csv_path is not None:
        with csv_path.open("w", newline="", encoding="utf-8-sig") as out:
            writer = csv.writer(out)
            writer.writerow(["용사", "방향", "동작", "장 번호(0부터)", "부위", "평균 HEX", "기준 HEX(오른쪽 아래 대기)",
                             "ΔE(CIE76)", "판정", "원본 PNG", "시트 칸(0부터)"])
            writer.writerows(records)
        print(f"CSV {csv_path} · {len(records)}건")
    if missing:
        raise ValueError(f"색차 측정 {missing}건 누락 · ! 표시된 방향과 동작을 확인하세요")
    return ok


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--csv", type=Path, help="부위별 모든 장의 평균색과 기준색, 색차, 판정을 저장할 CSV 경로")
    args = parser.parse_args()
    try:
        sys.exit(0 if check(args.folder, args.csv) else 1)
    except (OSError, KeyError, TypeError, ValueError) as e:
        parser.error(f"방향 촬영 자료를 확인하세요 ({e})")
