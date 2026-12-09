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
                "LevelSystem", "UpgradeSystem", "Visuals", "PlayerInput", "res://game"]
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
        for n, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            code = code_part(raw)
            stripped = code.strip()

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


def main():
    lint_sources()
    lint_signals()
    lint_state_changes()
    lint_balance_keys()
    for e in errors:
        print("✗ " + e)
    print(f"\n린트: 위반 {len(errors)}건" if errors else "린트 통과")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
