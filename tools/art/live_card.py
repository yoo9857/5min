"""살아 움직이는 도감 카드: 반복 GIF 를 프레임 시트로 펴고, 같은 구도의 정지 그림으로 카드 · 원화를 만든다 (캐릭터 탭 상세, game/app/pages/collection_art.gd).

  python tools/art/live_card.py <용사 id> <반복 GIF> <정지 그림(9:16)>

결과: art/collection/live/<id>.jpg (프레임 시트) · art/collection/cards/<id>.jpg (408×612) · art/collection/<id>.png (원화 보기)
      data/config/live_cards.json 의 그 용사 줄(칸 수 · 프레임 수 · 초당 장수). 새 그림이므로 뒤이어 godot --headless --path . --import
GIF 는 256색이라 점 무늬가 있다 → 약하게 지운다. 카드는 위에서부터 2:3 만 쓴다 (얼굴 · 무기가 위쪽에 있는 세로 그림 기준).
"""
import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageSequence

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "art/collection"
META = ROOT / "data/config/live_cards.json"
COLUMNS = 6
CARD = (408, 612)
FULL_WIDTH = 832


def main(hero: str, gif: str, still: str) -> None:
    anim = Image.open(gif)
    frames, gaps = [], []
    for f in ImageSequence.Iterator(anim):
        gaps.append(f.info.get("duration", 100))
        rgb = np.array(f.convert("RGB").crop((0, 0, f.width, f.width * 3 // 2)))
        frames.append(cv2.fastNlMeansDenoisingColored(rgb, None, 3, 7, 5, 15))
    h, w = frames[0].shape[:2]
    rows = -(-len(frames) // COLUMNS)
    sheet = np.zeros((h * rows, w * COLUMNS, 3), np.uint8)
    for i, f in enumerate(frames):
        y, x = i // COLUMNS * h, i % COLUMNS * w
        sheet[y:y + h, x:x + w] = f
    (ART / "live").mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet).save(ART / "live" / f"{hero}.jpg", quality=93)
    full = Image.open(still).convert("RGB")
    full.crop((0, 0, full.width, full.width * 3 // 2)).resize(CARD, Image.LANCZOS).save(ART / "cards" / f"{hero}.jpg", quality=94)
    full.resize((FULL_WIDTH, round(full.height * FULL_WIDTH / full.width)), Image.LANCZOS).save(ART / f"{hero}.png", optimize=True)
    meta = json.loads(META.read_text(encoding="utf-8")) if META.exists() else {
        "_comment": "살아 움직이는 도감 카드 (tools/art/live_card.py 가 쓴다). art/collection/live/<id>.jpg 시트의 가로 칸 수 · 프레임 수 · 초당 장수"}
    meta[hero] = {"columns": COLUMNS, "frames": len(frames), "fps": round(1000 / (sum(gaps) / len(gaps)), 2)}
    META.write_text(json.dumps(meta, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8", newline="\n")
    print(f"{hero}: {len(frames)}장 {w}x{h} → {sheet.shape[1]}x{sheet.shape[0]}, {meta[hero]['fps']} fps")


if __name__ == "__main__":
    main(*sys.argv[1:4])
