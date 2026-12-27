## 타워 책의 부품 카드들. 보이는 줄의 칸만 만들어 되쓴다. 카드를 끌어다 도면에 놓을 수 있다 (tower_draft).
class_name PartGrid
extends Control

signal picked(part_id: String)

## 작은 카드: 이름이 읽히는 가장 좁은 폭 · 가장 낮은 높이
const CARD := Vector2(104.0, 78.0)
## 영어처럼 이름이 긴 말에서 카드가 좁을 때(세로): 이름이 이 폭을 넘으면 카드를 넓힌다
const LONG_NAME := 112.0
const WIDE_CARD := 134.0
const GAP := 8.0
## 화면 밖으로 미리 만들어 두는 줄 수 (빠르게 넘겨도 빈 줄이 안 보이게)
const SPARE_ROWS := 1
const Forge := preload("res://game/app/pages/tower_skin.gd")
const Print := preload("res://game/app/pages/tower_print.gd")
const Spread := preload("res://game/app/pages/collection_spread.gd")
var scroll: ScrollContainer
## 손에 든 부품의 크기 (그림 한 점에 몇 px, 도면의 탑과 같게)
var hand_scale := 0.4
## 거르기 전의 부품 수: 걸러도 칸 높이가 출렁이지 않게
var expected := 0
## 세로 화면의 좁은 자리
var slim := false
var _least := CARD.x
var _chosen := ""
var _items: Array[Dictionary] = []
var _cells: Array[Button] = []
var _active := 0
var _first := -1
var _restore := -1.
var _glint := preload("res://game/app/pages/tower_inlay.gd").new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(_layout)
	add_child(_glint)
	_glint.z_index = 1


func set_items(items: Array[Dictionary]) -> void:
	_glint.stop()
	_restore = -1.
	_items = items
	_first = -1
	_least = CARD.x
	if slim:
		var font := get_theme_default_font()
		for item: Dictionary in items:
			if font.get_string_size(str(item["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > LONG_NAME:
				_least = WIDE_CARD
	_layout()


func highlight_equipped() -> void:
	if not is_visible_in_tree():
		return
	for i: int in _active:
		var cell := _cells[i]
		var index := int(cell.get_meta("index",-1))
		if cell.visible and index>=0 and index<_items.size() and _items[index].equipped:
			var item := _items[index]
			_glint.trace(cell.get_rect(),item.id,Forge.RANK[item.rarity])
			return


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
	return float(_roster()["height"])


## 도면에 매달린 부품을 목록에서도 표시한다
func choose(id: String) -> void:
	if _chosen == id:
		return
	_chosen = id
	for cell: Button in _cells:
		cell.queue_redraw()


func scroll_row() -> float:
	return float(scroll.scroll_vertical)/(cell_size()+GAP)


func restore_row(row: float) -> void:
	_restore = row
	_apply_position.call_deferred()


func _apply_position() -> void:
	if _restore < 0. or not is_visible_in_tree():
		return
	scroll.scroll_vertical = roundi(_restore*(cell_size()+GAP))
	_restore = -1.
	_fill()


var _columns: int:
	get:
		return int(_roster()["columns"])


func _roster() -> Dictionary:
	return Spread.roster(Vector2(size.x - 8.0, scroll.size.y), maxi(1, maxi(expected, _items.size())), CARD.y, _least, Vector2(_least, CARD.y))


func row_count() -> int:
	return ceili(float(_items.size()) / _columns)


## 넘김 위치가 바뀌었을 때 (ScrollContainer 의 세로 막대 value_changed 에 잇는다)
func on_scrolled(_value: float = 0.0) -> void:
	_fill()


func _layout() -> void:
	if size.x < 24. * _columns or (scroll != null and scroll.size.y <= 0.):
		return
	var step := cell_size() + GAP
	custom_minimum_size.y = maxf(0.0, row_count() * step - GAP)
	var view := scroll.size.y if scroll != null else size.y
	var need := mini(_items.size(), (ceili(view / step) + 1 + SPARE_ROWS) * _columns)
	_active = need
	while _cells.size() < need:
		var cell := Button.new()
		cell.focus_mode = Control.FOCUS_NONE
		cell.set_meta("no_click_fx", true)
		cell.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			cell.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		cell.draw.connect(_draw_cell.bind(cell))
		cell.button_down.connect(func() -> void:
			cell.set_meta("pressed_id",cell.get_meta("part_id",""))
			cell.set_meta("held",cell.get_local_mouse_position()))
		cell.set_drag_forwarding(_carry.bind(cell),Callable(),Callable())
		cell.pressed.connect(_on_pressed.bind(cell))
		add_child(cell)
		_cells.append(cell)
	if _cells.size() > need:
		for i: int in range(need, _cells.size()):
			_cells[i].hide()
	_first = -1
	_fill()


## 보이는 첫 줄부터 칸을 다시 배정한다 (첫 줄이 그대로면 아무것도 안 한다)
func _fill() -> void:
	var step := cell_size() + GAP
	var top := float(scroll.scroll_vertical) if scroll != null else 0.0
	var first := clampi(int(floor(top / step)), 0, maxi(0, row_count() - 1)) * _columns
	first = mini(first, maxi(0, (row_count() * _columns) - _active))
	first -= first % _columns
	if first == _first:
		return
	_glint.stop()
	_first = first
	var span := size.x
	if scroll!=null:
		span = minf(span,scroll.size.x-scroll.get_v_scroll_bar().get_combined_minimum_size().x-6.)
	var width := floorf((span-GAP*(_columns-1))/_columns)
	for i: int in _active:
		var cell := _cells[i]
		var index := first + i
		cell.visible = index < _items.size()
		if not cell.visible:
			continue
		var item := _items[index]
		cell.accessibility_name = Rarity.title(item.rarity) + " " + str(item.name)
		if item.equipped:
			cell.accessibility_name += " " + T.t(TowerPage.T_ON)
		elif item.locked:
			cell.accessibility_name += " " + T.t("collection.unowned")
		if item.combo:
			cell.accessibility_name += " " + T.t("tower.badge.combo")
		cell.accessibility_name += " " + str(item.role)
		cell.set_meta("index", index)
		cell.set_meta("part_id",item.id)
		cell.position = Vector2((index % _columns)*(width+GAP),floor(float(index)/_columns)*step)
		cell.size = Vector2(width,cell_size())
		cell.queue_redraw()


func _on_pressed(cell: Button) -> void:
	var index := int(cell.get_meta("index", -1))
	if index >= 0 and index < _items.size() and cell.get_meta("pressed_id","") == _items[index].id:
		Sfx.play("page_pick")
		picked.emit(str(_items[index]["id"]))


func _draw_cell(cell: Button) -> void:
	var index := int(cell.get_meta("index", -1))
	if index < 0 or index >= _items.size():
		return
	var item: Dictionary = _items[index]
	_seat_art(_plan_of(cell),item,cell)
	Print.part_card(cell,item,item.id == _chosen)


## 카드의 그림: 가진 것은 채색, 아직 없는 것은 도면의 잉크 그림
func _plan_of(cell: Button) -> TextureRect:
	if not cell.has_meta("plan"):
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		cell.add_child(pic)
		cell.set_meta("plan",pic)
	return cell.get_meta("plan")


func _seat_art(pic: TextureRect, item: Dictionary, cell: Button) -> void:
	pic.texture = Print.part_picture(str(item.art),item.locked)
	var room := Print.art_room(cell.size)
	pic.size = Vector2.ONE*minf(room.size.x,room.size.y)
	pic.position = room.get_center()-pic.size*0.5


## 카드를 끌면 부품을 손에 든다. 목록이 밀릴 만큼 길면 위아래로 끄는 것은 넘기기다
func _carry(at: Vector2, cell: Button) -> Variant:
	var index := int(cell.get_meta("index",-1))
	if index < 0 or index >= _items.size() or _items[index].locked or _items[index].equipped:
		return null
	var way: Vector2 = at-(cell.get_meta("held",at) as Vector2)
	if absf(way.y) > absf(way.x) and custom_minimum_size.y > scroll.size.y+1.:
		return null
	var item := _items[index]
	var art := TowerArt.texture(str(item.art),1 if str(GameDB.tower_parts[item.id].slot) == "weapon" else 0)
	var hand := Control.new()
	var pic := TextureRect.new()
	pic.texture = art
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = art.get_size()*hand_scale*get_global_transform().get_scale()
	pic.position = -pic.size*0.5
	hand.add_child(pic)
	cell.set_drag_preview(hand)
	Sfx.play("page_pick")
	if _chosen != str(item.id):
		picked.emit(str(item.id))
	return {"tower_part":str(item.id)}
