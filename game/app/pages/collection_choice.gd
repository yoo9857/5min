## 도감의 능력치/스킬 책갈피와 전체/보유 필터. 눌림은 테두리 안쪽에만 반영한다.
extends Button

const GLOW := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
const STATS := preload("res://art/collection/trim/stats.svg")
const SKILLS := preload("res://art/collection/trim/skills.svg")
const Album := preload("res://game/app/pages/collection_album.gd")
const GOLD := Color("ffd582")
const LIGHT := Color("fff6c8")
const INK := Color("291935")
const TIGHT := 124.0

var _key := ""
var _filter := false
var _sort := false
var _on := false
var _label: Label
var _burst: Tween
var _phase := 1.0
## 책 위(가로 화면): 금속 판 대신 잉크 선 · 남색 물감
var paper := false:
	set(value):
		paper = value
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if value else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		if _label != null:
			highlight(_on, false)


func setup(key: String, sort_menu := false) -> void:
	_key = key
	_sort = sort_menu
	_filter = _sort or key in ["collection.all", "collection.owned"]
	ClickFx.sounds(self, "paper_open" if _sort else "pen_tick")
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state: String in ["normal", "pressed", "hover", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	accessibility_name = T.t(key)
	_label = ShopSkin.text(T.t(key), 22, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	_label.add_theme_constant_override("outline_size", 3)
	ShopSkin.place(self, _label, 9 if _sort else 38 if _filter else 49, 1, -36 if _sort else -10, -2)
	ShopSkin.fit(_label, 22, 17 if _sort else 15)
	resized.connect(_seat)


func sort_caption(key: String) -> void:
	_label.text = T.t(key)
	accessibility_name = _label.text
	var font := _label.get_theme_font("font")
	var px := 22
	while px > 17 and font.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > _label.size.x:
		px -= 1
	_label.add_theme_font_size_override("font_size", px)


func highlight(on: bool, animate: bool) -> void:
	_on = on
	var color := Color("502812") if _filter and on else LIGHT if on else Color("d2dfed")
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_constant_override("outline_size", 0 if _filter and on else 3)
	if paper:
		_label.add_theme_color_override("font_color", LIGHT if on else Album.INK)
		_label.add_theme_constant_override("outline_size", 0)
	_seat()
	if _burst != null:
		_burst.kill()
	_phase = 1.0
	if on and animate and is_visible_in_tree():
		_burst = create_tween()
		_burst.tween_method(_shine, 0.0, 1.0, 0.31)
	queue_redraw()


## 책 위의 단추가 좁으면(4:3 화면의 긴 영어) 아이콘을 줄여 글자 자리를 낸다
func _seat() -> void:
	if _sort:
		return
	_label.offset_left = (38 if size.x < TIGHT else 51) if paper else 38 if _filter else 49
	_label.offset_right = (-9 if size.x < TIGHT else -14) if paper else -10


func _shine(fraction: float) -> void:
	_phase = fraction
	queue_redraw()


func _draw() -> void:
	if size.x < 60 or size.y < 35:
		return
	if paper:
		_draw_strip()
		return
	var light := _filter and _on
	var sunken := get_draw_mode() == BaseButton.DRAW_PRESSED
	var plate := Rect2(1, 2 if sunken else 0, size.x - 2, size.y - 4)
	var rim := GOLD if _on else Color("94856e") if not _filter else Color("778bad")
	var color := Color("1471af") if _key == "collection.stats" else Color("783cbd")
	var face := Color("f7ab35") if light else color if _on else Color("344768")
	_band(Rect2(plate.position + Vector2(0, 3), plate.size), INK, Color("6c371b") if _on else INK, 12)
	_band(plate, Color("3a1c0a") if _on else INK, INK, 11)
	_band(plate.grow(-1.5), LIGHT if _on else rim.lightened(0.25), rim.darkened(0.34), 10)
	_band(plate.grow(-4.5 if _on else -3.0), Color("8a441d") if light else INK, rim, 8)
	var center := plate.grow(-6.0 if _on else -4.5)
	_band(center, face.lightened(0.28 if light else 0.1), face.darkened(0.08 if light else 0.55), 7)
	_band(Rect2(center.position, Vector2(center.size.x, center.size.y * 0.48)), Color("fff7d74a"), Color("ffe3e508"), 6)
	var mid := plate.get_center()
	if _on:
		draw_texture_rect(GLOW, Rect2(9, plate.end.y - 15, size.x - 18, 18), false, Color(face.lightened(0.38), 0.7))
		draw_line(Vector2(16, plate.position.y + 2), Vector2(plate.end.x - 16, plate.position.y + 2), LIGHT, 1.4, true)
		if not _filter:
			var arrow := Vector2(mid.x, plate.end.y - 3)
			_triangle(arrow, 10, Color("743414"))
			_triangle(arrow, 7.5, GOLD)
			_triangle(arrow, 4, LIGHT)
	else:
		draw_line(Vector2(15, 5), Vector2(size.x - 15, 5), Color("ffffff44"), 1.2)
	var icon_at := Vector2(25 if _filter else 30, mid.y)
	if _sort:
		_triangle(Vector2(size.x - 23, mid.y - 3), 7.0, Color("753812") if light else LIGHT)
	elif _filter:
		_filter_icon(icon_at, Color("753812") if light else Color("bfcbdf"))
	else:
		var radius := (23.0 if _on else 20.0) + 3.0 * sin(_phase * PI)
		var tex := STATS if _key == "collection.stats" else SKILLS
		draw_texture_rect(tex, Rect2(icon_at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false,
				Color.WHITE if _on else Color("ccd0ed"))
	if _on:
		var x := lerpf(16.0, size.x - 17, _phase)
		var r := 8.0 + 15.0 * sin(PI * _phase)
		draw_texture_rect(STAR, Rect2(x - r, 3 - r, 2 * r, 2 * r), false, LIGHT)


func _draw_strip() -> void:
	var down := get_draw_mode() == BaseButton.DRAW_PRESSED
	Album.strip(self, Rect2(0, 1 if down else 0, size.x, size.y), _on, is_hovered())
	if _sort:
		_triangle(Vector2(size.x - 23, size.y * 0.5 - 4), 6.5, GOLD if _on else Album.FAINT)
		return
	var side := minf(size.y - 13.0, 26.0 if size.x < TIGHT else 34.0)
	Album.emblem(self, _key, Rect2(10 if size.x < TIGHT else 15, (size.y - side) * 0.5, side, side))


func _band(rect: Rect2, top: Color, bottom: Color, cut: float) -> void:
	var a := rect.position
	var b := rect.end
	var points := PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x - cut, a.y),
		Vector2(b.x, a.y + cut), b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x + cut, b.y),
		Vector2(a.x, b.y - cut), a + Vector2(0, cut)])
	var colors := PackedColorArray()
	for point: Vector2 in points:
		colors.append(top.lerp(bottom, (point.y - a.y) / rect.size.y))
	draw_polygon(points, colors)


func _triangle(center: Vector2, r: float, tone: Color) -> void:
	draw_colored_polygon(PackedVector2Array([center - Vector2(r, 0), center + Vector2(r, 0), center + Vector2(0, r)]), tone)


func _filter_icon(at: Vector2, color: Color) -> void:
	if _key == "collection.all":
		for dx: int in [-6, 6]:
			for dy: int in [-6, 6]:
				draw_rect(Rect2(at + Vector2(dx, dy) - Vector2(4.5, 4.5), Vector2(9, 9)), color)
	else:
		draw_set_transform(at)
		draw_polyline(PackedVector2Array([Vector2(-10, -8), Vector2(0, -11), Vector2(10, -8),
			Vector2(9, 4), Vector2(0, 11), Vector2(-9, 4), Vector2(-10, -8), Vector2(0, -11)]), color, 2.5, true)
		draw_polyline(PackedVector2Array([Vector2(-5, -1), Vector2(-1, 3), Vector2(6, -5)]), color, 3.0, true)
		draw_set_transform(Vector2.ZERO)
