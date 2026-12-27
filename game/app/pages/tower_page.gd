## 타워 책. 부위의 부품과 조합 도감을 고르고 도면 위에서 조립한다. 가로 = 펼친 책 (왼쪽 장 도면 · 오른쪽 장 부품), 세로 = 그 책의 한 쪽.
## 여기에는 조립의 상태와 행동만 있다. 배치와 그리기는 tower_leaf (부품) · tower_draft (도면), 조합의 기록은 tower_recipes.
## 비교·추천은 전투와 같은 계산을 쓴다. 초당 피해는 직접 타격의 치명 기대값, 폭발과 광선 누적은 특성에 표시한다.
class_name TowerPage
extends Control

signal equipped_changed(hero_id: String)
signal summon_requested
## 속성표를 연다 (그 타워의 속성부터)
signal elements_requested(element: String)

const Forge := preload("res://game/app/pages/tower_skin.gd")
const Action := preload("res://game/ui/lobby_button.gd")
const WidePage := preload("res://game/app/wide_page.gd")
const Leaf := preload("res://game/app/pages/tower_leaf.gd")
const Recipes := preload("res://game/app/pages/tower_recipes.gd")
const AUTO_PASSES := 4
const TAG_FONT := 18
const TAG_PLAIN := Color("c5d8ef")
const T_ON := "tower.badge.on"
const TAG_BONUS := Color("8fecc5")
const SHEET_Z := 20
const HISTORY := 24
const SLOT_KEYS := { "base": "tower.slot.base", "body": "tower.slot.body", "weapon": "tower.slot.weapon", "rune": "tower.slot.rune" }
const ATTACK_KEYS := { "single": "tower.attack.single", "splash": "tower.attack.splash", "beam": "tower.attack.beam", "heal": "tower.attack.heal", "slow": "tower.attack.slow" }
const SORTS: Array[String] = ["recommend", "rarity", "name"]
const SORT_KEYS := { "recommend": "tower.sort.recommend", "rarity": "tower.sort.rarity", "name": "tower.sort.name" }
## 능력치 줄: [키, 이름 키, 소수 자리, 큰 값이 좋은가]
const STAT_ROWS := [["dps", "tower.stat.dps", 1, true], ["damage", "tower.stat.damage", 1, true], ["rate", "tower.stat.rate", 2, true], ["range", "tower.stat.range", 1, true]]

var hero_id := ""
## 가로 배치 = 펼친 책
var wide := false
var leaf := Leaf.new()
var _slot := "weapon"
var _sort := "recommend"
var _owned_only := false
var _assembly: TowerAssembly
var _grid: PartGrid
var _auto := Action.new()
var _book: Recipes
var _catalog: Dictionary = {}
var _cache_parts: Dictionary = {}
var _part_count := -1
var _last_slot := ""
var _scroll_rows: Dictionary = {}
## 지금 서 있는 탑의 능력치와 그 조합 ("" = 없음)
var _stat_values: Dictionary = {}
var _combo := ""
var _history: Array[Dictionary] = []
var _new_discovery := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hero_id == "" and not GameDB.hero_towers.is_empty():
		hero_id = str(Profile.hero_deck()[0]) if not Profile.hero_deck().is_empty() else str(GameDB.hero_towers.keys()[0])
	ShopSkin.place(self, ShopSkin.panel(Color("090f22de"), Color.TRANSPARENT, 0, 0), 0, 0, 0, 0)
	if hero_id == "":
		add_child(UiTheme.label(T.t("tower.none"), UiTheme.HEADING_SIZE))
		return
	_book = Recipes.new(self)
	leaf.setup(self)
	_auto.pressed.connect(_recommend)
	_assembly.landed.connect(_on_landed)
	resized.connect(leaf.fit)
	visibility_changed.connect(_visibility)
	Profile.server_state_applied.connect(_server_changed)
	WidePage.follow(self, _fit_screen)
	_visibility()


func _fit_screen() -> void:
	if not is_inside_tree():
		return
	var on := WidePage.suits(self)
	if on != wide:
		wide = on
		leaf.turn()
		_owned_only = false
		_refresh_grid(true)
	WidePage.place(self, on)
	leaf.fit()


func _visibility() -> void:
	var active := is_visible_in_tree()
	if not active:
		_assembly.finish_swap()
	_assembly.set_process(active)
	leaf.fold()
	close_sheet()
	if active:
		_server_changed()
		leaf.reveal()


func _server_changed() -> void:
	_catalog.clear()
	if not is_visible_in_tree() or _assembly.is_busy():
		return
	Profile.import_tower_discoveries(hero_id)
	var parts := Profile.hero_parts(hero_id)
	if _stat_values.is_empty() or parts != _cache_parts:
		_history.clear()
		_assembly.show_parts(parts)
		_settle(false)
	_book.refresh()
	_refresh_grid()
	if is_sheet_open():
		open_sheet(picked_part())


## 부품 쪽 ↔ 조합 도감 쪽
func _open_book(on: bool) -> void:
	if on and not _book.open:
		_scroll_rows[_slot] = _grid.scroll_row()
	_book.open = on
	_grid.scroll.visible = not on
	leaf.queue()


func show_recipes() -> void:
	close_sheet()
	_open_book(true)


## 그 부위의 부품들을 펼친다 (도면의 이름표나 탑의 그 부위를 눌렀을 때)
func select_slot(slot: String) -> void:
	if not TowerCraft.SLOTS.has(slot):
		return
	var turned := slot != _slot or _book.open
	if turned and not _book.open:
		_scroll_rows[_slot] = _grid.scroll_row()
	_open_book(false)
	_slot = slot
	close_sheet()
	_refresh_grid()
	_grid.restore_row(float(_scroll_rows.get(slot, 0.0)) if turned else 0.0)


## 부품 장착. 저장 → 조립 연출 → 맞물리면 능력치 갱신 (_on_landed). 다른 부위의 부품을 주면 그 부위로 옮겨서 끼운다
func equip(part_id: String) -> bool:
	var slot := str((GameDB.tower_parts.get(part_id, {}) as Dictionary).get("slot", _slot))
	var before := Profile.hero_parts(hero_id)
	if _assembly.is_busy() or not GameDB.tower_parts.has(part_id):
		return false
	var id := str(_def_with(_with_part(before, slot, part_id)).set_id)
	var first := not id.is_empty() and not Profile.recipe_known(id)
	if not Profile.equip_part(hero_id, slot, part_id):
		return false
	_new_discovery = id if first else ""
	_remember(before)
	_slot = slot
	_assembly.swap(slot, part_id)
	close_sheet()
	_book.refresh()
	_refresh_grid(_sort == "recommend")
	equipped_changed.emit(hero_id)
	return true


func _remember(parts: Dictionary) -> void:
	_history.append(parts.duplicate())
	if _history.size() > HISTORY:
		_history.pop_front()


func undo() -> bool:
	if _history.is_empty() or _assembly.is_busy():
		return false
	if not Profile.equip_tower(hero_id, _history.back()):
		return false
	_history.pop_back()
	_owned_only = false
	_reload()
	return true


func can_undo() -> bool:
	return not _history.is_empty() and not _assembly.is_busy()


func recall(id: String) -> bool:
	var before := Profile.hero_parts(hero_id)
	if _assembly.is_busy() or not Profile.equip_recipe(hero_id,id):
		return false
	_remember(before)
	_reload()
	show_recipes()
	return true


## 다른 특별 타워(1 · 2 · 3)를 조립한다. 처음 고르는 타워는 지금 조립으로 시작한다. 도면 · 능력치 · 부품 카드를 그 타워로 다시 그린다
func select_preset(index: int) -> bool:
	var ids := GameDB.hero_towers.keys()
	if _assembly.is_busy() or index < 0 or index >= ids.size() or ids[index] == hero_id:
		return false
	Profile.start_tower(ids[index], hero_id)
	hero_id = ids[index]
	_history.clear()
	_reload()
	return true


func tower_name() -> String:
	return T.data("hero_tower", hero_id, "name", str(GameDB.hero_towers[hero_id]["name"]))


func preset_index() -> int:
	return GameDB.hero_towers.keys().find(hero_id)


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


## 특별 타워를 바꾸거나 여러 부품을 한꺼번에 바꿨다: 탑을 다시 짓고 책을 다시 적는다
func _reload() -> void:
	close_sheet()
	_assembly.show_parts(Profile.hero_parts(hero_id), true)
	if not _assembly.is_busy():
		_settle(true)
	_book.refresh()
	_refresh_grid()
	_grid.highlight_equipped()
	equipped_changed.emit(hero_id)


func current_stats() -> Dictionary:
	return _stat_values.duplicate()


## 지금 서 있는 탑의 조합 ("" = 없음)
func combo_text() -> String:
	return T.t("tower.combo", [Recipes.title(_combo)]) if _combo != "" else ""


## 정렬 방식을 바꾼다 (SORTS 중 하나)
func set_sort(mode: String) -> void:
	if not SORTS.has(mode):
		return
	_scroll_rows.clear()
	_sort = mode
	_refresh_grid(true)


func show_owned(only: bool) -> void:
	_scroll_rows.clear()
	_owned_only = only
	_refresh_grid(true)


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
		var stats := _stats(def)
		var delta := float(stats.dps) - float(now.dps)
		rows.append({"id":id, "art":TowerArt.art_id(id), "rarity":str(part.get("rarity","common")),
				"equipped":equipped[slot]==id, "combo":combo, "recipe":def.set_id if combo else "", "delta":delta, "stats":stats,
				"name":part_name(id), "role":Forge.role(part)})
	_catalog[slot] = rows
	return rows


func shown_items(slot: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in _candidates(slot):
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
		return [Rarity.ORDER.find(str(item["rarity"])), -float(item["delta"]), str(item["id"])]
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


## 부품을 도면에 매달아 본다
func open_sheet(part_id: String) -> void:
	if not _assembly.is_busy() and GameDB.tower_parts.has(part_id):
		leaf.fold()
		leaf.choose(part_id)


func close_sheet() -> void:
	leaf.dismiss()


func is_sheet_open() -> bool:
	return not (leaf.picked + leaf.recipe).is_empty()


func go_back() -> bool:
	if leaf.fold():
		return true
	if is_sheet_open():
		close_sheet()
		return true
	if _book.open:
		select_slot(_slot)
		return true
	return false


func picked_part() -> String:
	return leaf.picked


func _on_landed(slot_done: String) -> void:
	leaf.fitted()
	_settle(true)
	if _slot == slot_done:
		_grid.highlight_equipped()


func _refresh_grid(reset := false) -> void:
	if _grid == null:
		return
	if reset or _last_slot != _slot:
		_grid.scroll.scroll_vertical = 0
	_last_slot = _slot
	_grid.expected = _candidates(_slot).size()
	_grid.slim = not wide
	_grid.set_items(shown_items(_slot))
	leaf.queue()


## 펼친 부위의 부품 수 (걸렀으면 보이는 수 / 모두)
func tally() -> String:
	var total := _candidates(_slot).size()
	return str(total) if _grid.item_count() == total else "%d/%d" % [_grid.item_count(), total]


## 탑의 그 부위를 직접 눌렀다
func tap_tower(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var slot := _assembly.slot_at(event.position)
		if not slot.is_empty():
			accept_event()
			Sfx.play("click")
			select_slot(slot)


func _recommend() -> void:
	if _assembly.is_busy():
		return
	var count := auto_equip()
	leaf.draft.tell(T.t("tower.fitted", [count]) if count > 0 else T.t("tower.best"))


## 작은 꼬리표 (특성 · 등급 · 부위): 색 판 + 진한 글자
static func tag_label(text: String, fill: Color) -> Label:
	var tag := UiTheme.label(" %s " % text, TAG_FONT, UiTheme.INK)
	tag.add_theme_stylebox_override("normal", UiTheme.box(fill, UiTheme.INK, 2, 4, 10))
	tag.add_theme_constant_override("outline_size", 0)
	return tag


## 조립이 끝난 탑의 능력치와 조합을 적는다. fresh = 방금 조립했다 → 새 조합이면 축하한다
func _settle(fresh: bool) -> void:
	var def := _def_with(Profile.hero_parts(hero_id))
	_stat_values = _stats(def)
	var made := str(def.set_id)
	if fresh and made != "" and made != _combo and is_visible_in_tree():
		leaf.draft.celebrate(made, made == _new_discovery)
	_combo = made
	_new_discovery = ""
	leaf.queue()
