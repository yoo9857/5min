## 로비 [캐릭터] 탭: 위 = 보고 있는 용사 상세(미리보기 · 이름 +강화 단계 · 능력치 · 스킬 · [강화] · [출전 용사로]), 아래 = 용사 목록(4열 격자, 세로 스크롤).
## 수십~수백 명이어도 화면이 깨지지 않게 상세는 고정 크기, 목록만 스크롤한다.
## 카드를 누르면 상세만 바뀌고(둘러보기), [출전 용사로]를 눌러야 선택된다(신호 → 로비가 Profile 에 저장).
## source 를 정하면 GameDB.classes 대신 그 목록을 쓴다 (테스트).
class_name CharacterPage
extends Control

signal class_selected(class_id: String)
signal notice_requested(text: String)

const SIDE := 24.0
const DETAIL_HEIGHT := 470.0
const DETAIL_ART := 260.0
const GRID_COLUMNS := 4
const CARD_SIZE := 150.0

var source: Dictionary = {}
## 카드 버튼 (id → Button). 로비·테스트가 쓴다.
var class_buttons: Dictionary = {}
var select_button: Button
var _tags: Dictionary = {}
var _viewing := ""
var _selected := ""
## 상세 미리보기 (지금 든 무기를 쥔 모습, 누르면 휘두르기)
var preview: HeroPreview
var _detail_name: Label
## 용사의 이름 · 한 줄 소개 (설정: docs/world/인물/용사). 글이 없는 용사는 줄을 숨긴다
var _detail_bio: Label
var _detail_stats: Label
var loadout: LoadoutBox
var _list_title: Label
var _grid: GridContainer
var _scroll: ScrollContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if source.is_empty():
		source = GameDB.classes
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = SIDE
	col.offset_right = -SIDE
	col.offset_top = 12
	col.offset_bottom = -8
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	col.add_child(_build_detail())
	_list_title = UiTheme.label("", UiTheme.FONT_SIZE, UiTheme.GOLD)
	col.add_child(_list_title)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = GRID_COLUMNS
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_scroll.add_child(_grid)
	for id: String in source:
		_grid.add_child(_card(id, source[id]))
	_list_title.text = "용사 목록 (%d)" % source.size()
	if not source.is_empty():
		view(str(source.keys()[0]))


## 상세에 보여 줄 용사 (선택은 바뀌지 않음)
func view(id: String) -> void:
	if not source.has(id):
		return
	_viewing = id
	var lv :=Enhance.level("character", id)
	_detail_name.text = T.data("class", id, "name", str((source[id] as Dictionary).get("name", id))) + (" " + T.t("enhance.level", [lv]) if lv > 0 else "")
	var hero := T.data("class", id, "hero", "")
	var bio := T.data("class", id, "bio", "")
	_detail_bio.text = hero + (" · " if hero != "" and bio != "" else "") + bio
	_detail_bio.visible = _detail_bio.text != ""
	loadout.show_item("character", id)
	var st := HeroLoadout.stats(id, Profile.worn_weapon(id))
	_detail_stats.text = "체력  %d\n이동  %.1f\n공격력  %.0f\n사거리  %.1f\n공격 간격  %.2f초" % [
		roundi(float(st["max_hp"])), float(st["move_speed"]), float(st["damage"]), float(st["attack_range"]), float(st["attack_interval"])]
	preview.show_hero(id, Profile.weapon_of(id))
	_refresh()


## 무기를 바꿨을 때 (로비가 부른다)
func refresh_look() -> void:
	if _viewing != "":
		preview.show_hero(_viewing, Profile.weapon_of(_viewing))


## 로비가 출전 용사를 알려 준다 (저장된 값 · 방금 고른 값)
func mark_selected(id: String) -> void:
	_selected = id
	if _viewing == "":
		view(id)
	_refresh()


func viewing() -> String:
	return _viewing


func card_count() -> int:
	return _grid.get_child_count()


func _build_detail() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, DETAIL_HEIGHT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	preview = HeroPreview.new()
	preview.portrait_only = true
	preview.custom_minimum_size = Vector2(DETAIL_ART, DETAIL_HEIGHT - 24)
	row.add_child(preview)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	row.add_child(info)
	_detail_name = UiTheme.panel_label("", UiTheme.HEADING_SIZE + 4)
	_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(_detail_name)
	_detail_bio = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "dim")
	_detail_bio.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_detail_bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_detail_bio)
	_detail_stats = UiTheme.panel_label("", UiTheme.SMALL_SIZE + 2, "dim")
	_detail_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_detail_stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(_detail_stats)
	loadout = LoadoutBox.new()
	loadout.enhanced.connect(func(_pool: String, item: String, _level: int) -> void: view(item))
	loadout.notice_requested.connect(func(text: String) -> void: notice_requested.emit(text))
	info.add_child(loadout)
	select_button = UiTheme.button("출전 용사로", 84)
	UiTheme.primary(select_button)
	select_button.pressed.connect(func() -> void: class_selected.emit(_viewing))
	info.add_child(select_button)
	return panel


func _card(id: String, def: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(CARD_SIZE, CARD_SIZE)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(view.bind(id))
	var art := TextureRect.new()
	art.texture = _portrait(id)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 10
	art.offset_right = -10
	art.offset_top = 8
	art.offset_bottom = -30
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(art)
	b.set_meta("art", art)
	var name_label := UiTheme.label(str(def.get("name", id)), UiTheme.SMALL_SIZE)
	name_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	name_label.offset_top = -34
	name_label.offset_bottom = -8
	name_label.clip_text = true
	b.add_child(name_label)
	b.set_meta("caption", name_label)
	var tag := UiTheme.label(" 출전 ", UiTheme.SMALL_SIZE - 4, UiTheme.INK)
	tag.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.GOLD, UiTheme.GOLD_DARK, 2, 2, 8))
	tag.add_theme_constant_override("outline_size", 0)
	tag.position = Vector2(6, 6)
	tag.visible = false
	b.add_child(tag)
	_tags[id] = tag
	class_buttons[id] = b
	return b


func _refresh() -> void:
	for id: String in class_buttons:
		var b: Button = class_buttons[id]
		var edge := UiTheme.GOLD if id == _selected else (UiTheme.ACCENT if id == _viewing else Color(0.3, 0.29, 0.33))
		var fill := Color(0.2, 0.18, 0.22) if id == _viewing else Color(0.12, 0.11, 0.14)
		var look := UiTheme.skin_or("tab_cell_active" if id == _selected else "tab_cell", UiTheme.box(fill, edge, 4, 0, 12))
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, look)
		var caption: Label = b.get_meta("caption")
		caption.add_theme_color_override("font_color", UiTheme.INK if id == _selected else UiTheme.TEXT)
		caption.add_theme_constant_override("outline_size", 0 if id == _selected else 6)
		(_tags[id] as Label).visible = id == _selected
		(b.get_meta("art") as TextureRect).modulate = Color.WHITE if Profile.has("character", id) else WeaponPage.LOCKED_TINT
	if select_button != null:
		var already := _viewing == _selected
		var mine := Profile.has("character", _viewing)
		select_button.disabled = already or not mine
		select_button.text = T.t("gacha.locked") if not mine else "출전 중" if already else "출전 용사로"


func _portrait(id: String) -> Texture2D:
	return HeroLook.portrait(id)
