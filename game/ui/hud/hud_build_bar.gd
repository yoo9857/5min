## 일반·특별 타워 설치 판. 터치 범위와 타워 순서는 고정하고 장식과 금액만 상태에 맞게 바꾼다.
## 가로 화면(fit): 칸을 원래 비율(113 × 166)로 세워 가운데 한 채의 성벽으로 묶고, 오른쪽 끝에 금고 칸(purse)을 열어 골드를 값 옆에 둔다.
class_name HudBuildBar
extends RefCounted

signal build_requested(tower_id: String)
signal build_selected(tower_id: String)

const SLOT := preload("res://game/ui/hud/build_slot.gd")
const RAIL := preload("res://game/ui/hud/build_rail.gd")
const BUILD_ROW_HEIGHT := SLOT.HEIGHT
const BUILD_PAD := 6.0
const BUILD_SLOT_GAP := 7
const DECK_GAP := 13
const SWAP_WIDTH := float(SLOT.FRAMES.SWITCH)
const SIDE_PAD := 10.0
const HERO_SLOT_GAP := 11
const BUILD_BAR_HEIGHT := BUILD_ROW_HEIGHT + BUILD_PAD * 2.0
const BUILD_HINT_HEIGHT := 40.0
const BUILD_HINT_GAP := 4.0
const BUILD_HINT_FONT := 21
const RAMPART_MERLON := 15.0
const Frame := preload("res://game/ui/hud/hud_frame.gd")
const Castle := preload("res://game/ui/hud/build_castle.gd")
## 가로: 판의 배율(HUD 확대 안에서) · 금고 칸 폭 · 화면 아래와의 틈
const WIDE_SCALE := 0.83
const PURSE_WIDTH := 108.0
const WIDE_BASE := 13.0
const WIDE_CARDS := 5.0 * SLOT.FRAMES.BASIC + 4.0 * BUILD_SLOT_GAP
const WIDE_WIDTH := SIDE_PAD * 2.0 + SWAP_WIDTH + DECK_GAP * 2.0 + WIDE_CARDS + PURSE_WIDTH

var rampart: RAIL
var tray: PanelContainer
var hint: Label
var swap_button: SLOT
var hero_row: HBoxContainer
var basic_row: HBoxContainer
## 가로 화면에서 골드가 놓이는 칸 (세로에서는 숨김)
var purse: Control
var buttons: Dictionary = {}
var labels: Dictionary = {}
var _defs: Dictionary = {}
var _foe: Dictionary = {}
var _build_costs: Dictionary = {}
var _build_available := false
var _build_reason := ""
var _build_info := ""
var _notice := ""
var _notice_left := 0.0
var _selected := ""
var _deck_special := false
var _gold := 0
var _frame := Frame.new()
var _is_wide := false


func make_rampart(root: Control) -> void:
	rampart = RAIL.new()
	root.add_child(rampart)


func apply_safe_margins(safe: Dictionary) -> void:
	var pad := float(safe.get("bottom", 0.0)) + float(GameDB.bal("ui.build_bar_bottom", 24.0))
	rampart.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	rampart.offset_top = -pad - BUILD_BAR_HEIGHT - RAMPART_MERLON
	rampart.offset_bottom = 0.0
	rampart.set_base(pad)


## 화면 모양에 맞춘다. safe = 안전 여백 (HUD 안의 좌표), area = 조작 층의 크기
func fit(wide: bool, safe: Dictionary, area: Vector2) -> void:
	_is_wide = wide
	purse.visible = wide
	rampart.castle(wide)
	if not wide:
		_frame.restore()
		tray.scale = Vector2.ONE
		rampart.scale = Vector2.ONE
		apply_safe_margins(safe)
		return
	var k := WIDE_SCALE
	var top := area.y - WIDE_BASE - BUILD_BAR_HEIGHT * k
	var left := (area.x - WIDE_WIDTH * k) * 0.5
	_frame.put(tray, Rect2(left, top, WIDE_WIDTH, BUILD_BAR_HEIGHT))
	tray.scale = Vector2.ONE * k
	_frame.keep(hint)
	hint.offset_bottom = -(area.y - top) - RAMPART_MERLON * k - BUILD_HINT_GAP
	hint.offset_top = hint.offset_bottom - BUILD_HINT_HEIGHT
	var under := WIDE_BASE + float(safe.get("bottom", 0.0))
	rampart.scale = Vector2.ONE * k
	rampart.set_anchors_preset(Control.PRESET_TOP_LEFT)
	rampart.position = Vector2(float(safe.get("left", 0.0)) + left - Castle.SHOULDER * k, float(safe.get("top", 0.0)) + top - RAMPART_MERLON * k)
	rampart.size = Vector2(WIDE_WIDTH + Castle.SHOULDER * 2.0, RAMPART_MERLON + BUILD_BAR_HEIGHT + under / k)
	rampart.set_base(under / k)


## 가로 화면에서 성벽이 차지하는 네모 (조작 층 좌표): 기술 칸 · 관문 표시가 피해 간다
func wide_area() -> Rect2:
	var k := WIDE_SCALE
	return Rect2(tray.offset_left - Castle.SHOULDER * k, tray.offset_top - RAMPART_MERLON * k, (WIDE_WIDTH + Castle.SHOULDER * 2.0) * k, (BUILD_BAR_HEIGHT + RAMPART_MERLON) * k)


func rampart_face() -> Rect2:
	var bar := tray.get_global_rect()
	var left := swap_button.get_global_rect().end.x
	return Rect2(left, bar.position.y, bar.end.x - left, bar.size.y)


func build(play_layer: Control) -> void:
	var bottom_gap := float(GameDB.bal("ui.build_bar_bottom", 24.0))
	tray = PanelContainer.new()
	tray.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tray.offset_top = -BUILD_BAR_HEIGHT - bottom_gap
	tray.offset_bottom = -bottom_gap
	var bare := StyleBoxEmpty.new()
	bare.set_content_margin_all(BUILD_PAD)
	bare.content_margin_left = SIDE_PAD
	bare.content_margin_right = SIDE_PAD
	tray.add_theme_stylebox_override("panel", bare)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", DECK_GAP)
	tray.add_child(box)
	swap_button = SLOT.new()
	swap_button.custom_minimum_size.x = SWAP_WIDTH
	swap_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	swap_button.pressed.connect(swap_deck)
	box.add_child(swap_button)
	var area := Control.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.custom_minimum_size = Vector2(0, BUILD_ROW_HEIGHT)
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(area)
	hero_row = HBoxContainer.new()
	basic_row = HBoxContainer.new()
	hero_row.alignment = BoxContainer.ALIGNMENT_CENTER
	for row: HBoxContainer in [hero_row, basic_row]:
		row.add_theme_constant_override("separation", HERO_SLOT_GAP if row == hero_row else BUILD_SLOT_GAP)
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		area.add_child(row)
	purse = Control.new()
	purse.custom_minimum_size.x = PURSE_WIDTH
	purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	purse.hide()
	box.add_child(purse)
	_apply_deck_look()
	play_layer.add_child(tray)
	hint = HudKit.pill("", BUILD_HINT_FONT)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_bottom = tray.offset_top - RAMPART_MERLON - BUILD_HINT_GAP
	hint.offset_top = hint.offset_bottom - BUILD_HINT_HEIGHT
	play_layer.add_child(hint)
	play_layer.resized.connect(_refresh_build_hint)


func show_build_bar(basic: Array[Dictionary], heroes: Array, hero_slots: int) -> void:
	for row: HBoxContainer in [hero_row, basic_row]:
		for c: Node in row.get_children():
			row.remove_child(c)
			c.queue_free()
	buttons.clear()
	labels.clear()
	_build_costs.clear()
	_defs.clear()
	for i: int in hero_slots:
		var slot := SLOT.new()
		if i < heroes.size():
			_setup(slot, heroes[i])
		else:
			slot.name = "Empty%d" % i
			slot.empty_slot()
		hero_row.add_child(slot)
	for def: Dictionary in basic:
		var slot := SLOT.new()
		_setup(slot, def)
		basic_row.add_child(slot)
	_deck_special = false
	_apply_deck_look()
	select("")


## 다음에 올 적에게 타워마다 얼마나 통하는지 칸에 표시한다 (role "" = 지운다)
func versus(stage: String, role: String) -> void:
	_foe = GameDB.foe_def(stage, role) if role != "" else {}
	for id: String in buttons:
		_match_up(id)


## 지금 묶음의 칸에 화살표가 하나라도 보이는가
func has_arrow() -> bool:
	return row_ids().any(func(id: String) -> bool: return (buttons[id] as SLOT).has_arrow())


## 회복 타워처럼 때리지 않는 타워에는 화살표가 없다. 얼음 타워는 둔화가 속성을 탄다
func _match_up(id: String) -> void:
	var def: Dictionary = _defs[id]
	var fights := _foe.size() > 0 and str(def.get("attack", "")) != "heal"
	(buttons[id] as SLOT).versus(Affinity.edge(str(def.get("element", "")), Affinity.tower_strike(def), _foe) if fights else 1.0)


func _setup(slot: SLOT, def: Dictionary) -> void:
	var id := str(def["id"])
	_defs[id] = def
	slot.tower(def)
	slot.pressed.connect(_on_card_pressed.bind(id))
	labels[id] = slot.title
	buttons[id] = slot
	_build_costs[id] = int(def["cost"])
	_match_up(id)


func swap_deck() -> void:
	Sfx.play("click")
	_deck_special = not _deck_special
	_apply_deck_look()
	select("")
	swap_button.glint()
	var row := hero_row if _deck_special else basic_row
	for card: SLOT in row.get_children():
		card.enter(0.034 * card.get_index())


func is_special_deck() -> bool:
	return _deck_special


## 빈 칸과 다른 묶음은 제외한다. 현재 위치에서 건설할 수 있는지는 골드와 별도로 판정한다.
func has_affordable_tower() -> bool:
	var row := hero_row if _deck_special else basic_row
	for id: String in buttons:
		if not is_short(id) and row.is_ancestor_of(buttons[id]):
			return true
	return false


func _apply_deck_look() -> void:
	hero_row.visible = _deck_special
	basic_row.visible = not _deck_special
	swap_button.switcher(_deck_special)
	rampart.special(_deck_special)


## 용사 발밑이 지을 수 있는 땅인지 battle 이 알려준다. 개별 칸이 꺼져도 묶음 교체는 계속 가능하다.
func set_build_available(available: bool) -> void:
	if available == _build_available:
		return
	_build_available = available
	apply_build_state()


func is_build_ready() -> bool:
	return _build_available


## 못 짓는 이유 (전투가 발밑 땅을 보고 알려준다). 판 위 한 줄에 나온다
func set_build_reason(reason: String) -> void:
	if reason != _build_reason:
		_build_reason = reason
		_refresh_build_hint()


## 고른 타워의 한 줄 설명 (전투가 강화가 반영된 수치로 써 준다)
func set_build_info(text: String) -> void:
	_build_info = text
	_refresh_build_hint()


func selected_tower() -> String:
	return _selected


func built_message(id: String) -> String:
	var def: Dictionary = GameDB.towers.get(id, GameDB.hero_towers.get(id, {}))
	var family := "hero_tower" if GameDB.hero_towers.has(id) else "tower"
	var title := T.data(family, id, "name", str(def.get("name", id)))
	return T.t("build.done", [title])


## 칸을 한 번 누르면 고르고, 고른 칸을 한 번 더 누르면 설치를 요청한다
func _on_card_pressed(id: String) -> void:
	if _selected == id:
		select("")
		build_requested.emit(id)
	else:
		select(id)


func select(id: String) -> void:
	_selected = id
	_build_info = ""
	apply_build_state()
	build_selected.emit(id)


func apply_build_state() -> void:
	_refresh_build_buttons()
	_refresh_build_hint()


func raid_notice(text: String) -> void:
	_notice = text
	_notice_left = 1.35
	hint.modulate.a = 1.0
	_refresh_build_hint()


func fade_notice(step: float) -> void:
	if _notice_left <= 0.0:
		return
	_notice_left = maxf(0.0, _notice_left - step)
	hint.modulate.a = smoothstep(0.0, 0.27, _notice_left)
	if _notice_left == 0.0:
		_notice = ""
		hint.modulate.a = 1.0
		_refresh_build_hint()


func _refresh_build_hint() -> void:
	if hint == null:
		return
	var blocked := not _build_available and _build_reason != ""
	hint.text = _notice if not _notice.is_empty() else (_build_reason if blocked else _build_info)
	hint.visible = hint.text != ""
	hint.add_theme_color_override("font_color", HudKit.NOTICE_COLOR if blocked and _notice.is_empty() else UiTheme.TEXT)
	var available := tray.size.x - 2.0 * (HudKit.MARGIN + HudKit.PILL_PAD)
	var points := BUILD_HINT_FONT
	hint.add_theme_font_size_override("font_size", points)
	while hint.visible and points > HudKit.MIN_FONT and available > 0.0 and HudKit.text_width(hint) > available:
		points -= 1
		hint.add_theme_font_size_override("font_size", points)


func _refresh_build_buttons() -> void:
	for id: String in buttons:
		var slot: SLOT = buttons[id]
		slot.refresh(is_short(id), not _build_available, id == _selected)


## 지금 묶음의 타워 id 를 칸 순서대로 (빈 칸은 빼고)
func row_ids() -> Array[String]:
	var row := hero_row if _deck_special else basic_row
	var out: Array[String] = []
	for id: String in buttons:
		if row.is_ancestor_of(buttons[id]):
			out.append(id)
	return out


## 지금 묶음에서 살 수 있는 첫 칸 (없으면 null)
func first_affordable() -> Control:
	for id: String in row_ids():
		if not is_short(id):
			return buttons[id]
	return null


## 숫자 키: 화면의 at 번째 타워 칸을 누른 것과 같다
func press(at: int) -> void:
	var ids := row_ids()
	if at < ids.size() and not is_short(ids[at]):
		_on_card_pressed(ids[at])


## 패드 LB · RB: 살 수 있는 타워를 앞뒤로 돌아가며 고른다
func cycle(way: int) -> void:
	var ids := row_ids().filter(func(id: String) -> bool: return not is_short(id))
	if ids.is_empty():
		return
	Sfx.play("click")
	var at := ids.find(_selected)
	select(ids[posmod(at + way, ids.size())] if at >= 0 else ids[0 if way > 0 else ids.size() - 1])


## 패드 A: 고른 타워를 짓는다. 고른 것이 없으면 첫 칸부터 고른다
func confirm() -> void:
	if _selected == "":
		cycle(1)
	else:
		_on_card_pressed(_selected)


func is_short(tower_id: String) -> bool:
	return _gold < int(_build_costs.get(tower_id, 0))


## 한꺼번에 수십 마리가 쓰러지면 한 프레임에 수십 번 불린다 (필살기). 칸 다시 그리기는 살 수 있는지가 바뀔 때만 한다.
func on_gold(gold: int) -> void:
	var before := _gold
	_gold = gold
	if _affordability_changed(before, gold):
		_refresh_build_buttons()


func _affordability_changed(before: int, after: int) -> bool:
	for id: String in _build_costs:
		var cost: int = _build_costs[id]
		if (before < cost) != (after < cost):
			return true
	return false


## 설치 판의 배치 구역: 판 위 한 줄 · 받침 · 버튼 줄 · 묶음 교체 · 지금 묶음의 칸들. safe = 안전 영역 (화면 좌표)
func zones(safe: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var wide := Rect2(safe.position.x + HudKit.MARGIN, 0.0, safe.size.x - HudKit.MARGIN * 2.0, 0.0)
	out.append(HudKit.zone("hint", "설치 안내 · 못 짓는 이유", "alert", Rect2(wide.position.x, hint.get_global_rect().position.y, wide.size.x, BUILD_HINT_HEIGHT)))
	out.append(HudKit.zone("rampart", "받침 바탕 (화면 끝까지)", "area", rampart.get_global_rect()))
	out.append(HudKit.zone("tray", "타워 설치 버튼 줄", "area", tray.get_global_rect()))
	out.append(HudKit.zone("swap", "묶음 교체", "action", swap_button.get_global_rect()))
	var row := hero_row if _deck_special else basic_row
	var n := 0
	for card: SLOT in row.get_children():
		if not card.is_queued_for_deletion():
			var zone := HudKit.zone("slot_%d" % n, "칸 %d" % (n + 1), "action", card.get_global_rect())
			zone["title"] = card.title.text
			zone["title_y"] = card.title.get_global_rect().get_center().y
			if card.price != null:
				zone["price"] = card.price.text
				zone["price_y"] = card.price.get_global_rect().get_center().y
			out.append(zone)
			n += 1
	return out
