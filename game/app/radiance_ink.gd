## 신의 축복 화면의 글자: 칸에 맞춰 줄이고, 어두운 테를 둘러 불빛 위에서도 읽힌다
extends RefCounted

const IVORY := Color("fff5da")
const GOLD := Color("ffd977")
const ICE := Color("c1d8f5")
const DIM := Color("9fb0cf")
const SHORT := Color("ff9a86")
const EDGE := Color(0.05, 0.03, 0.09, 0.9)


static func wide(font: Font, words: String, px: int) -> float:
	return font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func fitted(font: Font, words: String, px: int, room: float, least := 13) -> int:
	while px > least and wide(font, words, px) > room:
		px -= 1
	return px


## 한 줄을 칸 r 의 세로 가운데에. side = 0 왼쪽 · 0.5 가운데 · 1 오른쪽. 돌려주는 것 = 글의 폭
static func line(c: Control, words: String, r: Rect2, px: int, tone: Color, side := 0.0, outline := 5) -> float:
	var font := c.get_theme_font("font")
	px = fitted(font, words, px, r.size.x)
	var span := wide(font, words, px)
	var at := Vector2(roundf(r.position.x + (r.size.x - span) * side), roundf(r.get_center().y + (font.get_ascent(px) - font.get_descent(px)) * 0.5))
	if outline > 0:
		c.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, Color(EDGE, EDGE.a * tone.a))
	c.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tone)
	return span


## 이름과 설명을 한 덩어리로 칸 r 의 세로 가운데에. 설명은 조금 줄여 한 줄에 들어가면 한 줄, 아니면 두 줄.
## 낱말 가운데서 끊지 않는다 (엔진의 줄바꿈은 한글을 글자마다 끊는다)
static func pair(c: Control, title: String, words: String, r: Rect2, sizes: Vector2i, ink: Color, tone: Color) -> void:
	var px := sizes.y
	var font := c.get_theme_font("font")
	var one := fitted(font, words, px, r.size.x, px - 2)
	var lines: Array[String] = [words]
	if wide(font, words, one) <= r.size.x:
		px = one
	else:
		lines = halves(font, words, px)
		for part: String in lines:
			px = mini(px, fitted(font, part, px, r.size.x))
	var step := font.get_height(px) * 0.98
	var high := sizes.x * 1.25 + 4.0
	var top := r.position.y + (r.size.y - high - step * lines.size()) * 0.5
	line(c, title, Rect2(r.position.x, top, r.size.x, high - 4.0), sizes.x, ink)
	for i: int in lines.size():
		c.draw_string(font, Vector2(r.position.x, top + high + font.get_ascent(px) + i * step), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, tone)


## 두 줄의 길이가 가장 비슷해지는 낱말 사이 (띄어쓰지 않는 말은 글자 사이)
static func halves(font: Font, words: String, px: int) -> Array[String]:
	var best: Array[String] = [words]
	var least := INF
	var spaced := words.contains(" ")
	for i: int in range(1, words.length()):
		if spaced and words[i] != " ":
			continue
		var cut: Array[String] = [words.substr(0, i), words.substr(i).strip_edges()]
		var longest := maxf(wide(font, cut[0], px), wide(font, cut[1], px))
		if longest < least:
			least = longest
			best = cut
	return best


## 둥글게 오려 그린 그림 (잘라 쓰는 그림이면 그 자리만). inside = 그림의 가운데에서 쓰는 몫 (제 테두리가 있는 그림은 그 안쪽만)
static func disc(c: Control, picture: Texture2D, at: Vector2, radius: float, tint := Color.WHITE, inside := 1.0) -> void:
	var ring := PackedVector2Array()
	var uv := PackedVector2Array()
	var atlas := picture as AtlasTexture
	var region := atlas.region if atlas != null else Rect2(Vector2.ZERO, picture.get_size())
	var sheet: Texture2D = atlas.atlas if atlas != null else picture
	for i: int in 48:
		var way := Vector2.from_angle(TAU * i / 48.0)
		ring.append(at + way * radius)
		uv.append((region.position + region.size * (Vector2(0.5, 0.5) + way * 0.5 * inside)) / sheet.get_size())
	c.draw_colored_polygon(ring, tint, uv, sheet)
