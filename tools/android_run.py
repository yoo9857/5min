"""안드로이드 폰에 게임을 설치 · 실행하거나, Google Play 에 올릴 파일을 만든다.

    python tools/android_run.py --godot <godot>            # 출시와 같은 빌드를 연결된 폰에 (느린지 볼 때는 이것으로)
    python tools/android_run.py --godot <godot> --debug    # PerfLab 이 붙는 디버그 빌드 (스크립트가 훨씬 느리다)
    python tools/android_run.py --godot <godot> --store    # 업로드 키로 서명한 build/android/5min.aab (Play Console 에 올린다)

- 폰에 까는 것은 출시 빌드라도 디버그 키로 서명한다: 이미 깔린 앱 위에 덮어 깔려 저장이 남고, Google 로그인도 된다 (그 키의 SHA-1 이 등록돼 있다).
- 업로드 키는 저장소 밖 ~/.5min/play_upload.json · play_upload.keystore. 비밀번호는 환경 변수로만 넘기고 프리셋 · 기록에 남기지 않는다 (docs/PLAYSTORE.md 2장).
- 버전 번호(version/code)는 커밋 수라 올릴 때마다 커진다. 같은 번호는 두 번 올릴 수 없다: 고친 것을 커밋한 뒤 다시 만든다. 프리셋은 만드는 동안만 바꾸고 되돌린다.
"""
import argparse
import json
import os
import re
import subprocess
import sys
import time
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PRESETS = ROOT / "export_presets.cfg"
OUT = ROOT / "build/android"
KEYS = Path.home() / ".5min"
SDK = Path(os.environ.get("ANDROID_HOME") or Path(os.environ.get("LOCALAPPDATA", Path.home())) / "Android/Sdk")
APP = "kr.signpost.fivemin"
ACTIVITY = "com.godot.game.GodotAppLauncher"


def signer(store: bool) -> dict[str, str]:
    """Godot 이 읽는 서명 키의 환경 변수"""
    if store:
        note = KEYS / "play_upload.json"
        if not note.exists():
            sys.exit(f"업로드 키가 없다: {note} (docs/PLAYSTORE.md 2장)")
        key = json.loads(note.read_text(encoding="utf-8"))
        path, user, password = KEYS / key["keystore"], key["user"], key["password"]
    else:
        path, user, password = Path(os.environ["APPDATA"]) / "Godot/keystores/debug.keystore", "androiddebugkey", "android"
    return {"GODOT_ANDROID_KEYSTORE_RELEASE_PATH": path.as_posix(), "GODOT_ANDROID_KEYSTORE_RELEASE_USER": user, "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD": password}


def export(godot: str, preset: str, out: Path, debug: bool, env: dict[str, str], tags: str) -> int:
    code = int(subprocess.run(["git", "rev-list", "--count", "HEAD"], cwd=ROOT, capture_output=True, text=True, check=True).stdout)
    OUT.mkdir(parents=True, exist_ok=True)
    out.unlink(missing_ok=True)
    was = PRESETS.read_bytes()
    text = re.sub(r"(?m)^version/code=\d+", f"version/code={code}", was.decode("utf-8"))
    head, name, tail = text.partition(f'name="{preset}"')
    text = head + name + re.sub(r'(?m)^custom_features=".*"', f'custom_features="{tags}"', tail, count=1)
    log = OUT / "export.log"
    try:
        PRESETS.write_bytes(text.encode("utf-8"))
        with log.open("wb") as said:
            work = subprocess.Popen([godot, "--headless", "--path", ".", "--export-debug" if debug else "--export-release", preset, str(out)], cwd=ROOT, env={**os.environ, **env}, stdout=said, stderr=said, stdin=subprocess.DEVNULL)
            while work.poll() is None and not finished(log):
                time.sleep(1.0)
            # 다 만든 뒤에도 Gradle 의 도우미(java)가 남아 Godot 의 창이 닫히지 않는다 → 끝났다는 줄이 보이면 닫는다
            time.sleep(2.0)
            work.terminate()
            work.wait()
    finally:
        PRESETS.write_bytes(was)
    if not out.exists():
        lines = [line for line in log.read_text(encoding="utf-8", errors="replace").splitlines() if re.search(r"ERROR|error:|FAILED|What went wrong", line)]
        sys.exit("만들지 못했다 → build/android/export.log\n" + "\n".join(lines[:12]))
    return code


def finished(log: Path) -> bool:
    said = re.sub(r"\x1b\[[0-9;]*m", "", log.read_text(encoding="utf-8", errors="replace"))
    return re.search(r"\[ DONE \] export", said) is not None


def weigh(bundle: Path) -> str:
    """Play 가 정한 상한: 기본 모듈 200MB, 설치 때 받는 묶음 1GB (압축한 크기)"""
    parts: dict[str, int] = {}
    with zipfile.ZipFile(bundle) as packed:
        for one in packed.infolist():
            parts[one.filename.split("/")[0]] = parts.get(one.filename.split("/")[0], 0) + one.compress_size
    return " · ".join(f"{name} {size / 1e6:.0f}MB" for name, size in sorted(parts.items(), key=lambda row: -row[1]) if size > 1e6)


def fingerprint(command: list[str], env: dict[str, str]) -> str:
    said = subprocess.run(command, capture_output=True, env={**os.environ, **env}).stdout.decode("utf-8", "replace")
    found = re.search(r"SHA1: ([0-9A-F:]{59})", said)
    return found[1] if found else ""


def store(godot: str) -> None:
    key = signer(True)
    out = OUT / "5min.aab"
    code = export(godot, "Android (Play 출시)", out, False, key, "server")
    tool = str(Path(os.environ["JAVA_HOME"]) / "bin/keytool")
    signed = fingerprint([tool, "-printcert", "-jarfile", str(out)], {})
    ours = fingerprint([tool, "-list", "-v", "-keystore", key["GODOT_ANDROID_KEYSTORE_RELEASE_PATH"], "-alias", key["GODOT_ANDROID_KEYSTORE_RELEASE_USER"], "-storepass:env", "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD"], key)
    if signed == "" or signed != ours:
        sys.exit(f"업로드 키로 서명되지 않았다 (파일 {signed or '서명 없음'})")
    print(f"올릴 파일: {out} ({out.stat().st_size / 1e6:.0f}MB: {weigh(out)}) · 버전 번호 {code} · 업로드 키로 서명됨")


def phone(godot: str, debug: bool, tags: str) -> None:
    adb = str(SDK / "platform-tools/adb")
    listed = subprocess.run([adb, "devices"], capture_output=True, text=True).stdout.splitlines()[1:]
    ready = [line.split()[0] for line in listed if line.strip().endswith("device")]
    if not ready:
        sys.exit("연결된 폰이 없다 → 케이블 · 잠금 해제 · USB 디버깅 허용")
    out = OUT / "5min.apk"
    code = export(godot, "Android", out, debug, signer(False), tags)
    print(f"{out} ({out.stat().st_size / 1e6:.0f}MB) · 버전 번호 {code}")
    done = subprocess.run([adb, "-s", ready[0], "install", "-r", str(out)], capture_output=True, text=True)
    if "Success" not in done.stdout:
        sys.exit("깔지 못했다 (저장이 지워지므로 스스로 지우고 다시 깔지 않는다): " + (done.stdout + done.stderr).strip()[-400:])
    subprocess.run([adb, "-s", ready[0], "shell", "am", "start", "-n", f"{APP}/{ACTIVITY}"], capture_output=True)
    print("폰에 깔고 켰다")


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument("--godot", default="godot")
    ask.add_argument("--store", action="store_true")
    ask.add_argument("--debug", action="store_true")
    ask.add_argument("--spikes", action="store_true", help="출시 빌드에 끊김 기록기만 붙인다")
    want = ask.parse_args()
    if want.store:
        store(want.godot)
    else:
        phone(want.godot, want.debug, "server,spikes" if want.spikes else "server")


if __name__ == "__main__":
    main()
