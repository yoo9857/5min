## 부품 격자 (타워 탭 보관함): 부품이 수백 개여도 화면에 보이는 줄의 칸만 만들어 돌려 쓴다 (넘기면 칸의 내용만 바뀐다).
## ScrollContainer 안에 넣어 쓴다. set_items(줄 사전 배열) 로 채우고, 칸을 누르면 picked(part_id).
## 칸 하나: 세트 그림(tab_cell / 장착 중이면 tab_cell_active) + 부품 그림 + 등급 색 띠 + 표시(장착 · 조합 · 지금보다 오르나 내리나).
## 줄 사전: { id, art(그림 id), rarity, equipped, combo, delta(초당 피해 변화), locked(아직 얻지 못함 → 그림을 어둡게) }
class_name PartGrid
extends Control

signal picked(part_id: String)

const COLUMNS := 5
const GAP := 8.0
## 화면 밖으로 미리 만들어 두는 줄 수 (빠르게 넘겨도 빈 줄이 안 보이게)
const SPARE_ROWS := 1
const RARITY_COLORS := { "common": Color(0.72, 0.72, 0.76), "rare": Color(0.35, 0.62, 1.0), "epic": Color(0.78, 0.47, 1.0), "legend": Color(1.0, 0.78, 0.25) }
const BAR := 7.0
const ART_PAD := 0.14
const BADGE_FONT := 15
const UP := Color(0.36, 0.95, 0.42)
const DOWN := Color(1.0, 0.42, 0.38)
const COMBO := Color(1.0, 0.82, 0.32)
const INK := Color(0.07, 0.06, 0.16)

var scroll: ScrollContainer
## 그림 id → 텍스처 (부르는 쪽이 준다: TowerArt.texture)
var art_of: Callable
var combo_text := ""
var equipped_text := ""
var _items: Array[Dictionary] = []
var _cells: Array[Button] = []
var _first := -1
var _art: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(_layout)


func set_items(items: Array[Dictionary]) -> void:
	_items = items
	_first = -1
	_layout()


func item_count() -> int:
	return _items.size()


func item_ids() -> Array[String]:
	var ids: Array[String] = []
	for item: Dictionary in _items:
		ids.append(str(item["id"]))
	return ids


## 지금 만들어져 있는 칸 수 (테스트: 부품 수와 상관없이 화면만큼만)
func live_cells() -> int:
	return _cells.size()


func cell_size() -> float:
	return maxf(24.0, (size.x - GAP * (COLUMNS - 1)) / COLUMNS)


func row_count() -> int:
	return ceili(float(_items.size()) / COLUMNS)


## 넘김 위치가 바뀌었을 때 (ScrollContainer 의 세로 막대 value_changed 에 잇는다)
func on_scrolled(_value: float = 0.0) -> void:
	_fill()


func _layout() -> void:
	var step := cell_size() + GAP
	custom_minimum_size.y = maxf(0.0, row_count() * step - GAP)
	var view := scroll.size.y if scroll != null else size.y
	var need := mini(_items.size(), (ceili(view / step) + 1 + SPARE_ROWS) * COLUMNS)
	while _cells.size() < need:
		var cell := Button.new()
		cell.focus_mode = Control.FOCUS_NONE
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			cell.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		cell.draw.connect(_draw_cell.bind(cell))
		cell.pressed.connect(_on_pressed.bind(cell))
		add_child(cell)
		_cells.append(cell)
	while _cells.size() > need:
		(_cells.pop_back() as Button).queue_free()
	_first = -1
	_fill()


## 보이는 첫 줄부터 칸을 다시 배정한다 (첫 줄이 그대로면 아무것도 안 한다)
func _fill() -> void:
	var step := cell_size() + GAP
	var top := float(scroll.scroll_vertical) if scroll != null else 0.0
	var first := clampi(int(floor(top / step)), 0, maxi(0, row_count() - 1)) * COLUMNS
	first = mini(first, maxi(0, (row_count() * COLUMNS) - _cells.size()))
	first -= first % COLUMNS
	if first == _first:
		return
	_first = first
	var side := cell_size()
	for i: int in _cells.size():
		var cell := _cells[i]
		var index := first + i
		cell.visible = index < _items.size()
		if not cell.visible:
			continue
		cell.set_meta("index", index)
		cell.position = Vector2((index % COLUMNS) * step, floor(float(index) / COLUMNS) * step)
		cell.size = Vector2(side, side)
		cell.queue_redraw()


func _on_pressed(cell: Button) -> void:
	var index := int(cell.get_meta("index", -1))
	if index >= 0 and index < _items.size():
		Sfx.play("click")
		picked.emit(str(_items[index]["id"]))


func _draw_cell(cell: Button) -> void:
	var index := int(cell.get_meta("index", -1))
	if index < 0 or index >= _items.size():
		return
	var item: Dictionary = _items[index]
	var box := Rect2(Vector2.ZERO, cell.size)
	var on := bool(item.get("equipped", false))
	var edge: Color = RARITY_COLORS.get(str(item.get("rarity", "common")), Color.WHITE)
	var skin := UiTheme.skin_or("tab_cell_active" if on else "tab_cell", UiTheme.box(Color(0.1, 0.09, 0.2, 0.95), edge, 3, 0, 12))
	cell.draw_style_box(skin, box)
	var tex := _texture(str(item.get("art", item["id"])))
	if tex != null:
		var room := box.grow(-box.size.x * ART_PAD)
		var scale_by := minf(room.size.x / tex.get_width(), room.size.y / tex.get_height())
		var shown := Vector2(tex.get_size()) * scale_by
		cell.draw_texture_rect(tex, Rect2(room.get_center() - shown * 0.5, shown), false, WeaponPage.LOCKED_TINT if bool(item.get("locked", false)) else Color.WHITE)
	var strip := Rect2(box.size.x * 0.2, box.size.y - BAR - 9.0, box.size.x * 0.6, BAR)
	cell.draw_rect(strip.grow(2.0), INK)
	cell.draw_rect(strip, edge)
	var font := cell.get_theme_default_font()
	if bool(item.get("combo", false)):
		_draw_badge(cell, font, combo_text, Vector2(8.0, 8.0), COMBO, false)
	if on:
		_draw_badge(cell, font, equipped_text, Vector2(box.size.x - 8.0, 8.0), UiTheme.GOLD, true)
	else:
		var delta := float(item.get("delta", 0.0))
		if absf(delta) >= 0.05:
			var tip := Vector2(box.size.x - 20.0, 22.0)
			var dir := -1.0 if delta > 0.0 else 1.0
			var shape := PackedVector2Array([tip + Vector2(0, 9 * dir), tip + Vector2(-9, -7 * dir), tip + Vector2(9, -7 * dir)])
			cell.draw_colored_polygon(shape, UP if delta > 0.0 else DOWN)
			shape.append(shape[0])
			cell.draw_polyline(shape, INK, 2.0, true)


## 그림은 한 번 받아 붙들고 있는다 (그리는 동안만 받으면 바로 풀려 흰 네모로 나온다)
func _texture(art_id: String) -> Texture2D:
	if not _art.has(art_id):
		_art[art_id] = art_of.call(art_id) if art_of.is_valid() else null
	return _art[art_id]


## 작은 꼬리표 (글자 + 색 판). right 면 at 이 오른쪽 위 모서리
func _draw_badge(cell: Button, font: Font, text: String, at: Vector2, fill: Color, right: bool) -> void:
	if text == "":
		return
	var need := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_FONT)
	var plate := Rect2(at + Vector2(-need.x - 10.0 if right else 0.0, 0.0), Vector2(need.x + 10.0, BADGE_FONT + 6.0))
	var back := StyleBoxFlat.new()
	back.bg_color = fill
	back.border_color = INK
	back.set_border_width_all(2)
	back.set_corner_radius_all(7)
	cell.draw_style_box(back, plate)
	cell.draw_string(font, plate.position + Vector2(5.0, BADGE_FONT + 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_FONT, INK)
