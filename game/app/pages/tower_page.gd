## 로비 [타워] 탭: 히어로 타워 조립 작업대 + 부품 보관함 (docs/DESIGN_TOWER_CRAFT.md 5장).
## 위: 작업대 판 한 장 = 조립 미리보기(TowerAssembly) + 이름 · 능력치 + 부위 칸 4개(= 보관함 탭).  아래: 정렬 · 걸러 보기 알약 + 부품 격자(PartGrid, 넘김).
## 작업대 판 가운데 줄: 조립 세트 3벌(늘 고른 세트를 고친다) + [추천 장착](가진 부품으로 초당 피해가 가장 높게).
## 테두리 규칙: 정보 = 양피지 판(panel) / 고르는 것 = 남색 칸(tab_cell, 고르면 tab_cell_active) / 걸러 보기 = 알약(chip) / 실행 = 버튼(button).
## 부품이 100개가 넘어도 되게: 격자는 보이는 칸만 만들고, 부위 탭 · 등급 걸러 보기 · "조합만" 으로 좁히고, 정렬은 추천(지금 조립 기준 초당 피해가 많이 오르는 순) · 등급 · 이름.
## 칸을 누르면 바로 끼우지 않고 상세 판이 뜬다: 지금 값 → 끼운 뒤 값(오르면 초록, 내리면 빨강) · 완성되는 조합 · [장착].
## 장착하면 Profile 에 저장 → 미리보기 조립 연출 → 끼워지는 순간 능력치가 굴러가며 바뀐다. 몸체 + 무기가 레시피에 맞으면 조합 완성 연출(ComboFx: 탑에서 빛살 · 불꽃, 화면을 가로지르는 띠에 조합 이름).
## 화면 글자는 모두 글자 표(texts.csv tower.* · part.* · set.* · hero_tower.*)에서 온다.
class_name TowerPage
extends Control

signal equipped_changed(hero_id: String)

const SIDE := 20.0
## 작업대 판: 조립 미리보기 크기 · 부위 칸 높이 · 부위 칸 안쪽 여백 / 걸러 보기 알약 높이 · 글자 양옆 여백
const PREVIEW_WIDTH := 236.0
const PREVIEW_HEIGHT := 250.0
const SLOT_HEIGHT := 92.0
const SLOT_PAD := 14.0
const CHIP_HEIGHT := 50.0
const CHIP_PAD := 10.0
## 추천 장착이 부위를 돌아보는 최대 횟수 (한 바퀴 돌아 더 나아지지 않으면 멈춘다)
const AUTO_PASSES := 4
## 능력치 판(테두리 두른 어두운 판)의 안쪽 여백 · 칸막이 색, 꼬리표 색(보통 · 보너스 · 속성), 진열대의 바닥 높이 · 빛 색 · 빛 고리 수
const PLATE_PAD_X := 22.0
const PLATE_PAD_Y := 18.0
## 작은 글자 크기: 능력치 이름 · 변화 숫자 · 꼬리표 · 알약 (이보다 작으면 폰에서 안 읽힌다)
const CAPTION_FONT := 19
const DELTA_FONT := 20
const TAG_FONT := 19
const CHIP_FONT := 19
## 선택된 알약에 등급 색을 얼마나 옅게 물들이나 (0 = 그 색 그대로, 1 = 물들이지 않음)
const CHIP_WASH := 0.45
const RULE_COLOR := Color(1.0, 0.82, 0.32, 0.28)
const CAPTION_COLOR := Color(0.8, 0.86, 1.0)
const TAG_PLAIN := Color(0.9, 0.84, 0.7)
const TAG_BONUS := Color(0.62, 0.86, 0.66)
const ELEMENT_COLORS := {
	"fire": Color(1.0, 0.6, 0.36), "frost": Color(0.56, 0.84, 1.0), "storm": Color(0.8, 0.66, 1.0),
	"tide": Color("67efe2"), "grove": Color("a1e876"), "shade": Color("d9a0f4"), "sun": Color("ffda6c"),
}
const STAGE_FLOOR := 30.0
const STAGE_GLOW := Color(0.5, 0.86, 1.0)
const STAGE_RINGS := 5
const SHEET_ART := 128.0
const STAT_ROLL_SEC := 0.45
const DELTA_RISE := 46.0
const DELTA_SEC := 0.9
const SHEET_SEC := 0.16
const SHEET_Z := 20
const RARITY_COLORS := { "common": Color(0.7, 0.7, 0.72), "rare": Color(0.35, 0.6, 1.0), "epic": Color(0.75, 0.45, 1.0), "legend": Color(1.0, 0.78, 0.25) }
## 등급: 높은 것부터 (정렬 · 걸러 보기 순서)
const RARITIES: Array[String] = ["legend", "epic", "rare", "common"]
const RARITY_KEYS := { "common": "tower.rarity.common", "rare": "tower.rarity.rare", "epic": "tower.rarity.epic", "legend": "tower.rarity.legend" }
const SLOT_KEYS := { "base": "tower.slot.base", "body": "tower.slot.body", "weapon": "tower.slot.weapon", "rune": "tower.slot.rune" }
const ATTACK_KEYS := { "single": "tower.attack.single", "splash": "tower.attack.splash", "beam": "tower.attack.beam", "heal": "tower.attack.heal", "slow": "tower.attack.slow" }
const ELEMENT_KEYS := {
	"fire": "tower.element.fire", "frost": "tower.element.frost", "storm": "tower.element.storm",
	"tide": "tower.element.tide", "grove": "tower.element.grove", "shade": "tower.element.shade", "sun": "tower.element.sun",
}
const SORTS: Array[String] = ["recommend", "rarity", "name"]
const SORT_KEYS := { "recommend": "tower.sort.recommend", "rarity": "tower.sort.rarity", "name": "tower.sort.name" }
## 능력치 줄: [키, 이름 키, 소수 자리, 큰 값이 좋은가]
const STAT_ROWS := [["dps", "tower.stat.dps", 1, true], ["damage", "tower.stat.damage", 1, true], ["rate", "tower.stat.rate", 2, true], ["range", "tower.stat.range", 1, true]]

var hero_id := ""
var _slot := "weapon"
var _sort := "recommend"
var _rarity := ""
var _combo_only := false
var _picked := ""
var _assembly: TowerAssembly
var _slot_buttons: Dictionary = {}
var _tabs: Dictionary = {}
var _chips: Dictionary = {}
var _stat_labels: Dictionary = {}
var _stat_values: Dictionary = {}
var _traits_box: HFlowContainer
var _set_badge: Label
var _combo_fx: ComboFx
var _sort_button: Button
var _combo_chip: Button
var _grid: PartGrid
var _empty: Label
var _sheet: Control
var _sheet_art: TextureRect
var _sheet_name: Label
var _sheet_tags: HFlowContainer
var _sheet_traits: HFlowContainer
var _sheet_tile: PanelContainer
var _sheet_desc: Label
var _sheet_combo: Label
var _sheet_stats: Dictionary = {}
var _sheet_equip: Button
var _presets: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hero_id == "" and not GameDB.hero_towers.is_empty():
		hero_id = str(Profile.hero_deck()[0]) if not Profile.hero_deck().is_empty() else str(GameDB.hero_towers.keys()[0])
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = SIDE
	col.offset_right = -SIDE
	col.offset_top = 4
	col.offset_bottom = -8
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	if hero_id == "":
		col.add_child(UiTheme.label(T.t("tower.none"), UiTheme.HEADING_SIZE))
		return
	col.add_child(_build_bench())
	col.add_child(_build_filters())
	col.add_child(_build_grid())
	_build_sheet()
	_combo_fx = ComboFx.new()
	_combo_fx.z_index = SHEET_Z + 1
	add_child(_combo_fx)
	_assembly.landed.connect(_on_landed)
	_assembly.show_parts.call_deferred(Profile.hero_parts(hero_id))
	_refresh_stats(false)
	_refresh_slots()
	select_slot(_slot)


## 그 부위의 보관함을 펼친다 (작업대의 부위 칸이나 부위 탭을 눌렀을 때)
func select_slot(slot: String) -> void:
	_slot = slot
	close_sheet()
	_refresh_tabs()
	_refresh_grid()
	if _grid != null and _grid.scroll != null:
		_grid.scroll.scroll_vertical = 0
		_grid.on_scrolled()


## 부품 장착. 저장 → 조립 연출 → 착지하면 능력치 갱신(_on_landed). 다른 부위의 부품을 주면 그 부위로 옮겨서 끼운다
func equip(part_id: String) -> bool:
	var slot := str((GameDB.tower_parts.get(part_id, {}) as Dictionary).get("slot", _slot))
	if _assembly.is_busy() or not Profile.equip_part(hero_id, slot, part_id):
		return false
	_slot = slot
	_assembly.swap(slot, part_id)
	close_sheet()
	_refresh_tabs()
	_refresh_grid()
	_refresh_slots()
	equipped_changed.emit(hero_id)
	return true


## 조립 세트를 바꾼다 (Profile.select_preset). 조립 미리보기 · 능력치 · 보관함을 그 세트로 다시 그린다
func select_preset(index: int) -> bool:
	if _assembly.is_busy() or not Profile.select_preset(hero_id, index):
		return false
	_reload()
	return true


## 추천 장착: 가진 부품으로 초당 피해가 가장 높게 (부위를 돌아가며 가장 좋은 것으로 바꾸기를 더 나아지지 않을 때까지). 바뀐 부위 수를 돌려준다
func auto_equip() -> int:
	if _assembly.is_busy():
		return 0
	var before := Profile.hero_parts(hero_id)
	var best := before.duplicate()
	for pass_no: int in AUTO_PASSES:
		var improved := false
		for slot: String in TowerCraft.SLOTS:
			var top := float(stats_with(best)["dps"])
			for id: String in GameDB.tower_parts:
				if str((GameDB.tower_parts[id] as Dictionary).get("slot", "")) != slot or not Profile.has("part", id):
					continue
				var dps := float(stats_with(_with_part(best, slot, id))["dps"])
				if dps > top + 0.001:
					top = dps
					best[slot] = id
					improved = true
		if not improved:
			break
	var changed := 0
	for slot: String in TowerCraft.SLOTS:
		if best[slot] != before[slot] and Profile.equip_part(hero_id, slot, str(best[slot])):
			changed += 1
	if changed > 0:
		_reload()
	return changed


## 조립이 통째로 바뀌었을 때 (세트 바꾸기 · 추천 장착): 연출 없이 다시 세우고 숫자는 굴린다
func _reload() -> void:
	close_sheet()
	_assembly.show_parts(Profile.hero_parts(hero_id))
	_refresh_stats(true)
	_refresh_slots()
	_refresh_tabs()
	_refresh_grid()
	_refresh_presets()
	equipped_changed.emit(hero_id)


func _refresh_presets() -> void:
	for i: int in _presets.size():
		_mark_chip(_presets[i], i == Profile.preset_index(hero_id), UiTheme.GOLD)


func current_stats() -> Dictionary:
	return _stat_values.duplicate()


func combo_text() -> String:
	return _set_badge.text if _set_badge.visible else ""


## 정렬 방식을 바꾼다 (SORTS 중 하나)
func set_sort(mode: String) -> void:
	if mode in SORTS:
		_sort = mode
		_sort_button.text = T.t("tower.sort_label", [T.t(str(SORT_KEYS[mode]))])
		_refresh_grid()


## 걸러 보기: rarity "" = 모든 등급, combo_only = 지금 조립과 조합이 완성되는 것만
func set_filter(rarity: String, combo_only: bool) -> void:
	_rarity = rarity if rarity in RARITIES else ""
	_combo_only = combo_only
	_refresh_chips()
	_refresh_grid()


## 그 부위에서 지금 보여 줄 부품 줄들 (걸러 보기 · 정렬 반영). PartGrid 의 줄 사전
func shown_items(slot: String) -> Array[Dictionary]:
	var equipped := Profile.hero_parts(hero_id)
	var now := stats_with(equipped)
	var out: Array[Dictionary] = []
	for id: String in GameDB.tower_parts:
		var part: Dictionary = GameDB.tower_parts[id]
		if str(part.get("slot", "")) != slot:
			continue
		var rarity := str(part.get("rarity", "common"))
		var combo := combo_with(id) != ""
		if (_rarity != "" and rarity != _rarity) or (_combo_only and not combo):
			continue
		var after := stats_with(_with_part(equipped, slot, id))
		out.append({ "id": id, "art": TowerArt.art_id(id), "rarity": rarity, "equipped": equipped[slot] == id, "combo": combo,
				"delta": float(after["dps"]) - float(now["dps"]), "name": part_name(id), "locked": not Profile.has("part", id) })
	match _sort:
		"rarity":
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a, "rarity") < _rank(b, "rarity"))
		"name":
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["name"]) < str(b["name"]))
		_:
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a, "recommend") < _rank(b, "recommend"))
	return out


## 정렬 순위 (작을수록 앞). 추천 = 장착 중 → 조합이 되는 것 → 초당 피해가 많이 오르는 순. 같은 값은 id 순으로 늘 같은 자리에
func _rank(item: Dictionary, mode: String) -> Array:
	if mode == "rarity":
		return [RARITIES.find(str(item["rarity"])), -float(item["delta"]), str(item["id"])]
	return [0 if bool(item["equipped"]) else 1, 0 if bool(item["combo"]) else 1, -float(item["delta"]), str(item["id"])]


## 그 부품을 끼웠을 때 완성되는 조합 이름 ("" = 없음)
func combo_with(part_id: String) -> String:
	var part: Dictionary = GameDB.tower_parts.get(part_id, {})
	var slot := str(part.get("slot", ""))
	if not (slot in ["body", "weapon"]):
		return ""
	var def := _def_with(_with_part(Profile.hero_parts(hero_id), slot, part_id))
	return combo_name(def)


## 초당 피해는 모든 직접 타깃을 맞힐 때의 치명 기대값이다. 적 배치에 따른 폭발 피해와 광선 누적은 특성으로 따로 표시한다.
func stats_with(parts: Dictionary) -> Dictionary:
	var st := UpgradeSystem.compute(_def_with(parts), [], GameDB.bal("towers", {}))
	var hits := 1.0 + float(st["extra_targets"])
	var critical := 1.0 + float(st["crit_chance"]) * (float(st["crit_mult"]) - 1.0)
	return { "damage": float(st["damage"]), "rate": 1.0 / float(st["interval"]), "range": float(st["range"]),
			"dps": float(st["damage"]) / float(st["interval"]) * hits * critical, "traits": st }


## 등급 이름 (지금 언어). 무기 탭도 같이 쓴다
static func rarity_name(rarity: String) -> String:
	return T.t(str(RARITY_KEYS.get(rarity, RARITY_KEYS["common"])))


static func part_name(id: String) -> String:
	return T.data("part", id, "name", str((GameDB.tower_parts.get(id, {}) as Dictionary).get("name", id)))


static func part_desc(id: String) -> String:
	return T.data("part", id, "desc", str((GameDB.tower_parts.get(id, {}) as Dictionary).get("desc", "")))


## 조립 정의에 켜진 조합의 이름 (글자 표 → 표의 이름)
static func combo_name(def: Dictionary) -> String:
	var id := str(def.get("set_id", ""))
	return T.data("set", id, "name", str(def.get("set_name", ""))) if id != "" or str(def.get("set_name", "")) != "" else ""


func _def_with(parts: Dictionary) -> Dictionary:
	return TowerCraft.tower_def(hero_id, GameDB.hero_towers[hero_id], parts, GameDB.tower_parts, GameDB.part_sets)


static func _with_part(parts: Dictionary, slot: String, part_id: String) -> Dictionary:
	var out := parts.duplicate()
	out[slot] = part_id
	return out


## 상세 판을 연다: 끼운 뒤 값 + 지금과의 차이(오르면 초록, 내리면 빨강), 완성되는 조합, [장착]
func open_sheet(part_id: String) -> void:
	var part: Dictionary = GameDB.tower_parts.get(part_id, {})
	if part.is_empty():
		return
	_picked = part_id
	var slot := str(part["slot"])
	var rarity := str(part.get("rarity", "common"))
	var equipped := Profile.hero_parts(hero_id)
	var on: bool = equipped[slot] == part_id
	_sheet_tile.add_theme_stylebox_override("panel", UiTheme.skin_or("tab_cell_active" if on else "tab_cell", UiTheme.box(UiTheme.PANEL, UiTheme.PANEL_EDGE, 4)))
	_sheet_art.texture = TowerArt.texture(part_id, 1 if slot == "weapon" else 0)
	_sheet_name.text = part_name(part_id)
	for old: Node in _sheet_tags.get_children():
		old.queue_free()
	_sheet_tags.add_child(tag_label(rarity_name(rarity), RARITY_COLORS.get(rarity, Color.WHITE)))
	_sheet_tags.add_child(tag_label(T.t(str(SLOT_KEYS[slot])), TAG_PLAIN))
	if ATTACK_KEYS.has(str(part.get("attack", ""))):
		_sheet_tags.add_child(tag_label(T.t(str(ATTACK_KEYS[str(part["attack"])])), TAG_PLAIN))
	if ELEMENT_KEYS.has(str(part.get("element", ""))):
		_sheet_tags.add_child(tag_label(T.t(str(ELEMENT_KEYS[str(part["element"])])), ELEMENT_COLORS[str(part["element"])]))
	_sheet_desc.text = part_desc(part_id)
	var combo := combo_with(part_id)
	_sheet_combo.visible = combo != ""
	_sheet_combo.text = " %s " % T.t("tower.sheet.forms", [combo])
	var now := stats_with(equipped)
	var after := stats_with(_with_part(equipped, slot, part_id))
	for child: Node in _sheet_traits.get_children():
		_sheet_traits.remove_child(child)
		child.queue_free()
	_add_traits(_sheet_traits, after["traits"], {} if on else now["traits"])
	_sheet_traits.visible = _sheet_traits.get_child_count() > 0
	for row: Array in STAT_ROWS:
		var key: String = row[0]
		var cell: Dictionary = _sheet_stats[key]
		var change := snappedf(float(after[key]) - float(now[key]), 0.001)
		(cell["value"] as Label).text = ("%." + str(row[2]) + "f") % float(after[key])
		var delta: Label = cell["delta"]
		var good := (change > 0.0) == bool(row[3])
		delta.text = "–" if is_zero_approx(change) else ("%+." + str(row[2]) + "f") % change
		delta.add_theme_color_override("font_color", UiTheme.TEXT_DIM if is_zero_approx(change) else (PartGrid.UP if good else PartGrid.DOWN))
	var mine := Profile.has("part", _picked)
	_sheet_equip.disabled = on or not mine
	_sheet_equip.text = T.t("gacha.locked") if not mine else T.t("tower.sheet.equipped" if on else "tower.sheet.equip")
	_sheet.visible = true
	_sheet.modulate.a = 0.0
	create_tween().tween_property(_sheet, "modulate:a", 1.0, SHEET_SEC)


## 위쪽에는 현재 장착된 타워, 비교 판에는 교체로 바뀌는 특성만 표시한다.
func _add_traits(container: HFlowContainer, after: Dictionary, before: Dictionary = {}) -> void:
	var equipped := before.is_empty()
	if equipped:
		before = after
	for stat: String in ["extra_targets", "splash", "crit_chance", "slow_ratio", "slow_sec", "ramp"]:
		var a := float(before[stat])
		var b := float(after[stat])
		if stat == "slow_sec":
			if container == _traits_box:
				continue
			if float(before["slow_ratio"]) <= 0.0:
				a = 0.0
			if float(after["slow_ratio"]) <= 0.0:
				b = 0.0
		if (equipped and b <= 0.0) or (not equipped and is_equal_approx(a, b)):
			continue
		var caption := ""
		match stat:
			"extra_targets":
				caption = T.t("tower.trait.chain", [int(b)])
			"splash":
				caption = T.t("tower.trait.splash", [String.num(b, 2)])
			"slow_sec":
				caption = T.t("tower.trait.duration", [String.num(b, 2)])
			"slow_ratio":
				caption = T.t("tower.trait.slow", [String.num(b * 100.0, 1) + "%"])
			"crit_chance":
				caption = T.t("tower.trait.crit", [String.num(b * 100.0, 1) + "%"])
			"ramp":
				caption = T.t("tower.trait.ramp", [String.num(b * 100.0, 1) + "%"])
		if not equipped:
			caption = ("↑ " if b > a else "↓ ") + caption
		container.add_child(tag_label(caption, TAG_BONUS if b >= a else Color("f3a58c")))


func close_sheet() -> void:
	_picked = ""
	if _sheet != null:
		_sheet.visible = false


func is_sheet_open() -> bool:
	return _sheet != null and _sheet.visible


func picked_part() -> String:
	return _picked


func _on_landed(_slot_done: String) -> void:
	_refresh_stats(true)
	_refresh_grid()


func _refresh_grid() -> void:
	if _grid == null:
		return
	var items := shown_items(_slot)
	_grid.set_items(items)
	_empty.visible = items.is_empty()


func _refresh_tabs() -> void:
	for slot: String in _tabs:
		var count := 0
		for id: String in GameDB.tower_parts:
			if str((GameDB.tower_parts[id] as Dictionary).get("slot", "")) == slot:
				count += 1
		var tile: Button = _tabs[slot]
		var on := slot == _slot
		var look := UiTheme.skin_or("tab_cell_active" if on else "tab_cell", UiTheme.box(UiTheme.PANEL, UiTheme.GOLD if on else UiTheme.PANEL_EDGE, 4))
		for state: String in ["normal", "hover", "pressed", "focus"]:
			tile.add_theme_stylebox_override(state, look)
		var caption: Label = tile.get_meta("caption")
		caption.add_theme_color_override("font_color", UiTheme.INK if on else UiTheme.TEXT)
		caption.add_theme_constant_override("outline_size", 0 if on else 6)
		var counter: Label = tile.get_meta("count")
		counter.text = str(count)
		counter.add_theme_color_override("font_color", UiTheme.PAPER_ACCENT if on else UiTheme.GOLD)
		counter.add_theme_constant_override("outline_size", 0 if on else 6)


func _refresh_chips() -> void:
	for rarity: String in _chips:
		_mark_chip(_chips[rarity], rarity == _rarity, RARITY_COLORS[rarity])
	_mark_chip(_combo_chip, _combo_only, UiTheme.GOLD)


## 작업대 판 (양피지 한 장): 왼쪽 진열대(어두운 칸 위에 조립 미리보기 · 바닥 빛) / 오른쪽 이름 · 능력치 판(테두리 두른 어두운 판: 초당 피해 크게 + 칸막이 + 셋) · 특성 꼬리표 · 조합 배지
## / 가운데 줄 조립 세트 · 추천 장착 / 아래 부위 칸 4개(= 보관함 탭: 끼운 부품 그림 + 부위 이름 + 가진 수, 고른 부위는 밝은 칸)
func _build_bench() -> Control:
	var panel := PanelContainer.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	box.add_child(top)
	top.add_child(_build_stage())
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	top.add_child(info)
	var hero: Dictionary = GameDB.hero_towers[hero_id]
	var name_label := UiTheme.panel_label(T.data("hero_tower", hero_id, "name", str(hero.get("name", hero_id))), UiTheme.HEADING_SIZE - 4)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.clip_text = true
	info.add_child(name_label)
	var plate := _stat_plate()
	info.add_child(plate["frame"])
	var lines: VBoxContainer = plate["box"]
	var main := _stat_cell(str(STAT_ROWS[0][1]), UiTheme.HEADING_SIZE + 6, true)
	lines.add_child(main["cell"])
	_stat_labels[STAT_ROWS[0][0]] = main["value"]
	lines.add_child(_rule(false))
	var small := HBoxContainer.new()
	small.add_theme_constant_override("separation", 6)
	lines.add_child(small)
	for i: int in range(1, STAT_ROWS.size()):
		if i > 1:
			small.add_child(_rule(true))
		var cell := _stat_cell(str(STAT_ROWS[i][1]), UiTheme.FONT_SIZE + 2, false)
		small.add_child(cell["cell"])
		_stat_labels[STAT_ROWS[i][0]] = cell["value"]
	_traits_box = HFlowContainer.new()
	_traits_box.add_theme_constant_override("h_separation", 5)
	_traits_box.add_theme_constant_override("v_separation", 4)
	info.add_child(_traits_box)
	_set_badge = UiTheme.label("", TAG_FONT, UiTheme.INK)
	_set_badge.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.GOLD, UiTheme.GOLD_DARK, 2, 4, 10))
	_set_badge.add_theme_constant_override("outline_size", 0)
	_set_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_set_badge.visible = false
	info.add_child(_set_badge)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	box.add_child(tools)
	for i: int in Profile.PRESETS:
		var preset := _chip(T.t("tower.preset", [i + 1]))
		preset.pressed.connect(func() -> void:
			Sfx.play("click")
			select_preset(i))
		tools.add_child(preset)
		_presets.append(preset)
	var auto := UiTheme.button(T.t("tower.auto"), CHIP_HEIGHT)
	auto.custom_minimum_size = Vector2(0, CHIP_HEIGHT)
	auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto.size_flags_stretch_ratio = 1.6
	auto.clip_text = true
	auto.add_theme_font_size_override("font_size", CHIP_FONT)
	auto.pressed.connect(func() -> void:
		Sfx.play("click")
		auto_equip())
	tools.add_child(auto)
	_refresh_presets()
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 8)
	box.add_child(slots)
	for slot: String in TowerCraft.SLOTS:
		slots.add_child(_slot_tile(slot))
	return panel


## 진열대: 어두운 칸(tab_cell) 안에 바닥 빛 · 그림자를 깔고 그 위에 조립 미리보기를 세운다 (탑이 양피지 위에 떠 보이지 않게)
func _build_stage() -> Control:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(PREVIEW_WIDTH, PREVIEW_HEIGHT)
	tile.add_theme_stylebox_override("panel", UiTheme.skin_or("tab_cell", UiTheme.box(UiTheme.PANEL, UiTheme.PANEL_EDGE, 4)))
	var glow := Control.new()
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.draw.connect(_draw_stage.bind(glow))
	tile.add_child(glow)
	_assembly = TowerAssembly.new()
	tile.add_child(_assembly)
	return tile


## 진열대 바닥: 위에서 내려오는 옅은 빛 기둥 + 발밑의 빛 고리 + 그림자
func _draw_stage(on: Control) -> void:
	var w := on.size.x
	var h := on.size.y
	var floor_at := Vector2(w * 0.5, h - STAGE_FLOOR)
	for i: int in STAGE_RINGS:
		var k := float(i) / STAGE_RINGS
		on.draw_set_transform(floor_at, 0.0, Vector2(1.0, 0.32))
		on.draw_circle(Vector2.ZERO, w * (0.46 - 0.3 * k), Color(STAGE_GLOW, 0.05 + 0.05 * k))
	on.draw_set_transform(floor_at, 0.0, Vector2(1.0, 0.3))
	on.draw_circle(Vector2.ZERO, w * 0.2, Color(0, 0, 0, 0.45))
	on.draw_arc(Vector2.ZERO, w * 0.4, 0.0, TAU, 48, Color(STAGE_GLOW, 0.55), 3.0, true)
	on.draw_set_transform(Vector2.ZERO)
	var beam := PackedVector2Array([Vector2(w * 0.34, 0), Vector2(w * 0.66, 0), Vector2(w * 0.86, floor_at.y), Vector2(w * 0.14, floor_at.y)])
	on.draw_colored_polygon(beam, Color(STAGE_GLOW, 0.07))


## 능력치 판: 진열대와 같은 테두리(남색 칸 그림)를 두른 어두운 판. 작업대와 상세 판이 같은 판을 쓴다. 돌려줌 { frame, box }
func _stat_plate() -> Dictionary:
	var frame := PanelContainer.new()
	var skin := UiTheme.skin_or("tab_cell", UiTheme.box(UiTheme.PANEL, UiTheme.PANEL_EDGE, 4))
	skin.content_margin_left = PLATE_PAD_X
	skin.content_margin_right = PLATE_PAD_X
	skin.content_margin_top = PLATE_PAD_Y
	skin.content_margin_bottom = PLATE_PAD_Y
	frame.add_theme_stylebox_override("panel", skin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	frame.add_child(box)
	return { "frame": frame, "box": box }


## 능력치 한 칸 (판 안): 이름(작게, 흐리게) + 값(크게) + 변화(작게, 상세 판에서만). wide 면 이름 왼쪽 · 값 오른쪽 한 줄(초당 피해).
## 돌려줌 { cell, value, delta }
func _stat_cell(caption_key: String, value_font: int, wide: bool) -> Dictionary:
	var line: BoxContainer = VBoxContainer.new()
	if wide:
		line.free()
		line = HBoxContainer.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_constant_override("separation", 8 if wide else -2)
	var caption := UiTheme.label(T.t(caption_key), CAPTION_FONT, CAPTION_COLOR)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.add_theme_constant_override("outline_size", 5)
	caption.clip_text = not wide
	if wide:
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(caption)
	var value := UiTheme.label("0", value_font, UiTheme.GOLD if wide else UiTheme.TEXT)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if wide else HORIZONTAL_ALIGNMENT_LEFT
	value.add_theme_constant_override("outline_size", 6)
	line.add_child(value)
	var delta := UiTheme.label("", DELTA_FONT)
	delta.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	delta.add_theme_constant_override("outline_size", 6)
	delta.visible = false
	line.add_child(delta)
	return { "cell": line, "value": value, "delta": delta }


## 판 안의 가는 금색 칸막이 (upright = 세로)
func _rule(upright: bool) -> ColorRect:
	var rule := ColorRect.new()
	rule.color = RULE_COLOR
	rule.custom_minimum_size = Vector2(2, 0) if upright else Vector2(0, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


## 작은 꼬리표 (특성 · 등급 · 부위): 색 판 + 진한 글자
static func tag_label(text: String, fill: Color) -> Label:
	var tag := UiTheme.label(" %s " % text, TAG_FONT, UiTheme.INK)
	tag.add_theme_stylebox_override("normal", UiTheme.box(fill, UiTheme.INK, 2, 4, 10))
	tag.add_theme_constant_override("outline_size", 0)
	return tag


## 부위 칸 하나 (보관함 탭): 왼쪽 끼운 부품 그림, 오른쪽 부위 이름 · 가진 수
func _slot_tile(slot: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, SLOT_HEIGHT)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		select_slot(slot))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = SLOT_PAD
	row.offset_right = -SLOT_PAD
	row.offset_top = 6
	row.offset_bottom = -6
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	b.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(SLOT_HEIGHT - 26.0, 0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", -4)
	row.add_child(words)
	var caption := UiTheme.label(T.t(str(SLOT_KEYS[slot])), UiTheme.SMALL_SIZE + 1)
	caption.clip_text = true
	words.add_child(caption)
	var count := UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.GOLD)
	words.add_child(count)
	_slot_buttons[slot] = b
	_tabs[slot] = b
	b.set_meta("icon", icon)
	b.set_meta("caption", caption)
	b.set_meta("count", count)
	return b


## 걸러 보기 줄 (얇은 알약): [정렬 ○○] ······ [조합만] [전설] [영웅] [희귀] [일반] — 등급은 하나만(다시 누르면 풀림)
func _build_filters() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_sort_button = _chip("")
	_sort_button.size_flags_stretch_ratio = 1.7
	_sort_button.pressed.connect(func() -> void:
		Sfx.play("click")
		set_sort(SORTS[(SORTS.find(_sort) + 1) % SORTS.size()]))
	row.add_child(_sort_button)
	_combo_chip = _chip(T.t("tower.filter.combo"))
	_combo_chip.size_flags_stretch_ratio = 1.25
	_combo_chip.pressed.connect(func() -> void:
		Sfx.play("click")
		set_filter(_rarity, not _combo_only))
	row.add_child(_combo_chip)
	for rarity: String in RARITIES:
		var chip := _chip(rarity_name(rarity))
		chip.pressed.connect(func() -> void:
			Sfx.play("click")
			set_filter("" if _rarity == rarity else rarity, _combo_only))
		row.add_child(chip)
		_chips[rarity] = chip
	_sort_button.text = T.t("tower.sort_label", [T.t(str(SORT_KEYS[_sort]))])
	_mark_chip(_sort_button, false, UiTheme.GOLD)
	_refresh_chips()
	return row


func _chip(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.custom_minimum_size = Vector2(0, CHIP_HEIGHT)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", CHIP_FONT)
	return b


## 알약 단추의 모습: 꺼짐 = 로비 세트의 chip 그림(어두운 알약), 켜짐 = chip_active 그림(같은 테두리 + 밝은 금빛 판)을 그 색으로 물들인 것 + 진한 글자
func _mark_chip(b: Button, on: bool, tint: Color) -> void:
	var look: StyleBox = UiTheme.skin_or("chip_active", UiTheme.box(tint.lightened(0.15), UiTheme.INK, 3, 4, int(CHIP_HEIGHT * 0.5)), tint.lerp(Color.WHITE, CHIP_WASH)) if on \
			else UiTheme.skin_or("chip", UiTheme.box(Color(0, 0, 0, 0.5), tint, 2, 4, 20))
	look.content_margin_left = CHIP_PAD
	look.content_margin_right = CHIP_PAD
	for state: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, look)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, UiTheme.INK if on else UiTheme.TEXT)
	b.add_theme_constant_override("outline_size", 0 if on else 6)


func _build_grid() -> Control:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_grid = PartGrid.new()
	_grid.scroll = scroll
	_grid.art_of = func(art_id: String) -> Texture2D:
		return TowerArt.texture(art_id, 1 if str((GameDB.tower_parts.get(art_id, {}) as Dictionary).get("slot", "")) == "weapon" else 0)
	_grid.combo_text = T.t("tower.badge.combo")
	_grid.equipped_text = T.t("tower.badge.on")
	_grid.picked.connect(open_sheet)
	scroll.add_child(_grid)
	scroll.get_v_scroll_bar().value_changed.connect(_grid.on_scrolled)
	scroll.resized.connect(_grid.on_scrolled)
	_empty = UiTheme.label(T.t("tower.empty"), UiTheme.FONT_SIZE, UiTheme.TEXT_DIM)
	_empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empty.visible = false
	scroll.add_child(_empty)
	return scroll


## 상세 판 (화면 아래에 겹쳐 뜬다). 작업대와 같은 부품으로 짓는다: 부품 그림은 남색 칸, 등급 · 부위는 꼬리표, 능력치는 같은 판(값 + 변화),
## 조합은 금색 배지, 실행은 버튼 → 보관함 · 작업대 · 상세 판이 한 화면처럼 보인다
func _build_sheet() -> void:
	_sheet = Control.new()
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.z_index = SHEET_Z
	_sheet.visible = false
	add_child(_sheet)
	var dim := Button.new()
	dim.flat = true
	dim.focus_mode = Control.FOCUS_NONE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := UiTheme.box(Color(0, 0, 0, 0.55), Color.TRANSPARENT, 0, 0, 0)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		dim.add_theme_stylebox_override(state, shade)
	dim.pressed.connect(close_sheet)
	_sheet.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = SIDE
	panel.offset_right = -SIDE
	panel.offset_bottom = -8
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sheet.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	box.add_child(top)
	_sheet_tile = PanelContainer.new()
	_sheet_tile.custom_minimum_size = Vector2(SHEET_ART, SHEET_ART)
	_sheet_tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(_sheet_tile)
	_sheet_art = TextureRect.new()
	_sheet_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sheet_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sheet_tile.add_child(_sheet_art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 5)
	top.add_child(words)
	_sheet_name = UiTheme.panel_label("", UiTheme.HEADING_SIZE - 4)
	_sheet_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_sheet_name.clip_text = true
	words.add_child(_sheet_name)
	_sheet_tags = HFlowContainer.new()
	_sheet_tags.add_theme_constant_override("h_separation", 5)
	words.add_child(_sheet_tags)
	_sheet_desc = UiTheme.panel_label("", UiTheme.SMALL_SIZE + 1, "dim")
	_sheet_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_sheet_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(_sheet_desc)
	_sheet_combo = UiTheme.label("", TAG_FONT, UiTheme.INK)
	_sheet_combo.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.GOLD, UiTheme.GOLD_DARK, 2, 4, 10))
	_sheet_combo.add_theme_constant_override("outline_size", 0)
	_sheet_combo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	words.add_child(_sheet_combo)
	_sheet_traits = HFlowContainer.new()
	_sheet_traits.add_theme_constant_override("h_separation", 6)
	_sheet_traits.add_theme_constant_override("v_separation", 4)
	box.add_child(_sheet_traits)
	var plate := _stat_plate()
	box.add_child(plate["frame"])
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	(plate["box"] as VBoxContainer).add_child(stats)
	for i: int in STAT_ROWS.size():
		if i > 0:
			stats.add_child(_rule(true))
		var cell := _stat_cell(str(STAT_ROWS[i][1]), UiTheme.FONT_SIZE + 2, false)
		(cell["delta"] as Label).visible = true
		stats.add_child(cell["cell"])
		_sheet_stats[STAT_ROWS[i][0]] = cell
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)
	var close := UiTheme.button(T.t("tower.sheet.close"), 76)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(close_sheet)
	buttons.add_child(close)
	_sheet_equip = UiTheme.button("", 76)
	_sheet_equip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_equip.size_flags_stretch_ratio = 1.6
	UiTheme.primary(_sheet_equip)
	_sheet_equip.pressed.connect(func() -> void: equip(_picked))
	buttons.add_child(_sheet_equip)


func _refresh_slots() -> void:
	var parts := Profile.hero_parts(hero_id)
	for slot: String in _slot_buttons:
		var icon: TextureRect = (_slot_buttons[slot] as Button).get_meta("icon")
		icon.texture = TowerArt.texture(str(parts[slot]), 1 if slot == "weapon" else 0)


## 능력치: 조립 → 전투와 같은 계산(UpgradeSystem.compute, 카드 없음). animate 면 숫자가 굴러가고 변화량이 떠오른다.
func _refresh_stats(animate: bool) -> void:
	var def := _def_with(Profile.hero_parts(hero_id))
	var now := stats_with(Profile.hero_parts(hero_id))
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
	for old: Node in _traits_box.get_children():
		old.queue_free()
	_traits_box.add_child(tag_label(T.t(str(ATTACK_KEYS.get(str(def.get("attack", "")), ATTACK_KEYS["single"]))), TAG_PLAIN))
	if ELEMENT_KEYS.has(str(def.get("element", ""))):
		var element := str(def["element"])
		_traits_box.add_child(tag_label(T.t("tower.trait.element", [T.t(str(ELEMENT_KEYS[element]))]), ELEMENT_COLORS[element]))
	_add_traits(_traits_box, now["traits"])
	var had := _set_badge.visible
	var combo := combo_name(def)
	_set_badge.visible = combo != ""
	_set_badge.text = " %s " % T.t("tower.combo", [combo])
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


## 조합 완성 연출: 진열대의 탑에서 터지고, 화면을 가로지르는 띠에 조합 이름이 찍힌다 (ComboFx)
func _show_set_banner(combo: String) -> void:
	var stage := _assembly.get_global_rect()
	_combo_fx.play(T.t("tower.combo_title"), combo, stage.get_center() - global_position)
