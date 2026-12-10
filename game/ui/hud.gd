## 전투 HUD + 직업 선택 / 성장 카드 / 일시정지 / 결과 화면.
## 게임 로직을 모르고, Events 를 듣고 화면만 그린다. 버튼 결과는 신호로 돌려준다.
## 배치 (세로 화면): 남은 시간 · 이번 판 골드 · 일시정지 한 줄 → 마법진 체력 → (보스가 나오면) 보스 체력 → 오른쪽 미니맵.
## 디펜스가 목표라 용사 레벨·경험치는 보여 주지 않는다.
## 가운데는 비워 둔다: 안내 문구는 위쪽(ui.banner_y), 용사 체력은 머리 위, 타워 버튼은 빈 설치 자리 근처일 때만 아래에서 올라온다.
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

const MARGIN := 20.0
const BAR_HEIGHT := 18.0
const CIRCLE_BAR_WIDTH := 0.6
const HEAD_BAR_SIZE := Vector2(96, 12)
const BUILD_ROW_HEIGHT := 92.0
const BUILD_ROW_GAP := 10.0
## 덱 버튼 두 줄 (위: 히어로 타워, 아래: 기본 타워)
const BUILD_BAR_HEIGHT := BUILD_ROW_HEIGHT * 2.0 + BUILD_ROW_GAP
const BUILD_FONT := 22
const LOCKED_TEXT := "히어로\n뽑기로 획득"
const BUILD_SLIDE_SEC := 0.18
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
var _boss_bar: ProgressBar
var _boss_hide_t := 0.0
var _circle_bar: ProgressBar
var _circle_pct: Label
var _head_bar: ProgressBar
var _banner: Label
var _banner_t := 0.0
var _modal: PanelContainer
var _modal_box: VBoxContainer
var _auto_pick_t := 0.0
var _auto_pick_label: Label
var _pending_cards: Array = []
var _play_layer: Control
var _build_bar: VBoxContainer
var _hero_row: HBoxContainer
var _basic_row: HBoxContainer
var _build_buttons: Dictionary = {}
var _build_costs: Dictionary = {}
var _build_names: Dictionary = {}
var _build_available := false
var _build_tween: Tween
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
	_head_bar = _bar(HP_COLOR, HEAD_BAR_SIZE.y)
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


## 맨 위: 남은 시간(가운데) · 이번 판 골드 + 일시정지(오른쪽) / 마법진 체력(가운데 60%) / 보스 체력(보스가 있을 때만)
func _build_header(root: Control) -> void:
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = MARGIN
	row.offset_right = -MARGIN
	row.offset_top = 12.0
	row.offset_bottom = row.offset_top + PAUSE_BUTTON_SIZE
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)
	var left := Control.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	_time_label = _label("05:00", 54)
	_time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_label.size_flags_stretch_ratio = 1.2
	row.add_child(_time_label)
	var right := HBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 14)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right)
	_gold_label = _label("0 G", 30)
	_gold_label.add_theme_color_override("font_color", GOLD_COLOR)
	right.add_child(_gold_label)
	_pause_button = Button.new()
	_pause_button.text = "II"
	_pause_button.custom_minimum_size = Vector2(PAUSE_BUTTON_SIZE, PAUSE_BUTTON_SIZE)
	_pause_button.add_theme_font_size_override("font_size", 26)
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
	_circle_bar = _bar(CIRCLE_COLOR, BAR_HEIGHT)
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
	_boss_bar = _bar(BOSS_COLOR, BAR_HEIGHT + 4.0)
	_boss_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_boss_row.add_child(_boss_bar)


## 아래: 타워 버튼 줄. 빈 설치 자리 근처일 때만 아래에서 올라온다 (set_build_available).
func _build_build_bar() -> void:
	_build_bar = VBoxContainer.new()
	_build_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_build_bar.offset_left = MARGIN
	_build_bar.offset_right = -MARGIN
	_build_bar.add_theme_constant_override("separation", int(BUILD_ROW_GAP))
	for i: int in 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.custom_minimum_size = Vector2(0, BUILD_ROW_HEIGHT)
		_build_bar.add_child(row)
	_hero_row = _build_bar.get_child(0) as HBoxContainer
	_basic_row = _build_bar.get_child(1) as HBoxContainer
	_place_build_bar(0.0)
	_play_layer.add_child(_build_bar)


## shown 0 = 화면 아래로 숨김, 1 = 다 올라옴
func _place_build_bar(shown: float) -> void:
	var bottom_gap := float(GameDB.bal("ui.build_bar_bottom", 40.0))
	var top := -BUILD_BAR_HEIGHT - bottom_gap
	_build_bar.offset_top = lerpf(BUILD_BAR_HEIGHT, top, shown)
	_build_bar.offset_bottom = _build_bar.offset_top + BUILD_BAR_HEIGHT
	_build_bar.visible = shown > 0.0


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
	var player := get_tree().get_first_node_in_group("players") as Node3D
	var on_screen := cam != null and player != null and not _modal.visible and not bool(player.get("downed"))
	_head_bar.visible = on_screen
	if on_screen:
		var head := player.global_position + Vector3.UP * (Player.height() + float(GameDB.bal("ui.head_bar_gap", 0.3)))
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
	var map := Minimap.new()
	var half := MapView.extent_of(layout)
	var width := float(GameDB.bal("ui.minimap_width", 130.0))
	map.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	map.offset_left = -width - MARGIN
	map.offset_right = -MARGIN
	map.offset_top = _header_bottom + 14.0
	map.offset_bottom = map.offset_top + width * half.y / half.x
	_play_layer.add_child(map)
	_play_layer.move_child(map, 0)
	map.setup(layout, cam_back)


## 출전 덱 버튼을 만들어 둔다 (보이는 건 set_build_available). 위 줄: 히어로 타워 hero_slots 칸(가진 것이 없으면 잠긴 칸),
## 아래 줄: 기본 타워(basic, 순서대로). 골드가 모자라면 회색 + 모자란 금액.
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
			locked.add_theme_font_size_override("font_size", BUILD_FONT - 4)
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
	var tint := Color.from_string(str(def.get("color", "")), Color.WHITE)
	var style := StyleBoxFlat.new()
	style.bg_color = tint.darkened(0.6)
	style.border_color = tint
	style.set_border_width_all(4)
	style.set_corner_radius_all(14)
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


## 용사가 빈 설치 자리 근처에 들어오고 나갈 때 battle 이 알려준다.
func set_build_available(available: bool) -> void:
	if available == _build_available:
		return
	_build_available = available
	if _build_tween != null:
		_build_tween.kill()
	_build_tween = create_tween()
	var from := 0.0 if available else 1.0
	_build_tween.tween_method(_place_build_bar, from, 1.0 - from, BUILD_SLIDE_SEC)


func is_build_bar_shown() -> bool:
	return _build_available


func _refresh_build_buttons() -> void:
	for id: String in _build_buttons:
		var btn: Button = _build_buttons[id]
		var cost: int = _build_costs[id]
		btn.disabled = _gold < cost
		btn.text = "%s\n%d G" % [_build_names[id], cost] if _gold >= cost else "%s\n%d G 부족" % [_build_names[id], cost - _gold]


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
	var bottom_gap := BUILD_BAR_HEIGHT + float(GameDB.bal("ui.build_bar_bottom", 40.0))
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
	_gold = gold
	_gold_label.text = "%d G" % gold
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


func _set_bar(bar: ProgressBar, current: float, maximum: float) -> void:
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


func _bar(color: Color, height: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, height)
	b.show_percentage = false
	b.value = 100
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(int(height * 0.5))
	b.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = BAR_BG
	bg.set_corner_radius_all(int(height * 0.5))
	b.add_theme_stylebox_override("background", bg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 120)
	b.add_theme_font_size_override("font_size", 28)
	return b
