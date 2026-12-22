"""USB 로 연결한 안드로이드 폰에서 게임 성능 재기 (docs/PERFORMANCE.md §2 · §6).

  python tools/verify/android_perf.py frames [초] [--battle]   # 화면에 실제로 나온 프레임 간격 · GPU 바쁨 · 스레드별 CPU · 온도 (게임은 건드리지 않음)
  python tools/verify/android_perf.py lab [기다릴 초]           # PerfLab: 디버그 빌드를 다시 켜 전투에 들어가 부분별 GPU ms 를 받아 온다 (약 5분, 폰을 만지지 말 것)
  python tools/verify/android_perf.py lab 15 --variants <폴더>  # 폴더의 .gdshader 들을 바닥 셰이더 자리에 번갈아 끼워 같은 판에서 비교 (APK 다시 만들 필요 없음)

frames  : SurfaceFlinger 가 기록한 게임 화면(SurfaceView BLAST 층)의 표시 시각을 모아 간격을 낸다 → fps · p50/p95/p99 · 20/34/50ms 넘는 수.
          kgsl gpu_busy_percentage(퀄컴) · top -H 의 스레드 CPU · 배터리 온도. --battle 이면 먼저 앱을 켜고 '출전'을 누른다.
lab     : user://perf_lab.txt 에 기다릴 초를 써 두고(run-as, 디버그 빌드만) 앱을 다시 켠 뒤 '출전'을 누른다 → PerfLab 이 한 판만 돌고
          파일을 지운다. 결과 줄은 logcat 의 [PerfLab] 줄, 마지막 'done {json}' 을 evidence/android_perf_<시각>/lab.json 으로 남긴다.
'출전' 단추는 화면 비율 자리(SORTIE)를 누른다 — 로비 배치가 바뀌면 이 값을 고친다.
"""
import json, os, re, statistics, subprocess, sys, time
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PKG = "kr.signpost.fivemin"
ACTIVITY = PKG + "/com.godot.game.GodotAppLauncher"
SORTIE = (0.5, 0.866)
ADB = os.environ.get("ADB") or str(Path(os.environ.get("LOCALAPPDATA", "")) / "Android" / "Sdk" / "platform-tools" / "adb.exe")
sys.stdout.reconfigure(encoding="utf-8", errors="replace")


def sh(cmd: str) -> str:
    return subprocess.run([ADB, "shell", cmd], capture_output=True, text=True, encoding="utf-8", errors="replace").stdout


def screen() -> tuple[int, int]:
    m = re.findall(r"(\d+)x(\d+)", sh("wm size"))
    w, h = m[-1]
    return int(w), int(h)


def tap_sortie() -> None:
    w, h = screen()
    sh(f"input tap {int(w * SORTIE[0])} {int(h * SORTIE[1])}")


def launch(restart: bool) -> None:
    if restart:
        sh(f"am force-stop {PKG}")
    sh(f"am start -n {ACTIVITY}")


def godot_log() -> str:
    return subprocess.run([ADB, "logcat", "-d", "-s", "godot:*"], capture_output=True, text=True, encoding="utf-8", errors="replace").stdout


def enter_battle(out: Path, restart: bool = True) -> None:
    """앱을 켜고 '출전'을 눌러, 게임 기록에 '[Battle] 전투 시작' 이 찍힐 때까지 기다린다. 안 찍히면 그때 화면을 남기고 멈춘다
    (2026-12-17: 새 날 첫 실행의 출석 창이 '출전' 을 막았는데, 로비를 재고도 전투 측정처럼 60fps 를 냈다)."""
    subprocess.run([ADB, "logcat", "-c"])
    launch(restart)
    time.sleep(14)
    tap_sortie()
    deadline = time.time() + 25
    while time.time() < deadline:
        if "[Battle] 전투 시작" in godot_log():
            time.sleep(8)
            return
        time.sleep(2)
    shot = out / "not_in_battle.png"
    shot.write_bytes(subprocess.run([ADB, "exec-out", "screencap", "-p"], capture_output=True).stdout)
    raise SystemExit(f"전투에 못 들어감 — 앞에 창(출석 · 공지 · 로그인)이 떠 있나? 화면: {shot}")


def layer() -> str:
    for line in sh("dumpsys SurfaceFlinger --list").splitlines():
        if PKG in line and "SurfaceView" in line and "(BLAST)" in line and not line.startswith("Background"):
            return line.strip()
    raise SystemExit("게임 화면 층을 못 찾음 (게임이 앞에 떠 있나?)")


def frames(secs: float) -> dict:
    name = layer()
    pid = sh(f"pidof {PKG}").strip()
    presents: set[int] = set()
    gpu: list[int] = []
    temps: list[float] = []
    period = None
    top = ""
    end = time.time() + secs
    while time.time() < end:
        out = sh(f"dumpsys SurfaceFlinger --latency '{name}'").splitlines()
        if out and out[0].strip().isdigit():
            period = int(out[0].strip())
        for line in out[1:]:
            parts = line.split()
            if len(parts) == 3 and 0 < int(parts[1]) < (1 << 62):
                presents.add(int(parts[1]))
        g = sh("cat /sys/class/kgsl/kgsl-3d0/gpu_busy_percentage").replace("%", "").strip()
        if g.isdigit():
            gpu.append(int(g))
        if not top and time.time() > end - secs / 2:
            top = sh(f"top -H -b -n 1 -d 1 -p {pid}")
        m = re.search(r"temperature: (\d+)", sh("dumpsys battery"))
        if m:
            temps.append(int(m.group(1)) / 10)
        time.sleep(0.4)
    ts = sorted(presents)
    gaps = sorted(x for x in ((b - a) / 1e6 for a, b in zip(ts, ts[1:])) if x < 1000)
    res: dict = {"refresh_ms": round(period / 1e6, 2) if period else None, "frames": len(ts)}
    if gaps:
        res.update({"fps": round(len(gaps) / ((ts[-1] - ts[0]) / 1e9), 1), "p50_ms": round(gaps[len(gaps) // 2], 1),
                    "p95_ms": round(gaps[int(len(gaps) * 0.95)], 1), "p99_ms": round(gaps[int(len(gaps) * 0.99)], 1), "max_ms": round(gaps[-1], 1),
                    "over_20ms": sum(x > 20 for x in gaps), "over_34ms": sum(x > 34 for x in gaps), "over_50ms": sum(x > 50 for x in gaps)})
    if gpu:
        res["gpu_busy_avg"] = round(statistics.mean(gpu), 1)
    if temps:
        res["battery_c"] = [temps[0], temps[-1]]
    lines = [l for l in top.splitlines() if l.strip()]
    head = next((i for i, l in enumerate(lines) if "TID" in l), None)
    if head is not None:
        res["threads"] = [re.sub(r"\s+", " ", l.strip()) for l in lines[head + 1:head + 4]]
    return res


def push_variants(folder: str | None) -> None:
    sh(f"run-as {PKG} rm -rf files/perf_lab")
    if not folder:
        return
    sh(f"run-as {PKG} mkdir -p files/perf_lab")
    for f in sorted(Path(folder).glob("*.gdshader")):
        with open(f, "rb") as data:
            subprocess.run([ADB, "exec-in", "run-as", PKG, "sh", "-c", f"cat > files/perf_lab/{f.name}"], stdin=data, check=True)
        print("넣음:", f.name, flush=True)


def lab(wait: float, variants: str | None, out: Path) -> dict:
    sh(f"am force-stop {PKG}")
    push_variants(variants)
    sh(f"run-as {PKG} sh -c 'echo {wait} > files/perf_lab.txt'")
    enter_battle(out, restart=False)
    deadline = time.time() + 900
    rows: list[str] = []
    while time.time() < deadline:
        log = subprocess.run([ADB, "logcat", "-d", "-s", "godot:*"], capture_output=True, text=True, encoding="utf-8", errors="replace").stdout
        lines = [l.split("[PerfLab]", 1)[1].strip() for l in log.splitlines() if "[PerfLab]" in l]
        for l in lines[len(rows):]:
            if not l.startswith("done"):
                print(l, flush=True)
        rows = lines
        done = next((l for l in lines if l.startswith("done ")), None)
        if done:
            push_variants(None)
            return parse_rows(lines)
        if not sh(f"pidof {PKG}").strip():
            raise SystemExit("게임이 꺼졌다")
        time.sleep(8)
    raise SystemExit("PerfLab 이 시간 안에 끝나지 않음")


def parse_rows(lines: list[str]) -> dict:
    """[PerfLab] 줄들에서 결과를 다시 짓는다 (logcat 은 긴 줄을 잘라서 마지막 'done {json}' 을 믿을 수 없다)."""
    res: dict = {"rows": []}
    start = next((l for l in lines if l.startswith("start ")), None)
    if start:
        try:
            res.update(json.loads(start[6:]))
        except json.JSONDecodeError:
            pass
    for l in lines:
        m = re.match(r"(-?[\d.]+) ms\s+(-?[\d.]+)%\s+x(\d+)\s+(.*?)\s+\(on ([\d.]+)\)$", l)
        if m:
            res["rows"].append({"key": m.group(4), "count": int(m.group(3)), "saved_ms": float(m.group(1)),
                                "share": float(m.group(2)), "on_ms": float(m.group(5))})
    res["rows"].sort(key=lambda r: -r["saved_ms"])
    return res


def main() -> None:
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    variants = sys.argv[sys.argv.index("--variants") + 1] if "--variants" in sys.argv else None
    args = [a for a in sys.argv[1:] if not a.startswith("--") and a != variants]
    mode = args[0] if args else "frames"
    out = ROOT / "evidence" / ("android_perf_" + datetime.now().strftime("%Y-%m-%d_%H%M%S"))
    out.mkdir(parents=True, exist_ok=True)
    model = sh("getprop ro.product.model").strip()
    if mode == "lab":
        res = lab(float(args[1]) if len(args) > 1 else 20.0, variants, out)
        (out / "lab.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    else:
        if "--battle" in sys.argv:
            enter_battle(out)
        res = frames(float(args[1]) if len(args) > 1 else 20.0)
        res["model"] = model
        res["scene"] = "battle" if "--battle" in sys.argv else "as shown"
        (out / "frames.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
        print(json.dumps(res, ensure_ascii=False))
    print("→", out)


if __name__ == "__main__":
    main()
