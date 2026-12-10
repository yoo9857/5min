"""아이템 그림 오리기: 초록 배경 시트에서 아이템을 (줄 우선, 왼→오) 순서로 오려 <out_dir>/<id>.png 로 저장.

  python tools/art/cut_items.py art/weapons/raw/weapons.png art/weapons obsidian_greatsword starlight_staff
  python tools/art/cut_items.py <시트> <폴더> <id...> --rows 2 --size 512

작은 조각(반짝이 등)은 가장 가까운 아이템에 합친다. 결과는 가로세로 size 이하로 맞추고 가운데 정렬한 정사각형(투명 배경).
"""
import argparse, sys
from pathlib import Path
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
from slice_sprites import chroma_key  # noqa: E402
from gen_parts import components  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet")
    ap.add_argument("out_dir")
    ap.add_argument("ids", nargs="+")
    ap.add_argument("--rows", type=int, default=1)
    ap.add_argument("--size", type=int, default=512)
    a = ap.parse_args()
    out = ROOT / a.out_dir
    out.mkdir(parents=True, exist_ok=True)
    items = components(chroma_key(Image.open(ROOT / a.sheet), despill=True), len(a.ids), rows=a.rows)
    for pid, im in zip(a.ids, items):
        im = im.crop(im.getbbox())
        k = (a.size - 16) / max(im.size)
        im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
        canvas = Image.new("RGBA", (a.size, a.size), (0, 0, 0, 0))
        canvas.alpha_composite(im, ((a.size - im.width) // 2, (a.size - im.height) // 2))
        canvas.save(out / f"{pid}.png")
        print(f"{pid} → {(out / f'{pid}.png').relative_to(ROOT).as_posix()}")


if __name__ == "__main__":
    main()
