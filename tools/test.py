"""시험 한 번에: 고친 것과 이어진 영역만 골라 나란히 돌린다.

  python tools/test.py                    # 마지막으로 통과한 뒤 바뀐 것과 가까운 영역만 (평소)
  python tools/test.py all                # 전부 + 게임 서버 (커밋 · 출시 전, CI 는 늘 전부)
  python tools/test.py story gacha        # 고른 영역만
  python tools/test.py story.test_tales   # 시험 하나만
  python tools/test.py --plan             # 돌리지 않고 무엇을 왜 돌릴지만
  --verbose 통과한 확인도 적기 · --jobs N 나란히 돌릴 수 · --godot 경로

늘 먼저: 데이터가 CSV 와 맞는지 · lint · 전체 컴파일. 그 다음 영역(tests/suites/*.gd)을 저마다 다른 세이브 폴더에서 나란히 돌린다.
영역이 무엇에 기대는지는 코드에서 읽는다 (class_name · res:// 경로 · GameDB 의 표 · balance 와 texts 의 앞 이름). 손으로 적는 목록은 없다.
가까운 영역 = 시험이 바뀐 파일을 바로 쓰거나 이름이 같은 영역 (바로 쓰는 영역이 없으면 가장 적게 건너 쓰는 영역). 더 멀리 이어진 영역은 이름만 알려 주고 all 에서 돌린다.
autoload 나 어느 영역에도 이어지지 않은 파일이 바뀌면 전부 돌린다. 나란히 돌리다 실패한 영역은 혼자 한 번 더 돌려, 바쁜 PC 탓인지 진짜인지 가른다.
"""
import argparse, hashlib, json, os, re, shutil, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from functools import lru_cache
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dev_run import ROOT, find_godot  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8", errors="replace", line_buffering=True)
STATE = ROOT / ".godot/test_state.json"
SUITES = ROOT / "tests/suites"
ALONE = "timing"
NEAR = 1
# 영역은 실제 시간을 기다리지 않고 한 프레임 = 1/60초로 돌린다. 시간을 재는 ALONE 만 진짜 시간으로
FIXED = ["--fixed-fps", "60"]
# 배포 시험은 셸을 많이 띄워 느리고 배포 파일만 보므로 따로 나란히
DEPLOY_TEST = "deploy.test.ts"
COMMON = ["project.godot", "tests/suite.gd", "tests/suite_monster.gd", "tests/suite_rig.gd", "tests/test_runner.gd", "tests/error_watch.gd"]
PARTED = {"data/config/balance.json": r'\bbal\("(\w+)', "data/generated/texts.json": r'\bT\.(?:t|data)\("([a-z_]+)|"([a-z_]+)\.[a-z_%]'}
OUTSIDE = {
    "server": ["server/src", "server/test", "server/migrations", "server/admin", "server/package.json", "data/generated", "data/config/balance.json"],
    "deploy": ["server/deploy", "server/test/deploy.test.ts", "server/test/fake_host", "server/Dockerfile", "tools/server.sh"],
}
WORLD = ["core", "game", "scenes", "data", "art", "tests"]
SKIP = (".import", ".uid", ".md", ".csv")
LIMIT_SEC = 400


def rel(path):
    return path.relative_to(ROOT).as_posix()


@lru_cache(None)
def text(path):
    return (ROOT / path).read_text(encoding="utf-8")


@lru_cache(None)
def mark(path):
    """파일 하나의 지문. 글은 내용으로, 그림 · 소리는 크기와 시각으로 (수천 개를 읽지 않게)"""
    full = ROOT / path
    if full.suffix in (".gd", ".json", ".tscn", ".gdshader", ".gdshaderinc", ".godot", ".ts", ".sql"):
        return hashlib.sha1(full.read_bytes()).hexdigest()
    stat = full.stat()
    return f"{stat.st_size}-{stat.st_mtime_ns}"


@lru_cache(None)
def files_under(path):
    """res:// 뒤의 경로가 가리키는 파일들: 파일 하나, 폴더 전부, 또는 '앞이 같은 것'(art/skills/%s.png)"""
    full = ROOT / path
    if full.is_file():
        return (path,)
    base = full if full.is_dir() else full.parent
    if not path or not base.is_dir() or base == ROOT:
        return ()
    return tuple(p for f in base.rglob("*") if f.is_file() and not f.name.endswith(SKIP) and (p := rel(f)).startswith(path))


class Code:
    """코드가 서로 무엇을 쓰는지"""

    def __init__(self):
        scripts = [rel(p) for top in ("core", "game", "tests", "tools") for p in (ROOT / top).rglob("*.gd")]
        self.classes = {m[1]: f for f in scripts if (m := re.search(r"^class_name (\w+)", text(f), re.M))}
        self.autoloads = set(re.findall(r'^\w+="\*?res://([^"]+)"', text("project.godot"), re.M))
        self.tables = dict(re.findall(r'^\t(\w+) = _read_\w+\(GENERATED_DIR \+ "(\w+\.json)"', text("game/game_db.gd"), re.M))
        self.routes = dict(re.findall(r'const (\w+) := "res://([^"]+\.tscn)"', "".join(text(f) for f in scripts if f.endswith("routes.gd"))))

    @lru_cache(None)
    def direct(self, path):
        """이 파일이 바로 쓰는 (파일들, 'balance.json#boss' 같은 표의 부분들)"""
        body = text(path)
        if path.endswith(".gd"):
            body = re.sub(r"^\s*#.*$", "", body, flags=re.M)
        files, parts = set(), set()
        for word in set(re.findall(r"\b[A-Z]\w+", body)):
            if word in self.classes and not self.classes[word].endswith("routes.gd"):
                files.add(self.classes[word])
        files |= {self.routes[r] for r in re.findall(r"\bRoutes\.(\w+)", body) if r in self.routes}
        for found in re.findall(r"res://([^\"'\s)]*)", body):
            files |= set(files_under(found.split("%")[0].rstrip("/") if "%" not in found else found.split("%")[0]))
        files |= {f"data/generated/{self.tables[t]}" for t in re.findall(r"\bGameDB\.(\w+)", body) if t in self.tables}
        for table, pattern in PARTED.items():
            parts |= {f"{table}#{next(filter(None, m)) if isinstance(m, tuple) else m}" for m in re.findall(pattern, body)}
        return files - {path} - self.autoloads - set(PARTED), parts

    def reach(self, start):
        """시험 파일에서 거기까지의 걸음 수. 시험 파일끼리는 걸음으로 치지 않는다"""
        steps, queue = {start: 0}, [start]
        for path in queue:
            if not path.endswith((".gd", ".tscn", ".gdshader", ".gdshaderinc")):
                continue
            files, parts = self.direct(path)
            for part in parts:
                steps.setdefault(part, steps[path])
            for file in sorted(files):
                if file not in steps:
                    steps[file] = steps[path] + (not file.startswith("tests/"))
                    queue.append(file)
        return steps


@lru_cache(None)
def sections(table):
    """큰 표를 앞 이름으로 나눈 지문: balance 는 맨 위 열쇠, texts 는 첫 점 앞"""
    groups = {}
    for key, value in json.loads(text(table)).items():
        groups.setdefault(key.split(".")[0], []).append((key, value))
    return {k: hashlib.sha1(json.dumps(v, ensure_ascii=False, sort_keys=True).encode()).hexdigest() for k, v in groups.items()}


def fingerprints():
    """영역 → { 기대는 것: 지문 }, 그리고 영역 → { 기대는 것: 걸음 수 }"""
    code = Code()
    common = set(COMMON) | code.autoloads
    steps = {suite.stem: code.reach(rel(suite)) for suite in sorted(SUITES.glob("*.gd"))}
    reached = common | set(PARTED) | {f for area in steps.values() for f in area}
    loose = {f for top in WORLD for f in files_under(top)} - reached
    common |= {f for f in loose if not f.startswith(("tests/tmp_", "tests/server_e2e", "tests/compile_all", "tests/test_runner", "data/source/")) and "/raw/" not in f}
    for area in steps.values():
        area.update(dict.fromkeys(common, 0))
    for area, tops in OUTSIDE.items():
        steps[area] = {f: 0 for top in tops for f in files_under(top)}
    for f in [f for f in steps["server"] if f in steps["deploy"]]:
        del steps["server"][f]
    marks = {area: {k: sections(k.split("#")[0]).get(k.split("#")[1], "-") if "#" in k else mark(k) for k in found} for area, found in steps.items()}
    return marks, steps


def run(cmd, env=None, cwd=ROOT, limit=LIMIT_SEC):
    began = time.time()
    try:
        done = subprocess.run(cmd, cwd=cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=limit)
        code, out = done.returncode, done.stdout.decode("utf-8", "replace")
    except subprocess.TimeoutExpired as stuck:
        code, out = 124, (stuck.stdout or b"").decode("utf-8", "replace") + f"\n  FAIL  {limit}초가 지나 멈춤"
    return code, out, time.time() - began


def play(godot, area, picks, verbose, homes):
    """영역 하나를 제 세이브 폴더에서. 결과 줄이 없으면(중간에 꺼짐) 종료 코드가 0 이어도 실패다"""
    home = tempfile.mkdtemp(prefix=area + "_", dir=homes)
    env = dict(os.environ, APPDATA=home, XDG_DATA_HOME=home)
    if sys.platform == "darwin":  # 맥의 Godot 은 HOME 만 본다. 안 나누면 시험이 진짜 세이브 폴더에 쓴다 (device_perf.json → 게임이 가벼운 화면으로)
        env["HOME"] = home
    code, out, spent = run([godot, "--headless", *([] if area == ALONE else FIXED), "--path", str(ROOT), "res://tests/test_runner.tscn", "--", *picks, *(["--verbose"] if verbose else [])], env)
    result = re.search(r"결과: 통과 (\d+) / 실패 (\d+)", out)
    if not result:
        return False, 0, out[-3000:] or f"결과 없이 끝남 (종료 코드 {code})", spent
    lines = [l for l in out.splitlines() if "  FAIL  " in l or (verbose and ("  PASS  " in l or l.startswith("▶")))]
    return code == 0 and result[2] == "0", int(result[1]), "\n".join(lines), spent


@contextmanager
def turn():
    """한 번에 한 묶음만: 다른 창(다른 Claude 세션)이 돌리는 중이면 끝날 때까지 기다린다. 같이 돌리면 둘 다 느려지고 흔들린다.
    잠금은 운영체제가 쥐고 있어서 앞사람이 강제로 꺼져도 저절로 풀린다"""
    path = ROOT / ".godot/test_turn.lock"
    path.parent.mkdir(exist_ok=True)
    with open(path, "a+b") as file:
        told = False
        while True:
            try:
                file.seek(0)
                if os.name == "nt":
                    import msvcrt
                    msvcrt.locking(file.fileno(), msvcrt.LK_NBLCK, 1)
                else:
                    import fcntl
                    fcntl.flock(file, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except OSError:
                if not told:
                    print("다른 창에서 시험을 돌리는 중 → 끝나면 시작한다")
                    told = True
                time.sleep(1)
        yield


def gates(godot):
    """시험 전에 볼 것: 이름 → 명령"""
    return {
        "데이터": [godot, "--headless", "--path", str(ROOT), "--script", "res://tools/build_data.gd", "--", "--check"],
        "lint": [sys.executable, "tools/lint.py"],
        "컴파일": [godot, "--headless", "--path", str(ROOT), "res://tests/compile_all.tscn"],
    }


def load_state():
    try:
        return json.loads(STATE.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def save_state(state):
    STATE.parent.mkdir(exist_ok=True)
    temp = STATE.with_suffix(f".{os.getpid()}.tmp")
    temp.write_text(json.dumps(state, ensure_ascii=False), encoding="utf-8")
    temp.replace(STATE)


def namesake(area, path):
    """이름이 같은 것은 멀어도 가깝게 본다: gacha ↔ gacha_page.gd · hero_motion ↔ hero_rig.gd · shop ↔ texts.json#shop"""
    return area.split("_")[0] in re.split(r"[_.]", path.split("#")[-1].split("/")[-1])


def choose(names, marks, steps, state):
    """(돌릴 영역 → 까닭, 멀리 이어져 미룬 영역들)"""
    if names == ["all"]:
        return {area: "전부" for area in marks}, []
    if names:
        wanted = {n.split(".")[0] for n in names}
        if wanted - set(marks):
            sys.exit(f"없는 영역: {', '.join(sorted(wanted - set(marks)))}\n있는 영역: {', '.join(marks)}")
        return {area: "고름" for area in marks if area in wanted}, []
    near, far = {}, []
    for area, now in marks.items():
        old = state.get(area, {}).get("marks")
        if old is None:
            near[area] = "아직 통과한 기록 없음"
            continue
        changed = sorted(k for k in now.keys() | old.keys() if now.get(k) != old.get(k))
        close = [k for k in changed if steps[area].get(k, 0) <= max(NEAR, min(found.get(k, 99) for found in steps.values())) or namesake(area, k)]
        if close:
            near[area] = ", ".join(close[:3]) + (f" 외 {len(close) - 3}개" if len(close) > 3 else "")
        elif changed:
            far.append(area)
    return near, far


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("names", nargs="*")
    ap.add_argument("--godot")
    ap.add_argument("--jobs", type=int, default=max(1, min(6, (os.cpu_count() or 2) // 2)))
    ap.add_argument("--plan", action="store_true")
    ap.add_argument("--verbose", action="store_true")
    args = ap.parse_args()
    godot, began = find_godot(args.godot), time.time()
    (marks, steps), state = fingerprints(), load_state()
    chosen, far = choose(args.names, marks, steps, state)
    for area, why in chosen.items():
        print(f"· {area}: {why}")
    if far:
        print(f"  멀리 이어져 미룬 영역 (커밋 전에 all): {', '.join(far)}")
    if args.plan or not chosen:
        print(f"돌릴 영역 {len(chosen)} / {len(marks)}")
        return 0
    homes = tempfile.mkdtemp(prefix="5min_test_")
    failed, shaky, passes = [], [], 0

    def job(area):
        if area in OUTSIDE:
            tests = [f"test/{f.name}" for f in sorted((ROOT / "server/test").glob("*.test.ts")) if (f.name == DEPLOY_TEST) == (area == "deploy")]
            code, out, spent = run(["node", "--test", "--test-concurrency=4", *tests], cwd=ROOT / "server")
            count = re.search(r"# pass (\d+)", out)
            return area, code == 0, int(count[1]) if count else 0, "" if code == 0 else out[-3000:], spent
        picks = [n for n in args.names if n.startswith(area + ".")] or [area]
        return area, *play(godot, area, picks, args.verbose, homes)

    def gate(item):
        code, out, spent = run(item[1])
        return item[0], code == 0, out, spent

    def close(area, spent):
        if not any(n.startswith(area + ".") for n in args.names):
            state[area] = {"marks": marks[area], "sec": round(spent, 1)}

    try:
        with ThreadPoolExecutor(args.jobs) as pool:
            checks = [pool.submit(gate, item) for item in gates(godot).items()]
            slow_first = sorted((a for a in chosen if a != ALONE), key=lambda a: -state.get(a, {}).get("sec", 999))
            jobs = [pool.submit(job, area) for area in slow_first]
            for done in checks:
                name, ok, out, spent = done.result()
                print(f"{'✓' if ok else '✗'} {name} ({spent:.0f}초)")
                if not ok:
                    failed.append(name)
                    print("\n".join([l for l in out.splitlines() if re.match(r"✗|    \S|린트", l)][:30]) or out[-2000:])
            results = [done.result() for done in jobs]
        again = [r[0] for r in results if not r[1]]
        for area, ok, count, out, spent in results + [job(a) for a in ([ALONE] if ALONE in chosen else [])]:
            if ok:
                close(area, spent)
            passes += count
            print(f"{'✓' if ok else '…' if area in again else '✗'} {area}: 통과 {count} ({spent:.0f}초)" + (f"\n{out}" if out else ""))
            if not ok and area not in again:
                failed.append(area)
        for area in again:
            area, ok, count, out, spent = job(area)
            print(f"{'✓' if ok else '✗'} {area} 혼자 다시: 통과 {count} ({spent:.0f}초)" + (f"\n{out}" if out else ""))
            (shaky if ok else failed).append(area)
            if ok:
                close(area, spent)
    finally:
        shutil.rmtree(homes, ignore_errors=True)
        save_state(load_state() | {a: state[a] for a in chosen if a in state and a not in failed})
    if shaky:
        print(f"⚠ 나란히 돌릴 때만 실패 (시간에 기대는 시험인지 볼 것): {', '.join(shaky)}")
    print(f"\n{'실패: ' + ', '.join(failed) if failed else '모두 통과'} · 영역 {len(chosen)} / {len(marks)} · 확인 {passes}개 · {time.time() - began:.0f}초")
    return 1 if failed else 0


if __name__ == "__main__":
    if {"--plan", "-h", "--help"} & set(sys.argv):
        sys.exit(main())
    with turn():
        sys.exit(main())
