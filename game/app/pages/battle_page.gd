## 로비 [전투] 탭: 로고 · 스테이지 카드 · 출전 용사(바꾸기 → 캐릭터 탭) · 출전!
## 출전·용사 바꾸기는 신호로 로비에 맡긴다 (장면 전환은 로비 → Router).
class_name BattlePage
extends Control

signal start_requested
signal change_hero_requested

const START_HEIGHT := 124.0
const HERO_ROW_HEIGHT := 104.0
const SIDE := 28.0

var start_button: Button
var _hero_art: HeroPreview
var _hero_name: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var logo := VBoxContainer.new()
	logo.set_anchors_preset(Control.PRESET_TOP_WIDE)
	logo.offset_top = 12
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	logo.add_child(UiTheme.label("5분만 버텨!", UiTheme.TITLE_SIZE, UiTheme.GOLD))
	logo.add_child(UiTheme.label("LITTLE HEROES", UiTheme.SMALL_SIZE, UiTheme.ACCENT))

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	col.offset_left = SIDE
	col.offset_right = -SIDE
	col.offset_bottom = -12
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.add_theme_constant_override("separation", 16)
	add_child(col)
	col.add_child(_stage_card())
	col.add_child(_hero_row())
	start_button = UiTheme.button("출전!", START_HEIGHT)
	start_button.add_theme_font_size_override("font_size", UiTheme.HEADING_SIZE + 8)
	UiTheme.primary(start_button)
	start_button.pressed.connect(func() -> void: start_requested.emit())
	col.add_child(start_button)


## 출전 용사 표시를 바꾼다 (로비가 선택이 바뀔 때마다 부른다)
func show_hero(class_id: String) -> void:
	var def: Dictionary = GameDB.classes.get(class_id, {})
	_hero_name.text = "출전 용사  %s" % def.get("name", "-")
	_hero_art.show_hero(class_id, Profile.weapon_of(class_id))


func hero_text() -> String:
	return _hero_name.text


func _hero_row() -> Control:
	var panel := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	_hero_art = HeroPreview.new()
	_hero_art.custom_minimum_size = Vector2(HERO_ROW_HEIGHT * 1.1, HERO_ROW_HEIGHT * 1.1)
	_hero_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_hero_art)
	_hero_name = UiTheme.panel_label("", UiTheme.FONT_SIZE)
	_hero_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hero_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_hero_name)
	var change := UiTheme.button("바꾸기", 72)
	change.custom_minimum_size = Vector2(150, 72)
	change.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	change.pressed.connect(func() -> void: change_hero_requested.emit())
	row.add_child(change)
	return panel


func _stage_card() -> Control:
	var card := PanelContainer.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	var tag := UiTheme.label(" STAGE 1 ", UiTheme.SMALL_SIZE, UiTheme.INK)
	tag.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.ACCENT, UiTheme.ACCENT, 0, 4, 8))
	tag.add_theme_constant_override("outline_size", 0)
	head.add_child(tag)
	var map_name := GameDB.map_layout.map_name if GameDB.map_layout.map_name != "" else "전투"
	var title := UiTheme.panel_label(map_name, UiTheme.HEADING_SIZE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_child(title)
	var goal := UiTheme.panel_label("귀환 마법진을 5분 동안 지켜라", UiTheme.SMALL_SIZE, "dim")
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(goal)
	var record := UiTheme.panel_label(Lobby.record_text(), UiTheme.SMALL_SIZE, "accent")
	record.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(record)
	return card
