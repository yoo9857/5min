"""생성한 재질 그림을 이음새 없이 반복되게 만든다 (가장자리만 반 칸 밀린 자기 자신과 섞는다).
python tools/art/tile_texture.py <in.png> <out.png> [--size 1024] [--edge 0.10]

가운데는 원본 그대로 두고, 가장자리 띠(--edge, 한 변에 대한 비율)에서만 섞으므로 무늬가 거의 달라지지 않는다.
결과는 좌우 · 위아래 어느 쪽으로 이어 붙여도 맞는다. 전투 3D 그림이면 .import 의 compress/mode=2 를 확인한다 (lint battle-vram).
"""
import argparse, sys
import numpy as np
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")


def ramp(n, edge):
    """가운데 0, 양 끝 1 로 올라가는 가중치."""
    x = np.minimum(np.arange(n), n - 1 - np.arange(n)) / (n * edge)
    t = np.clip(1.0 - x, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src"); ap.add_argument("out")
    ap.add_argument("--size", type=int, default=1024)
    ap.add_argument("--edge", type=float, default=0.10)
    a = ap.parse_args()
    im = Image.open(a.src).convert("RGB")
    side = min(im.size)
    im = im.crop(((im.width - side) // 2, (im.height - side) // 2, (im.width + side) // 2, (im.height + side) // 2))
    img = np.asarray(im.resize((a.size, a.size), Image.LANCZOS)).astype(np.float32)
    h, w = img.shape[:2]
    moved = np.roll(img, (h // 2, w // 2), axis=(0, 1))
    mask = np.maximum(ramp(h, a.edge)[:, None], ramp(w, a.edge)[None, :])[..., None]
    out = img * (1 - mask) + moved * mask
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(a.out)
    seam = float(np.abs(out[:, 0] - out[:, -1]).mean() + np.abs(out[0] - out[-1]).mean()) / 2
    print(f"{a.out}  {a.size}x{a.size}  가장자리 차이 {seam:.1f} (원본 {float(np.abs(img[:, 0] - img[:, -1]).mean() + np.abs(img[0] - img[-1]).mean()) / 2:.1f})")


if __name__ == "__main__":
    main()
