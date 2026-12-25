## 로비 상단과 용사 도감의 공통 금속 테두리. 눌러도 입력 영역은 고정한다.
extends Button

enum Face { PROFILE, COIN, GEM, SETTINGS, ENHANCE, DEPLOY, ACTIVE, LOCKED, SUMMON, COMMUNITY, MATERIAL, BLESS }

const Album := preload("res://game/app/pages/collection_album.gd")
const GLOW := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
const EDGE := Color("130e20")
const LIGHT := Color("ffefb1")
const GOLD := Color("f0b450")
## 재화 칸의 빛
const PURSES := { Face.COIN: Color("ffbf33"), Face.GEM: Color("ff5a51") }
const PALETTE := {
	Face.ENHANCE: [Color("227aba"), Color("16377a")],
	Face.DEPLOY: [Color("ffdb65"), Color("df7714")],
	Face.ACTIVE: [Color("20636a"), Color("103144")],
	Face.LOCKED: [Color("424862"), Color("24263e")],
	Face.SUMMON: [Color("ffdb65"), Color("df7714")],
	Face.BLESS: [Color("54469f"), Color("1c1450")],
}

## 책 위(가로 도감)의 글자색. 붉은 물감은 하나뿐 — 고르는 단추
const PRINT := {
	Face.ENHANCE: Color("fff3d6"), Face.DEPLOY: Color("fff3d6"), Face.SUMMON: Color("fff3d6"), Face.BLESS: Color("fff0c4"),
	Face.ACTIVE: Color("4a2c17"), Face.LOCKED: Color("8b6238"),
}

## 책 위에서 글 앞에 새기는 금니 문양 (deploy_mark: 용사 = 출전 깃발, 무기 = 장착)
const MARKS := { Face.DEPLOY: "deploy", Face.ACTIVE: "chosen", Face.SUMMON: "summon" }
var deploy_mark := "deploy":
	set(value):
		deploy_mark = value
		_mark()
## 남색 단추의 문양 (비우면 없음)
var side_mark := "":
	set(value):
		side_mark = value
		_mark()
var _own_symbol: Texture2D
var paper := false:
	set(value):
		paper = value
		material = null
		if value:
			var shine := ShaderMaterial.new()
			shine.shader = Album.GILT_INK
			material = shine
		_mark()
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if value else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		_tint_caption()
		_layout()
		queue_redraw()
var vip_badge: Control
## 서랍의 재화 줄(Face.MATERIAL)의 빛 · 얻는 곳이 있으면 (+)
var halo := GOLD
var more := true
var _face := Face.PROFILE
var _caption: Label
var _symbol: TextureRect
var symbol_size := 50
var _glint: Tween
var _phase := 1.0


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	set_meta(ClickFx.KEEP_SCALE, true)
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, empty)
	for key: String in ["font_color", "font_hover_color", "font_disabled_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(key, Color.TRANSPARENT)
	add_theme_constant_override("outline_size", 0)
	clip_text = true
	resized.connect(_layout)


func display(face: Face, caption := "", symbol: Texture2D = null) -> void:
	if _face == face and text == caption and (_symbol == null or _own_symbol == symbol):
		return
	_face = face
	if caption != "":
		text = caption
		if _caption == null:
			_symbol = TextureRect.new()
			_symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_symbol.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(_symbol)
			_caption = ShopSkin.text("", 30, ShopSkin.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
			add_child(_caption)
		_own_symbol = symbol
		_mark()
		_caption.text = caption
		_tint_caption()
		_layout()
	queue_redraw()


func _tint_caption() -> void:
	if _caption == null or not PRINT.has(_face):
		return
	var bright := _face == Face.DEPLOY or _face == Face.SUMMON
	_caption.add_theme_constant_override("outline_size", 0 if bright or paper else 4)
	_caption.add_theme_color_override("font_color", PRINT[_face] if paper else Color("4c220c") if bright else Color("deffeb") if _face == Face.ACTIVE else ShopSkin.IVORY)


## 책 위의 단추: 종이에 칠한 물감. 이미 고른 것 · 못 쓰는 것은 잉크 선만
func _print(down: bool, hover: bool) -> void:
	var plate := Rect2(0, 1.0 if down else 0.0, size.x, size.y)
	var resting := _face == Face.ACTIVE or _face == Face.LOCKED
	Album.bar(self, Album.SEPIA if resting else Album.NAVY if _face == Face.ENHANCE or _face == Face.BLESS else Album.CRIMSON, plate, down and not resting, hover and not resting)


func _mark() -> void:
	if _symbol == null:
		return
	_symbol.texture = _own_symbol
	_symbol.modulate = Color.WHITE
	if paper:
		_symbol.texture = null
		if MARKS.has(_face):
			_symbol.texture = Album.gilt(deploy_mark if _face == Face.DEPLOY else str(MARKS[_face]))
		elif side_mark != "":
			_symbol.texture = Album.gilt(side_mark)
		if _face == Face.ACTIVE:
			_symbol.modulate = Color("b98a5c")
	_symbol.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if paper else CanvasItem.TEXTURE_FILTER_LINEAR


func _layout() -> void:
	if material != null:
		(material as ShaderMaterial).set_shader_parameter("width", size.x)
	if _caption == null or size.x < 70:
		return
	var side := 0 if _symbol.texture == null else 46 if paper else symbol_size
	var gap := mini(10,roundi(side*0.23))
	var px := mini(31, int(size.y * 0.44)) if side < 50 else 31
	_symbol.visible = side > 0
	var room := size.x - (92 if paper and side > 0 else 66 if paper else 44) - side - gap
	var font := _caption.get_theme_font("font")
	while px > 14 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	var width := ceili(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 2
	var left := roundf((size.x - side - gap - width) * 0.5)
	_symbol.position = Vector2(left, roundf((size.y - side) * 0.5) - 1)
	_symbol.size = Vector2.ONE * side
	_caption.add_theme_font_size_override("font_size", px)
	_caption.position = Vector2(left + side + gap, -1)
	_caption.size = Vector2(width, size.y)


func _draw() -> void:
	if size.x < 64 or size.y < 35:
		return
	var down := get_draw_mode() == BaseButton.DRAW_PRESSED
	var hover := get_draw_mode() == BaseButton.DRAW_HOVER
	if _face == Face.PROFILE:
		_profile(down, hover)
		return
	if PURSES.has(_face) or _face == Face.MATERIAL:
		_currency(down, hover)
		return
	if _face == Face.SETTINGS or _face == Face.COMMUNITY:
		_tool(down, hover, preload("res://art/ui/battle/opt_gear.png") if _face == Face.SETTINGS else preload("res://art/ui/battle/opt_language.png"))
		return
	if paper and PRINT.has(_face):
		_print(down, hover)
		return
	var drop := 5.0
	var cut := 15.0
	var rim := Color("8c94a6") if _face == Face.LOCKED else GOLD
	var plate := Rect2(1, drop - 1.0 if down else 0.0, size.x - 2, size.y - drop)
	var face_top: Color = PALETTE[_face][0]
	var face_bottom: Color = PALETTE[_face][1]
	if down:
		face_top = face_top.darkened(0.3)
	elif hover:
		face_bottom = face_bottom.lightened(0.1)
		face_top = face_top.lightened(0.1)
	_band(Rect2(1, drop, plate.size.x, plate.size.y), cut, Color("4c2a1b"), EDGE)
	_band(plate, cut, EDGE, EDGE)
	_band(plate.grow(-1.5), cut - 1, LIGHT, rim.darkened(0.36))
	var inset := 5.5
	_band(plate.grow(-inset), cut - 3, Color("784113"), EDGE)
	var fill := plate.grow(-inset - 2.0)
	_band(fill, cut - 5, face_top, face_bottom)
	_band(Rect2(fill.position, fill.size * Vector2(1, 0.46)), cut - 5, Color("fffbea36"), Color("fff9ef04"))
	draw_line(Vector2(plate.position.x + cut + 3, fill.position.y + 0.6), Vector2(plate.end.x - cut - 3, fill.position.y + 0.6), Color("fff9d075"), 1.2, true)
	var shine := Rect2(plate.position.x + 31, plate.end.y - 16, plate.size.x - 62, 24)
	draw_texture_rect(GLOW, shine, false, Color(LIGHT, 0.72))
	for x: float in [plate.position.x + 4.0, plate.end.x - 4.0]:
		_jewel(Vector2(x, plate.get_center().y), Color("82f7ff") if _face == Face.ENHANCE else LIGHT)
	if not disabled:
		draw_texture_rect(STAR, Rect2(plate.end.x - 64, plate.position.y - 10, 40, 26), false, Color("fffdeb"))


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(point) or (
			vip_badge != null and Rect2(vip_badge.position, Vector2.ONE * vip_badge.size.y).has_point(point))


func _profile(down: bool, hover: bool) -> void:
	if vip_badge != null and vip_badge.visible:
		vip_badge.self_modulate = Color("d0b09a") if down else Color(1.1, 1.07, 1.03) if hover else Color.WHITE
		return
	var r := Rect2(26, 6, size.x - 26, size.y - 14)
	var base := Color("244f94") if hover else Color("20447b")
	_band(r, 14, Color("facf7c"), Color("ae6825"))
	_band(r.grow(-1.5), 13, Color("171532"), EDGE)
	_band(r.grow(-3), 12, base if down else base.lightened(0.23), Color("101938"))
	_jewel(Vector2(r.end.x - 2, r.get_center().y), LIGHT)
	_band(Rect2(r.position + Vector2(3, 3), Vector2(r.size.x - 6, 21)), 9, Color("d7f4ff29"), Color("cce2ff00"))
	draw_texture_rect(GLOW, Rect2(61, r.end.y - 9, size.x - 83, 16), false, Color("ffdc8373"))
	draw_texture_rect(STAR, Rect2(size.x - 55, -4, 27, 20), false, LIGHT)


## 재화 칸 (금테는 lobby_top 의 판이 그린다): 그림 뒤의 빛 · 칸막이 · 지나가는 반짝임. 서랍의 줄은 (+) 까지
func _currency(down: bool, hover: bool) -> void:
	var own: Color = PURSES.get(_face, halo)
	var line := _face == Face.MATERIAL
	var tall := size.y if line else 56.0
	if hover or down:
		draw_texture_rect(GLOW, Rect2(-size.x * 0.1, -tall * 0.2, size.x * 1.2, tall * 1.4), false, Color(own, 0.34 if down else 0.22))
	draw_texture_rect(GLOW, Rect2(-12, tall * 0.5 - 38, 92, 76), false, Color(own, 0.50))
	if line and more:
		plus(self, Vector2(size.x - 24, tall * 0.5), down, 0.92)
	elif _face == Face.GEM:
		thread(self, Vector2(-2, 11), Vector2(-2, tall - 11))
	if _phase < 1.0:
		var point := Vector2(lerpf(20, size.x - 16, _phase), tall * 0.5 - 20)
		var shine := sin(_phase * PI)
		draw_texture_rect(GLOW, Rect2(point - Vector2(60, 26), Vector2(120, 92)), false, Color(own, shine * 0.8))
		draw_texture_rect(STAR, Rect2(point - Vector2(22, 22), Vector2(44, 44)), false, Color(Color.WHITE, shine))


## 양 끝이 스러지는 금실 (칸막이 · 줄 사이)
static func thread(c: Control, from: Vector2, to: Vector2) -> void:
	var clear := Color(GOLD, 0.0)
	c.draw_polyline_colors(PackedVector2Array([from, from.lerp(to, 0.5), to]), PackedColorArray([clear, Color(GOLD, 0.62), clear]), 1.4, true)


## 더 얻는 자리의 금빛 동그라미와 (+). k = 크기
static func plus(c: Control, at: Vector2, down: bool, k: float) -> void:
	c.draw_set_transform(at, 0.0, Vector2.ONE * k)
	c.draw_circle(Vector2.ZERO, 15.7, EDGE, true, -1, true)
	c.draw_circle(Vector2.ZERO, 14.4, Color("fbd47b"), true, -1, true)
	c.draw_circle(Vector2.ZERO, 13.2, Color("773c18"), true, -1, true)
	c.draw_circle(Vector2.UP, 12, Color("ffc249") if not down else Color("dc882c"), true, -1, true)
	c.draw_arc(Vector2.UP, 11, -PI * 0.93, -PI * 0.07, 18, LIGHT, 1.2, true)
	for axis: Vector2 in [Vector2.DOWN, Vector2.RIGHT]:
		c.draw_line(Vector2.UP - axis * 7, Vector2.UP + axis * 7, Color("58230d"), 4.4, true)
	c.draw_set_transform(Vector2.ZERO)


func flash() -> void:
	if _glint != null:
		_glint.kill()
	_glint = create_tween()
	_glint.tween_method(_shine, 0.0, 1.0, 0.44)


func _shine(t: float) -> void:
	_phase = t
	queue_redraw()


func _tool(down: bool, hover: bool, picture: Texture2D) -> void:
	var c := size * 0.5 - Vector2(0, 1)
	var r := Rect2(c - Vector2.ONE * 31, Vector2.ONE * 62)
	_band(Rect2(r.position + Vector2.DOWN * 3, r.size), 16, Color("6a3b20"), EDGE)
	_band(r, 16, LIGHT, Color("ab6729"))
	_band(r.grow(-2.3), 15, Color("5c310f"), Color("29102a"))
	_band(r.grow(-4.0), 14, Color("657fad") if hover else Color("445a89"), Color("0e1734"))
	var width := 46.0 if down else 50.0
	draw_texture_rect(picture, Rect2(c - Vector2.ONE * width * 0.5, Vector2.ONE * width), false)


func _jewel(at: Vector2, tone: Color) -> void:
	var a := Vector2(0, 12)
	var b := Vector2(5, 0)
	draw_colored_polygon(PackedVector2Array([at - a, at + b, at + a, at - b]), Color("6b3514"))
	draw_polygon(PackedVector2Array([at - a * 0.8, at + b * 0.8, at + a * 0.8, at - b * 0.8]),
			PackedColorArray([Color.WHITE, GOLD, tone.darkened(0.38), tone]))


## 낮은 단추의 상단 광택도 양쪽 절단선이 교차하지 않게 한다.
func _band(r: Rect2, cut: float, top: Color, bottom: Color) -> void:
	cut = minf(cut, minf(r.size.x, r.size.y) * 0.48)
	var a := r.position
	var b := r.end
	var h := Vector2(cut, 0)
	var v := Vector2(0, cut)
	var rt := Vector2(b.x, a.y)
	var lb := Vector2(a.x, b.y)
	var points := PackedVector2Array([a + h, rt - h, rt + v, b - v, b - h, lb + h, lb - v, a + v])
	var colors := PackedColorArray()
	for point: Vector2 in points:
		colors.append(top.lerp(bottom, (point.y - a.y) / r.size.y))
	draw_polygon(points, colors)
