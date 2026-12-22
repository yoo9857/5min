## 수호자의 탑. 세트와 장착을 바꾸는 조립대, 부위별 보관함, 장착 전 비교 판.
## 비교·추천은 전투와 같은 계산을 쓴다. 초당 피해는 직접 타격의 치명 기대값, 폭발과 광선 누적은 특성에 표시한다.
class_name TowerPage
extends Control

signal equipped_changed(hero_id: String)
signal summon_requested

const Forge := preload("res://game/app/pages/tower_skin.gd")
const Action := preload("res://game/ui/lobby_button.gd")
const Compare := preload("res://game/app/pages/tower_compare.gd")
const SIDE := 16.
const AUTO_PASSES := 4
const PLATE_PAD_Y := 14.
const CAPTION_FONT := 19
const TAG_FONT := 18
const CHIP_FONT := 19
const CAPTION_COLOR := Color("bed4ef")
const TAG_PLAIN := Color("c5d8ef")
const TAG_BONUS := Color("8fecc5")
const ELEMENT_COLORS := {
	"fire": Color("ffac76"), "frost": Color("a6eaff"), "storm": Color("cbb1ff"),
	"tide": Color("67efe2"), "grove": Color("a1e876"), "shade": Color("d9a0f4"), "sun": Color("ffda6c"),
}
const STAT_ROLL_SEC := 0.34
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
var _sheet := Compare.new()
var _assembly: TowerAssembly
var _column := VBoxContainer.new()
var _bench := Control.new()
var _info := VBoxContainer.new()
var _stage := Control.new()
var _dial := preload("res://game/app/pages/tower_dial.gd").new()
var _tools := HBoxContainer.new()
var _slot_strip := Control.new()
var _slots := HBoxContainer.new()
var _filter_close := Button.new()
var _filters := HBoxContainer.new()
var _toolbar := HBoxContainer.new()
var _sort_panel := Control.new()
var _sort_choices := VBoxContainer.new()
var _menu_buttons: Array[Button] = []
var _owned_button: Button
var _owned_only := false
var _count: Label
var _reset: Button
var _empty_area := VBoxContainer.new()
var _auto := Action.new()
var _headline: Label
var _feedback: Label
var _feedback_tween: Tween
var _filter_button: Button
var _compare_button: Button
var _rolling: Tween
var _catalog: Dictionary = {}
var _cache_parts: Dictionary = {}
var _part_count := -1
var _last_slot := ""
var _scroll_rows: Dictionary = {}
var _last_combo := ""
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
var _presets: Array[Button] = []
var _preset_button: Button
var _preset_choices := VBoxContainer.new()
var _book := preload("res://game/app/pages/tower_recipes.gd").new()
var _browse: Button
var _manual: Button
var _undo: Button
var _history: Array[Dictionary] = []
var _new_discovery := ""
var _inventory := Control.new()
var _storage: Label
var _guide := Control.new()
var _tap_hint: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hero_id == "" and not GameDB.hero_towers.is_empty():
		hero_id = str(Profile.hero_deck()[0]) if not Profile.hero_deck().is_empty() else str(GameDB.hero_towers.keys()[0])
	ShopSkin.place(self,ShopSkin.panel(Color("090f22de"),Color.TRANSPARENT,0,0),0,0,0,0)
	ShopSkin.place(self,_column,SIDE,10,-SIDE,-10)
	if hero_id == "":
		_column.add_child(UiTheme.label(T.t("tower.none"), UiTheme.HEADING_SIZE))
		return
	preload("res://game/app/pages/tower_workbench.gd").build(self)
	_auto.pressed.connect(_recommend)
	_reset.pressed.connect(_clear_filters)
	_filter_close.pressed.connect(func() -> void:
		Sfx.play("click")
		_set_filters_open(false))
	_sheet.setup(self)
	_column.add_child(_book)
	_book.setup(self)
	_set_mode(false)
	_combo_fx = ComboFx.new()
	_combo_fx.z_index = SHEET_Z + 1
	add_child(_combo_fx)
	_assembly.landed.connect(_on_landed)
	resized.connect(_resize)
	visibility_changed.connect(_visibility)
	Profile.server_state_applied.connect(_server_changed)
	_resize()
	_visibility()


func _resize() -> void:
	var compact := size.y < 840.
	_column.add_theme_constant_override("separation", 6 if compact else 9)
	_fit_bench()
	_tools.custom_minimum_size.y = 48 if compact else 54
	_slot_strip.custom_minimum_size.y = 77 if compact else 89
	_toolbar.custom_minimum_size.y = 47 if compact else 51
	_book.compact(compact)
	_info.add_theme_constant_override("separation", 4 if compact else 9)
	_headline.add_theme_font_size_override("font_size", 27 if compact else 32)
	_sort_panel.hide()


func _fit_bench() -> void:
	var content := _info.get_combined_minimum_size().y + 28.
	_bench.custom_minimum_size.y = maxf(content,clampf(roundf(size.y*0.279),232.,375.))


func _visibility() -> void:
	var active := is_visible_in_tree()
	if not active:
		_set_filters_open(false)
		_assembly.finish_swap()
	_assembly.set_process(active)
	_combo_fx.stop()
	_stop_feedback()
	_sort_panel.hide()
	_book.dismiss()
	close_sheet()
	if active:
		_server_changed()


func _server_changed() -> void:
	_catalog.clear()
	if not is_visible_in_tree() or _assembly.is_busy():
		return
	Profile.import_tower_discoveries(hero_id)
	var parts := Profile.hero_parts(hero_id)
	if _stat_values.is_empty() or parts != _cache_parts:
		_history.clear()
		_assembly.show_parts(parts)
		_refresh_stats(false)
	_refresh_slots()
	_refresh_presets()
	_refresh_tabs()
	_refresh_grid()
	_book.refresh()
	if is_sheet_open():
		open_sheet(_sheet.picked)


func _set_mode(recipes: bool) -> void:
	_book.visible = recipes
	_inventory.visible = not recipes
	_toolbar.visible = not recipes
	_set_filters_open(false)
	Forge.mark(_browse,recipes)
	Forge.mark(_manual,not recipes)
	_tools.queue_redraw()
	_guide.queue_redraw()


func show_recipes(reset := false) -> void:
	_sort_panel.hide()
	close_sheet()
	if _inventory.visible:
		_scroll_rows[_slot] = _grid.scroll_row()
	_set_mode(true)
	_refresh_tabs()
	_book.refresh(reset)


## 그 부위의 보관함을 펼친다 (작업대의 부위 칸이나 부위 탭을 눌렀을 때)
func select_slot(slot: String) -> void:
	if not TowerCraft.SLOTS.has(slot):
		return
	var restore := slot!=_slot or _book.visible
	if restore and _inventory.visible and _rarity=="" and not _combo_only:
		_scroll_rows[_slot] = _grid.scroll_row()
	if slot != _slot:
		_combo_fx.stop()
		_rarity = ""
		_combo_only = false
	_book.dismiss()
	_set_mode(false)
	_slot = slot
	close_sheet()
	_sort_panel.hide()
	if slot not in ["body","weapon"]:
		_combo_only = false
	_refresh_tabs()
	_refresh_grid()
	if restore and _scroll_rows.has(slot):
		_grid.restore_row(float(_scroll_rows[slot]))
	else:
		_grid.restore_row(0.)


## 부품 장착. 저장 → 조립 연출 → 착지하면 능력치 갱신(_on_landed). 다른 부위의 부품을 주면 그 부위로 옮겨서 끼운다
func equip(part_id: String) -> bool:
	var slot := str((GameDB.tower_parts.get(part_id, {}) as Dictionary).get("slot", _slot))
	var before := Profile.hero_parts(hero_id)
	if _assembly.is_busy() or not GameDB.tower_parts.has(part_id):
		return false
	var id := str(_def_with(_with_part(before,slot,part_id)).set_id)
	var first := not id.is_empty() and not Profile.recipe_known(id)
	if not Profile.equip_part(hero_id, slot, part_id):
		return false
	_new_discovery = id if first else ""
	_remember(before)
	_slot = slot
	if slot not in ["body","weapon"]:
		_combo_only = false
	if slot in ["body","weapon"]:
		_set_badge.hide()
	_guide.hide()
	_assembly.swap(slot, part_id)
	close_sheet()
	_refresh_tabs()
	_refresh_grid(_sort=="recommend")
	_refresh_slots()
	equipped_changed.emit(hero_id)
	return true


func _remember(parts: Dictionary) -> void:
	_history.append(parts.duplicate())
	if _history.size() > 24:
		_history.pop_front()


func undo() -> bool:
	if _history.is_empty() or _assembly.is_busy():
		return false
	if not Profile.equip_tower(hero_id, _history.back()):
		return false
	_history.pop_back()
	_clear_filters()
	_reload()
	return true


func recall(id: String) -> bool:
	var before := Profile.hero_parts(hero_id)
	if _assembly.is_busy() or not Profile.equip_recipe(hero_id,id):
		return false
	_remember(before)
	_reload()
	show_recipes(true)
	return true


## 조립 세트를 바꾼다 (Profile.select_preset). 조립 미리보기 · 능력치 · 보관함을 그 세트로 다시 그린다
func select_preset(index: int) -> bool:
	if _assembly.is_busy() or not Profile.select_preset(hero_id, index):
		return false
	_history.clear()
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
				var candidate := _def_with(_with_part(best, slot, id))
				if candidate.set_id != "" and not Profile.recipe_known(candidate.set_id):
					continue
				var dps := float(_stats(candidate)["dps"])
				if dps > top + 0.001:
					top = dps
					best[slot] = id
					improved = true
		if not improved:
			break
	var changed := 0
	for slot: String in TowerCraft.SLOTS:
		changed += int(best[slot] != before[slot])
	if changed > 0:
		if not Profile.equip_tower(hero_id,best):
			return 0
		_remember(before)
		_reload()
	return changed


## 세트와 추천 장착은 부품을 아래부터 다시 고정하고 숫자를 굴린다.
func _reload() -> void:
	close_sheet()
	_book.dismiss()
	_combo_fx.stop()
	_stop_feedback()
	_assembly.show_parts(Profile.hero_parts(hero_id),true)
	_refresh_stats(true)
	_refresh_slots()
	_refresh_tabs()
	_refresh_grid()
	_refresh_presets()
	_book.refresh(true)
	_grid.highlight_equipped()
	equipped_changed.emit(hero_id)


func _refresh_presets() -> void:
	_preset_button.text = T.t("tower.preset",[Profile.preset_index(hero_id)+1])
	_preset_button.accessibility_name = T.t("tower.book_manage") + " " + _preset_button.text
	Forge.fit_button(_preset_button,CHIP_FONT)
	for i: int in _presets.size():
		Forge.mark(_presets[i], i == Profile.preset_index(hero_id))


func current_stats() -> Dictionary:
	return _stat_values.duplicate()


func combo_text() -> String:
	return _set_badge.text if _set_badge.visible else ""


## 정렬 방식을 바꾼다 (SORTS 중 하나)
func set_sort(mode: String) -> void:
	if not SORTS.has(mode):
		return
	_scroll_rows.clear()
	_sort = mode
	_sort_panel.hide()
	_sort_button.text = T.t(str(SORT_KEYS[mode]))
	_sort_button.accessibility_name = T.t("tower.sort_label", [_sort_button.text])
	Forge.fit_button(_sort_button, CHIP_FONT, 42)
	_refresh_grid(true)


func set_filter(rarity: String, combo_only: bool) -> void:
	_rarity = rarity if rarity in RARITIES else ""
	_combo_only = combo_only and _slot in ["body","weapon"]
	_refresh_chips()
	_refresh_grid(true)


func _show_owned(only: bool) -> void:
	_scroll_rows.clear()
	_owned_only = only
	_refresh_chips()
	_refresh_grid(true)


## 필터와 부위 선택은 같은 칸에서 전환한다. 보관함 높이와 스크롤은 건드리지 않는다.
func _set_filters_open(open: bool) -> void:
	if _filters.visible == open:
		return
	_slots.visible = not open
	_filters.visible = open
	_slot_strip.queue_redraw()
	_refresh_chips()


func _toggle_filters() -> void:
	_set_filters_open(not _filters.visible)


func _clear_filters() -> void:
	_scroll_rows.clear()
	_owned_only = false
	_grid.set_comparison(false)
	set_filter("",false)


func _candidates(slot: String) -> Array[Dictionary]:
	var equipped := Profile.hero_parts(hero_id)
	if _cache_parts != equipped or _part_count != GameDB.tower_parts.size():
		_cache_parts = equipped
		_part_count = GameDB.tower_parts.size()
		_catalog.clear()
	if _catalog.has(slot):
		return _catalog[slot]
	var now := stats_with(equipped)
	var rows: Array[Dictionary] = []
	for id: String in GameDB.tower_parts:
		var part: Dictionary = GameDB.tower_parts[id]
		if str(part.slot) != slot:
			continue
		var def := _def_with(_with_part(equipped, slot, id))
		var combo := slot in ["body","weapon"] and Profile.recipe_known(def.set_id)
		var delta := float(_stats(def).dps) - float(now.dps)
		rows.append({"id":id, "art":TowerArt.art_id(id), "rarity":str(part.get("rarity","common")),
				"equipped":equipped[slot]==id, "combo":combo, "recipe":def.set_id if combo else "", "delta":delta,
				"name":part_name(id), "role":Forge.role(part)})
	_catalog[slot] = rows
	return rows


func shown_items(slot: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in _candidates(slot):
		if (_rarity != "" and _rarity != row.rarity) or (_combo_only and not row.combo):
			continue
		var owned := Profile.has("part", row.id)
		if _owned_only and not owned:
			continue
		var item := row.duplicate()
		item["locked"] = not owned
		item["rank"] = _rank(item, _sort)
		out.append(item)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank < b.rank)
	return out


## 정렬 순위 (작을수록 앞). 추천 = 장착 중 → 보유 → 조합이 되는 것 → 초당 피해가 많이 오르는 순. 같은 값은 id 순으로 늘 같은 자리에
func _rank(item: Dictionary, mode: String) -> Array:
	if mode == "name":
		return [str(item.name),str(item.id)]
	if mode == "rarity":
		return [RARITIES.find(str(item["rarity"])), -float(item["delta"]), str(item["id"])]
	return [0 if bool(item["equipped"]) else 1, int(item.locked), 0 if bool(item["combo"]) else 1, -float(item["delta"]), str(item["id"])]


## 그 부품을 끼웠을 때 완성되는 조합 이름 ("" = 없음)
func combo_with(part_id: String) -> String:
	var part: Dictionary = GameDB.tower_parts.get(part_id, {})
	var slot := str(part.get("slot", ""))
	if not (slot in ["body", "weapon"]):
		return ""
	var def := _def_with(_with_part(Profile.hero_parts(hero_id), slot, part_id))
	return combo_name(def) if Profile.recipe_known(def.set_id) else ""


## 초당 피해는 모든 직접 타깃을 맞힐 때의 치명 기대값이다. 적 배치에 따른 폭발 피해와 광선 누적은 특성으로 따로 표시한다.
func stats_with(parts: Dictionary) -> Dictionary:
	return _stats(_def_with(parts))


func _stats(def: Dictionary) -> Dictionary:
	var st := UpgradeSystem.compute(def, [], GameDB.bal("towers", {}))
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


func open_sheet(part_id: String) -> void:
	if _assembly.is_busy() or not GameDB.tower_parts.has(part_id):
		return
	_sort_panel.hide()
	_set_filters_open(false)
	_combo_fx.stop()
	_sheet.present(part_id)


func close_sheet() -> void:
	_sheet.dismiss()


func is_sheet_open() -> bool:
	return _sheet.visible and _sheet.is_inside_tree()


func go_back() -> bool:
	if _combo_fx != null and _combo_fx.is_playing():
		_combo_fx.stop()
		return true
	if _sort_panel.visible:
		_sort_panel.hide()
		return true
	if _book.overlay.visible:
		_book.cancel()
		return true
	if is_sheet_open():
		close_sheet()
		return true
	if _filters.visible:
		_toggle_filters()
		return true
	if _book.visible:
		select_slot(_slot)
		return true
	return false


func picked_part() -> String:
	return _sheet.picked


func _on_landed(slot_done: String) -> void:
	_guide.show()
	_refresh_stats(true)
	_book.refresh()
	if _slot==slot_done:
		_grid.highlight_equipped()


func _refresh_grid(reset := false) -> void:
	if _grid == null:
		return
	var items := shown_items(_slot)
	if reset or _last_slot != _slot:
		_grid.scroll.scroll_vertical = 0
	_last_slot = _slot
	_grid.set_items(items)
	var total := _candidates(_slot).size()
	_count.text = str(total) if items.size()==total else "%d/%d" % [items.size(),total]
	var font := _storage.get_theme_font("font")
	var space := 232. - _count.get_combined_minimum_size().x
	_storage.custom_minimum_size.x = minf(space,font.get_string_size(_storage.text,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+3.)
	ShopSkin.fit_now(_storage,24,15)
	_empty_area.visible = items.is_empty()


func _refresh_tabs() -> void:
	var parts := Profile.hero_parts(hero_id)
	_storage.text = T.t("tower.book_edit",[T.t(SLOT_KEYS[_slot])])
	ShopSkin.fit_now(_storage,24,15)
	var available := {}
	for id: String in GameDB.tower_parts:
		var slot: String = GameDB.tower_parts[id].slot
		if slot == _slot:
			available[GameDB.tower_parts[id].get("rarity","common")] = true
	for slot: String in _tabs:
		var b: Button = _tabs[slot]
		var selected := not _book.visible and slot == _slot
		Forge.mark(b,selected)
		var caption: Label = b.get_meta("caption")
		var counter: Label = b.get_meta("count")
		caption.add_theme_color_override("font_color",Forge.GOLD if selected else Forge.LIGHT)
		counter.add_theme_color_override("font_color",Color("c5f7ff") if selected else Color("afcaea"))
		var label := part_name(parts[slot])
		counter.text = label
		if label.length()>=7 and not label.contains(" "):
			counter.text = label.left(-1)+"\u2060"+label.right(1)
		ShopSkin.fit_now(counter,18,13)
		b.accessibility_name = T.t("tower.book_edit",[caption.text]) + " " + label
	_update_undo()
	_combo_chip.visible = _slot in ["body","weapon"] and _candidates(_slot).any(func(row: Dictionary) -> bool: return row.combo)
	if not _combo_chip.visible:
		_combo_only = false
	for rarity: String in RARITIES:
		(_chips[rarity] as Button).visible = available.has(rarity)
	if _rarity != "" and not available.has(_rarity):
		_rarity = ""
	_refresh_chips()


func _refresh_chips() -> void:
	for rarity: String in _chips:
		var b: Button = _chips[rarity]
		if b.get_meta("picked",false) == (rarity == _rarity):
			continue
		Forge.mark(b,rarity == _rarity,Forge.RANK.get(rarity,Forge.LIGHT))
		if b.has_meta("caption"):
			var title: Label = b.get_meta("caption")
			title.add_theme_color_override("font_color", Forge.LIGHT if rarity == _rarity else Forge.RANK[rarity])
			title.add_theme_constant_override("outline_size",3)
	Forge.mark(_combo_chip,_combo_only)
	Forge.mark(_owned_button,_owned_only)
	var count := int(_rarity!="")+int(_combo_only)+int(_grid.compare_damage)
	_filter_button.text = T.t("tower.filter.title")+(" "+str(count) if count>0 else "")
	_filter_button.accessibility_name = _filter_button.text
	Forge.fit_button(_filter_button,CHIP_FONT,36.)
	Forge.mark(_filter_button,_filters.visible or count>0)
	Forge.mark(_compare_button,_grid.compare_damage)
	_filter_button.queue_redraw()


func _tap_tower(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var slot := _assembly.slot_at(event.position)
		if not slot.is_empty():
			_stage.accept_event()
			Sfx.play("click")
			select_slot(slot)


func _draw_guide() -> void:
	if _book.visible or _assembly.is_busy() or _stage.size.x < 160.:
		return
	var bounds := _assembly.slot_bounds(_slot)
	var target := bounds.get_center()
	var y := clampf(target.y,24.,_stage.size.y-30.)
	var x := maxf(70.,bounds.position.x-9.)
	var start := Vector2(60.,y)
	var end := Vector2(x,y)
	_guide.draw_line(start,end,Forge.INK,4.,true)
	_guide.draw_line(start,end,Forge.GOLD,1.5,true)
	_guide.draw_circle(end,4.5,Forge.GOLD,true,-1.,true)
	var title := T.t(SLOT_KEYS[_slot])
	var width := _guide.get_theme_default_font().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	var rect := Rect2(2,y-17.,clampf(width+18.,62.,minf(86.,x-9.)),34.)
	Forge.Trim.band(_guide,rect,8.,Forge.GOLD,Forge.METAL)
	Forge.Trim.band(_guide,rect.grow(-1.5),7.,Color("253e64"),Forge.INK)
	Forge.stamp(_guide,title,rect.grow(-6.),17,Forge.LIGHT)


func _recommend() -> void:
	if _assembly.is_busy():
		return
	Sfx.play("click")
	_sort_panel.hide()
	var count := auto_equip()
	_stop_feedback()
	_feedback.text = T.t("tower.fitted",[count]) if count > 0 else T.t("tower.best")
	_headline.hide()
	_feedback.show()
	ShopSkin.fit_now(_feedback,20,15)
	_feedback_tween = create_tween()
	_feedback_tween.tween_interval(2.4)
	_feedback_tween.tween_callback(_stop_feedback)


func _stop_feedback() -> void:
	if _feedback_tween != null:
		_feedback_tween.kill()
		_feedback_tween = null
	_feedback.hide()
	_headline.show()


## 작은 꼬리표 (특성 · 등급 · 부위): 색 판 + 진한 글자
static func tag_label(text: String, fill: Color) -> Label:
	var tag := UiTheme.label(" %s " % text, TAG_FONT, UiTheme.INK)
	tag.add_theme_stylebox_override("normal", UiTheme.box(fill, UiTheme.INK, 2, 4, 10))
	tag.add_theme_constant_override("outline_size", 0)
	return tag


func _open_presets() -> void:
	Sfx.play("click")
	_set_filters_open(false)
	_sort_choices.hide()
	_preset_choices.show()
	_preset_choices.size = _preset_choices.get_combined_minimum_size()
	var below := _preset_button.get_global_rect().end - global_position
	_preset_choices.position = below + Vector2(-_preset_choices.size.x,4.)
	_sort_panel.show()


func _open_sort() -> void:
	Sfx.play("click")
	_set_filters_open(false)
	_sort_choices.show()
	_preset_choices.hide()
	for i: int in _menu_buttons.size():
		Forge.mark(_menu_buttons[i],SORTS[i]==_sort)
	var below := _sort_button.get_global_rect().end - global_position
	_sort_choices.size = _sort_choices.get_combined_minimum_size()
	_sort_choices.position = Vector2(below.x-_sort_choices.size.x,minf(below.y+3,size.y-_sort_choices.size.y-8))
	_sort_panel.show()


func _refresh_slots() -> void:
	var parts := Profile.hero_parts(hero_id)
	for slot: String in _tabs:
		var icon: TextureRect = _tabs[slot].get_meta("icon")
		icon.texture = TowerArt.texture(str(parts[slot]),1 if slot=="weapon" else 0)


func _refresh_stats(animate: bool) -> void:
	var def := _def_with(Profile.hero_parts(hero_id))
	var now := _stats(def)
	if _rolling != null:
		_rolling.kill()
		_rolling = null
	for row: Array in STAT_ROWS:
		var key: String = row[0]
		var label: Label = _stat_labels[key]
		var before := float(_stat_values.get(key,now[key]))
		var after := float(now[key])
		var fmt := "%."+str(row[2])+"f"
		label.modulate = Color.WHITE
		if animate and not is_equal_approx(before,after):
			if _rolling == null:
				_rolling = create_tween().set_parallel()
			_rolling.tween_method(func(v: float) -> void: label.text = fmt % v,before,after,STAT_ROLL_SEC)
			label.modulate = Forge.MINT if after > before else Color("ff9994")
			_rolling.tween_property(label,"modulate",Color.WHITE,0.4).set_delay(0.36)
		else:
			label.text = fmt % after
	_stat_values = now
	_dial.attune(ELEMENT_COLORS.get(def.get("element",""),Forge.GOLD),not animate)
	Forge.wipe(_traits_box)
	_traits_box.add_child(Forge.tag(T.t(str(ATTACK_KEYS.get(str(def.get("attack","")),ATTACK_KEYS["single"]))),TAG_PLAIN))
	if ELEMENT_KEYS.has(str(def.get("element",""))):
		var element := str(def.element)
		_traits_box.add_child(Forge.tag(T.t(ELEMENT_KEYS[element]),ELEMENT_COLORS[element]))
	Forge.traits(_traits_box,now.traits,{},true)
	var combo := combo_name(def)
	_set_badge.visible = combo != ""
	_tap_hint.visible = combo == ""
	_guide.queue_redraw()
	_set_badge.text = T.t("tower.combo",[combo])
	var recipe := str(def.set_id)
	_set_badge.set_meta("recipe",recipe)
	Forge.fit_strip(_set_badge)
	if animate and recipe != "" and _last_combo != recipe and is_visible_in_tree():
		_show_set_banner(combo,recipe,def.parts)
	_last_combo = recipe
	_new_discovery = ""
	_update_undo()


func _update_undo() -> void:
	_undo.disabled = _history.is_empty() or _assembly.is_busy()
	_undo.modulate = Color("8797af") if _undo.disabled else Color.WHITE


func _show_set_banner(combo: String, recipe: String, parts: Dictionary) -> void:
	var stage := _assembly.get_global_rect()
	_combo_fx.play(T.t("tower.book_first" if recipe == _new_discovery else "tower.combo_title"),combo,stage.get_center()-global_position,parts,recipe)
