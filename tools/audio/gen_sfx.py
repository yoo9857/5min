"""효과음 합성: data/config/sfx.json 의 recipe → art/audio/sfx/<이름>.wav (16비트 44.1kHz).
ElevenLabs 로 만든 소리(art/audio/raw/eleven 에 원본이 있는 것)는 건너뛴다 (--synth 면 덮어씀). 녹음 파일 없이 숫자만으로 만든다 → 소리를 바꾸려면 recipe 를 고치고 다시 돌린다 (같은 recipe 는 항상 같은 파일).
기본 효과음은 모노. layers 가 있으면 악기마다 음을 겹쳐 연주하고 양쪽에 따로 잔향을 더한다.

  python tools/audio/gen_sfx.py            # 전부
  python tools/audio/gen_sfx.py hit crit   # 고른 것만
"""
import argparse, json, sys, wave
import numpy as np
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
SPEC = ROOT / "data/config/sfx.json"
## ElevenLabs 로 만든 소리의 원본 (tools/audio/gen_sfx_eleven.py). 여기 원본이 있는 소리는 합성하지 않는다
ELEVEN_RAW = ROOT / "art/audio/raw/eleven"
RATE = 44100
ATTACK_SEC = 0.004
PEAK = 0.89
SEED = 20261212


def _osc(wave_name, phase):
    cyc = phase / (2 * np.pi)
    if wave_name == "square":
        return np.sign(np.sin(phase))
    if wave_name == "saw":
        return 2.0 * (cyc - np.floor(cyc + 0.5))
    if wave_name == "triangle":
        return 2.0 * np.abs(2.0 * (cyc - np.floor(cyc + 0.5))) - 1.0
    return np.sin(phase)


def _tone(wave_name, f_from, f_to, sec, noise, rng, tail=5.0):
    n = max(1, int(sec * RATE))
    t = np.arange(n) / RATE
    if f_from <= 0:
        return np.zeros(n)
    freq = f_from * (max(f_to, 1.0) / f_from) ** (t / sec)
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    body = _osc(wave_name, phase) * (1.0 - noise) + rng.uniform(-1, 1, n) * noise
    env = np.minimum(1.0, t / ATTACK_SEC) * np.exp(-tail * t / sec)
    return body * env


def _lowpass(x, cutoff):
    if cutoff <= 0:
        return x
    a = 1.0 - np.exp(-2 * np.pi * cutoff / RATE)
    out = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc)
        out[i] = acc
    return out


def _instrument(voice, hz, t, rng):
    phase = 2 * np.pi * hz * t
    if voice == "bubble":
        # 말랑한 공기가 눌렸다가 튀며 음높이가 떨어진다.
        bend = phase + 2 * np.pi * hz * .019 * (1 - np.exp(-62 * t))
        return np.sin(bend) + .32 * np.sin(2 * bend) * np.exp(-25 * t)
    if voice == "wood":
        # 나무 타악기. 치는 순간의 짧은 울림과 빠르게 사라지는 비정수 배음.
        return (np.sin(phase) + .50 * np.sin(2.72 * phase) * np.exp(-32*t)
                + .36 * np.sin(4.18 * phase) * np.exp(-80*t)
                + .13 * np.sin(6.32 * phase) * np.exp(-126*t))
    if voice == "glass":
        # 유리종의 높은 부분음부터 먼저 사라진다.
        return (np.sin(phase) + 0.32 * np.sin(2.006 * phase) * np.exp(-6 * t)
                + 0.18 * np.sin(3.96 * phase) * np.exp(-17 * t)
                + 0.09 * np.sin(5.43 * phase) * np.exp(-35 * t))
    if voice == "strings":
        # 음마다 다른 활 떨림과 조율 차이로 화음에 두께를 준다.
        section = np.zeros_like(t)
        for detune in (-0.005, 0.0, 0.005):
            vibrato = 0.12 * np.sin(2 * np.pi * rng.uniform(4, 6) * t + rng.uniform(0, 6))
            bow = phase * (1 + detune) + vibrato + rng.uniform(0, 6)
            for i, level in enumerate((1.0, 0.48, 0.24, 0.16, 0.10, 0.06), 1):
                section += level * np.sin(i * bow)
        return section / np.sqrt(3)
    if voice == "drum":
        # 낮은 북. 순간적으로 높이 치고 곧 으뜸음에 안착한다.
        hit = phase + 2 * np.pi * 3.5 * (1 - np.exp(-90 * t))
        return np.sin(hit) + 0.36 * np.sin(2 * hit) + 0.2 * np.sin(3 * hit)
    if voice == "air":
        # 중심 주파수 양쪽 한 옥타브에 바람 소리를 모은다.
        freq = np.fft.rfftfreq(len(t), 1.0 / RATE)
        band = np.exp(-0.5 * (np.log2(np.maximum(1, freq) / hz) / 0.7) ** 2)
        air = np.fft.irfft(np.fft.rfft(rng.standard_normal(len(t))) * band, n=len(t))
        return air / max(np.std(air), 1e-8)
    if voice == "bell":
        # 청동 종: 낮은 험 · 으뜸 · 단3도 · 5도 · 옥타브 부분음. 높은 것부터 사라지고, 살짝 어긋난 짝이 맥놀이를 만든다.
        parts = ((0.5, 0.55, 1.1), (1.0, 1.0, 2.0), (1.19, 0.6, 3.4), (1.5, 0.42, 5.0), (2.0, 0.5, 6.5),
                 (2.51, 0.24, 10.0), (3.01, 0.16, 15.0), (4.07, 0.1, 24.0))
        ring = np.zeros_like(t)
        for ratio, level, fade in parts:
            ring += level * (np.sin(ratio * phase) + 0.45 * np.sin(ratio * 1.0035 * phase + 1.0)) * np.exp(-fade * t)
        return ring / 1.45
    if voice == "growl":
        # 큰 짐승의 포효: 거친 성대 떨림(톱니 + 한 옥타브 아래) 위에 숨소리를 얹고, 목 공명 두 곳만 남긴다. 음높이는 끝으로 갈수록 가라앉는다.
        span = max(t[-1], 1e-6)
        wobble = 1 + 0.05 * np.sin(2 * np.pi * 23 * t) + 0.035 * np.sin(2 * np.pi * 37 * t + 1.3)
        throat = 2 * np.pi * np.cumsum(hz * (1.22 - 0.36 * t / span) * wobble) / RATE
        raw = _osc("saw", throat) + 0.7 * _osc("saw", throat * 0.5) + 0.55 * rng.standard_normal(len(t))
        freq = np.fft.rfftfreq(len(t), 1.0 / RATE)
        tone = np.maximum(1.0, freq)
        mask = (np.exp(-0.5 * (np.log2(tone / 430.0) / 0.55) ** 2) + 0.7 * np.exp(-0.5 * (np.log2(tone / 1150.0) / 0.4) ** 2)
                + 0.5 * np.exp(-0.5 * (np.log2(tone / (hz * 1.5)) / 0.9) ** 2))
        roar = np.fft.irfft(np.fft.rfft(raw) * mask, n=len(t))
        return roar / max(np.std(roar), 1e-8) * 0.6
    raise ValueError(f"알 수 없는 악기: {voice}")


def _layered(recipe, rng):
    n = round(recipe["sec"] * RATE)
    end = n - round(recipe.get("quiet_sec", 0) * RATE)
    stereo = np.zeros((n, 2))
    for layer in recipe["layers"]:
        notes = layer["hz"]
        for i, hz in enumerate(notes):
            start = round((layer.get("at", 0) + i * layer.get("step", 0)) * RATE)
            if start >= end:
                raise ValueError(f"소리가 끝난 뒤에 음이 시작됩니다: {layer}")
            t = np.arange(end - start) / RATE
            attack = layer.get("rise", ATTACK_SEC)
            env = np.sin(np.minimum(t / attack, 1) * np.pi / 2) ** 2
            env *= np.exp(-5 * np.maximum(0, t - attack) / layer["decay"])
            note = _instrument(layer["voice"], hz, t, rng) * env * layer["gain"]
            pan = layer.get("pan", 0.0) + layer.get("spread", 0.0) * (-1) ** i
            stereo[start:end] += note[:, None] * np.sqrt([1 - pan, 1 + pan])

    # 좌우가 다른 성소 잔향. 직접음은 가운데 남겨 휴대폰 한쪽 스피커에서도 또렷하게 한다.
    dry = stereo[:end].mean(axis=1)
    time = np.arange(end) / RATE
    for channel in range(2):
        impulse = rng.standard_normal(end) * (time > 0.025) * np.exp(-9 * time)
        impulse = _lowpass(impulse, 4300)
        impulse /= np.linalg.norm(impulse)
        wet = np.fft.irfft(np.fft.rfft(dry, 2 * end) * np.fft.rfft(impulse, 2 * end))
        stereo[:end, channel] += recipe["room"] * wet[:end]

    # 잔향까지 접어 분출 또는 공개 직전의 짧은 정적을 확보한다.
    fade = min(end, round(0.06 * RATE))
    stereo[end - fade:end] *= np.linspace(1.0, 0.0, fade)[:, None]
    return stereo


def _mono(recipe, rng):
    wave_name = recipe.get("wave", "sine")
    noise = float(recipe.get("noise", 0.0))
    if "notes" in recipe:
        notes = recipe["notes"]
        parts = [_tone(wave_name, f, f, s, noise, rng, tail=3.0 if i == len(notes) - 1 else 1.5) for i, (f, s) in enumerate(notes)]
        x = np.concatenate(parts)
    else:
        x = _tone(wave_name, float(recipe["from"]), float(recipe["to"]), float(recipe["sec"]), noise, rng)
    x = _lowpass(x, float(recipe.get("lowpass", 0)))
    fade = min(len(x), int(0.008 * RATE))
    x[-fade:] *= np.linspace(1.0, 0.0, fade)
    return x


def render(recipe, seed):
    rng = np.random.default_rng(seed)
    x = _layered(recipe, rng) if "layers" in recipe else _mono(recipe, rng)
    peak = np.max(np.abs(x)) or 1.0
    return x / peak * PEAK


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*", help="비우면 목록 전부")
    ap.add_argument("--synth", action="store_true", help="ElevenLabs 로 만든 소리(art/audio/raw/eleven 에 원본이 있는 것)도 합성음으로 덮어쓴다")
    a = ap.parse_args()
    made = {p.stem.rsplit("_", 1)[0] for p in ELEVEN_RAW.glob("*_*.*")} if ELEVEN_RAW.exists() else set()
    spec = json.loads(SPEC.read_text(encoding="utf-8"))
    out_dir = ROOT / spec["dir"].replace("res://", "")
    out_dir.mkdir(parents=True, exist_ok=True)
    for k, (name, s) in enumerate(spec["sounds"].items()):
        if a.names and name not in a.names:
            continue
        if "recipe" not in s:
            print(f"{name}: 합성 recipe 없음 (ElevenLabs 로만 만드는 소리) → tools/audio/gen_sfx_eleven.py")
            continue
        if name in made and not a.synth:
            print(f"{name}: ElevenLabs 소리를 쓴다 (건너뜀, 합성음으로 바꾸려면 --synth) → tools/audio/gen_sfx_eleven.py process {name}")
            continue
        x = render(s["recipe"], SEED + k)
        with wave.open(str(out_dir / f"{name}.wav"), "wb") as w:
            w.setnchannels(1 if x.ndim == 1 else x.shape[1])
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(np.round(x * 32767).astype("<i2").tobytes())
        print(f"{name}: {len(x) / RATE:.2f}초 → {(out_dir / (name + '.wav')).relative_to(ROOT).as_posix()}")


if __name__ == "__main__":
    main()
