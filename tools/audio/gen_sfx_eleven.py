"""효과음을 ElevenLabs(text to sound effects)로 만든다. 지시문 · 고른 후보는 art/audio/sfx_prompts.json, 소리 규칙은 docs/SOUND.md 「온빛 소리」.

  python tools/audio/gen_sfx_eleven.py plan                   # 만들 것 · 드는 크레딧만 (요청 없음)
  python tools/audio/gen_sfx_eleven.py generate [이름...]     # 원본 후보가 없는 것만 생성 → art/audio/raw/eleven/<이름>_<n>.wav|mp3 (--force 다시)
  python tools/audio/gen_sfx_eleven.py process [이름...]      # 후보마다 다듬어 → art/build/sfx_review/ (듣기 페이지 index.html)
                                                              #   + 고른 후보(pick)를 art/audio/sfx/<이름>.wav (variants 면 <이름>_2.wav …)

키: 환경 변수 ELEVENLABS_API_KEY (sound_generation 권한). 한 번에 하나씩 요청한다.
받는 형식: 무손실 wav_48000 을 먼저 청하고, 요금제가 막으면 mp3_44100_128 로 (한 번 막히면 그 실행 동안 계속 mp3).
다듬기 (처음 소리까지 바로 · 폰 스피커 · 게임 음계 · 예전과 같은 크기):
  1) 70Hz 아래를 자른다 (폰 스피커가 못 내는 웅웅거림)  1.5) far_hz 가 있으면 그 위를 완만히 깎아 멀리서 온 소리로
  2) 앞의 정적을 잘라 첫 소리가 바로 나게, 꼬리는 max_sec 안에서 페이드
  3) tonal 이면 기본음을 재서 key 의 가장 가까운 음으로 (max_shift 반음 이내만, rubberband)
  3.5) phone_bass 가 있으면 저음 몸통의 배음을 섞는다 (폰 스피커에서 무게)
  4) 크기: 예전 합성음과 같은 음량(LUFS, 짧은 소리용 블록)으로 맞춰 sfx.json 의 volume_db 균형을 그대로 쓴다 (새 소리는 지시문의 lufs).
     타격처럼 앞머리가 생명인 소리는 limit_db 를 작게 (리미터가 봉우리를 깎으면 타격감이 죽는다).
     봉우리가 -1dBFS 를 넘으면 그만큼 줄이고, 모자란 만큼 sfx.json volume_db 를 올린다 (보고).
  5) 게임에 넣는 후보끼리는 가장 작은 것에 맞춘다 (번갈아 틀 때 들쭉날쭉하지 않게) · mix_lu 가 있으면 게임 안 크기를 그 값으로
  6) 꼬리의 들리지 않는 정적을 자르고 0 까지 줄인다. 검사: python tools/audio/sfx_audit.py
원본(raw)은 지우지 않는다 → 고르기만 바꿔 process 를 다시 돌리면 된다. 생성 기록: art/build/sfx_eleven_log.jsonl
"""
import argparse, html, json, os, re, shutil, subprocess, sys, time, urllib.error, urllib.request
from pathlib import Path

import numpy as np
import soundfile as sf

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
PROMPTS = ROOT / "art/audio/sfx_prompts.json"
SFX_SPEC = ROOT / "data/config/sfx.json"
OUT = ROOT / "art/audio/sfx"
RAW = ROOT / "art/audio/raw/eleven"
REVIEW = ROOT / "art/build/sfx_review"
LOG = ROOT / "art/build/sfx_eleven_log.jsonl"
API = "https://api.elevenlabs.io/v1/sound-generation"
FORMATS = ["wav_48000", "mp3_44100_128"]
RATE = 44100
CREDITS_PER_SEC = 40
## ElevenLabs 가 받는 지시문 최대 길이 (공통 style 포함)
MAX_TEXT = 450
TAKES = 3
## 요청이 붐빌 때(429 · 5xx) 기다렸다 다시 (초)
RETRY_WAIT_SEC = [20, 60, 180]
## 다듬기 숫자
HIGHPASS_HZ = 70
START_DB = -36.0
END_DB = -50.0
PRE_ROLL_SEC = 0.002
FADE_IN_SEC = 0.001
## lead_ms 로 소리 중간을 자르고 들어갈 때의 페이드 (딸깍 소리 방지) · 가장 큰 순간을 찾을 때 고르는 창
LEAD_FADE_SEC = 0.008
PEAK_SMOOTH_SEC = 0.005
FADE_OUT_SEC = 0.04
FADE_OUT_SHARE = 0.25
PEAK = 0.891
## 폰 스피커용 저음 (심리음향 저음): 45~220Hz 몸통을 일그러뜨려 생긴 배음(250~2500Hz)만 섞는다 → 저음을 못 내는 폰에서도 "쿵"의 무게가 들린다.
## 지시문의 phone_bass = 섞는 양(dB, 저음 몸통의 음량 기준). 0 이면 안 씀
PHONE_BASS_BAND = (45.0, 220.0)
PHONE_HARMONICS = (250.0, 2500.0)
PHONE_DRIVE = 4.0
## 끝 정리: 마지막으로 이보다 큰 소리 뒤 ENDS_KEEP_SEC 만 남기고 자른 뒤 ENDS_FADE_SEC 로 0 까지 줄인다
ENDS_DB = -50.0
ENDS_KEEP_SEC = 0.012
ENDS_FADE_SEC = 0.012
## 리미터: 날카로운 봉우리만 이만큼(dB)까지 눌러 촘촘하게 (공격 즉시 · 미리 보기 LIMIT_LOOK_SEC · 풀림 LIMIT_RELEASE_SEC)
LIMIT_MAX_DB = 6.0
## 예전 소리가 없는 새 소리의 목표 음량 (지시문에 lufs 가 없을 때)
NEW_LUFS = -16.0
LIMIT_LOOK_SEC = 0.0015
LIMIT_RELEASE_SEC = 0.06
## 게임 소리 크기(sfx.json volume_db)를 이보다 올리지 않는다
VOLUME_CEIL_DB = -1.0
## 처음 process 때의 sfx.json volume_db (다시 돌려도 같은 결과가 되게 기준으로 쓴다)
BASE = ROOT / "art/audio/sfx_volume_base.json"
LOUD_BLOCK_SEC = 0.1
LOUD_PAD_SEC = 0.5
PYIN_RANGE = (80.0, 2000.0)
VOICED_SHARE = 0.3


def spec() -> dict:
    return json.loads(PROMPTS.read_text(encoding="utf-8"))


def game_sounds() -> dict:
    return json.loads(SFX_SPEC.read_text(encoding="utf-8"))["sounds"]


def prompt_of(s: dict, name: str) -> str:
    d = s["sounds"][name]
    return d["prompt"].replace("{chime}", s.get("chime", "")) + " " + d.get("style", s["style"])


def takes_of(name: str) -> list[Path]:
    found = [p for p in RAW.glob(f"{name}_*.*") if re.fullmatch(rf"{re.escape(name)}_\d+\.(wav|mp3)", p.name)]
    return sorted(found, key=lambda p: int(p.stem.rsplit("_", 1)[1]))


def plan(names: list) -> None:
    s = spec()
    total = 0.0
    for name in names:
        d = s["sounds"][name]
        missing = d.get("takes", TAKES) - len(takes_of(name))
        cost = max(0, missing) * float(d["sec"]) * CREDITS_PER_SEC
        total += cost
        print(f"{name:14s} {d['sec']:>4}초 × 남은 후보 {max(0, missing)} = {cost:6.0f} 크레딧")
        if len(prompt_of(s, name)) > MAX_TEXT:
            print(f"  !! 지시문 {len(prompt_of(s, name))}자 > {MAX_TEXT}자 — 줄여라")
    print(f"합계 약 {total:.0f} 크레딧")


class Stop(Exception):
    pass


def request(text: str, sec: float, influence: float, model: str, fmt: str) -> bytes:
    body = json.dumps({"text": text, "duration_seconds": sec, "prompt_influence": influence, "model_id": model}).encode("utf-8")
    req = urllib.request.Request(f"{API}?output_format={fmt}", data=body, method="POST",
                                 headers={"xi-api-key": os.environ["ELEVENLABS_API_KEY"], "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=180) as r:
        return r.read()


def generate(names: list, force: bool) -> int:
    if not os.environ.get("ELEVENLABS_API_KEY"):
        print("ELEVENLABS_API_KEY 가 없다")
        return 1
    s = spec()
    long = [n for n in names if len(prompt_of(s, n)) > MAX_TEXT]
    if long:
        print(f"지시문이 {MAX_TEXT}자를 넘는다: {long}")
        return 1
    RAW.mkdir(parents=True, exist_ok=True)
    (RAW.parent / ".gdignore").touch()
    LOG.parent.mkdir(parents=True, exist_ok=True)
    formats = list(FORMATS)
    made = 0
    try:
        for name in names:
            d = s["sounds"][name]
            if force:
                for old in takes_of(name):
                    old.unlink()
            have = len(takes_of(name))
            for n in range(have + 1, d.get("takes", TAKES) + 1):
                data, fmt = _one(prompt_of(s, name), float(d["sec"]), float(d.get("influence", s["influence"])), s["model"], formats)
                out = RAW / f"{name}_{n}.{'wav' if fmt.startswith('wav') else 'mp3'}"
                out.write_bytes(data)
                made += 1
                with open(LOG, "a", encoding="utf-8") as f:
                    f.write(json.dumps({"time": time.strftime("%Y-%m-%d %H:%M:%S"), "name": name, "take": n, "format": fmt,
                                        "sec": d["sec"], "credits": float(d["sec"]) * CREDITS_PER_SEC, "bytes": len(data),
                                        "prompt": prompt_of(s, name)}, ensure_ascii=False) + "\n")
                print(f"ok   {out.relative_to(ROOT).as_posix()}  ({fmt}, {len(data) // 1024}KB)", flush=True)
    except Stop as e:
        print(f"멈춤: {e}")
        print(f"만든 후보 {made}개")
        return 1
    print(f"만든 후보 {made}개")
    return 0


def _one(text: str, sec: float, influence: float, model: str, formats: list) -> tuple[bytes, str]:
    for wait in RETRY_WAIT_SEC + [None]:
        try:
            return request(text, sec, influence, model, formats[0]), formats[0]
        except urllib.error.HTTPError as e:
            said = e.read().decode("utf-8", "replace")
            low = said.lower()
            if e.code in (401, 403) and "permission" in low:
                raise Stop(f"키에 소리 만들기 권한이 없다 ({e.code}): {said[:200]}")
            if any(w in low for w in ("quota", "credit", "insufficient")):
                raise Stop(f"크레딧 · 한도 ({e.code}): {said[:200]}")
            if len(formats) > 1 and ("output_format" in low or "tier" in low or "subscription" in low or "plan" in low):
                print(f"  {formats[0]} 는 이 요금제에서 안 됨 → {formats[1]}", flush=True)
                formats.pop(0)
                continue
            if e.code != 429 and e.code < 500:
                raise Stop(f"요청 실패 ({e.code}): {said[:300]}")
            last = f"{e.code} {said[:120]}"
        except (urllib.error.URLError, TimeoutError) as e:
            last = str(e)
        if wait is None:
            raise Stop(f"계속 실패: {last}")
        print(f"  붐빔 ({last}) → {wait}초 뒤 다시", flush=True)
        time.sleep(wait)
    raise Stop("다시 시도 끝")


def decode(path: Path) -> np.ndarray:
    """어떤 형식이든 44.1kHz 스테레오 float (n, 2)"""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).astype(np.float64)


def highpass(x: np.ndarray) -> np.ndarray:
    from scipy.signal import butter, sosfiltfilt
    sos = butter(2, HIGHPASS_HZ, btype="highpass", fs=RATE, output="sos")
    return sosfiltfilt(sos, x, axis=0)


def muffle(x: np.ndarray, hz: float) -> np.ndarray:
    """멀리서 온 소리: 공기가 높은 소리부터 먹는다"""
    from scipy.signal import butter, sosfiltfilt
    return sosfiltfilt(butter(1, hz, btype="lowpass", fs=RATE, output="sos"), x, axis=0)


def trim(x: np.ndarray, max_sec: float, lead_ms: float = 0.0) -> tuple[np.ndarray, dict]:
    env = np.abs(x).max(axis=1)
    peak = float(env.max()) if env.size else 0.0
    if peak <= 0.0:
        return x, {"onset_ms": 0.0, "capped": False}
    loud = np.nonzero(env > peak * 10 ** (START_DB / 20))[0]
    start = max(0, int(loud[0] - PRE_ROLL_SEC * RATE))
    cut_in = False
    if lead_ms > 0.0:
        w = max(1, int(PEAK_SMOOTH_SEC * RATE))
        top = int(np.argmax(np.convolve(env, np.ones(w) / w, mode="same")))
        aligned = top - int(lead_ms / 1000.0 * RATE)
        if aligned > start:
            start, cut_in = aligned, True
    tail = np.nonzero(env > peak * 10 ** (END_DB / 20))[0]
    end = min(len(x), int(tail[-1] + 0.01 * RATE))
    capped = end - start > max_sec * RATE
    end = min(end, start + int(max_sec * RATE))
    y = x[start:end].copy()
    n_in = max(1, int((LEAD_FADE_SEC if cut_in else FADE_IN_SEC) * RATE))
    y[:n_in] *= np.linspace(0.0, 1.0, n_in)[:, None]
    n_out = max(1, int(max(FADE_OUT_SEC, (FADE_OUT_SHARE if capped else 0.0) * len(y) / RATE) * RATE))
    n_out = min(n_out, len(y))
    y[-n_out:] *= ((0.5 + 0.5 * np.cos(np.linspace(0.0, np.pi, n_out))) ** 2)[:, None]
    return y, {"onset_ms": round(loud[0] / RATE * 1000, 1), "capped": bool(capped), "lead_cut_ms": round((start - loud[0]) / RATE * 1000, 1) if cut_in else 0.0}


def loudness(x: np.ndarray) -> float:
    import pyloudnorm as pyln
    pad = np.zeros((int(LOUD_PAD_SEC * RATE), x.shape[1]))
    meter = pyln.Meter(RATE, block_size=LOUD_BLOCK_SEC)
    return float(meter.integrated_loudness(np.vstack([x, pad])))


NOTE_NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
## 음 높이 재기 (YIN): 창 · 건너뛰기(표본 수), 이 값보다 깊은 골이면 음이 있는 창
YIN_FRAME = 2048
YIN_HOP = 512
YIN_THRESHOLD = 0.15


def note(midi: float) -> str:
    m = int(round(midi))
    return f"{NOTE_NAMES[m % 12]}{m // 12 - 1}"


def pitch(mono: np.ndarray) -> np.ndarray:
    """창마다 기본음(Hz, 못 재면 0) — YIN (de Cheveigné & Kawahara 2002): 차이 함수 → 누적 평균 정규화 → 첫 골"""
    lo = int(RATE / PYIN_RANGE[1])
    hi = int(RATE / PYIN_RANGE[0])
    out = []
    for s in range(0, max(1, len(mono) - YIN_FRAME - hi), YIN_HOP):
        frame = mono[s:s + YIN_FRAME + hi]
        if np.abs(frame).max() < 1e-3:
            out.append(0.0)
            continue
        w = YIN_FRAME
        energy = np.cumsum(np.concatenate([[0.0], frame ** 2]))
        spec = np.fft.rfft(frame, 2 * len(frame))
        corr = np.fft.irfft(spec * np.conj(np.fft.rfft(frame[:w], 2 * len(frame))))[:hi + 1]
        diff = energy[w] - energy[0] + (energy[w + np.arange(hi + 1)] - energy[np.arange(hi + 1)]) - 2 * corr
        diff[0] = 0.0
        cmnd = diff[1:] * np.arange(1, hi + 1) / np.maximum(np.cumsum(diff[1:]), 1e-12)
        cmnd = np.concatenate([[1.0], cmnd])
        below = np.nonzero(cmnd[lo:] < YIN_THRESHOLD)[0]
        if below.size == 0:
            out.append(0.0)
            continue
        tau = lo + below[0]
        while tau + 1 <= hi and cmnd[tau + 1] < cmnd[tau]:
            tau += 1
        if 1 <= tau < hi:
            a, b2, c = cmnd[tau - 1], cmnd[tau], cmnd[tau + 1]
            tau = tau + 0.5 * (a - c) / max(a - 2 * b2 + c, 1e-12)
        out.append(RATE / tau)
    return np.array(out)


def tune(x: np.ndarray, key: dict) -> tuple[np.ndarray, dict]:
    f0 = pitch(x.mean(axis=1))
    good = f0[f0 > 0]
    if f0.size == 0 or good.size < max(3, VOICED_SHARE * f0.size):
        return x, {"tune": "음 높이를 못 잼 (그대로)"}
    midi = float(np.median(69 + 12 * np.log2(good / 440.0)))
    targets = [m for m in range(int(midi) - 3, int(midi) + 4) if m % 12 in key["pitch_classes"]]
    target = min(targets, key=lambda m: abs(m - midi))
    shift = target - midi
    if abs(shift) < 0.08:
        return x, {"tune": f"{note(target)} 이미 맞음"}
    if abs(shift) > key["max_shift"]:
        return x, {"tune": f"{note(midi)} {shift:+.2f} 반음이라 안 맞춤"}
    ratio = 2 ** (shift / 12)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-",
                          "-af", f"rubberband=pitch={ratio:.6f}:transients=crisp:pitchq=quality", "-f", "f32le", "-"],
                         input=x.astype(np.float32).tobytes(), capture_output=True, check=True).stdout
    y = np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).astype(np.float64)
    return y, {"tune": f"{note(midi)} {shift:+.2f} 반음 → {note(target)}"}


def polish(path: Path, d: dict, s: dict, target_lufs: float) -> tuple[np.ndarray, dict]:
    x = decode(path)
    info = {"raw_clip": int((np.abs(x) >= 0.999).sum())}
    x = highpass(x)
    if d.get("far_hz"):
        x = muffle(x, float(d["far_hz"]))
    x, t = trim(x, float(d["max_sec"]), float(d.get("lead_ms", 0.0)))
    info.update(t)
    if d.get("tonal"):
        x, t = tune(x, s["key"])
        info.update(t)
    if not d.get("stereo"):
        x = np.repeat(x.mean(axis=1, keepdims=True), 2, axis=1)
    if float(d.get("phone_bass", 0.0)) != 0.0:
        x = phone_bass(x, float(d["phone_bass"]))
    x = x * 10 ** ((target_lufs - loudness(x)) / 20)
    most = float(d.get("limit_db", LIMIT_MAX_DB))
    over = 20 * np.log10(max(float(np.abs(x).max()), 1e-9) / PEAK)
    if over > most:
        x = x * 10 ** (-(over - most) / 20)
    limited = 0.0
    if over > 0.0:
        x, limited = limit(x)
    x = clean_end(x)
    final = loudness(x)
    info.update({"sec": round(len(x) / RATE, 3), "lufs": round(final, 1), "limit_db": round(limited, 1),
                 "short_db": round(max(0.0, target_lufs - final), 1)})
    return (x if d.get("stereo") else x[:, :1]), info


def _band(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    from scipy.signal import butter, sosfiltfilt
    return sosfiltfilt(butter(2, [lo, hi], btype="bandpass", fs=RATE, output="sos"), x, axis=0)


def phone_bass(x: np.ndarray, amount_db: float) -> np.ndarray:
    """저음 몸통의 배음을 만들어 섞는다: tanh(홀수 배음) + 정류(짝수 배음) → 250~2500Hz 만 → 몸통 음량 기준 amount_db"""
    low = _band(x, *PHONE_BASS_BAND)
    size = float(np.abs(low).max())
    if size < 1e-6:
        return x
    drive = PHONE_DRIVE / size
    made = np.tanh(low * drive) / drive + 0.5 * np.abs(low)
    made = _band(made, *PHONE_HARMONICS)
    rms_low = float(np.sqrt((low ** 2).mean()))
    rms_made = float(np.sqrt((made ** 2).mean()))
    if rms_made < 1e-9:
        return x
    return x + made * (rms_low / rms_made) * 10 ** (amount_db / 20)


def clean_end(x: np.ndarray) -> np.ndarray:
    """꼬리의 들리지 않는 정적을 잘라 목소리 칸을 오래 잡지 않게, 끝은 0 까지 (딸깍 없이)"""
    level = np.abs(x).max(axis=1)
    peak = float(level.max())
    if peak <= 0.0:
        return x
    heard = np.nonzero(level > peak * 10 ** (ENDS_DB / 20))[0]
    end = min(len(x), int(heard[-1] + ENDS_KEEP_SEC * RATE)) if heard.size else len(x)
    y = x[:end].copy()
    n = min(len(y), int(ENDS_FADE_SEC * RATE))
    y[-n:] *= (np.cos(np.linspace(0.0, np.pi / 2, n)) ** 2)[:, None]
    return y


def limit(x: np.ndarray) -> tuple[np.ndarray, float]:
    """봉우리만 PEAK 아래로: 필요한 감쇠를 LIMIT_LOOK_SEC 앞서 걸고(즉시), LIMIT_RELEASE_SEC 동안 천천히 푼다"""
    from scipy.ndimage import minimum_filter1d
    level = np.abs(x).max(axis=1)
    need = np.minimum(1.0, PEAK / np.maximum(level, 1e-9))
    look = max(1, int(LIMIT_LOOK_SEC * RATE))
    need = minimum_filter1d(need, size=look * 2 + 1, origin=0)
    coef = np.exp(-1.0 / (LIMIT_RELEASE_SEC * RATE))
    env = np.empty_like(need)
    g = 1.0
    for i, v in enumerate(need):
        g = v if v < g else v + (g - v) * coef
        env[i] = g
    y = x * env[:, None]
    y = np.clip(y, -PEAK, PEAK)
    return y, float(-20 * np.log10(max(env.min(), 1e-9)))


def picks_of(d: dict, count: int) -> list[int]:
    chosen = d.get("pick") or []
    if isinstance(chosen, int):
        chosen = [chosen]
    rest = [n for n in range(1, count + 1) if n not in chosen]
    return (list(chosen) + rest)[:max(1, int(d.get("variants", 1)))]


def process(names: list) -> int:
    s = spec()
    game = game_sounds()
    old_dir = REVIEW / "old"
    old_dir.mkdir(parents=True, exist_ok=True)
    report = {}
    for name in names:
        d = s["sounds"][name]
        takes = takes_of(name)
        if not takes:
            print(f"원본 없음: {name}")
            continue
        current = OUT / f"{name}.wav"
        keep = old_dir / f"{name}.wav"
        if not keep.exists() and current.exists():
            shutil.copy(current, keep)
        target = loudness(_stereo(sf.read(str(keep), always_2d=True)[0])) if keep.exists() else float(d.get("lufs", NEW_LUFS))
        rendered = []
        for n, take in enumerate(takes, 1):
            y, info = polish(take, d, s, target)
            sf.write(str(REVIEW / f"{name}_{n}.wav"), y, RATE, subtype="PCM_16")
            _wave_png(y, REVIEW / f"{name}_{n}.png")
            rendered.append((y, info))
        ship = picks_of(d, len(takes))
        for old in OUT.glob(f"{name}_*.wav"):
            if re.fullmatch(rf"{re.escape(name)}_\d+", old.stem):
                old.unlink()
                Path(str(old) + ".import").unlink(missing_ok=True)
        quietest = min(float(rendered[n - 1][1]["lufs"]) for n in ship)
        for i, n in enumerate(ship):
            dest = OUT / (f"{name}.wav" if i == 0 else f"{name}_{i + 1}.wav")
            y = rendered[n - 1][0] * 10 ** ((quietest - float(rendered[n - 1][1]["lufs"])) / 20)
            sf.write(str(dest), y, RATE, subtype="PCM_16")
        short = max(0.0, target - quietest)
        report[name] = {"target_lufs": round(target, 1), "ship": ship, "takes": [r[1] for r in rendered], "short_db": short}
        _set_volume(name, short, game, d, quietest)
        print(f"ok   {name:14s} 목표 {target:6.1f} LUFS  보냄 {ship}  " +
              " | ".join(f"{n}: {r[1]['sec']}s 시작 {r[1]['onset_ms']}ms {r[1].get('tune', '')}".strip() for n, r in enumerate(rendered, 1)))
    _review_page(s, report)
    return 0


def _stereo(x: np.ndarray) -> np.ndarray:
    return x if x.shape[1] == 2 else np.repeat(x, 2, axis=1)


def _set_volume(name: str, short_db: float, game: dict, d: dict, file_lufs: float) -> None:
    """sfx.json volume_db: 지시문에 mix_lu(게임 안 크기 = 파일 음량 + volume_db)가 있으면 그것에 맞추고,
    없으면 처음 값 + 리미터로도 못 채운 만큼 (VOLUME_CEIL_DB 까지). 처음 값은 BASE 에 한 번 적어 두고 늘 그것을 기준으로"""
    base = json.loads(BASE.read_text(encoding="utf-8")) if BASE.exists() else {}
    if name not in base:
        base[name] = float(game[name]["volume_db"])
        BASE.write_bytes((json.dumps(base, ensure_ascii=False, indent=1, sort_keys=True) + "\n").encode("utf-8"))
    text = SFX_SPEC.read_bytes().decode("utf-8")
    old = float(game[name]["volume_db"])
    wanted = (float(d["mix_lu"]) - file_lufs) if "mix_lu" in d else base[name] + (short_db if short_db >= 0.5 else 0.0)
    new = min(VOLUME_CEIL_DB, round(wanted * 2) / 2)
    if new < wanted - 0.25:
        print(f"     {name}: 아직 {wanted - new:.1f}dB 작다 (volume_db 상한 {VOLUME_CEIL_DB}) — 다른 후보를 고르거나 sec 을 줄여 촘촘한 소리로")
    if new == old:
        return
    pattern = re.compile(rf'("{re.escape(name)}":\s*\{{\s*"volume_db":\s*)(-?[\d.]+)')
    text, count = pattern.subn(lambda m: m.group(1) + (str(int(new)) if new == int(new) else str(new)), text, count=1)
    if count:
        SFX_SPEC.write_bytes(text.encode("utf-8"))
        print(f"     {name}: sfx.json volume_db {old} → {new} (처음 {base[name]}, 리미터 뒤 모자란 {short_db}dB)")


def _wave_png(y: np.ndarray, path: Path, w: int = 360, h: int = 60) -> None:
    from PIL import Image, ImageDraw
    im = Image.new("RGB", (w, h), (24, 26, 34))
    draw = ImageDraw.Draw(im)
    mono = np.abs(y).max(axis=1)
    cols = np.array_split(mono, w)
    for i, c in enumerate(cols):
        v = float(c.max()) if c.size else 0.0
        draw.line([(i, h / 2 - v * h / 2), (i, h / 2 + v * h / 2)], fill=(250, 190, 90))
    im.save(path)


def _review_page(s: dict, report: dict) -> None:
    """듣기 페이지: 이번에 다듬은 소리 + 예전에 다듬은 소리 (report.json 에 쌓아 둔다)"""
    saved = REVIEW / "report.json"
    merged = json.loads(saved.read_text(encoding="utf-8")) if saved.exists() else {}
    merged.update(report)
    saved.write_text(json.dumps(merged, ensure_ascii=False), encoding="utf-8")
    report = merged
    rows = []
    for name, d in s["sounds"].items():
        r = report.get(name)
        if r is None and not (REVIEW / f"{name}_1.wav").exists():
            continue
        cells = [f"<td class=n><b>{name}</b><br><small>{html.escape(d.get('where', ''))}</small></td>",
                 f"<td><audio controls preload=none src='old/{name}.wav'></audio><br><small>예전 합성음</small></td>"]
        takes = r["takes"] if r else []
        for n in range(1, len(takes) + 1):
            info = takes[n - 1]
            star = " ★" if r and n in r["ship"] else ""
            note = f"{info['sec']}s · 시작 {info['onset_ms']}ms" + (f" · {html.escape(info['tune'])}" if info.get("tune") else "")
            cells.append(f"<td><b>{n}{star}</b><br><img src='{name}_{n}.png'><br><audio controls preload=none src='{name}_{n}.wav'></audio>"
                         f"<br><small>{note}</small></td>")
        rows.append("<tr>" + "".join(cells) + "</tr>")
    page = ("<!doctype html><meta charset=utf-8><title>효과음 고르기</title><style>body{background:#14161d;color:#eee;font:14px sans-serif}"
            "td{padding:8px;vertical-align:top;border-bottom:1px solid #333}td.n{width:150px}audio{width:240px}img{display:block}"
            "small{color:#aaa}</style><h2>효과음 후보 — ★ = 게임에 들어간 것 (번호를 알려 주면 바꾼다)</h2><table>"
            + "".join(rows) + "</table>")
    (REVIEW / "index.html").write_text(page, encoding="utf-8")
    print(f"듣기 페이지 → {(REVIEW / 'index.html').relative_to(ROOT).as_posix()}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["plan", "generate", "process"])
    ap.add_argument("names", nargs="*")
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    s = spec()
    names = a.names or list(s["sounds"])
    unknown = [n for n in names if n not in s["sounds"]]
    if unknown:
        sys.exit(f"지시문에 없는 소리: {unknown}")
    if a.cmd == "plan":
        plan(names)
        return
    sys.exit(generate(names, a.force) if a.cmd == "generate" else process(names))


if __name__ == "__main__":
    main()
