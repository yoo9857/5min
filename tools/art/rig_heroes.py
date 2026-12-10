"""용사 몸·무기 분리 (docs/DESIGN_HERO_EQUIP.md 3장 "차이로 리깅").

  python tools/art/rig_heroes.py pad      <class>   # 무장 프레임에 머리 위·양옆 여백 (치켜든 주먹·무기 자리). 한 번만, 캐릭터 크기는 json "pad" 로 그대로
  python tools/art/rig_heroes.py recenter <class>   # 프레임마다 머리 가로 위치를 맞춤 (공격 때 옆으로 튀지 않게, 달리기는 살짝 앞으로). 한 번만
  python tools/art/rig_heroes.py sheet    <class>   # 동작 시트(숨쉬기 · 공격 단계) 생성: 무기를 든 채로 → raw/<class>_body/action_sheet.png
  python tools/art/rig_heroes.py extend   <class>   # 동작 시트 → 머리 크기·발 선 맞춰 무장 프레임 frame_06.. 추가 + 애니메이션 표 갱신 (body_prompts.json "extend")
  python tools/art/rig_heroes.py directions <class> # 대기 8방향 시트 생성(규격서 hex · 비율 포함) → art/sprites/<class>_dirs/idle_<방향>.png + 규격 검사 (body_prompts.json "directions")
  python tools/art/rig_heroes.py idle-dirs <class>  # 방향 대기 그림을 무장 프레임에 붙임 (idle_<방향> 애니메이션, 얼굴은 안 뗌) + prepare
  python tools/art/rig_heroes.py redo-dirs <class> --plan <계획>  # 일부 방향만 다시 그린 것(directions --plan)을 붙인 자리에 덮어씀 + prepare
  python tools/art/rig_heroes.py motion   <class>   # 대기 숨쉬기 · 달리기 한 주기 시트 생성 → 무장 프레임 맨 뒤에 추가 + 애니메이션 표 + prepare (body_prompts.json "motion")
  python tools/art/rig_heroes.py fix      <class>   # 손이 틀린 프레임만 다시 그려 덮어쓰기 (body_prompts.json "fix": 시트 지시문 · 바꿀 프레임 번호)
  python tools/art/rig_heroes.py prepare  <class>   # 무장 프레임 → 고쳐 그릴 원본 (art/sprites/raw/<class>_body/src_XX.png + src.json 배치)
  python tools/art/rig_heroes.py generate <class>   # gen_image.py --kind edit 로 무기만 지운 그림 + 착용 샷(pose) 생성 (병렬)
  python tools/art/rig_heroes.py process  <class>   # 맞추기 → 무기 마스크 → 맨손 몸 합성 → 기본 무기 끼워 맞추기 → 검수
                                                    #   → art/sprites/<class>_body/ (frame_XX.png, <class>_body.json, rig.json)
  python tools/art/rig_heroes.py preview  <class>   # 원본 | 맨손 몸 | 기본 무기를 리그로 다시 입힌 모습 → art/build/rig_<class>.png

무장 프레임(art/sprites/<class>/)은 건드리지 않는다: 정답지이자, 리그가 없을 때 게임이 대신 쓰는 그림.
지시문: art/sprites/raw/body_prompts.json. 기본 무기 = weapons.csv 의 starter 행 (그림·이음점은 gen_weapons.py 가 먼저 만든다).
사람이 고친 값은 art/sprites/<class>_body/rig_fix.json (프레임별 키 덮어쓰기) — process 가 지우지 않는다.
"""
import argparse, csv, json, math, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
SPRITES = ROOT / "art/sprites"
RAW = SPRITES / "raw"
WEAPON_META = ROOT / "art/weapons/weapons.json"
PROMPTS = RAW / "body_prompts.json"
BUILD = ROOT / "art/build"
sys.path.insert(0, str(Path(__file__).parent))
from slice_sprites import chroma_key  # noqa: E402

SRC_CANVAS = 1024
SRC_SCALE = 2
## 고쳐 그릴 원본 안에서 프레임이 차지할 최대 크기 (초록 여백을 남긴다)
SRC_FILL = 1000
PARALLEL = 2
## 무장 프레임 여백 (pad): 양옆, 머리 위 — 치켜든 주먹·무기가 잘리지 않게. 발밑(아래)은 늘리지 않는다
PAD_X = 60
PAD_TOP = 160
## 동작 시트 정규화: 얼굴·머리 비교 영역 (대기 프레임 내용의 위쪽 이 비율), 찾을 배율 범위
HEAD_PART = 0.35
SHEET_SCALES = (0.35, 1.6, 60)
## 무기 마스크: 원본과 맨손 그림의 색 차이 기준 (0~441), 가는 어긋남을 지우는 열기 크기, 합성 경계 부드럽게
DIFF_COLOR = 70
OPEN_PX = 5
GROW_PX = 4
FEATHER_PX = 3
## 무기 마스크에 붙은 가는 잔여(열기로 지워진 외곽선 조각)는 이 거리 안이면 같이 지운다
REMNANT_PX = 9
## 지운 자리(마스크 안)의 초록 배경 번짐(주먹 구멍 등)을 투명으로: 초록 - 빨강 이 이만큼 이상. 초록 장갑을 낀 용사가 생기면 이 값을 본다
GREEN_RESIDUE = 40
## 무기 통로: 가장 큰 차이 덩어리의 축에서 이 폭(덩어리 폭 배수) 안만 무기로 본다 — 몸 다른 곳의 그림 어긋남 제외
CORRIDOR_WIDTH = 1.6
## 끼워 맞추기: 끼운 무기가 몸 뒤로 숨는 비율만큼 감점 (안 하면 칼날을 몸 뒤로 숨기고 손잡이를 날 자리에 놓는 뒤집힌 답이 이긴다),
## 무기 본체로 볼 덩어리 크기 (가장 큰 덩어리 대비)
HIDDEN_PENALTY = 0.35
## 손 위치 · 각도는 프레임마다 자유롭게 맞춘 값을 쓴다 (게임 속 무기 크기는 종류 길이로 따로 정하므로). 그 프레임의 무기 크기가
## 용사 전체 중앙값에서 이보다 벗어나면(무기가 많이 가려진 프레임) 중앙값 크기로, 방향은 자유 맞추기를 따라 다시 맞춘다
FREE_SCALE_TOL = 0.35
MAIN_PART = 0.15
## 검수 기준: 기본 무기를 끼워 맞춘 모습과 원래 무기의 겹침
QA_WEAPON_IOU = 0.6
## 주먹 길이(무기 축 방향) = 캐릭터 키(content_h) × 이 값. 손잡이 토막이 이만큼 몸 뒤로 들어간다. 용사마다 rig_fix.json "fist" 로 바꿀 수 있다
FIST_RATIO = 0.075


def frame_paths(cls: str) -> list[Path]:
    return sorted((SPRITES / cls).glob("frame_[0-9][0-9].png"))


def load_rgba(p: Path) -> np.ndarray:
    return np.array(Image.open(p).convert("RGBA"))


def save_rgba(a: np.ndarray, p: Path) -> None:
    p.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(a.astype(np.uint8), "RGBA").save(p)


def content_h(cls: str) -> float:
    """캐릭터 크기 기준 키 = 프레임 높이 − 머리 위 여백 (무기 길이 · 주먹 길이의 기준, 게임의 content_h 와 같음)"""
    meta = armed_meta(cls)
    return float(meta["frame_h"]) - float(meta.get("pad", [0, 0])[1])


def armed_meta(cls: str) -> dict:
    return json.loads((SPRITES / cls / f"{cls}.json").read_text(encoding="utf-8"))


def layouts(cls: str) -> dict:
    """src_XX.png 마다 프레임을 어떻게 놓았나: { "XX": { scale, off: [x, y], pad: [x, y] } } — 생성 그림을 프레임 좌표로 되돌릴 때 쓴다"""
    p = RAW / f"{cls}_body" / "src.json"
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}


def save_layouts(cls: str, data: dict) -> None:
    p = RAW / f"{cls}_body" / "src.json"
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(data, indent="\t"), encoding="utf-8")


def prepare(cls: str, only: list[int]) -> None:
    out = RAW / f"{cls}_body"
    lay = layouts(cls)
    n = 0
    for i, p in enumerate(frame_paths(cls)):
        if only and i not in only:
            continue
        im = Image.open(p).convert("RGBA")
        sc = min(SRC_SCALE, SRC_FILL / max(im.width, im.height))
        big = im.resize((round(im.width * sc), round(im.height * sc)), Image.LANCZOS)
        canvas = Image.new("RGBA", (SRC_CANVAS, SRC_CANVAS), (0, 255, 0, 255))
        off = ((SRC_CANVAS - big.width) // 2, (SRC_CANVAS - big.height) // 2)
        canvas.alpha_composite(big, off)
        out.mkdir(parents=True, exist_ok=True)
        canvas.convert("RGB").save(out / f"src_{i:02d}.png")
        lay[f"{i:02d}"] = {"scale": big.width / im.width, "off": [off[0], off[1]], "pad": [0, 0]}
        n += 1
    save_layouts(cls, lay)
    print(f"prepare {cls}: {n} 장 → {out.relative_to(ROOT)}")


def pad(cls: str) -> None:
    """무장 프레임(+ 이미 만든 맨손 프레임)에 여백. 이미 만든 src 는 옛 배치 + 여백으로 기록 → 생성 그림을 다시 만들 필요 없음"""
    meta = armed_meta(cls)
    if meta.get("pad"):
        print(f"{cls}: 이미 여백 있음 {meta['pad']}")
        return
    w, h = meta["frame_w"], meta["frame_h"]
    lay = layouts(cls)
    for src in sorted((RAW / f"{cls}_body").glob("src_[0-9][0-9].png")):
        key = src.stem[4:]
        lay.setdefault(key, {"scale": SRC_SCALE, "off": [(SRC_CANVAS - w * SRC_SCALE) / 2, (SRC_CANVAS - h * SRC_SCALE) / 2], "pad": [0, 0]})
        lay[key]["pad"] = [PAD_X, PAD_TOP]
    save_layouts(cls, lay)
    for folder in (SPRITES / cls, SPRITES / f"{cls}_body"):
        for f in sorted(folder.glob("frame_[0-9][0-9].png")):
            im = Image.open(f).convert("RGBA")
            if im.size != (w, h):
                continue
            canvas = Image.new("RGBA", (w + 2 * PAD_X, h + PAD_TOP), (0, 0, 0, 0))
            canvas.alpha_composite(im, (PAD_X, PAD_TOP))
            canvas.save(f)
    meta.update({"frame_w": w + 2 * PAD_X, "frame_h": h + PAD_TOP, "pad": [PAD_X, PAD_TOP]})
    (SPRITES / cls / f"{cls}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{cls}: 프레임 {w}x{h} → {w + 2 * PAD_X}x{h + PAD_TOP} (여백 {PAD_X}, 위 {PAD_TOP})")


def _bottom(a: np.ndarray) -> int:
    rows = np.nonzero((a[:, :, 3] > 128).any(1))[0]
    return int(rows.max()) if rows.size else a.shape[0] - 1


def _content_box(a: np.ndarray) -> tuple[int, int, int, int]:
    ys, xs = np.nonzero(a[:, :, 3] > 128)
    return int(ys.min()), int(ys.max()), int(xs.min()), int(xs.max())


def sheet_scale(fig: np.ndarray, ref: np.ndarray) -> tuple[float, float]:
    """시트의 숨쉬기 그림(대기와 실루엣이 거의 같음)으로 시트 배율을 잰다: 배율마다 발 선·가운데를 맞춰 실루엣 겹침이 가장 큰 값. (배율, 겹침)"""
    top, bottom, left, right = _content_box(ref)
    ra = ref[:, :, 3] > 128
    h, w = ra.shape
    best = (0.0, 1.0)
    for k in np.linspace(*SHEET_SCALES):
        small = cv2.resize(fig, None, fx=float(k), fy=float(k), interpolation=cv2.INTER_AREA)
        if small.shape[0] > h or small.shape[1] > w:
            continue
        fa = small[:, :, 3] > 128
        fy0, fy1, fx0, fx1 = _content_box(small)
        for dx in range(-24, 25, 4):
            ox = (left + right) // 2 - (fx0 + fx1) // 2 + dx
            oy = bottom - fy1
            canvas = np.zeros_like(ra)
            y0, x0 = max(0, oy), max(0, ox)
            y1, x1 = min(h, oy + fa.shape[0]), min(w, ox + fa.shape[1])
            if y1 <= y0 or x1 <= x0:
                continue
            canvas[y0:y1, x0:x1] = fa[y0 - oy:y1 - oy, x0 - ox:x1 - ox]
            iou = (canvas & ra).sum() / max(1, (canvas | ra).sum())
            if iou > best[0]:
                best = (float(iou), float(k))
    return best[1], best[0]


def head_offset(fig: np.ndarray, ref: np.ndarray) -> tuple[tuple[int, int], float]:
    """같은 배율의 fig 에서 ref 의 얼굴·머리카락(내용 위쪽 HEAD_PART, 그 줄들의 불투명 가로 범위) 자리를 찾는다. (옮길 양, 점수)"""
    top, bottom, _, _ = _content_box(ref)
    y1 = top + int((bottom - top) * HEAD_PART)
    cols = np.nonzero((ref[top:y1, :, 3] > 128).any(0))[0]
    x0, x1 = int(cols.min()), int(cols.max())
    head = _gray(ref)[top:y1, x0:x1 + 1]
    gg = _gray(fig)
    if gg.shape[0] < head.shape[0] or gg.shape[1] < head.shape[1]:
        return (0, 0), 0.0
    _, val, _, loc = cv2.minMaxLoc(cv2.matchTemplate(gg, head, cv2.TM_CCOEFF_NORMED))
    return (int(loc[0] - x0), int(loc[1] - top)), float(val)


def normalize(fig: np.ndarray, ref: np.ndarray, k: float, head_at: tuple[int, int]) -> np.ndarray:
    """fig 를 k 배 해서 ref 와 같은 캔버스에: 가로는 머리 위치(대기와 같은 자리), 세로는 발 선(가장 아래 픽셀)을 ref 와 같게"""
    h, w = ref.shape[:2]
    small = cv2.resize(fig, None, fx=k, fy=k, interpolation=cv2.INTER_AREA)
    dy = _bottom(ref) - _bottom(small)
    m = np.array([[1.0, 0.0, -head_at[0]], [0.0, 1.0, float(dy)]])
    return cv2.warpAffine(small, m, (w, h), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))


## 머리 맞추기 점수가 이보다 낮으면(머리가 기울어 모양 맞추기가 안 됨) 색으로 머리를 찾는다
HEAD_TRUST = 0.45


def head_center_by_color(fig: np.ndarray, ref: np.ndarray) -> tuple[float, float]:
    """기울어진 머리도 찾는 색 추적: ref 대기 프레임 머리(내용 위쪽 HEAD_PART)의 색 분포(HSV)를 fig 에 비춰,
    머리 크기 상자 안에 그 색이 가장 많이 모인 곳의 가운데. 무기·망토 색은 머리 색과 달라서 끌려가지 않는다."""
    top, bottom, _, _ = _content_box(ref)
    y1 = top + int((bottom - top) * HEAD_PART)
    patch = ref[top:y1]
    mask = (patch[:, :, 3] > 128).astype(np.uint8)
    cols = np.nonzero(mask.any(0))[0]
    hw, hh = int(cols.max() - cols.min() + 1), y1 - top
    hsv_ref = cv2.cvtColor(patch[:, :, :3], cv2.COLOR_RGB2HSV)
    hist = cv2.calcHist([hsv_ref], [0, 1], mask, [30, 32], [0, 180, 0, 256])
    cv2.normalize(hist, hist, 0, 255, cv2.NORM_MINMAX)
    hsv = cv2.cvtColor(fig[:, :, :3], cv2.COLOR_RGB2HSV)
    back = cv2.calcBackProject([hsv], [0, 1], hist, [0, 180, 0, 256], 1).astype(np.float32)
    back[fig[:, :, 3] <= 128] = 0
    dens = cv2.boxFilter(back, -1, (hw, hh), normalize=True, borderType=cv2.BORDER_CONSTANT)
    _, _, _, loc = cv2.minMaxLoc(dens)
    return float(loc[0]), float(loc[1])


def head_offset_color(fig: np.ndarray, ref: np.ndarray) -> tuple[int, int]:
    fx, fy = head_center_by_color(fig, ref)
    rx, ry = head_center_by_color(ref, ref)
    return int(round(fx - rx)), int(round(fy - ry))


def place_like(fig: np.ndarray, ref: np.ndarray) -> tuple[np.ndarray, float]:
    """이미 ref 와 같은 배율인 그림을 ref 캔버스에: 가로는 얼굴·머리 위치(대기와 같은 자리, 모양 맞추기 → 안 되면 색 추적), 세로는 발 선. (그림, 머리 점수)"""
    head_at, v = head_offset(fig, ref)
    if v < HEAD_TRUST:
        head_at = head_offset_color(fig, ref)
    return normalize(fig, ref, 1.0, head_at), v


## 머리 가로 위치 맞추기 (recenter): 달리기는 몸을 앞으로 이만큼 기울인 자리, 그 밖(대기 · 공격 · 착용 샷)은 대기와 같은 자리.
## 자르기 도구가 무기·망토까지 넣은 상자 가운데로 맞춰서 공격 프레임에서 머리가 옆으로 튀던 것을 없앤다. 세로(뛰기 · 웅크리기)는 그대로
RUN_LEAN = 12
RECENTER_TRUST = 0.4


def recenter(cls: str) -> None:
    meta = armed_meta(cls)
    if meta.get("recentered"):
        print(f"{cls}: 이미 맞춤")
        return
    ref = load_rgba(frame_paths(cls)[0])
    run = set(meta["anims"].get("run", {}).get("frames", []))
    lay = layouts(cls)
    for i, f in enumerate(frame_paths(cls)):
        if i == 0:
            continue
        a = load_rgba(f)
        (dx, _), v = head_offset(a, ref)
        if v < RECENTER_TRUST:
            print(f"  {i:02d}: 머리 못 찾음 ({v:.2f}) → 그대로")
            continue
        shift = (RUN_LEAN if i in run else 0) - dx
        _, _, x0, x1 = _content_box(a)
        shift = int(np.clip(shift, -x0, a.shape[1] - 1 - x1))
        m = np.array([[1.0, 0.0, float(shift)], [0.0, 1.0, 0.0]])
        save_rgba(cv2.warpAffine(a, m, (a.shape[1], a.shape[0]), flags=cv2.INTER_NEAREST, borderValue=(0, 0, 0, 0)), f)
        key = f"{i:02d}"
        if key in lay:
            lay[key]["pad"] = [lay[key]["pad"][0] + shift, lay[key]["pad"][1]]
        print(f"  {i:02d}: 머리 {dx:+d} → {dx + shift:+d} (옮김 {shift:+d}, 점수 {v:.2f})")
    save_layouts(cls, lay)
    meta["recentered"] = True
    (SPRITES / cls / f"{cls}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")


def sheet(cls: str) -> None:
    plan = json.loads(PROMPTS.read_text(encoding="utf-8"))[cls]["extend"]
    out = RAW / f"{cls}_body" / "action_sheet.png"
    cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), plan["sheet"], "--kind", "sprites", "--style", "world",
           "--aspect", "landscape", "--ref", str(ROOT / "art/build/style_ref_world.png"), "--ref", str(ROOT / plan["ref"])]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    print((r.stdout or r.stderr).strip())


def fix(cls: str) -> None:
    """손이 틀린 프레임 다시 그리기 (body_prompts.json "fix"): 대기 그림을 첫 칸에 넣은 작은 시트를 뽑아 → 같은 방법으로 크기·자리를 맞춰
    "replace" 의 프레임 번호에 덮어쓴다 → 그 프레임만 prepare. 다음: generate --only <번호들> → process."""
    plan = json.loads(PROMPTS.read_text(encoding="utf-8"))[cls]["fix"]
    out = RAW / f"{cls}_body" / "fix_sheet.png"
    if not out.exists():
        cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), plan["sheet"], "--kind", "sprites", "--style", "world",
               "--aspect", "landscape", "--ref", str(ROOT / "art/build/style_ref_world.png"), "--ref", str(ROOT / plan["ref"])]
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
        print((r.stdout or r.stderr).strip())
        if not out.exists():
            sys.exit("시트 생성 실패")
    from gen_parts import components
    names = plan["frames"]
    figs = components(chroma_key(Image.open(out), despill=True), len(names), rows=plan.get("rows", 1))
    figs = [np.array(f.crop(f.getbbox()).convert("RGBA")) for f in figs]
    ref = load_rgba(frame_paths(cls)[0])
    k, val = sheet_scale(figs[0], ref)
    print(f"  배율 {k:.3f} (대기와 실루엣 겹침 {val:.2f})")
    for name, n in plan["replace"].items():
        fig = figs[names.index(name)]
        placed, v = place_like(cv2.resize(fig, None, fx=k, fy=k, interpolation=cv2.INTER_AREA), ref)
        save_rgba(placed, SPRITES / cls / f"frame_{int(n):02d}.png")
        print(f"  {name} → frame_{int(n):02d}.png (머리 {v:.2f})")
    prepare(cls, [int(n) for n in plan["replace"].values()])


def extend(cls: str) -> None:
    """동작 시트의 그림들을 무장 프레임 frame_NN 으로 (기존 번호 다음부터) + body_prompts.json 의 애니메이션 표로 <class>.json 갱신"""
    from gen_parts import components
    plan = json.loads(PROMPTS.read_text(encoding="utf-8"))[cls]["extend"]
    names = plan["frames"]
    figs = components(chroma_key(Image.open(RAW / f"{cls}_body" / "action_sheet.png"), despill=True), len(names), rows=plan.get("rows", 1))
    figs = [np.array(f.crop(f.getbbox()).convert("RGBA")) for f in figs]
    ref = load_rgba(frame_paths(cls)[0])
    k, val = sheet_scale(figs[0], ref)
    print(f"  배율 {k:.3f} (첫 그림 '{names[0]}' 과 대기 실루엣 겹침 {val:.2f}) — 시트 전체에 같은 배율")
    if val < 0.8:
        print("  !! 첫 그림이 대기 자세와 많이 달라 배율이 불확실 — 시트를 다시 뽑거나 'frames' 첫 칸을 숨쉬기 그림으로")
    meta = armed_meta(cls)
    numbers = {}
    first = len(frame_paths(cls)) if not meta.get("extended") else int(meta["extended"])
    for j, (name, fig) in enumerate(zip(names, figs)):
        out, v = place_like(cv2.resize(fig, None, fx=k, fy=k, interpolation=cv2.INTER_AREA), ref)
        n = first + j
        save_rgba(out, SPRITES / cls / f"frame_{n:02d}.png")
        numbers[name] = n
        print(f"  {name} → frame_{n:02d}.png (머리 {v:.2f})")
    numbers.update({k2: int(v2) for k2, v2 in plan.get("existing", {}).items()})
    anims = meta["anims"]
    for anim, spec in plan["anims"].items():
        entry = {"frames": [numbers[x] for x in spec["frames"]], "fps": spec.get("fps", 8), "loop": spec.get("loop", True)}
        for key in ("durations", "hit"):
            if key in spec:
                entry[key] = spec[key]
        anims[anim] = entry
    meta["extended"] = first
    meta["frame_count"] = first + len(names)
    (SPRITES / cls / f"{cls}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"→ {cls}.json 애니메이션: " + ", ".join(f"{a} {v['frames']}" for a, v in anims.items()))


def _motion_ref(cls: str, numbers: list[int]) -> Path:
    """동작 시트 기준 그림: 무장 프레임 몇 장(대기 · 옛 달리기)을 초록 위에 나란히 — 얼굴 · 옷 · 무기 쥔 손을 그대로 따라 그리게"""
    figs = [Image.open(frame_paths(cls)[n]).convert("RGBA") for n in numbers]
    figs = [f.crop(f.getbbox()) for f in figs]
    gap = 80
    w = sum(f.width for f in figs) + gap * (len(figs) + 1)
    h = max(f.height for f in figs) + gap * 2
    canvas = Image.new("RGBA", (w, h), (0, 255, 0, 255))
    x = gap
    for f in figs:
        canvas.alpha_composite(f, (x, h - gap - f.height))
        x += f.width + gap
    out = ROOT / "art/build" / f"ref_motion_{cls}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out)
    return out


def _move_pose_heads(cls: str, old: int, new: int) -> None:
    """착용 샷(pose) 번호 = 무장 프레임 수 → 프레임을 붙이면 뒤로 밀린다. 이미 만든 pose 의 머리 지우기 재료(head_src · head_gen)를
    새 번호로 옮긴다 (안 옮기면 heads 가 새 무장 프레임에 pose 의 머리 지운 그림을 잘못 쓴다)"""
    raw = RAW / f"{cls}_body"
    for stem in ("head_src", "head_gen", "face_gen"):
        for ext in (".png", ".json"):
            src = raw / f"{stem}_{old:02d}{ext}"
            if src.exists():
                src.rename(raw / f"{stem}_{new:02d}{ext}")
                print(f"  pose 재료 {src.name} → {stem}_{new:02d}{ext}")
            imp = raw / f"{stem}_{old:02d}{ext}.import"
            if imp.exists():
                imp.unlink()


def motion(cls: str) -> None:
    """달리기 동작 보강 (body_prompts.json "motion"): 무장 그림을 기준으로 시트 한 장(첫 칸 = 배율 재기용 대기 + 달리기 한 주기) →
    extend 와 같은 배율 · 자리 맞춤으로 "append" 의 그림만 무장 프레임 맨 뒤에 붙이고 애니메이션 표 갱신 → 새 프레임만 prepare.
    대기는 그림을 늘리지 않는다 (AI 가 거의 같은 그림을 여러 장 그리면 옷 색 · 다리 크기가 흔들림) — 게임이 대기 한 장으로 숨쉰다 (HeroRig).
    다음: generate --only <새 번호> → heads → process → preview"""
    from gen_parts import components
    plan = json.loads(PROMPTS.read_text(encoding="utf-8"))[cls]["motion"]
    meta = armed_meta(cls)
    if meta.get("motion"):
        sys.exit(f"{cls}: 이미 붙였음 (frame_{int(meta['motion']):02d}~) — 다시 하려면 그 프레임들과 {cls}.json 의 'motion' 을 지운다")
    sheet_png = RAW / f"{cls}_body" / "motion_sheet.png"
    if not sheet_png.exists():
        from hero_spec import spec_text
        ref = _motion_ref(cls, plan.get("ref_frames", [0]))
        cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(sheet_png), plan["sheet"] + " " + spec_text(cls), "--kind", "sprites", "--style", "char",
               "--aspect", "landscape", "--ref", str(ref)]
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
        print((r.stdout or r.stderr).strip())
        if not sheet_png.exists():
            sys.exit("시트 생성 실패")
    names = plan["frames"]
    figs = components(chroma_key(Image.open(sheet_png), despill=True), len(names), rows=plan.get("rows", 1))
    figs = [np.array(f.crop(f.getbbox()).convert("RGBA")) for f in figs]
    ref = load_rgba(frame_paths(cls)[0])
    k, val = sheet_scale(figs[0], ref)
    print(f"  배율 {k:.3f} (첫 그림 '{names[0]}' 과 대기 실루엣 겹침 {val:.2f}) — 시트 전체에 같은 배율")
    if val < 0.8:
        print("  !! 첫 그림이 대기 자세와 많이 달라 배율이 불확실 — 시트를 다시 뽑는다 (motion_sheet.png 를 지우고 다시)")
    first = len(frame_paths(cls))
    keep = plan.get("append", names)
    numbers = {}
    for name, fig in zip(names, figs):
        if name not in keep:
            continue
        out, v = place_like(cv2.resize(fig, None, fx=k, fy=k, interpolation=cv2.INTER_AREA), ref)
        n = first + len(numbers)
        save_rgba(out, SPRITES / cls / f"frame_{n:02d}.png")
        numbers[name] = n
        print(f"  {name} → frame_{n:02d}.png (머리 {v:.2f})")
    added = len(numbers)
    numbers.update({k2: int(v2) for k2, v2 in plan.get("existing", {}).items()})
    for anim, spec in plan["anims"].items():
        entry = {"frames": [numbers[x] for x in spec["frames"]], "fps": spec.get("fps", 8), "loop": spec.get("loop", True)}
        for key in ("durations", "hit"):
            if key in spec:
                entry[key] = spec[key]
        meta["anims"][anim] = entry
    meta["motion"] = first
    meta["frame_count"] = first + added
    (SPRITES / cls / f"{cls}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"→ {cls}.json 애니메이션: " + ", ".join(f"{a} {v['frames']}" for a, v in meta["anims"].items()))
    _move_pose_heads(cls, first, first + added)
    prepare(cls, list(range(first, first + added)))
    print(f"다음: spec check {cls} → generate {cls} --only {','.join(str(n) for n in range(first, first + added))} → heads {cls} → process {cls} → preview {cls}")


def directions(cls: str, key: str = "directions") -> None:
    """대기 8방향 (body_prompts.json "directions"): 대기 원본을 기준으로 한 시트에 8방향(한 장에 그려야 방향끼리 색이 덜 흔들린다) →
    첫 칸(오른쪽 아래 = 원본 방향)으로 배율을 재서 시트 전체를 같은 배율 · 같은 발 선 · 같은 가운데로 art/sprites/<class>_dirs/idle_<방향>.png.
    지시문에 규격서(hero_spec: 부위 hex · 비율)를 붙이고, 끝나면 방향마다 규격 검사. 아직 게임은 쓰지 않는다 (사람이 보고 정한다)"""
    from gen_parts import components
    from hero_spec import check_image, load_spec, spec_text
    plan = json.loads(PROMPTS.read_text(encoding="utf-8"))[cls][key]
    sheet_png = RAW / f"{cls}_body" / plan.get("file", "dir_sheet.png")
    write = plan.get("write", plan["frames"])
    if not sheet_png.exists():
        ref = _motion_ref(cls, [0])
        prompt = plan["sheet"] + " " + spec_text(cls)
        cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(sheet_png), prompt, "--kind", "sprites", "--style", "char",
               "--aspect", "landscape", "--ref", str(ref)]
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
        print((r.stdout or r.stderr).strip())
        if not sheet_png.exists():
            sys.exit("시트 생성 실패")
    names = plan["frames"]
    figs = components(chroma_key(Image.open(sheet_png), despill=True), len(names), rows=plan.get("rows", 1))
    figs = [np.array(f.crop(f.getbbox()).convert("RGBA")) for f in figs]
    ref = load_rgba(frame_paths(cls)[0])
    k, val = sheet_scale(figs[0], ref)
    print(f"  배율 {k:.3f} (첫 그림 '{names[0]}' 과 대기 실루엣 겹침 {val:.2f})")
    ys, xs = np.nonzero(ref[:, :, 3] > 128)
    feet, mid = int(ys.max()), (int(xs.min()) + int(xs.max())) / 2.0
    out_dir = SPRITES / f"{cls}_dirs"
    out_dir.mkdir(parents=True, exist_ok=True)
    spec = load_spec(cls)
    for name, fig in zip(names, figs):
        if name not in write:
            continue
        f = cv2.resize(fig, None, fx=k, fy=k, interpolation=cv2.INTER_AREA)
        canvas = np.zeros_like(ref)
        h, w = f.shape[:2]
        x0, y0 = int(round(mid - w / 2.0)), feet + 1 - h
        cx0, cy0 = max(0, x0), max(0, y0)
        cx1, cy1 = min(canvas.shape[1], x0 + w), min(canvas.shape[0], y0 + h)
        canvas[cy0:cy1, cx0:cx1] = f[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0]
        save_rgba(canvas, out_dir / f"idle_{name}.png")
        ok, notes = check_image(cls, canvas, spec)
        print(f"  {'ok' if ok else '!!'} idle_{name}: " + " · ".join(notes))


def idle_dirs(cls: str) -> None:
    """방향 대기 (body_prompts.json "directions" "use"): directions 로 만든 art/sprites/<class>_dirs/idle_<방향>.png 를 무장 프레임 맨 뒤에 붙이고
    애니메이션 idle_<방향> 을 만든다. 한 장짜리라 얼굴을 따로 떼지 않는다(keep_head — 머리 지우기 생성 없음, 몸 그림에 머리가 붙은 채).
    왼쪽 방향은 게임이 오른쪽 그림을 뒤집어 쓴다. 다음: generate --only <새 번호> → process → preview"""
    plan = json.loads(PROMPTS.read_text(encoding="utf-8"))[cls]["directions"]
    meta = armed_meta(cls)
    todo = [name for name in plan["use"] if f"idle_{name}" not in meta["anims"]]
    if not todo:
        sys.exit(f"{cls}: 쓰는 방향이 모두 붙어 있음 — 일부 방향만 다시 그렸으면 redo-dirs {cls} --plan <계획>")
    first = len(frame_paths(cls))
    added = []
    for j, name in enumerate(todo):
        n = first + j
        Image.open(SPRITES / f"{cls}_dirs" / f"idle_{name}.png").save(SPRITES / cls / f"frame_{n:02d}.png")
        meta["anims"][f"idle_{name}"] = {"frames": [n], "fps": 1, "loop": True}
        added.append(n)
        print(f"  idle_{name} → frame_{n:02d}.png")
    meta.setdefault("directions", first)
    meta["keep_head"] = sorted(set(meta.get("keep_head", [])) | set(added))
    meta["frame_count"] = first + len(added)
    (SPRITES / cls / f"{cls}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    _move_pose_heads(cls, first, first + len(added))
    prepare(cls, added)
    dir_behind(cls)
    print(f"다음: generate {cls} --only {','.join(map(str, added))} → process {cls} → preview {cls}")


def redo_dirs(cls: str, key: str) -> None:
    """directions --plan <key> 로 다시 그린 방향("write")을 이미 붙인 무장 프레임 자리에 덮어쓰고 prepare + 옛 무기 지운 그림 삭제.
    뒤집어 쓰는 방향(그 이름의 idle_ 애니메이션이 없는 것, 예: up_left)은 건너뛴다. 다음: generate --only <번호> → process"""
    plan = json.loads(PROMPTS.read_text(encoding="utf-8"))[cls][key]
    anims = armed_meta(cls)["anims"]
    done = []
    for name in plan.get("write", plan["frames"]):
        for n in anims.get(f"idle_{name}", {}).get("frames", []):
            Image.open(SPRITES / f"{cls}_dirs" / f"idle_{name}.png").save(SPRITES / cls / f"frame_{n:02d}.png")
            (RAW / f"{cls}_body" / f"gen_{n:02d}.png").unlink(missing_ok=True)
            done.append(n)
            print(f"  idle_{name} → frame_{n:02d}.png (다시)")
    if done:
        prepare(cls, done)
        print(f"다음: generate {cls} --only {','.join(map(str, done))} → process {cls} → preview {cls}")


def dir_behind(cls: str) -> None:
    """등을 보이는 방향 대기(body_prompts.json directions.behind, 예: up · up_right)는 무기가 캐릭터 앞쪽 = 카메라 반대편이라
    몸에 가려야 한다 → rig_fix.json 에 그 프레임의 무기 머리 · 꼬리 토막을 몸 뒤로 (process 가 손 자리 측정으로 front 를 줘도 덮어씀).
    왼쪽(↖)은 게임이 ↗ 를 뒤집어 쓰므로 같이 따라간다"""
    plan = json.loads(PROMPTS.read_text(encoding="utf-8"))[cls]["directions"]
    anims = armed_meta(cls)["anims"]
    fix_path = SPRITES / f"{cls}_body" / "rig_fix.json"
    fix = json.loads(fix_path.read_text(encoding="utf-8")) if fix_path.exists() else {}
    frames = fix.setdefault("frames", {})
    behind = set(plan.get("behind", []))
    for anim, a in anims.items():
        if not anim.startswith("idle_"):
            continue
        for n in a.get("frames", []):
            entry = frames.setdefault(str(n), {})
            if anim[len("idle_"):] in behind:
                entry.update({"layer": "back", "tail": "back"})
                print(f"  {anim} (frame {n}): 무기를 몸 뒤로")
            else:
                entry.pop("layer", None)
                entry.pop("tail", None)
            if not entry:
                frames.pop(str(n))
    fix_path.write_text(json.dumps(fix, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")


def _gen(job: tuple[Path, str, Path]) -> str:
    out, prompt, ref = job
    cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), prompt, "--kind", "edit", "--aspect", "square", "--ref", str(ref)]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    return (r.stdout or r.stderr).strip().splitlines()[-1] if (r.stdout or r.stderr) else f"? {out.name}"


def generate(cls: str, only: list[int], pose: bool) -> None:
    from hero_spec import spec_text
    prompts = json.loads(PROMPTS.read_text(encoding="utf-8"))[cls]
    raw = RAW / f"{cls}_body"
    remove = (prompts["remove"] + " " + spec_text(cls)).strip()
    jobs = []
    for src in sorted(raw.glob("src_[0-9][0-9].png")):
        i = int(src.stem[4:])
        if only and i not in only:
            continue
        jobs.append((raw / f"gen_{i:02d}.png", remove, src))
    if pose:
        jobs.append((raw / "gen_pose.png", prompts["pose"], raw / "src_00.png"))
    with ThreadPoolExecutor(PARALLEL) as ex:
        for line in ex.map(_gen, jobs):
            print(line)


## 머리 지우기 원본: 몸 프레임 둘레만 잘라 캔버스를 채운다 (작은 그림도 AI 가 크게 본다)
HEAD_CROP_MARGIN = 0.18


def _crop_src(img: np.ndarray, out: Path) -> dict:
    ys, xs = np.nonzero(img[:, :, 3] > 128)
    h, w = img.shape[:2]
    mx, my = int((xs.max() - xs.min()) * HEAD_CROP_MARGIN), int((ys.max() - ys.min()) * HEAD_CROP_MARGIN)
    x0, y0 = max(0, xs.min() - mx), max(0, ys.min() - my)
    x1, y1 = min(w, xs.max() + mx + 1), min(h, ys.max() + my + 1)
    crop = Image.fromarray(img[y0:y1, x0:x1], "RGBA")
    sc = min(SRC_SCALE, SRC_FILL / max(crop.width, crop.height))
    big = crop.resize((round(crop.width * sc), round(crop.height * sc)), Image.LANCZOS)
    canvas = Image.new("RGBA", (SRC_CANVAS, SRC_CANVAS), (0, 255, 0, 255))
    off = ((SRC_CANVAS - big.width) // 2, (SRC_CANVAS - big.height) // 2)
    canvas.alpha_composite(big, off)
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out)
    return {"scale": big.width / crop.width, "off": [off[0], off[1]], "pad": [int(x0), int(y0)]}


def heads(cls: str, only: list[int]) -> None:
    """몸 · 얼굴 · 무기 세 겹: 맨손 몸 프레임마다 머리만 지운 그림(raw/<class>_body/head_gen_XX.png) +
    대표 머리 프레임은 머리만 남긴 그림(face_gen_XX.png — 어디까지가 머리인지 AI 가 정한 윤곽). 다음: process"""
    prompts = json.loads(PROMPTS.read_text(encoding="utf-8"))[cls]
    masters = set(int(n) for n in prompts["heads"].values())
    keep = set(armed_meta(cls).get("keep_head", []))
    raw = RAW / f"{cls}_body"
    jobs = []
    for i, img in with_head_frames(cls).items():
        if (only and i not in only) or i in keep:
            continue
        src = raw / f"head_src_{i:02d}.png"
        if not src.exists() or not (raw / f"head_gen_{i:02d}.png").exists():
            lay = _crop_src(img, src)
            (raw / f"head_src_{i:02d}.json").write_text(json.dumps(lay), encoding="utf-8")
        if not (raw / f"head_gen_{i:02d}.png").exists():
            jobs.append((raw / f"head_gen_{i:02d}.png", prompts["head"], src))
        if i in masters and not (raw / f"face_gen_{i:02d}.png").exists():
            jobs.append((raw / f"face_gen_{i:02d}.png", prompts["face"], src))
    with ThreadPoolExecutor(3) as ex:
        for line in ex.map(_gen, jobs):
            print(line)


def with_head_frames(cls: str) -> dict:
    """머리가 있는 맨손 몸 프레임 (무장 프레임에서 무기만 지운 것 + 착용 샷) — 머리 지우기 · 머리 자리 재기의 기준"""
    out = {}
    for i in range(len(frame_paths(cls))):
        r = body_frame(cls, i)
        if r is not None:
            out[i] = r[1]
    if 0 in out:
        pose = pose_frame(cls, out[0], len(frame_paths(cls)))
        if pose is not None:
            out[len(frame_paths(cls))] = pose
    return out


## 머리 겹: 머리 마스크(지운 차이) 색 기준, 맞추기 범위, 머리 위 덮개(원래 그림에서 머리 앞에 있던 몸 — 치켜든 주먹 등)로 볼 최소 크기
HEAD_DIFF = 60
## 머리 없는 몸을 만들 때 머리 자리를 이만큼 넓혀 지운다 (원래 머리 외곽선 조각이 몸 그림에 남지 않게)
HEAD_GROW = 4
## 머리 마스크: 끊긴 윤곽선을 이을 반경, 덩어리 곁에서 함께 가져올 잔 차이(외곽 반투명 등)의 거리
HEAD_CLOSE = 2
HEAD_NEAR = 3
## 대표 머리: 머리만 남긴 생성 그림의 윤곽을 이만큼 넓혀 쓴다
FACE_GROW = 4
HEAD_ROT = 25.0
HEAD_SCALE = 0.15
OVER_MIN = 120
OVER_SAME = 30
## 덮개는 머리 위쪽(이 비율)에 걸친 조각만 — 턱 · 목 둘레의 옷깃은 머리를 조금 기울여 맞출 때 생기는 어긋남이지 앞에 있는 몸이 아니다
OVER_TOP = 0.7
## 덮개 조각 나누기: 이보다 어두운 픽셀은 윤곽선(조각의 경계), 조각 안 픽셀의 이 비율 이상이 '몸이 보였다'면 그 조각 전체가 앞, 이보다 작은 조각은 무시
OVER_INK = 80
OVER_VOTE = 0.5
OVER_PART = 12


def head_mask(prev: np.ndarray, gw: np.ndarray) -> np.ndarray:
    """머리가 있는 그림에만 있는 것 = 머리. 색 차이 → 이어 붙이고 구멍 메우기 → 가는 어긋남 지우기 → 큰 덩어리들.
    메우기가 먼저다: 턱 · 볼 살색은 지운 그림의 목 살색과 같아 차이로 안 잡히고, 둘레의 가는 턱 윤곽선만 잡힌다 —
    윤곽선이 지워지기 전에 메워야 얼굴 안이 머리가 된다"""
    po, go = prev[:, :, 3] > 128, gw[:, :, 3] > 128
    dist = np.linalg.norm(prev[:, :, :3].astype(np.float32) - gw[:, :, :3].astype(np.float32), axis=2)
    raw = (po & ~go) | (po & go & (dist > HEAD_DIFF))
    c = cv2.morphologyEx(raw.astype(np.uint8), cv2.MORPH_CLOSE, _disk(HEAD_CLOSE))
    contours, _ = cv2.findContours(c, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    cv2.drawContours(c, contours, -1, 1, thickness=cv2.FILLED)
    d = cv2.morphologyEx(c, cv2.MORPH_OPEN, _disk(2))
    n, lab, stats, _ = cv2.connectedComponentsWithStats(d, 8)
    if n <= 1:
        return np.zeros_like(po)
    areas = stats[1:, cv2.CC_STAT_AREA]
    keep = np.isin(lab, [i + 1 for i, a in enumerate(areas) if a >= areas.max() * 0.08]).astype(np.uint8)
    near = cv2.dilate(keep, _disk(HEAD_NEAR)) > 0
    return ((keep > 0) | (raw & near)) & po


def master_mask(prev: np.ndarray, m: np.ndarray, face: np.ndarray) -> np.ndarray:
    """대표 머리: 차이 마스크(m)를 머리만 남긴 그림(face)의 윤곽 안으로 줄인다 — AI 가 다시 그린 옷깃 · 망토 조각은 머리가 아니다.
    윤곽은 조금 넓혀 쓴다(생성 그림의 가장자리 어긋남). 픽셀은 언제나 원래 그림 것"""
    inside = cv2.dilate((face[:, :, 3] > 128).astype(np.uint8), _disk(FACE_GROW)) > 0
    out = m & inside & (prev[:, :, 3] > 128)
    n, lab, stats, _ = cv2.connectedComponentsWithStats(out.astype(np.uint8), 8)
    if n <= 1:
        return out
    return lab == (1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA])))


def head_anchor(head: np.ndarray) -> tuple[float, float]:
    """머리 그림의 목 자리 (아래쪽 가운데) — 프레임마다 이 점이 몸의 목에 온다"""
    ys, xs = np.nonzero(head[:, :, 3] > 128)
    band = ys > ys.max() - (ys.max() - ys.min()) * 0.15
    return float(xs[band].mean()), float(ys.max() - (ys.max() - ys.min()) * 0.08)


def head_matrix(anchor: tuple[float, float], main: tuple[float, float], deg: float, scale: float) -> np.ndarray:
    """머리 그림 px → 프레임 px: 목 자리(anchor)를 main 에, deg 만큼 돌리고 scale 배. EquipPose.head_place 와 같은 식"""
    th = math.radians(deg)
    c, sn = math.cos(th) * scale, math.sin(th) * scale
    return np.array([[c, -sn, main[0] - (c * anchor[0] - sn * anchor[1])], [sn, c, main[1] - (sn * anchor[0] + c * anchor[1])]])


def fit_head(head: np.ndarray, target: np.ndarray, headless: np.ndarray) -> dict:
    """대표 머리를 그 프레임의 머리 자리에: 각도 · 크기 · 위치. 몸(머리 없는 그림)에 가려지는 곳은 점수에서 뺀다"""
    h, w = target.shape
    consider = ~((headless[:, :, 3] > 128) & ~target)
    alpha = (head[:, :, 3] > 128).astype(np.float32)
    anchor = head_anchor(head)
    ty, tx = np.nonzero(target)
    hy, hx = np.nonzero(alpha > 0.5)
    start = (float(tx.mean() + (anchor[0] - hx.mean())), float(ty.mean() + (anchor[1] - hy.mean())))

    def score(prm: list[float]) -> float:
        pred = cv2.warpAffine(alpha, head_matrix(anchor, (prm[2], prm[3]), prm[0], prm[1]), (w, h), flags=cv2.INTER_LINEAR) > 0.5
        return _iou(pred, target, consider)

    prm = [0.0, 1.0, start[0], start[1]]
    val = score(prm)
    steps = [6.0, 0.05, 6.0, 6.0]
    for _ in range(6):
        improved = True
        while improved:
            improved = False
            for i in range(4):
                for sgn in (1, -1):
                    trial = prm.copy()
                    trial[i] += sgn * steps[i]
                    if abs(trial[0]) > HEAD_ROT or abs(trial[1] - 1.0) > HEAD_SCALE:
                        continue
                    tv = score(trial)
                    if tv > val + 1e-5:
                        prm, val, improved = trial, tv, True
        steps = [x * 0.5 for x in steps]
    return {"iou": val, "deg": prm[0], "scale": prm[1], "main": (prm[2], prm[3])}


def over_head(img: np.ndarray, headless: np.ndarray, placed: np.ndarray, top: np.ndarray) -> np.ndarray:
    """머리 위 덮개: 원래 그림에서 머리 자리 안에 보이던 몸 (치켜든 주먹 등).
    픽셀마다 정하면 같은 색(보라 소매 · 보라 모자)에서 구멍이 난다 → 윤곽선으로 나뉜 조각(주먹 · 소맷부리 · 소매)마다 투표:
    원래 픽셀이 머리 없는 몸과 같고 맞춘 머리와 다르면 '몸이 보였다'. 이긴 조각 + 그 둘레 윤곽선 + 반투명 테두리,
    머리 밖의 몸에서 이어져 들어온 덩어리만"""
    def close(a: np.ndarray, b: np.ndarray) -> np.ndarray:
        return np.linalg.norm(a[:, :, :3].astype(np.float32) - b[:, :, :3].astype(np.float32), axis=2) < OVER_SAME
    inside = placed[:, :, 3] > 128
    body = headless[:, :, 3] > 128
    ink = body & (cv2.cvtColor(np.ascontiguousarray(headless[:, :, :3]), cv2.COLOR_RGB2GRAY) < OVER_INK)
    vote = close(img, headless) & ~close(img, placed) & (img[:, :, 3] > 128)
    n, lab, stats, _ = cv2.connectedComponentsWithStats((body & inside & ~ink).astype(np.uint8), connectivity=4)
    keep = np.zeros(body.shape, bool)
    for k in range(1, n):
        part = lab == k
        if stats[k, cv2.CC_STAT_AREA] >= OVER_PART and (part & top).any() and vote[part].mean() >= OVER_VOTE:
            keep |= part
    keep |= ink & (cv2.dilate(keep.astype(np.uint8), _disk(3)) > 0)
    outside = (body & ~cv2.dilate(inside.astype(np.uint8), _disk(1)).astype(bool)).astype(np.uint8)
    n, lab, stats, _ = cv2.connectedComponentsWithStats(keep.astype(np.uint8), 8)
    out = np.zeros(body.shape, bool)
    for k in range(1, n):
        comp = lab == k
        if stats[k, cv2.CC_STAT_AREA] >= OVER_MIN and (cv2.dilate(comp.astype(np.uint8), _disk(3)) & outside).any():
            out |= comp
    return out | ((cv2.dilate(out.astype(np.uint8), _disk(1)) > 0) & (headless[:, :, 3] > 0))


def split_heads(cls: str, frames_with_head: dict, rig: dict, out_dir: Path) -> bool:
    """몸 · 얼굴 · 무기 세 겹의 얼굴: 프레임마다 머리를 떼어 머리 없는 몸 + 머리 자리(rig frames.N.head) + 머리 위 덮개(frame_NN_over.png).
    대표 머리는 body_prompts.json "heads" 의 프레임에서 (기본 · 외침). 머리 지우기 그림이 하나라도 없으면 False (몸 그림에 머리가 붙은 채)"""
    raw = RAW / f"{cls}_body"
    spec = json.loads(PROMPTS.read_text(encoding="utf-8"))[cls]["heads"]
    keep = set(armed_meta(cls).get("keep_head", []))
    frames_with_head = {i: img for i, img in frames_with_head.items() if i not in keep}
    missing = [f"head_gen_{i:02d}" for i in frames_with_head if not (raw / f"head_gen_{i:02d}.png").exists()]
    missing += [f"face_gen_{int(n):02d}" for n in spec.values() if not (raw / f"face_gen_{int(n):02d}.png").exists()]
    if missing:
        print(f"   머리 그림 없음 {missing} → python tools/art/rig_heroes.py heads {cls} (그때까지 몸에 머리가 붙은 채)")
        return False
    headless, heads_px = {}, {}
    for i, img in frames_with_head.items():
        lay = json.loads((raw / f"head_src_{i:02d}.json").read_text(encoding="utf-8"))
        gw, cc = register(img, keyed(raw / f"head_gen_{i:02d}.png"), lay)
        m = head_mask(img, gw)
        headless[i] = compose(img, gw, cv2.dilate(m.astype(np.uint8), _disk(HEAD_GROW)) > 0)
        heads_px[i] = (m, cc, lay)
    masters = {}
    rig["heads"] = {}
    for variant, n in spec.items():
        img = frames_with_head[int(n)]
        m, _, lay = heads_px[int(n)]
        face, fcc = register(img, keyed(raw / f"face_gen_{int(n):02d}.png"), lay)
        mm = master_mask(img, m, face)
        print(f"   대표 머리 {variant}: 프레임 {int(n):02d} · 머리만 맞추기 {fcc:.3f} · 차이 마스크의 {mm.sum() / max(1, m.sum()):.0%}")
        px = np.where(mm[:, :, None], img, 0).astype(np.uint8)
        ys, xs = np.nonzero(px[:, :, 3] > 0)
        crop = px[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        masters[variant] = crop
        save_rgba(crop, out_dir / f"head_{variant}.png")
        ax, ay = head_anchor(crop)
        rig["heads"][variant] = {"file": f"head_{variant}.png", "anchor": [round(ax, 1), round(ay, 1)], "size": [int(crop.shape[1]), int(crop.shape[0])]}
    for i, img in frames_with_head.items():
        m, cc, _ = heads_px[i]
        fits = {v: fit_head(head, m, headless[i]) for v, head in masters.items()}
        variant = max(fits, key=lambda v: fits[v]["iou"] + (0.02 if v == "neutral" else 0.0))
        f = fits[variant]
        entry = {"variant": variant, "main": [round(f["main"][0], 1), round(f["main"][1], 1)], "deg": round(f["deg"], 1), "scale": round(f["scale"], 3)}
        hm = head_matrix(tuple(rig["heads"][variant]["anchor"]), f["main"], f["deg"], f["scale"])
        size = (img.shape[1], img.shape[0])
        top = masters[variant].copy()
        top[int(top.shape[0] * OVER_TOP):] = 0
        over = over_head(img, headless[i], cv2.warpAffine(masters[variant], hm, size, flags=cv2.INTER_LINEAR),
                         cv2.warpAffine(top, hm, size, flags=cv2.INTER_LINEAR)[:, :, 3] > 128)
        if over.sum() >= OVER_MIN:
            save_rgba(np.where(over[:, :, None], headless[i], 0).astype(np.uint8), out_dir / f"frame_{i:02d}_over.png")
            entry["over"] = f"frame_{i:02d}_over.png"
            hand = rig["frames"].get(str(i), {}).get("main")
            if hand is not None:
                near = np.zeros(over.shape, np.uint8)
                cv2.circle(near, (round(hand[0]), round(hand[1])), round(rig["fist"] * 0.5), 1, -1)
                if (over & (near > 0)).any():
                    entry["fist_over"] = True
        else:
            (out_dir / f"frame_{i:02d}_over.png").unlink(missing_ok=True)
        rig["frames"].setdefault(str(i), {})["head"] = entry
        save_rgba(headless[i], out_dir / f"frame_{i:02d}.png")
        print(f"   머리 {i:02d}: 지우기 맞추기 {cc:.3f} · {variant} 머리 겹침 {f['iou']:.2f} · 기울기 {f['deg']:.0f}{' · 덮개' if 'over' in entry else ''}")
    return True


def keyed(p: Path) -> np.ndarray:
    return np.array(chroma_key(Image.open(p), despill=True).convert("RGBA"))


def _m3(m: np.ndarray) -> np.ndarray:
    return np.vstack([m, [0.0, 0.0, 1.0]])


def register(a: np.ndarray, g: np.ndarray, layout: dict) -> tuple[np.ndarray, float]:
    """생성 그림 g 를 원본 프레임 a 좌표로 (src 배치(layout) → ECC 아핀 보정). 돌려줌: 맞춘 그림, 상관도."""
    h, w = a.shape[:2]
    k = SRC_CANVAS / g.shape[1]
    sc = float(layout["scale"])
    off, padxy = layout["off"], layout.get("pad", [0, 0])
    to_frame = np.array([[k / sc, 0, -off[0] / sc + padxy[0]], [0, k / sc, -off[1] / sc + padxy[1]]])
    frame_to_g = np.linalg.inv(_m3(to_frame))
    first = cv2.warpAffine(g, frame_to_g[:2], (w, h), flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP)
    ga, gb = _gray(a), _gray(first)
    mask = ((a[:, :, 3] > 128) & (first[:, :, 3] > 128)).astype(np.uint8)
    warp = np.eye(2, 3, dtype=np.float32)
    crit = (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 200, 1e-6)
    try:
        cc, warp = cv2.findTransformECC(ga, gb, warp, cv2.MOTION_AFFINE, crit, mask, 5)
    except cv2.error:
        cc = 0.0
    total = frame_to_g @ _m3(warp.astype(np.float64))
    out = cv2.warpAffine(g, total[:2], (w, h), flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP,
                         borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
    return np.clip(out, 0, 255).astype(np.uint8), float(cc)


def _gray(rgba: np.ndarray) -> np.ndarray:
    al = rgba[:, :, 3:4].astype(np.float32) / 255.0
    rgb = rgba[:, :, :3].astype(np.float32) * al + 128.0 * (1 - al)
    return cv2.cvtColor(rgb.astype(np.uint8), cv2.COLOR_RGB2GRAY).astype(np.float32)


def weapon_mask(a: np.ndarray, gw: np.ndarray) -> np.ndarray:
    """원본에만 있는 것(무기) — 색 차이 → 가는 어긋남 지우기 → 가장 큰 덩어리의 축 통로 안만."""
    ao, go = a[:, :, 3] > 128, gw[:, :, 3] > 128
    dist = np.linalg.norm(a[:, :, :3].astype(np.float32) - gw[:, :, :3].astype(np.float32), axis=2)
    d = (ao & ~go) | (ao & go & (dist > DIFF_COLOR))
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (OPEN_PX, OPEN_PX))
    d = cv2.morphologyEx(d.astype(np.uint8), cv2.MORPH_OPEN, k)
    n, lab, stats, _ = cv2.connectedComponentsWithStats(d, 8)
    if n <= 1:
        return np.zeros_like(ao)
    core = lab == (1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA])))
    ys, xs = np.nonzero(core)
    pts = np.stack([xs, ys], 1).astype(np.float64)
    c = pts.mean(0)
    _, vecs = np.linalg.eigh(np.cov((pts - c).T))
    ax, nx = vecs[:, -1], vecs[:, 0]
    half = float(np.percentile(np.abs((pts - c) @ nx), 95))
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    perp = np.abs((xx - c[0]) * nx[0] + (yy - c[1]) * nx[1])
    corridor = perp <= max(6.0, half * CORRIDOR_WIDTH)
    out = (d > 0) & corridor
    n, lab, stats, _ = cv2.connectedComponentsWithStats(out.astype(np.uint8), 8)
    keep = np.zeros_like(out)
    for i in range(1, n):
        if stats[i, cv2.CC_STAT_AREA] >= 30:
            keep |= lab == i
    near = cv2.dilate(keep.astype(np.uint8), _disk(REMNANT_PX)) > 0
    raw = (ao & ~go) | (ao & go & (dist > DIFF_COLOR))
    return keep | (raw & near)


def _disk(r: int) -> np.ndarray:
    return cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))


def compose(a: np.ndarray, gw: np.ndarray, mask: np.ndarray) -> np.ndarray:
    """마스크 안은 맨손 그림, 밖은 원본 그대로. 경계는 부드럽게 (미리 곱한 알파로 섞기)."""
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * GROW_PX + 1, 2 * GROW_PX + 1))
    grown = cv2.dilate(mask.astype(np.uint8), k).astype(np.float32)
    soft = cv2.GaussianBlur(grown, (2 * FEATHER_PX + 1, 2 * FEATHER_PX + 1), 0)
    m = np.maximum(soft, cv2.erode(grown, k))[:, :, None]
    pa = a.astype(np.float32)
    pg = gw.astype(np.float32)
    al = pa[:, :, 3:4] * (1 - m) + pg[:, :, 3:4] * m
    rgb = pa[:, :, :3] * pa[:, :, 3:4] * (1 - m) + pg[:, :, :3] * pg[:, :, 3:4] * m
    rgb = np.where(al > 0, rgb / np.maximum(al, 1e-3), 0)
    out = np.clip(np.concatenate([rgb, al], 2) + 0.5, 0, 255).astype(np.uint8)
    r, g, b = (out[:, :, i].astype(np.int16) for i in range(3))
    residue = (m[:, :, 0] > 0) & (g - r > GREEN_RESIDUE) & (g >= b)
    out[residue] = 0
    return out


def weapon_meta() -> dict:
    return json.loads(WEAPON_META.read_text(encoding="utf-8")) if WEAPON_META.exists() else {}


def csv_rows(name: str) -> list[dict]:
    path = ROOT / "data/source" / f"{name}.csv"
    lines = [l for l in path.read_text(encoding="utf-8-sig").splitlines() if l.strip() and not l.startswith("#")]
    return list(csv.DictReader(lines))


def starter_of(cls: str) -> dict:
    """그 직업의 기본 무기: { id, art, entry(weapons.json), type(weapon_types 행) }"""
    types = {r["id"]: r for r in csv_rows("weapon_types")}
    meta = weapon_meta()
    for r in csv_rows("weapons"):
        if r["class"] == cls and r.get("starter", "").strip().lower() == "true":
            art = (r.get("art") or "").strip() or r["id"]
            if art not in meta:
                sys.exit(f"기본 무기 '{art}' 그림·이음점 없음 → 먼저 python tools/art/gen_weapons.py process")
            return {"id": r["id"], "art": art, "entry": meta[art], "type": types[r["type"]], "scale": float(r.get("scale") or 1)}
    sys.exit(f"{cls} 의 기본 무기(weapons.csv starter=true) 없음")


def held_rgba(entry: dict) -> np.ndarray:
    return np.array(Image.open(ROOT / "art/weapons" / entry["held"]).convert("RGBA"))


def placement(entry: dict, main: tuple[float, float], deg: float, s: float) -> np.ndarray:
    """세운 무기 그림 px → 몸 프레임 px. 손잡이(grip)가 main 에, 끝이 deg(위 0, 시계 +) 쪽으로. EquipPose.solve 와 같은 식."""
    th = math.radians(deg)
    c, sn = math.cos(th) * s, math.sin(th) * s
    gx, gy = entry["grip"]
    return np.array([[c, -sn, main[0] - (c * gx - sn * gy)], [sn, c, main[1] - (sn * gx + c * gy)]])


def _iou(pred: np.ndarray, v: np.ndarray, consider: np.ndarray) -> float:
    inter = (pred & v & consider).sum()
    union = ((pred | v) & consider).sum()
    return float(inter) / float(union) if union else 0.0


def fit_weapon(v: np.ndarray, body_a: np.ndarray, entry: dict, alpha: np.ndarray, s_fixed: float = 0.0, theta_hint: float | None = None) -> dict:
    """원래 무기 픽셀 v 에 기본 무기를 끼워 맞춘다 (각도 · 크기 · 위치). 몸에 가려 안 보이는 곳은 점수에서 뺀다."""
    h, w = v.shape
    v = _main_parts(v)
    body = body_a > 128
    consider = ~(body & ~v)
    ys, xs = np.nonzero(v)
    pts = np.stack([xs, ys], 1).astype(np.float64)
    c = pts.mean(0)
    _, vecs = np.linalg.eigh(np.cov((pts - c).T))
    ax = vecs[:, -1]
    proj = (pts - c) @ ax
    length = float(entry["end_y"] - entry["tip_y"])
    s0 = (proj.max() - proj.min()) / length
    scales = [s_fixed] if s_fixed > 0 else [s0 * k for k in (0.9, 1.05, 1.2, 1.4, 1.65)]

    def score(prm: list[float]) -> float:
        m = placement(entry, (prm[2], prm[3]), prm[0], prm[1])
        pred = cv2.warpAffine(alpha, m, (w, h), flags=cv2.INTER_LINEAR) > 0.5
        hidden = (pred & body & ~v).sum() / max(1, pred.sum())
        return _iou(pred, v, consider) - HIDDEN_PENALTY * float(hidden)

    best = (-1.0, [])
    for sign in (1.0, -1.0):
        d = ax * sign
        theta = math.degrees(math.atan2(d[0], -d[1]))
        if theta_hint is not None and abs((theta - theta_hint + 180.0) % 360.0 - 180.0) > 90.0:
            continue
        tip_pt = c + d * (proj.max() if sign > 0 else -proj.min())
        for sc in scales:
            m = placement(entry, (0.0, 0.0), theta, sc)
            tip_rel = m[:, :2] @ np.array([entry["grip"][0], entry["tip_y"]]) + m[:, 2]
            prm = [theta, sc, tip_pt[0] - tip_rel[0], tip_pt[1] - tip_rel[1]]
            val = score(prm)
            steps = [4.0, 0.04 * sc, 6.0, 6.0]
            for _ in range(7):
                improved = True
                while improved:
                    improved = False
                    for i in range(4):
                        if s_fixed > 0 and i == 1:
                            continue
                        for sgn in (1, -1):
                            trial = prm.copy()
                            trial[i] += sgn * steps[i]
                            tv = score(trial)
                            if tv > val + 1e-5:
                                prm, val, improved = trial, tv, True
                steps = [x * 0.5 for x in steps]
            if val > best[0]:
                best = (val, prm)
    val, prm = best
    m = placement(entry, (prm[2], prm[3]), prm[0], prm[1])
    pred = cv2.warpAffine(alpha, m, (w, h), flags=cv2.INTER_LINEAR) > 0.5
    return {"iou": _iou(pred, v, consider), "deg": prm[0], "s": prm[1], "main": (prm[2], prm[3])}


def _main_parts(v: np.ndarray) -> np.ndarray:
    """무기 마스크에서 무기 본체만: 가장 큰 덩어리의 MAIN_PART 이상 되는 덩어리들 (떨어져 그려진 마법 불꽃·반짝이는 뺀다)"""
    n, lab, stats, _ = cv2.connectedComponentsWithStats(v.astype(np.uint8), 8)
    if n <= 2:
        return v
    areas = stats[1:, cv2.CC_STAT_AREA]
    keep = [i + 1 for i, a in enumerate(areas) if a >= areas.max() * MAIN_PART]
    return np.isin(lab, keep)


## 주먹 구멍으로 볼 범위: 끼워 맞춘 무기 축에서 옆으로 이만큼(프레임 px) 안 · 손잡이 가운데에서 날 쪽으로 무기 길이의 이 비율까지 (날 위의 틈은 주먹이 아니다)
HOLE_SIDE = 18
HOLE_TOWARD_TIP = 0.3
## 주먹 범위: 구멍 둘레 색(장갑 · 손)과 비슷하거나 윤곽선인 픽셀만 주먹으로 보고, 구멍에서 무기 축을 따라 양쪽으로 주먹이 끝나는 데까지 잰다.
## 축 옆으로 이만큼(px)의 띠에서 절반 이상이 주먹이면 주먹, 이만큼(px) 연속으로 아니면 끝, 한쪽 최대 · 최소(px)
FIST_COLOR_DE = 24.0
FIST_OUTLINE_L = 32.0
FIST_STRIP = 3
FIST_GAP = 3
FIST_REACH = (4.0, 30.0)


def fist_span(body: np.ndarray, centre: tuple[float, float], deg: float) -> tuple[float, float] | None:
    """그 프레임의 주먹이 무기 축을 따라 어디까지인가: (끝 쪽으로, 손잡이 끝 쪽으로) 프레임 px. 손잡이를 숨길 구간 = 이 범위.
    구멍은 주먹 한가운데가 아닐 수 있다(마법사는 주먹 맨 위) → 반지름 하나가 아니라 양쪽을 따로 잰다. 못 재면 None"""
    h, w = body.shape[:2]
    cx, cy = float(centre[0]), float(centre[1])
    lab = cv2.cvtColor(body[:, :, :3].astype(np.float32) / 255.0, cv2.COLOR_RGB2LAB)
    opaque = body[:, :, 3] > 128
    yy, xx = np.mgrid[0:h, 0:w]
    dist = np.hypot(xx - cx, yy - cy)
    ring = opaque & (dist >= 3) & (dist <= 10) & (lab[:, :, 0] > FIST_OUTLINE_L + 6)
    if ring.sum() < 12:
        return None
    colour = np.median(lab[ring], axis=0)
    like = opaque & ((np.linalg.norm(lab - colour, axis=2) < FIST_COLOR_DE) | (lab[:, :, 0] < FIST_OUTLINE_L))
    like |= dist <= 4
    th = math.radians(deg)
    tip = np.array([math.sin(th), -math.cos(th)])
    side = np.array([tip[1], -tip[0]])
    out = []
    for sign in (1.0, -1.0):
        reach, miss, t = 0.0, 0, 1.0
        while t <= FIST_REACH[1] and miss < FIST_GAP:
            hits = 0
            for k in range(-FIST_STRIP, FIST_STRIP + 1):
                x, y = np.array([cx, cy]) + tip * sign * t + side * k
                xi, yi = int(round(x)), int(round(y))
                hits += int(0 <= xi < w and 0 <= yi < h and like[yi, xi])
            if hits * 2 >= FIST_STRIP * 2 + 1:
                reach, miss = t, 0
            else:
                miss += 1
            t += 1.0
        out.append(float(np.clip(reach, *FIST_REACH)))
    return out[0], out[1]


## 칠해진 구멍(투명 대신 흰 점으로 그려진 주먹 구멍): 밝기(Lab L) 이상 · 채도(ab 거리) 이하 · 넓이 범위 · 손잡이 가운데에서 축 방향 거리(무기 길이 비율) 안
PAINTED_L = 82.0
PAINTED_CHROMA = 14.0
PAINTED_AREA = (3, 160)
PAINTED_ALONG = 0.22


def punch_painted_hole(body: np.ndarray, entry: dict, fit: dict) -> int:
    """AI 가 주먹 구멍을 투명(초록) 대신 흰 점으로 칠한 프레임: 무기 손잡이 근처의 작은 흰 덩어리를 진짜 구멍(투명)으로 뚫는다.
    안 뚫으면 구멍을 못 찾아 손 자리가 어긋나고, 주먹에 흰 점이 남는다. 뚫은 픽셀 수를 돌려준다"""
    lab = cv2.cvtColor(body[:, :, :3].astype(np.float32) / 255.0, cv2.COLOR_RGB2LAB)
    light = (body[:, :, 3] > 128) & (lab[:, :, 0] >= PAINTED_L) & (np.hypot(lab[:, :, 1], lab[:, :, 2]) <= PAINTED_CHROMA)
    n, comp, stats, cents = cv2.connectedComponentsWithStats(light.astype(np.uint8), 8)
    inv = cv2.invertAffineTransform(placement(entry, fit["main"], fit["deg"], fit["s"]))
    length = float(entry["end_y"] - entry["tip_y"])
    done = 0
    for i in range(1, n):
        area = int(stats[i][4])
        if not PAINTED_AREA[0] <= area <= PAINTED_AREA[1] or max(stats[i][2], stats[i][3]) > 18:
            continue
        p = inv @ np.array([cents[i][0], cents[i][1], 1.0])
        if abs(p[0] - entry["grip"][0]) * fit["s"] >= HOLE_SIDE or abs(p[1] - entry["grip"][1]) > length * PAINTED_ALONG:
            continue
        ring = cv2.dilate((comp == i).astype(np.uint8), _disk(3)) > 0
        around = ring & (comp != i)
        if (body[:, :, 3][around] > 128).mean() < 0.95 or (lab[:, :, 0][around] < 60).mean() < 0.8:
            continue
        body[:, :, 3][cv2.dilate((comp == i).astype(np.uint8), _disk(1)) > 0] = 0
        done += area
    return done


def _holes(body_a: np.ndarray) -> list[tuple[float, float, int]]:
    """몸 안에 갇힌 투명 구멍 (주먹 구멍 후보): (x, y, 넓이)"""
    clear = (body_a < 64).astype(np.uint8)
    n, lab, stats, cents = cv2.connectedComponentsWithStats(clear, 4)
    h, w = clear.shape
    out = []
    for i in range(1, n):
        x, y, bw, bh, area = stats[i]
        if x == 0 or y == 0 or x + bw >= w or y + bh >= h or area > 600:
            continue
        out.append((float(cents[i][0]), float(cents[i][1]), int(area)))
    return out


def measure(v: np.ndarray, body_a: np.ndarray, entry: dict, alpha: np.ndarray, fit: dict, fist_px: float) -> dict:
    """끼워 맞춘 무기에서 손 위치(주먹 구멍 또는 가려진 구간, 무기 그림 y) · 앞/뒤 층을 잰다. 손 위치는 지팡이 grip 비율 보정에 쓴다."""
    h, w = v.shape
    m = placement(entry, fit["main"], fit["deg"], fit["s"])
    inv = cv2.invertAffineTransform(m)
    pred = cv2.warpAffine(alpha, m, (w, h), flags=cv2.INTER_LINEAR) > 0.5
    vd = cv2.dilate(v.astype(np.uint8), _disk(2)) > 0
    hidden = pred & (body_a > 128) & ~vd
    top, end = int(entry["tip_y"]), int(entry["end_y"])
    occ = np.zeros(end - top + 1, bool)
    ys, xs = np.nonzero(hidden)
    hy = (inv[1, 0] * xs + inv[1, 1] * ys + inv[1, 2]).astype(int) - top
    occ[np.clip(hy[(hy >= 0) & (hy < occ.size)], 0, occ.size - 1)] = True
    occ = cv2.morphologyEx(occ.astype(np.uint8)[None, :], cv2.MORPH_CLOSE, np.ones((1, 7), np.uint8))[0] > 0
    runs, i = [], 0
    while i < occ.size:
        if occ[i]:
            j = i
            while j + 1 < occ.size and occ[j + 1]:
                j += 1
            runs.append((i + top, j + top))
            i = j + 1
        else:
            i += 1
    grip_y = float(entry["grip"][1])
    hole_y, hole_xy = None, None
    for hx, hyy, _ in _holes(body_a):
        p = inv @ np.array([hx, hyy, 1.0])
        if abs(p[0] - entry["grip"][0]) * fit["s"] < HOLE_SIDE and grip_y - (end - top) * HOLE_TOWARD_TIP <= p[1] <= end:
            if hole_y is None or abs(p[1] - grip_y) < abs(hole_y - grip_y):
                hole_y, hole_xy = float(p[1]), (float(hx), float(hyy))
    if not runs:
        return {"hand_y": hole_y if hole_y is not None else grip_y, "fist": 0.0, "layer": "front", "hole": hole_y is not None, "hole_xy": hole_xy}
    want = hole_y if hole_y is not None else grip_y
    run = min(runs, key=lambda r: 0 if r[0] <= want <= r[1] else min(abs(r[0] - want), abs(r[1] - want)))
    hand_y = hole_y if hole_y is not None else (run[0] + run[1]) * 0.5
    return {"hand_y": hand_y, "fist": (run[1] - run[0]) * fit["s"], "hole": hole_y is not None, "hole_xy": hole_xy, "run": run,
            "layer": _side(v, body_a, m, entry, 0.0, grip_y - fist_px * 0.5 / fit["s"]),
            "tail": _side(v, body_a, m, entry, grip_y + fist_px * 0.5 / fit["s"], float(entry["end_y"]) + 1.0)}


def _side(v: np.ndarray, body_a: np.ndarray, m: np.ndarray, entry: dict, y_from: float, y_to: float) -> str:
    """무기 머리(또는 꼬리) 토막이 원본에서 몸 앞에 보였나(front), 몸에 가려졌나(back).
    무기 축(가운데 선)을 따라 몸 위에 놓인 점마다: 원래 무기 픽셀이 있으면 보임, 없으면 가림. 축만 보므로 무기 굵기 차이에 흔들리지 않는다."""
    h, w = v.shape
    vd = cv2.dilate(v.astype(np.uint8), _disk(3)) > 0
    shown = hidden = 0
    for y in np.arange(max(y_from, entry["tip_y"]), min(y_to, entry["end_y"]), 2.0):
        x, yy = m @ np.array([entry["grip"][0], y, 1.0])
        xi, yi = int(round(x)), int(round(yy))
        if not (0 <= xi < w and 0 <= yi < h) or body_a[yi, xi] <= 128:
            continue
        if vd[yi, xi]:
            shown += 1
        else:
            hidden += 1
    return "back" if hidden > max(4, 2 * shown) else "front"


def grip_band(entry: dict, fist: float | list, s: float) -> tuple[float, float]:
    """몸 뒤로 보내는 손잡이 토막의 구간 (세운 무기 그림 y). EquipPose.solve 와 같은 식.
    fist = 그 프레임에서 잰 주먹 범위 [끝 쪽, 손잡이 끝 쪽](rig frames.N.fist) 또는 용사 기본 주먹 길이(rig fist, 가운데에서 절반씩)"""
    gy = float(entry["grip"][1])
    if isinstance(fist, (list, tuple)):
        return gy - float(fist[0]) / s, gy + float(fist[1]) / s
    half = float(fist) * 0.5 / s
    return gy - half, gy + half


def render(body: np.ndarray, rig: dict, fist: float, entry: dict, held: np.ndarray, s: float, deg_add: float = 0.0) -> np.ndarray:
    """주먹 샌드위치로 무기를 입힌 그림 (EquipPose 와 같은 규칙): 손잡이 토막은 몸 뒤, 머리는 layer, 꼬리는 tail 에 따라."""
    h, w = body.shape[:2]
    m = placement(entry, tuple(rig["main"]), float(rig["deg"]) + deg_add, s)
    cut_a, cut_b = grip_band(entry, rig.get("fist", fist), s)
    rows = np.arange(held.shape[0])[:, None]
    bands = {"grip": (rows >= cut_a) & (rows < cut_b)}
    bands["head"] = rows < cut_a
    bands["tail"] = rows >= cut_b
    layers = {}
    for k, band in bands.items():
        piece = held * band[:, :, None]
        layers[k] = cv2.warpAffine(piece.astype(np.uint8), m, (w, h), flags=cv2.INTER_LINEAR)
    head_back = rig.get("layer", "front") == "back"
    tail_back = rig.get("tail", rig.get("layer", "front")) == "back"
    order = ["grip"] + (["head"] if head_back else []) + (["tail"] if tail_back else []) + ["body"]
    order += ([] if head_back else ["head"]) + ([] if tail_back else ["tail"])
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for k in order:
        out.alpha_composite(Image.fromarray(body if k == "body" else layers[k], "RGBA"))
    return np.array(out)


def body_frame(cls: str, i: int) -> tuple[np.ndarray, np.ndarray, np.ndarray, float] | None:
    """i 번 프레임: (원본, 맨손 몸, 무기 마스크, 맞추기 상관도). 생성 그림이 없으면 None."""
    gen = RAW / f"{cls}_body" / f"gen_{i:02d}.png"
    if not gen.exists():
        return None
    a = load_rgba(frame_paths(cls)[i])
    lay = layouts(cls).get(f"{i:02d}")
    if lay is None:
        sys.exit(f"{cls} src_{i:02d} 배치 기록(src.json) 없음 → prepare {cls} --only {i}")
    gw, cc = register(a, keyed(gen), lay)
    mask = weapon_mask(a, gw)
    return a, compose(a, gw, mask), mask, cc


def sources_md5(cls: str) -> str:
    """몸 세트를 만든 재료(무장 프레임 · 생성 그림 · 기본 무기 이음점)의 지문 — 재료가 바뀌었는데 process 를 안 돌리면 lint 가 잡는다."""
    import hashlib
    h = hashlib.md5()
    raw = RAW / f"{cls}_body"
    files = frame_paths(cls) + sorted(raw.glob("gen_*.png")) + sorted(raw.glob("head_gen_*.png")) + sorted(raw.glob("face_gen_*.png")) + sorted(raw.glob("head_src_*.json"))
    for f in files:
        h.update(f.name.encode())
        h.update(f.read_bytes())
    h.update(json.dumps(starter_of(cls)["entry"].get("grip"), sort_keys=True).encode())
    return h.hexdigest()


def process(cls: str) -> None:
    frames = frame_paths(cls)
    st = starter_of(cls)
    entry, held = st["entry"], held_rgba(st["entry"])
    alpha = held[:, :, 3].astype(np.float32) / 255.0
    made = []
    for i in range(len(frames)):
        r = body_frame(cls, i)
        if r is None:
            print(f"  -- {i:02d}: 생성 그림 없음 (generate {cls} --only {i})")
            continue
        a, body, mask, cc = r
        made.append((i, a, body, mask, cc, fit_weapon(mask, body[:, :, 3], entry, alpha)))
    missing = sorted(set(range(len(frames))) - {m[0] for m in made})
    if missing and not set(missing) <= set(armed_meta(cls).get("keep_head", [])):
        sys.exit(f"{cls}: {len(missing)} 프레임이 없어 몸 세트를 만들지 않음 (게임은 무장 그림으로 돈다)")
    if missing:
        print(f"  !! 생성 안 된 방향 대기 {missing} 은 빼고 만든다 — 그 방향은 게임이 반대쪽을 뒤집어 대신. 생성 후 다시 process")
    s_med = float(np.median([f[5]["s"] for f in made]))
    out_dir = SPRITES / f"{cls}_body"
    out_dir.mkdir(parents=True, exist_ok=True)
    rig = {"fist": 0.0, "frames": {}}
    hand_ratios, report = [], []
    for i, a, body, mask, cc, free in made:
        fit = free
        if abs(free["s"] / s_med - 1.0) > FREE_SCALE_TOL:
            fit = fit_weapon(mask, body[:, :, 3], entry, alpha, s_med, free["deg"])
        punched = punch_painted_hole(body, entry, fit)
        meas = measure(mask, body[:, :, 3], entry, alpha, fit, FIST_RATIO * content_h(cls))
        hand = meas.get("hole_xy") or fit["main"]
        moved = float(np.hypot(hand[0] - fit["main"][0], hand[1] - fit["main"][1]))
        rig["frames"][str(i)] = {"main": [round(float(hand[0]), 1), round(float(hand[1]), 1)],
                                 "deg": round(fit["deg"], 1), "layer": meas["layer"], "tail": meas["tail"]}
        span = fist_span(body, hand, fit["deg"]) if meas["hole"] else None
        if span is not None:
            rig["frames"][str(i)]["fist"] = [round(span[0], 1), round(span[1], 1)]
        hand_ratios.append((entry["end_y"] - meas["hand_y"]) / (entry["end_y"] - entry["tip_y"]))
        save_rgba(body, out_dir / f"frame_{i:02d}.png")
        ok = cc >= 0.9 and fit["iou"] >= QA_WEAPON_IOU
        report.append(ok)
        print(f"  {'ok' if ok else '!!'} {i:02d}: 맞추기 {cc:.3f} · 무기 겹침 {fit['iou']:.2f} · 각도 {fit['deg']:.0f} · 손 {'구멍' if meas['hole'] else '가림'}"
              f"{f' → 손잡이를 구멍으로 {moved:.0f}px' if meas['hole'] else ''}{f' · 주먹 끝쪽 {span[0]:.0f} · 손잡이쪽 {span[1]:.0f}px' if span else ''}{' (흰 점을 구멍으로 뚫음)' if punched else ''} · 머리 {meas['layer']} · 꼬리 {meas['tail']}")
    rig["fist"] = round(FIST_RATIO * content_h(cls), 1)
    meta = json.loads((SPRITES / cls / f"{cls}.json").read_text(encoding="utf-8"))
    meta["name"] = f"{cls}_body"
    meta["anims"] = {k: v for k, v in meta["anims"].items() if not set(v.get("frames", [])) & set(missing)}
    meta["keep_head"] = [n for n in meta.get("keep_head", []) if n not in missing]
    for n in missing:
        for stale in (out_dir / f"frame_{n:02d}.png", out_dir / f"frame_{n:02d}_over.png"):
            stale.unlink(missing_ok=True)
    pose = pose_frame(cls, made[0][2], len(frames))
    if pose is not None:
        save_rgba(pose, out_dir / f"frame_{len(frames):02d}.png")
        meta["anims"]["pose"] = {"frames": [len(frames)], "fps": 8, "loop": False}
        meta["frame_count"] = len(frames) + 1
        fist = pose_fist(pose)
        if fist is None:
            print(f"   !! 착용 샷 주먹 구멍을 못 찾음 → rig_fix.json frames.{len(frames)} 에 main · deg 를 줄 것")
        else:
            rig["frames"][str(len(frames))] = {"main": [round(fist[0], 1), round(fist[1], 1)], "deg": POSE_DEG, "layer": "front", "tail": "back"}
            print(f"   pose 리그: 주먹 구멍 {fist[0]:.0f},{fist[1]:.0f} · 각도 {POSE_DEG}")
    with_head = {i: body for i, _, body, _, _, _ in made}
    if pose is not None:
        with_head[len(frames)] = pose
    layered = split_heads(cls, with_head, rig, out_dir)
    if layered:
        save_portrait(cls, out_dir, rig)
    (out_dir / f"{cls}_body.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    rig["source_md5"] = sources_md5(cls)
    (out_dir / "rig.json").write_text(json.dumps(rig, ensure_ascii=False, indent="\t"), encoding="utf-8")
    length = s_med * (entry["end_y"] - entry["tip_y"]) / content_h(cls) / st["scale"]
    print(f"→ {out_dir.relative_to(ROOT)}: 프레임 {len(made)}{' + pose' if pose is not None else ''}, 주먹 {rig['fist']}px")
    print(f"   보정값: weapon_types '{st['type']['id']}' length ≈ {length:.3f} (지금 {st['type']['length']}), "
          f"손 위치 grip ≈ {float(np.median(hand_ratios)):.3f} (지금 {st['type']['grip']})")
    if not all(report):
        print("   !! 검수 미달 프레임이 있다 — preview 로 보고 그 프레임만 generate --only 로 다시 만들 것")


def layered(body: np.ndarray, frame: dict, heads_meta: dict, body_dir: Path, weapon: tuple | None) -> np.ndarray:
    """세 겹을 합친 그림 (게임과 같은 순서): 무기 손잡이 → 몸 → 머리 → 머리 위 덮개 → 무기 앞 토막. weapon = (entry, held, s, fist) 또는 None.
    주먹이 덮개 안에 있으면(head.fist_over) 손잡이는 머리 위 · 덮개 아래 — 주먹 구멍으로 머리가 아니라 손잡이가 보인다"""
    h, w = body.shape[:2]
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pieces = {}
    if weapon is not None:
        entry, held, s, fist = weapon
        m = placement(entry, tuple(frame["main"]), float(frame["deg"]), s)
        cut_a, cut_b = grip_band(entry, frame.get("fist", fist), s)
        rows = np.arange(held.shape[0])[:, None]
        for k, band in (("grip", (rows >= cut_a) & (rows < cut_b)), ("head", rows < cut_a), ("tail", rows >= cut_b)):
            pieces[k] = cv2.warpAffine((held * band[:, :, None]).astype(np.uint8), m, (w, h), flags=cv2.INTER_LINEAR)
    back = [k for k in ("head", "tail") if k in pieces and frame.get("layer" if k == "head" else "tail", "front") == "back"]
    hd = frame.get("head")
    grip_over = bool(hd and hd.get("fist_over"))
    for k in ([] if grip_over else ["grip"]) + back:
        if k in pieces:
            out.alpha_composite(Image.fromarray(pieces[k], "RGBA"))
    out.alpha_composite(Image.fromarray(body, "RGBA"))
    if hd:
        meta = heads_meta[hd["variant"]]
        img = load_rgba(body_dir / meta["file"])
        hm = head_matrix(tuple(meta["anchor"]), tuple(hd["main"]), float(hd["deg"]), float(hd["scale"]))
        out.alpha_composite(Image.fromarray(cv2.warpAffine(img, hm, (w, h), flags=cv2.INTER_LINEAR), "RGBA"))
        if grip_over and "grip" in pieces:
            out.alpha_composite(Image.fromarray(pieces["grip"], "RGBA"))
        if hd.get("over"):
            out.alpha_composite(Image.fromarray(load_rgba(body_dir / hd["over"]), "RGBA"))
    for k in ("head", "tail"):
        if k in pieces and k not in back:
            out.alpha_composite(Image.fromarray(pieces[k], "RGBA"))
    return np.array(out)


def save_portrait(cls: str, out_dir: Path, rig: dict) -> None:
    """카드 초상: 대기 프레임 세 겹(몸 · 머리 · 기본 무기)을 합쳐 내용 둘레만 → <class>_body/portrait.png"""
    st = starter_of(cls)
    entry = st["entry"]
    s = content_h(cls) * float(st["type"]["length"]) * st["scale"] / (entry["end_y"] - entry["tip_y"])
    img = layered(load_rgba(out_dir / "frame_00.png"), rig["frames"]["0"], rig["heads"], out_dir, (entry, held_rgba(entry), s, FIST_RATIO * content_h(cls)))
    ys, xs = np.nonzero(img[:, :, 3] > 16)
    m = 8
    save_rgba(img[max(0, ys.min() - m):ys.max() + m, max(0, xs.min() - m):xs.max() + m], out_dir / "portrait.png")


## 착용 샷: 치켜든 주먹으로 무기를 위로 든다 — 살짝 바깥(왼쪽 위)으로 기울여 얼굴을 가리지 않게
POSE_DEG = -12.0
POSE_HOLE_MIN = 15


def pose_fist(pose: np.ndarray) -> tuple[float, float] | None:
    """착용 샷의 주먹: 내용 위쪽 절반에서 가장 큰 갇힌 구멍(주먹 사이로 보이는 배경)의 가운데"""
    top, bottom, _, _ = _content_box(pose)
    holes = [h for h in _holes(pose[:, :, 3]) if h[2] >= POSE_HOLE_MIN and h[1] < top + (bottom - top) * 0.5]
    if not holes:
        return None
    x, y, _ = max(holes, key=lambda h: h[2])
    return x, y


def pose_frame(cls: str, idle_body: np.ndarray, index: int) -> np.ndarray | None:
    """착용 샷: 생성 그림을 맨손 대기 프레임과 같은 크기 · 같은 발 선으로. 크기는 고쳐 그린 원본(src_00)과 같은 배치라 생성 그림 → 프레임 배율을
    src 배치로 정하고, 위치는 얼굴·머리 맞추기. 리그는 rig_fix.json 으로 준다."""
    gen = RAW / f"{cls}_body" / "gen_pose.png"
    lay = layouts(cls).get("00")
    if not gen.exists() or lay is None:
        return None
    g = keyed(gen)
    k = (SRC_CANVAS / g.shape[1]) / float(lay["scale"])
    small = cv2.resize(g, None, fx=k, fy=k, interpolation=cv2.INTER_AREA)
    ys, xs = np.nonzero(small[:, :, 3] > 128)
    fig = small[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    out, v = place_like(fig, idle_body)
    print(f"   pose: 배율 {k:.3f} (src 배치), 머리 맞추기 {v:.2f}")
    return out


def preview(cls: str) -> None:
    """세 겹 확인: 프레임마다 원본(무장) | 몸만 | 그 용사의 무기마다 세 겹을 합친 모습 → art/build/rig_<class>.png"""
    body_dir = SPRITES / f"{cls}_body"
    rig = json.loads((body_dir / "rig.json").read_text(encoding="utf-8"))
    fix_path = body_dir / "rig_fix.json"
    fix = json.loads(fix_path.read_text(encoding="utf-8")) if fix_path.exists() else {}
    rig["fist"] = fix.get("fist", rig["fist"])
    for k, v in fix.get("frames", {}).items():
        rig["frames"].setdefault(k, {}).update(v)
    meta = weapon_meta()
    types = {r["id"]: r for r in csv_rows("weapon_types")}
    weapons = [r for r in csv_rows("weapons") if r["class"] == cls]
    tiles = []
    for f in sorted(body_dir.glob("frame_[0-9][0-9].png")):
        i = int(f.stem[6:])
        body = load_rgba(f)
        armed = frame_paths(cls)[i] if i < len(frame_paths(cls)) else None
        row = [load_rgba(armed) if armed else np.zeros_like(body), body]
        for wpn in weapons:
            art = (wpn.get("art") or "").strip() or wpn["id"]
            if art not in meta or str(i) not in rig["frames"]:
                continue
            e = meta[art]
            sc = content_h(cls) * float(types[wpn["type"]]["length"]) * float(wpn.get("scale") or 1) / (e["end_y"] - e["tip_y"])
            row.append(layered(body, rig["frames"][str(i)], rig.get("heads", {}), body_dir, (e, held_rgba(e), sc, float(rig["fist"]))))
        tiles.append(row)
    h, w = tiles[0][0].shape[:2]
    cols = max(len(r) for r in tiles)
    sheet = Image.new("RGBA", (w * cols, h * len(tiles)), (110, 150, 110, 255))
    for y, row in enumerate(tiles):
        for x, t in enumerate(row):
            sheet.alpha_composite(Image.fromarray(t, "RGBA"), (x * w, y * h))
    BUILD.mkdir(parents=True, exist_ok=True)
    out = BUILD / f"rig_{cls}.png"
    sheet.save(out)
    print(f"→ {out.relative_to(ROOT)}  (열: 원본 | 몸만 | " + " | ".join(r["id"] for r in weapons) + ")")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["pad", "recenter", "sheet", "extend", "motion", "directions", "idle-dirs", "redo-dirs", "fix", "prepare", "generate", "heads", "process", "preview"])
    ap.add_argument("cls")
    ap.add_argument("--only", default="", help="prepare · generate: 이 프레임 번호만 (쉼표)")
    ap.add_argument("--pose", action="store_true", help="generate: 착용 샷(pose)도")
    ap.add_argument("--plan", default="directions", help="directions: body_prompts.json 의 어느 시트 계획 (예: back_redo — 일부 방향만 다시, \"write\" 의 방향만 덮어씀)")
    a = ap.parse_args()
    only = [int(x) for x in a.only.split(",") if x.strip()]
    if a.cmd == "pad":
        pad(a.cls)
    elif a.cmd == "recenter":
        recenter(a.cls)
    elif a.cmd == "sheet":
        sheet(a.cls)
    elif a.cmd == "extend":
        extend(a.cls)
    elif a.cmd == "motion":
        motion(a.cls)
    elif a.cmd == "directions":
        directions(a.cls, a.plan)
    elif a.cmd == "idle-dirs":
        idle_dirs(a.cls)
    elif a.cmd == "redo-dirs":
        redo_dirs(a.cls, a.plan)
    elif a.cmd == "fix":
        fix(a.cls)
    elif a.cmd == "heads":
        heads(a.cls, only)
    elif a.cmd == "prepare":
        prepare(a.cls, only)
    elif a.cmd == "generate":
        generate(a.cls, only, a.pose)
    elif a.cmd == "process":
        process(a.cls)
    else:
        preview(a.cls)


if __name__ == "__main__":
    main()
