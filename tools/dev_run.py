"""개발용 실행: 게임을 띄우고 파일을 고치면 바로 반영한다 (창을 다시 켜지 않음).

  python tools/dev_run.py                 # 게임 실행 + 감시. 게임 창을 닫으면 같이 끝난다.
  python tools/dev_run.py --godot <경로>   # Godot 실행 파일 지정 (기본: GODOT 환경변수 → 아는 설치 위치 → PATH 의 godot)

바뀐 파일에 따라:
  data/source/*.csv          → 데이터 빌드 후 게임이 데이터를 다시 읽고 화면 다시 들어감
  data/config/maps/*.json    → 바닥 스플랫 굽기(tools/art/map_guide.py) + 가져오기
  그림·글꼴(png/jpg/ttf…)     → Godot 가져오기(--import) 후 화면 다시 들어감
  일반 스크립트·장면·설정     → 게임이 다시 컴파일하고 화면 다시 들어감
  새로 생긴 스크립트(.gd)      → 가져오기로 이름(class_name)을 등록한 뒤 게임 재시작 (떠 있는 게임은 새 이름을 모른다)
  핵심 스크립트(autoload)·project.godot → 게임 재시작 (항상 떠 있어서 안전하게 바꿔 끼울 수 없음)
게임 쪽은 core/dev_reload.gd (autoload DevReload). 알림은 .godot/dev_reload.json, 살아 있음 표시는 .godot/dev_alive.
"""
import argparse, json, os, re, shutil, subprocess, sys, time
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace", line_buffering=True)
ROOT = Path(__file__).resolve().parents[1]
FLAG = ROOT / ".godot/dev_reload.json"
ALIVE = ROOT / ".godot/dev_alive"
WATCH = ["core", "game", "scenes", "data/source", "data/config", "art"]
SKIP_DIRS = {"raw", "build", "__pycache__", ".godot"}
EXTS = {".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres", ".json", ".csv", ".png", ".jpg", ".jpeg", ".webp", ".ttf", ".otf", ".svg", ".wav", ".ogg"}
ART_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".ttf", ".otf", ".svg", ".wav", ".ogg"}
POLL_SEC = 0.5
SETTLE_SEC = 0.4
ALIVE_TIMEOUT = 6.0
START_GRACE = 25.0
RESTART_MARK = "restart"  # core/dev_reload.gd RESTART_MARK 와 같아야 한다
GODOT_GUESS = [Path.home() / "AppData/Local" / folder / "Godot_v4.7.2-stable_win64_console.exe" for folder in ("Programs/Godot", "Godot")]


def find_godot(arg):
    for c in [arg, os.environ.get("GODOT")] + [str(p) for p in GODOT_GUESS] + [shutil.which("godot")]:
        if c and Path(c).exists():
            return c
    sys.exit("Godot 실행 파일을 못 찾음: --godot 로 지정하거나 GODOT 환경변수를 설정")


def autoload_scripts():
    text = (ROOT / "project.godot").read_text(encoding="utf-8")
    return {"res://" + m for m in re.findall(r'^\w+="\*?res://([^"]+)"', text, re.M)}


def alive_mark() -> str:
    try:
        return ALIVE.read_text(encoding="utf-8").strip()
    except OSError:
        return ""


def snapshot():
    out = {}
    for top in WATCH:
        for p in (ROOT / top).rglob("*"):
            if p.is_file() and p.suffix.lower() in EXTS and not (SKIP_DIRS & set(p.relative_to(ROOT).parts)):
                out[p] = p.stat().st_mtime
    out[ROOT / "project.godot"] = (ROOT / "project.godot").stat().st_mtime
    return out


def res_path(p: Path) -> str:
    return "res://" + p.relative_to(ROOT).as_posix()


def run(cmd, label):
    t = time.time()
    r = subprocess.run(cmd, cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding="utf-8", errors="replace")
    tail = [l for l in (r.stdout + r.stderr).splitlines() if "ERROR" in l or "오류" in l][:5]
    print(f"  {label} {'ok' if r.returncode == 0 else 'FAIL'} ({time.time() - t:.1f}s)" + ("".join("\n    " + l for l in tail)))
    return r.returncode == 0


def handle(changed, godot, autoloads, new_scripts=()):
    paths = sorted(changed)
    print("변경: " + ", ".join(p.relative_to(ROOT).as_posix() for p in paths))
    res = [res_path(p) for p in paths]
    if any(p.suffix == ".csv" for p in paths):
        if not run([godot, "--headless", "--path", ".", "--script", "res://tools/build_data.gd"], "데이터 빌드"):
            print("  → 데이터 오류라 게임에 알리지 않음 (고치면 다시 반영)")
            return
        res += [res_path(p) for p in (ROOT / "data/generated").glob("*.json")]
    maps = [p for p in paths if p.parent == ROOT / "data/config/maps" and p.suffix == ".json"]
    if maps:
        run([sys.executable, "tools/art/map_guide.py"] + [p.stem for p in maps], "바닥 스플랫 굽기")
        res += [res_path(p) for p in (ROOT / "art/map").rglob("splat*")]
    if any(p.suffix.lower() in ART_EXTS for p in paths) or maps or new_scripts:
        run([godot, "--headless", "--path", ".", "--import"], "가져오기")
    # 새로 생긴 스크립트(class_name)는 떠 있는 게임이 이름을 모른다 → 가져오기로 등록한 뒤 게임을 다시 띄운다 (안 그러면 그 이름을 쓰는 화면이 빈 화면으로 뜬다)
    # 셰이더 공통 파일(.gdshaderinc)은 다시 읽어도 그것을 include 한 셰이더가 다시 컴파일되지 않는다 → 게임을 다시 띄운다
    restart = (any(r in autoloads for r in res) or any(p.name == "project.godot" for p in paths) or bool(new_scripts)
            or any(p.suffix == ".gdshaderinc" for p in paths))
    FLAG.write_text(json.dumps({"stamp": time.time(), "paths": sorted(set(res)), "restart": restart}, ensure_ascii=False), encoding="utf-8")
    print("  → 게임 " + ("재시작" if restart else "화면 다시 들어감"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot")
    ap.add_argument("--server", help="게임 서버 주소 (예 https://api.5defense.com) — 주면 서버 모드로 켠다 (구글 로그인 · 계정 잇기 시험)")
    a = ap.parse_args()
    godot = find_godot(a.godot)
    autoloads = autoload_scripts()
    FLAG.parent.mkdir(exist_ok=True)
    ALIVE.unlink(missing_ok=True)
    extra = [f"--server={a.server}"] if a.server else []
    subprocess.Popen([godot, "--path", ".", "--", "--dev-reload", *extra], cwd=ROOT, stdin=subprocess.DEVNULL)
    print("게임 실행 + 감시 중 (게임 창을 닫으면 끝)")
    started = time.time()
    seen = snapshot()
    while True:
        time.sleep(POLL_SEC)
        alive = ALIVE.stat().st_mtime if ALIVE.exists() else 0.0
        # 게임이 스스로 재시작하면(핵심 파일 변경 · 다시 컴파일 실패) 꺼지기 직전에 RESTART_MARK 를 남긴다 → 다시 뜰 때까지 처음처럼 기다린다
        wait = START_GRACE if alive_mark() == RESTART_MARK else ALIVE_TIMEOUT
        if time.time() - started > START_GRACE and time.time() - alive > wait:
            print("게임이 닫혀서 감시를 끝냄")
            return
        now = snapshot()
        changed = {p for p, m in now.items() if seen.get(p) != m}
        if not changed:
            continue
        time.sleep(SETTLE_SEC)
        now = snapshot()
        changed |= {p for p, m in now.items() if seen.get(p) != m}
        new_scripts = [p for p in changed if p.suffix == ".gd" and p not in seen]
        seen = now
        handle(changed, godot, autoloads, new_scripts)
        seen = snapshot()


if __name__ == "__main__":
    main()
