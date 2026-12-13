## 로비 [무기] 탭: 위 = 고른 무기 상세(큰 무기 그림 · 이름 +강화 단계 · 등급 · 지금 출전 용사에게 끼웠을 때의 능력치 변화 · 스킬 · [강화] · [장착]/[해제]),
## 아래 = 무기 목록(격자, 세로 스크롤). 카드를 누르면 상세만 바뀌고, [장착]을 눌러야 지금 출전 용사(Profile.selected_class)에게 장착된다.
## 무기는 능력치만 준다: 어느 용사에게나 끼울 수 있고, 용사 그림은 늘 자기 기본 무기를 든 모습 그대로 (HeroLook.worn).
## 기본 무기(starter, weapons.csv class = 그 용사)는 아무것도 안 꼈을 때의 무기 — [해제]하면 이걸로 돌아간다. source 를 정하면 GameDB.weapons 대신 그 목록(테스트).
class_name WeaponPage
extends Control

signal weapon_equipped(class_id: String, weapon_id: String)
signal notice_requested(text: String)

const ART_DIR := "res://art/weapons/%s.png"
const SIDE := 24.0
const DETAIL_HEIGHT := 470.0
const ART_BOX := Vector2(250, 420)
const GRID_COLUMNS := 4
const CARD_SIZE := 150.0
const TARGET_ICON := 54.0
const UP := Color(0.25, 0.62, 0.2)
const DOWN := Color(0.75, 0.2, 0.15)
## 아직 얻지 못한 무기 · 용사의 그림 (어둡게)
const LOCKED_TINT := Color(0.16, 0.16, 0.22, 0.85)

var source: Dictionary = {}
var weapon_buttons: Dictionary = {}
var equip_button: Button
## 상세 판의 큰 무기 그림 (테스트가 본다)
var art_view: WeaponArtView
var _viewing := ""
var _tags: Dictionary = {}
var _name: Label
var _rarity: Label
var _target_icon: TextureRect
var _target: Label
var loadout: LoadoutBox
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
	_list_title = UiTheme.label(T.t("weapon.list", [source.size()]), UiTheme.FONT_SIZE, UiTheme.GOLD)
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
	for id: String in _sorted_ids():
		_grid.add_child(_card(id, source[id]))
	visibility_changed.connect(refresh)
	if not source.is_empty():
		view(_sorted_ids()[0])


## 목록 순서: 높은 등급 → 이름
func _sorted_ids() -> Array:
	var ids := source.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ra := Gacha.rank(str((source[a] as Dictionary).get("rarity", "common")))
		var rb := Gacha.rank(str((source[b] as Dictionary).get("rarity", "common")))
		return ra > rb if ra != rb else weapon_name(a) < weapon_name(b))
	return ids


func view(id: String) -> void:
	if not source.has(id):
		return
	_viewing = id
	var w: Dictionary = source[id]
	var rarity := str(w.get("rarity", "common"))
	art_view.show_weapon(art(id), TowerPage.RARITY_COLORS.get(rarity, Color.WHITE))
	_name.text = weapon_name(id)
	_rarity.text = " %s " % TowerPage.rarity_name(rarity)
	_rarity.add_theme_stylebox_override("normal", UiTheme.box(TowerPage.RARITY_COLORS.get(rarity, Color.WHITE), UiTheme.INK, 2, 4, 8))
	loadout.show_item("weapon", id)
	refresh()


func viewing() -> String:
	return _viewing


func card_count() -> int:
	return _grid.get_child_count()


## 장착 대상: 지금 출전 용사
static func target() -> String:
	return Profile.selected_class()


static func weapon_name(id: String) -> String:
	return T.data("weapon", id, "name", str((GameDB.weapons.get(id, {}) as Dictionary).get("name", id)))


## 능력치 변화 문구: "공격력 14 → 18.9 · 사거리 4.0 → 4.4" (그 용사의 기본 능력치 기준)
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
	art_view = WeaponArtView.new()
	art_view.custom_minimum_size = ART_BOX
	row.add_child(art_view)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	row.add_child(info)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	info.add_child(head)
	_name = UiTheme.panel_label("", UiTheme.HEADING_SIZE)
	_name.clip_text = true
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_child(_name)
	_rarity = UiTheme.label("", UiTheme.SMALL_SIZE - 2, UiTheme.INK)
	_rarity.add_theme_constant_override("outline_size", 0)
	_rarity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_rarity)
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 8)
	info.add_child(who)
	_target_icon = TextureRect.new()
	_target_icon.custom_minimum_size = Vector2(TARGET_ICON, TARGET_ICON)
	_target_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_target_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	who.add_child(_target_icon)
	_target = UiTheme.panel_label("", UiTheme.SMALL_SIZE + 2, "accent")
	_target.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(_target)
	_changes = UiTheme.panel_label("", UiTheme.SMALL_SIZE + 2)
	_changes.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_changes.add_theme_color_override("font_color", UP if UiTheme.has_paper_panel() else Color(0.45, 1.0, 0.5))
	_changes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(_changes)
	loadout = LoadoutBox.new()
	loadout.enhanced.connect(func(_pool: String, _item: String, _level: int) -> void: refresh())
	loadout.notice_requested.connect(func(text: String) -> void: notice_requested.emit(text))
	info.add_child(loadout)
	equip_button = UiTheme.button(T.t("weapon.equip"), 70)
	UiTheme.primary(equip_button)
	equip_button.pressed.connect(_on_equip_pressed)
	info.add_child(equip_button)
	return panel


func _on_equip_pressed() -> void:
	var cls := target()
	var wearing := Profile.worn_weapon(cls) == _viewing
	if wearing and _viewing == GameDB.starter_weapon(cls):
		return
	var next := "" if wearing else _viewing
	if Profile.equip_weapon(cls, next):
		_pop(equip_button)
		if not wearing:
			art_view.play_equip()
		weapon_equipped.emit(cls, next)
	refresh()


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
	b.set_meta("pic", pic)
	var label := UiTheme.label(weapon_name(id), UiTheme.SMALL_SIZE - 2)
	label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -34
	label.offset_bottom = -12
	label.clip_text = true
	b.add_child(label)
	b.set_meta("caption", label)
	var strip := Panel.new()
	strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	strip.anchor_left = 0.22
	strip.anchor_right = 0.78
	strip.offset_top = -12
	strip.offset_bottom = -6
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", UiTheme.box(TowerPage.RARITY_COLORS.get(rarity, Color.WHITE), UiTheme.INK, 2, 0, 3))
	b.add_child(strip)
	var tag := UiTheme.label(" %s " % T.t("weapon.tag"), UiTheme.SMALL_SIZE - 4, UiTheme.INK)
	tag.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.GOLD, UiTheme.GOLD_DARK, 2, 2, 8))
	tag.add_theme_constant_override("outline_size", 0)
	tag.position = Vector2(6, 6)
	tag.visible = false
	b.add_child(tag)
	_tags[id] = tag
	weapon_buttons[id] = b
	return b


## 장착 대상 · 장착 표시 · 능력치 변화 · 단추를 지금 상태로 (출전 용사가 바뀌면 로비가 부른다)
func refresh() -> void:
	if equip_button == null:
		return
	var cls := target()
	var worn := Profile.worn_weapon(cls)
	for id: String in weapon_buttons:
		var b: Button = weapon_buttons[id]
		var on := worn == id
		var edge: Color = UiTheme.GOLD if on else TowerPage.RARITY_COLORS.get(str(b.get_meta("rarity")), Color.WHITE)
		var fill := Color(0.2, 0.18, 0.22) if id == _viewing else Color(0.12, 0.11, 0.14)
		var look := UiTheme.skin_or("tab_cell_active" if id == _viewing else "tab_cell", UiTheme.box(fill, edge, 5 if id == _viewing or on else 3, 0, 12))
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, look)
		var caption: Label = b.get_meta("caption")
		caption.add_theme_color_override("font_color", UiTheme.INK if id == _viewing else UiTheme.TEXT)
		caption.add_theme_constant_override("outline_size", 0 if id == _viewing else 6)
		(_tags[id] as Label).visible = on
		(b.get_meta("pic") as TextureRect).modulate = Color.WHITE if Profile.has("weapon", id) else LOCKED_TINT
	_target_icon.texture = HeroLook.portrait(cls)
	_target.text = T.t("weapon.target", [Gacha.item_name("character", cls)])
	if not source.has(_viewing):
		return
	var lv := Enhance.level("weapon", _viewing)
	_name.text = weapon_name(_viewing) + (" " + T.t("enhance.level", [lv]) if lv > 0 else "")
	var change := change_text(cls, source[_viewing])
	_changes.text = change if change != "" else T.t("weapon.no_change")
	var mine := Profile.has("weapon", _viewing)
	var wearing := worn == _viewing
	var starter := _viewing == GameDB.starter_weapon(cls)
	equip_button.text = T.t("gacha.locked") if not mine else (T.t("weapon.default") if starter else T.t("weapon.unequip")) if wearing else T.t("weapon.equip")
	equip_button.disabled = not mine or (wearing and starter)


func _pop(node: Control) -> void:
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2(1.12, 1.12)
	node.create_tween().tween_property(node, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
