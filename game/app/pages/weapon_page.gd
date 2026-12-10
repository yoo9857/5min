## 로비 [무기] 탭: 위 = 고른 무기 상세(그 무기를 든 용사 미리보기 · 아이콘 · 등급 · 전용 용사 · 설명 · 능력치 변화 · [장착]/[해제]),
## 아래 = 무기 목록(격자, 세로 스크롤). 카드를 누르면 상세만 바뀌고(바로 입어 보기), [장착]을 눌러야 장착된다 → 착용 샷 연출.
## 무기는 그 용사 전용(weapons.csv class). 장착은 Profile 에 저장되고 다음 전투부터 손에 든 그림·능력치로 붙는다.
## 기본 무기(starter)는 아무것도 안 꼈을 때 드는 무기 — [해제]하면 이걸로 돌아간다. source 를 정하면 GameDB.weapons 대신 그 목록(테스트).
class_name WeaponPage
extends Control

signal weapon_equipped(class_id: String, weapon_id: String)

const ART_DIR := "res://art/weapons/%s.png"
const SIDE := 24.0
const DETAIL_HEIGHT := 400.0
const PREVIEW_SIZE := Vector2(290, 372)
const BADGE := 86.0
const GRID_COLUMNS := 4
const CARD_SIZE := 150.0
const UP := Color(0.25, 0.62, 0.2)
const DOWN := Color(0.75, 0.2, 0.15)

var source: Dictionary = {}
var weapon_buttons: Dictionary = {}
var equip_button: Button
## 입어 보기 미리보기 (테스트가 본다)
var preview: HeroPreview
var _viewing := ""
var _tags: Dictionary = {}
var _art: TextureRect
var _name: Label
var _rarity: Label
var _owner: Label
var _desc: Label
var _changes: Label
var _list_title: Label
var _grid: GridContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if source.is_empty():
		source = GameDB.weapons
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = SIDE
	col.offset_right = -SIDE
	col.offset_top = 12
	col.offset_bottom = -8
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	col.add_child(_build_detail())
	_list_title = UiTheme.label("무기 목록 (%d)" % source.size(), UiTheme.FONT_SIZE, UiTheme.GOLD)
	col.add_child(_list_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = GRID_COLUMNS
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)
	for id: String in source:
		_grid.add_child(_card(id, source[id]))
	if not source.is_empty():
		view(str(source.keys()[0]))


func view(id: String) -> void:
	if not source.has(id):
		return
	_viewing = id
	var w: Dictionary = source[id]
	var rarity := str(w.get("rarity", "common"))
	_art.texture = art(id)
	_name.text = str(w.get("name", id))
	_rarity.text = " %s " % TowerPage.RARITY_NAMES.get(rarity, rarity)
	_rarity.add_theme_stylebox_override("normal", UiTheme.box(TowerPage.RARITY_COLORS.get(rarity, Color.WHITE), UiTheme.INK, 2, 4, 8))
	var cls := str(w.get("class", ""))
	_owner.text = "%s 전용%s" % [str((GameDB.classes.get(cls, {}) as Dictionary).get("name", cls)), " · 기본 무기" if _is_starter(w) else ""]
	preview.show_hero(cls, id)
	_desc.text = str(w.get("desc", ""))
	_changes.text = change_text(cls, w)
	_refresh()


func viewing() -> String:
	return _viewing


func card_count() -> int:
	return _grid.get_child_count()


## 능력치 변화 문구: "공격력 14 → 18.9 · 사거리 4.0 → 4.4"
static func change_text(class_id: String, weapon: Dictionary) -> String:
	var diff := HeroWeapons.preview(GameDB.classes.get(class_id, {}), weapon)
	var lines := PackedStringArray()
	for row: Array in HeroWeapons.SHOWN:
		if diff.has(row[0]):
			var fmt := "%." + str(row[2]) + "f"
			lines.append("%s %s → %s" % [row[1], fmt % float(diff[row[0]][0]), fmt % float(diff[row[0]][1])])
	return "\n".join(lines)


static func art(id: String) -> Texture2D:
	var path := ART_DIR % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _build_detail() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, DETAIL_HEIGHT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	preview = HeroPreview.new()
	preview.custom_minimum_size = PREVIEW_SIZE
	row.add_child(preview)
	_art = TextureRect.new()
	_art.size = Vector2(BADGE, BADGE)
	_art.position = Vector2(4, 4)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(_art)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	row.add_child(info)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	info.add_child(head)
	_name = UiTheme.panel_label("", UiTheme.HEADING_SIZE)
	head.add_child(_name)
	_rarity = UiTheme.label("", UiTheme.SMALL_SIZE - 2, UiTheme.INK)
	_rarity.add_theme_constant_override("outline_size", 0)
	_rarity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_rarity)
	_owner = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "accent")
	_owner.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(_owner)
	_desc = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "dim")
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_desc)
	_changes = UiTheme.panel_label("", UiTheme.SMALL_SIZE + 2)
	_changes.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_changes.add_theme_color_override("font_color", UP if UiTheme.has_paper_panel() else Color(0.45, 1.0, 0.5))
	_changes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(_changes)
	equip_button = UiTheme.button("장착", 80)
	UiTheme.primary(equip_button)
	equip_button.pressed.connect(_on_equip_pressed)
	info.add_child(equip_button)
	return panel


func _on_equip_pressed() -> void:
	var w: Dictionary = source.get(_viewing, {})
	var cls := str(w.get("class", ""))
	var wearing := Profile.worn_weapon(cls) == _viewing
	if wearing and _is_starter(w):
		return
	var target := "" if wearing else _viewing
	if Profile.equip_weapon(cls, target):
		_pop(equip_button)
		if not wearing:
			_play_shot()
		weapon_equipped.emit(cls, target)
	_refresh()


## 착용 샷 동안은 아이콘 배지를 숨긴다 (치켜든 무기가 배지 자리로 올라온다)
func _play_shot() -> void:
	preview.play_equip_shot()
	_art.modulate.a = 0.0
	if not preview.equip_shot_finished.is_connected(_on_shot_finished):
		preview.equip_shot_finished.connect(_on_shot_finished)


func _on_shot_finished() -> void:
	create_tween().tween_property(_art, "modulate:a", 1.0, 0.25)


static func _is_starter(w: Dictionary) -> bool:
	return bool(w.get("starter", false))


func _card(id: String, w: Dictionary) -> Button:
	var rarity := str(w.get("rarity", "common"))
	var b := Button.new()
	b.custom_minimum_size = Vector2(CARD_SIZE, CARD_SIZE)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(view.bind(id))
	b.set_meta("rarity", rarity)
	var pic := TextureRect.new()
	pic.texture = art(id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 10
	pic.offset_right = -10
	pic.offset_top = 8
	pic.offset_bottom = -30
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pic)
	var label := UiTheme.label(str(w.get("name", id)), UiTheme.SMALL_SIZE - 2)
	label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -30
	label.offset_bottom = -4
	b.add_child(label)
	var tag := UiTheme.label(" 장착 ", UiTheme.SMALL_SIZE - 4, UiTheme.INK)
	tag.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.GOLD, UiTheme.GOLD_DARK, 2, 2, 8))
	tag.add_theme_constant_override("outline_size", 0)
	tag.position = Vector2(6, 6)
	tag.visible = false
	b.add_child(tag)
	_tags[id] = tag
	weapon_buttons[id] = b
	return b


func _refresh() -> void:
	for id: String in weapon_buttons:
		var b: Button = weapon_buttons[id]
		var w: Dictionary = source[id]
		var on := Profile.worn_weapon(str(w.get("class", ""))) == id
		var edge: Color = UiTheme.GOLD if on else TowerPage.RARITY_COLORS.get(str(b.get_meta("rarity")), Color.WHITE)
		var fill := Color(0.2, 0.18, 0.22) if id == _viewing else Color(0.12, 0.11, 0.14)
		var look := UiTheme.box(fill, edge, 5 if id == _viewing or on else 3, 0, 12)
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, look)
		(_tags[id] as Label).visible = on
	if equip_button != null and source.has(_viewing):
		var w: Dictionary = source[_viewing]
		var on := Profile.worn_weapon(str(w.get("class", ""))) == _viewing
		equip_button.text = ("기본 무기" if _is_starter(w) else "해제") if on else "장착"
		equip_button.disabled = on and _is_starter(w)


func _pop(node: Control) -> void:
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2(1.12, 1.12)
	node.create_tween().tween_property(node, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
