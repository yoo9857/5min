"""게임 그림 · 소리 → 웹사이트용 사본 (web/landing/img · web/landing/audio). 원본을 고치면 다시 돌린다.

사용: python tools/web_img.py            (있는 것은 원본이 더 새것일 때만 다시 만든다)
      python tools/web_img.py --force    (모두 다시)

WebP 로 줄이고(사진 품질 80 · 투명 그림은 alpha 유지), 화면 폭에 맞춰 크기를 두 벌 이상 만든다 (<img srcset>).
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
HEROES = ["knight", "swordsman", "mage", "frost_witch", "pyromancer", "priest",
          "paladin", "druid", "lancer", "assassin", "berserker", "warlock"]

# (원본, 웹 경로 틀 {w}, 폭 목록, 투명 유지)
JOBS: list[tuple[str, str, list[int], bool]] = [
    ("art/concept/opening_a.png", "img/key/key-a-{w}.webp", [640, 1024], False),
    ("art/concept/opening_b.png", "img/key/key-b-{w}.webp", [640, 1024], False),
    ("art/story/ch_forest.jpg", "img/world/forest-{w}.webp", [480, 800], False),
    ("art/story/ch_pass.jpg", "img/world/pass-{w}.webp", [480, 800], False),
    ("art/story/ch_castle.jpg", "img/world/castle-{w}.webp", [480, 800], False),
    ("art/gacha/circle_outer.png", "img/fx/circle-outer-{w}.webp", [512, 900], True),
    ("art/gacha/circle_mid.png", "img/fx/circle-mid-{w}.webp", [512, 900], True),
    ("art/gacha/circle_core.png", "img/fx/circle-core-{w}.webp", [512, 900], True),
    ("art/gacha/spark_star.png", "img/fx/spark-star-{w}.webp", [64], True),
    ("art/skills/special/phoenix_descent.png", "img/fx/phoenix-{w}.webp", [512], True),
    ("art/gacha/summon_bg.jpg", "img/fx/summon-bg-{w}.webp", [800], False),
    ("art/gacha/card_back.png", "img/fx/card-back-{w}.webp", [240], True),
    ("web/landing/img/shot-battle.jpg", "img/shots/battle-{w}.webp", [360, 720], False),
    ("web/landing/img/shot-story.jpg", "img/shots/story-{w}.webp", [360, 720], False),
    ("web/landing/img/shot-tower.jpg", "img/shots/tower-{w}.webp", [360, 720], False),
]
JOBS.append(("art/app/logo_ko.png", "img/logo/logo-ko-{w}.webp", [480, 780], True))
# 게임 UI 테두리 (art/ui/kit · kit_battle, 9칸 늘이기 — 여백은 각 kit.json). 웹은 원래 크기 그대로 (border-image 가 늘인다)
for name in ["panel", "button", "button_pressed", "button_dark", "button_dark_pressed", "chip", "chip_active", "tab_cell", "tab_cell_active"]:
    JOBS.append((f"art/ui/kit/{name}.png", f"img/ui/{name}.webp", [0], True))
for name in ["map_frame", "ribbon", "card", "dialog", "pill", "plate"]:
    JOBS.append((f"art/ui/kit_battle/{name}.png", f"img/ui/b_{name}.webp", [0], True))
for hero in HEROES:
    JOBS.append((f"art/collection/{hero}.png", f"img/heroes/card-{hero}-{{w}}.webp", [420, 840], False))
    JOBS.append((f"art/collection/cards/{hero}.jpg", f"img/heroes/thumb-{hero}-{{w}}.webp", [204], False))

SOUNDS = [("art/audio/music/lobby.ogg", "audio/theme.mp3", 40)]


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
        im.resize((w, h), Image.LANCZOS).save(dst, "WEBP", quality=80, method=6, **({"exact": False} if alpha else {}))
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
    total = sum(p.stat().st_size for p in (OUT / "img").rglob("*.webp")) + sum(p.stat().st_size for p in (OUT / "audio").rglob("*") if p.is_file())
    print(f"새로 만든 것 {made}개 · 웹 그림 · 소리 전체 {total / 1e6:.1f}MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
