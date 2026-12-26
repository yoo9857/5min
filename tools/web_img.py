"""게임 그림 · 소리 → 웹사이트용 사본 (web/landing/img · web/landing/audio). 원본을 고치면 다시 돌린다.

사용: python tools/web_img.py            (있는 것은 원본이 더 새것일 때만 다시 만든다)
      python tools/web_img.py --force    (모두 다시)

사진은 AVIF(품질 52) + WebP 한 벌, 투명 그림은 WebP(품질 80) 로 줄이고, 화면 폭에 맞춰 크기를 여러 벌 만든다 (<picture> · srcset).
소리는 오프닝의 [소리 켜기] 용 — ffmpeg 로 앞부분만 잘라 MP3(모든 브라우저) 로.
"""
import argparse
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "web" / "landing"
# 홈페이지에 공개한 용사만 (web/landing/js/home.js 의 REVEALED 와 같게). 나머지 그림은 웹 폴더에 두지 않는다 — 주소로 미리 볼 수 있다
HEROES = ["knight", "swordsman", "mage", "frost_witch", "pyromancer", "priest"]

# (원본, 웹 경로 틀 {w}, 폭 목록, 투명 유지). 틀의 확장자가 형식이다 — 큰 사진은 AVIF(같은 화질에 40% 작다) + 옛 브라우저용 WebP 한 벌
JOBS: list[tuple[str, str, list[int], bool]] = []


def photo(src: str, web: str, widths: list[int], fallback: int) -> None:
    JOBS.append((src, web + "-{w}.avif", widths, False))
    JOBS.append((src, web + "-{w}.webp", [fallback], False))


# 첫 화면 (docs/WEB_LANDING.md 「첫 화면 키 비주얼」)
KV = "store/web_kv/final/"
photo(KV + "kv_wide.png", "img/kv/wide", [1280, 1920, 2880], 1920)
photo(KV + "kv_wide_ink.jpg", "img/kv/wide-ink", [1600], 1600)
photo(KV + "kv_tall.png", "img/kv/tall", [750, 1125, 1350], 900)
photo(KV + "kv_tall_ink.jpg", "img/kv/tall-ink", [900], 900)
# 아래 섹션 (store/web_kv/build_atlas.py 가 만든 것)
for k in range(6):
    photo(f"{KV}beat_{k}.png", f"img/atlas/beat-{k}", [960, 1440, 1920], 1440)
for m in ("story", "night"):
    photo(f"{KV}mode_{m}.png", f"img/atlas/mode-{m}", [750, 1200], 900)
JOBS += [(KV + "dial.png", "img/atlas/dial-{w}.webp", [560, 1000], True), (KV + "frame.png", "img/atlas/frame.webp", [0], True)]
JOBS += [(f"{KV}tower_{q}.png", f"img/atlas/tower-{q}-{{w}}.webp", [440, 800], True) for q in ("rune", "crystal", "weapon", "body", "base")]
JOBS += [(f"{KV}card_{c}.png", f"img/atlas/card-{c}-{{w}}.webp", [320, 560], True) for c in ("chain", "blast", "crit")]
JOBS.append((KV + "card_back.png", "img/atlas/card-back-{w}.webp", [320, 560], True))
for ch in ("forest", "pass", "isle", "castle"):
    photo(f"art/story/ch_{ch}.jpg", f"img/world/{ch}", [800], 800)
JOBS += [(f"art/gacha/circle_{r}.png", f"img/fx/circle-{r}-{{w}}.webp", [512], True) for r in ("outer", "mid", "core")]
JOBS += [(f"web/landing/img/shot-{s}.jpg", f"img/shots/{s}-{{w}}.webp", [360, 720], False) for s in ("battle", "story", "tower")]
# 금색 로고: 글자가 그림이라 언어마다 한 장 (js/i18n.js 가 언어를 바꿀 때 파일 이름의 -ko- 를 바꾼다)
JOBS.append(("art/app/logo_ko.png", "img/logo/logo-ko-{w}.webp", [480, 780], True))
JOBS += [(f"art/app/raw/logo_{l}.png", f"img/logo/logo-{l}-{{w}}.webp", [480, 780], True) for l in ("en", "ja", "zh")]
for hero in HEROES:
    photo(f"art/collection/{hero}.png", f"img/heroes/card-{hero}", [420, 840], 840)
    JOBS.append((f"art/collection/cards/{hero}.jpg", f"img/heroes/thumb-{hero}-{{w}}.webp", [204], False))

SOUNDS = [("art/audio/raw/music/lobby.ogg", "audio/theme.mp3", 40)]


def stale(src: Path, dst: Path, force: bool) -> bool:
    return force or not dst.exists() or dst.stat().st_mtime < src.stat().st_mtime


def image(src: Path, pattern: str, widths: list[int], alpha: bool, force: bool) -> int:
    made = 0
    im = Image.open(src)
    im = im.convert("RGBA" if alpha else "RGB")
    for w in widths:
        w = w or im.width  # 0 = 원래 크기
        dst = OUT / pattern.format(w=w).replace("-0.", ".")
        if not stale(src, dst, force):
            continue
        dst.parent.mkdir(parents=True, exist_ok=True)
        h = round(im.height * w / im.width)
        small = im.resize((w, h), Image.LANCZOS)
        if dst.suffix == ".avif":
            small.save(dst, "AVIF", quality=52, speed=3)
        else:
            small.save(dst, "WEBP", quality=80, method=6, **({"exact": False} if alpha else {}))
        made += 1
    return made


def sound(src: Path, rel: str, seconds: int, force: bool) -> int:
    dst = OUT / rel
    if not stale(src, dst, force):
        return 0
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg is None:
        print(f"ffmpeg 이 없어 {rel} 을 건너뜀")
        return 0
    dst.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-i", str(src), "-t", str(seconds),
                    "-af", f"afade=t=out:st={seconds - 3}:d=3", "-ac", "2", "-b:a", "96k", str(dst)], check=True)
    return 1


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true")
    force = ap.parse_args().force
    made = 0
    for src, pattern, widths, alpha in JOBS:
        path = ROOT / src
        if not path.exists():
            print(f"원본 없음: {src}")
            return 1
        made += image(path, pattern, widths, alpha, force)
    for src, rel, seconds in SOUNDS:
        made += sound(ROOT / src, rel, seconds, force)
    total = sum(p.stat().st_size for p in (OUT / "img").rglob("*") if p.suffix in (".webp", ".avif")) + sum(p.stat().st_size for p in (OUT / "audio").rglob("*") if p.is_file())
    print(f"새로 만든 것 {made}개 · 웹 그림 · 소리 전체 {total / 1e6:.1f}MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
