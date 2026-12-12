## 전투 HUD + 직업 선택 / 성장 카드 / 일시정지 / 결과 화면.
## 게임 로직을 모르고, Events 를 듣고 화면만 그린다. 버튼 결과는 신호로 돌려준다.
## 배치 (세로 화면): 맨 위 한 줄 = 골드 칩(왼쪽) · 남은 시간 판(가운데) · 일시정지(오른쪽) → 마법진 체력 → (보스가 나오면) 보스 체력 → 오른쪽 미니맵(누르면 크게).
## 아래: 타워 설치 판(덱 8칸 한 줄: 히어로 3 + 기본 5)이 처음부터 늘 보인다 — 지을 수 없는 땅이거나 골드가 모자라면 칸이 꺼질 뿐.
## 그 위 오른쪽에 기술 버튼(ui.skill_slots 개)을 세로로 쌓는다 (엄지 자리, 첫 칸이 아래).
## 디펜스가 목표라 용사 레벨·경험치는 보여 주지 않는다.
## 가운데는 비워 둔다: 안내 문구는 위쪽(ui.banner_y), 용사 체력은 머리 위.
## 모달(카드·일시정지·결과)이 열리면 뒤를 어둡게 덮고 안내·경고·타워 버튼·조이스틱을 숨긴다.
class_name Hud
extends CanvasLayer

signal class_chosen(class_id: String)
signal upgrade_chosen(card: Dictionary)
signal restart_requested
signal lobby_requested
signal build_requested(tower_id: String)
signal pause_requested
signal resume_requested
signal skill_requested(slot: int)

const MARGIN := 20.0
const BAR_HEIGHT := 24.0
const CIRCLE_BAR_WIDTH := 0.6
const HEAD_BAR_SIZE := Vector2(104, 16)
const TOP_ROW_HEIGHT := 64.0
const CHIP_ICON := 34.0
const GOLD_POP := Vector2(1.25, 1.25)
const GOLD_POP_SEC := 0.18
const BUILD_ROW_HEIGHT := 104.0
const BUILD_PAD := 10.0
const BUILD_SLOT_GAP := 6
const BUILD_GROUP_GAP := 14
## 타워 설치 판: 덱 버튼 한 줄 (왼쪽 히어로 타워, 오른쪽 기본 타워)
const BUILD_BAR_HEIGHT := BUILD_ROW_HEIGHT + BUILD_PAD * 2.0
const BUILD_FONT := 16
const BUILD_ICON_WIDTH := 30
const BUILD_OFF_TINT := Color(0.7, 0.7, 0.78, 0.82)
const SHORT_COLOR := Color(1.0, 0.45, 0.4)
const TOWER_ICON := "res://art/sprites/tower_%s/frame_00.png"
const TRAY_COLOR := Color(0.07, 0.06, 0.16, 0.78)
## 기술 버튼: 오른쪽에 세로로 쌓는다 (첫 칸이 아래, 다음 칸이 그 위)
const SKILL_SIZE := 116.0
const SKILL_STEP := Vector2(0.0, -130.0)
const SKILL_LIFT_GAP := 14.0
const LOCKED_TEXT := "잠김\n뽑기"
const PAUSE_BUTTON_SIZE := 64.0
const WARN_LINGER_SEC := 2.0
const WARN_EDGE_MARGIN := 40.0
const WARN_COLOR := Color(1.0, 0.3, 0.25)
const GOLD_COLOR := Color(1.0, 0.85, 0.3)
const BOSS_COLOR := Color(0.85, 0.25, 0.9)
const BOSS_BAR_WIDTH := 0.55
const BOSS_ROW_HEIGHT := 40.0
const BOSS_HIDE_DELAY := 1.2
const CIRCLE_COLOR := Color(0.35, 0.9, 1.0)
const HP_COLOR := Color(0.95, 0.3, 0.35)
const BAR_BG := Color(0, 0, 0, 0.45)
const DIM_COLOR := Color(0, 0, 0, 0.62)
const LOW_TIME_SEC := 10.0
const RUNE_CARD_COLOR := Color(0.75, 0.45, 1.0)
const CARD_HEIGHT := 150.0

var _time_label: Label
var _gold_label: Label
var _boss_row: HBoxContainer
var _boss_name: Label
var _boss_bar: GaugeBar
var _boss_hide_t := 0.0
var _circle_bar: GaugeBar
var _circle_pct: Label
var _head_bar: GaugeBar
var _banner: Label
var _banner_t := 0.0
var _modal: PanelContainer
var _modal_box: VBoxContainer
var _auto_pick_t := 0.0
var _auto_pick_label: Label
var _pending_cards: Array = []
var _play_layer: Control
var _build_bar: PanelContainer
var _skill_buttons: Array[SkillButton] = []
var _gold_tween: Tween
var _minimap: Minimap
var _minimap_big := false
var _hero_row: HBoxContainer
var _basic_row: HBoxContainer
var _build_buttons: Dictionary = {}
var _build_costs: Dictionary = {}
var _build_names: Dictionary = {}
var _build_available := false
var _gold := 0
var _pause_button: Button
var _joystick: JoystickView
var _warn_layer: Control
var _warnings: Array[Dictionary] = []
var _header_bottom := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)

	_play_layer = Control.new()
	_play_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_play_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_play_layer)
	_joystick = JoystickView.new()
	_play_layer.add_child(_joystick)
	_warn_layer = Control.new()
	_warn_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warn_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_layer.add_child(_warn_layer)
	_head_bar = GaugeBar.create(HP_COLOR, HEAD_BAR_SIZE.y)
	_head_bar.size = HEAD_BAR_SIZE
	_head_bar.visible = false
	_play_layer.add_child(_head_bar)
	_banner = _label("", 38)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.anchor_top = float(GameDB.bal("ui.banner_y", 0.27))
	_banner.anchor_bottom = _banner.anchor_top
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.modulate.a = 0.0
	_play_layer.add_child(_banner)
	_build_header(root)
	_build_skill_buttons()
	_build_build_bar()

	_modal = PanelContainer.new()
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := StyleBoxFlat.new()
	dim.bg_color = DIM_COLOR
	_modal.add_theme_stylebox_override("panel", dim)
	_modal.visible = false
	root.add_child(_modal)
	var center := CenterContainer.new()
	_modal.add_child(center)
	_modal_box = VBoxContainer.new()
	_modal_box.custom_minimum_size = Vector2(560, 0)
	_modal_box.add_theme_constant_override("separation", 18)
	center.add_child(_modal_box)

	Events.time_changed.connect(_on_time)
	Events.gold_changed.connect(_on_gold)
	Events.build_failed.connect(func(message: String) -> void: _show_banner(message))
	Events.tower_built.connect(func(tower_id: String, _site: int) -> void: _show_banner("%s 설치!" % tower_id))
	Events.battle_ended.connect(_on_battle_ended)
	Events.circle_hp_changed.connect(_on_circle_hp)
	Events.player_hp_changed.connect(_on_player_hp)
	Events.wave_started.connect(func(text: String) -> void: _show_banner(text))
	Events.gate_warning.connect(_on_gate_warning)
	Events.boss_spawned.connect(_on_boss_spawned)
	Events.boss_hp_changed.connect(_on_boss_hp)


## 맨 위 한 줄: 골드 칩(왼쪽) · 남은 시간 판(가운데) · 일시정지(오른쪽) / 마법진 체력(가운데 60%) / 보스 체력(보스가 있을 때만)
func _build_header(root: Control) -> void:
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = MARGIN
	row.offset_right = -MARGIN
	row.offset_top = 14.0
	row.offset_bottom = row.offset_top + TOP_ROW_HEIGHT
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)
	var left := HBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	var gold_chip := _plate(Vector2(150, 0))
	left.add_child(gold_chip)
	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override("separation", 8)
	gold_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_chip.add_child(gold_row)
	var coin := IconView.create("coin", CHIP_ICON, GOLD_COLOR)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_row.add_child(coin)
	_gold_label = _label("0", 30)
	_gold_label.add_theme_color_override("font_color", GOLD_COLOR)
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold_row.add_child(_gold_label)
	var time_plate := _plate(Vector2(190, 0))
	row.add_child(time_plate)
	_time_label = _label("05:00", 44)
	time_plate.add_child(_time_label)
	var right := HBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_END
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right)
	_pause_button = Button.new()
	_pause_button.text = "II"
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.custom_minimum_size = Vector2(PAUSE_BUTTON_SIZE, PAUSE_BUTTON_SIZE)
	_pause_button.add_theme_font_size_override("font_size", 26)
	var round_style := UiTheme.box(UiTheme.PANEL, UiTheme.PANEL_EDGE, 3, 4, int(PAUSE_BUTTON_SIZE * 0.5))
	_pause_button.add_theme_stylebox_override("normal", round_style)
	_pause_button.add_theme_stylebox_override("hover", round_style)
	_pause_button.add_theme_stylebox_override("pressed", UiTheme.box(UiTheme.PANEL.lightened(0.15), UiTheme.ACCENT, 3, 4, int(PAUSE_BUTTON_SIZE * 0.5)))
	_pause_button.visible = false
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())
	right.add_child(_pause_button)

	var circle_row := HBoxContainer.new()
	circle_row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	circle_row.anchor_left = (1.0 - CIRCLE_BAR_WIDTH) * 0.5
	circle_row.anchor_right = 1.0 - circle_row.anchor_left
	circle_row.offset_left = 0
	circle_row.offset_right = 0
	circle_row.offset_top = row.offset_bottom + 6.0
	circle_row.offset_bottom = circle_row.offset_top + 30.0
	circle_row.add_theme_constant_override("separation", 10)
	circle_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(circle_row)
	circle_row.add_child(_label("마법진", 22))
	_circle_bar = GaugeBar.create(CIRCLE_COLOR, BAR_HEIGHT)
	_circle_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_circle_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	circle_row.add_child(_circle_bar)
	_circle_pct = _label("100%", 22)
	_circle_pct.custom_minimum_size = Vector2(64, 0)
	circle_row.add_child(_circle_pct)
	_header_bottom = circle_row.offset_bottom

	_boss_row = HBoxContainer.new()
	_boss_row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_row.anchor_left = (1.0 - BOSS_BAR_WIDTH) * 0.5
	_boss_row.anchor_right = 1.0 - _boss_row.anchor_left
	_boss_row.offset_left = 0
	_boss_row.offset_right = 0
	_boss_row.offset_top = _header_bottom + 8.0
	_boss_row.offset_bottom = _boss_row.offset_top + BOSS_ROW_HEIGHT - 8.0
	_boss_row.add_theme_constant_override("separation", 10)
	_boss_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_row.visible = false
	root.add_child(_boss_row)
	_boss_name = _label("", 24)
	_boss_name.add_theme_color_override("font_color", BOSS_COLOR.lightened(0.4))
	_boss_row.add_child(_boss_name)
	_boss_bar = GaugeBar.create(BOSS_COLOR, BAR_HEIGHT + 4.0)
	_boss_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_boss_row.add_child(_boss_bar)


## 재화 · 시간 판: 칩 그림(art/ui/kit/chip.png)이 있으면 그것, 없으면 어두운 둥근 판
func _plate(min_size: Vector2) -> PanelContainer:
	var plate := PanelContainer.new()
	var style := UiTheme.skin_or("chip", UiTheme.box(Color(0, 0, 0, 0.5), UiTheme.PANEL_EDGE, 2, 6, 28))
	style.set_content_margin_all(6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	plate.add_theme_stylebox_override("panel", style)
	plate.custom_minimum_size = min_size
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return plate


## 오른쪽 아래 기술 버튼 (ui.skill_slots 개). 아직 기술이 없는 칸은 빈 칸으로 보인다 — set_skill 로 끼운다.
func _build_skill_buttons() -> void:
	for i: int in int(GameDB.bal("ui.skill_slots", 2)):
		var btn := SkillButton.create(i, SKILL_SIZE)
		btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		btn.pressed_slot.connect(func(slot: int) -> void: skill_requested.emit(slot))
		_play_layer.add_child(btn)
		_skill_buttons.append(btn)


## 타워 설치 판 바로 위, 오른쪽 가장자리에 세로로
func _place_skill_buttons() -> void:
	var bottom_gap := float(GameDB.bal("ui.build_bar_bottom", 24.0))
	var center := Vector2(-MARGIN - SKILL_SIZE * 0.5, -bottom_gap - BUILD_BAR_HEIGHT - SKILL_LIFT_GAP - SKILL_SIZE * 0.5)
	for i: int in _skill_buttons.size():
		var btn := _skill_buttons[i]
		var at := center + SKILL_STEP * float(i)
		btn.offset_left = at.x - SKILL_SIZE * 0.5
		btn.offset_right = at.x + SKILL_SIZE * 0.5
		btn.offset_top = at.y - SKILL_SIZE * 0.5
		btn.offset_bottom = at.y + SKILL_SIZE * 0.5


func set_skill(slot: int, title: String, icon: Texture2D = null) -> void:
	if slot >= 0 and slot < _skill_buttons.size():
		_skill_buttons[slot].set_skill(title, icon)


func set_skill_cooldown(slot: int, remain: float, total: float) -> void:
	if slot >= 0 and slot < _skill_buttons.size():
		_skill_buttons[slot].set_cooldown(remain, total)


func skill_rect(slot: int) -> Rect2:
	return _skill_buttons[slot].get_global_rect()


## 아래: 타워 설치 판. 처음부터 늘 보인다 — 왼쪽 히어로 타워 칸, 오른쪽 기본 타워 칸 (칸 수 비율대로 폭을 나눈다)
func _build_build_bar() -> void:
	var bottom_gap := float(GameDB.bal("ui.build_bar_bottom", 24.0))
	_build_bar = PanelContainer.new()
	_build_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_build_bar.offset_left = MARGIN * 0.5
	_build_bar.offset_right = -MARGIN * 0.5
	_build_bar.offset_top = -BUILD_BAR_HEIGHT - bottom_gap
	_build_bar.offset_bottom = -bottom_gap
	_build_bar.add_theme_stylebox_override("panel", UiTheme.box(TRAY_COLOR, UiTheme.PANEL_EDGE, 3, int(BUILD_PAD), 20))
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", BUILD_GROUP_GAP)
	_build_bar.add_child(box)
	_hero_row = HBoxContainer.new()
	_basic_row = HBoxContainer.new()
	for row: HBoxContainer in [_hero_row, _basic_row]:
		row.add_theme_constant_override("separation", BUILD_SLOT_GAP)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2(0, BUILD_ROW_HEIGHT)
		box.add_child(row)
	_hero_row.size_flags_stretch_ratio = float(GameDB.bal("deck.hero_slots", 3))
	_basic_row.size_flags_stretch_ratio = float(GameDB.bal("deck.basic_slots", 5))
	_play_layer.add_child(_build_bar)
	_place_skill_buttons()
	_apply_build_state()


func _process(delta: float) -> void:
	if _banner_t > 0.0:
		_banner_t -= delta
		_banner.modulate.a = clampf(_banner_t, 0.0, 1.0)
	_update_warnings(delta)
	_update_head_bar()
	if _boss_hide_t > 0.0:
		_boss_hide_t -= delta
		if _boss_hide_t <= 0.0:
			_boss_row.visible = false
	if _auto_pick_t > 0.0 and not _pending_cards.is_empty():
		_auto_pick_t -= delta
		_auto_pick_label.text = "%d초 후 자동 선택" % ceili(_auto_pick_t)
		if _auto_pick_t <= 0.0:
			_pick(_pending_cards[0])


## 용사 머리 위 체력 막대: 화면 좌표로 매 프레임 따라간다.
func _update_head_bar() -> void:
	var cam := get_viewport().get_camera_3d()
	var player := get_tree().get_first_node_in_group("players") as Player
	var on_screen := cam != null and player != null and not _modal.visible and not player.downed
	_head_bar.visible = on_screen
	if on_screen:
		var head := player.head_bar_point(float(GameDB.bal("ui.head_bar_gap", 0.3)))
		if cam.is_position_behind(head):
			_head_bar.visible = false
			return
		_head_bar.position = cam.unproject_position(head) - HEAD_BAR_SIZE * 0.5


func show_class_select(classes: Dictionary) -> void:
	_open_modal("직업을 고르세요")
	for id: String in classes:
		var def: Dictionary = classes[id]
		var btn := _button("%s\n체력 %d · 사거리 %.1f" % [def["name"], def["max_hp"], def["attack"]["range"]])
		btn.pressed.connect(func() -> void:
			_close_modal()
			class_chosen.emit(id))
		_modal_box.add_child(btn)


func show_minimap(layout: MapLayout, cam_back: float) -> void:
	_minimap = Minimap.new()
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_play_layer.add_child(_minimap)
	_play_layer.move_child(_minimap, 0)
	_minimap.setup(layout, cam_back)
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		tap.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tap.pressed.connect(toggle_minimap)
	_minimap.add_child(tap)
	_place_minimap()


## 미니맵을 누르면 크게(ui.minimap_zoom 배), 다시 누르면 원래대로
func toggle_minimap() -> void:
	_minimap_big = not _minimap_big
	_place_minimap()


func is_minimap_big() -> bool:
	return _minimap_big


func _place_minimap() -> void:
	var half := MapView.extent_of(GameDB.map_layout)
	var width := float(GameDB.bal("ui.minimap_width", 130.0)) * (float(GameDB.bal("ui.minimap_zoom", 2.4)) if _minimap_big else 1.0)
	_minimap.offset_left = -width - MARGIN
	_minimap.offset_right = -MARGIN
	_minimap.offset_top = _header_bottom + 14.0
	_minimap.offset_bottom = _minimap.offset_top + width * half.y / half.x


## 출전 덱 버튼을 만든다. 왼쪽: 히어로 타워 hero_slots 칸(가진 것이 없으면 잠긴 칸), 오른쪽: 기본 타워(basic, 순서대로).
## 칸 = 타워 그림 + 이름 + 값. 골드가 모자라면 꺼지고 값이 빨갛게, 지을 수 없는 땅이면 판 전체가 흐려지고 꺼진다.
func show_build_bar(basic: Array[Dictionary], heroes: Array, hero_slots: int) -> void:
	for row: HBoxContainer in [_hero_row, _basic_row]:
		for c: Node in row.get_children():
			c.queue_free()
	_build_buttons.clear()
	for i: int in hero_slots:
		if i < heroes.size():
			_hero_row.add_child(_deck_button(heroes[i]))
		else:
			var locked := _button(LOCKED_TEXT)
			locked.custom_minimum_size = Vector2(0, BUILD_ROW_HEIGHT)
			locked.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			locked.add_theme_font_size_override("font_size", BUILD_FONT)
			locked.focus_mode = Control.FOCUS_NONE
			locked.add_theme_stylebox_override("disabled", UiTheme.box(Color(0.12, 0.11, 0.2, 0.7), Color(0.4, 0.38, 0.55, 0.7), 2, 6, 14))
			locked.disabled = true
			_hero_row.add_child(locked)
	for def: Dictionary in basic:
		_basic_row.add_child(_deck_button(def))
	_refresh_build_buttons()


func _deck_button(def: Dictionary) -> Button:
	var id := str(def["id"])
	var btn := _button("")
	btn.custom_minimum_size = Vector2(0, BUILD_ROW_HEIGHT)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", BUILD_FONT)
	btn.focus_mode = Control.FOCUS_NONE
	var icon_path := TOWER_ICON % id
	if ResourceLoader.exists(icon_path):
		btn.icon = load(icon_path) as Texture2D
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.add_theme_constant_override("icon_max_width", BUILD_ICON_WIDTH)
		btn.add_theme_constant_override("h_separation", 0)
	else:
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tint := Color.from_string(str(def.get("color", "")), Color.WHITE)
	var style := StyleBoxFlat.new()
	style.bg_color = tint.darkened(0.62)
	style.border_color = tint
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(4)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	var pressed := style.duplicate() as StyleBoxFlat
	pressed.bg_color = tint.darkened(0.3)
	btn.add_theme_stylebox_override("pressed", pressed)
	var off := style.duplicate() as StyleBoxFlat
	off.bg_color = Color(0.2, 0.2, 0.2, 0.85)
	off.border_color = Color(0.45, 0.45, 0.45)
	btn.add_theme_stylebox_override("disabled", off)
	btn.pressed.connect(func() -> void: build_requested.emit(id))
	_build_buttons[id] = btn
	_build_costs[id] = int(def["cost"])
	_build_names[id] = str(def["name"]).trim_suffix(" 타워")
	return btn


## 용사 발밑이 지을 수 있는 땅인지 battle 이 알려준다. 판은 늘 보이고, 못 짓는 땅이면 흐려지며 칸이 꺼진다
func set_build_available(available: bool) -> void:
	if available == _build_available:
		return
	_build_available = available
	_apply_build_state()


func is_build_ready() -> bool:
	return _build_available


func _apply_build_state() -> void:
	_build_bar.modulate = Color.WHITE if _build_available else BUILD_OFF_TINT
	_refresh_build_buttons()


func _refresh_build_buttons() -> void:
	for id: String in _build_buttons:
		var btn: Button = _build_buttons[id]
		var cost: int = _build_costs[id]
		var short := _gold < cost
		btn.disabled = short or not _build_available
		btn.text = "%s\n%d" % [_build_names[id], cost]
		btn.add_theme_color_override("font_disabled_color", SHORT_COLOR if short else UiTheme.TEXT_DIM)


func is_short(tower_id: String) -> bool:
	return _gold < int(_build_costs.get(tower_id, 0))


func show_upgrade(cards: Array, auto_pick_sec: float) -> void:
	_open_modal("보급 도착! 카드를 고르세요")
	_pending_cards = cards
	for card: Dictionary in cards:
		var rune := str(card.get("kind", "")) == UpgradeSystem.RUNE
		var target := str(card.get("target", UpgradeSystem.ALL))
		var tower: Dictionary = GameDB.towers.get(target, {})
		var who := "모든 타워" if target == UpgradeSystem.ALL else str(tower.get("name", target))
		var btn := _button("%s · %s\n%s\n%s" % ["룬" if rune else "타워 강화", who, card["name"], card["desc"]])
		btn.custom_minimum_size = Vector2(0, CARD_HEIGHT)
		var edge := RUNE_CARD_COLOR if rune else (Color.from_string(str(tower.get("color", "")), GOLD_COLOR) if not tower.is_empty() else GOLD_COLOR)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.08, 0.08, 0.12, 0.92)
		style.border_color = edge
		style.set_border_width_all(4)
		style.set_corner_radius_all(16)
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", style)
		var down := style.duplicate() as StyleBoxFlat
		down.bg_color = edge.darkened(0.6)
		btn.add_theme_stylebox_override("pressed", down)
		btn.add_theme_font_size_override("font_size", 26)
		btn.pressed.connect(_pick.bind(card))
		_modal_box.add_child(btn)
	_auto_pick_label = _label("", 22)
	_modal_box.add_child(_auto_pick_label)
	_auto_pick_t = maxf(1.0, auto_pick_sec)


func show_pause() -> void:
	_open_modal("일시정지")
	var resume := _button("계속하기")
	UiTheme.primary(resume)
	resume.pressed.connect(func() -> void: resume_requested.emit())
	_modal_box.add_child(resume)
	_add_exit_buttons(false)
	_add_options()


## 일시정지 메뉴의 옵션: 소리 크기 · 진동 (로비 설정과 같은 값, Profile 에 저장)
func _add_options() -> void:
	_modal_box.add_child(_label("소리 크기", UiTheme.SMALL_SIZE))
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = float(Profile.setting("volume"))
	vol.custom_minimum_size = Vector2(0, 48)
	vol.drag_ended.connect(func(_changed: bool) -> void: Profile.set_setting("volume", vol.value))
	_modal_box.add_child(vol)
	var vib := CheckButton.new()
	vib.text = "진동"
	vib.button_pressed = bool(Profile.setting("vibration"))
	vib.toggled.connect(func(on: bool) -> void: Profile.set_setting("vibration", on))
	vib.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		vib.add_theme_stylebox_override(state, UiTheme.box(Color(0, 0, 0, 0.35), UiTheme.PANEL_EDGE, 2, 14, 16))
	_modal_box.add_child(vib)


func _on_battle_ended(victory: bool, reason: String, summary: Dictionary) -> void:
	_pending_cards = []
	_pause_button.visible = false
	_open_modal("승리!" if victory else "패배...")
	_modal_box.add_child(_label(reason, 26))
	var t := int(summary.get("survived_sec", 0))
	_modal_box.add_child(_label("버틴 시간 %02d:%02d · 처치 %d · 번 골드 %d G"
			% [t / 60, t % 60, summary.get("kills", 0), summary.get("gold_earned", summary.get("gold", 0))], 24))
	_add_exit_buttons(true)


func show_fatal(msg: String) -> void:
	_open_modal("오류")
	_modal_box.add_child(_label(msg, 24))
	var lobby := _button("로비로")
	lobby.pressed.connect(func() -> void: lobby_requested.emit())
	_modal_box.add_child(lobby)


## 다시 하기 + 로비로. 결과 화면에서는 다시 하기가 주요 행동(금색), 일시정지에서는 계속하기가 주요 행동.
func _add_exit_buttons(again_is_primary: bool) -> void:
	var again := _button("다시 하기")
	if again_is_primary:
		UiTheme.primary(again)
	again.pressed.connect(func() -> void: restart_requested.emit())
	_modal_box.add_child(again)
	var lobby := _button("로비로")
	lobby.pressed.connect(func() -> void: lobby_requested.emit())
	_modal_box.add_child(lobby)


func _on_player_hp(current: float, maximum: float) -> void:
	if current < _head_bar.value - 0.01 and _head_bar.max_value == maxf(1.0, maximum):
		Profile.vibrate_hit()
	_set_bar(_head_bar, current, maximum)


func _pick(card: Dictionary) -> void:
	if _pending_cards.is_empty():
		return
	_pending_cards = []
	_auto_pick_t = 0.0
	_close_modal()
	upgrade_chosen.emit(card)


func _on_gate_warning(warnings: Array[Dictionary], lead_sec: float) -> void:
	if warnings.is_empty():
		return
	_show_banner("⚠ 사방에서 적 접근!" if warnings.size() > 1 else "⚠ %s 에서 적 접근!" % warnings[0]["name"])
	for w: Dictionary in warnings:
		var arrow := _label("▲", 56)
		arrow.add_theme_color_override("font_color", WARN_COLOR)
		arrow.pivot_offset = Vector2(28, 40)
		var tag := _label(str(w["name"]), 20)
		tag.add_theme_color_override("font_color", WARN_COLOR)
		_warn_layer.add_child(arrow)
		_warn_layer.add_child(tag)
		_warnings.append({ "position": w["position"], "t": lead_sec + WARN_LINGER_SEC, "arrow": arrow, "tag": tag })


## 경고 화살표가 머물 수 있는 화면 영역: 위 HUD 와 아래 타워 버튼 자리를 뺀 안쪽
func warning_area() -> Rect2:
	var full := _warn_layer.get_rect()
	var bottom_gap := BUILD_BAR_HEIGHT + float(GameDB.bal("ui.build_bar_bottom", 24.0))
	var top := _header_bottom + (BOSS_ROW_HEIGHT if _boss_row.visible else 0.0)
	var area := Rect2(full.position.x, full.position.y + top, full.size.x, full.size.y - top - bottom_gap)
	return area.grow(-WARN_EDGE_MARGIN)


## 관문이 화면 밖이면 화면 가장자리(HUD 안쪽)에, 안이면 관문 위에 화살표를 띄우고 관문 쪽을 가리킨다.
func _update_warnings(delta: float) -> void:
	if _warnings.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var rect := warning_area()
	var center := rect.get_center()
	for w: Dictionary in _warnings.duplicate():
		w["t"] = float(w["t"]) - delta
		var arrow: Label = w["arrow"]
		var tag: Label = w["tag"]
		if float(w["t"]) <= 0.0 or cam == null:
			arrow.queue_free()
			tag.queue_free()
			_warnings.erase(w)
			continue
		var screen := cam.unproject_position(w["position"])
		var pos := Vector2(clampf(screen.x, rect.position.x, rect.end.x), clampf(screen.y, rect.position.y, rect.end.y))
		var dir := (screen - center).normalized()
		arrow.rotation = dir.angle() + PI * 0.5
		arrow.position = pos - arrow.pivot_offset
		tag.position = pos - dir * 48.0 - Vector2(tag.size.x * 0.5, 12)
		var blink := 0.55 + 0.45 * absf(sin(float(w["t"]) * 8.0))
		arrow.modulate.a = blink
		tag.modulate.a = blink


func _on_time(remaining: float, _total: float) -> void:
	_pause_button.visible = remaining > 0.0
	var s := ceili(remaining)
	_time_label.text = "%02d:%02d" % [s / 60, s % 60]
	_time_label.modulate = Color(1, 0.35, 0.35) if remaining <= LOW_TIME_SEC else Color.WHITE


func _on_gold(gold: int) -> void:
	if gold > _gold:
		if _gold_tween != null:
			_gold_tween.kill()
		_gold_label.pivot_offset = _gold_label.size * 0.5
		_gold_label.scale = GOLD_POP
		_gold_tween = create_tween()
		_gold_tween.tween_property(_gold_label, "scale", Vector2.ONE, GOLD_POP_SEC)
	_gold = gold
	_gold_label.text = str(gold)
	_refresh_build_buttons()


func _on_circle_hp(current: float, maximum: float) -> void:
	_set_bar(_circle_bar, current, maximum)
	_circle_pct.text = "%d%%" % roundi(100.0 * current / maxf(1.0, maximum))


## 보스가 나오면 가운데 위에 이름 + 체력 막대. 쓰러지면 잠깐 뒤 숨긴다.
func _on_boss_spawned(monster_id: String) -> void:
	_show_banner("⚠ 보스 등장!")
	_boss_name.text = str(GameDB.monsters.get(monster_id, {}).get("name", monster_id))
	_boss_row.visible = true
	_boss_hide_t = 0.0


func _on_boss_hp(current: float, maximum: float) -> void:
	_set_bar(_boss_bar, current, maximum)
	if current <= 0.0:
		_boss_hide_t = BOSS_HIDE_DELAY


func is_boss_bar_shown() -> bool:
	return _boss_row.visible


## 화면 위쪽 안내 문구 (전투가 알릴 것이 있을 때)
func notify(text: String) -> void:
	_show_banner(text)


func _show_banner(text: String) -> void:
	_banner.text = text
	_banner_t = 2.5


func _open_modal(title: String) -> void:
	for c: Node in _modal_box.get_children():
		c.queue_free()
	_modal_box.add_child(_label(title, 40))
	_modal.visible = true
	_play_layer.visible = false
	_joystick.release()


func close_modal() -> void:
	_close_modal()


func _close_modal() -> void:
	_modal.visible = false
	_play_layer.visible = true


func is_modal_open() -> bool:
	return _modal.visible


func _set_bar(bar: GaugeBar, current: float, maximum: float) -> void:
	bar.max_value = maxf(1.0, maximum)
	bar.value = clampf(current, 0.0, bar.max_value)


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 120)
	b.add_theme_font_size_override("font_size", 28)
	return b
