"""배경음악을 ElevenLabs Music (composition plan) 으로 만든다. 지시문 art/audio/music_prompts.json, 규칙 docs/SOUND.md 「온빛 소리」.

  python tools/audio/gen_music_eleven.py plan [곡...]       # 구간 · 길이 · 대략 크레딧 (요청 없음)
  python tools/audio/gen_music_eleven.py generate [곡...]   # → art/audio/raw/music/<곡>_<n>.mp3 (없는 곡만, --force 다시: 예전 것은 old/<시각>/)
  python tools/audio/gen_music_eleven.py process [곡...]    # 반복 구간 → art/audio/music/<곡>.ogg (+ .import: loop · loop_offset)
                                                            #   + 듣기 art/build/music_review/index.html (이음매를 두 번 지나는 미리듣기)

구간은 마디 단위로 짠다 (bpm · bar_beats · sections[].bars). 반복은 loop.from_bar 부터 loop.bars 마디 (잰 빠르기의 딱 그 마디 수 → 박이 안 밀린다).
다른 곳에서 만든 곡 ("source": "suno", 원본을 raw/music/<곡>_1.mp3 로 둔다)은 만들지 않고 다듬기만 한다: 반복 시작은 loop.start_sec (잰 초, 마디 경계가 0 초에 안 맞아서).
이음매를 '같은 음악 ↔ 같은 음악' 사이에 둔다: 곡 끝에 턴어라운드 → 주제 A 를 한 번 더 넣고 (from_bar 의 주제 A 와 같은 것), 반복 끝(= 둘째 주제 A 시작)
뒤 BLEND_BARS 마디를 첫 주제 A 로 서서히 바꿔 굽는다 → 턴어라운드 → 주제 A 는 녹음된 그대로, 이어 붙인 곳은 같은 선율끼리 겹쳐 티가 안 난다.
Godot 은 파일 끝에서 loop_offset (= 반복 시작 + BLEND_BARS) 로 뛴다. 시작 자리는 이름상 자리 ± SEARCH_SEC 에서 두 주제 A 의 소리 모양이 가장 닮은 곳.
크기: 파일은 FILE_LUFS 로 맞추고, 게임 안 크기는 data/config/music.json 의 volume_db (효과음보다 MIX_BELOW_LU 아래가 목표).
키: 환경 변수 ELEVENLABS_API_KEY (음악 권한, 유료 요금제). 크레딧은 API 로 못 읽는다 — CREDITS_PER_MIN 은 한도 초과 메시지(80초 곡 = 549 크레딧, 2026-12-16)에서 잰 값.
"""
import argparse, json, os, re, subprocess, sys, time, urllib.error, urllib.request
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_sfx_eleven as fx  # noqa: E402

ROOT = fx.ROOT
PROMPTS = ROOT / "art/audio/music_prompts.json"
RAW = ROOT / "art/audio/raw/music"
OUT = ROOT / "art/audio/music"
REVIEW = ROOT / "art/build/music_review"
LOG = ROOT / "art/build/music_eleven_log.jsonl"
API = "https://api.elevenlabs.io/v1/music"
FORMATS = ["mp3_48000_192", "mp3_44100_128"]
CREDITS_PER_MIN = 412
## 반복 자리 찾기: 이름상 자리 ± 이만큼 (초), STFT 건너뛰기 (표본)
SEARCH_SEC = 0.3
HOP = 441
## 반복 끝 뒤에서 첫 주제 A 로 바꿔 굽는 길이 (마디) · 닮음을 재는 길이 (마디)
BLEND_BARS = 1
LEVEL_BARS = 2
LEVEL_MAX_DB = 8.0
MATCH_BARS = 2
## 빠르기 재기: 소리 시작 세기 창 (표본) · 이 마디 수 떨어진 자기상관 · 이름상 빠르기에서 ± 비율
ONSET_HOP = 220
BAR_SPAN = 8
TEMPO_SPREAD = 0.015
FILE_LUFS = -16.0
OGG_QUALITY = 6


def spec() -> dict:
    return json.loads(PROMPTS.read_text(encoding="utf-8"))


def bar_sec(t: dict) -> float:
    return 60.0 / float(t["bpm"]) * int(t.get("bar_beats", 4))


def plan_of(s: dict, t: dict) -> dict:
    """composition plan (v2 · v2.5): 구간마다 공통 스타일 + 박자 · 조 + 그 구간 스타일"""
    head = [f"{t['bpm']} BPM", t["key"]] + list(s["style"]) + list(t.get("mood", []))
    chunks = []
    for sec in t["sections"]:
        chunks.append({"text": f"[{sec['name']}]", "duration_ms": int(round(sec["bars"] * bar_sec(t) * 1000)),
                       "positive_styles": head + list(sec["styles"]), "negative_styles": list(s["avoid"]) + list(t.get("avoid", [])), "context_adherence": "high"})
    return {"chunks": chunks}


def takes_of(name: str) -> list[Path]:
    found = [p for p in RAW.glob(f"{name}_*.*") if re.fullmatch(rf"{re.escape(name)}_\d+\.(mp3|wav)", p.name)]
    return sorted(found, key=lambda p: int(p.stem.rsplit("_", 1)[1]))


def length_sec(t: dict) -> float:
    if t.get("kind") == "stinger":
        return float(t["sec"]) * int(t.get("takes", 1))
    return sum(sec["bars"] for sec in t["sections"]) * bar_sec(t)


def plan(names: list) -> None:
    s = spec()
    total = 0.0
    for name in names:
        t = s["tracks"][name]
        sec = length_sec(t)
        cost = 0.0 if takes_of(name) else sec / 60 * CREDITS_PER_MIN
        total += cost
        if t.get("kind") == "stinger":
            print(f"{name:10s} 짧은 연주 {t['sec']}초 × 후보 {t.get('takes', 1)} → 효과음 {t['sfx']}  약 {cost:5.0f} 크레딧")
            continue
        parts = " · ".join(f"{x['name']} {x['bars']}마디" for x in t["sections"])
        print(f"{name:10s} {t['bpm']}BPM {t['key']:8s} {sec:5.1f}초 (반복 {t['loop']['bars'] * bar_sec(t):.1f}초)  약 {cost:5.0f} 크레딧  [{parts}]")
    print(f"합계 약 {total:.0f} 크레딧 (1분 ≈ {CREDITS_PER_MIN}, 2026-12-16 잰 값)")


def generate(names: list, force: bool) -> int:
    if not os.environ.get("ELEVENLABS_API_KEY"):
        print("ELEVENLABS_API_KEY 가 없다")
        return 1
    s = spec()
    RAW.mkdir(parents=True, exist_ok=True)
    (ROOT / "art/audio/raw/.gdignore").touch()
    LOG.parent.mkdir(parents=True, exist_ok=True)
    formats = list(FORMATS)
    try:
        for name in names:
            if s["tracks"][name].get("source", "eleven") != "eleven":
                print(f"건너뜀 {name}: {s['tracks'][name]['source']} 에서 만든 곡 (다듬기만)")
                continue
            if force and takes_of(name):
                keep = RAW / "old" / time.strftime("%Y%m%d_%H%M%S")
                keep.mkdir(parents=True, exist_ok=True)
                for old in takes_of(name):
                    old.rename(keep / old.name)
            if takes_of(name):
                continue
            t = s["tracks"][name]
            if t.get("kind") == "stinger":
                body = {"prompt": t["prompt"], "music_length_ms": int(float(t["sec"]) * 1000), "model_id": s["model"], "force_instrumental": True}
            else:
                body = {"composition_plan": plan_of(s, t), "model_id": s["model"]}
            for n in range(1, int(t.get("takes", 1)) + 1):
                data, fmt, song = _call(body, formats)
                out = RAW / f"{name}_{n}.mp3"
                out.write_bytes(data)
                with open(LOG, "a", encoding="utf-8") as f:
                    f.write(json.dumps({"time": time.strftime("%Y-%m-%d %H:%M:%S"), "track": name, "take": n, "format": fmt, "song_id": song,
                                        "sec": round(length_sec(t), 2), "credits_est": round(length_sec(t) / 60 * CREDITS_PER_MIN), "body": body},
                                       ensure_ascii=False) + "\n")
                print(f"ok   {out.relative_to(ROOT).as_posix()}  ({fmt}, {len(data) // 1024}KB, song {song})", flush=True)
    except fx.Stop as e:
        print(f"멈춤: {e}")
        return 1
    return 0


def _call(body: dict, formats: list) -> tuple[bytes, str, str]:
    last = ""
    for wait in fx.RETRY_WAIT_SEC + [None]:
        req = urllib.request.Request(f"{API}?output_format={formats[0]}", data=json.dumps(body).encode("utf-8"), method="POST",
                                     headers={"xi-api-key": os.environ["ELEVENLABS_API_KEY"], "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=600) as r:
                return r.read(), formats[0], r.headers.get("song-id", "")
        except urllib.error.HTTPError as e:
            said = e.read().decode("utf-8", "replace")
            low = said.lower()
            if e.code in (401, 403) and ("permission" in low or "blocked" in low):
                raise fx.Stop(f"권한 · 차단 ({e.code}): {said[:300]}")
            if any(w in low for w in ("quota", "credit", "insufficient", "limit_exceeded")):
                raise fx.Stop(f"크레딧 · 한도 ({e.code}): {said[:300]}")
            if len(formats) > 1 and ("output_format" in low or "tier" in low or "subscription" in low or "plan" in low):
                print(f"  {formats[0]} 는 이 요금제에서 안 됨 → {formats[1]}", flush=True)
                formats.pop(0)
                continue
            if e.code not in (409, 429) and e.code < 500:
                raise fx.Stop(f"요청 실패 ({e.code}): {said[:500]}")
            last = f"{e.code} {said[:120]}"
        except (urllib.error.URLError, TimeoutError) as e:
            last = str(e)
        if wait is None:
            raise fx.Stop(f"계속 실패: {last}")
        print(f"  붐빔 ({last}) → {wait}초 뒤 다시", flush=True)
        time.sleep(wait)
    raise fx.Stop("다시 시도 끝")


def features(x: np.ndarray) -> np.ndarray:
    """10ms 마다 소리 모양: STFT 크기를 64 칸으로 묶고 로그"""
    mono = x.mean(axis=1)
    n = 2048
    frames = np.lib.stride_tricks.sliding_window_view(np.pad(mono, (n // 2, n // 2)), n)[::HOP] * np.hanning(n)
    mag = np.abs(np.fft.rfft(frames, axis=1))
    edges = np.unique(np.geomspace(2, mag.shape[1] - 1, 65).astype(int))
    bands = np.stack([mag[:, a:b].mean(axis=1) for a, b in zip(edges[:-1], edges[1:])], axis=1)
    return np.log1p(bands * 100)


def measured_bar(x: np.ndarray, t: dict) -> float:
    """실제 한 마디 길이 (초): 소리 시작 세기의 자기상관이 이름상 BAR_SPAN 마디 근처(± TEMPO_SPREAD)에서 가장 큰 곳 / BAR_SPAN"""
    mono = np.abs(x).mean(axis=1)
    hop = ONSET_HOP
    env = np.sqrt(np.convolve(mono ** 2, np.ones(hop) / hop, mode="same")[::hop])
    on = np.maximum(0.0, np.diff(env))
    on -= on.mean()
    nominal = bar_sec(t) * BAR_SPAN * fx.RATE / hop
    lags = range(int(nominal * (1 - TEMPO_SPREAD)), int(nominal * (1 + TEMPO_SPREAD)) + 1)
    best = max(lags, key=lambda k: float(np.dot(on[:-k], on[k:])) if k < len(on) else -1.0)
    return best * hop / fx.RATE / BAR_SPAN


def find_loop(x: np.ndarray, t: dict) -> tuple[int, int, float, float]:
    """반복 시작 · 끝 (표본) · 닮은 정도 · 잰 마디 길이(초). 길이는 잰 마디의 딱 loop.bars 마디,
    시작은 이름상 자리 ± SEARCH_SEC 에서 두 자리 뒤 MATCH_BARS 마디(둘 다 주제 A)의 소리 모양이 가장 닮은 곳 (끝 + 섞을 마디가 파일 안에 들어오는 것만)."""
    f = features(x)
    per = fx.RATE / HOP
    bar = measured_bar(x, t)
    loop = t["loop"]
    span = int(round(int(loop["bars"]) * bar * per))
    look = int(round(MATCH_BARS * bar * per))
    tail = int(round(BLEND_BARS * bar * per))
    mid = int(round((float(loop["start_sec"]) if "start_sec" in loop else int(loop["from_bar"]) * bar) * per))
    reach = int(SEARCH_SEC * per)
    best = (-1.0, 0)
    for s_i in range(max(0, mid - reach), mid + reach + 1):
        e_i = s_i + span
        if e_i + max(look, tail) >= len(f):
            break
        a, b = f[s_i:s_i + look].ravel(), f[e_i:e_i + look].ravel()
        score = float(((a - a.mean()) * (b - b.mean())).mean() / (a.std() * b.std() + 1e-9))
        if score > best[0]:
            best = (score, s_i)
    if best[0] < 0:
        raise SystemExit("반복 자리를 못 찾음: 파일이 '반복 끝 + 섞을 마디' 보다 짧다")
    start = best[1] * HOP
    return start, start + int(round(int(loop["bars"]) * bar * fx.RATE)), best[0], bar


def even_out(x: np.ndarray, bar: float, amount: float) -> np.ndarray:
    """구간마다 커졌다 작아졌다 하는 곡을 고르게: 두 마디 폭으로 잰 크기를 곡 전체 크기 쪽으로 amount (0~1) 만큼 당긴다.
    창이 두 마디라 북 한 번 한 번의 세기는 그대로 남는다 (지시문 `level`)."""
    span = int(round(LEVEL_BARS * bar * fx.RATE))
    hop = fx.RATE // 20
    power = (x ** 2).mean(axis=1)
    total = np.concatenate([[0.0], np.cumsum(power)])
    mids = np.arange(0, len(x), hop)
    lo, hi = np.maximum(0, mids - span // 2), np.minimum(len(x), mids + span // 2)
    level = 10 * np.log10((total[hi] - total[lo]) / np.maximum(1, hi - lo) + 1e-9)
    body = 10 * np.log10(power.mean() + 1e-9)
    gain = np.clip((body - level) * amount, -LEVEL_MAX_DB, LEVEL_MAX_DB)
    return x * (10 ** (np.interp(np.arange(len(x)), mids, gain) / 20))[:, None]


def bake(x: np.ndarray, start: int, end: int, blend: int) -> np.ndarray:
    """파일 = 처음 ~ 반복 끝 + blend. 반복 끝 뒤 blend 동안 (둘째 주제 A) 를 (첫 주제 A) 로 같은 힘으로 바꾼다
    → 파일 끝 다음에 start + blend 가 오면 원래 이어지던 소리"""
    y = x[:end + blend].copy()
    k = np.linspace(0.0, np.pi / 2, blend)[:, None]
    y[end:end + blend] = x[end:end + blend] * np.cos(k) + x[start:start + blend] * np.sin(k)
    return y


def process(names: list) -> int:
    s = spec()
    OUT.mkdir(parents=True, exist_ok=True)
    REVIEW.mkdir(parents=True, exist_ok=True)
    rows = []
    for name in names:
        t = s["tracks"][name]
        takes = takes_of(name)
        if not takes:
            print(f"원본 없음: {name}")
            continue
        if t.get("kind") == "stinger":
            _stinger(name, t, takes)
            continue
        x = fx.decode(takes[int(t.get("pick", 1)) - 1])
        start, end, score, bar = find_loop(x, t)
        blend = int(round(BLEND_BARS * bar * fx.RATE))
        if float(t.get("level", 0.0)) > 0.0:
            x = even_out(x, bar, float(t["level"]))
        y = bake(x, start, end, blend)
        y = y * 10 ** ((FILE_LUFS - fx.loudness(y)) / 20)
        y, cut = fx.limit(y)
        wav = REVIEW / f"{name}.wav"
        sf.write(str(wav), y, fx.RATE, subtype="PCM_16")
        ogg = OUT / f"{name}.ogg"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wav), "-c:a", "libvorbis", "-q:a", str(OGG_QUALITY), str(ogg)], check=True)
        _import_file(ogg, (start + blend) / fx.RATE, t)
        seam = np.concatenate([y, y[start + blend:], y[start + blend:start + blend + int(8 * fx.RATE)]])
        sf.write(str(REVIEW / f"{name}_seam.wav"), seam, fx.RATE, subtype="PCM_16")
        lufs = fx.loudness(y)
        rows.append((name, t, (start + blend) / fx.RATE, (end + blend) / fx.RATE, score, lufs))
        print(f"ok   {name:10s} 반복 {(start + blend) / fx.RATE:.3f}s → 파일 끝 {(end + blend) / fx.RATE:.3f}s ({(end - start) / fx.RATE:.1f}초 = {t['loop']['bars']}마디, 닮음 {score:.2f})  "
              f"{lufs:.1f} LUFS 리미터 {cut:.1f}dB  {ogg.stat().st_size // 1024}KB")
    _review_page(rows)
    return 0


def _stinger(name: str, t: dict, takes: list) -> None:
    """짧은 연주 → 효과음 파일 (art/audio/sfx/<sfx>.wav): 앞 정적 자르기 · 크기 · 리미터 · 끝 처리, 게임 안 크기는 mix_lu (효과음과 같은 다듬기)"""
    pick = int(t.get("pick", 1))
    for n, take in enumerate(takes, 1):
        y, _ = fx.trim(fx.highpass(fx.decode(take)), float(t["sec"]) + 1.0)
        y = y * 10 ** ((FILE_LUFS - fx.loudness(y)) / 20)
        y, _ = fx.limit(y)
        y = fx.clean_end(y)
        sf.write(str(REVIEW / f"{name}_{n}.wav"), y, fx.RATE, subtype="PCM_16")
        if n == pick:
            sf.write(str(fx.OUT / f"{t['sfx']}.wav"), y, fx.RATE, subtype="PCM_16")
            lufs = fx.loudness(y)
            fx._set_volume(t["sfx"], 0.0, fx.game_sounds(), {"mix_lu": t["mix_lu"]}, lufs)
        print(f"ok   {name:10s} 후보 {n}{' ★' if n == pick else ''}  {len(y) / fx.RATE:.2f}초  → 효과음 {t['sfx']}")


def _import_file(ogg: Path, loop_offset: float, t: dict) -> None:
    """Godot 가져오기 설정: 반복 켜고 intro 뒤부터 다시 (Godot 이 나머지를 채운다)"""
    text = ("[remap]\n\nimporter=\"oggvorbisstr\"\ntype=\"AudioStreamOggVorbis\"\n\n[params]\n\n"
            f"loop=true\nloop_offset={loop_offset:.4f}\nbpm={float(t['bpm'])}\nbeat_count=0\nbar_beats={int(t.get('bar_beats', 4))}\n")
    imp = Path(str(ogg) + ".import")
    if imp.exists():
        old = imp.read_text(encoding="utf-8")
        old = re.sub(r"(?m)^loop=.*$", "loop=true", old)
        old = re.sub(r"(?m)^loop_offset=.*$", f"loop_offset={loop_offset:.4f}", old)
        text = old
    imp.write_bytes(text.encode("utf-8"))


def _review_page(rows: list) -> None:
    cells = "".join(
        f"<tr><td><b>{n}</b><br><small>{t['bpm']}BPM · {t['key']} · {t['where']}</small></td>"
        f"<td><audio controls preload=none src='{n}.wav'></audio><br><small>게임 파일 (반복 {a:.2f}s → {b:.2f}s, 닮음 {sc:.2f}, {lu:.1f} LUFS)</small></td>"
        f"<td><audio controls preload=none src='{n}_seam.wav'></audio><br><small>이음매 듣기: 끝 → 반복 시작을 두 번 지남 ({b:.0f}초쯤 · {2 * b - a:.0f}초쯤)</small></td></tr>"
        for n, t, a, b, sc, lu in rows)
    page = ("<!doctype html><meta charset=utf-8><title>배경음악</title><style>body{background:#14161d;color:#eee;font:14px sans-serif}"
            "td{padding:10px;vertical-align:top;border-bottom:1px solid #333}audio{width:320px}small{color:#aaa}</style>"
            "<h2>배경음악 — 이음매에서 튀거나 박이 어긋나면 알려 주세요</h2><table>" + cells + "</table>")
    (REVIEW / "index.html").write_text(page, encoding="utf-8")
    print(f"듣기 페이지 → {(REVIEW / 'index.html').relative_to(ROOT).as_posix()}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["plan", "generate", "process"])
    ap.add_argument("names", nargs="*")
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    s = spec()
    names = a.names or [n for n, t in s["tracks"].items() if t.get("source", "eleven") == "eleven"]
    unknown = [n for n in names if n not in s["tracks"]]
    if unknown:
        sys.exit(f"지시문에 없는 곡: {unknown}")
    if a.cmd == "plan":
        plan(names)
        return
    sys.exit(generate(names, a.force) if a.cmd == "generate" else process(names))


if __name__ == "__main__":
    main()
