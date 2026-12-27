"""App Store 그림에 쓸 게임 그림을 오려 art/build/appstore/ 에 둔다 (초록 배경을 걷고, 작은 그림은 또렷하게 키운다). appstore_shots.py 가 부른다."""
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/build/appstore"
RAW = ROOT / "art/sprites/raw"
HEROES = ("archivist", "assassin", "bellkeeper", "berserker", "druid", "frost_witch", "knight", "lancer", "paladin", "priest", "pyromancer", "warlock")
SWORDSMAN = {"swordsman": "gen_00", "swordsman_run": "gen_02", "swordsman_lunge": "gen_05", "swordsman_swing": "gen_07", "swordsman_cheer": "gen_pose"}


def key(path: Path) -> Image.Image:
    """초록 배경 → 투명. 잎사귀의 초록(드루이드)은 남긴다: 배경은 다른 두 색보다 훨씬 초록이다"""
    img = Image.open(path).convert("RGB")
    r, g, b = img.split()
    other = ImageChops.lighter(r, b)
    much = ImageChops.subtract(g, other)
    alpha = much.point(lambda v: 255 if v < 70 else 0 if v > 170 else int(255 * (170 - v) / 100))
    edge = alpha.filter(ImageFilter.MinFilter(5)).point(lambda v: 255 if v < 250 else 0)
    calm = Image.merge("RGB", (r, Image.composite(ImageChops.darker(g, other), g, edge), b))
    calm.putalpha(alpha.filter(ImageFilter.GaussianBlur(0.6)))
    return trim(calm)


def plug(img: Image.Image, color=(64, 38, 24)) -> Image.Image:
    """무기를 쥐던 주먹의 구멍을 장갑 빛으로 메운다: 바깥과 이어지지 않은 투명한 곳"""
    board = Image.new("L", (img.width + 2, img.height + 2), 0)
    board.paste(img.getchannel("A").point(lambda v: 255 if v > 200 else 0), (1, 1))
    ImageDraw.floodfill(board, (0, 0), 128)
    hole = board.crop((1, 1, img.width + 1, img.height + 1)).point(lambda v: 255 if v == 0 else 0).filter(ImageFilter.MaxFilter(5))
    out = Image.new("RGBA", img.size)
    out.paste(Image.new("RGBA", img.size, (*color, 255)), (0, 0), hole)
    out.alpha_composite(img)
    return out


def trim(img: Image.Image) -> Image.Image:
    box = img.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    return img.crop(box) if box else img


def grow(img: Image.Image, times: float) -> Image.Image:
    big = img.resize((round(img.width * times), round(img.height * times)), Image.LANCZOS)
    sharp = big.filter(ImageFilter.UnsharpMask(radius=times * 1.1, percent=110, threshold=2))
    sharp.putalpha(big.getchannel("A").point(lambda v: max(0, min(255, round((v - 128) * times * 0.8 + 128)))))
    return sharp


def hold(body: Image.Image, weapon: Path, grip: tuple, at: tuple, turn: float, size: float, pad: int = 900) -> Image.Image:
    """무기의 손잡이(grip, 비율)를 몸의 손(at, 비율)에 맞춰 뒤에 끼운다"""
    art = trim(Image.open(weapon).convert("RGBA"))
    art = grow(art, size * body.height / art.height)
    board = Image.new("RGBA", (art.width * 3, art.height * 3))
    pin = (board.width // 2, board.height // 2)
    board.alpha_composite(art, (pin[0] - round(art.width * grip[0]), pin[1] - round(art.height * grip[1])))
    board = board.rotate(turn, Image.BICUBIC)
    out = Image.new("RGBA", (body.width + pad * 2, body.height + pad * 2))
    hand = (pad + round(body.width * at[0]), pad + round(body.height * at[1]))
    out.paste(board, (hand[0] - pin[0], hand[1] - pin[1]), board)
    out.alpha_composite(body, (pad, pad))
    return trim(out)


def dragon() -> Image.Image:
    """밝은 회색 배경 위의 잿불룡: 바깥에서 이어진 회색만 걷는다"""
    img = Image.open(ROOT / "art/raid/raw/_dragon.png").convert("RGB")
    mark = img.copy()
    for spot in ((2, 2), (img.width - 3, 2), (2, img.height - 3), (img.width - 3, img.height - 3), (img.width // 2, 4)):
        ImageDraw.floodfill(mark, spot, (255, 0, 255), thresh=42)
    r, g, b = mark.split()
    hole = ImageChops.darker(ImageChops.darker(r.point(lambda v: 255 if v == 255 else 0), b.point(lambda v: 255 if v == 255 else 0)), g.point(lambda v: 255 if v == 0 else 0))
    img.putalpha(ImageChops.invert(hole).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8)))
    return trim(img)


def golem(cell: tuple) -> Image.Image:
    sheet = Image.open(ROOT / "art/sprites/golem_boss" / cell[0]).convert("RGBA")
    return grow(trim(sheet.crop(cell[1])), 3.0)


def run() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for hero in HEROES:
        key(RAW / f"portrait_{hero}.png").save(OUT / f"{hero}.png")
    for name, source in SWORDSMAN.items():
        plug(key(RAW / f"swordsman_body/{source}.png")).save(OUT / f"{name}.png")
    key(RAW / "mage_body/gen_00.png").save(OUT / "mage.png")
    dragon().save(OUT / "dragon.png")
    golem(("moves_hd_1.png", (1240, 2630, 1650, 2988))).save(OUT / "golem_punch.png")
    for rune in ("rune_comet", "rune_blast", "rune_wing"):
        grow(trim(Image.open(ROOT / f"art/parts/{rune}.png").convert("RGBA")), 3.0).save(OUT / f"{rune}.png")
    for part in ("base_amethyst", "body_lion", "weapon_roar_se"):
        grow(trim(Image.open(ROOT / f"art/parts/{part}.png").convert("RGBA")), 2.0).save(OUT / f"{part}.png")
    lunge = Image.open(OUT / "swordsman_lunge.png")
    hold(lunge, ROOT / "art/weapons/held/royal_blade.png", (0.5, 0.83), (0.945, 0.505), -58, 0.92).save(OUT / "swordsman_blade.png")
    swing = Image.open(OUT / "swordsman_run.png")
    hold(swing, ROOT / "art/weapons/held/royal_blade.png", (0.5, 0.83), (0.925, 0.66), -38, 0.74).save(OUT / "swordsman_dash.png")
