## 부품 보관함. 보이는 두 열의 행만 재사용한다. 기본은 부품의 역할을, 비교를 켜면 초당 피해 변화를 보여 준다.
class_name PartGrid
extends Control

signal picked(part_id: String)

const COLUMNS := 2
## 가로 화면에서 칸이 이 폭(px)보다 넓어지면 열을 늘린다 (한 줄이 지나치게 길어지지 않게)
const WIDE_CELL := 620.0
const GAP := 8.0
## 화면 밖으로 미리 만들어 두는 줄 수 (빠르게 넘겨도 빈 줄이 안 보이게)
const SPARE_ROWS := 1
const Forge := preload("res://game/app/pages/tower_skin.gd")
var scroll: ScrollContainer
## 그림 id → 텍스처 (부르는 쪽이 준다: TowerArt.texture)
var art_of: Callable
var combo_text := ""
var equipped_text := ""
var compare_damage := false
var _items: Array[Dictionary] = []
var _cells: Array[Button] = []
var _active := 0
var _first := -1
var _restore := -1.
var _art: Dictionary = {}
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
	var view := scroll.size.y if scroll != null else size.y
	var rows := maxi(1,roundi((view+GAP)/98.))
	return clampf(floorf((view+GAP)/rows)-GAP,78.,102.)


func set_comparison(enabled: bool) -> void:
	compare_damage = enabled
	_first = -1
	_fill()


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


## 비교창에서 옆 부품으로 넘기면 목록도 따라간다. 이미 온전히 보이면 화면을 움직이지 않는다.
func reveal(id: String) -> void:
	if scroll==null or not is_visible_in_tree():
		return
	for i: int in _items.size():
		if _items[i].id != id:
			continue
		var y := floorf(float(i)/_columns)*(cell_size()+GAP)
		if y < scroll.scroll_vertical:
			scroll.scroll_vertical = floori(y)
		elif y+cell_size() > scroll.scroll_vertical+scroll.size.y:
			scroll.scroll_vertical = ceili(y+cell_size()-scroll.size.y)
		_fill()
		return


## 열 수: 세로 화면은 늘 COLUMNS, 가로 화면은 칸이 WIDE_CELL 보다 넓어지지 않게
var _columns: int:
	get:
		return COLUMNS if not ScreenMode.landscape(self) else maxi(COLUMNS, ceili(size.x / WIDE_CELL))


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
		cell.button_down.connect(func() -> void: cell.set_meta("pressed_id",cell.get_meta("part_id","")))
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
		cell.accessibility_name = TowerPage.rarity_name(item.rarity) + " " + str(item.name)
		if item.equipped:
			cell.accessibility_name += " " + equipped_text
		elif item.locked:
			cell.accessibility_name += " " + T.t("collection.unowned")
		if item.combo:
			cell.accessibility_name += " " + combo_text
		if compare_damage and not item.locked and not item.equipped:
			cell.accessibility_name += " " + T.t("tower.compare_dps") + " %+.1f" % item.delta
		else:
			cell.accessibility_name += " " + str(item.role)
		cell.set_meta("index", index)
		cell.set_meta("part_id",item.id)
		cell.position = Vector2((index % _columns)*(width+GAP),floor(float(index)/_columns)*step)
		cell.size = Vector2(width,cell_size())
		cell.queue_redraw()


func _on_pressed(cell: Button) -> void:
	var index := int(cell.get_meta("index", -1))
	if index >= 0 and index < _items.size() and cell.get_meta("pressed_id","") == _items[index].id:
		Sfx.play("click")
		picked.emit(str(_items[index]["id"]))


func _draw_cell(cell: Button) -> void:
	var index := int(cell.get_meta("index", -1))
	if index < 0 or index >= _items.size():
		return
	var item: Dictionary = _items[index]
	Forge.cell(cell,item,_texture(str(item.art)),equipped_text,compare_damage)


## 그림은 한 번 받아 붙들고 있는다 (그리는 동안만 받으면 바로 풀려 흰 네모로 나온다)
func _texture(art_id: String) -> Texture2D:
	if not _art.has(art_id):
		_art[art_id] = art_of.call(art_id) if art_of.is_valid() else null
	return _art[art_id]
