"""프로젝트 린트. 에이전트·사람이 같은 실수를 반복하지 않도록 '규칙 문서' 대신 여기서 기계적으로 막는다.
새로 교정할 일이 생기면 CLAUDE.md 에 문장을 보태기 전에 이 파일에 규칙을 추가한다.

  python tools/lint.py          # 위반이 있으면 종료 코드 1
"""
import csv, hashlib, json, re, subprocess, sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[1]
CORE, GAME = ROOT / "core", ROOT / "game"
GAME_SYMBOLS = ["Events", "GameDB", "Hud", "Player", "Monster", "Projectile", "MagicCircle", "WaveSpawner",
                "SupplySchedule", "Profile", "UiTheme", "Routes", "Lobby", "Boot", "UpgradeSystem", "Visuals", "PlayerInput", "res://game"]
errors = []
## 매 프레임(또는 입력마다) 불리는 함수: 여기서 파일을 읽으면 몰릴 때 멈칫한다 (hot-path-load)
HOT_FUNCS = {"_process", "_physics_process", "_draw", "_input", "_unhandled_input", "_gui_input"}
WORLD_TYPES = ("world", "region", "faction", "hero", "character", "monster", "chapter", "story", "moc", "rule")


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

            if func == "_init" and re.search(r"\bset_(physics_)?process\s*\(\s*false\s*\)", code):
                report(f, n, "init-process",
                       "_init 에서 끈 처리는 트리에 들어갈 때 엔진이 다시 켠다(아무도 부르지 않은 연출이 저절로 한 번 돈다) → _ready 에서 꺼라.")

            if re.search(r"get_node\s*\(|\$[A-Za-z\"]|get_parent\s*\(", code):
                report(f, n, "no-node-path",
                       "경로로 노드 찾기 금지(구조가 바뀌면 조용히 깨짐). setup() 인자로 넘기거나 Events/그룹을 써라.")

            if not in_core and func in HOT_FUNCS and re.search(r"\b(load|ResourceLoader\.load|JsonIO\.read|FileAccess\.open)\s*\(", code):
                report(f, n, "hot-path-load",
                       f"{func} 는 매 프레임(입력마다) 불린다 → 여기서 파일을 읽지 마라 (몬스터 · 필살기가 몰리면 프레임이 멈춘다). "
                       "setup/_ready 에서 읽어 두거나 전투 시작 때 미리 읽어 캐시하라 (Battle.warm_monster_art). docs/PERFORMANCE.md")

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


## 서버와 나누는 경계 (docs/SERVER.md): 재화 · 보유 · 진행을 바꾸는 함수는 Backend 의 local 구현만 부른다.
## 화면이 직접 부르면 http 모드에서 서버를 건너뛰고 폰 안의 값만 바뀐다 (서버 값과 어긋남 · 조작 가능)
SERVER_ONLY = ["Gacha.pull(", "Enhance.run(", "Profile.grant_purchase(", "Profile.record_stage(", "Profile.record_battle(",
               "Profile.claim_chest(", "Profile.spend(", "Profile.gain(", "Profile.add_tickets(", "Profile.set_enhance_level(",
               "Profile.spend_dupes(", "Profile._add_currency(", "Profile.claim_attendance(", "Profile.claim_daily(", "Profile.claim_daily_chest(", "Profile.daily_bump(", "Profile.claim_event_mission(", "Profile.claim_event_login(", "Profile.claim_local_mail(", "Profile.claim_all_local_mail(", "Profile.record_endless("]
SERVER_ONLY_OWNERS = {"game/net/local_backend.gd", "game/app/profile.gd", "game/progression/gacha.gd", "game/progression/enhance.gd", "game/progression/aura.gd"}


def lint_server_boundary():
    for f in gd_files(GAME):
        rel = f.relative_to(ROOT).as_posix()
        if rel in SERVER_ONLY_OWNERS:
            continue
        for n, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            code = code_part(raw)
            for name in SERVER_ONLY:
                if name in code:
                    report(f, n, "server-boundary", f"{name[:-1]} 는 Backend 를 거쳐야 한다 (Backend.pull · buy · enhance · report_battle · claim_chest). http 모드에서 서버를 건너뛴다.")


def lint_balance_keys():
    balance = json.loads((ROOT / "data/config/balance.json").read_text(encoding="utf-8"))
    sources = [(f, r'GameDB\.bal\("([^"]+)"') for f in gd_files(GAME)]
    sources += [(f, r'(?<![A-Za-z_])bal(?:<[^>]*>)?\(data, "([^"]+)"') for f in sorted((ROOT / "server/src").rglob("*.ts"))]
    for f, pattern in sources:
        for n, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            for key in re.findall(pattern, raw):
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
    sprites = ROOT / "art/sprites"
    for meta_path in sorted([*sprites.glob("*/*.json"), *sprites.glob("portrait_motion/*/*.json")]):
        if meta_path.parent.name == "raw" or meta_path.stem != meta_path.parent.name:
            continue
        anims = json.loads(meta_path.read_text(encoding="utf-8")).get("anims", {})
        for name, a in anims.items():
            n = len(a.get("frames", []))
            if "hit" in a and not (0 <= int(a["hit"]) < n):
                report(meta_path, 1, "anim-event", f"'{name}' hit {a['hit']} 이 프레임 수 {n} 밖이다")
            if "durations" in a and len(a["durations"]) != n:
                report(meta_path, 1, "anim-event", f"'{name}' durations {len(a['durations'])}개 ≠ 프레임 {n}개")


def _lint_motion_atlas(cls, path, sheet, frames, dirs, portrait, drawn=False, swings=False):
    """모든 방향에 독립된 8칸이 있어야 한다. 대기·공격은 같은 몸에 다른 손 각도를 쓸 수 있다.
    swings: 온몸으로 베는 공격 6칸을 따로 그린 근접 용사 (hero_motion/swings.cjs)"""
    atlas = sheet.get("atlas", {})
    cols = 15 if swings else 11 if portrait else 8
    filename = "directions.png" if portrait else "stride.png"
    fix = f"python tools/art/build_hero_motion.py {cls}"

    def fail(reason):
        report(path, 1, "hero-rig", f"'{cls}' {reason} → {fix}")

    image = path.parent / filename
    size = atlas.get("cell", [])
    if (atlas.get("file") != filename or not image.is_file() or atlas.get("columns") != cols or
            len(size) != 2 or not all(isinstance(v, int) and v > 0 for v in size)):
        fail(f"{filename} 그림 또는 칸 규격 오류")
        return
    with image.open("rb") as fh:
        png = fh.read(26)
    if png[:8] != b"\x89PNG\r\n\x1a\n" or png[25:26] != b"\x06" or len(atlas.get("rects", [])) != cols*8:
        fail(f"{filename} RGBA 시트 또는 칸 자리 오류")
    cells = atlas.get("cells", {})
    anims = sheet.get("anims", {})
    keys = {str(n) for a in anims.values() for n in a.get("frames", [])}
    if sheet.get("travel_px", 0) <= 0:
        fail("한 장당 이동 거리 누락")
    if keys != set(frames) or keys - ({"0"} if portrait else set()) != set(cells):
        fail("프레임 번호와 손 위치 또는 그림 칸의 목록이 다름")
    if any(not isinstance(c, int) or not 0 <= c < cols*8 for c in cells.values()):
        fail("시트 범위 밖의 프레임")
    for key in keys:
        pose = frames.get(key, {})
        if len(pose.get("main", [])) != 2 or not isinstance(pose.get("deg"), (float, int)):
            fail(f"{key}번 손 위치 또는 각도 오류")
    used = set()
    for d in dirs:
        suffix = "" if d == "down_right" else "_" + d
        run = anims.get("run" + suffix, {})
        seq = [str(n) for n in run.get("frames", [])]
        slots = [cells.get(key) for key in seq]
        if (len(seq) != 8 or len(set(slots)) != 8 or None in slots or used.intersection(slots) or
                not run.get("loop") or run.get("fps", 0) <= 0 or
                slots[0] % cols != int(portrait) or slots != list(range(slots[0], slots[0] + 8))):
            fail(f"{d} 달리기 8칸 누락·중복 또는 순서 오류")
            continue
        used.update(slots)
        if portrait:
            idle = anims.get("idle" + suffix, {}).get("frames", [])
            attack = anims.get("attack" + suffix, {})
            hits = attack.get("frames", [])
            base = slots[0] - 1
            if (len(idle) != 1 or cells.get(str(idle[0])) != base or
                    anims.get("pose", {}).get("frames") != [0] or
                    attack.get("hit") != (3 if swings else 2) or attack.get("loop", True) or
                    [cells.get(str(n)) for n in hits] != ([base+9+k for k in range(6)] if swings else
                                                          [base+9, base+9, base+10, base+10, base if drawn else base+9])):
                fail(f"{d} 대기 또는 공격 칸과 타격 시점 오류")


def _lint_arm(cls, folder, arm, attacks, poses, original):
    def fail(reason):
        report(folder, 1, "hero-rig", f"'{cls}' {reason} → python tools/art/build_hero_motion.py {cls}")

    if not isinstance(arm.get("weight"), (float, int)) or not 0 < arm["weight"] <= 2:
        fail("공격 시 몸 기울기 배율 누락 또는 범위 오류")
    for name in ("sleeve", "glove"):
        part = arm.get(name, {})
        image = folder / (name + ".png")
        if not image.is_file() or not all(len(part.get(k, [])) == 2 for k in ("size", "start", "end")):
            fail(f"{name} 그림 또는 관절 위치 누락")
            continue
        with image.open("rb") as fh:
            png = fh.read(26)
        if ([int.from_bytes(png[n:n+4], "big") for n in (16, 20)] != part["size"] or
                part["start"][0] >= part["end"][0] or part["start"][1] != part["end"][1]):
            fail(f"{name} 축이나 그림 크기 오류")
    for name, src in original.items():
        if not name.startswith("attack"):
            continue
        anim = attacks.get(name, {})
        keys = [poses.get(str(n), {}) for n in anim.get("frames", [])]
        if (len(keys) != len(src["frames"]) or any(anim.get(k) != src.get(k) for k in ("durations", "fps", "hit")) or
                any(len(p.get("shoulder", [])) != 2 or len(p.get("main", [])) != 2 for p in keys) or
                not keys or keys[-1].get("rest", {}).get("main") != keys[0].get("main")):
            fail(f"{name} 팔 관절·복귀 위치 또는 타격 시점 오류")
            continue
        tail = src["durations"][src["hit"]:]
        release = [sum(tail[:i]) / sum(tail) for i in range(len(tail) + 1)]
        ratio = sum(tail) / sum(src["durations"][:src["hit"]])
        if (arm.get("hit") != src["hit"] or arm.get("release") != release or arm.get("return_ratio") != ratio
                or arm.get("lift", 0) <= 0 or arm.get("follow", 0) <= 0):
            fail(f"{name} 팔의 발사·회수 시간 또는 관절 각도 오류")
        for phase, section in (("windup", slice(0, src["hit"])), ("recovery", slice(-2, None))):
            durations = src["durations"][section]
            total = sum(durations)
            elapsed = 0
            for key, duration in zip(keys[section], durations):
                if duration <= 0 or total <= 0 or key.get(phase) != [elapsed / total, (elapsed + duration) / total]:
                    fail(f"{name} {phase} 구간과 원본 프레임 시간 불일치")
                    break
                elapsed += duration


def lint_hero_rigs():
    """맨손 몸 세트(art/sprites/<직업>_body)가 있으면: 프레임마다 손 리그, rig_fix 의 프레임 번호가 실제로 있음, 재료 지문, 각도 튐.
    얼굴 자리는 keep_head(방향 대기처럼 한 장짜리라 몸 그림에 머리가 붙은 채인 프레임)를 뺀 모든 프레임."""
    sys.path.insert(0, str(ROOT / "tools/art"))
    import rig_sources
    sprites = ROOT / "art/sprites"
    bodies = {d.name.removesuffix("_body"): d for d in sprites.glob("*_body")}
    for cls in rig_sources.MOTION_HEROES:
        if cls in bodies:
            report(bodies[cls], 1, "hero-rig", f"'{cls}' 이전 조각 그림 폴더가 남음. 원화 전용 portrait_motion/{cls}만 사용")
        bodies[cls] = sprites / "portrait_motion" / cls
    for cls, body_dir in sorted(bodies.items()):
        meta_path = body_dir / f"{body_dir.name}.json"
        rig_path = body_dir / "rig.json"
        fix = (f"python tools/art/build_hero_motion.py {cls}" if cls in rig_sources.MOTION_HEROES
               else f"python tools/art/rig_heroes.py process {cls}")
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
        if cls in rig_sources.MOTION_HEROES:
            drawn = bool(rig.get("drawn_arms"))  # 팔을 자르지 않고 그린 그대로 쓰는 용사 (hero_motion/drawn.cjs)
            expected = {"frame_00.png", "head_neutral.png", "weapon.png", "directions.png"} | (set() if drawn else {"sleeve.png", "glove.png"}) | ({"fingers.png"} if "fingers" in rig else set())
            if (rig.get("source") != f"portraits/{cls}.png" or
                    {p.name for p in body_dir.glob("*.png")} != expected or set(heads) != {"neutral"} or
                    rig.get("held", {}).get("portrait_weapon") != f"res://art/sprites/portrait_motion/{cls}/weapon.png" or
                    any(len(rig.get("anchors", {}).get(p, [])) != 2 for p in ("grip", "neck"))):
                report(rig_path, 1, "hero-rig", f"'{cls}' 전신 원화의 몸·머리·무기 연결 오류 → {fix}")
            _lint_motion_atlas(cls, meta_path, meta, frames, rig_sources.RUN_DIRS, True, drawn, "fingers" in rig)
            if "fingers" in rig and any(f.get("behind") == ("fingers" in f) for k, f in frames.items() if k != "0"):
                report(rig_path, 1, "hero-rig", f"'{cls}' 앞모습에는 손잡이를 감싼 손가락 조각이 있고 뒷모습에는 없어야 함 → {fix}")
            if drawn:
                if "arm" in rig or any("shoulder" in f for f in frames.values()):
                    report(rig_path, 1, "hero-rig", f"'{cls}' 팔을 그린 그대로 쓰는 용사에 잘라 낸 팔 관절이 남음 → {fix}")
            else:
                _lint_arm(cls, body_dir, rig.get("arm", {}), anims, frames, anims)
        elif cls in ("mage", "swordsman"):
            stride_path = body_dir / "stride.json"
            try:
                stride = json.loads(stride_path.read_text(encoding="utf-8"))
                poses = stride.get("poses", {})
                _lint_motion_atlas(cls, stride_path, stride, poses, rig_sources.RUN_DIRS, False)
                attack = stride["attack"]
                embedded = set(poses)
                if stride.get("drawn_arms"):  # 온몸으로 그린 공격 (hero_motion/base_swings.cjs)
                    stills = {str(n) for name, clip in attack["anims"].items() if name.startswith("idle") for n in clip["frames"]}
                    embedded |= {n for n in attack["poses"] if n not in stills or "head" not in attack["poses"][n]}
                    shown = [f for n, f in attack["poses"].items() if n not in stills]
                    if "arm" in stride or any("shoulder" in f for f in shown):
                        report(stride_path, 1, "hero-rig", f"'{cls}' 팔을 그린 그대로 쓰는 용사에 잘라 낸 팔 관절이 남음")
                    if any((f.get("layer") == "back") == ("fingers" in f) for f in shown):
                        report(stride_path, 1, "hero-rig", f"'{cls}' 앞모습에는 손잡이를 감싼 손가락 조각이 있고 뒷모습에는 없어야 함")
                else:
                    _lint_arm(cls, body_dir, stride.get("arm", {}), attack["anims"], attack["poses"], anims)
                    for name, clip in attack["anims"].items():
                        for src, dst in zip(anims[name]["frames"], clip["frames"]):
                            if str(src) in keep_head:
                                embedded.add(str(dst))
                if {str(n) for n in stride.get("keep_head", [])} != embedded:
                    report(stride_path, 1, "hero-rig", f"'{cls}' 달리기·공격 프레임의 머리 포함 정보가 원화와 다름")
                if (not (body_dir / attack["atlas"]["file"]).is_file() or
                        set(attack["poses"]) != set(attack["atlas"]["cells"]) or
                        set(attack["poses"]).intersection(set(frames) | set(poses))):
                    report(stride_path, 1, "hero-rig", f"'{cls}' 공격 시트 누락 또는 프레임 충돌")
                if stride.get("source_md5") != rig_sources.stride_md5(cls) or set(poses).intersection(frames):
                    report(stride_path, 1, "hero-rig", f"'{cls}' 달리기 재료 변경 또는 프레임 충돌 → python tools/art/build_hero_motion.py {cls}")
                frames.update(poses)
                anims = {**anims, **{"stride_" + k: v for k, v in stride["anims"].items()}}
            except (OSError, KeyError, ValueError) as e:
                report(stride_path, 1, "hero-rig", f"'{cls}' 달리기 검사 실패 {e} → python tools/art/build_hero_motion.py {cls}")
        for n in sorted(numbers, key=int):
            f = frames.get(n, {})
            if cls in rig_sources.MOTION_HEROES:
                if n == "0" and (f.get("head", {}).get("variant") != "neutral" or f.get("main") != rig["anchors"]["grip"]):
                    report(rig_path, 1, "hero-rig", f"'{cls}' 기본 동작의 원화 고정점 오류 → {fix}")
                continue
            if not (body_dir / f"frame_{int(n):02d}.png").is_file():
                report(meta_path, 1, "hero-rig", f"'{cls}' 프레임 {n} 그림 없음 → {fix}")
            if "main" not in f or "deg" not in f:
                report(rig_path, 1, "hero-rig", f"'{cls}' 프레임 {n} 에 손 리그(main · deg)가 없다 → rig_fix.json 에 주거나 {fix}")
            hd = f.get("head", {})
            if heads and n not in keep_head and hd.get("variant") not in heads:
                report(rig_path, 1, "hero-rig", f"'{cls}' 프레임 {n} 에 얼굴 자리(head)가 없다 → {fix}")
            if hd.get("over") and not (body_dir / hd["over"]).is_file():
                report(rig_path, 1, "hero-rig", f"'{cls}' 프레임 {n} 머리 위 덮개 {hd['over']} 없음 → {fix}")
        try:
            fresh = rig_sources.sources_md5(cls)
            if rig.get("source_md5") != fresh:
                report(rig_path, 1, "hero-rig", f"'{cls}' 몸 세트 재료가 바뀌었는데 몸 세트는 예전 것 → {fix}")
        except (SystemExit, OSError) as e:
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


def lint_ui_kits():
    """UI 테두리 세트: prompts.json 의 목록 ↔ 그림 파일 ↔ kit.json ↔ 코드가 부르는 이름이 서로 맞아야 한다."""
    base = ROOT / "art/ui"
    spec_path = base / "prompts.json"
    spec = json.loads(spec_path.read_text(encoding="utf-8"))
    sets = {"lobby": ("kit", "kit", ""), "battle": ("battle_kit", "kit_battle", " --set battle")}
    used = {"lobby": {}, "battle": {}}
    for f in gd_files(GAME):
        for n, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            for m in re.finditer(r'\b(battle_skin|battle_texture|_card_skin|skin_or|skin)\(\s*"(\w+)"', raw):
                kit_set = "lobby" if m.group(1) in ("skin", "skin_or") else "battle"
                used[kit_set].setdefault(m.group(2), (f, n))
    for kit_set, (key, folder, flag) in sets.items():
        fix = f"python tools/art/gen_ui.py generate{flag} 후 process{flag}"
        meta_path = base / folder / "kit.json"
        meta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}
        for name, k in spec.get(key, {}).items():
            if not (base / folder / f"{name}.png").exists() or name not in meta:
                report(spec_path, 1, "ui-kit", f"{kit_set} 세트의 '{name}' 그림 또는 kit.json 항목이 없다 → {fix}")
            elif meta[name].get("size") != k["size"] or [meta[name].get("margin_x"), meta[name].get("margin_y")] != k["margin_px"]:
                report(meta_path, 1, "ui-kit", f"{kit_set} 세트의 '{name}' 크기 · 9분할 여백이 prompts.json 과 다르다 → python tools/art/gen_ui.py process{flag}")
            if kit_set == "battle" and not k.get("use"):
                report(spec_path, 1, "ui-kit", f"battle_kit '{name}' 에 use(어디에 쓰는지)가 없다. 안 쓰는 그림이면 지워라.")
            if kit_set == "battle" and name not in used[kit_set]:
                report(spec_path, 1, "ui-kit", f"battle_kit '{name}' 을 부르는 코드가 없다 (UiTheme.battle_skin / battle_texture). 안 쓰면 목록에서 지워라.")
        for png in sorted((base / folder).glob("*.png")):
            if png.stem not in spec.get(key, {}):
                report(png, 1, "ui-kit", f"{kit_set} 세트 목록(prompts.json 의 {key})에 없는 그림. 목록에 넣거나 지워라.")
        for name, (f, n) in used[kit_set].items():
            if name not in spec.get(key, {}):
                report(f, n, "ui-kit", f"'{name}' 은 {kit_set} 세트 목록(art/ui/prompts.json 의 {key})에 없는 테두리 이름. 목록에 추가하고 {fix}")


def lint_story_art():
    """이야기 화면 그림: 목록(art/story/prompts.json) ↔ 코드가 쓰는 이름 ↔ chapters.csv 의 지도 이름이 어긋나면 그림 대신 도형이 조용히 나온다.
    원본(raw/)은 있는데 잘라 낸 그림이 없으면 process 를 안 돌린 것."""
    spec_path = ROOT / "art/story/prompts.json"
    if not spec_path.exists():
        return
    art = json.loads(spec_path.read_text(encoding="utf-8"))["art"]
    sheets = {n: sheet for sheet, item in art.items() for n in item.get("names", [])}
    maps = {n for n, item in art.items() if not item.get("names")}
    code = " ".join(f.read_text(encoding="utf-8") for f in gd_files(GAME))
    quoted = set(re.findall(r'"(\w+)"', code))
    for name, sheet in sheets.items():
        if name not in quoted:
            report(spec_path, 1, "story-art", f"'{sheet}' 시트의 '{name}' 을 쓰는 코드가 없다 (StoryArt.tex). 안 쓰면 names 에서 지워라.")
    for f in gd_files(GAME):
        for n, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            if "StoryArt.tex(" in raw and not raw.lstrip().startswith("##"):
                for name in re.findall(r'"(\w+)"', raw[raw.index("StoryArt.tex("):]):
                    if name not in sheets and name not in maps:
                        report(f, n, "story-art", f"StoryArt.tex(\"{name}\") — art/story/prompts.json 에 없는 그림 이름.")
    rows = [l for l in (ROOT / "data/source/chapters.csv").read_text(encoding="utf-8-sig").splitlines() if l.strip() and not l.startswith("#")]
    import csv as _csv
    for row in _csv.DictReader(rows):
        if row.get("art") and row["art"] not in maps:
            report(ROOT / "data/source/chapters.csv", 1, "story-art", f"챕터 '{row['id']}' 의 지도 '{row['art']}' 가 art/story/prompts.json 에 없다.")
    base = ROOT / "art/story"
    for name in list(sheets) + list(maps):
        raw_name = sheets.get(name, name)
        made = any((base / f"{name}{ext}").exists() for ext in (".png", ".jpg"))
        if (base / "raw" / f"{raw_name}.png").exists() and not made:
            report(spec_path, 1, "story-art", f"'{name}' 원본은 있는데 잘라 낸 그림이 없다 → python tools/art/gen_story.py process")


def lint_world():
    """세계관 볼트(docs/world) ↔ 게임 데이터: 설정집이 데이터와 따로 놀지 않게.
    머리말 type · status, 끊어진 [[링크]], data: 표: id 가 실제 표에 있는지, 용사 · 마물 · 챕터마다 노트가 있는지, 스킬 id · 무기 이름이 도감에 있는지."""
    vault = ROOT / "docs/world"
    if not vault.exists():
        return
    def table(name):
        lines = [l for l in (ROOT / "data/source" / f"{name}.csv").read_text(encoding="utf-8-sig").splitlines() if not l.startswith("#")]
        return list(csv.DictReader(lines))
    notes = {p.stem: p for p in sorted(vault.rglob("*.md"))}
    covered = {}
    for stem, path in notes.items():
        text = path.read_text(encoding="utf-8")
        head = re.match(r"---\n(.*?)\n---", text, re.S)
        meta = dict(re.findall(r"^(\w+):\s*(.*)$", head.group(1), re.M)) if head else {}
        if meta.get("type") not in WORLD_TYPES or meta.get("status") not in ("canon", "draft"):
            report(path, 1, "world", f"머리말의 type({meta.get('type')}) · status({meta.get('status')})가 규칙에 없다 (docs/world/관리/작성 규칙.md)")
        body = re.sub(r"```.*?```|`[^`]*`", "", text, flags=re.S)
        for n, line in enumerate(body.splitlines(), 1):
            for link in re.findall(r"\[\[([^\]|#\\]+)", line):
                if link.strip() and link.strip() not in notes:
                    report(path, n, "world", f"끊어진 링크 [[{link.strip()}]]")
        if "템플릿" in stem:
            continue
        for name, ident in re.findall(r"(\w+)\.csv:\s*([a-z0-9_]+)", meta.get("data", "")):
            if not (ROOT / "data/source" / f"{name}.csv").exists() or ident not in {r["id"] for r in table(name)}:
                report(path, 1, "world", f"data 의 {name}.csv: {ident} 가 표에 없다")
            covered.setdefault(name, set()).add(ident)
    for name, what in (("classes", "용사"), ("monsters", "마물"), ("chapters", "챕터")):
        for r in table(name):
            if r["id"] not in covered.get(name, set()):
                report(vault / "00 홈.md", 1, "world", f"{what} '{r['id']}' 의 노트가 없다 (머리말 data: {name}.csv: {r['id']}) → 관리/템플릿")
    titles = {r["key"]: r["ko"] for r in table("texts")}
    for key, title in titles.items():
        if key.startswith("pass_foe.") and title not in notes:
            report(vault / "00 홈.md", 1, "world", f"마물 '{title}' ({key}) 의 노트가 없다 → 관리/템플릿")
    for stem, path in notes.items():
        if path.parent.name == "용사":
            for part in ("배경", "성격", "숨긴 것", "사람들", "변하는 길"):
                if f"\n## {part}\n" not in path.read_text(encoding="utf-8"):
                    report(path, 1, "world", f"용사 노트에 「{part}」 칸이 없다 (관리/템플릿 - 인물)")
    for stem, name, field in (("스킬 도감", "skills", "id"), ("무기 도감", "weapons", "name"), ("등불탑과 부품", "towers", "name"), ("등불탑과 부품", "hero_towers", "name")):
        if stem not in notes:
            report(vault / "00 홈.md", 1, "world", f"'{stem}' 노트가 없다")
            continue
        text = notes[stem].read_text(encoding="utf-8")
        for r in table(name):
            if r[field] not in text:
                report(notes[stem], 1, "world", f"{name}.csv 의 '{r[field]}' 가 도감에 없다")


def lint_test_suites():
    """시험이 만들어만 두고 안 돌아가는 일을 막는다: tests/*_checks.gd 는 tests/suites 나 다른 시험이 불러야 하고,
    영역 파일은 tests/suite*.gd 를 이어받아야 실행기(tests/test_runner.gd)가 부른다."""
    files = sorted((ROOT / "tests").rglob("*.gd"))
    texts = {p: p.read_text(encoding="utf-8") for p in files}
    for path in files:
        if path.stem.endswith("_checks") and not any(path.name in t for p, t in texts.items() if p != path):
            report(path, 1, "test-suites", "아무 시험도 부르지 않는다 → tests/suites/<영역>.gd 에 test_ 함수로 잇는다")
        if path.parent.name == "suites" and not re.search(r'^extends "res://tests/suite\w*\.gd"', texts[path], re.M):
            report(path, 1, "test-suites", 'extends "res://tests/suite.gd" (또는 suite_*.gd) 가 아니다')
        if path.parent.name == "suites" and path.stem != "timing":
            for n, line in enumerate(texts[path].splitlines(), 1):
                if re.search(r"while Time\.get_ticks_[mu]sec\(\)", line):
                    report(path, n, "test-suites", "벽시계로 기다리면 바쁜 PC 에서 흔들린다 → await pass_time(초)")


def lint_portrait():
    """용사 카드 초상 규격 (art/sprites/portraits/standard.json): 캔버스 · 발바닥 · 크기(발→눈 · 눈 사이) · 몸 가운데.
    용사 표(classes.csv)의 모든 용사가 규격 목록에 있어야 하고, 초상이 규격대로 놓여 있어야 한다 (어긋나면 python tools/art/portrait_norm.py).
    늘 하는 검사는 지문(portrait_sources, 표준 라이브러리만 — CI), 그림 도구가 있으면 눈 위치를 재는 정밀 검사도
    (그림 14장을 재는 데 20초 → 통과한 그림 · 규격 · 도구가 그대로면 다시 재지 않는다)."""
    std_path = ROOT / "art/sprites/portraits/standard.json"
    if not std_path.exists():
        return
    sys.path.insert(0, str(ROOT / "tools/art"))
    import portrait_sources
    std = json.loads(std_path.read_text(encoding="utf-8"))
    ids = [r["id"] for r in csv.DictReader(l for l in (ROOT / "data/source/classes.csv").read_text(encoding="utf-8-sig").splitlines() if not l.startswith("#"))]
    for cid in ids:
        if cid not in std["heroes"]:
            report(std_path, 1, "portrait", f"용사 '{cid}' 가 초상 규격 목록(heroes)에 없다 → 넣고 python tools/art/portrait_norm.py")
    for cid, why in portrait_sources.verify(std):
        report(std_path, 1, "portrait", f"초상 '{cid}': {why}")
    try:
        import portrait_norm  # 그림 도구(OpenCV)가 있으면 눈 위치까지 재는 정밀 검사도 (CI 에는 없어도 지문 검사로 충분)
    except ImportError:
        return
    inputs = [std_path, *(ROOT / "tools/art" / f"{n}.py" for n in ("portrait_norm", "slice_sprites", "gen_ui")),
              *(p for cid in std["heroes"] for p in (portrait_norm.OUT / f"{cid}.png", portrait_norm.source(cid)) if p is not None and p.exists())]
    mark = hashlib.sha1(b"".join(hashlib.sha1(p.read_bytes()).digest() for p in inputs)).hexdigest()
    passed = ROOT / ".godot/lint_portrait_ok.txt"
    if passed.exists() and passed.read_text(encoding="utf-8") == mark:
        return
    bad = portrait_norm.check(std)
    for cid, why in bad:
        report(std_path, 1, "portrait", f"초상 '{cid}': {why}")
    if not bad and passed.parent.exists():
        passed.write_text(mark, encoding="utf-8")


def lint_i18n():
    """글로벌 운영(docs/GLOBAL_OPS.md): 화면 코드에 한글을 직접 쓴 줄 수는 늘어나면 안 된다 (새 글자는 data/source/texts.csv + T.t).
    지금 있는 줄 수는 tools/i18n_baseline.json 에 적어 두고, 옮길 때마다 줄인다 (줄었으면 기준을 낮추라고 알려 준다)."""
    base_path = ROOT / "tools/i18n_baseline.json"
    counts = {}
    for f in gd_files(GAME):
        n = 0
        for raw in f.read_text(encoding="utf-8").splitlines():
            code = raw.split("##")[0]
            if "GameLog." in code or "check(" in code or "_fail(" in code or "push_" in code:
                continue
            if any(re.search("[가-힣]", lit) for lit in re.findall(r'"([^"]*)"', code)):
                n += 1
        if n:
            counts[f.relative_to(ROOT).as_posix()] = n
    total = sum(counts.values())
    if not base_path.exists():
        base_path.write_text(json.dumps({"total": total, "files": counts}, ensure_ascii=False, indent="	") + chr(10), encoding="utf-8")
        return
    base = json.loads(base_path.read_text(encoding="utf-8"))
    for name, n in counts.items():
        if n > int(base["files"].get(name, 0)):
            report(ROOT / name, 1, "i18n", f"화면 코드의 한글 줄이 {base['files'].get(name, 0)} → {n} 로 늘었다. 새 글자는 data/source/texts.csv 에 넣고 T.t(\"키\") 로 부른다.")
    if total < int(base["total"]):
        print(f"  i18n: 한글 줄 {base['total']} → {total} 로 줄었다. tools/i18n_baseline.json 을 지우고 lint 를 다시 돌려 기준을 낮춰라.")


def lint_file_size():
    """한 파일이 여러 일을 떠안지 않게: game/ · core/ 의 .gd 는 tools/file_size_baseline.json 의 limit 줄까지.
    이미 넘은 파일은 그 기준 파일에 지금 줄 수를 적어 두고 더 늘지 못하게 한다 (줄었으면 기준을 낮추라고 알려 준다)."""
    base = json.loads((ROOT / "tools/file_size_baseline.json").read_text(encoding="utf-8"))
    limit = int(base["limit"])
    for f in gd_files(CORE, GAME):
        rel = f.relative_to(ROOT).as_posix()
        n = len(f.read_text(encoding="utf-8").splitlines())
        allowed = max(limit, int(base["files"].get(rel, 0)))
        if n > allowed:
            report(f, 1, "file-size",
                   f"{n}줄 — {allowed}줄을 넘었다. 한 파일이 바뀌는 이유가 다른 여러 일을 떠안고 있다는 뜻이다: 그 덩어리를 따로 떼어 내라 "
                   "(예: game/ui/hud.gd → game/ui/hud/*.gd, docs/HUD_LAYOUT.md 「코드 나눔」). 기준 숫자를 올려 넘기지 마라.")
        elif rel in base["files"] and n < int(base["files"][rel]):
            print(f"  file-size: {rel} {base['files'][rel]} → {n} 줄로 줄었다. tools/file_size_baseline.json 의 숫자를 낮춰라 ({limit} 이하면 지운다).")


## 전투에서 3D 판으로만 그리는 그림: 그래픽 카드에 압축해 올린다 (compress/mode=2 = VRAM 압축, high_quality = PC BPTC · 폰 ASTC 4x4).
## 무손실로 두면 메모리를 4배 쓴다 (전투 텍스처 193 → 107MB, docs/PERFORMANCE.md). 화면(2D) 그림인 초상 · 움직이는 초상과 원본(raw)은 뺀다.
BATTLE_VRAM_SKIP = {"raw", "portraits"}
BATTLE_VRAM_EXTRA = ["art/terrain/landmarks/arcana.png.import", "art/terrain/landmarks/relics.png.import", "art/fx/matter.png.import", "art/fx/spirit.png.import"]


def lint_battle_vram():
    imports = [p for p in sorted((ROOT / "art/sprites").rglob("*.png.import")) if p.relative_to(ROOT / "art/sprites").parts[0] not in BATTLE_VRAM_SKIP]
    imports += [ROOT / f for f in BATTLE_VRAM_EXTRA if (ROOT / f).exists()]
    for imp in imports:
        if not imp.with_suffix("").exists():
            continue
        text = imp.read_text(encoding="utf-8")
        if "compress/mode=2" not in text or "compress/high_quality=true" not in text:
            report(imp, 1, "battle-vram",
                   "전투 3D 그림은 VRAM 압축으로 가져온다: .import 에서 compress/mode=2 · compress/high_quality=true 로 바꾸고 "
                   "godot --headless --path . --import (새 그림은 기본이 무손실이라 4배 메모리). docs/PERFORMANCE.md")


## 화면(2D) · 전장 장식 그림 중 큰 것은 손실 WebP 로 가져온다 (compress/mode=1, lossy_quality 0.9 이상). 무손실(mode=0)은 JPG 까지 다시
## 크게 저장해, 2026-12-17 APK 그림 194MB 중 89MB 가 무손실이었다 → Google Play 기본 모듈 다운로드 상한 200MB 를 넘는다.
## 품질 0.92 에서 가장 나쁜 그림도 2~3배 확대해야 차이가 보인다 (docs/PERFORMANCE.md §4). 메모리는 같다 (화면에 올릴 때 푼다).
## 빼는 것: UI 틀 · 아이콘(가장자리가 또렷해야), 바닥 섞기 데이터(splat — 색이 아니다), 불의 띠(fire_* — 색마다 다른 장이 들어 있다), 갈라진 유리(rift_cracks — 색마다 닿는 때 · 조각의 번호 · 거리가 들어 있다), 강화 숫자(rite_digits — 색마다 글자 · 깊이 · 획의 차례가 들어 있다), 픽셀을 그대로 비교하는 초상(테스트 「원화」), 내보내지 않는 원본.
SCREEN_LOSSY_MIN = 100_000
SCREEN_LOSSY_SKIP = ("art/ui/", "art/sprites/portraits/", "art/build/", "art/fx/fire_", "art/fx/rite_digits", "art/fx/rift_cracks", "art/fx/rift_veins")


def lint_screen_lossy():
    for imp in sorted((ROOT / "art").rglob("*.import")):
        rel = imp.relative_to(ROOT).as_posix()
        src = imp.with_suffix("")
        if (rel.startswith(SCREEN_LOSSY_SKIP) or "/raw/" in rel or "/splat" in rel or src.suffix.lower() not in (".png", ".jpg", ".jpeg", ".webp")
                or re.match(r"art/map/[^/]+/guide\.png", rel) or not src.exists() or src.stat().st_size < SCREEN_LOSSY_MIN):
            continue
        text = imp.read_text(encoding="utf-8")
        if "compress/mode=0" in text:
            report(imp, 1, "screen-lossy",
                   f"{src.stat().st_size // 1000}KB 그림을 무손실로 가져옴 → .import 에서 compress/mode=1 · compress/lossy_quality=0.92 로 바꾸고 "
                   "godot --headless --path . --import (APK 크기: Google Play 기본 모듈 200MB 상한, docs/PERFORMANCE.md)")


## 로비 · 뽑기 · 무기 · 카드 · 스킬 · 보스 안내처럼 늘 들고 있는 화면 그림: 그래픽 카드에 압축해 올린다 (전투 그림과 같은 방식).
## WebP(mode 0 · 1)는 파일만 작고, 읽을 때 CPU 가 풀어 메모리를 4배 쓴다 — 2026-12-22 로비 282 → 193MB, 그 그림들 읽기 1226 → 293ms.
## 가로 · 세로가 4의 배수일 때만 안전하다: 아니면 엔진이 크기를 맞추면서 픽셀 자리가 밀린다 (frame_map 은 모서리를 픽셀로 자르므로 뺀다).
SCREEN_VRAM = (r"art/(?:(?:gacha/[^/]+|story/[^/]+|raid/[^/]+|skills/[^/]+|skills/special/[^/]+|weapons/[^/]+|collection/cards/[^/]+|ui/lobby_bg|ui/supply/[^/]+"
               r"|ui/battle/crest_[^/]+|fx/fire_[^/]+|fx/rite_digits|collection/album/(?:book|parts|bonds|draft|plate)|ui/settings/(?:account|desk|guide|sound|world))\.(?:png|jpg|webp)"
               r"|(?:collection/trim/(?:combo_[^/]+|lobby_ring)|app/launch/(?:astrolabe|skyblade)|raid/impact_sigil|shop/vip_badge|ui/icons/story_tabs)"
               r"\.(?:png|svg))\.import")
SCREEN_VRAM_SKIP = ("art/gacha/spark_dot.png",)


def lint_screen_vram():
    for imp in sorted((ROOT / "art").rglob("*.import")):
        rel = imp.relative_to(ROOT).as_posix()
        if not re.fullmatch(SCREEN_VRAM, rel) or rel.removesuffix(".import") in SCREEN_VRAM_SKIP or not imp.with_suffix("").exists():
            continue
        text = imp.read_text(encoding="utf-8")
        if "compress/mode=2" not in text or "compress/high_quality=true" not in text:
            report(imp, 1, "screen-vram",
                   "늘 들고 있는 화면 그림은 VRAM 압축으로 가져온다: .import 에서 compress/mode=2 · compress/high_quality=true 로 바꾸고 "
                   "godot --headless --path . --import (가로 · 세로는 4의 배수로 만든다). docs/PERFORMANCE.md")


def lint_export_frames():
    """용사 몸 세트에서 시트(stride · attack)로 옮겨진 낱장은 내보내기에서 뺀다. 시트를 다시 만들어 낱장이 다시 필요해졌는데
    빼는 무늬에 걸리면 폰 · PC 빌드에서만 그 자세가 사라진다 → SpriteVisual._load 와 같은 순서로 필요한 낱장을 세어 맞춰 본다."""
    import fnmatch
    pats = _export_excludes()
    for meta_path in sorted((ROOT / "art/sprites").rglob("*.json")):
        folder = meta_path.parent
        rel = folder.relative_to(ROOT).as_posix()
        if meta_path.stem != folder.name or "/raw" in rel:
            continue
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        if "anims" not in meta or any(fnmatch.fnmatchcase(f"{rel}/frame_00.png", p) for p in pats):
            continue
        stride_path = folder / "stride.json"
        stride = json.loads(stride_path.read_text(encoding="utf-8")) if stride_path.exists() else {}
        attack = stride.get("attack", {})
        anims = {**meta["anims"], **stride.get("anims", {}), **attack.get("anims", {})}
        cells = {int(k) for page in (stride.get("atlas", meta.get("atlas", {})), attack.get("atlas", {})) for k in page.get("cells", {})}
        need = {a["body"] if a.get("body", -1) >= 0 else i for a in anims.values() for i in a["frames"] if i not in cells}
        for i in sorted(need):
            path = f"{rel}/frame_{i:02d}.png"
            hit = next((p for p in pats if fnmatch.fnmatchcase(path, p)), None)
            if hit:
                report(meta_path, 1, "export-frames", f"게임이 읽는 '{path}' 가 내보내기에서 빠지는 무늬 '{hit}' 에 걸린다 → export_presets.cfg 의 exclude_filter 를 고친다.")


def lint_string_newline():
    """GDScript 의 따옴표 하나짜리 문자열("..." · '...')이 줄을 넘어가면 잡는다. 셸 heredoc 으로 .gd 를 고치면 "\\n" 이 진짜 줄바꿈으로
    바뀌어 들어가는데, 컴파일은 되므로 눈에 안 띈다 (2026-12-17 하루에 세 번: 테스트 두 곳 · 검증 도구). 여러 줄 글은 \"\"\" 를 쓴다."""
    for f in sorted([*GAME.rglob("*.gd"), *(ROOT / "core").rglob("*.gd"), *(ROOT / "tests").rglob("*.gd"), *(ROOT / "tools").rglob("*.gd")]):
        triple = False
        for n, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            quote = ""
            i = 0
            while i < len(line):
                ch = line[i]
                if triple:
                    if line.startswith('"""', i):
                        triple = False
                        i += 3
                        continue
                elif quote:
                    if ch == "\\":
                        i += 2
                        continue
                    if ch == quote:
                        quote = ""
                elif line.startswith('"""', i):
                    triple = True
                    i += 3
                    continue
                elif ch in "\"'":
                    quote = ch
                elif ch == "#":
                    break
                i += 1
            if quote:
                report(f, n, "string-newline",
                       "문자열이 이 줄에서 닫히지 않는다 — \\n 이 진짜 줄바꿈으로 들어갔을 가능성이 크다 (셸 heredoc). Edit 로 \"\\n\" 을 쓰거나 여러 줄 글은 \"\"\" 로")


def lint_shader_float_eq():
    """조각(fragment) 셰이더에서 보간된 값을 실수 리터럴과 == / != 로 비교하면, 꼭짓점마다 같은 수를 넣어도 삼각형 안에서
    6.9999995 처럼 어긋나 픽셀마다 참 · 거짓이 갈리고 카메라가 움직이면 자글거린다 (2026-12-16 랜드마크 빛 웅덩이)."""
    cmp = re.compile(r"[=!]=\s*-?\d+\.\d*|\d+\.\d*\s*[=!]=")
    for f in sorted([*GAME.rglob("*.gdshader"), *GAME.rglob("*.gdshaderinc")]):
        depth = 0
        inside = False
        for n, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            line = raw.split("//", 1)[0]
            if not inside and re.match(r"\s*void\s+fragment\s*\(", line):
                inside, depth = True, 0
            if inside:
                if cmp.search(line):
                    report(f, n, "shader-float-eq",
                           "fragment 에서 실수를 == / != 로 비교함 — 보간된 값은 정확히 같지 않다. round() 한 뒤 비교하거나 범위(< 0.5)로.")
                depth += line.count("{") - line.count("}")
                if depth <= 0 and "}" in line:
                    inside = False


def _export_excludes() -> list:
    """export_presets.cfg 의 모든 exclude_filter 무늬 (Godot 처럼 * 는 / 까지 맞는다 = fnmatch)."""
    pats = []
    for m in re.finditer(r'^exclude_filter="([^"]*)"', (ROOT / "export_presets.cfg").read_text(encoding="utf-8"), re.M):
        pats += [p.strip() for p in m.group(1).split(",") if p.strip()]
    return pats


def lint_export_excludes():
    """폰 · 아이폰 내보내기에서 빼는 파일(원본 그림 raw · 지도 guide · tools …)을 실행 코드 · 데이터가 부르면, PC 에서는 되고 폰에서만 조용히 빠진다."""
    import fnmatch
    pats = _export_excludes()
    files = [f for d in ("game", "core", "scenes") for ext in ("*.gd", "*.tscn", "*.tres") for f in (ROOT / d).rglob(ext)]
    files += list((ROOT / "data/config").rglob("*.json"))
    for f in files:
        for n, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            for m in re.finditer(r"res://([\w./\-]+)", line):
                path = m.group(1)
                hit = next((p for p in pats if fnmatch.fnmatchcase(path, p)), None)
                if hit:
                    report(f, n, "export-exclude",
                           f"'res://{path}' 는 내보내기에서 빠지는 무늬 '{hit}' 에 걸려 폰 빌드에 없다 → 게임이 쓰는 파일은 raw · guide 밖에 두거나 "
                           "export_presets.cfg 의 exclude_filter 를 고친다.")


def lint_skill_art():
    """스킬 아이콘: skills.csv ↔ art/skills/prompts.json 의 시트 목록 ↔ art/skills/<id>.png 가 어긋나면 그림 없는 스킬이 생기거나
    다시 만들 때 빠진다. 작게(28~64px) 그리므로 밉맵으로 가져와야 자글거리지 않는다 (SkillArt.view)."""
    spec_path = ROOT / "art/skills/prompts.json"
    if not spec_path.exists():
        return
    spec = json.loads(spec_path.read_text(encoding="utf-8"))
    ids = [r["id"] for r in _csv_rows("skills")]
    listed = [sid for sh in spec["sheets"] for sid in sh["ids"]]
    fix = "python tools/art/gen_skills.py generate --engine agy → process"
    for sid in sorted({s for s in listed if listed.count(s) > 1}):
        report(spec_path, 1, "skill-art", f"스킬 '{sid}' 가 시트 목록에 두 번 있다")
    for sid in ids:
        if sid not in listed:
            report(spec_path, 1, "skill-art", f"스킬 '{sid}' (skills.csv) 가 시트 목록에 없다 → sheets 와 skills 에 넣고 {fix}")
        elif sid not in spec["skills"]:
            report(spec_path, 1, "skill-art", f"스킬 '{sid}' 의 그림 설명(skills)이 없다")
        png = ROOT / "art/skills" / f"{sid}.png"
        if not png.exists():
            report(spec_path, 1, "skill-art", f"스킬 '{sid}' 아이콘 파일이 없다 → {fix}")
            continue
        imp = Path(str(png) + ".import")
        if imp.exists() and "mipmaps/generate=true" not in imp.read_text(encoding="utf-8"):
            report(imp, 1, "skill-art", "스킬 아이콘은 작게 그리므로 밉맵으로 가져온다: mipmaps/generate=true 로 바꾸고 godot --headless --path . --import")
    for sid in listed:
        if sid not in ids:
            report(spec_path, 1, "skill-art", f"시트 목록의 '{sid}' 는 skills.csv 에 없는 스킬. 목록에서 지워라")
    for png in (ROOT / "art/skills").glob("*.png"):
        if png.stem not in ids:
            report(png, 1, "skill-art", "skills.csv 에 없는 스킬의 아이콘. 지워라")


def lint_texts():
    """화면 글자 표(data/source/texts.csv)의 구조 문제 — 규칙 · 설명은 tools/texts.py (docs/TEXT_SYSTEM.md)."""
    sys.path.insert(0, str(ROOT / "tools"))
    import texts
    for rule, msg in texts.problems():
        report(texts.TABLE, 1, "texts", f"({rule}) {msg}")


## 이름을 코드가 이어 붙여 트는 소리: <접두어><표의 id> (Sfx 가 Events 를 듣고 atk_<무기 종류> · kill_<몬스터>)
SFX_BY_ID = {"atk_": "weapon_types", "kill_": "monsters", "skill_": "skills", "land_": "skills",
             "vo_skill_": "classes", "vo_hurt_": "classes", "vo_down_": "classes"}


def lint_sfx():
    """효과음: 목록(data/config/sfx.json) ↔ 합성한 파일(art/audio/sfx) ↔ 코드에서 부르는 이름이 어긋나면 소리가 조용히 안 난다."""
    spec_path = ROOT / "data/config/sfx.json"
    spec = json.loads(spec_path.read_text(encoding="utf-8"))
    out_dir = ROOT / spec["dir"].replace("res://", "")
    used = {}
    for f in gd_files(GAME):
        for n, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            calls = "Sfx.play(" in raw or (f.name == "sfx.gd" and "play(" in raw and "func play" not in raw)
            if "ClickFx.sounds(" in raw:  # 단추에 적어 두고 누를 때 트는 소리
                for name in re.findall(r'"(\w+)"', raw[raw.index("ClickFx.sounds("):]):
                    used.setdefault(name, (f, n))
            if calls:
                for name in re.findall(r'"(\w+)"', raw[raw.index("play("):]):
                    if not name.endswith("_"):
                        used.setdefault(name, (f, n))
            if f.name == "summon_plan.gd" and "_cue(" in raw and not raw.startswith("func "):  # 시간표에 적어 두고 그 시각에 트는 소리 (SummonPlan)
                for name in re.findall(r'"(\w+)"', raw[raw.index("_cue("):]):
                    used.setdefault(name, (f, n))
    looks = json.loads((ROOT / "data/config/foe_fx.json").read_text(encoding="utf-8"))["strikes"]
    for look, d in looks.items():
        for name in [f"foe_{look}"] + ([f"rise_{look}"] if f"rise_{look}" in spec["sounds"] else []):
            used.setdefault(name, (spec_path, 1))
            if name not in spec["sounds"]:
                report(spec_path, 1, "sfx", f"'{name}' 이 없다 — 마물 '{look}' 의 공격 소리 (data/config/foe_fx.json 의 strikes 마다 하나)")
    for name in spec["sounds"]:
        if name.startswith(("foe_", "rise_")) and name.split("_", 1)[1] not in looks:
            report(spec_path, 1, "sfx", f"'{name}': '{name.split('_', 1)[1]}' 은 data/config/foe_fx.json 의 strikes 에 없는 겉모습")
    fates = {k for k, d in json.loads((ROOT / "data/config/skill_fx.json").read_text(encoding="utf-8"))["fates"].items() if isinstance(d, dict)}
    for fate in fates:
        used.setdefault(f"fell_{spec.get('fell_as', {}).get(fate, fate)}", (spec_path, 1))
    for name in spec["sounds"]:
        if name.startswith("fell_") and name[len("fell_"):] not in fates:
            report(spec_path, 1, "sfx", f"'{name}': '{name[len('fell_'):]}' 은 data/config/skill_fx.json 의 fates 에 없는 속성")
    elements = {r["look"] for r in _csv_rows("tower_parts") if r.get("look")}
    for name in [p + e for p in ("tower_", "burst_") for e in sorted(elements)]:
        used.setdefault(name, (spec_path, 1))
        if name not in spec["sounds"]:
            report(spec_path, 1, "sfx", f"'{name}' 이 없다 — 조립 타워의 속성마다 쏘는 소리와 터지는 소리가 하나씩 있어야 한다")
    for prefix, table in SFX_BY_ID.items():
        ids = {r["id"] for r in _csv_rows(table)} | (set(looks) if prefix == "kill_" else set())
        for name in spec["sounds"]:
            if name.startswith(prefix):
                if name[len(prefix):] in ids:
                    used.setdefault(name, (spec_path, 1))
                else:
                    report(spec_path, 1, "sfx", f"'{name}': '{name[len(prefix):]}' 은 {table}.csv 에 없는 id (소리 이름 = {prefix}<id>)")
    skill_ids = {r["id"] for r in _csv_rows("skills")}
    for name, d in spec["sounds"].items():
        for sid in d.get("for", []):
            if sid not in skill_ids:
                report(spec_path, 1, "sfx", f"'{name}'.for: '{sid}' 은 skills.csv 에 없는 id")
    for name in spec["sounds"]:
        if not (out_dir / f"{name}.wav").exists():
            report(spec_path, 1, "sfx", f"'{name}' 의 파일이 없다 → python tools/audio/gen_sfx.py")
        if name not in used:
            report(spec_path, 1, "sfx", f"'{name}' 을 트는 곳이 없다. 쓰지 않으면 목록에서 지워라.")
    for name, (f, n) in used.items():
        if name not in spec["sounds"]:
            report(f, n, "sfx", f"'{name}' 은 효과음 목록(data/config/sfx.json)에 없다. 목록에 추가하고 gen_sfx.py 를 돌려라.")
    for wav in out_dir.glob("*.wav"):
        base = re.sub(r"_\d+$", "", wav.stem) if re.search(r"_\d+$", wav.stem) else wav.stem
        if wav.stem not in spec["sounds"] and base not in spec["sounds"]:
            report(wav, 1, "sfx", "효과음 목록에 없는 파일. 목록에 넣거나 지워라 (<이름>_2.wav 처럼 번호가 붙은 것은 같은 소리의 후보).")


def lint_music():
    """배경음악: 목록(data/config/music.json) ↔ 파일(art/audio/music/*.ogg) ↔ 장면 · 신호가 부르는 곡. 어긋나면 음악이 조용히 안 난다."""
    spec_path = ROOT / "data/config/music.json"
    spec = json.loads(spec_path.read_text(encoding="utf-8"))
    out_dir = ROOT / spec["dir"].replace("res://", "")
    tracks = spec.get("tracks", {})
    for name in tracks:
        if not (out_dir / f"{name}.ogg").exists():
            report(spec_path, 1, "music", f"'{name}' 의 파일이 없다 → python tools/audio/gen_music_eleven.py process {name}")
        imp = out_dir / f"{name}.ogg.import"
        if imp.exists() and "loop=true" not in imp.read_text(encoding="utf-8"):
            report(imp, 1, "music", f"'{name}' 이 반복하지 않는다 (loop=true · loop_offset 은 gen_music_eleven.py 가 쓴다)")
    known = {"chapters": _csv_ids(ROOT / "data/source/chapters.csv"), "boss_stages": _csv_ids(ROOT / "data/source/stages.csv")}
    for kind in ("scenes", "events", "chapters", "boss_stages", "boss_modes"):
        for key, names in spec.get(kind, {}).items():
            if isinstance(names, list) and kind in ("events", "boss_stages", "boss_modes"):
                report(spec_path, 1, "music", f"{kind}.{key} 는 곡 하나(글자)여야 한다 — 배열은 scenes · chapters 만 (MusicPlayer 가 번갈아 튼다)")
                continue
            if kind in known and key not in known[kind]:
                report(spec_path, 1, "music", f"{kind}.{key} 가 {'chapters' if kind == 'chapters' else 'stages'}.csv 에 없다 (오타면 그 곡이 조용히 안 난다)")
            for name in names if isinstance(names, list) else [names]:
                if name and name not in tracks:
                    report(spec_path, 1, "music", f"{kind}.{key} 의 곡 '{name}' 이 tracks 에 없다")
    played = {n for kind in ("scenes", "events", "chapters", "boss_stages", "boss_modes") for v in spec.get(kind, {}).values() for n in (v if isinstance(v, list) else [v])}
    for name in tracks:
        if name not in played:
            report(spec_path, 1, "music", f"'{name}' 을 트는 장면 · 신호가 없다 → tracks 와 art/audio/music 에서 뺀다 (원본은 art/audio/raw/music 에 남는다)")
    for ogg in out_dir.glob("*.ogg") if out_dir.exists() else []:
        if ogg.stem not in tracks:
            report(ogg, 1, "music", "배경음악 목록에 없는 파일. 목록에 넣거나 지워라.")
    prompts = json.loads((ROOT / "art/audio/music_prompts.json").read_text(encoding="utf-8")).get("tracks", {})
    called = {n for kind in ("scenes", "events", "chapters", "boss_stages", "boss_modes") for v in spec.get(kind, {}).values() for n in (v if isinstance(v, list) else [v])}
    free = sorted(n for n in called if prompts.get(n, {}).get("license") == "suno_free_noncommercial")
    if free:
        print(f"참고: 게임에서 트는 Suno 무료 계정 곡 {len(free)}개 ({' · '.join(free)}) — 상업 사용 불가, 출시 전에 교체 (docs/LAUNCH.md 5-5)")


def _csv_ids(path):
    rows = path.read_text(encoding="utf-8-sig").splitlines()[1:]
    return {r.split(",", 1)[0] for r in rows if r and not r.startswith("#")}


## 첫 화면 전에 읽히는 코드(자동 로드 + 첫 장면)는 가볍게: 여기서 클래스 이름 하나가 화면 · 전투를 부르면 그 그림 · 셰이더 수백 개가
## 별자리 로딩 화면보다 먼저 줄줄이 읽혀, 실행 직후 멈춘 그림만 10초 넘게 보였다 (2026-12-21, docs/PERFORMANCE.md "첫 화면").
BOOT_HEAVY = {"game/battle/battle.gd": "전투", "game/app/lobby.gd": "로비", "game/entities/player.gd": "용사", "game/app/pages/weapon_page.gd": "무기 창"}
BOOT_RES_LIMIT = 70


def _gd_graph():
    names = {}
    for f in gd_files(CORE, GAME):
        m = re.search(r"^class_name\s+(\w+)", f.read_text(encoding="utf-8"), re.M)
        if m:
            names[m.group(1)] = f.relative_to(ROOT).as_posix()
    edges = {}
    def deps(rel):
        if rel in edges:
            return edges[rel]
        out = {}
        path = ROOT / rel
        if rel.endswith(".gd") and path.exists():
            for n, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                for target in re.findall(r'(?:preload|extends)\s*\(?\s*"res://([^"]+)"', raw):
                    out.setdefault(target, n)
                code = code_part(raw).split("#", 1)[0]
                for word in set(re.findall(r"\b[A-Z]\w+\b", code)):
                    if word in names and names[word] != rel:
                        out.setdefault(names[word], n)
        edges[rel] = out
        return out
    return deps


def _reached(roots, deps):
    parent = {r: None for r in roots}
    queue = list(roots)
    while queue:
        rel = queue.pop()
        for target in deps(rel):
            if target not in parent:
                parent[target] = rel
                if target.endswith(".gd"):
                    queue.append(target)
    return parent


def _report_heavy(rule, heavies, parent, deps, message):
    for heavy, label in heavies.items():
        if heavy not in parent or parent[heavy] is None:
            continue
        chain = []
        rel = heavy
        while rel is not None:
            chain.append(rel.rsplit("/", 1)[-1])
            rel = parent[rel]
        first = parent[heavy]
        report(ROOT / first, deps(first)[heavy], rule, message.format(what=f"{label}({chain[0]})", chain=" ← ".join(chain)))


def lint_boot_light():
    project = (ROOT / "project.godot").read_text(encoding="utf-8")
    roots = re.findall(r'^\w+="\*?res://([^"]+\.gd)"', project.split("[autoload]", 1)[1].split("\n[", 1)[0], re.M)
    main = re.search(r'run/main_scene="res://([^"]+)"', project)
    if main:
        roots += re.findall(r'path="res://([^"]+\.gd)"', (ROOT / main.group(1)).read_text(encoding="utf-8"))
    deps = _gd_graph()
    parent = _reached(roots, deps)
    _report_heavy("boot-light", BOOT_HEAVY, parent, deps,
                  "첫 화면 전에 {what} 이 통째로 읽힌다: {chain}. 이름 대신 가벼운 클래스로 옮기거나 쓸 때 load() 로 (docs/PERFORMANCE.md \"첫 화면\")")
    loaded = [r for r in parent if not r.endswith(".gd")]
    if len(loaded) > BOOT_RES_LIMIT:
        report(ROOT / "project.godot", 1, "boot-light", f"첫 화면 전에 그림 · 셰이더 {len(loaded)}개를 읽는다 (상한 {BOOT_RES_LIMIT}) — 자동 로드 · boot 에서 이어지는 preload 를 줄인다")


## 로비는 전투 코드를 부르지 않는다: 창 하나가 Battle.deck_basic() 을 부른 것만으로 전투 스크립트 92개를 다 읽은 뒤에야 첫 로비가 떴다 (2026-12-22).
## 전투 장면은 로비가 뜬 뒤 뒤에서 읽는다 (Arrival.finish). 두 화면이 함께 쓰는 계산은 GameDB · HeroLoadout · EquipPose 처럼 노드를 모르는 곳에 둔다.
LOBBY_HEAVY = {"game/battle/battle.gd": "전투", "game/ui/hud.gd": "전투 화면", "game/entities/player.gd": "전투 용사", "game/entities/hero_rig.gd": "전투 용사 몸",
               "game/entities/monster.gd": "몬스터", "game/battle/skill_runner.gd": "전투 스킬"}


def lint_lobby_light():
    deps = _gd_graph()
    _report_heavy("lobby-light", LOBBY_HEAVY, _reached(["game/app/lobby.gd"], deps), deps,
                  "첫 로비가 {what} 을 다 읽을 때까지 뜨지 않는다: {chain}. 노드를 모르는 가벼운 클래스로 옮겨 부른다 (docs/PERFORMANCE.md \"첫 화면\")")


## 전투는 로비의 큰 화면을 부르지 않는다: 스크립트를 부르면 그 스크립트가 상수로 읽어 둔 그림까지 전투 내내 메모리에 남는다.
## 작은 계산 하나(공명 · 쉼표 숫자 · 글자 맞추기 · 등급 색)를 화면 스크립트에서 빌려 써서 로비 화면 90개와 그림 60 MB 가 전투에 딸려 왔다 (2026-12-27)
BATTLE_HEAVY = {"game/app/lobby.gd": "로비", "game/app/pages/battle_page.gd": "전투 준비 화면", "game/app/pages/stage_map.gd": "이야기 지도",
                "game/app/pages/character_page.gd": "용사 화면", "game/app/pages/weapon_page.gd": "무기 화면", "game/app/pages/tower_page.gd": "타워 화면",
                "game/app/pages/gacha_page.gd": "뽑기 화면", "game/app/pages/shop_page.gd": "상점 화면", "game/app/pages/enhance_rite.gd": "강화 의식",
                "game/app/radiance_blaze.gd": "축복의 불", "game/app/settings_sheet.gd": "설정 창"}


def lint_battle_light():
    deps = _gd_graph()
    _report_heavy("battle-light", BATTLE_HEAVY, _reached(["game/battle/battle.gd"], deps), deps,
                  "전투하는 동안 {what} 과 그 그림이 메모리에 남는다: {chain}. 함께 쓰는 계산은 T · FitText · Rarity · WeaponCard 처럼 가벼운 곳에 두고 부른다 (docs/PERFORMANCE.md §1 의 20)")


## 게임에 들어가는 그림 · 소리인데 이름을 부르는 곳이 없음: 새 그림으로 바꾸고 옛 파일을 남겨 두면 빌드만 커진다 (2026-12-22 정리 때 17개).
## 이름 끝 번호(_2 · frame_03)는 떼고 본다. "vo_skill_" + 용사처럼 이어 붙여 부르는 이름은 앞부분과 뒷부분이 따로 나오면 통과.
ART_SUFFIXES = {".png", ".jpg", ".webp", ".svg", ".ogg", ".wav", ".mp3"}


def lint_background():
    """뒤에서 읽기 · 계산은 core/background.gd 를 거친다: 바로 부르면 게임이 꺼질 때 기다려 주지 못해 로딩 중에 끄면 비정상 종료된다 (2026-12-22)."""
    for f in sorted([*(ROOT / "core").rglob("*.gd"), *GAME.rglob("*.gd")]):
        if f.name == "background.gd":
            continue
        for n, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            if re.search(r"load_threaded_request\(|WorkerThreadPool\.add_task\(", line) and not line.lstrip().startswith("#"):
                report(f, n, "background", "뒤에서 하는 일을 바로 시작했다 → Background.read · Background.run (core/background.gd)")


def lint_unused_art():
    import fnmatch
    pats = _export_excludes()
    texts = [f.read_text(encoding="utf-8", errors="ignore") for base in ("core", "game", "scenes", "data/config", "data/generated")
             for f in (ROOT / base).rglob("*") if f.suffix in (".gd", ".json", ".tscn", ".gdshader", ".gdshaderinc")]
    texts.append((ROOT / "project.godot").read_text(encoding="utf-8"))
    texts.append(re.sub(r'exclude_filter="[^"]*"', "", (ROOT / "export_presets.cfg").read_text(encoding="utf-8")))
    shipped = []
    for f in (ROOT / "art").rglob("*"):
        rel = f.relative_to(ROOT).as_posix()
        if "/raw/" in rel or rel.startswith("art/build/"):
            continue
        if f.suffix == ".json" and "prompt" not in f.name:
            texts.append(f.read_text(encoding="utf-8", errors="ignore"))
        elif f.suffix in ART_SUFFIXES and not any(fnmatch.fnmatchcase(rel, p) for p in pats) and not any((d / ".gdignore").exists() for d in f.parents):
            shipped.append((f, rel))
    words = set(re.findall(r"\w+", "\n".join(texts)))
    def called(name):
        return name in words or any(c == "_" and name[:i + 1] in words and name[i + 1:] in words for i, c in enumerate(name))
    for f, rel in sorted(shipped):
        stem = re.sub(r"_?\d+$", "", f.stem)
        name = f.parent.name if stem in ("", "frame") else stem
        if not called(name) and not called(f.stem):
            report(f, 1, "unused-art", f"'{rel}' 의 이름을 부르는 곳이 없다 → 지우거나(깃에 남는다), 원본이면 raw/ 로 옮기거나, 도구만 쓰면 export_presets.cfg 에서 뺀다")


## 한 변이 이보다 긴 그림은 옛 그래픽 칩에서 통째로 올라가지 않는다 (OpenGL ES 3.0 이 보장하는 크기는 2048, 2015년 뒤의 폰은 거의 4096 이상).
## 2026-12-22 용사 공격 시트 둘이 세로 4640 이라, 그런 폰에서는 공격하는 동안 용사가 사라질 뻔했다
TEXTURE_MAX = 4096


def _picture_size(f: Path) -> tuple:
    head = f.open("rb").read(64)
    if head[:8] == b"\x89PNG\r\n\x1a\n":
        return int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big")
    if head[:4] == b"RIFF" and head[12:16] == b"VP8X":
        return int.from_bytes(head[24:27], "little") + 1, int.from_bytes(head[27:30], "little") + 1
    if head[:4] == b"RIFF" and head[12:16] == b"VP8L":
        bits = int.from_bytes(head[21:25], "little")
        return (bits & 0x3FFF) + 1, (bits >> 14 & 0x3FFF) + 1
    if head[:4] == b"RIFF" and head[12:16] == b"VP8 ":
        return int.from_bytes(head[26:28], "little") & 0x3FFF, int.from_bytes(head[28:30], "little") & 0x3FFF
    if head[:2] == b"\xff\xd8":
        data, i = f.read_bytes(), 2
        while i + 9 < len(data) and data[i] == 0xFF:
            if data[i + 1] in range(0xC0, 0xD0) and data[i + 1] not in (0xC4, 0xC8, 0xCC):
                return int.from_bytes(data[i + 7:i + 9], "big"), int.from_bytes(data[i + 5:i + 7], "big")
            i += 2 + int.from_bytes(data[i + 2:i + 4], "big")
    return 0, 0


## 유닛 시트는 여백을 잘라 붙인다 (tools/art/pack_sheets.py). 새로 만든 시트를 그대로 두거나, 칸 자리가 그림과 어긋나면 잡는다
def lint_sheet_margin():
    for meta in sorted((ROOT / "art/sprites").rglob("*.json")):
        rel = meta.relative_to(ROOT).as_posix()
        if "/raw/" in rel:
            continue
        data = json.loads(meta.read_text(encoding="utf-8"))
        if not isinstance(data, dict):
            continue
        if "/raid_dragon/" in rel and "sheets" in data and "rects" not in data:
            report(meta, 1, "sheet-margin", "컷 묶음의 빈 여백을 자르지 않아 게임이 읽지 못한다 → python tools/art/pack_sheets.py 뒤에 가져오기(--import)")
        for atlas in (data.get("atlas"), *data.get("atlas_more", []), (data.get("attack") or {}).get("atlas") if meta.name == "stride.json" else None):
            if not atlas or "cells" not in atlas:
                continue
            fix = f"python tools/art/pack_sheets.py {meta.parent.relative_to(ROOT).as_posix()} 뒤에 가져오기(--import)"
            rects = atlas.get("rects")
            if not rects:
                report(meta, 1, "sheet-margin", f"'{atlas['file']}' 의 빈 여백을 자르지 않았다 → {fix}")
                continue
            w, h = _picture_size(meta.parent / atlas["file"])
            cw, ch = atlas["cell"]
            for slot in sorted({int(v) for v in atlas["cells"].values()}):
                r = rects[slot] if slot < len(rects) else None
                if (not r or min(r) < 0 or r[2] < 1 or r[3] < 1 or r[0] + r[2] > w or r[1] + r[3] > h or r[4] + r[2] > cw or r[5] + r[3] > ch):
                    report(meta, 1, "sheet-margin", f"'{atlas['file']}' {slot}번 칸의 자리가 그림이나 칸을 벗어난다 → 시트를 다시 만들고 {fix}")
                    break


def lint_texture_size():
    import fnmatch
    pats = _export_excludes()
    for f in sorted((ROOT / "art").rglob("*")):
        rel = f.relative_to(ROOT).as_posix()
        if (f.suffix.lower() not in (".png", ".jpg", ".jpeg", ".webp") or "/raw/" in rel or rel.startswith("art/build/")
                or any(fnmatch.fnmatchcase(rel, p) for p in pats) or not f.with_name(f.name + ".import").exists()):
            continue
        w, h = _picture_size(f)
        if max(w, h) > TEXTURE_MAX:
            report(f, 1, "texture-size", f"{w}×{h} — 한 변이 {TEXTURE_MAX} 를 넘으면 옛 폰에서 그림이 안 뜬다 → 시트는 칸을 가로로 더 놓고(columns), 한 장 그림은 줄인다")


def lint_fog_add():
    """더하는 빛에 엔진의 안개를 켜면 빛이 0 인 곳까지 안개 빛이 더해져 먼 곳에 판 모양이 드러난다 (2026-12-24 전쟁터의 연기 · 빛 웅덩이)."""
    for f in sorted(GAME.rglob("*.gdshader")):
        text = f.read_text(encoding="utf-8")
        mode = re.search(r"render_mode([^;]*);", text)
        if "shader_type spatial" in text and mode and re.search(r"blend_(add|premul_alpha)", mode[1]) and "fog_disabled" not in mode[1]:
            report(f, text[:mode.start()].count("\n") + 1, "fog-add", "빛을 더하는 3D 셰이더인데 fog_disabled 가 없다 → 멀리서 판 모양이 안개 색으로 드러난다 (멀어지면 옅어지는 것은 셰이더가 스스로)")


def lint_shader_scope():
    """UV · COLOR 같은 값은 vertex() · fragment() · light() 안에서만 보인다. 도우미 함수에서 쓰면 셰이더가 통째로 깨져 하얀 네모가 되는데, 창 없는 시험은 셰이더를 컴파일하지 않아 모두 통과한다 (2026-12-24 수레 자국 · 떨어지는 돌)."""
    inner = re.compile(r"\b(UV2?|COLOR|VERTEX|NORMAL|FRAGCOORD|SCREEN_UV|MODEL_MATRIX|VIEW_MATRIX|PROJECTION_MATRIX|INV_VIEW_MATRIX|INSTANCE_CUSTOM|ALBEDO|ALPHA|POSITION)\b")
    head = re.compile(r"^(?:float|int|bool|void|[iub]?vec[234]|mat[234])\s+(\w+)\s*\(([^)]*)\)\s*\{", re.M)
    for f in sorted([*GAME.rglob("*.gdshader"), *GAME.rglob("*.gdshaderinc")]):
        text = re.sub(r"//[^\n]*|/\*.*?\*/", lambda m: re.sub(r"[^\n]", " ", m.group()), f.read_text(encoding="utf-8"), flags=re.S)
        for m in head.finditer(text):
            if m[1] in ("vertex", "fragment", "light", "start", "process", "sky", "fog"):
                continue
            depth, end = 1, m.end()
            while depth and end < len(text):
                depth += {"{": 1, "}": -1}.get(text[end], 0)
                end += 1
            hit = inner.search(text, m.end(), end)
            if hit and not re.search(rf"\b{hit[1]}\b", m[2]):
                report(f, text[:hit.start()].count("\n") + 1, "shader-scope", f"도우미 함수 {m[1]}() 안에서 {hit[1]} 를 쓴다 → 셰이더가 컴파일되지 않아 하얗게 나온다. 인자로 넘긴다")


def lint_shader_texture_arg():
    """TEXTURE 를 도우미 함수에 넘기면 창 없이 켠 게임(시험 · 새는 것 찾기)이 셰이더마다 엔진 오류를 적어, 진짜 오류가 그 사이에 묻힌다 (2026-12-26 소환 초상). 읽은 색을 넘긴다."""
    call = re.compile(r"\b(?!texture|if\b|while\b)(\w+)\s*\(\s*(?:SCREEN_)?TEXTURE\s*[,)]")
    for f in sorted([*GAME.rglob("*.gdshader"), *GAME.rglob("*.gdshaderinc")]):
        for n, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            if hit := call.search(raw.split("//", 1)[0]):
                report(f, n, "shader-texture-arg", f"{hit[1]}(TEXTURE, …) — 그림을 함수에 넘기지 않는다. fragment() 에서 texture(TEXTURE, …) 로 읽어 색을 넘긴다")


## 호환 렌더러(OpenGL — Vulkan 이 없는 옛 폰)는 그림 · 색 유니폼을 선형으로 바꿔 주지 않는다 → 색을 섞는 3D 셰이더는 core/screen_color.gdshaderinc 로 맞춘다
def lint_compat_color():
    strip = lambda t: re.sub(r"(?<!res:)//[^\n]*|/\*.*?\*/", lambda m: re.sub(r"[^\n]", " ", m.group()), t, flags=re.S)
    parts = {}
    def pieces(f):
        if f not in parts and f.exists():
            parts[f] = strip(f.read_text(encoding="utf-8"))
        text = parts.get(f, "")
        out = [f]
        for inc in re.findall(r'#include "res://([^"]+)"', text):
            if inc != "core/screen_color.gdshaderinc":
                out += pieces(ROOT / inc)
        return out
    for f in sorted((ROOT / "game").rglob("*.gdshader")):
        all_of = pieces(f)
        if "shader_type spatial" not in parts[f]:
            continue
        whole = "\n".join(parts[x] for x in all_of)
        if "core/screen_color.gdshaderinc" not in whole:
            report(f, 1, "compat-color", '3D 셰이더에 #include "res://core/screen_color.gdshaderinc" 이 없다 → 옛 폰에서 색이 틀어진다')
        for out in ("ALBEDO", "EMISSION"):
            if re.search(r"(?<!\w)" + out + r"\b[^;=\n]*=(?!=)", whole) and f"{out} = TO_SCREEN({out});" not in whole:
                report(f, 1, "compat-color", f"fragment 끝에 {out} = TO_SCREEN({out}); 이 없다 (core/screen_color.gdshaderinc)")
        for name in re.findall(r"uniform sampler2D (\w+)[^;]*source_color", whole):
            for x in all_of:
                for m in re.finditer(r"(LINEAR4\(\s*)?\btexture(?:Grad|Lod)?\s*\(\s*" + name + r"\s*,", parts[x]):
                    if not m.group(1):
                        report(x, parts[x][:m.start()].count("\n") + 1, "compat-color", f"읽은 색을 LINEAR4( … ) 로 감싼다: {name} (core/screen_color.gdshaderinc)")


## Sprite3D 의 OPAQUE_PREPASS 는 Mobile 렌더러에서 깊이를 쓰지 않는다 → 앞에 선 그림을 뒤의 나무 · 용사가 덮는다 (몬스터 2026-12-17, 특별 타워 2026-12-23)
# 글자 그대로 시작하는 짧은 식을 하나씩 찾는다 (한 식으로 묶으면 글자마다 모두 맞춰 보느라 열 배 느리다)
SECRETS = [re.compile(p) for p in [
    rb"AKIA[0-9A-Z]{16}", rb"AIza[0-9A-Za-z_-]{35}", rb"GOCSPX-[0-9A-Za-z_-]{20,}", rb"gh[pousr]_[0-9A-Za-z]{36}", rb"github_pat_[0-9A-Za-z_]{40,}",
    rb"sk-[A-Za-z0-9_-]{32,}", rb"sk_[0-9a-f]{40,}", rb"xox[baprs]-[0-9A-Za-z-]{20,}", rb"/api/webhooks/[0-9]{10,}/[A-Za-z0-9_-]{20,}",
    rb"-----BEGIN [A-Z ]*PRIVATE KEY-----", rb"(?<=[A-Za-z0-9]{23})\.[A-Za-z0-9_-]{6}\.[A-Za-z0-9_-]{27,}"]]
SECRET_FILES = re.compile(r"(^|/)(\.env(\.(?!example$)[^/]*)?|id_(rsa|ed25519)|[^/]*\.(pem|p8|p12|jks|keystore))$")


def lint_secrets():
    """열쇠 · 비밀번호 · 웹훅 주소는 git 에 올리지 않는다 (한 번 올라가면 지워도 기록에 남는다). 값은 보이지 않는다"""
    try:
        listed = subprocess.run(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=ROOT, capture_output=True, check=True).stdout
    except (OSError, subprocess.CalledProcessError):
        return
    for name in filter(None, listed.decode("utf-8", "replace").split("\0")):
        path = ROOT / name
        if SECRET_FILES.search(name):
            report(path, 1, "secret", "열쇠 파일이다 → .gitignore 에 넣고 저장소 밖(~/.5min)에 둔다")
        if path.suffix.lower() in {".png", ".jpg", ".ogg", ".wav", ".mp3", ".ttf", ".otf", ".woff2", ".webp", ".glb", ".import", ".uid", ".pdf"} or not path.is_file():
            continue
        with path.open("rb") as f:
            text = f.read(8192)
            if b"\0" in text:
                continue
            text += f.read()
        for found in (hit for secret in SECRETS for hit in secret.finditer(text)):
            report(path, text.count(b"\n", 0, found.start()) + 1, "secret", "열쇠나 비밀번호로 보이는 값이 있다 → 저장소 밖에 두고, 이미 올렸으면 새로 발급한다")


def lint_depth_prepass():
    for f in sorted((ROOT / "game").rglob("*.gd")):
        for n, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            if re.search(r"ALPHA_CUT_OPAQUE_PREPASS|TRANSPARENCY_ALPHA_DEPTH_PRE_PASS", line.split("#")[0]):
                report(f, n, "depth-prepass", "Mobile 렌더러에서 깊이를 쓰지 않는다 → ALPHA_CUT_DISCARD, 또는 depth_draw_always 셰이더 (tower_part.gdshader)")


def main():
    lint_sources()
    lint_depth_prepass()
    lint_sfx()
    lint_music()
    lint_story_art()
    lint_i18n()
    lint_portrait()
    lint_world()
    lint_test_suites()
    lint_texts()
    lint_ui_kits()
    lint_weapon_art()
    lint_anim_events()
    lint_hero_rigs()
    lint_csv_imports()
    lint_map_splats()
    lint_signals()
    lint_state_changes()
    lint_balance_keys()
    lint_server_boundary()
    lint_file_size()
    lint_battle_vram()
    lint_screen_lossy()
    lint_screen_vram()
    lint_export_excludes()
    lint_export_frames()
    lint_shader_float_eq()
    lint_string_newline()
    lint_skill_art()
    lint_boot_light()
    lint_lobby_light()
    lint_battle_light()
    lint_background()
    lint_unused_art()
    lint_texture_size()
    lint_sheet_margin()
    lint_fog_add()
    lint_shader_scope()
    lint_shader_texture_arg()
    lint_compat_color()
    lint_secrets()
    for e in errors:
        print("✗ " + e)
    print(f"\n린트: 위반 {len(errors)}건" if errors else "린트 통과")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
