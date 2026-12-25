"""몸 세트 재료의 지문 (rig_heroes.py · lint.py 공용). 표준 라이브러리만 쓴다 — lint 는 OpenCV 없이도(CI) 돌아야 한다.
재료(무장 프레임 · 생성 그림 · 기본 무기 이음점)가 바뀌었는데 process 를 안 돌리면 lint hero-rig 가 이 지문으로 잡는다.
"""
import csv, hashlib, json, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPRITES = ROOT / "art/sprites"
RAW = SPRITES / "raw"
WEAPON_META = ROOT / "art/weapons/weapons.json"
## 달리기 세트(art/sprites/<직업>_run/<방향>/, hero_run.py)를 몸 세트에 합칠 때의 프레임 번호: RUN_BASE + 방향 순서 × RUN_SLOT + 장 번호
RUN_DIRS = ["down_right", "down", "down_left", "left", "up_left", "up", "up_right", "right"]
RUN_BASE = 100
RUN_SLOT = 20
## 방향 공격 세트(art/sprites/<직업>_attack/<방향>/, hero_attack.py)의 프레임 번호: ATTACK_BASE + 방향 순서 × ATTACK_SLOT + 장 번호
ATTACK_BASE = 300
ATTACK_SLOT = 10
MOTION_HEROES = ("knight", "berserker", "lancer", "paladin", "assassin", "priest",
                 "warlock", "frost_witch", "druid", "pyromancer", "bellkeeper",
                 "archivist")


def frame_paths(cls: str) -> list[Path]:
    return sorted((SPRITES / cls).glob("frame_[0-9][0-9].png"))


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


## 지문에 넣을 때 줄바꿈을 LF 로 맞추는 글자 파일 — Windows 에서 CRLF 로 쓴 파일을 git 이 LF 로 바꿔 올리면,
## 같은 재료인데 다른 컴퓨터(macOS · CI)에서 지문이 달라져 lint hero-rig 가 "몸 세트가 예전 것"이라고 잘못 잡았다
TEXT_SUFFIXES = {".json", ".csv", ".txt", ".cjs"}


def _material(f: Path) -> bytes:
    b = f.read_bytes()
    return b.replace(b"\r\n", b"\n") if f.suffix in TEXT_SUFFIXES else b


def stride_md5(cls: str) -> str:
    """검사·마법사 달리기와 공격 시트의 원화·손 보정·관절 등록값을 함께 검사한다."""
    d = SPRITES / f"{cls}_body"
    meta = d / f"{cls}_body.json"
    anims = json.loads(meta.read_text(encoding="utf-8"))["anims"]
    poses = sorted({i for name, a in anims.items() if name.split("_")[0] in ("run", "attack") for i in a["frames"]})
    files = [meta, d / "rig.json", d / "rig_fix.json", RAW / "hero_motion" / cls / "registration.json"]
    files.extend(d / f"frame_{n:02d}.png" for n in poses)
    files.extend(ROOT / "tools/art/hero_motion" / (x + ".cjs")
                 for x in ("stride", "base", "sheets", "directions", "sleeves", "attack", "base_arms"))
    motion = RAW / "hero_motion" / cls
    if (motion / "swings.json").is_file():  # 온몸으로 그린 공격 (base_swings.cjs)
        files.extend(sorted((*motion.glob("swing_*.png"), motion / "swings.json", *motion.glob("grip*.*"))))
        files.extend(ROOT / "tools/art/hero_motion" / (x + ".cjs") for x in ("base_swings", "swings", "grips"))
    return hashlib.md5(b"".join(_material(path) for path in files)).hexdigest()


def motion_sheets(motion: Path) -> list[str]:
    """동작 원화 시트 이름: 팔을 그린 그대로 쓰는 용사(drawn.cjs)는 등록표의 sheets, 나머지는 축 · 대각선 두 장"""
    reg = json.loads((motion / "registration.json").read_text(encoding="utf-8"))
    return sorted(reg["sheets"]) if "sheets" in reg else ["axes.png", "diagonals.png"]


def sources_md5(cls: str) -> str:
    """몸 세트를 만든 재료(무장 프레임 · 생성 그림 · 기본 무기 이음점)의 지문 — 재료가 바뀌었는데 process 를 안 돌리면 lint 가 잡는다.
    글자 파일은 줄바꿈과 무관하게 (_material)."""
    h = hashlib.md5()
    raw = RAW / f"{cls}_body"
    files = frame_paths(cls) + sorted(raw.glob("gen_*.png")) + sorted(raw.glob("head_gen_*.png")) + sorted(raw.glob("face_gen_*.png")) + sorted(raw.glob("head_src_*.json"))
    if cls in MOTION_HEROES:
        files.append(SPRITES / "portraits" / (cls + ".png"))
        files.append(SPRITES / "portraits" / "standard.json")
        motion = RAW / "hero_motion" / cls
        files.extend(motion / f for f in ("registration.json", *motion_sheets(motion)))
        files.extend(sorted(p for p in (*motion.glob("swing_*.png"), motion / "swings.json", *motion.glob("grip_*.png"), motion / "grips.json") if p.exists()))
        files.extend(sorted((ROOT / "tools/art/hero_motion").glob("*.cjs")))
        files.extend(sorted((ROOT / "tools/art/hero_motion").glob("*.json")))
    sheets = raw / "motion_sheets.json"
    if sheets.exists():
        files.extend([sheets, RAW / f"{cls}_spec.json"])
        files.extend(raw / name for name in sorted(json.loads(sheets.read_text(encoding="utf-8"))["sheets"]))
    for f in files:
        h.update(f.name.encode())
        h.update(_material(f))
    if cls not in MOTION_HEROES:
        h.update(json.dumps(starter_of(cls)["entry"].get("grip"), sort_keys=True).encode())
    for f in run_sets(cls) + attack_sets(cls):
        h.update(f.parent.name.encode())
        h.update(_material(f))
    return h.hexdigest()


def run_sets(cls: str) -> list[Path]:
    """그 직업의 달리기 세트 run.json 들 (방향 순서대로)"""
    found = {f.parent.name: f for f in (SPRITES / f"{cls}_run").glob("*/run.json")}
    return [found[d] for d in RUN_DIRS if d in found]


def attack_sets(cls: str) -> list[Path]:
    """그 직업의 방향 공격 세트 attack.json 들 (방향 순서대로)"""
    found = {f.parent.name: f for f in (SPRITES / f"{cls}_attack").glob("*/attack.json")}
    return [found[d] for d in RUN_DIRS if d in found]
