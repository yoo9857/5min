"""시공의 틈 너머로 보이는 다섯 시대 → art/fx/rift_worlds.png (이야기 지도 원화 art/story/ch_*.jpg 에서 오려 쓴다, 새로 그리지 않는다).

    python tools/art/gen_rift.py

칸 순서 = data/source/endless_rifts.csv 의 view: 0 언 폭포 · 1 얼음 굴 · 2 잿빛 성 · 3 큰 나무 · 4 눈 덮인 종탑.
칸 가장자리는 서로 스미지 않게 PAD 만큼 자기 그림을 늘려 두른다. 바꾸면 godot --headless --path . --import.
"""
import pathlib

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
CELL = (256, 384)
PAD = 4
# (원화, 가운데 x, 가운데 y, 오려 낼 높이)
VIEWS = [("ch_pass", 128, 400, 540), ("ch_pass", 905, 510, 450), ("ch_castle", 520, 165, 450), ("ch_forest", 900, 320, 430), ("ch_pass", 140, 790, 420)]


def view(name, cx, cy, h):
    art = Image.open(ROOT / "art/story" / f"{name}.jpg").convert("RGB")
    w = h * CELL[0] / CELL[1]
    x = min(max(cx - w / 2, 0), art.width - w)
    y = min(max(cy - h / 2, 0), art.height - h)
    inner = art.crop((round(x), round(y), round(x + w), round(y + h))).resize((CELL[0] - PAD * 2, CELL[1] - PAD * 2), Image.LANCZOS)
    cell = inner.resize(CELL)
    cell.paste(inner, (PAD, PAD))
    return cell


def main():
    sheet = Image.new("RGB", (CELL[0] * len(VIEWS), CELL[1]))
    for i, spec in enumerate(VIEWS):
        sheet.paste(view(*spec), (i * CELL[0], 0))
    out = ROOT / "art/fx/rift_worlds.png"
    sheet.save(out, optimize=True)
    print(out.relative_to(ROOT), sheet.size)


if __name__ == "__main__":
    main()
