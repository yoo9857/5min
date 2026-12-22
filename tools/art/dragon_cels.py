"""손그림 용(종을 삼킨 용)의 원화(초록 배경) → 게임용 컷.  art/build/dragon/<원화>.png → art/sprites/raid_dragon/<컷>.png

  python tools/art/dragon_cels.py perch=design_b [herald=herald_a ...]

오리기는 slice_sprites.chroma_key (이 시트의 실제 배경색과 가까운 색만 지움). 컷마다 여백을 잘라 긴 변 SIDE 픽셀로 맞춘다.
컷의 발 · 가슴 종 · 입 자리는 art/sprites/raid_dragon/raid_dragon.json 에 손으로 적는다 (그림 안 0~1).
"""
import sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from slice_sprites import chroma_key

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "build" / "dragon"
OUT = ROOT / "art" / "sprites" / "raid_dragon"
SIDE = 1024
PAD = 8


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for pair in sys.argv[1:]:
        cel, source = pair.split("=")
        art = chroma_key(Image.open(SRC / f"{source}.png"), despill=True)
        box = art.getchannel("A").point(lambda a: 255 if a > 24 else 0).getbbox()
        art = art.crop((max(0, box[0] - PAD), max(0, box[1] - PAD), min(art.width, box[2] + PAD), min(art.height, box[3] + PAD)))
        k = SIDE / max(art.size)
        if k < 1.0:
            art = art.resize((round(art.width * k), round(art.height * k)), Image.LANCZOS)
        art.save(OUT / f"{cel}.png")
        print(f"ok   {cel}.png  {art.size[0]}x{art.size[1]}  <- {source}.png")


if __name__ == "__main__":
    main()
