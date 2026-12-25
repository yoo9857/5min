"""스팀 스크린샷을 상점에 올릴 순서로 모은다: 언어마다 evidence 에서 가장 새 사진을 골라 1920×1080 으로. 찍는 법은 docs/STEAM.md 4장.

  python tools/store/steam_screens.py     → store/steam/<언어>/screens/*.png + store/steam/screens_<언어>.jpg (한눈에 보기)
  전에 있던 사진은 evidence/steam_screens_old/<언어>/ 로 옮긴다. 빠진 장면이 있으면 그 언어는 건드리지 않고 종료 코드로 알린다.
"""
import shutil
import sys
from pathlib import Path
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
SIZE = (1920, 1080)
LANGS = ("ko", "en", "ja", "zh")
# 상점에 보이는 순서. 앞의 네 장이 가장 많이 보인다
ORDER = {
    "1_golem": "store_{lang}_*/04_boss.png",
    "2_dragon": "boss/steam_{lang}/hit_cross_2.png",
    "3_snow": "store_{lang}_*/09_frost.png",
    "4_cards": "store_{lang}_*/03_cards.png",
    "5_endless": "store_{lang}_*/07_endless.png",
    "6_tower": "store_{lang}_*/05_tower.png",
    "7_hero": "store_{lang}_*/08_enhance.png",
    "8_forest": "store_{lang}_*/02_fight.png",
}


def main() -> int:
    missing = 0
    for lang in LANGS:
        found = {name: max((ROOT / "evidence").glob(pattern.format(lang=lang)), key=lambda p: p.stat().st_mtime, default=None)
                 for name, pattern in ORDER.items()}
        lost = [name for name, path in found.items() if path is None]
        if lost:
            missing += len(lost)
            print(f"✗ {lang}: 없는 장면 {', '.join(lost)}")
            continue
        folder = ROOT / "store/steam" / lang / "screens"
        folder.mkdir(parents=True, exist_ok=True)
        old = ROOT / "evidence/steam_screens_old" / lang
        for path in folder.glob("*.png"):
            if path.stem not in ORDER:
                old.mkdir(parents=True, exist_ok=True)
                shutil.move(path, old / path.name)
        sheet = Image.new("RGB", (SIZE[0], SIZE[1] // 2 * 4))
        for i, (name, path) in enumerate(found.items()):
            img = Image.open(path).convert("RGB").resize(SIZE, Image.LANCZOS)
            img.save(folder / f"{name}.png")
            sheet.paste(img.resize((SIZE[0] // 2, SIZE[1] // 2), Image.LANCZOS), (i % 2 * SIZE[0] // 2, i // 2 * SIZE[1] // 2))
        sheet.save(ROOT / f"store/steam/screens_{lang}.jpg", quality=90)
        print(f"{lang} → {folder.relative_to(ROOT)} ({len(found)}장)")
    return missing


if __name__ == "__main__":
    sys.exit(main())
