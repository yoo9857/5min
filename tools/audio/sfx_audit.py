"""효과음이 게임용으로 괜찮은지 숫자로 검사한다 (docs/SOUND.md). 파일마다 + 게임 안 크기(파일 음량 + sfx.json volume_db) 순서.

  python tools/audio/sfx_audit.py            # 표 + 문제 목록, 종료 코드 = 문제 수
  python tools/audio/sfx_audit.py --json out.json

파일 검사 (art/audio/sfx/<이름>.wav 와 후보 <이름>_N.wav):
  형식 44.1kHz 16비트 · 봉우리 -0.9dBFS 이하 · 꽉 찬 표본(잘림) 없음 · DC 치우침 없음
  시작: 가장 큰 소리의 -20dB 에 닿기까지 (타격 · 버튼은 15ms 안, 나머지 60ms) — 누른 순간 들려야 한다
  끝: 마지막 5ms 가 -45dB 아래 (딸깍 없이 끝남) · 끝의 정적 80ms 이하 (괜히 목소리 칸을 잡지 않게)
  폰 스피커: 400Hz 아래 · 9kHz 위를 깎은 소리의 음량 — 원래보다 15dB 넘게 작아지면 폰에서 거의 안 들린다
  후보끼리: 게임 안 크기 차이 2LU 이하 (번갈아 틀 때 들쭉날쭉하지 않게)
게임 안 크기 순서: 자주 나는 소리(타격 · 휘두름 · 작은 처치 · 화살)가 큰 사건(경고 · 보스 · 승리 · 패배 · 전설)보다 크면 문제.
"""
import argparse, json, re, sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
SPEC = ROOT / "data/config/sfx.json"
OUT = ROOT / "art/audio/sfx"
RATE = 44100
PEAK_DB = -0.9
CLIP = 0.999
DC_MAX = 0.005
ATTACK_DB = -20.0
ATTACK_FAST_MS = 15.0
ATTACK_MS = 60.0
TAIL_WINDOW_SEC = 0.005
TAIL_DB = -45.0
SILENT_DB = -50.0
TRAIL_MAX_MS = 80.0
PHONE_BAND = (400.0, 9000.0)
PHONE_LOSS_MAX = 15.0
VARIANT_SPREAD_MAX = 2.0
## 누른 순간 들려야 하는 소리 (시작 15ms)
FAST = re.compile(r"^(click|page_pick|pen_tick|seal_stamp|hit|crit|deny|hurt|atk_.*|kill.*|gacha_card|arrow_whoosh)$")
## 일부러 차오르는 소리 (출전 신호음: 마법진이 켜지며 화면이 넘어가는 1초 동안 커진다 · 공허 폭발: 검은 구가 0.6초 동안 빨아들인다) — 시작 늦음을 보지 않는다
SWELL = re.compile(r"^(sortie|skill_void_burst|skill_ink_brush|fell_void|war_fly)$")
## 자주 나는 소리 · 큰 사건 (크기 순서 검사)
FREQUENT = re.compile(r"^(hit|atk_.*|kill_slime|kill_goblin|kill_bat|kill|arrow_whoosh|click)$")
EVENTS = re.compile(r"^(warn|boss|win|lose|gacha_legend|kill_golem_boss)$")
EVENT_MARGIN_LU = 1.0


def lufs(x: np.ndarray) -> float:
    import pyloudnorm as pyln
    x = x if x.ndim == 2 else x[:, None]
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    pad = np.zeros((int(0.5 * RATE), 2))
    return float(pyln.Meter(RATE, block_size=0.1).integrated_loudness(np.vstack([x, pad])))


def band(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    from scipy.signal import butter, sosfilt
    sos = butter(4, [lo, hi], btype="bandpass", fs=RATE, output="sos")
    return sosfilt(sos, x, axis=0)


def db(v: float) -> float:
    return 20 * np.log10(max(v, 1e-12))


def check_file(path: Path, name: str, volume_db: float) -> dict:
    info = sf.info(str(path))
    x, rate = sf.read(str(path), always_2d=True)
    problems = []
    if rate != RATE or info.subtype != "PCM_16":
        problems.append(f"형식 {rate}Hz {info.subtype}")
    mono = np.abs(x).max(axis=1)
    peak = float(mono.max())
    if db(peak) > PEAK_DB + 0.05:
        problems.append(f"봉우리 {db(peak):.1f}dBFS")
    clipped = int((np.abs(x) >= CLIP).sum())
    if clipped:
        problems.append(f"잘린 표본 {clipped}")
    dc = float(np.abs(x.mean(axis=0)).max())
    if dc > DC_MAX:
        problems.append(f"DC 치우침 {dc:.3f}")
    reach = np.nonzero(mono >= peak * 10 ** (ATTACK_DB / 20))[0]
    attack_ms = reach[0] / RATE * 1000 if reach.size else 0.0
    limit = ATTACK_FAST_MS if FAST.match(name) else ATTACK_MS
    if attack_ms > limit and not SWELL.match(name):
        problems.append(f"시작이 늦음 {attack_ms:.0f}ms (> {limit:.0f})")
    tail = x[-int(TAIL_WINDOW_SEC * RATE):]
    tail_db = db(float(np.sqrt((tail ** 2).mean()))) - db(peak)
    if tail_db > TAIL_DB:
        problems.append(f"끝이 뚝 끊김 {tail_db:.0f}dB")
    loud = np.nonzero(mono > peak * 10 ** (SILENT_DB / 20))[0]
    trail_ms = (len(x) - 1 - loud[-1]) / RATE * 1000 if loud.size else 0.0
    if trail_ms > TRAIL_MAX_MS:
        problems.append(f"끝 정적 {trail_ms:.0f}ms")
    full = lufs(x)
    phone = lufs(band(x, *PHONE_BAND))
    if full - phone > PHONE_LOSS_MAX:
        problems.append(f"폰에서 {full - phone:.0f}dB 작아짐")
    return {"file": path.name, "sec": round(len(x) / RATE, 3), "ch": x.shape[1], "peak_db": round(db(peak), 1),
            "attack_ms": round(attack_ms, 1), "lufs": round(full, 1), "game_lu": round(full + volume_db, 1),
            "phone_loss": round(full - phone, 1), "problems": problems}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--json")
    a = ap.parse_args()
    sounds = json.loads(SPEC.read_text(encoding="utf-8"))["sounds"]
    report = {}
    count = 0
    for name, d in sounds.items():
        files = sorted(OUT.glob(f"{name}.wav")) + sorted(p for p in OUT.glob(f"{name}_*.wav") if re.fullmatch(rf"{re.escape(name)}_\d+", p.stem))
        if not files:
            report[name] = {"files": [], "problems": ["파일 없음"]}
            count += 1
            continue
        rows = [check_file(p, name, float(d.get("volume_db", 0.0))) for p in files]
        problems = [f"{r['file']}: {p}" for r in rows for p in r["problems"]]
        spread = max(r["game_lu"] for r in rows) - min(r["game_lu"] for r in rows)
        if spread > VARIANT_SPREAD_MAX:
            problems.append(f"후보끼리 크기 차이 {spread:.1f}LU")
        report[name] = {"files": rows, "game_lu": round(float(np.mean([r["game_lu"] for r in rows])), 1), "problems": problems}
        count += len(problems)
    loudest_frequent = max((r["game_lu"], n) for n, r in report.items() if FREQUENT.match(n) and "game_lu" in r)
    quietest_event = min((r["game_lu"], n) for n, r in report.items() if EVENTS.match(n) and "game_lu" in r)
    order_problem = loudest_frequent[0] > quietest_event[0] - EVENT_MARGIN_LU
    print(f"{'소리':16s} {'게임 크기':>8s} {'길이':>6s} {'시작':>6s} {'폰 손실':>7s}  문제")
    for name, r in sorted(report.items(), key=lambda kv: -kv[1].get("game_lu", -99)):
        f0 = r["files"][0] if r["files"] else {}
        print(f"{name:16s} {r.get('game_lu', 0):8.1f} {f0.get('sec', 0):6.2f} {f0.get('attack_ms', 0):5.0f}ms {f0.get('phone_loss', 0):6.1f}dB  "
              + ("; ".join(r["problems"]) if r["problems"] else "ok"))
    if order_problem:
        count += 1
        print(f"\n!! 크기 순서: 자주 나는 '{loudest_frequent[1]}' ({loudest_frequent[0]}) 가 큰 사건 '{quietest_event[1]}' ({quietest_event[0]}) 보다 크다")
    print(f"\n문제 {count}건")
    if a.json:
        Path(a.json).write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
    sys.exit(min(count, 100))


if __name__ == "__main__":
    main()
