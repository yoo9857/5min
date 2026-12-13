"""용사 달리기 (docs/DESIGN_HERO_EQUIP.md 10장): 한 걸음 시트 + 다리 좌우 · 빈 팔을 바꾼 시트 → 두 걸음 한 바퀴.

  python tools/art/hero_run.py sheet   <class> <방향>    # 한 걸음 6장 시트 생성 → art/sprites/raw/<class>_body/run_<방향>_a.png
  python tools/art/hero_run.py swap    <class> <방향>    # 그 시트에서 다리 앞뒤 · 빈 팔을 바꿔 고쳐 그림 → run_<방향>_b.png
  python tools/art/hero_run.py build   <class> [방향…]   # 시트 → 프레임 · 리그 · 검수 → art/sprites/<class>_run/<방향>/ (frame_NN.png · run.json)
  python tools/art/hero_run.py preview <class> <방향>    # 그 용사의 무기마다 입혀 본 모습 → art/build/run_<class>_<방향>.png · _<무기>.webp
  다음: python tools/art/rig_heroes.py process <class>   # 검수를 통과한 달리기를 몸 세트에 합친다 (애니메이션 run · run_<방향>)

왜 이렇게 만드나 (2026-12 시범에서 겪은 것):
- 무기는 시트에 그리되 전체를 색 열쇠(body_prompts.json run.key)로 칠하게 한다. 그 색을 골라내 원래 무기 자리 · 각도를 읽고(rig_heroes.fit_weapon) 지운다
  → 프레임마다 "무기 지운 그림"을 따로 생성하지 않는다. 가는 막대를 쥐게 하면 쥔 손이 바뀌거나 양손에 그려졌다.
- AI 에게 "좌우를 바꿔 한 걸음 더"를 시키면 둘째 걸음이 틀어진다 → 한 걸음만 그리고, 둘째 걸음은 그 시트에서 다리 앞뒤 · 빈 팔만 고쳐 그리게 한다(swap). 팔만 바꾸면 같은 발만 앞으로 나간다.
- whole_poses가 있으면 A · B 시트의 온전한 자세를 골라 쓴다. 두 그림의 팔다리 윤곽이 겹치지 않는다.
- 그 밖에는 첫 걸음에 바뀐 다리 · 팔 부분만 겹쳐 둘째 걸음을 만든다(merge_arm).
- head를 지정한 방향만 대기와 같은 대표 머리를 씌운다(rig frames.N.head). 색은 규격색으로 고정(hero_spec).
- 같은 손 모양인데 장마다 무기 앞뒤 판정 · 주먹 범위가 다르면 손잡이 끝이 생겼다 사라진다 → 달리기 전체에서 하나로.
"""
import argparse, hashlib, json, math, subprocess, sys
from collections import Counter
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
sys.path.insert(0, str(Path(__file__).resolve().parent))
import hero_spec as H  # noqa: E402
import rig_heroes as R  # noqa: E402
from slice_sprites import chroma_key  # noqa: E402

ROOT = R.ROOT
from rig_sources import RUN_DIRS as DIRS  # noqa: E402 — 방향 순서 = 몸 세트에 합칠 때의 번호 자리
## 시트 한 장의 그림 수 · 줄 수 (한 걸음)
STEP = 6
# 걸음 안에서 게임에 안 쓰는 장: 낮아짐(1) = 디딤과 거의 같은 자세, 내딛기(5) = 다음 걸음 디딤과 같은 자세 → 걸음당 4장(디딤 · 지나감 · 박차기 · 뻗기), 한 바퀴 8장
DROP_IN_STEP = (1, STEP - 1)
ISLAND_SHARE = 0.05  # 몸 덩어리 대비 이보다 작은 떨어진 조각은 지운다 (↙ 망토 끝이 150~520px 로 끊겨 떠 있었다)
ROWS = 2
## 색 열쇠로 볼 픽셀: 열쇠색과의 RGB 거리 이하, 또는 (열쇠색의 센 채널 − 약한 채널)이 이 값 이상 (가장자리의 탁한 열쇠색). 가장자리까지 넓힐 픽셀
KEY_DIST = 95
KEY_EDGE = 70
KEY_GROW = 7
## 발밑에 그려진 그림자 · 초록 잔여: 초록이 다른 채널보다 이만큼 세면 배경
GREEN_OVER = 30
## 놓기: 머리 너비를 재는 위 띠(키 비율), 발이 땅에서 뜰 수 있는 최대(px — 다리를 뻗는 장은 뜬다)
HEAD_BAND = 0.3
## 둘째 걸음 검수에서 상체로 보는 위쪽 비율 · 다리로 보는 아래쪽 비율 (키 기준)
UPPER_SHARE = 0.55
HEAD_K_TOL = 0.12  # 머리 폭으로 잰 배율이 키로 잰 배율과 이만큼 넘게 다르면 키를 쓴다
LEG_SHARE = 0.3
## 대표 머리 밖 그 장의 머리카락을 지울 때 머리카락 색으로 보는 거리 (Lab ΔE, 대표 머리 윗부분 중앙값 기준)
HAIR_DE = 30.0
MAX_FLOAT = 40
## 팔 합치기: 같은 자리로 보는 색 차이(ΔE) · 바뀐 것으로 보는 색 차이 · 바뀐 덩어리 최소 넓이(px) · 경계를 섞는 폭(px)
ARM_SAME_DE = 14.0
ARM_CHANGED_DE = 20.0
ARM_MIN_AREA = 250
ARM_FEATHER = 3.5
## 무기 지운 자리: 무기 둘레 이 거리(px) 안의 가는 선 · 작은 조각(px 넓이 미만)은 무기 테두리 찌꺼기, 둘레가 이 비율 이상 몸인 구멍만 메운다
REMNANT_NEAR = 25
REMNANT_AREA = 40
FILL_RING = 0.6
## 손잡이 끝이 원래 그림에서 보였다고 볼 픽셀 수 (주먹 뒤로 이 거리(px) 넘어선 무기 픽셀)
TAIL_BEYOND = 12
TAIL_SEEN = 40
## 장별 보여주는 시간 = 다음 장까지의 변화량에 비례 (이 범위로 자름) — 움직임 속도를 고르게
DURATION_RANGE = (0.7, 1.45)
## 검수 기준 (하나라도 넘으면 탈락 — 몸 세트에 합치지 않는다)
QA = {
    "weapon_iou_min": 0.7,       # 무기 맞춤 (색 열쇠 자리 ↔ 기본 무기 그림 겹침)
    "head_score_min": 0.9,       # 대표 머리 맞춤
    "head_bob_max": 14,          # 머리 꼭대기 높이 범위 (px)
    "bob_repeat_max": 4,         # 첫 걸음 ↔ 둘째 걸음 같은 장의 머리 높이 차 (px) — 두 걸음의 오르내림 박자가 같아야 (자연스러운 ↘ 는 1)
    "colour_drift_max": 3.0,     # 장 사이 부위 색 흔들림 (ΔE)
    "spec_de_max": H.TOL_DE,     # 규격색 대비 (ΔE)
    "change_max": 40,            # 앞 장과 다른 픽셀 (%)
    "pair_diff_max": 30,         # 첫 걸음 ↔ 둘째 걸음 같은 장의 상체(위 UPPER_SHARE) 차이 (%) 가장 큰 장 — 넘으면 다른 사람 그림
    "upper_vary_min": 3,         # 같은 상체 차이의 중앙값 — 0~2 면 둘째 걸음 상체가 첫 걸음을 베낀 것. 망토는 차분하게 뒤로 흘러야 해서(자연스러운 ↘ 가 8) 크게 요구하지 않는다
    "leg_swap_min": 15,          # 첫 걸음 ↔ 둘째 걸음 같은 장의 다리(아래 LEG_SHARE) 차이 (%) — 작으면 다리가 안 바뀌어 같은 발만 앞으로 나간다
    "key_left_max": 10,          # 남은 열쇠색 픽셀
    "hand_step_max": 26,         # 이웃 장 사이 무기 손 자리 이동 (px) — 손이 순간이동하면 무기가 다른 손으로 넘어간 것
    "height_min": 0.9,           # 달리는 몸 키 ÷ 그 방향 대기 키 (중앙값) — 방향마다 캐릭터 크기가 달라 보이면 안 된다
    "height_max": 1.12,
    "fist_span_min": 16,         # 무기 축을 따라 잰 주먹 길이 (px, 양쪽 합) — 작으면 주먹이 열쇠색 손잡이와 함께 지워져 손잡이가 통째로 드러난 것
}


def plan_of(cls: str) -> dict:
    return json.loads(R.PROMPTS.read_text(encoding="utf-8"))[cls]["run"]


def sheet_path(cls: str, direction: str, part: str) -> Path:
    return R.RAW / f"{cls}_body" / f"run_{direction}_{part}.png"


def out_dir(cls: str, direction: str) -> Path:
    return R.SPRITES / f"{cls}_run" / direction


def ref_frame(cls: str, direction: str) -> np.ndarray:
    """그 방향 대기 그림 (무기만 지운 것, 머리 있음) — 크기 · 자리 기준"""
    anims = R.armed_meta(cls)["anims"]
    name = "idle" if direction == "down_right" else f"idle_{direction}"
    if name not in anims:
        sys.exit(f"{cls}: '{name}' 대기 그림이 없다 → 먼저 방향 대기 (rig_heroes.py directions · idle-dirs)")
    return R.with_head_frames(cls)[int(anims[name]["frames"][0])]


def prompt_of(cls: str, direction: str) -> str:
    plan = plan_of(cls)
    d = plan["dirs"][direction]
    fields = {k: v for k, v in d.items() if k != "head"}
    return plan["sheet"].format(who=plan["who"], cloth=plan["cloth"], weapon=plan["weapon"], key=plan["key"], key_name=plan["key_name"], **fields) + " " + H.spec_text(cls)


def sheet(cls: str, direction: str) -> None:
    out = sheet_path(cls, direction, "a")
    if out.exists():
        sys.exit(f"이미 있음: {out.relative_to(ROOT)} (다시 뽑으려면 지운다)")
    anims = R.armed_meta(cls)["anims"]
    name = "idle" if direction == "down_right" else f"idle_{direction}"
    ref = R._motion_ref(cls, [int(anims[name]["frames"][0])])
    cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), prompt_of(cls, direction), "--kind", "sprites", "--style", "char",
           "--aspect", "landscape", "--ref", str(ref)]
    # 움직임 기준: 자연스럽다고 확인된 방향의 시트를 둘째 그림으로 — 보폭 · 머리 높낮이 · 망토 흐름을 장마다 따라 그리게
    mref = plan_of(cls).get("motion_ref")
    if mref and mref != direction and sheet_path(cls, mref, "a").exists():
        cmd[3] += " " + plan_of(cls)["motion_ref_text"]
        cmd += ["--ref", str(sheet_path(cls, mref, "a"))]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    print((r.stdout or r.stderr).strip())


def swap(cls: str, direction: str) -> None:
    src, out = sheet_path(cls, direction, "a"), sheet_path(cls, direction, "b")
    if not src.exists():
        sys.exit(f"첫 걸음 시트 없음 → hero_run.py sheet {cls} {direction}")
    if out.exists():
        sys.exit(f"이미 있음: {out.relative_to(ROOT)} (다시 뽑으려면 지운다)")
    plan = plan_of(cls)
    prompt = plan["arm_swap"].format(weapon=plan["weapon"], cloth=plan["cloth"]) + " " + H.spec_text(cls)
    cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), prompt, "--kind", "edit",
           "--aspect", "landscape", "--ref", str(src)]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    print((r.stdout or r.stderr).strip())


def key_mask(raw: np.ndarray, key: str, grow: bool = True) -> np.ndarray:
    """색 열쇠 픽셀 (시트 원본 RGB). 선명한 열쇠색 + 가장자리의 탁한 열쇠색. grow 면 KEY_GROW 만큼 넓힌다 (지울 자리), 아니면 그 픽셀만 (남은 것 세기)"""
    k = np.array([int(key[i:i + 2], 16) for i in (1, 3, 5)], int)
    strong, weak = [c for c in range(3) if k[c] >= 128], [c for c in range(3) if k[c] < 128]
    m = np.linalg.norm(raw - k, axis=2) < KEY_DIST
    if strong and weak:
        m |= (raw[:, :, strong].min(axis=2) - raw[:, :, weak].max(axis=2)) > KEY_EDGE
    return cv2.dilate(m.astype(np.uint8), np.ones((KEY_GROW, KEY_GROW), np.uint8)) > 0 if grow else m


def key_clash(cls: str, key: str) -> list[str]:
    """열쇠색이 캐릭터 규격색과 겹치나 (겹치면 몸까지 무기로 지워진다) — 겹치는 부위 이름"""
    spec = H.load_spec(cls)
    out = []
    for p in spec["palette"]:
        rgb = np.array([[[int(p["hex"][i:i + 2], 16) for i in (1, 3, 5)]]], int)
        if p["share"] >= H.MAJOR_SHARE and key_mask(rgb, key, False)[0, 0]:
            out.append(p["name"] or p["hex"])
    return out


def slice_sheet(path: Path, key: str, count: int = STEP, rows: int = ROWS) -> list[tuple[np.ndarray, np.ndarray, int]]:
    """시트 → (그림 RGBA, 열쇠 마스크, 시트에서의 바닥 y) count 개, 줄 우선 · 왼→오 (공격 시트 hero_attack.py 도 쓴다)"""
    sheet_img = np.array(chroma_key(Image.open(path), despill=True).convert("RGBA"))
    raw = np.array(Image.open(path).convert("RGB")).astype(int)
    rod = key_mask(raw, key)
    shadow = (raw[:, :, 1] > raw[:, :, 0] + GREEN_OVER) & (raw[:, :, 1] > raw[:, :, 2] + GREEN_OVER) & ~rod
    sheet_img[:, :, 3] = np.where(shadow, 0, sheet_img[:, :, 3])
    alpha = (sheet_img[:, :, 3] > 40) | rod
    n, _, stats, _ = cv2.connectedComponentsWithStats(cv2.dilate(alpha.astype(np.uint8), np.ones((9, 9), np.uint8)), 8)
    if n - 1 < count:
        sys.exit(f"{path.name}: 그림이 {n - 1}개뿐 (필요 {count}) — 시트를 다시 뽑는다")
    boxes = [stats[i][:4] for _, i in sorted([(stats[i][4], i) for i in range(1, n)], reverse=True)[:count]]
    h = sheet_img.shape[0]
    boxes.sort(key=lambda b: ((b[1] + b[3] / 2) // (h / rows), b[0]))
    return [(sheet_img[y:y + bh, x:x + bw].copy(), rod[y:y + bh, x:x + bw], int(y + bh)) for (x, y, bw, bh) in boxes]


def _head_w(a: np.ndarray, band: int) -> int:
    ys, xs = np.nonzero(a)
    sel = xs[ys < ys.min() + band]
    return int(sel.max() - sel.min() + 1)


def _put(ref: np.ndarray, big: np.ndarray, rb: np.ndarray, x0: int, y0: int) -> tuple[np.ndarray, np.ndarray]:
    canvas, rodc = np.zeros_like(ref), np.zeros(ref.shape[:2], bool)
    h, w = big.shape[:2]
    ys0, ys1, xs0, xs1 = max(0, y0), min(canvas.shape[0], y0 + h), max(0, x0), min(canvas.shape[1], x0 + w)
    canvas[ys0:ys1, xs0:xs1] = big[ys0 - y0:ys1 - y0, xs0 - x0:xs1 - x0]
    rodc[ys0:ys1, xs0:xs1] = rb[ys0 - y0:ys1 - y0, xs0 - x0:xs1 - x0]
    return canvas, rodc


def _scaled(fig: np.ndarray, r: np.ndarray, k: float) -> tuple[np.ndarray, np.ndarray]:
    big = cv2.resize(fig, None, fx=k, fy=k, interpolation=cv2.INTER_AREA if k < 1 else cv2.INTER_CUBIC)
    return big, cv2.resize(r.astype(np.uint8), (big.shape[1], big.shape[0]), interpolation=cv2.INTER_NEAREST) > 0


def _band_diff(a: np.ndarray, b: np.ndarray, lo: float, hi: float) -> float:
    """두 실루엣의 차이 (%) — a 의 키를 기준으로 위에서 lo~hi 비율 구간만"""
    ys = np.nonzero(a.any(axis=1))[0]
    y0, y1 = ys.min() + int((ys.max() - ys.min()) * lo), ys.min() + int((ys.max() - ys.min()) * hi) + 1
    return 100.0 * (a[y0:y1] ^ b[y0:y1]).sum() / max(1, a[y0:y1].sum())


def _lab(img: np.ndarray) -> np.ndarray:
    return cv2.cvtColor(img[:, :, :3].astype(np.float32) / 255.0, cv2.COLOR_RGB2LAB)


def lock_colours(img: np.ndarray, centers: np.ndarray) -> np.ndarray:
    """부위마다 평균 색을 규격색으로 (hero_spec lock 과 같은 식) — 달리기 그림이 대기 그림과 같은 색이 되게"""
    mask, lab = H.opaque_lab(img)
    idx, dist = H.assign(lab, centers)
    out = lab.copy()
    for k in range(len(centers)):
        sel = idx == k
        if sel.sum() < 30:
            continue
        w = np.clip(1.0 - dist[sel] / H.LOCK_RADIUS, 0.0, 1.0)[:, None]
        out[sel] = lab[sel] + (centers[k] - lab[sel].mean(axis=0)) * w
    res = img.copy()
    res[:, :, :3][mask] = H.to_rgb(out)
    return res


def merge_arm(a_img: np.ndarray, b_img: np.ndarray, rod: np.ndarray) -> np.ndarray:
    """둘째 걸음 = 첫 걸음 그림 그대로 + 바뀐 팔 부분만 둘째 시트에서 (색은 첫 걸음에 맞추고 경계는 섞는다)"""
    aa, ab = a_img[:, :, 3] > 128, b_img[:, :, 3] > 128
    both = aa & ab
    la, lb = _lab(a_img), _lab(b_img)
    same = both & (np.linalg.norm(la - lb, axis=2) < ARM_SAME_DE)
    for ch in range(3):
        lb[:, :, ch] = (lb[:, :, ch] - lb[:, :, ch][same].mean()) * (la[:, :, ch][same].std() / max(1e-3, lb[:, :, ch][same].std())) + la[:, :, ch][same].mean()
    bc = b_img.copy()
    bc[:, :, :3] = np.clip(cv2.cvtColor(lb, cv2.COLOR_LAB2RGB) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    near = cv2.dilate(rod.astype(np.uint8), np.ones((9, 9), np.uint8)) > 0
    changed = ((both & (np.linalg.norm(la - lb, axis=2) > ARM_CHANGED_DE)) | (aa ^ ab)) & ~near
    # 옛 팔과 새 팔이 같은 색(장갑)으로 겹치면 테두리만 바뀐 곳으로 잡힌다 → 테두리로 닫힌 안쪽도 채워야 옛 주먹이 남지 않는다
    changed = cv2.morphologyEx(changed.astype(np.uint8), cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))
    outside = changed.copy()
    cv2.floodFill(outside, np.zeros((outside.shape[0] + 2, outside.shape[1] + 2), np.uint8), (0, 0), 1)
    changed = cv2.morphologyEx(changed | (1 - outside), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    n, comp, stats, _ = cv2.connectedComponentsWithStats(changed, 8)
    keep = np.zeros(changed.shape, bool)
    for j in range(1, n):
        if stats[j][4] >= ARM_MIN_AREA:
            keep |= comp == j
    keep = cv2.morphologyEx(keep.astype(np.uint8), cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (27, 27)))
    keep = cv2.dilate(keep, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (15, 15))) > 0
    w = np.where(near, 0.0, cv2.GaussianBlur(keep.astype(np.float32), (0, 0), ARM_FEATHER))[:, :, None]
    pa = a_img[:, :, :3].astype(np.float32) * (a_img[:, :, 3:4] / 255.0)
    pb = bc[:, :, :3].astype(np.float32) * (bc[:, :, 3:4] / 255.0)
    al = a_img[:, :, 3:4].astype(np.float32) * (1 - w) + bc[:, :, 3:4].astype(np.float32) * w
    rgb = (pa * (1 - w) + pb * w) / np.maximum(al / 255.0, 1e-3)
    return np.concatenate([np.clip(rgb + 0.5, 0, 255), np.clip(al + 0.5, 0, 255)], axis=2).astype(np.uint8)


def remove_weapon(canvas: np.ndarray, rod: np.ndarray, key: str) -> np.ndarray:
    """색 열쇠 무기를 지운 몸: 무기 테두리 찌꺼기는 지우고, 무기가 몸 위에 있던 자리(둘레가 대부분 몸인 구멍)만 메운다 (날처럼 몸 밖인 곳은 투명)"""
    body = canvas.copy()
    a = (body[:, :, 3] > 128) & ~rod
    near = cv2.dilate(rod.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (REMNANT_NEAR, REMNANT_NEAR))) > 0
    a = np.where(near, cv2.morphologyEx(a.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)) > 0, a)
    n, comp, stats, _ = cv2.connectedComponentsWithStats((a & near).astype(np.uint8), 8)
    for j in range(1, n):
        if stats[j][4] < REMNANT_AREA:
            a = a & (comp != j)
    fill = np.zeros(a.shape, bool)
    n, comp, _, _ = cv2.connectedComponentsWithStats((rod & ~a).astype(np.uint8), 8)
    for j in range(1, n):
        hole = comp == j
        ring = (cv2.dilate(hole.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0) & ~hole
        if ring.sum() and (a & ring).sum() / ring.sum() > FILL_RING:
            fill |= hole
    gone = near & ~a & (body[:, :, 3] > 0)
    rgb = cv2.inpaint(body[:, :, :3].copy(), (fill | gone).astype(np.uint8) * 255, 5, cv2.INPAINT_TELEA)
    body[:, :, :3] = np.where(fill[:, :, None], rgb, body[:, :, :3])
    body[:, :, 3] = np.where(fill, 255, np.where(near & ~a, 0, np.where(rod, 0, body[:, :, 3])))
    left = key_mask(body[:, :, :3].astype(int), key, False) & (body[:, :, 3] > 40)
    if left.any():
        left = cv2.dilate(left.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
        inner = left & (cv2.erode((body[:, :, 3] > 128).astype(np.uint8), np.ones((5, 5), np.uint8)) > 0)
        rgb = cv2.inpaint(body[:, :, :3].copy(), inner.astype(np.uint8) * 255, 3, cv2.INPAINT_TELEA)
        body[:, :, :3] = np.where(inner[:, :, None], rgb, body[:, :, :3])
        body[:, :, 3] = np.where(left & ~inner, 0, body[:, :, 3])
    return body


def fit_head(body: np.ndarray, head: np.ndarray, anchor: list[float]) -> dict:
    """대표 머리를 그 장의 머리 자리에 맞춘다 (본뜨기 맞춤) + 대표 머리 밖으로 삐져나온 그 장의 머리카락은 지운다 → rig head 항목"""
    alpha = (head[:, :, 3] > 128).astype(np.uint8)
    top = int(np.nonzero(body[:, :, 3] > 128)[0].min())
    y0, y1 = max(0, top - 30), min(body.shape[0], top + head.shape[0] + 70)
    res = cv2.matchTemplate(body[y0:y1, :, :3], head[:, :, :3], cv2.TM_CCORR_NORMED, mask=alpha)
    res[~np.isfinite(res)] = 0
    _, score, _, loc = cv2.minMaxLoc(res)
    hx, hy = int(loc[0]), int(loc[1] + y0)
    m = np.zeros(body.shape[:2], bool)
    m[hy:hy + head.shape[0], hx:hx + head.shape[1]] = head[:, :, 3] > 128
    zone = (cv2.dilate(m.astype(np.uint8), np.ones((17, 17), np.uint8)) > 0) & (np.arange(body.shape[0])[:, None] < hy + anchor[1] - 35)
    # 지우는 건 머리카락 색만 — 머리 뒤로 올라온 망토 · 모자 같은 다른 부위까지 깎지 않게
    top_rows = head[: max(1, int(head.shape[0] * HEAD_BAND))]
    hair = np.median(_lab(top_rows)[top_rows[:, :, 3] > 128], axis=0)
    hairish = np.linalg.norm(_lab(body) - hair, axis=2) < HAIR_DE
    body[:, :, 3] = np.where(zone & ~m & hairish, 0, body[:, :, 3])
    return {"main": [round(hx + anchor[0], 1), round(hy + anchor[1], 1)], "deg": 0.0, "scale": 1.0, "score": round(float(score), 3)}


def _drop_islands(body: np.ndarray) -> np.ndarray:
    """몸에서 떨어져 떠 있는 조각(끊긴 망토 끝 등, 가장 큰 덩어리의 ISLAND_SHARE 미만)을 지운다"""
    a = (body[:, :, 3] > 20).astype(np.uint8)
    n, comp, stats, _ = cv2.connectedComponentsWithStats(a, 8)
    if n <= 2:
        return body
    big = stats[1:, 4].max()
    out = body.copy()
    for j in range(1, n):
        if stats[j][4] < big * ISLAND_SHARE:
            out[comp == j, 3] = 0
    return out


def _changes(opaque: list[np.ndarray]) -> np.ndarray:
    """다음 자세와 다른 실루엣 비율(%). 마지막 장은 처음과 비교한다."""
    return np.array([100.0 * (a ^ opaque[(i + 1) % len(opaque)]).sum() / a.sum() for i, a in enumerate(opaque)])


def _durations(bodies: list[np.ndarray]) -> list[float]:
    """실제로 재생할 장끼리 비교하고, 양발의 같은 단계에 같은 시간을 준다."""
    change = _changes([b[:, :, 3] > 128 for b in bodies])
    if not change.any():
        raise ValueError("달리기 자세에 변화가 없음")
    weights = np.clip(change / change.mean(), *DURATION_RANGE).reshape(2, -1).mean(axis=0)
    # 장마다 반올림하면 한 걸음의 합이 달라진다. 누적 시각을 반올림해 양쪽 모두 정확히 STEP으로 맞춘다.
    ends = np.rint(weights.cumsum() * (100 * STEP / weights.sum()))
    return (np.diff(ends, prepend=0) / 100).tolist() * 2


def build(cls: str, direction: str) -> bool:
    plan = plan_of(cls)
    key = plan["key"]
    clash = key_clash(cls, key)
    if clash:
        sys.exit(f"{cls}: 색 열쇠 {key} 가 캐릭터 색과 겹친다 {clash} → body_prompts.json run.key 를 다른 색으로")
    pa, pb = sheet_path(cls, direction, "a"), sheet_path(cls, direction, "b")
    if not pa.exists() or not pb.exists():
        sys.exit(f"시트 없음 → hero_run.py sheet {cls} {direction} · swap {cls} {direction}")
    ref = ref_frame(cls, direction)
    ys = np.nonzero(ref[:, :, 3] > 128)[0]
    ref_h, feet = int(ys.max() - ys.min() + 1), int(ys.max())
    ref_hw = _head_w(ref[:, :, 3] > 128, int(ref_h * HEAD_BAND))
    figs_a = slice_sheet(pa, key)
    est = float(np.median([np.ptp(np.nonzero((f[:, :, 3] > 128) & ~r)[0]) + 1 for f, r, _ in figs_a]))
    k = float(np.median([ref_hw / _head_w((f[:, :, 3] > 128) & ~r, int(ref_h * HEAD_BAND / (ref_h / est))) for f, r, _ in figs_a]))
    k_h = ref_h / est
    if abs(k / k_h - 1.0) > HEAD_K_TOL:  # 머리 폭 재기가 빗나감 (비스듬한 방향) → 키로 맞춘다
        print(f"   배율: 머리 폭 {k:.3f} 가 키 {k_h:.3f} 와 {abs(k / k_h - 1) * 100:.0f}% 달라 키를 쓴다")
        k = k_h
    cols = STEP // ROWS
    ground = {row: max(b for _, _, b in figs_a[row * cols:row * cols + cols]) for row in range(ROWS)}
    canv, rods = [], []
    for i, (fig, r, bottom) in enumerate(figs_a):
        big, rb = _scaled(fig, r, k)
        bare = big.copy()
        bare[:, :, 3] = np.where(rb, 0, bare[:, :, 3])
        placed, _ = R.place_like(bare, ref)
        py, px = np.nonzero(placed[:, :, 3] > 128)
        sy, sx = np.nonzero(bare[:, :, 3] > 128)
        lift = min(int(round((ground[i // cols] - bottom) * k)), MAX_FLOAT)
        c, rc = _put(ref, big, rb, int(px.min() - sx.min()), int(py.min() - sy.min()) - lift)
        canv.append(c)
        rods.append(rc)
    d = plan["dirs"][direction]
    whole = d.get("whole_poses")
    if whole is not None:
        if (len(whole) != 2 * (STEP - len(DROP_IN_STEP)) or len(set(whole)) != len(whole)
                or not all(isinstance(i, int) and 0 <= i < 2 * STEP for i in whole)):
            raise ValueError(f"{cls} {direction}: whole_poses 순서 오류")
    pair_iou = []
    for i, (fig, r, _) in enumerate(slice_sheet(pb, key)):
        big, rb = _scaled(fig, r, k)
        bare = big.copy()
        bare[:, :, 3] = np.where(rb, 0, bare[:, :, 3])
        placed, _ = R.place_like(bare, ref)
        py, px = np.nonzero(placed[:, :, 3] > 128)
        sy, sx = np.nonzero(bare[:, :, 3] > 128)
        x0, y0 = int(px.min() - sx.min()), int(py.min() - sy.min())
        aa = canv[i][:, :, 3] > 128
        small = cv2.resize(aa.astype(np.uint8), None, fx=0.25, fy=0.25, interpolation=cv2.INTER_AREA)
        best = (-1.0, 0, 0)
        for dy in range(-40, 41, 4):
            for dx in range(-40, 41, 4):
                c, _ = _put(ref, big, rb, x0 + dx, y0 + dy)
                s2 = cv2.resize((c[:, :, 3] > 128).astype(np.uint8), None, fx=0.25, fy=0.25, interpolation=cv2.INTER_AREA)
                iou = (small & s2).sum() / max(1, (small | s2).sum())
                if iou > best[0]:
                    best = (iou, dx, dy)
        fine = (-1.0, 0, 0)
        for dy in range(best[2] - 4, best[2] + 5):
            for dx in range(best[1] - 4, best[1] + 5):
                c, _ = _put(ref, big, rb, x0 + dx, y0 + dy)
                iou = (aa & (c[:, :, 3] > 128)).sum() / max(1, (aa | (c[:, :, 3] > 128)).sum())
                if iou > fine[0]:
                    fine = (iou, dx, dy)
        c, rc = _put(ref, big, rb, x0 + fine[1], y0 + fine[2])
        canv.append(c if whole else merge_arm(canv[i], c, rods[i] | rc))
        rods.append(rc if whole else rods[i])
        pair_iou.append(fine[0])
    # A 0~5, B 6~11. 실제 재생할 장만 먼저 추려서 두 걸음과 반복 경계까지 검수한다.
    if whole:
        canv, rods = [canv[i] for i in whole], [rods[i] for i in whole]
    step = len(canv) // 2
    spec = H.load_spec(cls)
    centers = np.array([p["lab"] for p in spec["palette"]], np.float32)
    bodies = [lock_colours(remove_weapon(c, rc, key), centers) for c, rc in zip(canv, rods)]
    if whole:
        # 두 시트의 원색이 조금씩 달라 1차 보정 뒤 남은 부위별 평균색 차이를 한 번 더 줄인다.
        bodies = [lock_colours(b, centers) for b in bodies]
    rig = json.loads((R.SPRITES / f"{cls}_body" / "rig.json").read_text(encoding="utf-8"))
    heads = []
    if d.get("head"):
        hmeta = rig["heads"][d["head"]]
        himg = R.load_rgba(R.SPRITES / f"{cls}_body" / hmeta["file"])
        heads = [dict(fit_head(b, himg, hmeta["anchor"]), variant=d["head"]) for b in bodies]
    st = R.starter_of(cls)
    entry, held = st["entry"], R.held_rgba(st["entry"])
    alpha = held[:, :, 3].astype(np.float32) / 255.0
    fits = [R.fit_weapon(rc, b[:, :, 3], entry, alpha) for rc, b in zip(rods, bodies)]
    med, s_med = float(np.median([f["deg"] for f in fits])), float(np.median([f["s"] for f in fits]))
    fist_px = R.FIST_RATIO * R.content_h(cls)
    frames = []
    for i, (body, rc) in enumerate(zip(bodies, rods)):
        fit = fits[i]
        if abs((fit["deg"] - med + 180) % 360 - 180) > 60:
            fit = R.fit_weapon(rc, body[:, :, 3], entry, alpha, s_med, med)
        meas = R.measure(rc, np.where(rc, 0, body[:, :, 3]).astype(body.dtype), entry, alpha, fit, fist_px)
        th = math.radians(fit["deg"])
        ry, rx = np.nonzero(rc)
        along = (rx - fit["main"][0]) * math.sin(th) - (ry - fit["main"][1]) * math.cos(th)
        f = {"main": [round(float(fit["main"][0]), 1), round(float(fit["main"][1]), 1)], "deg": round(float(fit["deg"]), 1),
             "layer": meas["layer"], "tail": "front" if int((along < -TAIL_BEYOND).sum()) >= TAIL_SEEN else "back", "iou": round(float(fit["iou"]), 2)}
        span = R.fist_span(body, fit["main"], fit["deg"])
        if span is not None:
            f["fist"] = [round(span[0], 1), round(span[1], 1)]
        if heads:
            f["head"] = heads[i]
        frames.append(f)
    for key2 in ("layer", "tail"):
        mode = Counter(f[key2] for f in frames).most_common(1)[0][0]
        for f in frames:
            f[key2] = mode
    spans = np.array([f["fist"] for f in frames if "fist" in f])
    if len(spans):
        for f in frames:
            f["fist"] = [round(float(np.median(spans[:, 0])), 1), round(float(np.median(spans[:, 1])), 1)]
    opaque = [b[:, :, 3] > 128 for b in bodies]
    n = len(opaque)
    major = [j for j, p in enumerate(spec["palette"]) if p["share"] >= H.MAJOR_SHARE]
    means = np.array([[H.measure(np.array(R.layered(b, f, rig.get("heads", {}), R.SPRITES / f"{cls}_body", None)), spec)[j]["mean"] for j in major]
                      for b, f in zip(bodies, frames)])
    tops = [int(np.nonzero(a)[0].min()) for a in opaque]
    hands = [f["main"] for f in frames]
    got = {
        "weapon_iou_min": min(f["iou"] for f in frames),
        "head_score_min": min((h["score"] for h in heads), default=1.0),
        "head_bob_max": max(tops) - min(tops),
        "bob_repeat_max": max(abs(tops[i] - tops[i + step]) for i in range(step)),
        "colour_drift_max": round(float(np.ptp(means, axis=0).max()), 1),
        "spec_de_max": round(float(np.linalg.norm(means - centers[major][None], axis=2).max()), 1),
        "change_max": round(float(_changes(opaque).max())),
        "pair_diff_max": round(max(_band_diff(opaque[i], opaque[i + step], 0.0, UPPER_SHARE) for i in range(step))),
        "upper_vary_min": round(float(np.median([_band_diff(opaque[i], opaque[i + step], 0.0, UPPER_SHARE) for i in range(step)]))),
        "leg_swap_min": round(float(np.median([_band_diff(opaque[i], opaque[i + step], 1.0 - LEG_SHARE, 1.0) for i in range(step)]))),
        "key_left_max": max(int((key_mask(b[:, :, :3].astype(int), key, False) & (b[:, :, 3] > 40)).sum()) for b in bodies),
        "height_min": round(float(np.median([np.ptp(np.nonzero(o)[0]) + 1 for o in opaque])) / ref_h, 2),
        "height_max": round(float(np.median([np.ptp(np.nonzero(o)[0]) + 1 for o in opaque])) / ref_h, 2),
        "fist_span_min": round(sum(frames[0].get("fist", [0.0, 0.0])), 1),
        "hand_step_max": round(max(math.hypot(hands[i][0] - hands[(i + 1) % n][0], hands[i][1] - hands[(i + 1) % n][1]) for i in range(n))),
    }
    # 방향별 검수 예외 (run.dirs.<방향>.qa): 뒷모습은 망토가 등을 덮고 빈 팔이 가려 둘째 걸음 상체가 덜 바뀐다
    qa = {**QA, **plan["dirs"][direction].get("qa", {})}
    # 겹치는 자세(DROP_IN_STEP)는 빼고, 한 바퀴 길이는 그대로
    keep = [i for i in range(n) if whole or i % STEP not in DROP_IN_STEP]
    bodies = [_drop_islands(bodies[i]) for i in keep]
    frames, opaque = [frames[i] for i in keep], [opaque[i] for i in keep]
    dur = _durations(bodies)
    n = len(keep)
    fails = [name for name, limit in qa.items() if (got[name] < limit if name.endswith("_min") else got[name] > limit)]
    out = out_dir(cls, direction)
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("frame_*.png"):
        old.unlink()
    for i, b in enumerate(bodies):
        R.save_rgba(b, out / f"frame_{i:02d}.png")
    for f in frames:
        f.pop("iou")
        if "head" in f:
            f["head"] = {kk: v for kk, v in f["head"].items() if kk != "score"}
    src = hashlib.md5(pa.read_bytes() + pb.read_bytes() + json.dumps(plan, sort_keys=True, ensure_ascii=False).encode()).hexdigest()
    (out / "run.json").write_text(json.dumps({
        "dir": direction, "fps": plan.get("fps", 15), "durations": dur, "frames": frames,
        "floats": [feet - int(np.nonzero(a)[0].max()) for a in opaque], "qa": got, "pass": not fails, "source_md5": src,
    }, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    print(f"{cls} {direction}: 배율 {k:.3f} · 한 바퀴 {sum(1000 / plan.get('fps', 15) * x for x in dur):.0f}ms · 둘째 걸음 겹침 {min(pair_iou):.2f}~{max(pair_iou):.2f}")
    for name, limit in qa.items():
        print(f"  {'!!' if name in fails else 'ok'} {name}: {got[name]} (기준 {'≥' if name.endswith('_min') else '≤'} {limit})")
    print(f"→ {out.relative_to(ROOT)} ({n}장) — " + ("검수 통과. 다음: rig_heroes.py process " + cls if not fails else f"검수 미달 {fails} — 몸 세트에 합치지 않는다"))
    return not fails


def preview(cls: str, direction: str) -> None:
    out = out_dir(cls, direction)
    run = json.loads((out / "run.json").read_text(encoding="utf-8"))
    body_dir = R.SPRITES / f"{cls}_body"
    rig = json.loads((body_dir / "rig.json").read_text(encoding="utf-8"))
    types = {t["id"]: t for t in R.csv_rows("weapon_types")}
    meta = R.weapon_meta()
    bodies = [R.load_rgba(out / f"frame_{i:02d}.png") for i in range(len(run["frames"]))]
    bg = (120, 160, 110)
    build_dir = ROOT / "art/build"
    build_dir.mkdir(parents=True, exist_ok=True)
    rows = []
    for w in [x for x in R.csv_rows("weapons") if x["class"] == cls]:
        e = meta[(w.get("art") or "").strip() or w["id"]]
        s = R.content_h(cls) * float(types[w["type"]]["length"]) * float(w.get("scale") or 1) / (e["end_y"] - e["tip_y"])
        tiles = []
        for b, f in zip(bodies, run["frames"]):
            im = Image.fromarray(np.array(R.layered(b, f, rig.get("heads", {}), body_dir, (e, R.held_rgba(e), s, float(rig["fist"])))), "RGBA")
            c = Image.new("RGBA", im.size, bg + (255,))
            c.alpha_composite(im)
            tiles.append(c.convert("RGB"))
        small = [t.resize((t.width * 2 // 3, t.height * 2 // 3), Image.LANCZOS) for t in tiles]
        small[0].save(build_dir / f"run_{cls}_{direction}_{w['id']}.webp", save_all=True, append_images=small[1:],
                      duration=[int(round(1000 / run["fps"] * x)) for x in run["durations"]], loop=0, lossless=True)
        rows.append(tiles)
    w0, h0 = rows[0][0].size
    half = len(rows[0]) // 2
    sheet_img = Image.new("RGB", (w0 * half, h0 * 2 * len(rows)), bg)
    for r, tiles in enumerate(rows):
        for j, t in enumerate(tiles):
            sheet_img.paste(t, ((j % half) * w0, (r * 2 + j // half) * h0))
    sheet_img.save(build_dir / f"run_{cls}_{direction}.png")
    print(f"→ art/build/run_{cls}_{direction}.png (무기마다 두 줄) · run_{cls}_{direction}_<무기>.webp")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["sheet", "swap", "build", "preview"])
    ap.add_argument("cls")
    ap.add_argument("dirs", nargs="*")
    a = ap.parse_args()
    dirs = a.dirs or ([d.name for d in sorted((R.SPRITES / f"{a.cls}_run").glob("*")) if d.is_dir()] if a.cmd == "build" else [])
    if not dirs:
        sys.exit("방향을 준다 (" + " · ".join(DIRS) + ")")
    for direction in dirs:
        if direction not in DIRS:
            sys.exit(f"모르는 방향 '{direction}' — " + " · ".join(DIRS))
    ok = True
    for direction in dirs:
        if a.cmd == "sheet":
            sheet(a.cls, direction)
        elif a.cmd == "swap":
            swap(a.cls, direction)
        elif a.cmd == "build":
            ok = build(a.cls, direction) and ok
        else:
            preview(a.cls, direction)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
