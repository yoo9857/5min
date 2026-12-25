"""디스코드에 올리는 그림: 게임 그림과 글꼴로 배너 · 용사 카드 · 스티커 · 이모지를 만든다 (tools/discord_setup.py 가 부른다, docs/COMMUNITY.md).

  python tools/discord_art.py <폴더>     눈으로 볼 수 있게 모두 파일로
"""
import csv, functools, io, json, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS = [ROOT / f"art/fonts/{n}.ttf" for n in ("Jua-Regular", "MPLUSRounded1c-Bold", "ZCOOLKuaiLe-Regular")]
GAME_CARD = (1232, 400)
WIDE, CARD = (1600, 560), (1280, 820)  # CARD: 포럼 그림판 칸과 같은 비율이라 목록에서 잘리지 않는다
NAVY, DEEP, GOLD, IVORY = (24, 40, 84), (10, 17, 40), (255, 214, 120), (255, 246, 226)
# 초상 일러스트에서 얼굴이 있는 곳 (너비 · 높이에 대한 비율)과 확대. 배너와 카드가 여기를 가운데로 자른다
FACES = {
	"swordsman": (0.52, 0.17, 1.0), "mage": (0.50, 0.29, 1.0), "knight": (0.47, 0.24, 1.0), "berserker": (0.50, 0.20, 1.0), "lancer": (0.47, 0.22, 1.0),
	"paladin": (0.60, 0.31, 1.0), "assassin": (0.52, 0.27, 1.0), "priest": (0.52, 0.22, 1.0), "warlock": (0.52, 0.29, 1.0), "frost_witch": (0.54, 0.27, 1.0),
	"druid": (0.55, 0.24, 1.0), "pyromancer": (0.60, 0.37, 1.0), "bellkeeper": (0.58, 0.17, 1.0), "archivist": (0.52, 0.42, 1.0),
}


def table(name: str) -> list[dict]:
	rows = [r for r in csv.reader((ROOT / f"data/source/{name}.csv").read_text(encoding="utf-8-sig").splitlines()) if r and not r[0].startswith("#")]
	return [dict(zip(rows[0], r)) for r in rows[1:]]


@functools.cache
def texts() -> dict:
	return {r["key"]: r for r in table("texts")}


@functools.cache
def heroes() -> dict:
	"""도감에 싣는 용사: 게임 글 그대로"""
	word = lambda key, lang="ko": texts().get(key, {}).get(lang, "")
	out = {}
	for c in table("classes"):
		i = c["id"]
		out[i] = {"name": word(f"class.{i}.hero"), "en": word(f"class.{i}.hero", "en"), "job": word(f"class.{i}.name"), "job_en": word(f"class.{i}.name", "en"), "bio": word(f"class.{i}.bio"),
			"voice": word(f"gacha.voice.{i}"), "color": tuple(int(c["color"][n:n + 2], 16) for n in (1, 3, 5)), "skills": [word(f"skill.{c[k]}.name") or word(f"skill.{c[k]}") for k in ("passive", "skill1", "skill2")]}
	return out


def data(img: Image.Image, kind="WEBP") -> bytes:
	out = io.BytesIO()
	img.save(out, kind, **({"quality": 90, "method": 4} if kind == "WEBP" else {"optimize": True}))
	return out.getvalue()


def font_for(text: str, size: int) -> ImageFont.FreeTypeFont:
	"""이 글을 다 쓸 수 있는 첫 글꼴 (게임과 같은 한 · 日 · 中 글꼴). 없는 글자는 네모가 되므로 멈춘다"""
	for path in FONTS:
		font = ImageFont.truetype(str(path), size)
		blank = bytes(font.getmask("\uffff"))
		if all(c == " " or bytes(font.getmask(c)) != blank for c in text):
			return font
	raise SystemExit(f"글꼴에 없는 글자가 있다: {text}")


def ramp(size: tuple, stops: list) -> Image.Image:
	"""왼쪽에서 오른쪽으로 바뀌는 흑백 띠. stops = [(자리 0~1, 밝기 0~255)]"""
	line = Image.new("L", (size[0], 1))
	for x in range(size[0]):
		t = x / (size[0] - 1)
		a, b = next(((p, q) for p, q in zip(stops, stops[1:]) if p[0] <= t <= q[0]), (stops[-1], stops[-1]))
		line.putpixel((x, 0), round(a[1] + (b[1] - a[1]) * ((t - a[0]) / (b[0] - a[0]) if b[0] > a[0] else 0)))
	return line.resize(size)


def cover(img: Image.Image, size: tuple, at=(0.5, 0.5), zoom=1.0) -> Image.Image:
	"""size 를 가득 채우게 자른다. at = 가운데에 둘 곳"""
	k = max(size[0] / img.width, size[1] / img.height) * zoom
	w, h = size[0] / k, size[1] / k
	x, y = max(min(at[0] * img.width - w / 2, img.width - w), 0), max(min(at[1] * img.height - h / 2, img.height - h), 0)
	return img.convert("RGB").resize(size, Image.LANCZOS, box=(x, y, min(x + w, img.width), min(y + h, img.height)))


def frame(img: Image.Image) -> Image.Image:
	"""이야기 지도의 금테(보석 모서리)를 두른다"""
	src, edge = Image.open(ROOT / "art/story/frame_map.png").convert("RGBA"), 110
	(w, h), (sw, sh), small = img.size, src.size, round(edge * 0.62)
	# 그림은 금테 안쪽에만: 둥근 모서리 밖은 비운다
	inside, out = Image.new("L", (w, h)), Image.new("RGBA", (w, h))
	ImageDraw.Draw(inside).rounded_rectangle((12, 12, w - 13, h - 13), 26, fill=255)
	out.paste(img.convert("RGB"), (0, 0), inside)
	xs, ys = [(0, edge, 0, small), (edge, sw - edge, small, w - small), (sw - edge, sw, w - small, w)], [(0, edge, 0, small), (edge, sh - edge, small, h - small), (sh - edge, sh, h - small, h)]
	for i, (a, b, x0, x1) in enumerate(xs):
		for j, (c, d, y0, y1) in enumerate(ys):
			if (i, j) != (1, 1):
				out.alpha_composite(src.crop((a, c, b, d)).resize((x1 - x0, y1 - y0), Image.LANCZOS), (x0, y0))
	return out


def write(img: Image.Image, xy: tuple, text: str, size: int, fill=IVORY, edge=5, anchor="lm", most=0) -> int:
	"""어두운 테두리를 두른 글. most = 넘으면 글자를 줄인다. 돌려주는 값 = 쓴 너비"""
	font = font_for(text, size)
	while most and font.getlength(text) > most:
		size -= 2
		font = font_for(text, size)
	soft = Image.new("RGBA", img.size)
	ImageDraw.Draw(soft).text((xy[0], xy[1] + 5), text, font=font, fill=(4, 8, 24, 220), anchor=anchor, stroke_width=edge + 3, stroke_fill=(4, 8, 24, 220))
	img.alpha_composite(soft.filter(ImageFilter.GaussianBlur(6)))
	ImageDraw.Draw(img).text(xy, text, font=font, fill=fill, anchor=anchor, stroke_width=edge, stroke_fill=(30, 20, 44))
	return round(font.getlength(text))


def sky(size: tuple, tint=NAVY) -> Image.Image:
	"""시작 화면의 별하늘을 남색으로 가라앉힌 바탕"""
	base = cover(Image.open(ROOT / "art/app/launch/dawn_wide.png"), size)
	return Image.blend(base, Image.composite(Image.new("RGB", size, tint), Image.new("RGB", size, DEEP), ramp(size, [(0, 60), (1, 255)])), 0.45)


def split(size: tuple, hero: str, tint: tuple, start: float) -> Image.Image:
	"""왼쪽은 글이 앉을 별하늘, 오른쪽은 용사 그림이 스며든다"""
	img, x = sky(size, tuple(round(c * 0.42) for c in tint)), round(size[0] * start)
	fx, fy, zoom = FACES[hero]
	art = cover(Image.open(ROOT / f"art/collection/{hero}.png"), (size[0] - x, size[1]), (fx, fy + 0.03), zoom)
	img.paste(art, (x, 0), ramp(art.size, [(0, 0), (0.34, 255), (1, 255)]))
	return img.convert("RGBA")


def banner(hero: str, title: str, sub: str) -> bytes:
	img = split(WIDE, hero, heroes()[hero]["color"], 0.42)
	write(img, (100, 236), title, 128, GOLD, 8, most=820)
	write(img, (104, 356), sub, 46, IVORY, 4, most=800)
	return data(frame(img))


def welcome() -> bytes:
	size = (1600, 700)
	img = cover(Image.open(ROOT / "art/app/launch/heroes_wide.webp"), size, (0.5, 0.46)).convert("RGBA")
	logo = Image.open(ROOT / "art/app/logo_ko.png").convert("RGBA")
	logo = logo.resize((round(logo.width * 560 / logo.height), 560), Image.LANCZOS)
	glow = Image.new("RGBA", size)
	glow.paste((255, 250, 232, 210), (60, 70), logo.getchannel("A"))
	img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(26)))
	img.alpha_composite(logo, (60, 70))
	return data(frame(img))


def hero_card(hero: str) -> bytes:
	h = heroes()[hero]
	img = split(CARD, hero, h["color"], 0.36)
	bright = tuple(round(c + (255 - c) * 0.35) for c in h["color"])
	write(img, (110, 230), h["job"], 50, bright, 4)
	wide = write(img, (106, 345), h["name"], 140, GOLD, 8)
	write(img, (106 + wide + 28, 375), h["en"], 48, IVORY, 4)
	for i, line in enumerate(wrap(f"“{h['voice']}”", 40, 540)):
		write(img, (110, 490 + i * 56), line, 40, IVORY, 4)
	return data(frame(img))


def wrap(text: str, size: int, most: int) -> list[str]:
	font, lines = font_for(text, size), [""]
	for word in text.split(" "):
		tried = (lines[-1] + " " + word).strip()
		if font.getlength(tried) > most and lines[-1]:
			lines.append(word)
		else:
			lines[-1] = tried
	return lines


def full(hero: str) -> bytes:
	img = Image.open(ROOT / f"art/collection/{hero}.png").convert("RGB")
	img.thumbnail((900, 1350), Image.LANCZOS)
	return data(img)


# 스티커 (이름 — 두 글자부터, 용사, 말, 관련 이모지)
STICKERS = [("딱 5분", "swordsman", "딱 5분!", "⏰"), ("불꽃 응원", "pyromancer", "가 보자!", "🔥"), ("손 잡아 줄까", "frost_witch", "...손 줘", "❄️"), ("쉿 조용히", "assassin", "쉿.", "🤫"), ("우오오", "berserker", "우오오!", "💪")]


def head(name: str, size: int, tall: int, above: int) -> Image.Image:
	"""초상에서 머리를 가운데로. 눈 자리는 초상마다 옆으로 달라서, 이마 높이에 그려진 곳의 가운데를 머리 가운데로 본다"""
	eyes = json.loads((ROOT / "art/sprites/portraits/faces.json").read_text(encoding="utf-8"))["faces"]
	img, y = Image.open(ROOT / f"art/sprites/portraits/{name}.png").convert("RGBA"), eyes[name][1]
	columns = [x for x in range(img.width) if any(img.getpixel((x, row))[3] > 128 for row in range(y - 40, y + 1, 8))]
	out = Image.new("RGBA", (size, tall))
	out.paste(img, (size // 2 - columns[len(columns) // 2], above - y))
	return out


def outline(img: Image.Image, width: int, color=(255, 255, 255, 255)) -> Image.Image:
	"""스티커의 흰 테두리"""
	wide = img.getchannel("A").point(lambda a: 255 if a > 100 else 0)
	for _ in range(width):
		wide = wide.filter(ImageFilter.MaxFilter(3))
	out = Image.new("RGBA", img.size)
	out.paste(color, (0, 0), wide.filter(ImageFilter.GaussianBlur(0.8)))
	out.alpha_composite(img)
	return out


def sticker(hero: str, say: str) -> bytes:
	img = Image.new("RGBA", (640, 640))
	body = Image.open(ROOT / f"art/sprites/portraits/{hero}.png").convert("RGBA")
	body = body.crop(body.getbbox())
	k = min(600 / body.width, 560 / body.height)
	body = body.resize((round(body.width * k), round(body.height * k)), Image.LANCZOS)
	img.alpha_composite(body, ((640 - body.width) // 2, 24))
	size = 124
	while font_for(say, size).getlength(say) > 540:
		size -= 4
	color = tuple(round(c * 0.8) for c in heroes()[hero]["color"])
	ImageDraw.Draw(img).text((320, 540), say, font=font_for(say, size), fill=(255, 255, 255), anchor="mm", stroke_width=14, stroke_fill=color)
	return data(outline(img, 9).resize((320, 320), Image.LANCZOS), "PNG")


ICONS = {"gem": "ui/icons/gem", "coin": "ui/icons/coin", "chest": "ui/icons/gacha", "tower": "ui/icons/tower", "battle": "ui/icons/battle", "star": "story/star_on", "clear": "story/seal_clear", "jackpot": "story/chest_open",
	"boss": "raid/seal", "gift": "ui/shortcuts/event", "endless": "ui/shortcuts/endless", "rank": "ui/shortcuts/ranking"}


def emoji(name: str) -> bytes:
	img = Image.open(ROOT / f"art/{ICONS[name]}.png").convert("RGBA") if name in ICONS else head(name, 240, 240, 155)
	if name == "boss":  # 표정 다섯이 나란히 있다 → 첫 얼굴
		img = img.crop((0, 0, img.height, img.height))
	img = img.crop(img.getbbox()) if name in ICONS else img
	square = Image.new("RGBA", (max(img.size),) * 2)
	square.paste(img, ((square.width - img.width) // 2, (square.height - img.height) // 2))
	return data(square.resize((128, 128), Image.LANCZOS), "PNG")


# 이름: (용사, 큰 글, 작은 글)
BANNERS = {
	"rules": ("paladin", "모두의 약속", "Server Rules"),
	"rules_en": ("paladin", "Server Rules", "Let's hold out together"),
	"rules_ja": ("paladin", "みんなの約束", "サーバールール"),
	"rules_zh": ("paladin", "大家的约定", "服务器规则"),
	"notice": ("bellkeeper", "공지", "점검과 이벤트 소식"),
	"update": ("archivist", "업데이트", "새 버전과 바뀐 점"),
	"talk": ("swordsman", "자유 대화", "오늘 몇 분까지 버텼나요?"),
	"show": ("berserker", "자랑하기", "신기록, 뽑기, 멋진 순간!"),
	"invite": ("druid", "친구 초대", "초대 코드를 나눠요"),
	"fanart": ("priest", "팬아트", "그리고 만들고 자랑해요"),
	"question": ("frost_witch", "질문", "먼저 읽어 보세요"),
	"bug": ("knight", "버그 신고", "이렇게 적어 주시면 빨리 고쳐요"),
	"idea": ("pyromancer", "건의", "바라는 것을 들려주세요"),
	"guide": ("mage", "공략과 팁", "버티는 비결을 나눠요"),
	"english": ("lancer", "Welcome!", "Chat in English"),
	"japanese": ("assassin", "ようこそ!", "日本語で話しましょう"),
	"chinese": ("warlock", "欢迎!", "用中文聊天吧"),
}


def site_card() -> bytes:
	"""게임 「공식 커뮤니티」 창의 홈페이지 카드"""
	return data(cover(Image.open(ROOT / "art/app/launch/heroes_wide.webp"), GAME_CARD, (0.62, 0.4)))


def discord_card() -> bytes:
	"""같은 창의 디스코드 카드: 나란히 선 친구 넷"""
	img, friends = Image.new("RGB", GAME_CARD), ["mage", "swordsman", "lancer", "druid"]
	w = GAME_CARD[0] // len(friends) + 80
	for i, hero in enumerate(friends):
		fx, fy, zoom = FACES[hero]
		one = cover(Image.open(ROOT / f"art/collection/{hero}.png"), (w, GAME_CARD[1]), (fx, fy + 0.03), zoom)
		img.paste(one, (round(i * (GAME_CARD[0] - w) / (len(friends) - 1)), 0), ramp(one.size, [(0, 0 if i else 255), (0.2, 255), (1, 255)]))
	return data(img)


def main() -> None:
	if sys.argv[1] == "game":
		for name, make in {"site": site_card, "discord": discord_card}.items():
			(ROOT / f"art/ui/social/{name}.webp").write_bytes(make())
		return
	out = Path(sys.argv[1])
	out.mkdir(parents=True, exist_ok=True)
	(out / "welcome.webp").write_bytes(welcome())
	for name, args in BANNERS.items():
		(out / f"banner_{name}.webp").write_bytes(banner(*args))
	for hero in heroes():
		(out / f"card_{hero}.webp").write_bytes(hero_card(hero))
	for name, hero, say, _ in STICKERS:
		(out / f"sticker_{hero}.png").write_bytes(sticker(hero, say))
	for name in list(heroes()) + list(ICONS):
		(out / f"emoji_{name}.png").write_bytes(emoji(name))


if __name__ == "__main__":
	main()
