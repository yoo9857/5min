## 책에 끼운 종이 쪽지: 가로 도감의 정렬 목록 (용사 · 무기가 같이 쓴다). 고른 줄 = 남색 물감, 나머지 = 잉크로 적은 줄.
extends Control

signal chosen(key: String)

const Album := preload("res://game/app/pages/collection_album.gd")
const SHEET := preload("res://art/collection/album/dye_slip.png")
const ROW := 46.0
const WIDE := 236.0
## 쪽지의 잉크 테 안쪽 여백
const PAD := Vector2(17.0, 19.0)
const CORNER := Vector2(26.0, 26.0)
const UNFOLD_SEC := 0.16

var _rows := VBoxContainer.new()
var _now := ""
var _unfold: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rows.add_theme_constant_override("separation", 0)
	ShopSkin.place(self, _rows, PAD.x, PAD.y, -PAD.x, -PAD.y)
	hide()


## 정렬 단추의 오른쪽 끝에 맞춰 편다. 아래에 자리가 없으면 위로 (spot = 부모 좌표의 단추 자리, wide = 적어도 이만큼 넓게)
func offer(keys: Array, now: String, spot: Rect2, room: float, wide := WIDE) -> void:
	_now = now
	while _rows.get_child_count() < keys.size():
		_rows.add_child(_row())
	var need := 0.0
	for i: int in _rows.get_child_count():
		var row: Button = _rows.get_child(i)
		row.visible = i < keys.size()
		if row.visible:
			row.set_meta("key", keys[i])
			row.text = T.t(str(keys[i]))
			var tone := Album.CREAM if keys[i] == now else Album.INK
			for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
				row.add_theme_color_override(state, tone)
			need = maxf(need, row.get_theme_font("font").get_string_size(row.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 44.0)
			row.queue_redraw()
	size = Vector2(maxf(wide, need + PAD.x * 2.0), ROW * keys.size() + PAD.y * 2.0)
	var below := spot.end.y + size.y + 4.0 <= room
	position = Vector2(spot.end.x - size.x, spot.end.y + 4.0 if below else spot.position.y - size.y - 4.0)
	pivot_offset = Vector2(size.x, 0.0 if below else size.y)
	show()
	queue_redraw()
	if _unfold != null:
		_unfold.kill()
	_unfold = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_unfold.tween_property(self, "scale", Vector2.ONE, UNFOLD_SEC).from(Vector2(0.97, 0.86))
	_unfold.tween_property(self, "modulate:a", 1.0, UNFOLD_SEC * 0.7).from(0.0)


func _row() -> Button:
	var row := Button.new()
	row.custom_minimum_size.y = ROW
	ClickFx.sounds(row, "pen_tick")
	row.focus_mode = Control.FOCUS_NONE
	row.add_theme_font_size_override("font_size", 22)
	row.add_theme_constant_override("outline_size", 0)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		row.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	row.draw.connect(_ink_row.bind(row))
	row.pressed.connect(func() -> void: chosen.emit(str(row.get_meta("key"))))
	return row


## 단추의 글자는 draw 신호보다 먼저 그려지므로, 고른 줄의 물감은 쪽지가 직접 깐다 (_draw). 여기서는 줄 사이의 잉크만
func _ink_row(row: Button) -> void:
	if row.get_index() > 0:
		var middle := row.size.x * 0.5
		var faint := Color(Album.FAINT, 0.0)
		var ink := Color(Album.FAINT, 0.42)
		row.draw_polyline_colors(PackedVector2Array([Vector2(10, 0), Vector2(middle, 0), Vector2(row.size.x - 10, 0)]), PackedColorArray([faint, ink, faint]), 1.2, true)
	queue_redraw()


func _draw() -> void:
	for i: int in 4:
		draw_style_box(UiTheme.box(Color("2b14081c"), Color.TRANSPARENT, 0, 0, 6 + i * 3), Rect2(Vector2(0, 3), size).grow(1.0 + i * 3.0))
	Album.piece(self, SHEET, Rect2(Vector2.ZERO, size), CORNER, 1.0)
	for node: Node in _rows.get_children():
		var row := node as Button
		if not row.visible:
			continue
		var spot := Rect2(_rows.position + row.position, row.size)
		if row.get_meta("key") == _now:
			Album.strip(self, spot.grow_individual(-2, -2, -2, -2), true, false)
		elif row.is_hovered():
			draw_style_box(UiTheme.box(Color(Album.FAINT, 0.15), Color.TRANSPARENT, 0, 0, 8), spot.grow_individual(-4, -3, -4, -3))
