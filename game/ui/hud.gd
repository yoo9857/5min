## 전투 HUD + 직업 선택 / 성장 카드 / 결과 화면.
## 게임 로직을 모르고, Events 를 듣고 화면만 그린다. 버튼 결과는 신호로 돌려준다.
class_name Hud
extends CanvasLayer

signal class_chosen(class_id: String)
signal upgrade_chosen(card: Dictionary)
signal restart_requested
signal build_requested(tower_id: String)

var _time_label: Label
var _circle_bar: ProgressBar
var _hp_bar: ProgressBar
var _xp_bar: ProgressBar
var _level_label: Label
var _banner: Label
var _banner_t := 0.0
var _modal: PanelContainer
var _modal_box: VBoxContainer
var _auto_pick_t := 0.0
var _auto_pick_label: Label
var _pending_cards: Array = []
var _gold_label: Label
var _build_bar: HBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 24
	top.offset_right = -24
	top.offset_top = 24
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	_time_label = _label("05:00", 64)
	top.add_child(_time_label)
	top.add_child(_label("귀환 마법진", 22))
	_circle_bar = _bar(Color(0.35, 0.9, 1.0))
	top.add_child(_circle_bar)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 24
	bottom.offset_right = -24
	bottom.offset_top = -130
	bottom.offset_bottom = -24
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	var info := HBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(info)
	_level_label = _label("Lv.1", 26)
	_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_level_label)
	_gold_label = _label("0 G", 26)
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_gold_label)
	_xp_bar = _bar(Color(1.0, 0.85, 0.3))
	bottom.add_child(_xp_bar)
	_hp_bar = _bar(Color(0.95, 0.3, 0.35))
	bottom.add_child(_hp_bar)

	_build_bar = HBoxContainer.new()
	_build_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_build_bar.offset_left = 24
	_build_bar.offset_right = -24
	_build_bar.offset_top = -250
	_build_bar.offset_bottom = -150
	_build_bar.add_theme_constant_override("separation", 16)
	_build_bar.visible = false
	root.add_child(_build_bar)

	_banner = _label("", 40)
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(_banner)

	_modal = PanelContainer.new()
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal.visible = false
	root.add_child(_modal)
	var center := CenterContainer.new()
	_modal.add_child(center)
	_modal_box = VBoxContainer.new()
	_modal_box.custom_minimum_size = Vector2(560, 0)
	_modal_box.add_theme_constant_override("separation", 18)
	center.add_child(_modal_box)

	Events.time_changed.connect(_on_time)
	Events.gold_changed.connect(func(gold: int) -> void: _gold_label.text = "%d G" % gold)
	Events.build_failed.connect(func(message: String) -> void: _show_banner(message))
	Events.tower_built.connect(func(tower_id: String, _site: int) -> void: _show_banner("%s 설치!" % tower_id))
	Events.battle_ended.connect(_on_battle_ended)
	Events.circle_hp_changed.connect(func(c: float, m: float) -> void: _set_bar(_circle_bar, c, m))
	Events.player_hp_changed.connect(func(c: float, m: float) -> void: _set_bar(_hp_bar, c, m))
	Events.xp_changed.connect(_on_xp)
	Events.wave_started.connect(func(text: String) -> void: _show_banner(text))
	Events.boss_spawned.connect(func(_id: String) -> void: _show_banner("⚠ 보스 등장!"))


func _process(delta: float) -> void:
	if _banner_t > 0.0:
		_banner_t -= delta
		_banner.modulate.a = clampf(_banner_t, 0.0, 1.0)
	if _auto_pick_t > 0.0 and not _pending_cards.is_empty():
		_auto_pick_t -= delta
		_auto_pick_label.text = "%d초 후 자동 선택" % ceili(_auto_pick_t)
		if _auto_pick_t <= 0.0:
			_pick(_pending_cards[0])



func show_class_select(classes: Dictionary) -> void:
	_open_modal("직업을 고르세요")
	for id: String in classes:
		var def: Dictionary = classes[id]
		var btn := _button("%s\n체력 %d · 사거리 %.1f" % [def["name"], def["max_hp"], def["attack"]["range"]])
		btn.pressed.connect(func() -> void:
			_close_modal()
			class_chosen.emit(id))
		_modal_box.add_child(btn)


func show_build_bar(towers: Dictionary) -> void:
	for c: Node in _build_bar.get_children():
		c.queue_free()
	for id: String in towers:
		var def: Dictionary = towers[id]
		var btn := _button("%s\n%d G" % [def["name"], def["cost"]])
		btn.custom_minimum_size = Vector2(0, 96)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: build_requested.emit(id))
		_build_bar.add_child(btn)
	_build_bar.visible = not towers.is_empty()


func show_upgrade(cards: Array, auto_pick_sec: float) -> void:
	_open_modal("레벨 업! 성장 카드를 고르세요")
	_pending_cards = cards
	for card: Dictionary in cards:
		var btn := _button("%s\n%s" % [card["name"], card["desc"]])
		btn.pressed.connect(_pick.bind(card))
		_modal_box.add_child(btn)
	_auto_pick_label = _label("", 22)
	_modal_box.add_child(_auto_pick_label)
	_auto_pick_t = maxf(1.0, auto_pick_sec)


func _on_battle_ended(victory: bool, reason: String, summary: Dictionary) -> void:
	_pending_cards = []
	_open_modal("승리!" if victory else "패배...")
	_modal_box.add_child(_label(reason, 26))
	var t := int(summary.get("survived_sec", 0))
	_modal_box.add_child(_label("버틴 시간 %02d:%02d · 처치 %d · 레벨 %d"
			% [t / 60, t % 60, summary.get("kills", 0), summary.get("level", 1)], 24))
	var again := _button("한 판 더!")
	again.pressed.connect(func() -> void: restart_requested.emit())
	_modal_box.add_child(again)


func show_fatal(msg: String) -> void:
	_open_modal("오류")
	_modal_box.add_child(_label(msg, 24))



func _pick(card: Dictionary) -> void:
	if _pending_cards.is_empty():
		return
	_pending_cards = []
	_auto_pick_t = 0.0
	_close_modal()
	upgrade_chosen.emit(card)


func _on_time(remaining: float, _total: float) -> void:
	var s := ceili(remaining)
	_time_label.text = "%02d:%02d" % [s / 60, s % 60]
	_time_label.modulate = Color(1, 0.35, 0.35) if remaining <= 10.0 else Color.WHITE


func _on_xp(current: int, needed: int, level: int) -> void:
	_set_bar(_xp_bar, current, needed)
	_level_label.text = "Lv.%d" % level


func _show_banner(text: String) -> void:
	_banner.text = text
	_banner_t = 2.5


func _open_modal(title: String) -> void:
	for c: Node in _modal_box.get_children():
		c.queue_free()
	_modal_box.add_child(_label(title, 40))
	_modal.visible = true


func _close_modal() -> void:
	_modal.visible = false


func _set_bar(bar: ProgressBar, current: float, maximum: float) -> void:
	bar.max_value = maxf(1.0, maximum)
	bar.value = clampf(current, 0.0, bar.max_value)


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bar(color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 22)
	b.show_percentage = false
	b.value = 100
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	b.add_theme_stylebox_override("fill", fill)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 120)
	b.add_theme_font_size_override("font_size", 28)
	return b
