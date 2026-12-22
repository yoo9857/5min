## 로비 보상 창에 쓰는 금속 테두리와 안쪽 음영.
extends RefCounted

const NIGHT := Color("100e22")
const CREAM := Color("fff4b7")
const GOLD := Color("edac46")
const GLOW := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
const PAPER := preload("res://art/ui/kit/panel.png")
const LEATHER := preload("res://art/ui/kit/tab_cell.png")
const CARD := preload("res://art/ui/kit_battle/card.png")
const PILL := preload("res://art/ui/kit/chip.png")
const SELECTED := preload("res://art/ui/kit/chip_active.png")
const CLAIM := preload("res://art/ui/kit/button.png")
const CLAIM_DOWN := preload("res://art/ui/kit/button_pressed.png")
const SMALL := preload("res://art/ui/kit_battle/btn_primary.png")
const MOVE := preload("res://art/ui/kit_battle/btn.png")
const LOOT := preload("res://art/ui/shortcuts/event.png")
const SUMMON := preload("res://art/ui/icons/gacha.png")
const PALETTE := {
	"navy": Color("253f76"), "royal": Color("463179"), "gold": Color("853913"), "green": Color("105649"),
}

static func band(c: Control, r: Rect2, cut: float, top: Color, bottom: Color) -> void:
	if r.size.x < 2 or r.size.y < 2:
		return
	var a := r.position
	var b := r.end
	var k := minf(cut, minf(r.size.x, r.size.y) * 0.49)
	var h := Vector2(k, 0)
	var v := Vector2(0, k)
	var rt := Vector2(b.x, a.y)
	var lb := Vector2(a.x, b.y)
	var shape := PackedVector2Array([a + h, rt - h, rt + v, b - v, b - h, lb + h, lb - v, a + v])
	var colors := PackedColorArray()
	for p: Vector2 in shape:
		colors.append(top.lerp(bottom, (p.y - a.y) / r.size.y))
	c.draw_polygon(shape, colors)


static func stone(c: Control, center: Vector2, radius: Vector2, tone: Color) -> void:
	var h := Vector2(radius.x, 0)
	var v := Vector2(0, radius.y)
	c.draw_colored_polygon(PackedVector2Array([center - v, center + h, center + v, center - h]), Color("683411"))
	h *= 0.8
	v *= 0.8
	c.draw_polygon(PackedVector2Array([center - v, center + h, center + v, center - h]),
			PackedColorArray([Color.WHITE, tone, tone.darkened(0.5), tone.lightened(0.35)]))


## 9분할의 모서리 크기만 맞춘다. 길이가 다른 번역에서도 보석과 나사 비율을 지킨다.
static func _skin(c: Control, tex: Texture2D, r: Rect2, margin: Vector2, factor: float, tint := Color.WHITE) -> void:
	factor = minf(factor, minf(r.size.y / (margin.y * 2.0), r.size.x / (margin.x * 2.0)))
	if factor <= 0.0:
		return
	c.draw_set_transform(r.position, 0.0, Vector2.ONE * factor)
	RenderingServer.canvas_item_add_nine_patch(c.get_canvas_item(), Rect2(Vector2.ZERO, r.size / factor),
			Rect2(Vector2.ZERO, tex.get_size()), tex.get_rid(), margin, margin, 0, 0, true, tint)
	c.draw_set_transform(Vector2.ZERO)


static func _halo(c: Control, x: float, y: float, w: float, h: float, color: Color) -> void:
	c.draw_texture_rect(GLOW, Rect2(x - w * 0.5, y - h * 0.5, w, h), false, color)


static func _shadow(c: Control, r: Rect2, radius: int, blur: int, opacity: float) -> void:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(radius)
	box.bg_color = Color(0.05, 0.02, 0.09, opacity)
	box.shadow_color = box.bg_color
	box.shadow_offset = Vector2(0, blur * 0.5)
	box.shadow_size = blur
	c.draw_style_box(box, r)


static func frame(c: Control, receipt: bool, caption: Label) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	var w := c.size.x
	var mid := w * 0.5
	if r.size.y < 116 or w < 160:
		return
	_shadow(c, r.grow(-5), 22, 18, 0.72)
	_skin(c, PAPER, r, Vector2(53, 53), 1.1)
	band(c, r.grow(-16), 23, Color("fff8e1c9"), Color("fff0d377"))
	_halo(c, mid, c.size.y - 57, w - 35, 106, Color("ffe08b9a"))
	## 푸른 가죽 머리판을 원목 프레임의 안쪽 홈에 끼운다.
	var cap := PackedVector2Array([Vector2(33, 16), Vector2(w - 33, 16), Vector2(w - 21, 21), Vector2(w - 16, 33),
			Vector2(w - 16, 101), Vector2(16, 101), Vector2(16, 33), Vector2(21, 21)])
	var uv := PackedVector2Array()
	for pt: Vector2 in cap:
		uv.append(Vector2(0.14 + pt.x / w * 0.72, 0.12 + (pt.y - 16) * 0.008))
	var upper := Color("a7c6ff")
	var lower := Color("554e9b")
	c.draw_polygon(cap, PackedColorArray([upper, upper, upper, upper, lower, lower, upper, upper]), uv, LEATHER)
	_halo(c, mid, 48, w - 30, 83, Color("3775df83"))
	c.draw_texture_rect_region(PAPER, Rect2(16, 98, w - 32, 10), Rect2(48, 176, 96, 13))
	_halo(c, mid, 101, 396, 14, Color("fff0a6ac"))
	var half := maxf(116, 28 + caption.get_minimum_size().x * 0.5)
	for side: int in [-1, 1]:
		_halo(c, mid + side * (mid - 72), 58, 109, 80, Color("ffba5e66"))
		if receipt or half > 182:
			continue
		var x := mid + side * half
		var y := 57.0
		var a := Vector2(x, y)
		var b := Vector2(mid + 202 * side, y)
		var h := Vector2(side * 11, 0)
		var v := Vector2(0, 3)
		c.draw_polyline(PackedVector2Array([a, b - h - v, b, b - h + v, a]), Color("f6b347"), 1.0, true)
		c.draw_line(a, b, CREAM, 1.0, true)
		stone(c, b, Vector2(8, 10), GOLD)
		stone(c, b, Vector2(5, 7), Color("25dfff"))
		c.draw_texture_rect(STAR, Rect2(b - Vector2(14, 14), Vector2(28, 28)), false, Color("fff1b6ad"))
		c.draw_texture_rect(STAR, Rect2(mid + side * (mid - 14) - 18, -6, 32, 32), false, CREAM)
	stone(c, Vector2(mid, 103), Vector2(16, 12), GOLD)
	stone(c, Vector2(mid, 103), Vector2(10, 8), Color("2ddfff"))


static func panel(c: Control, kind: String) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	if r.size.x < 24 or r.size.y < 24:
		return
	if kind in ["ready", "doing", "taken", "later", "milestone", "partner"]:
		_entry(c, r, kind)
		return
	var color: Color = PALETTE[kind]
	var scale := 0.65 if r.size.y >= 140 else 0.49
	_shadow(c, r.grow(-3), 14, 5, 0.45)
	_skin(c, CARD, r, Vector2(42, 42), scale)
	var inset := 12 * scale
	band(c, r.grow(-inset), 12 * scale, Color(color, 0.58), Color(color.darkened(0.68), 0.65))
	_halo(c, r.size.x * 0.35, r.size.y * 0.36, r.size.x * 0.62, r.size.y * 0.7, Color(color, 0.36))
	if kind == "gold":
		_halo(c, r.size.x * 0.48, inset, r.size.x * 0.78, 10, Color("ffcb72ad"))


## 원화의 재질만 둥근 면에 맞춘다. 외곽 금장은 큰 창과 주요 보상에 남긴다.
static func _surface(c: Control, r: Rect2, radius: float, tex: Texture2D, top: Color, bottom: Color) -> void:
	var contour := PackedVector2Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var core := r.grow(-radius)
	for i: int in 4:
		var center := core.position + Vector2(core.size.x if i in [0, 3] else 0.0, core.size.y if i <= 1 else 0.0)
		for j: int in 6:
			var pt := center + Vector2.from_angle(PI * 0.5 * (i + j * 0.2)) * radius
			var t := (pt - r.position) / r.size
			contour.append(pt)
			colors.append(top.lerp(bottom, t.y))
			uv.append(Vector2(0.16, 0.24) + t * Vector2(0.68, 0.5))
	c.draw_polygon(contour, colors, uv, tex)


static func _entry(c: Control, r: Rect2, kind: String) -> void:
	var base := Color("1a2945")
	var accent := Color("79b9eb")
	match kind:
		"ready", "milestone":
			base = Color("243452")
			accent = Color("ffcc70")
		"taken":
			base = Color("163740")
			accent = Color("60d3af")
		"partner":
			base = Color("292950")
			accent = Color("c5acf7")
	var inset := 8.0 if kind in ["doing", "ready", "waiting", "taken"] else 12.0
	var tile := UiTheme.box(base, Color(accent, 0.14), 1, 0, int(inset))
	c.draw_style_box(tile, r)
	var tone := Color("f7ad43") if kind == "ready" else accent
	_surface(c, r.grow(-1.0), inset - 1, CARD, Color(1.05, 1.1, 1.38, 0.35), Color(0.28, 0.32, 0.65, 0.5))
	var light_x := 49.0 if r.size.x > 420 else r.size.x * 0.5
	_halo(c, light_x, r.size.y * 0.5, 204, minf(154, r.size.y * 1.4), Color(tone, 0.28))
	if kind == "ready":
		band(c, r.grow(-1), 6, Color("f6ce7a0f"), Color("f6aa4e08"))
		c.draw_style_box(UiTheme.box(accent, accent, 0, 0, 2), Rect2(1, 13, 4, r.size.y - 26))
		_halo(c, 9, r.size.y * 0.5, 16, r.size.y - 28, Color("ffd867a6"))


static func secondary(c: Button, reward: bool, taken: bool) -> void:
	if c.size.x < 30 or c.size.y < 32:
		return
	var down := c.get_draw_mode() == BaseButton.DRAW_PRESSED
	var hover := c.get_draw_mode() == BaseButton.DRAW_HOVER
	var rect := Rect2(2, 4, c.size.x - 4, c.size.y - 10)
	var ink := Color("fff2cf") if reward else Color("c6edff")
	if not c.disabled:
		var edge := Color("ffd784") if reward else Color("589ac5")
		var fill := Color("ffdd94") if reward else Color("244673")
		if hover:
			fill = fill.lightened(0.14)
		if down:
			fill = fill.darkened(0.16)
			rect.position.y += 4
		else:
			var foot := Color("995329") if reward else Color("0b162f")
			c.draw_style_box(UiTheme.box(foot, foot, 0, 0, 14), Rect2(rect.position + Vector2(0, 4), rect.size))
		c.draw_style_box(UiTheme.box(fill, edge, 1, 0, 14), rect)
		var lit := Color(1, 1.06, 1.45, 0.5) if reward else Color(1, 1.3, 1.6, 0.75)
		var shade := Color(0.91, 0.7, 0.46, 0.52) if reward else Color(0.18, 0.55, 0.9, 0.64)
		_surface(c, rect.grow(-1.5), 12, SMALL if reward else MOVE, shade if down else lit, shade)
		if not down:
			_halo(c, rect.get_center().x, rect.position.y + 6, rect.size.x - 21, 12, Color("ffffff62"))
			c.draw_line(rect.position + Vector2(14, 2), rect.position + Vector2(rect.size.x - 14, 2), Color("fffbe7a6"), 1.4, true)
		if reward:
			ink = Color("512608")
	else:
		ink = Color("91ebc1") if taken else Color("9caabd")
	var font := c.get_theme_font("font")
	var px := mini(c.get_theme_font_size("font_size"), 23)
	var badge := taken and font.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 44 < c.size.x
	var offset := 13.0 if badge else 0.0
	while px > 13 and font.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > rect.size.x - 12 - 2 * offset:
		px -= 1
	var center := rect.get_center()
	var baseline := Vector2(offset, roundf(center.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5))
	if badge:
		var at := center - Vector2(font.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5 + 5, 0)
		c.draw_circle(at, 11.0, Color("41c39a"), true, -1, true)
		c.draw_polyline(PackedVector2Array([at + Vector2(-6, 0), at + Vector2(-1, 5), at + Vector2(6, -5)]), NIGHT, 3.0, true)
	c.draw_string(font, baseline, c.text, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, px, ink)


## 보석 모양의 닫기 단추. 광택은 테두리 안쪽에서만 이동한다.
static func _disc(c: Control, at: Vector2, radius: float, top: Color, bottom: Color) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i: int in 48:
		var dir := Vector2.from_angle(TAU * i / 48.0)
		points.append(at + dir * radius)
		colors.append(top.lerp(bottom, dir.y * 0.5 + 0.5))
	c.draw_polygon(points, colors)
	points.append(points[0])
	c.draw_polyline(points, Color(top.lerp(bottom, 0.5), 0.5), 1.1, true)


static func _close(c: Button, down: bool, over: bool) -> void:
	var at := c.size * 0.5 + Vector2(0, 3 if down else 0)
	c.draw_circle(c.size * 0.5 + Vector2(0, 3), 30, Color("170d1d"), true, -1, true)
	_disc(c, at, 29, Color("fffbd9"), Color("b6651a"))
	_disc(c, at, 27, Color("df831b"), Color("ffe99b"))
	if c.disabled:
		_disc(c, at, 24, Color("545275"), Color("28283d"))
	else:
		_disc(c, at, 24, Color("630e17"), Color("94131f"))
		_disc(c, at, 22, Color("a52427") if down else (Color("ff9565") if over else Color("fc6440")), Color("971424"))
		_halo(c, at.x, at.y + 15, 33, 10, Color("ff852484"))
	if not down and not c.disabled:
		c.draw_arc(at, 20, PI + 0.55, TAU - 0.55, 24, Color("ffd8a786"), 2.0, true)
	for depth: int in [2, 0]:
		for side: int in [-1, 1]:
			var v := Vector2(8.5, 8.5 * side)
			var color := Color("6a1117") if depth else Color("fffae1")
			var p := at + Vector2(0, depth)
			c.draw_line(p - v, p + v, color, 6, true)
			for pt: Vector2 in [p - v, p + v]:
				c.draw_circle(pt, 3.0, color, true, -1, true)


static func button(c: Button, primary: bool, close: bool, tab: bool, gleam: float) -> void:
	if c.size.x < 30 or c.size.y < 32:
		return
	var down := c.get_draw_mode() == BaseButton.DRAW_PRESSED
	var over := c.get_draw_mode() == BaseButton.DRAW_HOVER
	if close:
		_close(c, down, over)
		return
	var bright := primary and not c.disabled
	var hero := primary and not tab and c.size.x >= 256 and c.size.y >= 74
	var drop := 4.0 if down else 0.0
	var rect := Rect2(0, drop, c.size.x, c.size.y - drop)
	var at := rect.get_center() + Vector2(0, 0 if down else -2)
	var tint := Color("b9a5a0") if down else (Color(1.12, 1.12, 1.12) if over else Color.WHITE)
	if not c.disabled:
		_shadow(c, Rect2(4, 4, c.size.x - 8, c.size.y - 6), 18, 3 if down else 6, 0.52)
	if c.disabled:
		_skin(c, MOVE, rect.grow(-2), Vector2(42, 39), 0.64, Color("918e9c"))
	elif tab:
		_skin(c, SELECTED if bright else PILL, rect, Vector2(36, 24), 1.0, tint)
	elif hero:
		_skin(c, CLAIM_DOWN if down else CLAIM, rect, Vector2(54, 44), rect.size.y / 112.0, Color.WHITE if down else tint)
	elif bright:
		_skin(c, SMALL, rect, Vector2(35, 37), rect.size.y / 96.0, tint)
	else:
		_skin(c, MOVE, rect, Vector2(42, 38), rect.size.y / 96.0, tint)
		_halo(c, at.x, at.y - 3, rect.size.x - 20, rect.size.y - 16, Color("2989ff92") if not down else Color("112a4385"))
	if bright and not down:
		_halo(c, at.x, at.y - rect.size.y * 0.25, rect.size.x - 21, 17, Color("fffad678"))
		if hero:
			if gleam < 1.0:
				var light := sin(gleam * PI)
				var x := lerpf(39.0, rect.size.x - 39.0, gleam)
				_halo(c, x, at.y, minf(176, c.size.x * 0.32), rect.size.y * 0.66, Color(CREAM, 0.4 * light))
				_halo(c, x, at.y - rect.size.y * 0.32, 106, 15, Color(Color.WHITE, 0.86 * light))
			c.draw_texture_rect(STAR, Rect2(rect.end.x - 82, -9, 48, 36), false, CREAM)
	_caption(c, at, bright, hero and bright, down)


static func _caption(c: Button, at: Vector2, bright: bool, hero: bool, down: bool) -> void:
	var font := c.get_theme_font("font")
	var px := c.get_theme_font_size("font_size")
	var icon := roundf(c.size.y * 0.54) if hero else 0.0
	var padding := 76.0 if hero else 32.0
	var room := c.size.x - padding
	if font.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + icon > room:
		icon = 0.0
	while px > 12 and font.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	var length := font.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := roundf(at.x - (length + icon) * 0.5)
	if icon > 0:
		var art := SUMMON if c.text == T.t("event.go_gacha") else LOOT
		var area := Rect2(x - 6, at.y - icon * 0.5, icon, icon)
		_halo(c, x + icon * 0.5 - 6, at.y, icon * 1.6, icon * 1.35, Color("fff8bcba"))
		c.draw_texture_rect(art, area, false, Color("dec2aa") if down else Color.WHITE)
	var origin := Vector2(x + icon, roundf(at.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5))
	var edge := Color("ffec9c") if bright else Color("0a1326")
	var text := Color("431800") if bright else (Color("c6ccd8") if c.disabled else Color("fffdf3"))
	c.draw_string_outline(font, origin, c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3 if bright else 4, edge)
	c.draw_string(font, origin, c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, text)


## 사각형에 두 색을 잇는 그라데이션 (위 → 아래, horizontal 이면 왼쪽 → 오른쪽). 첫 실행 로딩 화면도 쓰는 가벼운 그리기라 여기에 둔다
static func vignette(c: Control, rect: Rect2, a: Color, b: Color, horizontal := false) -> void:
	var p := rect.position
	var q := rect.end
	c.draw_polygon(PackedVector2Array([p, Vector2(q.x, p.y), q, Vector2(p.x, q.y)]),
			PackedColorArray([a, b if horizontal else a, b, a if horizontal else b]))
