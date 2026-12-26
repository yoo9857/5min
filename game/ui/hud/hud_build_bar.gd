## 건설 터 위의 타워 설치 판 (그림과 자리는 build_yard.gd): 문(묶음 교체) · 타워 다섯 채 또는 특별 세 채 · 금화 상자.
## 누르는 자리와 타워 순서는 고정하고 그림 · 글 · 금액만 상태에 맞게 바꾼다. 세로 = 화면 폭 가득, 가로 = 가운데 아래 한 채.
class_name HudBuildBar
extends RefCounted

signal build_requested(tower_id: String)
signal build_selected(tower_id: String)

const SLOT := preload("res://game/ui/hud/build_slot.gd")
const Yard := preload("res://game/ui/hud/build_yard.gd")
const Gate := preload("res://game/ui/hud/build_gate.gd")
## 터 그림 1px 의 크기: 세로는 화면 폭에 맞춰 (가장 큰 값 = 가로의 크기)
const WIDE_K := 0.533
const TALL_K := 0.4775
const FULL := 1508.0
## 가로에서 홈 바에 내줘도 되는 돌벽의 높이
const SILL := 16.0
const BUILD_HINT_HEIGHT := 40.0
## 고른 타워가 커지며 솟는 만큼 띄운다
const BUILD_HINT_GAP := 24.0
const BUILD_HINT_FONT := 21
## 빈 자리까지 다섯 받침 가운데 특별 타워가 서는 첫 받침
const HERO_SEAT := 1
const GOLD_POP := Vector2(1.22, 1.22)
const GOLD_POP_SEC := 0.2

var yard: Yard
var tray: Control
var hint: Label
var swap_button: Gate
var hero_row: Control
var basic_row: Control
## 금화가 날아드는 상자 · 그 아래 명판의 금액
var chest: Control
var gold_label: Label
var _gold_word: Label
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
var _k := WIDE_K
var _pop: Tween
var _pop_frame := -1


func make_yard(root: Control) -> void:
	yard = Yard.new()
	root.add_child(yard)


## 화면 모양에 맞춘다. safe = 안전 여백 (HUD 안의 좌표), room = 조작 층의 크기
func fit(wide: bool, safe: Dictionary, room: Vector2) -> void:
	var left := float(safe.get("left", 0.0))
	var under := float(safe.get("bottom", 0.0))
	_k = WIDE_K if wide else clampf((room.x + left + float(safe.get("right", 0.0))) / FULL, TALL_K, WIDE_K)
	var span := Vector2(Yard.SIZE.x, Yard.HEAD + Yard.SIZE.y) * _k
	var gap := maxf(0.0, under - SILL) - under - 1.0 if wide else float(GameDB.bal("ui.build_bar_bottom", 12.0))
	tray.position = Vector2((room.x - span.x) * 0.5, room.y - gap - span.y)
	tray.size = span
	hint.offset_bottom = tray.position.y - room.y - BUILD_HINT_GAP
	hint.offset_top = hint.offset_bottom - BUILD_HINT_HEIGHT
	yard.position = tray.position + Vector2(left, float(safe.get("top", 0.0)) + Yard.HEAD * _k)
	yard.size = Vector2(span.x, Yard.SIZE.y * _k + maxf(0.0, gap + under))
	yard.fit(_k)
	swap_button.fit(_k)
	chest.position = (Yard.CHEST.position + Vector2(0.0, Yard.HEAD)) * _k
	chest.size = Yard.CHEST.size * _k
	var top := _chest_mid() - Yard.PLAQUE * _k * 0.5
	for line: Array in [[_gold_word, Yard.LINES.x], [gold_label, Yard.LINES.y]]:
		(line[0] as Label).size = Vector2(Yard.PLAQUE.x * _k, 32.0)
		(line[0] as Label).position = top + Vector2(0.0, Yard.PLAQUE.y * _k * float(line[1]) - 16.0)
	_gold_word.add_theme_font_size_override("font_size", roundi(Yard.TEXT * _k))
	chest.queue_redraw()
	_fit_gold()
	_seat_slots()


## 설치 판이 차지하는 네모 (조작 층 좌표): 기술 칸 · 관문 표시가 피해 간다
func area() -> Rect2:
	return Rect2(tray.position, tray.size)


func _chest_mid() -> Vector2:
	return (Vector2(Yard.CHEST_PLAQUE, Yard.PLAQUE_Y) - Yard.CHEST.position) * _k


## 상자의 한가운데 (화면 좌표): 금화가 날아드는 곳
func chest_heart() -> Vector2:
	return chest.get_global_transform() * ((Yard.CHEST_HEART - Yard.CHEST.position) * _k)


func build(play_layer: Control) -> void:
	tray = Control.new()
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_row = Control.new()
	basic_row = Control.new()
	for row: Control in [hero_row, basic_row]:
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tray.add_child(row)
	swap_button = Gate.new()
	swap_button.pressed.connect(swap_deck)
	tray.add_child(swap_button)
	chest = Control.new()
	chest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chest.draw.connect(func() -> void: Yard.plate(chest, _chest_mid(), _k))
	_gold_word = HudKit.plain(T.t("battle.gold"), 16, SLOT.TEXT)
	chest.add_child(_gold_word)
	gold_label = HudKit.plain("0", 20, SLOT.PRICE_OK)
	chest.add_child(gold_label)
	tray.add_child(chest)
	_apply_deck_look()
	play_layer.add_child(tray)
	hint = HudKit.pill("", BUILD_HINT_FONT)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	play_layer.add_child(hint)
	play_layer.resized.connect(_refresh_build_hint)


func show_build_bar(basic: Array[Dictionary], heroes: Array, hero_slots: int) -> void:
	for row: Control in [hero_row, basic_row]:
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
	_seat_slots()
	_save_up()
	_apply_deck_look()
	select("")


func _seat_slots() -> void:
	for slot: SLOT in basic_row.get_children():
		slot.fit(mini(slot.get_index(), Yard.SEATS.size() - 1), _k)
	for slot: SLOT in hero_row.get_children():
		slot.fit(mini(slot.get_index() + HERO_SEAT, Yard.SEATS.size() - 1), _k)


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
	yard.glint("opened")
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
	swap_button.lead(_deck_special)
	yard.special(_deck_special)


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
	hint.add_theme_color_override("font_color", HudKit.NOTICE_COLOR if blocked and _notice.is_empty() else SLOT.TEXT)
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


## 한꺼번에 수십 마리가 쓰러지면 한 프레임에 수십 번 불린다 (필살기). 칸 다시 그리기는 살 수 있는지가 바뀔 때만, 튀어 오르기는 프레임마다 한 번만 한다.
func on_gold(gold: int) -> void:
	var before := _gold
	_gold = gold
	if gold > before and Engine.get_process_frames() != _pop_frame:
		_pop_frame = Engine.get_process_frames()
		if _pop != null:
			_pop.kill()
		gold_label.pivot_offset = gold_label.size * 0.5
		gold_label.scale = GOLD_POP
		_pop = gold_label.create_tween()
		_pop.tween_property(gold_label, "scale", Vector2.ONE, GOLD_POP_SEC)
	var words := HudKit.gold(gold)
	if words != gold_label.text:
		var same := words.length() == gold_label.text.length()
		gold_label.text = words
		if not same:
			_fit_gold()
	_save_up()
	if _affordability_changed(before, gold):
		_refresh_build_buttons()


## 자릿수가 늘어도 명판은 그대로, 글자만 줄인다
func _fit_gold() -> void:
	var px := roundi(Yard.VALUE * _k)
	gold_label.add_theme_font_size_override("font_size", px)
	while px > HudKit.MIN_FONT and HudKit.text_width(gold_label) > gold_label.size.x - 28.0 * _k:
		px -= 1
		gold_label.add_theme_font_size_override("font_size", px)


## 칸마다 값의 얼마를 모았나 → 밑그림이 그만큼 색으로 차오른다
func _save_up() -> void:
	for id: String in buttons:
		(buttons[id] as SLOT).save(float(_gold) / maxf(1.0, float(_build_costs[id])))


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
	out.append(HudKit.zone("yard", "건설 터 그림 (화면 끝까지)", "area", yard.get_global_rect()))
	out.append(HudKit.zone("tray", "타워 설치 버튼 줄", "area", tray.get_global_rect()))
	out.append(HudKit.zone("gold", T.t("battle.gold"), "status", chest.get_global_rect()))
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
