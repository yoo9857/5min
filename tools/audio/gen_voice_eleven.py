"""용사 목소리 (말 없는 기합 · 피격 · 쓰러짐)를 ElevenLabs Voice Design 으로 만든다. 지시문 · 고른 목소리는 art/audio/voice_prompts.json,
규칙은 docs/SOUND.md 「온빛 소리」.

  python tools/audio/gen_voice_eleven.py plan                  # 글자 수 · 드는 크레딧만 (요청 없음)
  python tools/audio/gen_voice_eleven.py generate [용사...]    # 미리듣기가 없는 용사만 → art/audio/raw/voice/<용사>_<n>.wav|mp3 (--force 다시, 예전 것은 raw/voice/old/<시각>/)
  python tools/audio/gen_voice_eleven.py process [용사...]     # 목소리마다 마디를 잘라 재고, 고른 목소리(pick, 없으면 잰 값으로)를
                                                               #   art/audio/sfx/vo_<줄>_<용사>.wav (같은 줄이 둘이면 _2) + 듣기 페이지 art/build/voice_review/index.html

왜 Voice Design 인가: 효과음 생성(gen_sfx_eleven.py)은 지시문마다 다른 목소리가 나와 같은 용사의 기합과 비명이 다른 아이처럼 들린다.
Voice Design 은 한 목소리가 text 전체(마디 lines 개)를 읽은 미리듣기를 서로 다른 목소리로 여럿 준다 → 한 목소리를 골라 마디를 잘라 쓰면
같은 용사는 늘 같은 목소리다. 값은 text 글자 수만큼 한 번 (미리듣기 여럿을 한꺼번에). text 는 100~1000자.
마디 자르기: 10ms 크기가 가장 큰 곳보다 SPLITS 의 dB 아래인 정적이 그 초 넘게 이어지면 끊는다 → 마디 수가 lines 와 같아야 쓸 수 있는 목소리.
목소리 고르기: 마디 수가 맞는 것 중 기본음(YIN 중앙값)이 TARGET_HZ(나이 · 성별)에 가장 가까운 것. 귀로 고르면 pick 에 번호를 적고 process.
다듬기는 효과음과 같다 (gen_sfx_eleven: 70Hz 아래 자름 · 앞 정적 자름 · 크기 lufs · 리미터 · 끝 처리 · 같은 줄 후보는 작은 쪽에 맞춤 · mix_lu).
키: 환경 변수 ELEVENLABS_API_KEY. 생성 기록: art/build/voice_eleven_log.jsonl. 원본(raw)은 지우지 않는다.
"""
import argparse, base64, html, json, os, re, sys, time, urllib.error, urllib.request
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_sfx_eleven as fx  # noqa: E402

ROOT = fx.ROOT
PROMPTS = ROOT / "art/audio/voice_prompts.json"
RAW = ROOT / "art/audio/raw/voice"
REVIEW = ROOT / "art/build/voice_review"
LOG = ROOT / "art/build/voice_eleven_log.jsonl"
API = "https://api.elevenlabs.io/v1/text-to-voice/design"
FORMATS = ["pcm_44100", "mp3_44100_128"]
TEXT_RANGE = (100, 1000)
## 마디 자르기: 10ms 창, 가장 큰 곳보다 SPLIT_DB 아래면 정적 · MERGE_SEC 보다 짧은 정적은 이어 붙임
FRAME_SEC = 0.01
SPLIT_DB = -34.0
MERGE_SEC = 0.12
## 이보다 짧은 소리는 버림 · (가장 큰 곳보다 이만큼 작고, 이보다 짧으면) 숨소리로 보고 버림
MIN_PART_SEC = 0.07
BREATH = (-20.0, 0.25)
## 줄 사이 정적(고른 것 중 가장 짧은 것)이 줄 안 정적(남은 것 중 가장 긴 것)보다 이 배 넘게 길어야 확실히 나뉜 것
CLEAR_GAP = 1.2
## 한 줄이 그 줄 max_sec 의 이 배를 넘으면 잘못 나뉜 것
LONG_LINE = 1.4
## 두 자르기 방법의 끊는 자리가 이 안에서 같아야 믿는다 (초)
AGREE_SEC = 0.05
## 한 소리가 짧은 틈으로 둘로 쪼개져도 ("Tch!" = 혀 차는 소리 + 숨, 기합 앞 들숨) 줄 사이 정적이 줄 안 쉼보다 이 배 넘게 길면
## 정적만 보고 자른 것을 믿는다
STRONG_GAP = 2.0
PART_PRE_SEC = 0.02
PART_POST_SEC = 0.08
## 목소리 시작: 가장 큰 곳보다 이만큼 작은 데서부터 (그 앞 ONSET_PRE_SEC 만 남김)
ONSET_DB = -20.0
ONSET_PRE_SEC = 0.012
PREFIX = "vo_"


def spec() -> dict:
    return json.loads(PROMPTS.read_text(encoding="utf-8"))


def body_of(s: dict, hero: str) -> dict:
    h = s["heroes"][hero]
    return {"voice_description": h["voice"] + " " + s["style"], "text": h["text"], "model_id": s["model"],
            "seed": int(h["seed"]), "guidance_scale": float(h.get("guidance_scale", s.get("guidance_scale", 5))), "auto_generate_text": False}


def takes_of(hero: str) -> list[Path]:
    found = [p for p in RAW.glob(f"{hero}_*.*") if re.fullmatch(rf"{re.escape(hero)}_\d+\.(wav|mp3)", p.name)]
    return sorted(found, key=lambda p: int(p.stem.rsplit("_", 1)[1]))


def sound_names(s: dict, hero: str) -> list[tuple[str, list[int]]]:
    """(소리 이름, 그 줄의 마디 번호들) — 같은 줄이 둘이면 번갈아 트는 후보"""
    out: dict[str, list[int]] = {}
    for i, line in enumerate(s["lines"]):
        out.setdefault(f"{PREFIX}{line}_{hero}", []).append(i)
    return list(out.items())


def plan(heroes: list) -> None:
    s = spec()
    total = 0
    for hero in heroes:
        text = s["heroes"][hero]["text"]
        cost = 0 if takes_of(hero) else len(text)
        total += cost
        flag = "" if TEXT_RANGE[0] <= len(text) <= TEXT_RANGE[1] else f"  !! text 는 {TEXT_RANGE[0]}~{TEXT_RANGE[1]}자"
        print(f"{hero:12s} {s['heroes'][hero]['name']}  글자 {len(text):4d}  이번 {cost:5d} 크레딧{flag}")
    print(f"합계 약 {total} 크레딧 (미리듣기 글자 수만큼 한 번)")


def generate(heroes: list, force: bool) -> int:
    if not os.environ.get("ELEVENLABS_API_KEY"):
        print("ELEVENLABS_API_KEY 가 없다")
        return 1
    s = spec()
    bad = [h for h in heroes if not TEXT_RANGE[0] <= len(s["heroes"][h]["text"]) <= TEXT_RANGE[1]]
    if bad:
        print(f"text 길이가 {TEXT_RANGE} 밖: {bad}")
        return 1
    RAW.mkdir(parents=True, exist_ok=True)
    (RAW.parent / ".gdignore").touch()
    LOG.parent.mkdir(parents=True, exist_ok=True)
    formats = list(FORMATS)
    made = 0
    try:
        for hero in heroes:
            if force:
                keep = RAW / "old" / time.strftime("%Y%m%d_%H%M%S")
                keep.mkdir(parents=True, exist_ok=True)
                for old in takes_of(hero):
                    old.rename(keep / old.name)
            if takes_of(hero):
                continue
            body = body_of(s, hero)
            answer, fmt = _call(body, formats)
            for n, p in enumerate(answer.get("previews", []), 1):
                data = base64.b64decode(p["audio_base_64"])
                if fmt.startswith("pcm_"):
                    out = RAW / f"{hero}_{n}.wav"
                    sf.write(str(out), np.frombuffer(data, dtype="<i2"), int(fmt.split("_")[1]), subtype="PCM_16")
                else:
                    out = RAW / f"{hero}_{n}.mp3"
                    out.write_bytes(data)
                made += 1
                print(f"ok   {out.relative_to(ROOT).as_posix()}  ({fmt}, {p.get('duration_secs', 0):.1f}s)", flush=True)
            with open(LOG, "a", encoding="utf-8") as f:
                f.write(json.dumps({"time": time.strftime("%Y-%m-%d %H:%M:%S"), "hero": hero, "format": fmt, "credits_est": len(body["text"]),
                                    "previews": [{"id": p.get("generated_voice_id"), "sec": p.get("duration_secs")} for p in answer.get("previews", [])],
                                    "body": body}, ensure_ascii=False) + "\n")
    except fx.Stop as e:
        print(f"멈춤: {e}")
        print(f"받은 미리듣기 {made}개")
        return 1
    print(f"받은 미리듣기 {made}개")
    return 0


def _call(body: dict, formats: list) -> tuple[dict, str]:
    last = ""
    for wait in fx.RETRY_WAIT_SEC + [None]:
        req = urllib.request.Request(f"{API}?output_format={formats[0]}", data=json.dumps(body).encode("utf-8"), method="POST",
                                     headers={"xi-api-key": os.environ["ELEVENLABS_API_KEY"], "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=300) as r:
                return json.loads(r.read().decode("utf-8")), formats[0]
        except urllib.error.HTTPError as e:
            said = e.read().decode("utf-8", "replace")
            low = said.lower()
            if e.code in (401, 403) and "permission" in low:
                raise fx.Stop(f"키에 목소리 디자인 권한이 없다 ({e.code}): {said[:300]}")
            if any(w in low for w in ("quota", "credit", "insufficient")):
                raise fx.Stop(f"크레딧 · 한도 ({e.code}): {said[:300]}")
            if len(formats) > 1 and ("output_format" in low or "tier" in low or "subscription" in low or "plan" in low):
                print(f"  {formats[0]} 는 이 요금제에서 안 됨 → {formats[1]}", flush=True)
                formats.pop(0)
                continue
            if e.code not in (409, 429) and e.code < 500:
                raise fx.Stop(f"요청 실패 ({e.code}): {said[:400]}")
            last = f"{e.code} {said[:120]}"
        except (urllib.error.URLError, TimeoutError) as e:
            last = str(e)
        if wait is None:
            raise fx.Stop(f"계속 실패: {last}")
        print(f"  붐빔 ({last}) → {wait}초 뒤 다시", flush=True)
        time.sleep(wait)
    raise fx.Stop("다시 시도 끝")


def pieces_of(text: str) -> list[tuple[int, int]]:
    """text 의 줄마다 소리 덩어리 수 (최소, 최대): '...' · ',' 로 나뉜 말 조각 + '-' 로 이은 말은 둘로 들릴 수 있음"""
    out = []
    for line in [p for p in text.split("\n\n") if p.strip()]:
        spoken = re.sub(r"\[[^\]]*\]", " ", line)
        bits = [b for b in re.split(r"\.\.\.|,", spoken) if re.search(r"\w", b)]
        out.append((1, max(1, len(bits)) + spoken.count("-")))
    return out


def groupings(n: int, ranges: list[tuple[int, int]]) -> list[list[int]]:
    """덩어리 n 개를 순서대로 줄마다 ranges 안의 개수로 나누는 모든 방법 (줄마다 덩어리 수)"""
    if not ranges:
        return [[]] if n == 0 else []
    lo, hi = ranges[0]
    return [[k] + rest for k in range(lo, min(hi, n) + 1) for rest in groupings(n - k, ranges[1:])]


def parts_of(x: np.ndarray, limits: list[float], ranges: list[tuple[int, int]]) -> tuple[list[tuple[int, int]], float, str]:
    """줄 (시작, 끝 표본) · 나뉜 정도 · 안 되면 까닭. 한 줄 안에도 쉼이 있으므로 ("Nnngh... ahh...") 소리 덩어리를 찾은 뒤,
    줄마다 덩어리 수가 text 에 맞는 (ranges) 나눔 중 줄 사이 정적(가장 짧은 것)이 줄 안 쉼(가장 긴 것)보다 가장 많이 긴 것.
    나눔이 하나뿐이면 (덩어리 수가 딱 맞으면) 그것을 쓴다."""
    count = len(limits)
    mono = np.abs(x).max(axis=1)
    hop = int(FRAME_SEC * fx.RATE)
    frames = mono[: len(mono) // hop * hop].reshape(-1, hop)
    level = 20 * np.log10(np.maximum(np.sqrt((frames ** 2).mean(axis=1)), 1e-9))
    runs: list[list[int]] = []
    for i, v in enumerate(level > level.max() + SPLIT_DB):
        if not v:
            continue
        if runs and i - runs[-1][1] <= MERGE_SEC / FRAME_SEC:
            runs[-1][1] = i
        else:
            runs.append([i, i])
    keep = []
    for a, b in runs:
        sec = (b - a + 1) * FRAME_SEC
        if sec < MIN_PART_SEC or (level[a:b + 1].max() < level.max() + BREATH[0] and sec < BREATH[1]):
            continue
        keep.append((a, b))
    ways = groupings(len(keep), ranges)
    if not ways:
        return [], 0.0, f"소리 덩어리 {len(keep)}개가 지시문과 안 맞음"
    gaps = [keep[i + 1][0] - keep[i][1] for i in range(len(keep) - 1)]

    def clarity_of(sizes: list[int]) -> float:
        ends = list(np.cumsum(sizes)[:-1] - 1)
        between = [gaps[i] for i in ends]
        within = [g for i, g in enumerate(gaps) if i not in ends]
        return min(between) / max(within) if within else 9.0

    sizes = max(ways, key=clarity_of)
    clarity = clarity_of(sizes) if len(ways) > 1 else 9.0
    groups, start = [], 0
    for k in sizes:
        groups.append((keep[start][0] * hop, (keep[start + k - 1][1] + 1) * hop))
        start += k
    if clarity < CLEAR_GAP:
        return groups, clarity, f"줄 사이가 줄 안 쉼과 비슷함 ({clarity:.2f}배)"
    long = [i for i, (a, b) in enumerate(groups) if (b - a) / fx.RATE > limits[i] * LONG_LINE]
    if long:
        return groups, clarity, f"{long[0] + 1}번째 줄이 너무 김"
    return groups, clarity, ""


def measure(path: Path, limits: list[float], ranges: list[tuple[int, int]]) -> dict:
    """두 방법으로 자른다: 정적만 보고 (가장 긴 줄 사이 정적) · text 의 말 조각 수에 맞춰. 목소리가 웃음 · 숨 · 되풀이를 즉흥으로 넣으면
    둘이 갈린다 → 둘 다 되고 끊는 자리가 AGREE_SEC 안에서 같을 때만 믿는다 (귀로 확인 못 한 잘못 자른 소리가 게임에 들어가지 않게).
    단, 정적만 보고 자른 것이 STRONG_GAP 배 넘게 또렷하면 (한 소리가 짧은 틈으로 쪼개진 것) 그것을 믿는다."""
    x = fx.highpass(fx.decode(path))
    by_gap, clarity, why_gap = parts_of(x, limits, [(1, len(limits) * 2)] * len(limits))
    parts, _, why = parts_of(x, limits, ranges)
    near = int(AGREE_SEC * fx.RATE)
    if why and not why_gap and clarity >= STRONG_GAP:
        parts, why = by_gap, ""
    else:
        why = why or why_gap
        if not why and any(abs(p[0] - q[0]) > near or abs(p[1] - q[1]) > near for p, q in zip(by_gap, parts)):
            why = "두 자르기가 다름"
    f0 = np.concatenate([fx.pitch(x[a:b].mean(axis=1)) for a, b in parts]) if parts else np.zeros(0)
    voiced = f0[f0 > 0]
    return {"x": x, "parts": parts, "ok": not why, "why": why, "clarity": round(clarity, 2),
            "hz": round(float(np.median(voiced))) if voiced.size else 0, "secs": [round((b - a) / fx.RATE, 2) for a, b in parts]}


def chosen(h: dict, rows: list[dict]) -> int:
    """귀로 고른 pick, 없으면 줄이 가장 또렷이 나뉜 목소리"""
    if h.get("pick"):
        return int(h["pick"])
    usable = [i for i, r in enumerate(rows, 1) if r["ok"]]
    return max(usable, key=lambda i: rows[i - 1]["clarity"]) if usable else 0


def cut(x: np.ndarray, parts: list[tuple[int, int]], i: int) -> np.ndarray:
    a, b = parts[i]
    lo = parts[i - 1][1] if i > 0 else 0
    hi = parts[i + 1][0] if i + 1 < len(parts) else len(x)
    start = max(lo, a - int(PART_PRE_SEC * fx.RATE))
    end = min(hi, b + int(PART_POST_SEC * fx.RATE))
    return x[start:end]


def polish(y: np.ndarray, line: dict) -> tuple[np.ndarray, float]:
    """앞의 들숨 · 'H' 숨소리는 ONSET_DB 까지 잘라 목소리가 스킬 · 피격과 같은 순간에 들리게 (나머지는 효과음과 같은 다듬기)"""
    env = np.abs(y).max(axis=1)
    loud = np.nonzero(env > env.max() * 10 ** (ONSET_DB / 20))[0]
    if loud.size:
        y = y[max(0, int(loud[0] - ONSET_PRE_SEC * fx.RATE)):]
    y, _ = fx.trim(y, float(line["max_sec"]))
    now = fx.loudness(y)
    y = y * 10 ** ((float(line["lufs"]) - now) / 20)
    y, _ = fx.limit(y)
    y = fx.clean_end(y)
    return y, fx.loudness(y)


def ensure_entry(name: str, gap: float) -> None:
    """sfx.json 에 이 목소리 칸이 없으면 sounds 끝에 넣는다 (크기는 _set_volume 이 mix_lu 로)"""
    text = fx.SFX_SPEC.read_bytes().decode("utf-8")
    if f'"{name}"' in text:
        return
    end = text.rstrip().rfind("}", 0, len(text.rstrip()) - 1)
    head = text[:end].rstrip()
    entry = f',\n\t\t"{name}": {{ "volume_db": -10, "min_gap_sec": {gap}, "pitch_jitter": 0.0 }}\n\t'
    fx.SFX_SPEC.write_bytes((head + entry + text[end:]).encode("utf-8"))
    json.loads(fx.SFX_SPEC.read_text(encoding="utf-8"))


def drop_entry(name: str) -> None:
    """잘못 잘렸을지 모르는 목소리는 게임에 두지 않는다: 파일과 sfx.json 칸을 지운다 (Sfx 는 목록에 없는 목소리를 조용히 건너뜀)"""
    for old in fx.OUT.glob(f"{name}*.wav"):
        if re.fullmatch(rf"{re.escape(name)}(_\d+)?", old.stem):
            old.unlink()
            Path(str(old) + ".import").unlink(missing_ok=True)
    text = fx.SFX_SPEC.read_bytes().decode("utf-8")
    line = re.compile(rf'\n\t\t"{re.escape(name)}": \{{[^\n]*\}},?(?=\n)')
    if not line.search(text):
        return
    text = re.sub(r",(\n\t\}\n\}\s*)$", r"\1", line.sub("", text))
    json.loads(text)
    fx.SFX_SPEC.write_bytes(text.encode("utf-8"))


def process(heroes: list) -> int:
    s = spec()
    REVIEW.mkdir(parents=True, exist_ok=True)
    limits = [float(s["line_spec"][line]["max_sec"]) for line in s["lines"]]
    report: dict = {}
    failed = 0
    for hero in heroes:
        h = s["heroes"][hero]
        takes = takes_of(hero)
        if not takes:
            print(f"원본 없음: {hero}")
            continue
        ranges = pieces_of(h["text"])
        if len(ranges) != len(limits):
            print(f"!!   {hero:12s} text 의 줄 수 {len(ranges)} ≠ lines {len(limits)}")
            failed += 1
            continue
        rows = [measure(t, limits, ranges) for t in takes]
        for n, r in enumerate(rows, 1):
            y = r["x"]
            sf.write(str(REVIEW / f"{hero}_{n}.wav"), y / max(1.0, float(np.abs(y).max()) / fx.PEAK), fx.RATE, subtype="PCM_16")
            _wave_png(y, r["parts"], REVIEW / f"{hero}_{n}.png")
        pick = chosen(h, rows)
        report[hero] = {"pick": pick, "takes": [{k: r[k] for k in ("ok", "why", "clarity", "hz", "secs")} for r in rows]}
        line_text = " | ".join(f"{n}: {r['hz']}Hz 나뉨 {r['clarity']} {r['secs']} {r['why']}".rstrip() for n, r in enumerate(rows, 1))
        if pick == 0 or (not h.get("pick") and not rows[pick - 1]["ok"]):
            failed += 1
            for name, _ in sound_names(s, hero):
                drop_entry(name)
            print(f"!!   {hero:12s} 믿을 만하게 잘린 목소리가 없다 → 게임에서 뺌. 듣기 페이지에서 골라 pick 을 정하거나 text 를 고쳐 다시  {line_text}")
            continue
        r = rows[pick - 1]
        game = fx.game_sounds()
        for name, idx in sound_names(s, hero):
            line = s["line_spec"][name[len(PREFIX):].rsplit("_" + hero, 1)[0]]
            ensure_entry(name, float(line["min_gap_sec"]))
            game = fx.game_sounds()
            made = [polish(cut(r["x"], r["parts"], i), line) for i in idx]
            quietest = min(m[1] for m in made)
            for old in fx.OUT.glob(f"{name}*.wav"):
                if re.fullmatch(rf"{re.escape(name)}(_\d+)?", old.stem):
                    old.unlink()
            for k, (y, lu) in enumerate(made):
                dest = fx.OUT / (f"{name}.wav" if k == 0 else f"{name}_{k + 1}.wav")
                y = fx._stereo(y * 10 ** ((quietest - lu) / 20))
                sf.write(str(dest), y, fx.RATE, subtype="PCM_16")
                sf.write(str(REVIEW / dest.name), y, fx.RATE, subtype="PCM_16")
            fx._set_volume(name, 0.0, game, line, quietest)
        print(f"ok   {hero:12s} {h['name']} 목소리 {pick}  {line_text}")
    _review_page(s, report)
    return 1 if failed else 0


def _wave_png(y: np.ndarray, parts: list[tuple[int, int]], path: Path, w: int = 420, h: int = 60) -> None:
    from PIL import Image, ImageDraw
    im = Image.new("RGB", (w, h), (24, 26, 34))
    draw = ImageDraw.Draw(im)
    for a, b in parts:
        draw.rectangle([a * w // len(y), 0, b * w // len(y), h], fill=(40, 60, 52))
    mono = np.abs(y).max(axis=1)
    top = max(float(mono.max()), 1e-9)
    for i, c in enumerate(np.array_split(mono, w)):
        v = float(c.max()) / top if c.size else 0.0
        draw.line([(i, h / 2 - v * h / 2), (i, h / 2 + v * h / 2)], fill=(250, 190, 90))
    im.save(path)


def _review_page(s: dict, report: dict) -> None:
    saved = REVIEW / "report.json"
    merged = json.loads(saved.read_text(encoding="utf-8")) if saved.exists() else {}
    merged.update(report)
    saved.write_text(json.dumps(merged, ensure_ascii=False), encoding="utf-8")
    rows = []
    for hero, h in s["heroes"].items():
        r = merged.get(hero)
        if r is None:
            continue
        cells = [f"<td class=n><b>{html.escape(h['name'])}</b> {hero}<br><small>{html.escape(h['voice'])}</small></td>"]
        for n, t in enumerate(r["takes"], 1):
            star = " ★" if n == r["pick"] else ""
            cells.append(f"<td><b>목소리 {n}{star}</b><br><img src='{hero}_{n}.png'><br><audio controls preload=none src='{hero}_{n}.wav'></audio>"
                         f"<br><small>{t['hz']}Hz · 줄 사이 {t['clarity']}배 {html.escape(t['why'])}</small></td>")
        lines = []
        for name, idx in sound_names(s, hero):
            files = [name + ".wav"] + [f"{name}_{k + 1}.wav" for k in range(1, len(idx))]
            lines += [f"<div><small>{f[:-4]}</small><br><audio controls preload=none src='{f}'></audio></div>" for f in files if (REVIEW / f).exists()]
        cells.append("<td>" + "".join(lines) + "</td>")
        rows.append("<tr>" + "".join(cells) + "</tr>")
    page = ("<!doctype html><meta charset=utf-8><title>용사 목소리 고르기</title><style>body{background:#14161d;color:#eee;font:14px sans-serif}"
            "td{padding:8px;vertical-align:top;border-bottom:1px solid #333}td.n{width:220px}audio{width:240px;height:30px}img{display:block}"
            "small{color:#aaa}</style><h2>용사 목소리 — ★ = 게임에 들어간 목소리 (초록 칸 = 잘라 쓴 마디). 다른 번호가 좋으면 알려 주세요</h2>"
            "<p><small>마디 순서: " + " · ".join(s["lines"]) + "</small></p><table>" + "".join(rows) + "</table>")
    (REVIEW / "index.html").write_text(page, encoding="utf-8")
    print(f"듣기 페이지 → {(REVIEW / 'index.html').relative_to(ROOT).as_posix()}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["plan", "generate", "process"])
    ap.add_argument("heroes", nargs="*")
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    s = spec()
    heroes = a.heroes or list(s["heroes"])
    unknown = [h for h in heroes if h not in s["heroes"]]
    if unknown:
        sys.exit(f"지시문에 없는 용사: {unknown}")
    if a.cmd == "plan":
        plan(heroes)
        return
    sys.exit(generate(heroes, a.force) if a.cmd == "generate" else process(heroes))


if __name__ == "__main__":
    main()
