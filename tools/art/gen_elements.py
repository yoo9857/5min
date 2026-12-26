"""속성 메달 · 속성표 판 · 상관관계도 (docs/DESIGN_ELEMENTS.md). 지시문은 art/elements/prompts.json.

  python tools/art/gen_elements.py process   # raw/medals.png → art/elements/<id>.png, raw/board.png → board.jpg, raw/card.png → card.png
  python tools/art/gen_elements.py map       # 표(elements · hides · monsters …)를 읽어 상관관계도 두 장 → docs/img/elements_map.png · armor_map.png

새 속성: 메달 그림 한 장을 raw/<id>.png (초록 배경, 메달 하나)로 두고 process — 한 장짜리가 있으면 시트의 것보다 먼저 쓴다 (지시문 = prompts.json more).
"""
import csv, json, math, sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
sys.path.insert(0, str(Path(__file__).parent))
import gen_skills as sheet  # noqa: E402
from gen_ui import despill_edge  # noqa: E402

ROOT = sheet.ROOT
DIR = ROOT / "art/elements"
RAW = DIR / "raw"
SOURCE = ROOT / "data/source"
MAPS = ROOT / "docs/img"
MEDAL = 256
SHEET_ROWS = 3
FINE = 3
NAVY, DEEP, GOLD, PAPER, INK = (24, 31, 66), (15, 20, 44), (222, 178, 92), (244, 232, 205), (62, 45, 32)
STRIKES = ("pierce", "slash", "crush", "magic")


def rows(name: str) -> list[dict]:
    with open(SOURCE / f"{name}.csv", encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(line for line in f if not line.startswith("#")))


def words() -> dict:
    with open(SOURCE / "texts.csv", encoding="utf-8-sig", newline="") as f:
        return {r[0]: r[1] for r in csv.reader(f) if len(r) > 1}


def process() -> int:
    order = json.loads((DIR / "prompts.json").read_text(encoding="utf-8"))["order"]
    sheet.ROWS = SHEET_ROWS
    cut = dict(zip(order, sheet.medals(despill_edge(sheet.key_border(Image.open(RAW / "medals.png"))), len(order))))
    bad = 0
    for row in rows("elements"):
        eid = row["id"]
        if (RAW / f"{eid}.png").exists():
            sheet.ROWS = 1
            cut[eid] = sheet.medals(despill_edge(sheet.key_border(Image.open(RAW / f"{eid}.png"))), 1)[0]
        if eid not in cut:
            print(f"메달 없음: {eid}")
            bad += 1
            continue
        out = DIR / f"{eid}.png"
        sheet.square(cut[eid], MEDAL).save(out)
        sheet.mipmapped(out)
    Image.open(RAW / "board.png").convert("RGB").save(DIR / "board.jpg", quality=92)
    if (RAW / "card.png").exists():
        card = despill_edge(sheet.key_border(Image.open(RAW / "card.png")))
        card.crop(card.getbbox()).save(DIR / "card.png")
    print("게임에 넣기: godot --headless --path . --import")
    return 1 if bad else 0


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(ROOT / "art/fonts/Jua-Regular.ttf"), size)


def put(im: Image.Image, path: Path, box: tuple[int, int, int, int]) -> None:
    """box = 가운데 x, 가운데 y, 너비, 높이"""
    if not path.exists():
        return
    pic = Image.open(path).convert("RGBA")
    pic = pic.crop(pic.getbbox())
    pic.thumbnail((box[2], box[3]), Image.LANCZOS)
    im.alpha_composite(pic, (round(box[0] - pic.width / 2), round(box[1] - pic.height / 2)))


def foe_picture(fid: str, frost: bool) -> Path:
    kin = "castle/" if frost and (ROOT / "art/sprites/castle" / fid).is_dir() else "frost/" if frost else ""
    return ROOT / "art/sprites" / kin / fid / "frame_00.png"


def curve(a: tuple, c: tuple, b: tuple, n: int = 60) -> list[tuple]:
    return [((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * c[0] + t * t * b[0], (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * c[1] + t * t * b[1])
            for t in (i / n for i in range(n + 1))]


def arrow(d: ImageDraw.ImageDraw, pts: list, color: tuple, width: int, both: bool) -> None:
    """d 는 FINE 배 큰 그림 — 줄여 붙여 가장자리가 매끈하다"""
    pts, width = [(x * FINE, y * FINE) for x, y in pts], width * FINE
    trim = 4
    body = pts[trim if both else 0:-trim]
    d.line(body, fill=color, width=width, joint="curve")
    for tip, back in [(pts[-1], pts[-7])] + ([(pts[0], pts[6])] if both else []):
        ang = math.atan2(tip[1] - back[1], tip[0] - back[0])
        size = max(width * 2.5, 34 * FINE)
        head = [tip] + [(tip[0] - size * math.cos(ang + s * 0.48), tip[1] - size * math.sin(ang + s * 0.48)) for s in (-1, 1)]
        d.polygon(head, fill=color)


def rgb(text: str) -> tuple:
    return tuple(int(text[i:i + 2], 16) for i in (1, 3, 5))


def element_map() -> None:
    elements = sorted(rows("elements"), key=lambda r: int(r["order"]))
    t = words()
    name = {e["id"]: t[f"element.{e['id']}.name"] for e in elements}
    beats = {e["id"]: e["beats"].split(";") for e in elements}
    color = {e["id"]: rgb(e["color"]) for e in elements}
    foes = {e["id"]: [] for e in elements}
    for r in rows("monsters"):
        foes[r["element"]].append((r["id"], False))
    for r in rows("frost_foes"):
        foes[r["element"]].append((r["id"], True))
    x0, y0, w, h, gap = 1790, 60, 770, 300, 16
    im = Image.new("RGBA", (3400, y0 * 2 + math.ceil(len(elements) / 2) * (h + gap) - gap), NAVY + (255,))
    d = ImageDraw.Draw(im)
    d.text((880, 74), "속성 상관관계도", font=font(92), fill=GOLD, anchor="mm")
    d.text((880, 154), "화살표가 가리키는 쪽이 져요 (화살표 색 = 이기는 속성)", font=font(42), fill=PAPER, anchor="mm")
    mid, ring = (880, im.height // 2 + 90), 640
    at = {}
    for i, e in enumerate(elements):
        ang = -math.pi / 2 + math.tau * i / len(elements)
        at[e["id"]] = (mid[0] + ring * math.cos(ang), mid[1] + ring * math.sin(ang))
    d.ellipse([mid[0] - ring, mid[1] - ring, mid[0] + ring, mid[1] + ring], outline=(60, 72, 122), width=4)
    lines = Image.new("RGBA", (1760 * FINE, im.height * FINE), color["shade"] + (0,))
    pen = ImageDraw.Draw(lines)
    done = set()
    for a in name:
        for b in beats[a]:
            if (b, a) in done:
                continue
            done.add((a, b))
            both = a in beats[b]
            pa, pb = at[a], at[b]
            near = math.dist(pa, pb) < ring * 0.7
            pull = -0.03 if near else 0.34
            ctrl = tuple((pa[k] + pb[k]) / 2 + (mid[k] - (pa[k] + pb[k]) / 2) * pull for k in (0, 1))
            pts = curve(pa, ctrl, pb, 120)
            pts = [p for p in pts if math.dist(p, pa) > 112 and math.dist(p, pb) > 114]
            arrow(pen, pts, GOLD if both else color[a], 15 if near else 9, both)
    im.alpha_composite(lines.resize((lines.width // FINE, lines.height // FINE), Image.LANCZOS))
    for eid, p in at.items():
        put(im, DIR / f"{eid}.png", (*p, 214, 214))
        out = tuple(mid[k] + (p[k] - mid[k]) * (1.0 + 152 / ring) for k in (0, 1))
        d.text(out, name[eid], font=font(50), fill=PAPER, anchor="mm", stroke_width=8, stroke_fill=DEEP)
    for i, e in enumerate(elements):
        x, y = x0 + (i % 2) * (w + gap), y0 + (i // 2) * (h + gap)
        eid = e["id"]
        d.rounded_rectangle([x, y, x + w, y + h], 26, fill=DEEP, outline=color[eid], width=5)
        put(im, DIR / f"{eid}.png", (x + 92, y + 90, 150, 150))
        d.text((x + 92, y + 192), name[eid], font=font(46), fill=color[eid], anchor="mm")
        for k, b in enumerate(beats[eid]):
            cx = x + 200
            cy = y + 44 + k * 68
            d.text((cx, cy), "강해요" if k == 0 else "", font=font(32), fill=(150, 226, 140), anchor="lm")
            put(im, DIR / f"{b}.png", (cx + 134, cy, 64, 64))
            d.text((cx + 178, cy), f"{name[b]} - {t[f'element.{eid}.over.{b}']}", font=font(36), fill=PAPER, anchor="lm")
        lose = [o for o in name if eid in beats[o]]
        cy = y + 180
        d.text((x + 200, cy), "약해요", font=font(32), fill=(255, 140, 126), anchor="lm")
        for k, o in enumerate(lose):
            put(im, DIR / f"{o}.png", (x + 334 + k * 200, cy, 64, 64))
            d.text((x + 378 + k * 200, cy), name[o], font=font(36), fill=PAPER, anchor="lm")
        d.text((x + 200, y + 254), "몬스터", font=font(28), fill=(150, 160, 200), anchor="lm")
        for k, (fid, frost) in enumerate(foes[eid]):
            put(im, foe_picture(fid, frost), (x + 334 + k * 92, y + 254, 84, 70))
        if not foes[eid]:
            d.text((x + 302, y + 254), "다음 챕터에서 만나요", font=font(30), fill=(150, 160, 200), anchor="lm")
    save(im, "elements_map.png")


def armor_map() -> None:
    hides = sorted(rows("hides"), key=lambda r: int(r["order"]))
    t = words()
    who = {"pierce": ["tower_arrow"], "slash": [], "crush": ["tower_cannon"], "magic": ["tower_laser"]}
    arms = {s: [r["name"] for r in rows("weapon_types") if r["strike"] == s] for s in STRIKES}
    foes = {h["id"]: [(r["id"], False) for r in rows("monsters") if r["hide"] == h["id"]] + [(r["id"], True) for r in rows("frost_foes") if r["hide"] == h["id"]] for h in hides}
    left, top, cw, rh = 1330, 420, 400, 260
    im = Image.new("RGBA", (left + cw * 4 + 70, top + rh * len(hides) + 130), NAVY + (255,))
    d = ImageDraw.Draw(im)
    d.text((70, 100), "장갑 상관관계도", font=font(92), fill=GOLD, anchor="lm")
    d.text((70, 190), "몸이 얼마나 단단한가, 무엇으로 때리는가", font=font(44), fill=PAPER, anchor="lm")
    for c, s in enumerate(STRIKES):
        x = left + cw * c + cw / 2
        for pic in who[s]:
            put(im, ROOT / "art/sprites" / pic / "frame_00.png", (x, 120, 200, 190))
        if s == "slash":
            put(im, ROOT / "art/weapons/training_sword.png", (x, 120, 190, 190))
        d.text((x, 262), t[f"strike.{s}"], font=font(60), fill=GOLD, anchor="mm")
        label = {"pierce": "화살 타워", "crush": "캐논 타워", "magic": "레이저 타워"}.get(s, "")
        d.text((x, 322), label or "용사만", font=font(34), fill=PAPER, anchor="mm")
        d.text((x, 368), "용사: " + ", ".join(arms[s]), font=font(34), fill=(170, 182, 222), anchor="mm")
    for r, h in enumerate(hides):
        y = top + rh * r
        tone = rgb(h["color"])
        d.rounded_rectangle([50, y + 8, left - 20, y + rh - 8], 26, fill=DEEP, outline=tone, width=5)
        d.text((86, y + 62), t[f"hide.{h['id']}.name"], font=font(56), fill=tone, anchor="lm")
        step = min(150, (left - 140) // max(1, len(foes[h["id"]])))
        for k, (fid, frost) in enumerate(foes[h["id"]]):
            put(im, foe_picture(fid, frost), (100 + step // 2 + k * step, y + 168, step - 8, 146))
        for c, s in enumerate(STRIKES):
            v = float(h[s])
            x = left + cw * c
            fill, ink, say = ((46, 118, 74), (214, 255, 208), "잘 통해요") if v > 1.05 else ((126, 46, 50), (255, 214, 206), "안 통해요") if v < 0.95 else ((52, 62, 104), PAPER, "보통")
            d.rounded_rectangle([x + 8, y + 8, x + cw - 8, y + rh - 8], 26, fill=fill)
            d.text((x + cw / 2, y + 106), f"x{v:g}", font=font(92), fill=ink, anchor="mm")
            d.text((x + cw / 2, y + 194), say, font=font(40), fill=ink, anchor="mm")
    d.text((70, im.height - 60), "최종 피해 = 공격력 x 장갑 배수 x 속성 배수", font=font(46), fill=GOLD, anchor="lm")
    save(im, "armor_map.png")


def save(im: Image.Image, name: str) -> None:
    MAPS.mkdir(parents=True, exist_ok=True)
    im.convert("RGB").save(MAPS / name, optimize=True)
    print(f"{(MAPS / name).relative_to(ROOT).as_posix()} {im.size}")


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    if what == "process":
        sys.exit(process())
    if what == "map":
        element_map()
        armor_map()
    else:
        print(__doc__)
