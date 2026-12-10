## 로비 [타워] 탭: 히어로 타워 조립 작업대 (docs/DESIGN_TOWER_CRAFT.md 5장).
## 가운데 조립 미리보기(TowerAssembly) + 둘레 부위 4칸(왼쪽 받침·몸체, 오른쪽 타워 무기·룬) + 능력치 + 아래 부품 고르기.
## 부품을 고르면 Profile 에 저장 → 미리보기 조립 연출 → 끼워지는 순간 능력치가 굴러가며 바뀌고 오른 값/내린 값이 떠오른다.
## 몸체 + 무기가 레시피(part_sets)에 맞으면 "조합 완성!" 배너. 전투 덱의 히어로 칸은 이 조립 그대로 출전한다.
class_name TowerPage
extends Control

signal equipped_changed(hero_id: String)

const SIDE := 22.0
const ASSEMBLY_HEIGHT := 470.0
const SLOT_SIZE := Vector2(132, 132)
const CARD_HEIGHT := 210.0
const STAT_ROLL_SEC := 0.45
const DELTA_RISE := 46.0
const DELTA_SEC := 0.9
const RARITY_COLORS := { "common": Color(0.7, 0.7, 0.72), "rare": Color(0.35, 0.6, 1.0), "epic": Color(0.75, 0.45, 1.0), "legend": Color(1.0, 0.78, 0.25) }
const RARITY_NAMES := { "common": "일반", "rare": "희귀", "epic": "영웅", "legend": "전설" }
const ATTACK_NAMES := { "single": "단일", "splash": "범위 폭발", "beam": "광선", "heal": "회복", "slow": "둔화" }
const ELEMENT_NAMES := { "fire": "화염", "frost": "서리", "storm": "폭풍" }
## 능력치 줄: [키, 이름, 소수 자리, 큰 값이 좋은가]
const STAT_ROWS := [["dps", "초당 피해", 1, true], ["damage", "공격력", 1, true], ["rate", "초당 공격", 2, true], ["range", "사거리", 1, true]]

var hero_id := ""
var _slot := "weapon"
var _assembly: TowerAssembly
var _slot_buttons: Dictionary = {}
var _stat_labels: Dictionary = {}
var _stat_values: Dictionary = {}
var _traits: Label
var _set_badge: Label
var _set_banner: Label
var _picker_title: Label
var _cards: HBoxContainer
var _stats_box: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hero_id == "" and not GameDB.hero_towers.is_empty():
		hero_id = str(Profile.hero_deck()[0]) if not Profile.hero_deck().is_empty() else str(GameDB.hero_towers.keys()[0])
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = SIDE
	col.offset_right = -SIDE
	col.offset_top = 8
	col.offset_bottom = -8
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	if hero_id == "":
		col.add_child(UiTheme.label("히어로 타워가 없어요", UiTheme.HEADING_SIZE))
		return
	col.add_child(_build_header())
	col.add_child(_build_bench())
	col.add_child(_build_stats())
	_picker_title = UiTheme.label("", UiTheme.FONT_SIZE, UiTheme.GOLD)
	col.add_child(_picker_title)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 12)
	_cards.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	col.add_child(_cards)
	_set_banner = UiTheme.label("", UiTheme.HEADING_SIZE + 6, UiTheme.GOLD)
	_set_banner.set_anchors_preset(Control.PRESET_CENTER)
	_set_banner.anchor_top = 0.36
	_set_banner.anchor_bottom = 0.36
	_set_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_set_banner.modulate.a = 0.0
	add_child(_set_banner)
	_assembly.landed.connect(_on_landed)
	var parts := Profile.hero_parts(hero_id)
	_assembly.show_parts.call_deferred(parts)
	_refresh_stats(false)
	_refresh_slots()
	select_slot(_slot)


func select_slot(slot: String) -> void:
	_slot = slot
	_picker_title.text = "%s 고르기" % TowerCraft.SLOT_NAMES.get(slot, slot)
	for s: String in _slot_buttons:
		var b: Button = _slot_buttons[s]
		var look := UiTheme.skin_or("tab_cell_active" if s == slot else "tab_cell", UiTheme.box(UiTheme.PANEL, UiTheme.GOLD if s == slot else UiTheme.PANEL_EDGE, 4))
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, look)
	for c: Node in _cards.get_children():
		c.queue_free()
	var equipped := Profile.hero_parts(hero_id)
	for id: String in GameDB.tower_parts:
		var part: Dictionary = GameDB.tower_parts[id]
		if str(part.get("slot", "")) == slot:
			_cards.add_child(_part_card(id, part, equipped[slot] == id))


## 부품 장착 (카드를 눌렀을 때). 저장 → 조립 연출 → 착지하면 능력치 갱신(_on_landed)
func equip(part_id: String) -> bool:
	if _assembly.is_busy() or not Profile.equip_part(hero_id, _slot, part_id):
		return false
	_assembly.swap(_slot, part_id)
	select_slot(_slot)
	_refresh_slots()
	equipped_changed.emit(hero_id)
	return true


func current_stats() -> Dictionary:
	return _stat_values.duplicate()


func combo_text() -> String:
	return _set_badge.text if _set_badge.visible else ""


func _on_landed(_slot_done: String) -> void:
	_refresh_stats(true)


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var hero: Dictionary = GameDB.hero_towers[hero_id]
	var name_label := UiTheme.label(str(hero.get("name", hero_id)), UiTheme.HEADING_SIZE + 2)
	row.add_child(name_label)
	var rarity := str(hero.get("rarity", "common"))
	var tag := UiTheme.label(" %s " % RARITY_NAMES.get(rarity, rarity), UiTheme.SMALL_SIZE, UiTheme.INK)
	tag.add_theme_stylebox_override("normal", UiTheme.box(RARITY_COLORS.get(rarity, Color.WHITE), UiTheme.INK, 2, 4, 8))
	tag.add_theme_constant_override("outline_size", 0)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_set_badge = UiTheme.label("", UiTheme.SMALL_SIZE + 2, UiTheme.INK)
	_set_badge.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.GOLD, UiTheme.GOLD_DARK, 3, 6, 12))
	_set_badge.add_theme_constant_override("outline_size", 0)
	_set_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_set_badge.visible = false
	row.add_child(_set_badge)
	return row


## 작업대: 왼쪽 받침·몸체 칸 / 가운데 조립 미리보기 / 오른쪽 무기·룬 칸
func _build_bench() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, ASSEMBLY_HEIGHT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)
	row.add_child(_slot_column(["base", "body"]))
	_assembly = TowerAssembly.new()
	_assembly.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_assembly.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(_assembly)
	row.add_child(_slot_column(["weapon", "rune"]))
	return panel


func _slot_column(slots: Array) -> Control:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	for slot: String in slots:
		var b := Button.new()
		b.custom_minimum_size = SLOT_SIZE
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(select_slot.bind(slot))
		var icon := TextureRect.new()
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 14
		icon.offset_right = -14
		icon.offset_top = 10
		icon.offset_bottom = -34
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(icon)
		var label := UiTheme.label(str(TowerCraft.SLOT_NAMES[slot]), UiTheme.SMALL_SIZE)
		label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top = -34
		label.offset_bottom = -6
		b.add_child(label)
		col.add_child(b)
		_slot_buttons[slot] = b
		b.set_meta("icon", icon)
	return col


func _build_stats() -> Control:
	var panel := PanelContainer.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 8)
	box.add_child(grid)
	for row: Array in STAT_ROWS:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(UiTheme.panel_label(str(row[1]), UiTheme.SMALL_SIZE, "dim"))
		var v := UiTheme.panel_label("0", UiTheme.HEADING_SIZE - 4)
		cell.add_child(v)
		grid.add_child(cell)
		_stat_labels[row[0]] = v
	_traits = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "accent")
	_traits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_traits)
	_stats_box = panel
	return panel


func _part_card(id: String, part: Dictionary, on: bool) -> Button:
	var rarity := str(part.get("rarity", "common"))
	var edge: Color = RARITY_COLORS.get(rarity, Color.WHITE)
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	b.focus_mode = Control.FOCUS_NONE
	var look := UiTheme.box(Color(0.12, 0.1, 0.14, 0.92), UiTheme.GOLD if on else edge, 5 if on else 3, 8, 14)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, look)
	b.pressed.connect(func() -> void: equip(id))
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_right = -8
	box.offset_top = 8
	box.offset_bottom = -8
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	b.add_child(box)
	var art := TextureRect.new()
	art.texture = TowerArt.texture(id, 1 if str(part.get("slot", "")) == "weapon" else 0)
	art.custom_minimum_size = Vector2(0, 92)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(art)
	box.add_child(UiTheme.label(str(part.get("name", id)), UiTheme.SMALL_SIZE + 2))
	var desc := UiTheme.label(str(part.get("desc", "")), UiTheme.SMALL_SIZE - 4, UiTheme.TEXT_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(desc)
	var tag := UiTheme.label(" 장착 중 " if on else " %s " % RARITY_NAMES.get(rarity, rarity), UiTheme.SMALL_SIZE - 4, UiTheme.INK)
	tag.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.GOLD if on else edge, UiTheme.INK, 2, 2, 8))
	tag.add_theme_constant_override("outline_size", 0)
	tag.position = Vector2(6, 6)
	b.add_child(tag)
	return b


func _refresh_slots() -> void:
	var parts := Profile.hero_parts(hero_id)
	for slot: String in _slot_buttons:
		var icon: TextureRect = (_slot_buttons[slot] as Button).get_meta("icon")
		icon.texture = TowerArt.texture(str(parts[slot]), 1 if slot == "weapon" else 0)


## 능력치: 조립 → 전투와 같은 계산(UpgradeSystem.compute, 카드 없음). animate 면 숫자가 굴러가고 변화량이 떠오른다.
func _refresh_stats(animate: bool) -> void:
	var def := TowerCraft.tower_def(hero_id, GameDB.hero_towers[hero_id], Profile.hero_parts(hero_id), GameDB.tower_parts, GameDB.part_sets)
	var st := UpgradeSystem.compute(def, [], GameDB.bal("towers", {}))
	var hits := 1.0 + float(st["extra_targets"])
	var now := {
		"damage": float(st["damage"]), "rate": 1.0 / float(st["interval"]), "range": float(st["range"]),
		"dps": float(st["damage"]) / float(st["interval"]) * hits,
	}
	for row: Array in STAT_ROWS:
		var key: String = row[0]
		var label: Label = _stat_labels[key]
		var before := float(_stat_values.get(key, now[key]))
		var after := float(now[key])
		if animate and not is_equal_approx(before, after):
			var fmt := "%." + str(row[2]) + "f"
			create_tween().tween_method(func(v: float) -> void: label.text = fmt % v, before, after, STAT_ROLL_SEC)
			_float_delta(label, after - before, bool(row[3]), int(row[2]))
		else:
			label.text = ("%." + str(row[2]) + "f") % after
	_stat_values = now
	var traits: PackedStringArray = [ATTACK_NAMES.get(str(def.get("attack", "")), "단일")]
	if ELEMENT_NAMES.has(str(def.get("element", ""))):
		traits.append("%s 속성" % ELEMENT_NAMES[str(def["element"])])
	if int(st["extra_targets"]) > 0:
		traits.append("연쇄 +%d" % int(st["extra_targets"]))
	if float(st["splash"]) > 0.0:
		traits.append("폭발 %.1f칸" % float(st["splash"]))
	if float(st["crit_chance"]) > 0.0:
		traits.append("치명 %d%%" % roundi(float(st["crit_chance"]) * 100.0))
	if float(st["slow_ratio"]) > 0.0:
		traits.append("둔화 %d%%" % roundi(float(st["slow_ratio"]) * 100.0))
	if float(st["ramp"]) > 0.0:
		traits.append("광선 가속 %d%%" % roundi(float(st["ramp"]) * 100.0))
	_traits.text = " · ".join(traits)
	var had := _set_badge.visible
	var combo := str(def.get("set_name", ""))
	_set_badge.visible = combo != ""
	_set_badge.text = " 조합: %s " % combo
	if animate and combo != "" and not had:
		_show_set_banner(combo)


func _float_delta(anchor: Label, delta: float, higher_better: bool, decimals: int) -> void:
	var good := (delta > 0.0) == higher_better
	var tag := UiTheme.label(("%+." + str(decimals) + "f") % delta, UiTheme.FONT_SIZE, Color(0.4, 1.0, 0.45) if good else Color(1.0, 0.42, 0.38))
	add_child(tag)
	tag.global_position = anchor.global_position + Vector2(anchor.size.x * 0.5 - 30, -6)
	var tw := tag.create_tween().set_parallel()
	tw.tween_property(tag, "position:y", tag.position.y - DELTA_RISE, DELTA_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(tag, "modulate:a", 0.0, DELTA_SEC).set_delay(DELTA_SEC * 0.4)
	tw.chain().tween_callback(tag.queue_free)


func _show_set_banner(combo: String) -> void:
	_set_banner.text = "조합 완성!  %s" % combo
	_set_banner.pivot_offset = _set_banner.size * 0.5
	_set_banner.scale = Vector2(0.3, 0.3)
	_set_banner.modulate = Color(1.6, 1.4, 0.8, 1.0)
	var tw := create_tween()
	tw.tween_property(_set_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_set_banner, "modulate", Color.WHITE, 0.4)
	tw.tween_interval(1.1)
	tw.tween_property(_set_banner, "modulate:a", 0.0, 0.4)
