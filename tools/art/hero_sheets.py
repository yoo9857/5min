"""맨손 시트를 방향별 몸 프레임과 손 리그로 분리한다. rig_heroes.py process 에서 호출.

motion_sheets.json 각 장 = [몸 중심 x, 주먹 x, 주먹 y, 각도, 선택: 앞뒤].
좌표는 여백을 포함한 시트 원본 px. 주먹을 찍은 연결 성분으로 그림을 골라서
망토 때문에 칸을 넘은 포즈도 자르지 않는다. 순서와 타격 박자는 시트 배치와 독립이다.
"""
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

from hero_run import lock_colours
from hero_spec import load_spec
from rig_sources import ATTACK_BASE, ATTACK_SLOT, RAW, RUN_BASE, RUN_DIRS, RUN_SLOT
from slice_sprites import chroma_key


def _cut(path: Path, clips: dict) -> dict:
    sheet = np.array(chroma_key(Image.open(path), despill=True))
    _, labels, stats, _ = cv2.connectedComponentsWithStats((sheet[:, :, 3] > 20).astype(np.uint8))
    used = set()
    result = {}
    for clip, poses in clips.items():
        images = []
        for axis, hand_x, hand_y, angle, *depth in poses:
            label = labels[hand_y, hand_x]
            if not label or label in used:
                raise ValueError(f"{path.name} {clip}: 주먹 ({hand_x}, {hand_y}) 이 비었거나 다른 장과 이어짐")
            used.add(label)
            x, y, w, h, _ = map(int, stats[label])
            if min(x, y, sheet.shape[1] - x - w, sheet.shape[0] - y - h) <= 0:
                raise ValueError(f"{path.name} {clip}: 원화가 시트 끝에 닿음")
            fig = sheet[y:y+h, x:x+w].copy()
            fig[labels[y:y+h, x:x+w] != label] = 0
            images.append((fig, axis - x, hand_x - x, hand_y - y, angle, depth))
        result[clip] = images
    return result


def merge_sheets(cls: str, meta: dict, rig: dict, out_dir: Path) -> None:
    raw = RAW / f"{cls}_body"
    plan_path = raw / "motion_sheets.json"
    if not plan_path.exists():
        return
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    spec = load_spec(cls)
    palette = np.array([p["lab"] for p in spec["palette"]], np.float32)
    width, height = meta["frame_w"], meta["frame_h"]
    anims = meta["anims"]
    combined = set(meta.get("keep_head", []))
    for file, clips in plan["sheets"].items():
        for clip, images in _cut(raw / file, clips).items():
            motion, direction = clip.split("_", 1)
            name = motion if direction == "down_right" else clip
            if name in anims and max(anims[name]["frames"]) >= RUN_BASE:
                raise ValueError(f"{cls} {name}: 다른 세트와 방향이 겹침")
            if motion == "run":
                base = RUN_BASE + RUN_DIRS.index(direction) * RUN_SLOT
                timing = plan["run"].copy()
                lift = timing.pop("lift")
                timing["loop"] = True
            elif motion == "attack":
                base = ATTACK_BASE + RUN_DIRS.index(direction) * ATTACK_SLOT
                timing = anims["attack"].copy()
                lift = [0] * len(images)
            else:
                raise ValueError(name)
            if len(images) != len(timing["durations"]) or len(images) != len(lift):
                raise ValueError(f"{name}: 프레임 수와 재생 정보 불일치")
            # 한 방향은 모두 같은 배율. 공격은 땅에 발을 붙이고 달리기는 공중 동작만 띄운다.
            scale = spec["height_px"] / max(im[0].shape[0] for im in images)
            numbers = []
            for i, (fig, axis, hx, hy, angle, depth) in enumerate(images):
                w, h = round(fig.shape[1] * scale), round(fig.shape[0] * scale)
                x = round(width / 2 - axis * scale)
                # 공중에서 무릎을 접어 그림이 짧아져도 머리가 아래로 떨어지지 않게 한다.
                extent = spec["height_px"] if lift[i] else h
                y = height - 10 - extent - lift[i]
                if x <= 0 or y <= 0 or x + w >= width or y + h >= height:
                    raise ValueError(f"{name} {i}: 몸 프레임 잘림")
                canvas = Image.new("RGBA", (width, height))
                sprite = Image.fromarray(lock_colours(fig, palette)).resize((w, h), Image.Resampling.LANCZOS)
                canvas.paste(sprite, (x, y))
                n = base + i
                canvas.save(out_dir / f"frame_{n}.png")
                layer = depth[0] if depth else "front"
                rig["frames"][str(n)] = {
                    "main": [round(x + hx * scale, 1), round(y + hy * scale, 1)], "deg": angle,
                    "layer": layer, "tail": depth[1] if len(depth) > 1 else layer,
                }
                numbers.append(n)
            combined.update(numbers)
            anims[name] = {**timing, "frames": numbers}
            print(f"   {file} → {name} {numbers[0]}~{numbers[-1]}")
    # 원래 자세로 돌아오는 마지막 장을 바로 이어지는 대기에도 쓴다.
    for idle, source in plan.get("idle_from", {}).items():
        anims[idle]["frames"] = [anims[source]["frames"][-1]]
    # 방향 세트가 대체한 옛 달리기 · 대기는 게임 폴더에 남기지 않는다. 무장 원본 번호는 유지한다.
    used = {n for anim in anims.values() for n in anim["frames"]}
    for n in set(map(int, rig["frames"])) - used:
        del rig["frames"][str(n)]
        for suffix in ("", "_over"):
            (out_dir / f"frame_{n:02d}{suffix}.png").unlink(missing_ok=True)
    meta["keep_head"] = sorted(combined & used)
    meta["frame_count"] = len(used)
