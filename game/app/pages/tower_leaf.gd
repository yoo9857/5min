## 타워 책의 부품 쪽: 무엇인가(부품 · 조합) → 끼우면 얼마나 세지나 → 조립 → 다른 부품들. 용사 · 무기 도감과 같은 차례다.
## 가로 = 펼친 책의 오른쪽 장 (왼쪽 장은 도면), 세로 = 한 쪽의 아래 (위는 도면). 폭과 높이만 다르고 부품 · 차례 · 글은 같다.
## 비교 창을 따로 띄우지 않는다: 고른 부품은 도면에 매달리고 (tower_draft), 바뀌는 수치는 여기에 적힌다.
extends Control

const Album := preload("res://game/app/pages/collection_album.gd")
const Spread := preload("res://game/app/pages/collection_spread.gd")
const Slip := preload("res://game/app/pages/collection_slip.gd")
const Gauge := preload("res://game/app/pages/collection_gauge.gd")
const Forge := preload("res://game/app/pages/tower_skin.gd")
const Print := preload("res://game/app/pages/tower_print.gd")
const Recipes := preload("res://game/app/pages/tower_recipes.gd")
const Draft := preload("res://game/app/pages/tower_draft.gd")
const Hoist := preload("res://game/ui/tower_hoist.gd")
const Action := preload("res://game/ui/lobby_button.gd")
## 오른쪽 장의 폭 (화면 폭에 견준 몫 · 가장 좁게 · 가장 넓게)
const SHARE := 0.455
const LEAST := 600.0
const MOST := 800.0
const TABS := 44.0
const PIC := 92.0
const HEAD := 98.0
const STATS := 96.0
const ACTION := 62.0
const RULE := 24.0
const SHELF := 40.0
const TITLE := 38
## 세로 (한 쪽): 왼쪽 단(도면)의 몫, 두 단 사이, 윗부분의 가장 낮은 높이 · 종이 폭에 견준 가장 높은 높이, 카드가 두 줄 남짓 보이는 높이
const DRAFT_WIDE := 0.49
const GUTTER := 22.0
const TOP_LEAST := 526.0
const TOP_TALL := 1.10
const CARDS := 212.0
## 세로의 줄: 탭 · 가름줄. 오른쪽 단: 부품 그림 · 부품을 말하는 자리 · 달라지는 특성 줄 · 초당 피해 줄 · 나머지 수치 줄 · 그 줄의 증감이 쓰는 폭
const TALL_TABS := 40.0
const TALL_RULE := 20.0
const TALL_PIC := 84.0
const TALL_HEAD := 92.0
const TALL_CHANGES := 40.0
const TALL_DPS := 44.0
const TALL_ROW := 32.0
const TALL_DELTA := 58.0
const TALL_TITLE := 31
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
var scroll := ScrollContainer.new()
var title := Print.ink("", 38)
var grade := Print.ink("", 20)
var note := Print.ink("", 20)
var changes := HFlowContainer.new()
var values := {}
var actions := HBoxContainer.new()
var main := Action.new()
var recipes := GridContainer.new()
var recipe_cards := {}
var _journal := ScrollContainer.new()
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
## 부품을 말하는 단의 폭 · 달라지는 특성 줄의 가운데 높이
var _span := 0.0
var _changes_at := 0.0


func setup(owner_page: TowerPage) -> void:
	page = owner_page
	Album.BookArt.open()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_sort.get_meta("word") as Label).offset_right = -30
	_sort.draw.connect(func() -> void:
		var tip := Vector2(_sort.size.x - 24, _sort.size.y * 0.5)
		_sort.draw_colored_polygon(PackedVector2Array([tip + Vector2(-6, -4), tip + Vector2(6, -4), tip + Vector2(0, 5)]), Album.FAINT))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	page.add_child(album)
	page.add_child(draft)
	page.add_child(self)
	ShopSkin.pin(draft, 0, 0, 0, 0)
	draft.setup(page)
	_hoist = page._assembly as Hoist
	for part: Control in [manual, browse, undo, title, grade, note, changes, _picture, _stats, actions, _heading, _owned, _sort, shelf]:
		add_child(part)
	manual.pressed.connect(func() -> void: page.select_slot(page._slot))
	browse.pressed.connect(page.show_recipes)
	undo.pressed.connect(page.undo)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.draw.connect(_draw_picture)
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	changes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	changes.add_theme_constant_override("h_separation", 6)
	changes.add_theme_constant_override("v_separation", 3)
	for row: Array in TowerPage.STAT_ROWS:
		values[row[0]] = _figure(row)
	actions.add_theme_constant_override("separation", 12)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_stretch_ratio = 1.35
	main.paper = true
	main.pressed.connect(_act)
	ClickFx.sounds(main, "")
	var auto := page._auto
	auto.paper = true
	auto.side_mark = "recommend"
	auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto.accessibility_name = T.t("tower.auto")
	auto.display(Action.Face.ENHANCE, T.t("tower.auto"))
	actions.add_child(auto)
	actions.add_child(main)
	_build_grid()
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_owned.pressed.connect(func() -> void: page.show_owned(not page._owned_only))
	_sort.pressed.connect(_offer_sorts)
	ShopSkin.place(shelf, _journal, 0, 0, -8, 0)
	_dress_scroll(_journal)
	_journal.add_child(recipes)
	recipes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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


func _build_grid() -> void:
	ShopSkin.place(shelf, scroll, 0, 0, 0, 0)
	_dress_scroll(scroll)
	var grid := PartGrid.new()
	page._grid = grid
	grid.scroll = scroll
	grid.picked.connect(func(id: String) -> void:
		if not again(id):
			page.open_sheet(id))
	scroll.add_child(grid)
	scroll.get_v_scroll_bar().value_changed.connect(grid.on_scrolled)
	scroll.resized.connect(grid._layout)
	Album.keep_range(scroll, grid)


static func _dress_scroll(area: ScrollContainer) -> void:
	area.scroll_deadzone = 10
	area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Album.dress_bar(area.get_v_scroll_bar())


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
		box.draw.connect(func() -> void: Album.emblem(box, mark, Rect2(0, 1.0 if page.wide else 0.0, 24, 24)))
	var value := Print.ink("", 46 if big else 29)
	value.clip_text = false
	ShopSkin.place(box, value, 0, 22, 0, 76, Rect2(0, 0, 1, 0))
	var delta := Print.ink("", 26 if big else 19, Print.UP, HORIZONTAL_ALIGNMENT_RIGHT)
	ShopSkin.place(box, delta, 0, 32, 0, 72, Rect2(0, 0, 1, 0))
	var gauge := Gauge.new()
	ShopSkin.place(box, gauge, 0, 74, 0, 84, Rect2(0, 0, 1, 0))
	return { "box": box, "caption": caption, "value": value, "delta": delta, "gauge": gauge }


func _recipe_card(entry: Dictionary) -> Button:
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(card, "page_pick")
	card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	card.draw.connect(func() -> void: Print.recipe_card(card, entry, recipe == str(entry.id)))
	card.pressed.connect(pick_recipe.bind(str(entry.id)))
	recipes.add_child(card)
	return card


## 화면을 돌렸다: 매달아 둔 부품은 내려놓고 지금 조립으로 (자리는 바로 뒤의 fit 이 다시 잡는다)
func turn() -> void:
	picked = ""
	recipe = ""
	page._grid.choose("")
	fold()
	draft.trial.clear()
	_hoist.finish_swap()
	_hoist.rest(Profile.hero_parts(page.hero_id))


## 책을 펼 때마다: 탑이 도면의 잉크에서 물감으로 살아난다
func reveal() -> void:
	_hoist.reveal()
	_hoist.pictures.warm(page._slot)


func fit() -> void:
	if page.wide:
		var wide := clampf(page.size.x * SHARE, LEAST, MOST)
		var edge := page.size.x - Album.RIGHT - wide
		album.lay_open(edge - Album.INNER)
		_lay_open(Rect2(edge, Album.TOP, wide, page.size.y - Album.TOP - Album.BOTTOM))
		draft.fit(Rect2(46, 38, album.fold - 30 - 46, page.size.y - 38 - 56))
	else:
		_lay_single(album.lay_single(page.size))
	queue()


## 가로: 오른쪽 장 하나를 위에서 아래로
func _lay_open(area: Rect2) -> void:
	var wide := area.size.x
	_span = wide
	ShopSkin.pin(self, area.position.x, area.position.y, area.end.x, area.end.y, Rect2())
	_lay_tabs(0.0, wide, TABS)
	var y := TABS + 10.0
	ShopSkin.pin(_picture, 0, y, PIC, y + PIC, Rect2())
	var left := PIC + 14.0
	ShopSkin.pin(title, left, y - 6, wide, y + 42, Rect2())
	ShopSkin.pin(grade, left + 1, y + 40, left + 90, y + 66, Rect2())
	ShopSkin.pin(note, left + 60, y + 40, wide, y + 66, Rect2())
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	changes.position.x = left
	_changes_at = y + 83.0
	y += HEAD + 6.0
	ShopSkin.pin(_stats, 0, y, wide, y + STATS, Rect2())
	var first := wide * 0.33
	var rest := (wide - first - 28.0 + 22.0) / 3.0
	var at := 0.0
	for row: Array in TowerPage.STAT_ROWS:
		var each := first if row[0] == "dps" else rest - 22.0
		_seat_figure(row[0], Rect2(at, 0, each, STATS))
		at += each + (28.0 if row[0] == "dps" else 22.0)
	y += STATS + 2.0
	ShopSkin.pin(actions, -4, y, wide + 4, y + ACTION + 2.0, Rect2())
	y += ACTION + RULE
	album.rule(Vector3(area.position.x, area.position.y + y - RULE * 0.5 + 1.0, area.end.x))
	_lay_shelf(y, area.size)


## 세로: 위 왼쪽 = 이름과 도면, 위 오른쪽 = 탑의 이름표 → 고른 부품 → 능력치, 그 아래 단추, 남는 자리 = 부품들. 용사 · 무기 도감의 세로와 같은 구성
func _lay_single(sheet: Rect2) -> void:
	var wide := sheet.size.x
	var deck := TALL_TABS + 6.0 + SHELF + 6.0 + CARDS
	var top := clampf(sheet.size.y - deck - TALL_RULE - ACTION - 6.0, TOP_LEAST, wide * TOP_TALL)
	var x := roundf(wide * DRAFT_WIDE) + GUTTER
	_span = wide - x
	ShopSkin.pin(self, sheet.position.x, sheet.position.y, sheet.end.x, sheet.end.y, Rect2())
	var y := top - TALL_DPS - TALL_ROW * (TowerPage.STAT_ROWS.size() - 1)
	ShopSkin.pin(_stats, x, y, wide, top, Rect2())
	var at := 0.0
	for row: Array in TowerPage.STAT_ROWS:
		var high := TALL_DPS if row[0] == "dps" else TALL_ROW
		_seat_figure(row[0], Rect2(0, at, _span, high))
		at += high
	y -= TALL_CHANGES + 4.0
	changes.position.x = x
	_changes_at = y + TALL_CHANGES * 0.5
	y -= TALL_HEAD
	ShopSkin.pin(_picture, x, y, x + TALL_PIC, y + TALL_PIC, Rect2())
	var left := x + TALL_PIC + 12.0
	ShopSkin.pin(title, left, y - 6, wide, y + 32, Rect2())
	ShopSkin.pin(grade, left + 1, y + 30, wide, y + 52, Rect2())
	ShopSkin.pin(note, left + 1, y + 50, wide, y + TALL_HEAD, Rect2())
	note.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	draft.fit(Rect2(sheet.position, Vector2(wide, top)), Rect2(sheet.position + Vector2(x, Draft.HEAD), Vector2(_span, y - 8.0 - Draft.HEAD)))
	y = top + 6.0
	ShopSkin.pin(actions, -4, y, wide + 4, y + ACTION, Rect2())
	y += ACTION + TALL_RULE
	album.rule(Vector3(sheet.position.x, sheet.position.y + y - TALL_RULE * 0.5, sheet.end.x))
	_lay_tabs(y, wide, TALL_TABS)
	_lay_shelf(y + TALL_TABS + 6.0, sheet.size)


func _lay_tabs(y: float, wide: float, high: float) -> void:
	var tab := (wide - 20) / 3.2
	ShopSkin.pin(manual, 0, y, tab, y + high, Rect2())
	ShopSkin.pin(browse, tab + 6, y, tab * 2.2 + 6, y + high, Rect2())
	ShopSkin.pin(undo, wide - tab + 8, y, wide, y + high, Rect2())


## 부품들: 부위와 수 · 걸러 보기 · 정렬, 그 아래 카드
func _lay_shelf(y: float, area: Vector2) -> void:
	var wide := area.x
	ShopSkin.pin(_heading, 2, y, wide * 0.42, y + SHELF, Rect2())
	ShopSkin.pin(_sort, wide * 0.72 + 4, y, wide, y + SHELF, Rect2())
	ShopSkin.pin(_owned, wide * 0.44, y, wide * 0.72 - 4, y + SHELF, Rect2())
	y += SHELF + 8.0
	ShopSkin.pin(shelf, 0, y, wide + 8, area.y, Rect2())
	var look := Spread.roster(Vector2(wide, area.y - y), recipe_cards.size(), CARD_LOW, CARD_WIDE, Vector2(CARD_WIDE, CARD_LOW))
	recipes.columns = int(look["columns"])
	for card: Button in recipe_cards.values():
		card.custom_minimum_size = Vector2(0, float(look["height"]))


## 수치 한 칸. 가로 = 이름 아래에 큰 숫자, 세로 = 이름과 숫자가 한 줄 (용사 · 무기 도감의 표와 같게)
func _seat_figure(key: String, box: Rect2) -> void:
	var cell: Dictionary = values[key]
	var big := key == "dps"
	var start := 0.0 if big else 28.0
	var value: Label = cell.value
	var delta: Label = cell.delta
	ShopSkin.pin(cell.box, box.position.x, box.position.y, box.end.x, box.end.y, Rect2())
	if page.wide:
		ShopSkin.pin(cell.caption, start, 0, 0, 26, Rect2(0, 0, 1, 0))
		ShopSkin.pin(value, 0, 22, 0, 76, Rect2(0, 0, 1, 0))
		ShopSkin.pin(delta, 0, 32, 0, 72, Rect2(0, 0, 1, 0))
		ShopSkin.pin(cell.gauge, 0, 74, 0, 84, Rect2(0, 0, 1, 0))
	else:
		ShopSkin.pin(cell.caption, start, 0, -TALL_DELTA - (92.0 if big else 62.0), -7, Rect2(0, 0, 1, 1))
		ShopSkin.pin(value, start, 0, -TALL_DELTA, -7, Rect2(0, 0, 1, 1))
		ShopSkin.pin(delta, -TALL_DELTA - 4.0, 0, 0, -7, Rect2(1, 0, 0, 1))
		ShopSkin.pin(cell.gauge, 0, -10, 0, 0, Rect2(0, 1, 1, 0))
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if page.wide else HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_font_size_override("font_size", (46 if big else 29) if page.wide else (34 if big else 25))
	delta.add_theme_font_size_override("font_size", (26 if big else 19) if page.wide else (22 if big else 18))
	(cell.box as Control).queue_redraw()


## 여러 곳이 한꺼번에 바뀌어도 한 프레임에 한 번만 다시 적는다
func queue() -> void:
	if not _queued:
		_queued = true
		_sync.call_deferred()


func _sync() -> void:
	_queued = false
	if not page.is_visible_in_tree():
		return
	var journal := page._book.open
	draft.sync()
	Print.press(manual, not journal)
	Print.retitle(browse, T.t("tower.book", [Recipes.found(), GameDB.part_sets.size()]))
	Print.press(browse, journal)
	undo.disabled = not page.can_undo()
	Print.press(undo, false)
	Print.press(_owned, page._owned_only)
	Print.retitle(_sort, T.t(str(TowerPage.SORT_KEYS[page._sort])))
	Print.press(_sort, false)
	_owned.visible = not journal
	_sort.visible = not journal
	_journal.visible = journal
	if journal:
		Print.write(_heading, T.t("tower.book_tip"), 26, 15)
		_tell_recipe()
	else:
		Print.write(_heading, "%s   %s" % [T.t(str(TowerPage.SLOT_KEYS[page._slot])), page.tally()], 26, 15)
		_tell_part()
	_picture.queue_redraw()


func _tell_part() -> void:
	var worn := Profile.hero_parts(page.hero_id)
	var id := picked if picked != "" else str(worn[page._slot])
	var part: Dictionary = GameDB.tower_parts[id]
	var slot := str(part.slot)
	var rarity := str(part.get("rarity", "common"))
	_shown = { "art": Print.part_picture(TowerArt.art_id(id)), "grade": rarity, "recipe": "" }
	Print.write(title, TowerPage.part_name(id), TITLE if page.wide else TALL_TITLE, 20 if page.wide else 14)
	_describe(Rarity.title(rarity), (Album.TONES[rarity] as Color).darkened(0.3), TowerPage.part_desc(id))
	var mine := Profile.has("part", id)
	var on: bool = worn[slot] == id
	var parts := TowerPage._with_part(worn, slot, id)
	_count_up(worn, parts, page._candidates(slot))
	draft.describe(Recipes.bond(page, id), page._def_with(parts), page.stats_with(parts))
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
		var entry := Recipes.entry(id)
		var known := Profile.recipe_known(id)
		card.disabled = not known
		card.set_meta("known", known)
		card.set_meta("title", Recipes.title(id))
		card.set_meta("worn", worn.body == entry.body and worn.weapon == entry.weapon)
		card.set_meta("missing", not (Profile.has("part", entry.body) and Profile.has("part", entry.weapon)))
		card.accessibility_name = str(card.get_meta("title")) if known else T.t("collection.unowned")
		card.queue_redraw()
	main.disabled = false
	main.deploy_mark = "plan"
	if recipe == "":
		_shown = { "art": Print.part_picture(TowerArt.art_id(str(worn.body))), "grade": str(GameDB.tower_parts[worn.body].get("rarity", "common")), "recipe": "" }
		Print.write(title, TowerPage.part_name(str(worn.body)), TITLE if page.wide else TALL_TITLE, 20 if page.wide else 14)
		_describe("", Album.INK, page._book.line())
		_count_up(worn, worn, page._candidates("body"))
		draft.describe(Recipes.bond(page, str(worn.body)), page._def_with(worn), page.stats_with(worn))
		main.display(Action.Face.DEPLOY, page._book.next())
		return
	var chosen := Recipes.entry(recipe)
	var parts := worn.duplicate()
	parts.body = chosen.body
	parts.weapon = chosen.weapon
	_shown = { "art": null, "grade": "", "recipe": recipe }
	Print.write(title, Recipes.title(recipe), TITLE if page.wide else TALL_TITLE, 20 if page.wide else 14)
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
	if page.wide:
		var wide := grade.get_theme_font("font").get_string_size(rank, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		grade.offset_right = grade.offset_left + wide + 3.0
		note.offset_left = grade.offset_left + (wide + 12.0 if rank != "" else 0.0)
		Print.write(note, words, 20)
		return
	note.offset_top = title.offset_bottom + (18.0 if rank != "" else 2.0)
	Print.fold(note, words, 19)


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
		if not page.wide:
			value.offset_right = 0.0 if parts == worn else -TALL_DELTA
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
	elif not page._book.open:
		var hint := Print.ink(T.t("tower.drag_hint" if page.wide else "tower.tap_hint"), 18, Color(Album.FAINT, 0.85))
		hint.clip_text = false
		changes.add_child(hint)
		hint.set_meta("paper", true)
	Print.squeeze(changes, _span - (changes.position.x if page.wide else 0.0), not page.wide)
	changes.position.y = _changes_at - changes.size.y * 0.5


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
	if slot != page._slot or page._book.open:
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
	value.pivot_offset = Vector2(40.0 if page.wide else value.size.x - 40.0, value.size.y * 0.6)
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
	if not page._book.open:
		page.show_recipes()
	recipe = id
	picked = ""
	var worn := Profile.hero_parts(page.hero_id)
	var parts := worn.duplicate()
	var slots: Array[String] = []
	var entry := Recipes.entry(id)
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
	_hoist.rest(Profile.hero_parts(page.hero_id), "" if page._book.open else page._slot)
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
	if page._book.open:
		if recipe == "":
			Sfx.play("pen_tick")
			page._book.follow()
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
