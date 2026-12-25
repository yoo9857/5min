## 타워 책의 오른쪽 장 (가로 화면): 무엇인가(부품 · 조합) → 끼우면 얼마나 세지나 → 조립 → 다른 부품들. 용사 · 무기 도감과 같은 차례다.
## 비교 창을 따로 띄우지 않는다: 고른 부품은 왼쪽 도면에 매달리고 (tower_draft), 바뀌는 수치는 여기에 적힌다.
extends Control

const Album := preload("res://game/app/pages/collection_album.gd")
const Spread := preload("res://game/app/pages/collection_spread.gd")
const Slip := preload("res://game/app/pages/collection_slip.gd")
const Gauge := preload("res://game/app/pages/collection_gauge.gd")
const Forge := preload("res://game/app/pages/tower_skin.gd")
const Print := preload("res://game/app/pages/tower_print.gd")
const Compare := preload("res://game/app/pages/tower_compare.gd")
const Draft := preload("res://game/app/pages/tower_draft.gd")
const Hoist := preload("res://game/ui/tower_hoist.gd")
const Action := preload("res://game/ui/lobby_button.gd")
## 오른쪽 장의 폭 (화면 폭에 견준 몫 · 가장 좁게 · 가장 넓게)
const SHARE := 0.455
const LEAST := 600.0
const MOST := 800.0
const TABS := 44.0
const HEAD := 98.0
const STATS := 96.0
const ACTION := 62.0
const RULE := 24.0
const SHELF := 40.0
const PIC := 92.0
const CARD_LOW := 78.0
const CARD_WIDE := 104.0
const EMBLEMS := { "damage": "damage", "rate": "attack_interval", "range": "attack_range" }

var page: TowerPage
var draft := Draft.new()
var album := Album.new()
## 도면에 매달아 본 부품 · 조합 ("" = 지금 조립 그대로)
var picked := ""
var recipe := ""
var manual := Print.tab(T.t("tower.manual"), 21, "page_turn")
var browse := Print.tab("", 21, "page_turn")
var undo := Print.tab(T.t("tower.undo"), 20, "paper_open")
var shelf := Control.new()
var title := Print.ink("", 38)
var grade := Print.ink("", 20)
var note := Print.ink("", 20)
var changes := HBoxContainer.new()
var values := {}
var actions := HBoxContainer.new()
var main := Action.new()
var recipes := GridContainer.new()
var recipe_cards := {}
var _owned := Print.tab(T.t("tower.owned_only"), 19, "pen_tick")
var _sort := Print.tab("", 19, "paper_open")
var _heading := Print.ink("", 26)
var _picture := Control.new()
var _stats := Control.new()
var _shown := {}
var _slip := Slip.new()
var _away := Control.new()
var _hoist: Hoist
var _queued := false
var _pop: Tween
var _span := Vector2.ZERO


func setup(owner_page: TowerPage) -> void:
	page = owner_page
	_hoist = page._assembly as Hoist
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_sort.get_meta("word") as Label).offset_right = -30
	_sort.draw.connect(func() -> void:
		var tip := Vector2(_sort.size.x - 24, _sort.size.y * 0.5)
		_sort.draw_colored_polygon(PackedVector2Array([tip + Vector2(-6, -4), tip + Vector2(6, -4), tip + Vector2(0, 5)]), Album.FAINT))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	page.add_child(album)
	page.add_child(draft)
	page.add_child(self)
	for i: int in 3:
		page.move_child([album, draft, self][i] as Node, 1 + i)
	ShopSkin.pin(album, 0, 0, 0, 0)
	ShopSkin.pin(draft, 0, 0, 0, 0)
	draft.setup(page)
	for part: Control in [manual, browse, undo, title, grade, note, changes, _picture, _stats, actions, _heading, _owned, _sort, shelf]:
		add_child(part)
	manual.pressed.connect(func() -> void: page.select_slot(page._slot))
	browse.pressed.connect(func() -> void:
		page._combo_fx.stop()
		page.show_recipes())
	undo.pressed.connect(page.undo)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.draw.connect(_draw_picture)
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	changes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	changes.add_theme_constant_override("separation", 6)
	for row: Array in TowerPage.STAT_ROWS:
		values[row[0]] = _figure(row)
	actions.add_theme_constant_override("separation", 12)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_stretch_ratio = 1.35
	main.paper = true
	main.pressed.connect(_act)
	ClickFx.sounds(main, "")
	actions.add_child(main)
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_owned.pressed.connect(func() -> void: page._show_owned(not page._owned_only))
	_sort.pressed.connect(_offer_sorts)
	ShopSkin.place(shelf, recipes, 0, 0, 0, 0)
	recipes.add_theme_constant_override("h_separation", 8)
	recipes.add_theme_constant_override("v_separation", 8)
	for entry: Dictionary in GameDB.part_sets:
		recipe_cards[entry.id] = _recipe_card(entry)
	ShopSkin.place(page, _away, 0, 0, 0, 0)
	_away.z_index = TowerPage.SHEET_Z
	_away.hide()
	_away.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_away.accept_event()
			_fold_slip())
	_away.add_child(_slip)
	_slip.chosen.connect(func(key: String) -> void:
		_fold_slip()
		page.set_sort(str(TowerPage.SORT_KEYS.find_key(key))))


func _figure(row: Array) -> Dictionary:
	var big: bool = row[0] == "dps"
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.add_child(box)
	var caption := Print.ink(T.t(str(row[1])), 19, Album.FAINT)
	ShopSkin.place(box, caption, 0 if big else 28, 0, 0, 26, Rect2(0, 0, 1, 0))
	ShopSkin.fit(caption, 19, 12)
	if not big:
		var mark := str(EMBLEMS[row[0]])
		box.draw.connect(func() -> void: Album.emblem(box, mark, Rect2(0, 1, 24, 24)))
	var value := Print.ink("", 46 if big else 29)
	value.clip_text = false
	ShopSkin.place(box, value, 0, 22, 0, 76, Rect2(0, 0, 1, 0))
	var delta := Print.ink("", 26 if big else 19, Print.UP, HORIZONTAL_ALIGNMENT_RIGHT)
	ShopSkin.place(box, delta, 0, 32, 0, 72, Rect2(0, 0, 1, 0))
	var gauge := Gauge.new()
	ShopSkin.place(box, gauge, 0, 74, 0, 84, Rect2(0, 0, 1, 0))
	return { "box": box, "value": value, "delta": delta, "gauge": gauge }


func _recipe_card(entry: Dictionary) -> Button:
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(card, "page_pick")
	card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	card.draw.connect(func() -> void: Print.recipe_card(card, entry, recipe == str(entry.id)))
	card.pressed.connect(pick_recipe.bind(str(entry.id)))
	recipes.add_child(card)
	return card


## 책을 폈다 접는다 (가로 ↔ 세로). 부품들의 자리는 tower_layout 이 옮긴다
func open(on: bool) -> void:
	picked = ""
	recipe = ""
	_fold_slip()
	for part: Control in [album, draft, self]:
		part.visible = on
	_hoist.finish_swap()
	_hoist.rest(Profile.hero_parts(page.hero_id))
	_hoist.drafted = on


func fit() -> void:
	var wide := clampf(page.size.x * SHARE, LEAST, MOST)
	album.fold = page.size.x - Album.RIGHT - wide - Album.INNER
	var tall := page.size.y - Album.TOP - Album.BOTTOM
	_span = Vector2(wide, tall)
	ShopSkin.pin(self, album.fold + Album.INNER, Album.TOP, album.fold + Album.INNER + wide, Album.TOP + tall, Rect2())
	draft.fit(Rect2(46, 38, album.fold - 30 - 46, page.size.y - 38 - 56))
	var tab := (wide - 20) / 3.2
	ShopSkin.pin(manual, 0, 0, tab, TABS, Rect2())
	ShopSkin.pin(browse, tab + 6, 0, tab * 2.2 + 6, TABS, Rect2())
	ShopSkin.pin(undo, wide - tab + 8, 0, wide, TABS, Rect2())
	var y := TABS + 10.0
	ShopSkin.pin(_picture, 0, y, PIC, y + PIC, Rect2())
	var left := PIC + 14.0
	ShopSkin.pin(title, left, y - 6, wide, y + 42, Rect2())
	ShopSkin.pin(grade, left + 1, y + 40, left + 90, y + 66, Rect2())
	ShopSkin.pin(note, left + 60, y + 40, wide, y + 66, Rect2())
	ShopSkin.pin(changes, left, y + 68, left, y + 98, Rect2())
	y += HEAD + 6.0
	ShopSkin.pin(_stats, 0, y, wide, y + STATS, Rect2())
	var first := wide * 0.33
	var rest := (wide - first - 28.0 + 22.0) / 3.0
	var at := 0.0
	for row: Array in TowerPage.STAT_ROWS:
		var each := first if row[0] == "dps" else rest - 22.0
		ShopSkin.pin(values[row[0]].box, at, 0, at + each, STATS, Rect2())
		at += each + (28.0 if row[0] == "dps" else 22.0)
	y += STATS + 2.0
	ShopSkin.pin(actions, -4, y, wide + 4, y + ACTION, Rect2())
	y += ACTION + RULE
	album.divider = Vector3(album.fold + Album.INNER, Album.TOP + y - RULE * 0.5 + 1.0, album.fold + Album.INNER + wide)
	album.queue_redraw()
	ShopSkin.pin(_heading, 2, y, wide * 0.42, y + SHELF, Rect2())
	ShopSkin.pin(_sort, wide * 0.72 + 4, y, wide, y + SHELF, Rect2())
	ShopSkin.pin(_owned, wide * 0.44, y, wide * 0.72 - 4, y + SHELF, Rect2())
	y += SHELF + 8.0
	ShopSkin.pin(shelf, 0, y, wide + 8, tall, Rect2())
	var look := Spread.roster(Vector2(wide, tall - y), recipe_cards.size(), CARD_LOW, CARD_WIDE, Vector2(CARD_WIDE, CARD_LOW))
	recipes.columns = int(look["columns"])
	ShopSkin.pin(recipes, 0, 0, -8, 0)
	for card: Button in recipe_cards.values():
		card.custom_minimum_size = Vector2(0, float(look["height"]))
	queue()


## 여러 곳이 한꺼번에 바뀌어도 한 프레임에 한 번만 다시 적는다
func queue() -> void:
	if not _queued and page.wide:
		_queued = true
		_sync.call_deferred()


func _sync() -> void:
	_queued = false
	if not page.wide or not page.is_visible_in_tree():
		return
	var journal := page._book.visible
	draft.sync()
	Print.press(manual, not journal)
	Print.retitle(browse, page._browse.text)
	Print.press(browse, journal)
	undo.disabled = page._undo.disabled
	Print.press(undo, false)
	Print.press(_owned, page._owned_only)
	Print.retitle(_sort, T.t(str(TowerPage.SORT_KEYS[page._sort])))
	Print.press(_sort, false)
	_owned.visible = not journal
	_sort.visible = not journal
	recipes.visible = journal
	if journal:
		Print.write(_heading, T.t("tower.book_tip"), 26, 15)
		_tell_recipe()
	else:
		Print.write(_heading, "%s   %s" % [T.t(str(TowerPage.SLOT_KEYS[page._slot])), page._count.text], 26, 15)
		_tell_part()
	_picture.queue_redraw()


func _tell_part() -> void:
	var worn := Profile.hero_parts(page.hero_id)
	var id := picked if picked != "" else str(worn[page._slot])
	var part: Dictionary = GameDB.tower_parts[id]
	var slot := str(part.slot)
	var rarity := str(part.get("rarity", "common"))
	_shown = { "art": Print.part_picture(TowerArt.art_id(id)), "grade": rarity, "recipe": "" }
	Print.write(title, TowerPage.part_name(id), 38, 20)
	_describe(TowerPage.rarity_name(rarity), (Album.TONES[rarity] as Color).darkened(0.3), TowerPage.part_desc(id))
	var mine := Profile.has("part", id)
	var on: bool = worn[slot] == id
	var parts := TowerPage._with_part(worn, slot, id)
	_count_up(worn, parts, page._candidates(slot))
	draft.describe(Compare.bond(page, id), page._def_with(parts), page.stats_with(parts))
	main.disabled = on
	main.deploy_mark = "assemble"
	if on:
		main.display(Action.Face.ACTIVE, T.t("tower.sheet.equipped"))
	elif mine:
		main.display(Action.Face.DEPLOY, T.t("tower.assemble"))
	else:
		main.display(Action.Face.SUMMON, T.t("tower.summon"))


## 조합 도감: 고른 조합이 없으면 지금 몸체의 단서, 있으면 그 두 부품을 도면에 함께 매단다
func _tell_recipe() -> void:
	var worn := Profile.hero_parts(page.hero_id)
	for id: String in recipe_cards:
		var card: Button = recipe_cards[id]
		var entry: Dictionary = GameDB.part_sets.filter(func(row: Dictionary) -> bool: return row.id == id)[0]
		var known := Profile.recipe_known(id)
		card.disabled = not known
		card.set_meta("known", known)
		card.set_meta("title", T.data("set", id, "name", str(entry.name)))
		card.set_meta("worn", worn.body == entry.body and worn.weapon == entry.weapon)
		card.set_meta("missing", not (Profile.has("part", entry.body) and Profile.has("part", entry.weapon)))
		card.accessibility_name = str(card.get_meta("title")) if known else T.t("collection.unowned")
		card.queue_redraw()
	main.disabled = false
	main.deploy_mark = "plan"
	if recipe == "":
		_shown = { "art": Print.part_picture(TowerArt.art_id(str(worn.body))), "grade": str(GameDB.tower_parts[worn.body].get("rarity", "common")), "recipe": "" }
		Print.write(title, page._book._body_name.text, 38, 20)
		_describe("", Album.INK, page._book._line.text)
		_count_up(worn, worn, page._candidates("body"))
		draft.describe(Compare.bond(page, str(worn.body)), page._def_with(worn), page.stats_with(worn))
		main.display(Action.Face.DEPLOY, page._book.clue.text)
		return
	var chosen: Dictionary = page._book.rows[recipe].recipe
	var parts := worn.duplicate()
	parts.body = chosen.body
	parts.weapon = chosen.weapon
	_shown = { "art": null, "grade": "", "recipe": recipe }
	Print.write(title, str(page._book.rows[recipe].name), 38, 20)
	_describe("", Album.INK, T.data("set", recipe, "desc", chosen.desc))
	_count_up(worn, parts, page._candidates("body"))
	draft.describe({ "recipe": recipe, "losing": false,
			"text": TowerPage.part_name(chosen.body) + "  +  " + TowerPage.part_name(chosen.weapon) }, page._def_with(parts), page.stats_with(parts))
	var missing: bool = recipe_cards[recipe].get_meta("missing")
	main.disabled = parts == worn
	main.deploy_mark = "assemble"
	main.display(Action.Face.ACTIVE if parts == worn else Action.Face.SUMMON if missing else Action.Face.DEPLOY,
			T.t("tower.sheet.equipped" if parts == worn else "tower.summon" if missing else "tower.book_apply"))


func _describe(rank: String, tone: Color, words: String) -> void:
	grade.text = rank
	grade.add_theme_color_override("font_color", tone)
	var wide := grade.get_theme_font("font").get_string_size(rank, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	grade.offset_right = grade.offset_left + wide + 3.0
	note.offset_left = grade.offset_left + (wide + 12.0 if rank != "" else 0.0)
	Print.write(note, words, 20)


## 수치 넷과 달라지는 특성. 밑줄의 양 끝 = 이 부위의 부품 모두 가운데 가장 낮은 것 · 가장 높은 것
func _count_up(worn: Dictionary, parts: Dictionary, field: Array[Dictionary]) -> void:
	var now := page.stats_with(worn)
	var after := page.stats_with(parts)
	for row: Array in TowerPage.STAT_ROWS:
		var key: String = row[0]
		var digits := int(row[2])
		var cell: Dictionary = values[key]
		var value: Label = cell.value
		var delta: Label = cell.delta
		value.text = String.num(float(after[key]), digits).pad_decimals(digits)
		var change := snappedf(float(after[key]) - float(now[key]), pow(10.0, -digits))
		delta.visible = not is_zero_approx(change)
		delta.text = ("%+." + str(digits) + "f") % change
		delta.add_theme_color_override("font_color", Print.UP if change > 0.0 else Print.DOWN)
		var low := minf(float(now[key]), float(after[key]))
		var high := maxf(float(now[key]), float(after[key]))
		for other: Dictionary in field:
			low = minf(low, float(other.stats[key]))
			high = maxf(high, float(other.stats[key]))
		var room := maxf(high - low, 0.0001)
		(cell.gauge as Gauge).show_value((float(after[key]) - low) / room, (float(now[key]) - low) / room)
	Forge.wipe(changes)
	if parts != worn:
		Forge.traits(changes, after.traits, now.traits)
		Print.reprint(changes)
	elif not page._book.visible:
		var hint := Print.ink(T.t("tower.drag_hint"), 18, Color(Album.FAINT, 0.85))
		hint.clip_text = false
		changes.add_child(hint)
		hint.set_meta("paper", true)
	Print.squeeze(changes, _span.x - changes.position.x)


func _draw_picture() -> void:
	var room := Rect2(Vector2.ZERO, _picture.size)
	if _shown.is_empty():
		return
	Album.specimen(_picture, room)
	if _shown.recipe != "":
		Forge.medallion(_picture, _shown.recipe, room.get_center(), room.size.y * 0.72)
		return
	var art: Texture2D = _shown.art
	if art != null:
		var extent := art.get_size() * minf((room.size.x - 8.0) / art.get_width(), (room.size.y - 8.0) / art.get_height())
		_picture.draw_texture_rect(art, Rect2(room.get_center() - extent * 0.5 + Vector2(1.5, 2.5), extent), false, Color("4a240e4d"))
		_picture.draw_texture_rect(art, Rect2(room.get_center() - extent * 0.5, extent), false)
	Album.seal(_picture, Rect2(room.end - Vector2(33, 33), Vector2.ONE * 30.0), _shown.grade)


## 부품을 도면에 매달아 본다. 지금 끼운 것을 고르면 그대로 조립된 모습
func choose(id: String) -> void:
	var slot := str(GameDB.tower_parts[id].slot)
	var worn := Profile.hero_parts(page.hero_id)
	recipe = ""
	if slot != page._slot or page._book.visible:
		page.select_slot(slot)
	picked = id
	page._grid.choose(id)
	if worn[slot] == id:
		_hoist.rest(worn, slot)
	else:
		var slots: Array[String] = [slot]
		_hoist.hang(TowerPage._with_part(worn, slot, id), slots)
	queue()


## 매달아 둔 카드를 한 번 더 누르면 바로 조립한다 (마우스 · 패드에서 단추까지 가지 않게)
func again(id: String) -> bool:
	if picked != id or not _hoist.hanging.has(page._slot) or not Profile.has("part", id):
		return false
	page.equip(id)
	return true


## 맞물려 끼워진 순간: 초당 피해가 한 번 튀어 오른다
func fitted() -> void:
	var value: Label = values["dps"].value
	value.pivot_offset = Vector2(40.0, value.size.y * 0.6)
	if _pop != null:
		_pop.kill()
	_pop = create_tween().set_parallel()
	_pop.tween_property(value, "scale", Vector2.ONE, 0.38).from(Vector2.ONE * 1.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop.tween_property(value, "theme_override_colors/font_color", Album.INK, 0.6).from(Print.UP)


func pick_recipe(id: String) -> void:
	if page._assembly.is_busy() or not Profile.recipe_known(id):
		return
	if recipe == id and not _hoist.hanging.is_empty() and not recipe_cards[id].get_meta("missing", true):
		page.recall(id)
		return
	if not page._book.visible:
		page.show_recipes()
	page._combo_fx.stop()
	recipe = id
	picked = ""
	var worn := Profile.hero_parts(page.hero_id)
	var parts := worn.duplicate()
	var slots: Array[String] = []
	var entry: Dictionary = page._book.rows[id].recipe
	for slot: String in ["body", "weapon"]:
		if parts[slot] != entry[slot]:
			parts[slot] = entry[slot]
			slots.append(slot)
	if slots.is_empty():
		_hoist.rest(worn)
	else:
		_hoist.hang(parts, slots)
	queue()


func dismiss() -> void:
	picked = ""
	recipe = ""
	page._grid.choose("")
	if page.wide:
		_hoist.rest(Profile.hero_parts(page.hero_id), "" if page._book.visible else page._slot)
	queue()


## 끌어온 부품을 놓은 자리(탑 모형의 좌표)에서부터 조립한다
func assemble(id: String, at: Vector2) -> void:
	if picked != id:
		page.open_sheet(id)
	_hoist.from_hand(str(GameDB.tower_parts[id].slot), at)
	page.equip(id)


func _act() -> void:
	if main.disabled or page._assembly.is_busy():
		return
	if page._book.visible:
		if recipe == "":
			Sfx.play("pen_tick")
			page._book._clue_pressed()
			queue()
		elif recipe_cards[recipe].get_meta("missing"):
			_shop()
		else:
			page.recall(recipe)
	elif picked != "" and not Profile.has("part", picked):
		_shop()
	elif picked != "":
		page.equip(picked)


func _shop() -> void:
	page.close_sheet()
	page.summon_requested.emit()


func _offer_sorts() -> void:
	_away.show()
	var spot := page.get_global_transform().affine_inverse() * _sort.get_global_rect()
	_slip.offer(TowerPage.SORT_KEYS.values(), str(TowerPage.SORT_KEYS[page._sort]), spot, page.size.y)


func _fold_slip() -> void:
	_away.hide()
	_slip.hide()


## 뒤로 가기: 펼친 쪽지가 있으면 그것부터
func fold() -> bool:
	if not _away.visible:
		return false
	_fold_slip()
	return true
