"""긴 밤 전쟁터의 배경 소리 (트는 곳 game/audio/war_air.gd). ElevenLabs 로 만든 겹(art/audio/ambience_prompts.json)을 쌓아 art/audio/ambience/<이름>.ogg 로.

  python tools/audio/gen_ambience.py plan                # 드는 크레딧 (요청 없음)
  python tools/audio/gen_ambience.py generate [이름...]  # 없는 후보만 → art/audio/raw/eleven/<이름>_<n>.wav
  python tools/audio/gen_ambience.py process             # 겹쳐서 다듬고 크기 · 이음매를 잰다 (크레딧 0, 언제 돌려도 같은 결과)

war_fire  = 낮은 불길 + 장작 튀는 소리 두 벌 (서로 다른 때에 튄다). 드물게 큰 "탁" 은 눌러 잔 타닥거림이 들리게 한다.
war_wind  = 밤바람 + 울짱 사이의 바람 (이어서 길게) + 느린 숨 + 바람이 셀 때 펄럭이는 군기 + 언덕 너머의 울림.
war_gust  = 돌풍 + 채이는 군기. 왼쪽에서 와서 오른쪽으로 지나가고, 가장 센 순간이 GUST_TOP 초에 온다 (WarWind 의 띠가 화면 한가운데를 지나는 때).
이어지는 소리는 원처럼 놓는다: 조각의 끝을 다음 조각의 처음에 겹쳐 녹이고, 끝을 넘은 것은 처음으로 돌아온다 → 이음매가 없다.
"""
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
import pyloudnorm as pyln
import soundfile as sf
from scipy.ndimage import gaussian_filter1d, maximum_filter1d
from scipy.signal import butter, sosfiltfilt

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_sfx_eleven as studio  # noqa: E402

studio.PROMPTS = studio.ROOT / "art/audio/ambience_prompts.json"
OUT = studio.ROOT / "art/audio/ambience"
RATE = studio.RATE
LOUD = -24.0
OGG_QUALITY = 6
GUST_TOP = 1.85
GUST_SEC = 3.9
# 돌풍마다 군기가 채이는 차례 (여럿을 만들어 소리 인식 모델이 천둥 · 비가 아니라 바람으로 듣는 것을 골랐다)
GUST_SEEDS = {1: 1307, 2: 1302, 3: 1301}
# 군기 원본에서 한 번 펄럭이는 자리 (초): 큰 것부터
FLAPS = [(4.12, 5.12), (5.55, 6.40), (1.25, 2.05), (2.08, 2.80), (2.98, 3.52), (6.72, 7.25)]


def band(x, low=None, high=None, order=2):
    if low:
        x = sosfiltfilt(butter(order, low, btype="highpass", fs=RATE, output="sos"), x, axis=0)
    if high:
        x = sosfiltfilt(butter(order, high, btype="lowpass", fs=RATE, output="sos"), x, axis=0)
    return x


def around(x, low=None, high=None):
    """이어지는 소리를 거른다: 끝과 처음이 이어진 채로 걸러야 이음매가 생기지 않는다"""
    lap = RATE
    return band(np.concatenate([x[-lap:], x, x[:lap]]), low, high)[lap:-lap]


def take(name, start=0.0, end=None):
    x = studio.decode(studio.RAW / f"{name}.wav")
    return x[int(start * RATE): None if end is None else int(end * RATE)]


def even(x):
    """소리 크기를 1 로 (여러 겹을 섞기 전에)"""
    return x / np.sqrt(np.mean(x * x))


def edges(x, rise, fall):
    x = x.copy()
    up, down = int(rise * RATE), int(fall * RATE)
    x[:up] *= np.sin(np.linspace(0, np.pi / 2, up))[:, None]
    x[-down:] *= np.cos(np.linspace(0, np.pi / 2, down))[:, None]
    return x


def put(track, at, grain):
    """얹는다. 끝을 넘은 꼬리는 처음으로 돌아온다"""
    np.add.at(track, (int(at * RATE) + np.arange(len(grain))) % len(track), grain)


def ring(parts, melt):
    """조각들을 끝과 처음이 melt 초씩 녹아들게 둥글게 잇는다"""
    n = sum(len(p) for p in parts) - int(melt * RATE) * len(parts)
    track, at = np.zeros((n, 2)), 0
    for p in parts:
        put(track, at / RATE, edges(p, melt, melt))
        at += len(p) - int(melt * RATE)
    return track


def tame(x, over, hold):
    """드물게 튀어나온 봉우리만 눌러 (over = 보통 크기의 몇 배부터) 작은 소리와의 차이를 줄인다"""
    level = maximum_filter1d(np.abs(x).max(axis=1), int(0.004 * RATE))
    top = np.percentile(level, 90) * over
    gain = np.minimum(1.0, (top / np.maximum(level, 1e-9)) ** hold)
    return x * gaussian_filter1d(gain, 0.0012 * RATE)[:, None]


def sway(rng, n, slow, fast):
    """0 ~ 1 사이의 느린 숨 (한 바퀴에 slow ~ fast 번), 처음과 끝이 이어진다"""
    t = np.arange(n) / n
    x = sum(np.sin(2 * np.pi * (k * t + rng.random())) / k ** 0.5 for k in range(slow, fast + 1))
    return (x - x.min()) / (x.max() - x.min())


def aside(x, pan):
    """pan -1(왼쪽) ~ 1(오른쪽). 숫자 하나나 시간에 따른 곡선"""
    turn = (np.clip(pan, -1.0, 1.0) + 1.0) * np.pi / 4
    mid = x.mean(axis=1)
    return np.stack([np.cos(turn) * (0.75 * mid + 0.25 * x[:, 0]), np.sin(turn) * (0.75 * mid + 0.25 * x[:, 1])], 1) * np.sqrt(2)


def fire():
    # 잔 타닥거림 사이의 고요는 그대로 둔다 (걸러 내면 자판 소리, 불길의 높은 소리를 얹으면 빗소리처럼 들린다)
    crackle = even(ring([tame(band(take(f"war_crackle_{k}", 0.55, 9.05), 250), 5.0, 0.72) for k in (1, 2)], 0.35))
    n = len(crackle)
    deep = even(band(take("war_fire_1", 0.7, 11.2), 45, 350))
    roar = ring([deep, deep[::-1]], 1.6)
    body = np.zeros((n, 2))
    put(body, 0.0, edges(np.concatenate([roar, roar])[:n + int(1.6 * RATE)], 1.6, 1.6))
    body = even(body) * (0.72 + 0.28 * sway(np.random.default_rng(1225), n, 3, 22))[:, None]
    mix = 0.50 * body + 0.90 * crackle + 0.50 * np.roll(crackle, int(5.3 * RATE), axis=0)
    return (mix - 0.35 * around(mix, 6500)).mean(axis=1, keepdims=True)


def flap(rng, which, pan, loud, far):
    start, end = FLAPS[which]
    x = band(take("war_cloth_1", start, end), 190, 6500 - 4600 * far)  # 낮은 쿵 소리를 남기면 문 닫히는 소리가 된다
    x = np.stack([np.interp(np.arange(0, len(x), pace), np.arange(len(x)), x[:, c]) for c in range(2)], 1) if (pace := rng.uniform(0.86, 1.10)) else x
    body = gaussian_filter1d(np.abs(x).mean(axis=1), 0.015 * RATE).max()
    return aside(edges(x / body, 0.05, 0.12), pan) * loud


def wind():
    rng = np.random.default_rng(1226)
    night, moan = even(take("war_wind_1", 1.3, 12.7)), even(take("war_moan_1", 0.7, 9.3).mean(axis=1, keepdims=True))
    wide = np.concatenate([moan + 0.6 * moan[::-1], moan - 0.6 * moan[::-1]], 1)  # 가운데로만 들리는 원본을 좌우로 넓힌다
    air = ring([night, even(wide), night[::-1][:, ::-1]], 2.2)
    n = len(air)
    air = even(around(air, 55))
    breath = sway(rng, n, 2, 7)
    dark = around(air, None, 520)
    mix = (0.62 + 0.38 * breath)[:, None] * dark + (0.18 + 0.82 * breath ** 1.5)[:, None] * (air - dark)
    # 군기: 바람이 셀수록 자주 · 크게 채인다. 가까운 것 하나와 먼 것 둘이 왼쪽 · 오른쪽에 서 있다
    at = 0.0
    while at < n / RATE - 0.2:
        push = breath[int(at * RATE) % n]
        if rng.random() < 0.25 + 0.75 * push:
            far = rng.choice([0.35, 0.8, 1.0])
            put(mix, at, flap(rng, rng.integers(0, 6) if push > 0.6 else rng.integers(2, 6), rng.choice([-0.75, 0.6, 0.2]) + rng.uniform(-0.1, 0.1), (0.35 + 1.15 * push) * (1.35 - far) * 1.35, far))
        at += rng.uniform(0.55, 1.5) * (1.6 - push)
    # 언덕 너머의 전투: 아주 낮게 구르는 울림
    for spot, which, pan in ((3.4, 2, -0.5), (4.3, 3, -0.3), (11.2, 1, 0.6), (18.9, 3, 0.1)):
        boom = band(take(f"war_far_{which}", 0.0, 1.9), 38, 190)
        boom = np.concatenate([boom, np.zeros((int(1.6 * RATE), 2))])
        tail = np.random.default_rng(which).standard_normal(int(1.5 * RATE)) * np.exp(-np.arange(int(1.5 * RATE)) / RATE / 0.42)
        tail = band(tail[:, None], None, 260)[:, 0]
        rolled = np.stack([np.fft.irfft(np.fft.rfft(boom[:, c]) * np.fft.rfft(tail, len(boom)), len(boom)) for c in range(2)], 1)
        put(mix, spot, aside(edges(rolled / np.abs(rolled).max(), 0.06, 0.8), pan) * 0.75)
    return mix


def gust(k, seed=None):
    rng = np.random.default_rng(GUST_SEEDS[k] if seed is None else seed)
    x = band(take(f"war_gust_{k}", 0.0, 3.8), 100)  # 낮은 울림까지 두면 천둥처럼 들린다 (낮은 소리는 war_wind 가 맡는다)
    level = gaussian_filter1d(np.abs(x).mean(axis=1), 0.12 * RATE)
    n = int(GUST_SEC * RATE)
    air = np.zeros((n, 2))
    shift = int(GUST_TOP * RATE) - int(level.argmax())
    src = edges(x / level.max(), 0.35, 0.7)
    a, b = max(0, shift), min(n, shift + len(src))
    air[a:b] = src[a - shift: b - shift]
    t = np.arange(n) / RATE
    air = aside(air, 0.85 * np.tanh((t - GUST_TOP) / 0.75)) * 0.55 + air * 0.45
    # 띠가 지나는 대로 왼쪽의 군기부터 차례로 채인다
    cues = [(0.95, -0.8, 0.35, 0.7), (1.30, -0.45, 0.75, 0.35), (1.72, 0.0, 1.0, 0.1), (2.12, 0.4, 0.85, 0.35), (2.62, 0.8, 0.45, 0.8)]
    for i, (at, pan, loud, far) in enumerate(cues):
        cloth = flap(rng, rng.integers(0, 4) if loud > 0.6 else rng.integers(2, 6), pan, loud * 1.7, far)
        begin = int((at - 0.32 + rng.uniform(-0.08, 0.08)) * RATE)
        end = min(n, begin + len(cloth))
        air[begin:end] += cloth[: end - begin]
    return edges(air, 0.25, 0.5)


def save(name, x, loop):
    x = x - x.mean(0)
    meter = pyln.Meter(RATE)
    if loop:
        loud = meter.integrated_loudness(np.concatenate([x, x]))
    else:  # 한 번 지나가는 소리는 가장 센 1.2초의 크기로 맞춘다
        a = int((GUST_TOP - 0.6) * RATE)
        loud = meter.integrated_loudness(x[a: a + int(1.2 * RATE)])
    x = x * 10 ** ((LOUD - loud) / 20)
    if np.abs(x).max() > 0.55:  # 드물게 큰 알갱이만 둥글린다
        x = np.where(np.abs(x) > 0.35, np.sign(x) * (0.35 + 0.25 * np.tanh((np.abs(x) - 0.35) / 0.25)), x)
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / f"{name}.wav"
        sf.write(wav, x, RATE, subtype="PCM_24")
        ogg = OUT / f"{name}.ogg"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wav), "-c:a", "libvorbis", "-q:a", str(OGG_QUALITY), "-map_metadata", "-1", str(ogg)], check=True)
    imp = Path(str(ogg) + ".import")
    if not imp.exists():
        imp.write_text(f'[remap]\n\nimporter="oggvorbisstr"\ntype="AudioStreamOggVorbis"\n\n[params]\n\nloop={"true" if loop else "false"}\nloop_offset=0.0\nbpm=0.0\nbeat_count=0\nbar_beats=4\n', encoding="utf-8", newline="\n")
    back, _ = sf.read(ogg, always_2d=True)
    seam = np.abs(back[0] - back[-1]).max() / (np.abs(np.diff(back, axis=0)).max() + 1e-9)
    print(f"{name}: {len(back) / RATE:.2f}초 봉우리 {20 * np.log10(np.abs(back).max()):.1f}dBFS  이음매 {seam:.2f}{' (1 미만이면 소리 속의 움직임보다 작다)' if loop else ''}  {ogg.stat().st_size // 1024}KB")


def process():
    save("war_fire", fire(), True)
    save("war_wind", wind(), True)
    for k in range(1, len(studio.takes_of("war_gust")) + 1):
        save(f"war_gust_{k}", gust(k), False)


if __name__ == "__main__":
    what, names = (sys.argv[1] if len(sys.argv) > 1 else "plan"), sys.argv[2:] or list(studio.spec()["sounds"])
    if what == "process":
        process()
    elif what == "generate":
        sys.exit(studio.generate(names, False))
    else:
        studio.plan(names)
