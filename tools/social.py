"""공식 소셜 계정(X · 페이스북 · 인스타그램)의 글과 그림. 모두 한 얼굴로 보이게 글은 store/social/profiles.json, 그림은 같은 원본에서 만든다 (docs/COMMUNITY.md 「소셜 계정」).

  python tools/social.py check          글자 수 · 키워드 · 그림 · 게임과 같은 디스코드 주소인지 본다
  python tools/social.py text x         그 사이트에 붙여 넣을 글
  python tools/social.py art            올릴 그림을 store/social/ 에 다시 만든다
  python tools/social.py preview        사이트에서 보이는 모양을 겹친 확인용 그림도 (evidence/social/)
"""
import json, re, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT, PROOF = ROOT / "store/social", ROOT / "evidence/social"
PROFILES = OUT / "profiles.json"
ICON, KEY, LOGO = ROOT / "store/brand/icon_wide.png", ROOT / "store/web_kv/wide_v4_x4.png", ROOT / "store/steam/en/library_logo.png"
Image.MAX_IMAGE_PIXELS = None
SHEER = (255, 246, 226)
# 원으로 잘려도 피아 · 5 · 네바가 다 들어가는 정사각형 (아이콘 원본에서 왼쪽 · 위 · 한 변)
FACE = (66, 222, 1030)
# 배너: 크기 (X 는 3:1 로 저장하고 PC 에서는 양옆을 잘라 2.5:1 로 보인다), 대표 그림에서 쓰는 위쪽 끝(높이의 몫), 로고 자리(왼쪽 · 위 · 폭, 배너 폭의 몫)
BANNERS = {"x_header": ((3000, 1000), 0.115, (0.118, 0.01, 0.236)), "facebook_cover": ((3280, 1248), 0.085, (0.166, 0.04, 0.236))}


def avatar(side=1024) -> Image.Image:
	x, y, wide = FACE
	return Image.open(ICON).convert("RGB").crop((x, y, x + wide, y + wide)).resize((side, side), Image.LANCZOS)


def banner(name: str) -> Image.Image:
	size, top, (left, over, wide) = BANNERS[name]
	art = Image.open(KEY).convert("RGB")
	tall = round(art.width * size[1] / size[0])
	y = round(art.height * top)
	out = art.crop((0, y, art.width, y + tall)).resize(size, Image.LANCZOS)
	logo = Image.open(LOGO).convert("RGBA")
	logo = logo.resize((round(size[0] * wide), round(size[0] * wide * logo.height / logo.width)), Image.LANCZOS)
	at = (round(size[0] * left), round(size[0] * over))
	glow = Image.new("L", size, 0)
	glow.paste(logo.getchannel("A"), at)
	glow = glow.filter(ImageFilter.GaussianBlur(size[0] // 70)).point(lambda v: min(255, int(v * 1.15)))
	out.paste(SHEER, (0, 0), glow)
	out.paste(logo, at, logo)
	return out


def seen(name: str, art: Image.Image, face: Image.Image) -> Image.Image:
	"""사이트에서 보이는 모양: 배너 위에 둥근 사진, 페이스북은 폰에서 남는 가운데 폭도"""
	out = Image.new("RGB", (1200, 640), (0, 0, 0) if name == "x_header" else (24, 25, 26))
	if name == "x_header":
		side = (art.width - art.height * 5 // 2) // 2
		art = art.crop((side, 0, art.width - side, art.height))
	art = art.resize((1200, round(1200 * art.height / art.width)), Image.LANCZOS)
	out.paste(art, (0, 0))
	side, x = (268, 32) if name == "x_header" else (248, 46)
	y = art.height - (side // 2 if name == "x_header" else 60)
	pen = ImageDraw.Draw(out)
	pen.ellipse((x - 8, y - 8, x + side + 8, y + side + 8), fill=(0, 0, 0))
	out.paste(face.resize((side, side), Image.LANCZOS), (x, y), round_mask(side))
	if name == "facebook_cover":
		keep = art.height * 16 / 9
		for edge in (600 - keep / 2, 600 + keep / 2):
			pen.line((edge, 0, edge, art.height), fill=(255, 60, 60), width=3)
	return out


def round_mask(side: int) -> Image.Image:
	mask = Image.new("L", (side * 4, side * 4), 0)
	ImageDraw.Draw(mask).ellipse((0, 0, side * 4 - 1, side * 4 - 1), fill=255)
	return mask.resize((side, side), Image.LANCZOS)


def profiles() -> dict:
	"""{core} 를 채운 계정 표"""
	book = json.loads(PROFILES.read_text(encoding="utf-8"))
	for row in book["accounts"].values():
		if "bio" in row:
			row["bio"] = row["bio"].replace("{core}", book["core"])
	return book


def weight(site: str, text: str) -> int:
	"""그 사이트가 세는 글자 수. X 는 주소를 23자, 한 · 日 · 中 글자와 이모지를 2자로 센다"""
	if site != "x":
		return len(text)
	text = re.sub(r"(https?://)?[\w-]+\.(gg|com)\S*", "u" * 23, text)
	text = re.sub("[\U0001F1E6-\U0001F1FF]{2}", "ww", text)
	return sum(2 if ord(c) > 0x10FF else 1 for c in text)


def check() -> list[str]:
	book, bad = profiles(), []
	invite = json.loads((ROOT / "data/config/balance.json").read_text(encoding="utf-8"))["community"]["discord"]
	if book["accounts"]["discord"]["url"] != invite:
		bad.append(f"디스코드 주소가 게임(balance.json)과 다르다: {invite}")
	for site, row in book["accounts"].items():
		if "bio" not in row:
			continue
		for part in ("name", "bio"):
			used, most = weight(site, row[part]), row[f"{part}_max"]
			print(f"{site:10} {part:5} {used:3} / {most}")
			if used > most:
				bad.append(f"{site}: {part} 가 {used - most}자 넘는다")
		both = (row["name"] + " " + row["bio"]).lower()
		bad += [f"{site}: 검색 키워드 「{w}」가 없다" for w in book["keywords"] if w.lower() not in both]
		if "discord.gg/" in row["bio"] and invite.split("//")[1] not in row["bio"]:
			bad.append(f"{site}: 소개의 디스코드 주소가 옛것이다")
		bad += [f"{site}: 그림이 없다 {row[k]}" for k in ("picture", "banner") if k in row and not (OUT / row[k]).exists()]
	return bad


def draw(preview: bool) -> None:
	OUT.mkdir(parents=True, exist_ok=True)
	face = avatar()
	face.save(OUT / "avatar.png")
	made = {name: banner(name) for name in BANNERS}
	for name, art in made.items():
		art.save(OUT / f"{name}.jpg", quality=93, subsampling=0)
	if preview:
		PROOF.mkdir(parents=True, exist_ok=True)
		for name, art in made.items():
			seen(name, art, face).save(PROOF / f"{name}.png")
		ring = Image.new("RGB", (420, 420), (12, 14, 20))
		ring.paste(face.resize((400, 400), Image.LANCZOS), (10, 10), round_mask(400))
		ring.save(PROOF / "avatar.png")


def main() -> None:
	do = sys.argv[1] if len(sys.argv) > 1 else "check"
	if do == "text":
		row = profiles()["accounts"][sys.argv[2]]
		print(f"{row['name']}\n\n{row['bio']}")
	elif do in ("art", "preview"):
		draw(do == "preview")
	elif do == "check":
		bad = check()
		print("\n".join(f"✗ {line}" for line in bad) or "✓ 소셜 계정 글 · 그림 이상 없음")
		sys.exit(bool(bad))
	else:
		sys.exit(__doc__)


if __name__ == "__main__":
	main()
