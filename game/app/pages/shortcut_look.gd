## 가로 화면에서 바로 가기가 갈아입는 두 모양 (세로 = story_shortcut 이 그리는 지도 옆 단추).
## 막대 칸 = 로비 왼쪽 탭 막대(lobby_nav)의 거울 짝: 같은 폭 · 칸 간격 · 그림 크기 · 글자 · 구분선. 치수와 색은 모두 그 막대의 값을 쓴다.
## 도전 배너 = 지도 아래 한 줄. 스테이지 카드와 같은 금테 안에 왼쪽 = 표식 · 이름 · 지금 상태, 오른쪽 = 그 모드의 풍경.
extends RefCounted

const Nav := preload("res://game/app/lobby_nav.gd")
const Trim := preload("res://game/ui/side_trim.gd")
const Paint := preload("res://game/app/pages/summon_skin.gd")
const LIGHT := preload("res://art/gacha/spark_dot.png")
const NIGHT := Color("0a1026")
const INK := Color("0a0716")
const ROSE := Color("ed3759")
const MINT := Color("7fe3bd")
const LABEL := 23
const NAME := 23
const NOTE := 16
const SMALLEST := 13
const CUT := 13.0
## 풍경은 판의 이만큼 안쪽에서 시작해 글 쪽으로 녹는다
const VIEW := 0.4
## 모드마다: 풍경 그림 · 그 그림에서 보여 줄 자리의 가운데(0~1) · 보여 줄 폭(0~1) · 빛깔
const SCENES := {
	"endless": ["res://art/gacha/summon_bg.jpg", Vector2(0.52, 0.04), 0.62, Color("9d7bff")],
	"boss": ["res://art/raid/guide_field.png", Vector2(0.74, 0.22), 0.52, Color("ff6a3c")],
	"ranking": ["res://art/ui/lobby_bg.jpg", Vector2(0.5, 0.46), 0.74, Color("ffc561")],
}


## 막대 바탕. 왼쪽 막대와 같은 그림을 안쪽 가장자리가 왼쪽에 오게 뒤집어 그린다 (k = 페이지를 키운 배율)
static func bar(c: Control, k: float, count: int) -> void:
	var length := c.size.y * k
	var deep := Nav.BAR_HEIGHT
	var pitch := step(c.size.y, k, count) * k
	c.draw_set_transform_matrix(Transform2D(Vector2.DOWN / k, Vector2.RIGHT / k, Vector2.ZERO))
	c.draw_rect(Rect2(0, 0, length, deep), Color("0c0d20"))
	c.draw_polygon(PackedVector2Array([Vector2(0, 4), Vector2(length, 4), Vector2(length, deep), Vector2(0, deep)]),
			PackedColorArray([Color("242945"), Color("242945"), Color("0c0d20"), Color("0c0d20")]))
	for i: int in count:
		var u := Nav.RAIL_PAD + pitch * i
		if i > 0:
			c.draw_line(Vector2(u, 30), Vector2(u, 120), Color(Nav.GOLD, 0.22), 1.0)
			c.draw_colored_polygon(PackedVector2Array([Vector2(u - 3.5, 75), Vector2(u, 70.1), Vector2(u + 3.5, 75), Vector2(u, 79.9)]), Color("9a805e"))
		_light(c, Vector2(u + pitch * 0.5, 109), Vector2(146, 31), Color.BLACK)
		_light(c, Vector2(u + pitch * 0.5, 66), Vector2(199, 145), Color(0.33, 0.48, 0.98, 0.26))
	c.draw_rect(Rect2(0, 2, length, 2), Color("bc9059"))
	c.draw_rect(Rect2(0, 6, length, 1), Color(Nav.GOLD, 0.38))
	c.draw_rect(Rect2(0, 144, length, 1), Color(Nav.GOLD, 0.3))
	c.draw_rect(Rect2(0, 147, length, 1), Color(Nav.GOLD, 0.13))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


## 칸 하나의 높이 (페이지 좌표)
static func step(tall: float, k: float, count: int) -> float:
	return (tall * k - Nav.RAIL_PAD * 2.0) / k / count


static func cell(b: Button, art: Texture2D, broad: bool, count: int, status: String, lively: bool, down: bool, k: float) -> void:
	var area := b.size * k
	var at := Vector2(area.x * 0.5, area.y * 0.5 - 16.0 + (5.0 if down else 0.0))
	b.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / k)
	if lively or down:
		_light(b, at, Vector2(157, area.y * 1.4), Color(Nav.GOLD, 0.35))
	var bright := lively or count > 0
	var tint := Color.WHITE if bright else Nav.IDLE
	var span := Nav.ICON * (1.28 if broad else 1.1) * (0.88 if down else 1.0)
	var icon := Rect2(at - Vector2.ONE * span * 0.5, Vector2.ONE * span)
	b.draw_texture_rect(art, Rect2(icon.position + Vector2(0, 4), icon.size), false, Color(INK, 0.7))
	b.draw_texture_rect(art, icon, false, tint)
	var font := b.get_theme_font("font")
	var px := _fitted(font, b.tooltip_text, LABEL, area.x - 18.0)
	_line(b, font, b.tooltip_text, Vector2(0, area.y * 0.5 + 50.0), area.x, px, Nav.CREAM * tint, 4)
	var corner := at + Vector2(42, -34)
	if count > 0:
		_badge(b, corner, 16.0, ROSE, Nav.CREAM)
		var words := str(count) if count < 100 else "99+"
		_line(b, font, words, corner - Vector2(20, 0), 40.0, 19 if count < 100 else 14, Color.WHITE, 0)
	elif status == "done":
		_badge(b, corner, 14.0, Color("1d3a4a"), MINT)
		b.draw_polyline(PackedVector2Array([corner + Vector2(-6, 0), corner + Vector2(-1.5, 5), corner + Vector2(6.5, -5)]), MINT, 3.0, true)
	b.draw_set_transform(Vector2.ZERO)


## 배너의 판과 글. 왼쪽 표식(그림 · 용 얼굴)은 단추가 그 위에 그린다 → 표식 자리를 돌려준다.
## notes = 둘째 줄 후보를 긴 것부터: 읽을 만한 크기로 들어가는 첫 글을 쓰고, 다 길면 이름만 가운데에
static func banner(b: Button, id: String, view: Texture2D, notes: Array[String], locked: bool, lively: bool, down: bool) -> Rect2:
	var outer := Rect2(Vector2(0, 2 if down else 0), b.size - Vector2(0, 2))
	Trim.band(b, outer, CUT + 5, INK, INK)
	Trim.band(b, outer.grow(-1.5), CUT + 4, Color("ffebad"), Color("af7230"))
	Trim.band(b, outer.grow(-4), CUT + 2, Color("713711"), Color("c98a3e") if not lively else Color("ffd98a"))
	var inside := outer.grow(-5.5)
	Trim.band(b, inside, CUT, Color("1a2a50"), NIGHT)
	var tone: Color = SCENES[id][3]
	var dim := 0.5 if locked else 1.0
	if view != null:
		_scene(b, view, SCENES[id][1], SCENES[id][2], inside, Color.WHITE.darkened(0.45 if locked else 0.0))
	Trim._halo(b, inside.position.x + inside.size.y * 0.55, outer.get_center().y, inside.size.y * 2.3, inside.size.y * 1.7, Color(tone, 0.4 * dim))
	var box := minf(inside.size.y, inside.size.x * 0.34)
	var mark := Rect2(inside.position + Vector2(box * 0.09, (inside.size.y - box) * 0.5), Vector2(box, box))
	var left := mark.end.x + 7.0
	var room := inside.end.x - left - 9.0
	var font := b.get_theme_font("font")
	var indent := 19.0 if locked else 0.0
	var note := ""
	for words: String in notes:
		if note == "" and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALLEST).x <= room - indent:
			note = words
	var mid := outer.get_center().y
	var name_y := mid - 14.0 if note != "" else mid
	_line(b, font, b.tooltip_text, Vector2(left, name_y), -1.0, _fitted(font, b.tooltip_text, NAME, room), Color("c9cee0") if locked else Color("fff3cf"), 5)
	if note == "":
		return mark
	if locked:
		_padlock(b, Vector2(left + 6.0, mid + 15.0), Color("aeb8d6"))
	_line(b, font, note, Vector2(left + indent, mid + 15.0), -1.0, _fitted(font, note, NOTE, room - indent), Color("aeb8d6") if locked else tone.lightened(0.45), 5)
	return mark


## 배너 오른쪽의 풍경: 모서리를 깎은 판 모양 그대로 오려 붙이고 글 쪽으로 갈수록 밤빛에 녹인다
static func _scene(b: Button, tex: Texture2D, focus: Vector2, wide: float, r: Rect2, tint: Color) -> void:
	var view := Rect2(r.position + Vector2(r.size.x * VIEW, 0), Vector2(r.size.x * (1.0 - VIEW), r.size.y))
	var full := tex.get_size()
	var crop := Vector2(wide, wide * full.x / full.y * view.size.y / view.size.x)
	var from := (focus - crop * 0.5).clamp(Vector2.ZERO, Vector2.ONE - crop)
	var rt := Vector2(view.end.x, view.position.y)
	var shape := PackedVector2Array([view.position, rt - Vector2(CUT, 0), rt + Vector2(0, CUT),
			view.end - Vector2(0, CUT), view.end - Vector2(CUT, 0), Vector2(view.position.x, view.end.y)])
	var uv := PackedVector2Array()
	var melt := PackedColorArray()
	for p: Vector2 in shape:
		uv.append(from + (p - view.position) / view.size * crop)
		melt.append(Color(tint, clampf((p.x - view.position.x) / view.size.x, 0.0, 1.0)))
	b.draw_polygon(shape, melt, uv, tex)


## 모서리를 깎은 네모 (Trim.band 와 같은 꼴)
static func octagon(r: Rect2, cut: float) -> PackedVector2Array:
	var h := Vector2(cut, 0)
	var v := Vector2(0, cut)
	var rt := Vector2(r.end.x, r.position.y)
	var lb := Vector2(r.position.x, r.end.y)
	return PackedVector2Array([r.position + h, rt - h, rt + v, r.end - v, r.end - h, lb + h, lb - v, r.position + v])


static func _badge(b: Button, at: Vector2, radius: float, fill: Color, edge: Color) -> void:
	b.draw_circle(at + Vector2(0, 1.5), radius + 1.5, Color(INK, 0.8), true, -1, true)
	b.draw_circle(at, radius, edge, true, -1, true)
	b.draw_circle(at, radius - 2.0, fill, true, -1, true)


static func _padlock(b: Button, at: Vector2, tint: Color) -> void:
	b.draw_arc(at - Vector2(0, 2), 3.8, PI, TAU, 12, tint, 2.2, true)
	b.draw_rect(Rect2(at - Vector2(6, 2), Vector2(12, 9)), tint)
	b.draw_circle(at + Vector2(0, 2), 1.7, NIGHT, true, -1, true)


static func _light(c: Control, at: Vector2, extent: Vector2, tint: Color) -> void:
	c.draw_texture_rect(LIGHT, Rect2(at - extent * 0.5, extent), false, tint)


static func _fitted(font: Font, words: String, px: int, room: float) -> int:
	while px > 12 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	return px


## 세로 가운데가 at.y 인 한 줄. room 이 있으면 그 폭의 가운데에
static func _line(b: Button, font: Font, words: String, at: Vector2, room: float, px: int, tint: Color, outline: int) -> void:
	var origin := Vector2(at.x, roundf(at.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5))
	var align := HORIZONTAL_ALIGNMENT_CENTER if room > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	if outline > 0:
		b.draw_string_outline(font, origin, words, align, room, px, outline, Color(INK, 0.85))
	b.draw_string(font, origin, words, align, room, px, tint)
