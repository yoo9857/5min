"""용사 방향 공격 (docs/DESIGN_HERO_EQUIP.md 11장): 방향마다 공격 한 번(예비 동작 → 휘두르기 → 타격 → 마무리) 4장 시트 → 프레임 · 리그 · 검수.

  python tools/art/hero_attack.py sheet   <class> <방향>    # 4장 시트 생성 → art/sprites/raw/<class>_body/attack_<방향>.png
  python tools/art/hero_attack.py build   <class> [방향…]   # 시트 → 프레임 · 리그 · 검수 → art/sprites/<class>_attack/<방향>/ (frame_NN.png · attack.json)
  python tools/art/hero_attack.py preview <class> <방향>    # 그 용사의 무기마다 입혀 본 모습 → art/build/attack_<class>_<방향>.png · _<무기>.webp
  다음: python tools/art/rig_heroes.py process <class>     # 검수를 통과한 공격을 몸 세트에 합친다 (애니메이션 attack_<방향>)

달리기(hero_run.py)와 같은 방식: 무기는 시트에 그리되 전체를 색 열쇠로 칠하게 하고, 그 색에서 무기 자리 · 각도를 읽은 뒤 지운다.
달리기와 다른 점:
- 한 번 치는 동작이라 둘째 걸음(swap)이 없다. 장 수 · 장별 시간 · 타격 장은 지시문 계획(body_prompts.json attack)이 정한다 — ↘ 원본 공격과 같은 박자.
- 움직임 기준은 ↘ 원본 공격 4장(무장 프레임)을 둘째 그림으로 준다. 그 그림의 무기는 색 열쇠가 아니므로 지시문에 따로 적는다.
- 웅크리고 내딛는 동작이라 키가 장마다 다르다 → 배율은 머리 너비로, 확인은 가장 곧게 선 장의 키로.
- 무기 각도 · 앞뒤는 장마다 다르다 (달리기처럼 하나로 묶지 않는다). 검수는 칼이 실제로 돌았는지(swing_min)를 본다.
"""
import argparse, hashlib, json, math, subprocess, sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
sys.path.insert(0, str(Path(__file__).resolve().parent))
import hero_run as HR  # noqa: E402
import hero_spec as H  # noqa: E402
import rig_heroes as R  # noqa: E402
from rig_sources import RUN_DIRS as DIRS  # noqa: E402

ROOT = R.ROOT
ROWS = 2
## 배율: 머리 너비로 잰 값이 가장 곧게 선 장의 키로 잰 값과 이만큼 넘게 다르면 키를 쓴다
HEAD_K_TOL = 0.2
## 기준 그림 사이 초록 여백 (px)
REF_GAP = 80
## 검수 기준 (하나라도 넘으면 탈락 — 몸 세트에 합치지 않는다)
QA = {
    "weapon_iou_min": 0.6,       # 무기 맞춤 (색 열쇠 자리 ↔ 기본 무기 그림 겹침)
    "weapon_scale_max": 0.35,    # 장마다 잰 무기 크기가 중앙값에서 벗어난 정도 — 크면 무기가 짧게(원근) 그려졌거나 가려진 것
    "swing_min": 60,             # 예비 동작 → 마무리까지 칼이 돈 각도 합 (도) — 작으면 칼이 안 움직인 것
    "change_min": 15,            # 이웃 장의 실루엣 차이 (%) 가장 작은 값 — 작으면 같은 자세를 두 번 그린 것
    "colour_drift_max": 5.0,     # 장 사이 부위 색 흔들림 (ΔE)
    "spec_de_max": H.TOL_DE,     # 규격색 대비 (ΔE)
    "key_left_max": 10,          # 남은 열쇠색 픽셀
    "edge_px_max": 0,            # 프레임 가장자리에 닿은 몸 픽셀 — 있으면 몸이 잘린 것
    "head_ratio_min": 0.85,      # 장마다 머리 너비 ÷ 그 방향 대기의 머리 너비 — 장마다 캐릭터 크기가 달라 보이면 안 된다
    "head_ratio_max": 1.18,
    "fist_span_min": 16,         # 무기 축을 따라 잰 주먹 길이 (px, 양쪽 합) 가장 작은 값
}


def plan_of(cls: str) -> dict:
    plan = json.loads(R.PROMPTS.read_text(encoding="utf-8"))[cls].get("attack")
    if not plan:
        sys.exit(f"{cls}: body_prompts.json 에 attack 계획이 없다")
    return plan


def sheet_path(cls: str, direction: str) -> Path:
    return R.RAW / f"{cls}_body" / f"attack_{direction}.png"


def out_dir(cls: str, direction: str) -> Path:
    return R.SPRITES / f"{cls}_attack" / direction


def prompt_of(cls: str, direction: str) -> str:
    plan = plan_of(cls)
    fields = {k: v for k, v in plan["dirs"][direction].items() if k not in ("head", "qa")}
    return plan["sheet"].format(who=plan["who"], cloth=plan["cloth"], weapon=plan["weapon"], key=plan["key"], key_name=plan["key_name"], **fields) + " " + H.spec_text(cls)


def _montage(cls: str, numbers: list[int], name: str) -> Path:
    """무장 프레임 몇 장을 초록 위에 나란히 (기준 그림) → art/build/<name>.png"""
    figs = [Image.open(R.frame_paths(cls)[n]).convert("RGBA") for n in numbers]
    figs = [f.crop(f.getbbox()) for f in figs]
    w = sum(f.width for f in figs) + REF_GAP * (len(figs) + 1)
    h = max(f.height for f in figs) + REF_GAP * 2
    canvas = Image.new("RGBA", (w, h), (0, 255, 0, 255))
    x = REF_GAP
    for f in figs:
        canvas.alpha_composite(f, (x, h - REF_GAP - f.height))
        x += f.width + REF_GAP
    out = ROOT / "art/build" / f"{name}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out)
    return out


def sheet(cls: str, direction: str) -> None:
    out = sheet_path(cls, direction)
    if out.exists():
        sys.exit(f"이미 있음: {out.relative_to(ROOT)} (다시 뽑으려면 지운다)")
    plan = plan_of(cls)
    anims = R.armed_meta(cls)["anims"]
    name = "idle" if direction == "down_right" else f"idle_{direction}"
    if name not in anims:
        sys.exit(f"{cls}: '{name}' 대기 그림이 없다 → 먼저 방향 대기 (rig_heroes.py directions · idle-dirs)")
    ref = _montage(cls, [int(anims[name]["frames"][0])], f"ref_attack_{cls}_{direction}")
    prompt = prompt_of(cls, direction)
    cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), prompt, "--kind", "sprites", "--style", "char",
           "--aspect", "landscape", "--ref", str(ref)]
    if plan.get("motion_frames") and direction != "down_right":
        cmd[3] += " " + plan["motion_ref_text"]
        cmd += ["--ref", str(_montage(cls, [int(n) for n in plan["motion_frames"]], f"ref_attack_motion_{cls}"))]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    print((r.stdout or r.stderr).strip())


def build(cls: str, direction: str) -> bool:
    plan = plan_of(cls)
    key = plan["key"]
    count = len(plan["durations"])
    clash = HR.key_clash(cls, key)
    if clash:
        sys.exit(f"{cls}: 색 열쇠 {key} 가 캐릭터 색과 겹친다 {clash} → body_prompts.json attack.key 를 다른 색으로")
    src = sheet_path(cls, direction)
    if not src.exists():
        sys.exit(f"시트 없음 → hero_attack.py sheet {cls} {direction}")
    ref = HR.ref_frame(cls, direction)
    ys = np.nonzero(ref[:, :, 3] > 128)[0]
    ref_h = int(ys.max() - ys.min() + 1)
    band = int(ref_h * HR.HEAD_BAND)
    ref_hw = HR._head_w(ref[:, :, 3] > 128, band)
    figs = HR.slice_sheet(src, key, count, ROWS)
    bare_a = [(f[:, :, 3] > 128) & ~r for f, r, _ in figs]
    tall = float(max(np.ptp(np.nonzero(a)[0]) + 1 for a in bare_a))
    k_h = ref_h / tall
    k = float(np.median([ref_hw / HR._head_w(a, max(1, int(band / k_h))) for a in bare_a]))
    if abs(k / k_h - 1.0) > HEAD_K_TOL:
        print(f"   배율: 머리 너비 {k:.3f} 가 키 {k_h:.3f} 와 {abs(k / k_h - 1) * 100:.0f}% 달라 키를 쓴다")
        k = k_h
    canv, rods = [], []
    for fig, r, _ in figs:
        big, rb = HR._scaled(fig, r, k)
        bare = big.copy()
        bare[:, :, 3] = np.where(rb, 0, bare[:, :, 3])
        placed, _ = R.place_like(bare, ref)
        py, px = np.nonzero(placed[:, :, 3] > 128)
        sy, sx = np.nonzero(bare[:, :, 3] > 128)
        c, rc = HR._put(ref, big, rb, int(px.min() - sx.min()), int(py.min() - sy.min()))
        canv.append(c)
        rods.append(rc)
    spec = H.load_spec(cls)
    centers = np.array([p["lab"] for p in spec["palette"]], np.float32)
    bodies = [HR._drop_islands(HR.lock_colours(HR.remove_weapon(c, rc, key), centers)) for c, rc in zip(canv, rods)]
    rig = json.loads((R.SPRITES / f"{cls}_body" / "rig.json").read_text(encoding="utf-8"))
    d = plan["dirs"][direction]
    heads = []
    if d.get("head"):
        hmeta = rig["heads"][d["head"]]
        himg = R.load_rgba(R.SPRITES / f"{cls}_body" / hmeta["file"])
        heads = [dict(HR.fit_head(b, himg, hmeta["anchor"]), variant=d["head"]) for b in bodies]
    st = R.starter_of(cls)
    entry, held = st["entry"], R.held_rgba(st["entry"])
    alpha = held[:, :, 3].astype(np.float32) / 255.0
    free = [R.fit_weapon(rc, b[:, :, 3], entry, alpha) for rc, b in zip(rods, bodies)]
    s_med = float(np.median([f["s"] for f in free]))
    fist_px = R.FIST_RATIO * R.content_h(cls)
    frames = []
    for body, rc, fit in zip(bodies, rods, free):
        if abs(fit["s"] / s_med - 1.0) > R.FREE_SCALE_TOL:
            fit = dict(R.fit_weapon(rc, body[:, :, 3], entry, alpha, s_med, fit["deg"]), s_free=fit["s"])
        meas = R.measure(rc, np.where(rc, 0, body[:, :, 3]).astype(body.dtype), entry, alpha, fit, fist_px)
        th = math.radians(fit["deg"])
        ry, rx = np.nonzero(rc)
        along = (rx - fit["main"][0]) * math.sin(th) - (ry - fit["main"][1]) * math.cos(th)
        f = {"main": [round(float(fit["main"][0]), 1), round(float(fit["main"][1]), 1)], "deg": round(float(fit["deg"]), 1),
             "layer": meas["layer"], "tail": "front" if int((along < -HR.TAIL_BEYOND).sum()) >= HR.TAIL_SEEN else "back",
             "iou": round(float(fit["iou"]), 2), "s": float(fit.get("s_free", fit["s"]))}
        span = R.fist_span(body, fit["main"], fit["deg"])
        if span is not None:
            f["fist"] = [round(span[0], 1), round(span[1], 1)]
        if heads:
            f["head"] = heads[len(frames)]
        frames.append(f)
    opaque = [b[:, :, 3] > 128 for b in bodies]
    n = len(opaque)
    major = [j for j, p in enumerate(spec["palette"]) if p["share"] >= H.MAJOR_SHARE]
    means = np.array([[H.measure(np.array(R.layered(b, f, rig.get("heads", {}), R.SPRITES / f"{cls}_body", None)), spec)[j]["mean"] for j in major]
                      for b, f in zip(bodies, frames)])
    turns = [abs((frames[i + 1]["deg"] - frames[i]["deg"] + 180.0) % 360.0 - 180.0) for i in range(n - 1)]
    head_ratios = [HR._head_w(a, band) / ref_hw for a in opaque]
    edge = max(int(a[0].sum() + a[-1].sum() + a[:, 0].sum() + a[:, -1].sum()) for a in opaque)
    spans = [sum(f["fist"]) for f in frames if "fist" in f]
    got = {
        "weapon_iou_min": min(f["iou"] for f in frames),
        "weapon_scale_max": round(max(abs(f["s"] / s_med - 1.0) for f in frames), 2),
        "swing_min": round(sum(turns)),
        "change_min": round(min(100.0 * (opaque[i] ^ opaque[i + 1]).sum() / opaque[i].sum() for i in range(n - 1))),
        "colour_drift_max": round(float(np.ptp(means, axis=0).max()), 1),
        "spec_de_max": round(float(np.linalg.norm(means - centers[major][None], axis=2).max()), 1),
        "key_left_max": max(int((HR.key_mask(b[:, :, :3].astype(int), key, False) & (b[:, :, 3] > 40)).sum()) for b in bodies),
        "edge_px_max": edge,
        "head_ratio_min": round(min(head_ratios), 2),
        "head_ratio_max": round(max(head_ratios), 2),
        "fist_span_min": round(min(spans), 1) if spans else 0.0,
    }
    qa = {**QA, **d.get("qa", {})}
    fails = [name for name, limit in qa.items() if (got[name] < limit if name.endswith("_min") else got[name] > limit)]
    out = out_dir(cls, direction)
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("frame_*.png"):
        old.unlink()
    for i, b in enumerate(bodies):
        R.save_rgba(b, out / f"frame_{i:02d}.png")
    degs = [f["deg"] for f in frames]
    for f in frames:
        f.pop("iou")
        f.pop("s")
        if "head" in f:
            f["head"] = {kk: v for kk, v in f["head"].items() if kk != "score"}
    md5 = hashlib.md5(src.read_bytes() + json.dumps(plan, sort_keys=True, ensure_ascii=False).encode()).hexdigest()
    (out / "attack.json").write_text(json.dumps({
        "dir": direction, "fps": plan["fps"], "durations": plan["durations"], "hit": plan["hit"], "frames": frames,
        "qa": got, "pass": not fails, "source_md5": md5,
    }, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    print(f"{cls} {direction}: 배율 {k:.3f} · 칼 각도 {' → '.join(f'{x:.0f}' for x in degs)}")
    for name, limit in qa.items():
        print(f"  {'!!' if name in fails else 'ok'} {name}: {got[name]} (기준 {'≥' if name.endswith('_min') else '≤'} {limit})")
    print(f"→ {out.relative_to(ROOT)} ({n}장) — " + ("검수 통과. 다음: rig_heroes.py process " + cls if not fails else f"검수 미달 {fails} — 몸 세트에 합치지 않는다"))
    return not fails


def preview(cls: str, direction: str) -> None:
    out = out_dir(cls, direction)
    atk = json.loads((out / "attack.json").read_text(encoding="utf-8"))
    body_dir = R.SPRITES / f"{cls}_body"
    rig = json.loads((body_dir / "rig.json").read_text(encoding="utf-8"))
    types = {t["id"]: t for t in R.csv_rows("weapon_types")}
    meta = R.weapon_meta()
    bodies = [R.load_rgba(out / f"frame_{i:02d}.png") for i in range(len(atk["frames"]))]
    bg = (120, 160, 110)
    build_dir = ROOT / "art/build"
    build_dir.mkdir(parents=True, exist_ok=True)
    rows = []
    for w in [x for x in R.csv_rows("weapons") if x["class"] == cls]:
        e = meta[(w.get("art") or "").strip() or w["id"]]
        s = R.content_h(cls) * float(types[w["type"]]["length"]) * float(w.get("scale") or 1) / (e["end_y"] - e["tip_y"])
        tiles = []
        for b, f in zip(bodies, atk["frames"]):
            im = Image.fromarray(np.array(R.layered(b, f, rig.get("heads", {}), body_dir, (e, R.held_rgba(e), s, float(rig["fist"])))), "RGBA")
            c = Image.new("RGBA", im.size, bg + (255,))
            c.alpha_composite(im)
            tiles.append(c.convert("RGB"))
        small = [t.resize((t.width * 2 // 3, t.height * 2 // 3), Image.LANCZOS) for t in tiles]
        small[0].save(build_dir / f"attack_{cls}_{direction}_{w['id']}.webp", save_all=True, append_images=small[1:],
                      duration=[int(round(1000 / atk["fps"] * x * 3)) for x in atk["durations"]], loop=0, lossless=True)
        rows.append(tiles)
    w0, h0 = rows[0][0].size
    sheet_img = Image.new("RGB", (w0 * len(rows[0]), h0 * len(rows)), bg)
    for r, tiles in enumerate(rows):
        for j, t in enumerate(tiles):
            sheet_img.paste(t, (j * w0, r * h0))
    sheet_img.save(build_dir / f"attack_{cls}_{direction}.png")
    print(f"→ art/build/attack_{cls}_{direction}.png (무기마다 한 줄) · attack_{cls}_{direction}_<무기>.webp (세 배 느리게)")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["sheet", "build", "preview"])
    ap.add_argument("cls")
    ap.add_argument("dirs", nargs="*")
    a = ap.parse_args()
    dirs = a.dirs or ([d.name for d in sorted((R.SPRITES / f"{a.cls}_attack").glob("*")) if d.is_dir()] if a.cmd == "build" else [])
    if not dirs:
        sys.exit("방향을 준다 (" + " · ".join(DIRS) + ")")
    for direction in dirs:
        if direction not in plan_of(a.cls)["dirs"]:
            sys.exit(f"'{direction}' 은 {a.cls} attack.dirs 에 없다 — " + " · ".join(plan_of(a.cls)["dirs"]))
    ok = True
    for direction in dirs:
        if a.cmd == "sheet":
            sheet(a.cls, direction)
        elif a.cmd == "build":
            ok = build(a.cls, direction) and ok
        else:
            preview(a.cls, direction)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
