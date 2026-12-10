"""프로젝트 린트. 에이전트·사람이 같은 실수를 반복하지 않도록 '규칙 문서' 대신 여기서 기계적으로 막는다.
새로 교정할 일이 생기면 CLAUDE.md 에 문장을 보태기 전에 이 파일에 규칙을 추가한다.

  python tools/lint.py          # 위반이 있으면 종료 코드 1
"""
import json, re, sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[1]
CORE, GAME = ROOT / "core", ROOT / "game"
GAME_SYMBOLS = ["Events", "GameDB", "Hud", "Player", "Monster", "Projectile", "MagicCircle", "WaveSpawner",
                "SupplySchedule", "Profile", "UiTheme", "Routes", "Lobby", "Boot", "UpgradeSystem", "Visuals", "PlayerInput", "res://game"]
errors = []


def report(path: Path, line: int, rule: str, msg: str):
    errors.append(f"{path.relative_to(ROOT).as_posix()}:{line}  [{rule}] {msg}")


def code_part(line: str) -> str:
    """문자열 리터럴을 비워서 문자열 안의 단어·# 에 반응하지 않게."""
    return re.sub(r'"[^"]*"', '""', line)


def gd_files(*dirs):
    for d in dirs:
        yield from sorted(d.rglob("*.gd"))


def lint_sources():
    for f in gd_files(CORE, GAME):
        in_core = f.is_relative_to(CORE)
        func = ""
        for n, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            code = code_part(raw)
            stripped = code.strip()
            m = re.match(r"(?:static\s+)?func\s+(\w+)", stripped)
            if m and not raw.startswith((" ", "\t")):
                func = m.group(1)
            if func == "_ready" and re.match(r"set_anchors_preset\s*\(", stripped):
                report(f, n, "ready-anchors",
                       "_ready 에서는 이미 트리 안이라 set_anchors_preset 이 지금 크기(처음엔 0)를 유지한다 → "
                       "set_anchors_and_offsets_preset 을 써라.")

            if re.search(r"(?<!#)#(?!#)", code) and not stripped.startswith("##"):
                report(f, n, "no-comment",
                       "일반 주석(#) 금지. 이유를 주석으로 설명하지 말고 이름·구조로 드러내라. "
                       "모듈 설명이 꼭 필요하면 파일 맨 위 ## 문서 주석에만.")
            if stripped.startswith("##") and n > 12 and not _doc_before_decl(f, n):
                report(f, n, "doc-placement", "## 문서 주석은 파일 머리말이나 func/var/signal/class 바로 위에만.")

            if in_core:
                for s in GAME_SYMBOLS:
                    if re.search(rf"\b{re.escape(s)}\b", code) or s in raw and s.startswith("res://"):
                        report(f, n, "core-isolation",
                               f"core/ 는 시리즈 공용이라 게임 코드('{s}')를 몰라야 한다. 필요한 값은 인자나 Callable 로 받아라.")

            if re.search(r"\b(print|printerr|push_error|push_warning|print_debug)\s*\(", code) and f.name != "game_log.gd":
                report(f, n, "use-gamelog", "print/push_error 직접 호출 금지 → GameLog.debug/info/warn/error 사용.")

            if not in_core and re.search(r"\bqueue_free\s*\(", code) and "entities" in f.parts:
                report(f, n, "pool-release",
                       "엔티티는 풀링 대상이라 queue_free 금지 → ObjectPool.release_self(self). "
                       "메시 교체 같은 자식 노드 정리라면 구조를 바꿔 교체가 필요 없게 하라.")

            if not in_core and re.search(r"\b(reload_current_scene|change_scene_to_file|change_scene_to_packed)\s*\(", code):
                report(f, n, "use-router",
                       "장면은 Router.goto(Routes.X, params) 로만 바꾼다 (로딩·페이드·실패 복구·연타 방지가 거기 있다).")

            if re.search(r"create_timer\s*\(|Timer\.new\s*\(", code) and not in_core:
                report(f, n, "no-adhoc-timer",
                       "임시 타이머 금지(쌓이면 GC·끊김 원인). 상태에 남은 시간 변수를 두고 _process 에서 깎아라.")

            if re.search(r"\bawait\b", code) and not in_core:
                report(f, n, "no-await",
                       "게임 로직의 await 금지(일시정지·씬 재시작 중 깨어나 엉뚱한 상태를 건드림). 상태 머신으로 처리하라.")

            if re.search(r"get_node\s*\(|\$[A-Za-z\"]|get_parent\s*\(", code):
                report(f, n, "no-node-path",
                       "경로로 노드 찾기 금지(구조가 바뀌면 조용히 깨짐). setup() 인자로 넘기거나 Events/그룹을 써라.")

            if re.search(r"\bvar\s+\w+\s*=", code) and not re.search(r"\bvar\s+\w+\s*:", code):
                report(f, n, "typed-var", "타입 없는 변수 금지 → var x: 타입 = ... 또는 var x := ...")


def _doc_before_decl(f: Path, n: int) -> bool:
    lines = f.read_text(encoding="utf-8").splitlines()
    for nxt in lines[n:]:
        s = nxt.strip()
        if s.startswith("##"):
            continue
        return bool(re.match(r"(static\s+)?(func|var|const|signal|class|enum|@)", s))
    return False


def lint_state_changes():
    f = GAME / "battle/battle.gd"
    lines = f.read_text(encoding="utf-8").splitlines()
    direct = [n for n, l in enumerate(lines, 1) if re.match(r"\s*state\s*=", l)]
    for n in direct[1:]:
        report(f, n, "state-transition", "state 직접 대입 금지 → _change_state() 로만 바꿔라 (전이표 TRANSITIONS 검사).")


def lint_signals():
    events = (GAME / "events.gd").read_text(encoding="utf-8")
    names = re.findall(r"^signal\s+(\w+)", events, re.M)
    sources = "\n".join(p.read_text(encoding="utf-8") for p in gd_files(GAME) if p.name != "events.gd")
    for name in names:
        line = events[: events.find(f"signal {name}")].count("\n") + 1
        if not re.search(rf"Events\.{name}\.emit\(", sources):
            report(GAME / "events.gd", line, "dead-signal", f"'{name}' 을 emit 하는 곳이 없다. 쓰지 않으면 지워라.")
        if not re.search(rf"Events\.{name}\.connect\(", sources):
            report(GAME / "events.gd", line, "unheard-signal",
                   f"'{name}' 을 듣는 곳이 없다. 아무도 안 들으면 지우거나, 필요한 리스너를 연결하라.")


def lint_balance_keys():
    balance = json.loads((ROOT / "data/config/balance.json").read_text(encoding="utf-8"))
    for f in gd_files(GAME):
        for n, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            for key in re.findall(r'GameDB\.bal\("([^"]+)"', raw):
                node = balance
                for part in key.split("."):
                    if not isinstance(node, dict) or part not in node:
                        report(f, n, "balance-key",
                               f"balance.json 에 '{key}' 가 없어서 조용히 기본값이 쓰인다. balance.json 에 추가하라.")
                        break
                    node = node[part]


def lint_map_splats():
    """맵 json 을 고치고 바닥 스플랫을 다시 굽지 않으면 그림 속 길과 몬스터가 걷는 길이 어긋난다 → 지문으로 잡는다.
    지형 세트에 스플랫 재질이 빠져 있으면 게임이 도형 바닥으로 떨어진다 → 이름과 텍스처 파일까지 확인."""
    import hashlib
    for f in sorted((ROOT / "data/config/maps").glob("*.json")):
        map_def = json.loads(f.read_text(encoding="utf-8"))
        meta_path = ROOT / "art/map" / f.stem / "splat.json"
        fix = f"python tools/art/map_guide.py {f.stem} 로 다시 구워라"
        if not meta_path.exists():
            report(f, 1, "map-splat", f"바닥 스플랫이 없다 → {fix}")
            continue
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        digest = hashlib.md5(json.dumps(map_def, sort_keys=True, ensure_ascii=False).encode("utf-8")).hexdigest()
        if meta.get("source_md5") != digest:
            report(f, 1, "map-splat", f"맵이 바뀌었는데 바닥 스플랫은 예전 것 → {fix}")
        for name in meta.get("files", []):
            if not (meta_path.parent / name).exists():
                report(meta_path, 1, "map-splat", f"{name} 없음 → {fix}")
        set_id = map_def.get("terrain", {}).get("set", "forest")
        set_path = ROOT / "data/config/terrain" / f"{set_id}.json"
        if not set_path.exists():
            report(f, 1, "terrain-set", f"지형 세트 '{set_id}' 가 없다 ({set_path.relative_to(ROOT).as_posix()})")
            continue
        layers = json.loads(set_path.read_text(encoding="utf-8")).get("layers", {})
        for name in meta.get("layers", []):
            tex = layers.get(name, {}).get("texture", "")
            if name not in layers:
                report(set_path, 1, "terrain-set", f"스플랫 재질 '{name}' 이 세트에 없다")
            elif not (ROOT / tex.replace("res://", "")).exists():
                report(set_path, 1, "terrain-set", f"재질 '{name}' 텍스처 {tex} 없음 → python tools/art/gen_terrain.py process {set_id}")


def lint_csv_imports():
    """Godot 은 CSV 를 기본으로 번역 파일로 가져와 *.translation 쓰레기를 만든다 → 기획 CSV 는 모두 importer="keep" 이어야 한다."""
    src = ROOT / "data/source"
    for csv in sorted(src.glob("*.csv")):
        imp = csv.with_name(csv.name + ".import")
        if not imp.exists() or 'importer="keep"' not in imp.read_text(encoding="utf-8"):
            report(csv, 1, "csv-import", f'{imp.name} 에 importer="keep" 이 없다 (번역 파일로 가져와짐). towers.csv.import 를 복사하라.')
    for junk in sorted(src.glob("*.translation")):
        report(junk, 1, "csv-import", "CSV 가 번역으로 잘못 가져와져 생긴 파일 — 지우고 .import 를 keep 으로.")


def _csv_rows(name: str) -> list:
    import csv as _csv
    path = ROOT / "data/source" / f"{name}.csv"
    lines = [l for l in path.read_text(encoding="utf-8-sig").splitlines() if l.strip() and not l.startswith("#")]
    return list(_csv.DictReader(lines))


def lint_weapon_art():
    """용사 무기 아이콘을 고치고(또는 새로 넣고) gen_weapons.py process 를 안 돌리면 손에 든 그림·이음점이 옛것 → 지문으로 잡는다.
    아이콘이 아직 없는 무기는 통과 (게임이 기본 무기 그림으로 대신한다)."""
    import hashlib
    meta_path = ROOT / "art/weapons/weapons.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}
    fix = "python tools/art/gen_weapons.py process 로 다시 가공하라"
    types = {r["id"]: r for r in _csv_rows("weapon_types")}
    for r in _csv_rows("weapons"):
        art = (r.get("art") or "").strip() or r["id"]
        icon = ROOT / "art/weapons" / f"{art}.png"
        if not icon.exists():
            continue
        e = meta.get(art)
        if e is None:
            report(meta_path, 1, "equip-art", f"무기 '{art}' 아이콘은 있는데 이음점이 없다 → {fix}")
            continue
        if e.get("source_md5") != hashlib.md5(icon.read_bytes()).hexdigest():
            report(meta_path, 1, "equip-art", f"무기 '{art}' 아이콘이 바뀌었는데 손에 든 그림은 예전 것 → {fix}")
        if e.get("grip_from") == "ratio" and abs(float(e.get("grip_ratio", -1)) - float(types.get(r.get("type", ""), {}).get("grip", -2))) > 1e-6:
            report(meta_path, 1, "equip-art", f"무기 '{art}' 손잡이 비율이 weapon_types.csv 와 다르다 → {fix}")
        for key in ("held", "glow"):
            if not (ROOT / "art/weapons" / str(e.get(key, ""))).is_file():
                report(meta_path, 1, "equip-art", f"무기 '{art}' {key} 그림 없음 → {fix}")
        width = float(r.get("width") or 1)
        if abs(float(e.get("width", 1.0)) - width) > 1e-6:
            report(meta_path, 1, "equip-art", f"무기 '{art}' 굵기 배수(width {width})가 손에 든 그림({e.get('width', 1.0)})과 다르다 → python tools/art/gen_weapons.py process {art}")
        t = types.get(r.get("type", ""), {})
        if "handle_w" not in e:
            report(meta_path, 1, "equip-art", f"무기 '{art}' 규격 치수(handle_w)가 없다 → python tools/art/gen_weapons.py measure")
        elif t:
            thick = float(e["handle_w"]) * float(t.get("length") or 0) * float(r.get("scale") or 1) / max(1.0, float(e["end_y"]) - float(e["tip_y"]))
            lo, hi = float(t.get("handle_min") or 0), float(t.get("handle_max") or 1)
            if not lo <= thick <= hi:
                want = (lo if thick < lo else hi) / thick * width
                report(meta_path, 1, "equip-art",
                       f"무기 '{art}' 손잡이 굵기가 규격 밖 (몸 높이의 {thick:.3f}, '{r.get('type')}' 허용 {lo}~{hi}) — 주먹에 안 맞아 헐렁하거나 넘친다 "
                       f"→ weapons.csv width 를 {want:.2f} 쯤으로 하고 python tools/art/gen_weapons.py process {art}, 또는 그림을 다시")


## 되풀이 애니메이션(대기 · 달리기)에서 이웃 프레임끼리 무기 각도가 이보다 더 튀면 리그가 잘못 잰 것.
## 한 번짜리 동작(공격 · 착용 샷)은 원래 크게 휘두르므로 비교하지 않는다.
RIG_MAX_STEP_DEG = 60


def lint_anim_events():
    """스프라이트 애니메이션 표의 hit(타격 프레임) · durations 가 그 애니메이션 프레임 수와 맞나 — 틀리면 공격이 영영 안 나가거나 프레임 길이가 어긋난다"""
    for meta_path in sorted((ROOT / "art/sprites").glob("*/*.json")):
        if meta_path.parent.name == "raw" or meta_path.stem != meta_path.parent.name:
            continue
        anims = json.loads(meta_path.read_text(encoding="utf-8")).get("anims", {})
        for name, a in anims.items():
            n = len(a.get("frames", []))
            if "hit" in a and not (0 <= int(a["hit"]) < n):
                report(meta_path, 1, "anim-event", f"'{name}' hit {a['hit']} 이 프레임 수 {n} 밖이다")
            if "durations" in a and len(a["durations"]) != n:
                report(meta_path, 1, "anim-event", f"'{name}' durations {len(a['durations'])}개 ≠ 프레임 {n}개")


def lint_hero_rigs():
    """맨손 몸 세트(art/sprites/<직업>_body)가 있으면: 프레임마다 손 리그, rig_fix 의 프레임 번호가 실제로 있음, 재료 지문, 각도 튐.
    얼굴 자리는 keep_head(방향 대기처럼 한 장짜리라 몸 그림에 머리가 붙은 채인 프레임)를 뺀 모든 프레임."""
    for body_dir in sorted((ROOT / "art/sprites").glob("*_body")):
        cls = body_dir.name[: -len("_body")]
        meta_path = body_dir / f"{body_dir.name}.json"
        rig_path = body_dir / "rig.json"
        fix = f"python tools/art/rig_heroes.py process {cls}"
        if not meta_path.exists() or not rig_path.exists():
            report(body_dir, 1, "hero-rig", f"몸 세트에 {meta_path.name} 또는 rig.json 이 없다 → {fix}")
            continue
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        anims = meta.get("anims", {})
        keep_head = {str(n) for n in meta.get("keep_head", [])}
        rig = json.loads(rig_path.read_text(encoding="utf-8"))
        fix_path = body_dir / "rig_fix.json"
        rig_fix = json.loads(fix_path.read_text(encoding="utf-8")) if fix_path.exists() else {}
        frames = {k: dict(v) for k, v in rig.get("frames", {}).items()}
        numbers = {str(n) for a in anims.values() for n in a.get("frames", [])}
        for k, v in rig_fix.get("frames", {}).items():
            if k not in numbers:
                report(fix_path, 1, "hero-rig", f"rig_fix 의 프레임 '{k}' 는 몸 세트에 없다 (있는 것: {sorted(numbers, key=int)})")
            frames.setdefault(k, {}).update(v)
        heads = rig.get("heads", {})
        if not heads:
            report(rig_path, 1, "hero-rig", f"'{cls}' 얼굴 겹(대표 머리)이 없다 — 몸 · 얼굴 · 무기 세 겹 → python tools/art/rig_heroes.py heads {cls} 후 {fix}")
        for variant, h in heads.items():
            if not (body_dir / h.get("file", "")).is_file():
                report(rig_path, 1, "hero-rig", f"'{cls}' 대표 머리 '{variant}' 그림 {h.get('file')} 없음 → {fix}")
        for n in sorted(numbers, key=int):
            f = frames.get(n, {})
            if "main" not in f or "deg" not in f:
                report(rig_path, 1, "hero-rig", f"'{cls}' 프레임 {n} 에 손 리그(main · deg)가 없다 → rig_fix.json 에 주거나 {fix}")
            hd = f.get("head", {})
            if heads and n not in keep_head and hd.get("variant") not in heads:
                report(rig_path, 1, "hero-rig", f"'{cls}' 프레임 {n} 에 얼굴 자리(head)가 없다 → {fix}")
            if hd.get("over") and not (body_dir / hd["over"]).is_file():
                report(rig_path, 1, "hero-rig", f"'{cls}' 프레임 {n} 머리 위 덮개 {hd['over']} 없음 → {fix}")
        try:
            sys.path.insert(0, str(ROOT / "tools/art"))
            import rig_sources
            fresh = rig_sources.sources_md5(cls)
            if rig.get("source_md5") != fresh:
                report(rig_path, 1, "hero-rig", f"'{cls}' 몸 세트 재료가 바뀌었는데 몸 세트는 예전 것 → {fix}")
        except SystemExit as e:
            report(rig_path, 1, "hero-rig", f"'{cls}' 재료 확인 실패: {e}")
        for name, a in anims.items():
            if not a.get("loop", True):
                continue
            seq = [str(n) for n in a.get("frames", [])]
            for x, y in zip(seq, seq[1:] + seq[:1]):
                if x in frames and y in frames and "deg" in frames[x] and "deg" in frames[y]:
                    step = abs((float(frames[y]["deg"]) - float(frames[x]["deg"]) + 180) % 360 - 180)
                    if step > RIG_MAX_STEP_DEG:
                        report(rig_path, 1, "hero-rig", f"'{cls}' {name} 프레임 {x}→{y} 무기 각도가 {step:.0f}도 튄다 → preview 로 보고 rig_fix.json 으로")


def main():
    lint_sources()
    lint_weapon_art()
    lint_anim_events()
    lint_hero_rigs()
    lint_csv_imports()
    lint_map_splats()
    lint_signals()
    lint_state_changes()
    lint_balance_keys()
    for e in errors:
        print("✗ " + e)
    print(f"\n린트: 위반 {len(errors)}건" if errors else "린트 통과")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
