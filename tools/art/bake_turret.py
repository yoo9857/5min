"""전투 HUD 의 망루 (가로 화면 설치 판의 양끝, game/ui/hud/build_castle.gd): 성벽 원화 art/ui/raw/battle/rampart.png 에서
왼쪽 망루만 오려 art/ui/battle/turret.png 로 굽는다 (이미 있는 그림의 재사용 — 새로 생성하지 않는다). 오른쪽 망루는 게임이 뒤집어 그린다.
    python tools/art/bake_turret.py
초록 배경은 색 거리로 지우고, 벽과 붙어 있던 오른쪽 옆면은 윤곽대로 자른 뒤 같은 굵기의 어두운 테를 다시 긋는다."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art/ui/raw/battle/rampart.png"
OUT = ROOT / "art/ui/battle/turret.png"
BOX = (56, 302, 256, 684)
OVER = 4
INK = (30, 20, 22)
# 벽 쪽 옆면의 윤곽 (원화 px): 총안 오른쪽 끝 → 허리 → 받침
SIDE = [(256, 300), (256, 380), (233, 390), (231, 404), (231, 452), (225, 461), (203, 475), (203, 586), (209, 592), (210, 611), (224, 620), (226, 684)]
STROKE = 5


def main() -> None:
    im = Image.open(SRC).convert("RGB")
    a = np.asarray(im, dtype=np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    excess = g - np.maximum(r, b)
    alpha = 1.0 - np.clip((excess - 18.0) / 110.0, 0.0, 1.0)
    clean = a.copy()
    clean[..., 1] = np.minimum(g, np.maximum(r, b) + 6.0)
    size = (im.width * OVER, im.height * OVER)
    cut = Image.new("L", size, 0)
    up = [(x * OVER, y * OVER) for x, y in SIDE]
    ImageDraw.Draw(cut).polygon([(0, 0), up[0], *up, (0, up[-1][1])], fill=255)
    line = Image.new("L", size, 0)
    ImageDraw.Draw(line).line(up[3:], fill=255, width=STROKE * OVER, joint="curve")
    cut = np.asarray(cut.resize(im.size, Image.LANCZOS), dtype=np.float32) / 255.0
    line = np.asarray(line.resize(im.size, Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.4)), dtype=np.float32) / 255.0
    line = (line * alpha)[..., None]
    rgb = clean * (1.0 - line) + np.array(INK, dtype=np.float32) * line
    out = np.dstack([rgb, np.maximum(alpha * cut, line[..., 0] * alpha) * 255.0])
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).crop(BOX).save(OUT, optimize=True)
    print(OUT, Image.open(OUT).size)


if __name__ == "__main__":
    main()
