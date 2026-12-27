## 캐릭터 탭. 책 한 권에 그림 · 능력치 · 행동을 고정하고 용사 목록만 스크롤한다 (배치 = character_layout).
class_name CharacterPage
extends Control

signal class_selected(class_id: String)
signal summon_requested
signal aura_requested(cls: String, weapon: String, slot: String)
signal notice_requested(text: String)

const Artwork := preload("res://game/app/pages/collection_art.gd")
const Choice := preload("res://game/app/pages/collection_choice.gd")
const Gallery := preload("res://game/app/pages/character_gallery.gd")
const Crest := preload("res://game/app/pages/collection_crest.gd")
const EnhanceFx := preload("res://game/app/pages/collection_enhance_fx.gd")
const EnhanceRite := preload("res://game/app/pages/enhance_rite.gd")
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const DEPLOY_ICON := preload("res://art/collection/trim/deploy.svg")
const ACTIVE_ICON := preload("res://art/collection/trim/active.svg")
const Detail := preload("res://game/app/pages/collection_detail.gd")
const HeroOrder := preload("res://game/app/pages/hero_order.gd")
const WidePage := preload("res://game/app/wide_page.gd")
const Layout := preload("res://game/app/pages/character_layout.gd")
const Shelf := preload("res://game/app/pages/collection_layout.gd")
const IVORY := ShopSkin.IVORY
const INK := UiTheme.PAPER_TEXT
const TOP := Rect2(0, 0, 1, 0)
const RIGHT := Rect2(1, 0, 0, 0)
const CORNER := Rect2(0, 0, 0, 0)
const STATS := Detail.STATS

var _info := Detail.new()
var _order := HeroOrder.new()
var _column := VBoxContainer.new()
var _head := Control.new()
var _gear_icon := TextureRect.new()
var _gear_name: Label
var _return := Button.new()
var _return_face := TextureRect.new()
var _return_mask: Control
var zoom := Button.new()
var _return_name: Label
var _card_names := {}
var _sort_badges := {}
var _visible_ids: Array[String] = []
var _portrait_bar := Control.new()
var _biography_sizes := {}
var _equipped := {}

## 가로 화면의 펼친 책인가 (아니면 한 쪽). 자리를 옮기는 부품은 모두 shelf 가 들고 있다
var wide := false
var shelf := Shelf.new()
var source: Dictionary = {}
var class_buttons: Dictionary = {}
var select_button: LobbyButton
var loadout: LoadoutBox
var _summon: LobbyButton
var _viewing := ""
var _selected := ""
var _detail: Control
var _detail_name: Label
var _detail_bio: Label
var _grid: GridContainer
var _scroll: ScrollContainer
var _stats_labels: Dictionary = {}
var _delta: Dictionary = {}
var _skills: GridContainer
var _skill_rows: Array[Array] = []
var _skill_icons: Array[TextureRect] = []
var _switches: Array[Button] = []
var _filters: Array[Button] = []
var _owned_only := false
var _tags: Dictionary = {}
var _level: Label
var _grade: Label
var _picture: Artwork
var _art_button: Button
var _enhance_fx: EnhanceFx
var _before: Dictionary = {}
var _pulse: Tween
var _ranks: Dictionary = {}
var _crest: Crest
var gallery := Gallery.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if source.is_empty():
		for row: Dictionary in GameDB.gacha:
			if row["pool"] == "character" and GameDB.classes.has(row["item"]):
				source[row["item"]] = GameDB.classes[row["item"]]
		source.merge(GameDB.classes)
	ShopSkin.place(self, ShopSkin.panel(Color("0b1223cc"), Color.TRANSPARENT, 0, 0), 0, 0, 0, 0)
	ShopSkin.place(self, _column, 16, 12, -16, -11)
	_detail = Control.new()
	add_child(_detail)
	_build_detail()
	_build_roster(_column)
	_build_actions()
	ShopSkin.place(self, _order, 0, 0, 0, 0)
	_order.chosen.connect(_on_order)
	add_child(gallery)
	gallery.inspected.connect(view)
	shelf.page = self
	shelf.column = _column
	shelf.detail = _detail
	shelf.info = _info
	shelf.head = _head
	shelf.buttons = [loadout.enhance_button, select_button, _summon]
	Layout.bind(self)
	resized.connect(_fit_detail)
	WidePage.follow(self, _fit_screen)
	visibility_changed.connect(_on_shown)
	if source.is_empty():
		return
	var first := Profile.selected_class()
	_selected = first if source.has(first) else ""
	_viewing = _selected if _selected != "" else str(source.keys()[0])
	if is_visible_in_tree():
		refresh_look()
	else:
		_refresh_roster()


func _on_shown() -> void:
	_order.close()
	if not is_visible_in_tree():
		_stop_enhance()
		close_art()
	elif _viewing != "":
		refresh_look()
		_show_card.call_deferred()


func _fit_screen() -> void:
	if not is_inside_tree():
		return
	var on := WidePage.suits(self)
	if on != wide:
		wide = on
		Layout.turn(self)
		gallery.renew(_visible_ids, _viewing)
	WidePage.place(self, on)
	_fit_detail()


func _fit_detail() -> void:
	Layout.fit(self)
	_order.close()
	_show_card.call_deferred()


func _fit_roster() -> void:
	Layout.fit_roster(self)
	_show_card.call_deferred()


func _show_card() -> void:
	if class_buttons.has(_viewing) and is_visible_in_tree():
		_scroll.ensure_control_visible(class_buttons[_viewing])


func viewing() -> String:
	return _viewing


func card_count() -> int:
	return _grid.get_child_count()


func _name_of(id: String) -> String:
	return T.data("class", id, "name", str((source[id] as Dictionary).get("name", id)))


func view(id: String) -> void:
	if not source.has(id):
		return
	if _owned_only and not Profile.has("character", id):
		_set_filter(false)
	var previous := _viewing
	if previous != id:
		_stop_enhance()
	_viewing = id
	Layout.tell(self, id)
	var level := Enhance.level("character", id)
	var rarity := Enhance.rarity("character", id)
	_crest.display(rarity)
	_grade.text = Rarity.title(rarity)
	_level.visible = Profile.has("character", id) and level > 0
	_level.text = T.t("enhance.level", [level])
	_show_gear(id)
	loadout.show_item("character", id)
	_present()
	if is_visible_in_tree():
		EnhanceRite.prepare(level)
		var art: Artwork = class_buttons[id].get_meta("art")
		if previous != id:
			_picture.keep()
		_picture.display(id, art.texture if art.hero == id and art._original else null)
		if previous != id:
			Layout.reveal(self)
	if previous != id:
		_mark_focus(previous)
		_mark_focus(id)
		_show_card.call_deferred()
	_update_action()


func _with_level(id: String) -> String:
	var level := Enhance.level("character", id)
	return _name_of(id) + (" " + T.t("enhance.level", [level]) if level > 0 else "")


func _present() -> void:
	var base := _selected if source.has(_selected) else _viewing
	_info.present(base, _viewing, _name_of(_viewing), source[_viewing])
	_return.visible = _viewing != base
	_return_name.text = T.t("collection.compare", [_with_level(base)])
	_info._fit(_return_name, 17)
	Layout.seat(self)
	if _return.visible and _return.get_meta("hero", "") != base:
		_return.set_meta("hero", base)
		_return_face.texture = Artwork.avatar(base)
	_return.accessibility_name = T.t("collection.active") + " " + _with_level(base)


func _show_gear(id: String) -> void:
	var weapon := Profile.worn_weapon(id)
	_portrait_bar.visible = not weapon.is_empty()
	if weapon.is_empty():
		return
	if not _equipped.has(weapon):
		_equipped[weapon] = WeaponPage.art(weapon)
	_gear_icon.texture = _equipped[weapon]
	var level := Enhance.level("weapon", weapon)
	_gear_name.text = WeaponPage.weapon_name(weapon) + (" " + T.t("enhance.level", [level]) if level > 0 else "")
	_info._fit(_gear_name, 19)


func refresh_look() -> void:
	if _viewing == "":
		return
	var actual := Profile.selected_class()
	if source.has(actual):
		_selected = actual
	_info.clear_stats()
	if _owned_only and not Profile.has("character", _viewing) and source.has(_selected):
		_viewing = _selected
	_refresh_roster()
	if is_visible_in_tree():
		view(_viewing)
		gallery.renew(_visible_ids, _viewing)


func mark_selected(id: String) -> void:
	if not source.has(id):
		return
	_selected = id
	_refresh_roster()
	if _viewing == "":
		view(id)
	else:
		_update_action()
		if is_visible_in_tree():
			_present()
			select_button.flash()
			_show_card.call_deferred()


func _build_detail() -> void:
	ShopSkin.place(_detail, shelf.holder, 0, 0, 0, 0)
	_build_art(shelf.holder)
	_enhance_fx = EnhanceFx.new()
	ShopSkin.place(shelf.holder, _enhance_fx, 0, 0, 0, 0)
	ShopSkin.place(_detail, _info, 0, 0, 0, 0)
	_build_info()


func _build_art(parent: Control) -> void:
	_art_button = Button.new()
	_art_button.set_meta("no_click_fx", true)
	_art_button.focus_mode = Control.FOCUS_NONE
	_art_button.clip_contents = true
	for state: String in ["normal", "hover", "pressed"]:
		_art_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_art_button.pressed.connect(open_art)
	ClickFx.sounds(_art_button, "")
	ShopSkin.place(parent, _art_button, 0, 0, 0, 0)
	_picture = Artwork.new()
	ShopSkin.place(_art_button, _picture, 0, 0, 0, 0)
	_art_button.accessibility_name = T.t("collection.gallery")


## 이름 줄과 능력치. 자리는 배치(character_layout)가 정한다
func _build_info() -> void:
	_crest = Crest.new()
	_info.add_child(_crest)
	_grade = ShopSkin.text("", 20, INK)
	_info.add_child(_grade)
	_level = ShopSkin.text("", 21, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_level.add_theme_constant_override("outline_size", 0)
	_info.add_child(_level)
	_detail_bio = ShopSkin.text("", 18, INK)
	_detail_bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_bio.add_theme_constant_override("line_spacing", 0)
	_detail_bio.resized.connect(_fit_copy)
	_info.add_child(_detail_bio)
	_portrait_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.add_child(_portrait_bar)
	_gear_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gear_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_gear_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(_portrait_bar, _gear_icon, 0, 3, 38, 41, CORNER)
	_gear_name = ShopSkin.text("", 19, INK)
	ShopSkin.place(_portrait_bar, _gear_name, 40, 0, 0, 0)
	_gear_name.resized.connect(_info._fit.bind(_gear_name, 19))
	_return.focus_mode = Control.FOCUS_NONE
	_return.pressed.connect(_return_to_active)
	ClickFx.sounds(_return, "page_pick")
	_info.add_child(_return)
	var mask := ShopSkin.panel(Color.WHITE, Color.TRANSPARENT, 19, 0)
	_return_mask = mask
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	ShopSkin.place(_return, mask, 7, 7, 46, 46, CORNER)
	_return_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_return_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_return_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ShopSkin.place(mask, _return_face, 0, 0, 0, 0)
	_return_name = ShopSkin.text("", 17, INK, HORIZONTAL_ALIGNMENT_CENTER)
	ShopSkin.place(_return, _return_name, 35, 0, -8, 0)
	_return_name.resized.connect(_info._fit.bind(_return_name, 17))
	_detail_name = _info._title
	_delta = _info.changes
	_stats_labels = _info.values
	_skills = _info._skills
	_switches.assign(_info._tabs)
	for row: Array in _info._rows:
		_skill_icons.append(row[0])
		_skill_rows.append(row.slice(1))


func _return_to_active() -> void:
	view(_selected)
	_show_card.call_deferred()


func _fit_copy() -> void:
	if _detail_bio == null or _detail_bio.size.x < 1 or _detail_bio.text.is_empty():
		return
	var key := str(_detail_bio.size) + _detail_bio.text
	if not _biography_sizes.has(key):
		FitText.pick(_detail_bio, [19, 18, 17, 16, 15, 14], _detail_bio.size)
		_biography_sizes[key] = _detail_bio.get_theme_font_size("font_size")
	else:
		if _detail_bio.get_theme_font_size("font_size") != _biography_sizes[key]:
			_detail_bio.add_theme_font_size_override("font_size", _biography_sizes[key])


func _highlight(second: bool) -> void:
	for i: int in _filters.size():
		(_filters[i] as Choice).highlight(i == int(second))


func show_skills(on: bool) -> void:
	_info.show_skills(on)


func _build_roster(col: VBoxContainer) -> void:
	var head := _head
	col.add_child(head)
	for key: String in ["collection.all", "collection.owned"]:
		var tab := Choice.new()
		tab.setup(key)
		tab.pressed.connect(_set_filter.bind(key == "collection.owned"))
		shelf.filters.add_child(tab)
		_filters.append(tab)
	shelf.filters.add_child(_order.button)
	_highlight(false)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 8
	col.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)
	for id: String in source:
		_grid.add_child(_card(id))
	_scroll.resized.connect(_fit_roster)


func _card(id: String) -> Button:
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(view.bind(id))
	button.accessibility_name = _name_of(id)
	button.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(button, "page_pick")
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var art := Artwork.new()
	art.thumbnail = true
	art.pasted = true
	art.prepare(id)
	ShopSkin.place(button, art, Shelf.Album.PAD, Shelf.Album.PAD, -Shelf.Album.PAD, -Shelf.Album.CAPTION)
	button.set_meta("art", art)
	var caption := ShopSkin.text(_name_of(id), 21, INK, HORIZONTAL_ALIGNMENT_CENTER)
	caption.add_theme_constant_override("outline_size", 0)
	ShopSkin.fit(caption, 21, 13)
	ShopSkin.place(button, caption, -3, -29, 3, -1, Rect2(0, 1, 1, 0))
	_card_names[id] = caption
	var score := ShopSkin.text("", 16, ShopSkin.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	score.add_theme_stylebox_override("normal", UiTheme.box(Color("121929ed"), ShopSkin.GOLD, 1, 0, 6))
	ShopSkin.place(button, score, -57, -57, -6, -34, Rect2(1, 1, 0, 0))
	score.hide()
	_sort_badges[id] = score
	var tag := ShopSkin.text("", 17, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	tag.add_theme_constant_override("outline_size", 1)
	tag.clip_text = false
	button.add_child(tag)
	_tags[id] = tag
	var rank := ShopSkin.text("", 15, ShopSkin.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	rank.clip_text = false
	rank.add_theme_constant_override("outline_size", 1)
	rank.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ShopSkin.place(button, rank, -54, 11, -13, 32, RIGHT)
	_ranks[id] = rank
	Layout.stamp(self, button, id)
	class_buttons[id] = button
	return button


func _set_filter(owned: bool) -> void:
	_owned_only = owned
	_highlight(owned)
	_refresh_roster()
	if owned and not Profile.has("character", _viewing) and _selected != "":
		view(_selected)
	_show_card.call_deferred()


func _on_order(_key: String) -> void:
	_sort_cards()
	_show_card.call_deferred()


func _sort_cards() -> void:
	_visible_ids.clear()
	var ids := _order.ordered(class_buttons, _selected, _info._stats_for)
	for i: int in ids.size():
		var id: String = ids[i]
		var card: Button = class_buttons[id]
		if card.get_index() != i:
			_grid.move_child(card, i)
		if card.visible:
			_visible_ids.append(id)
		var badge: Label = _sort_badges[id]
		badge.visible = _order.key in ["weapon.by_attack", "collection.by_hp"]
		if badge.visible:
			var damage := _order.key == "weapon.by_attack"
			var stat := "damage" if damage else "max_hp"
			badge.text = String.num(_info._stats_for(id)[stat], 1 if damage else 0)


func _refresh_roster() -> void:
	var count := 0
	for id: String in class_buttons:
		if Profile.has("character", id):
			count += 1
		_mark_card(id)
	shelf.tally = T.t("story.progress", [count, source.size()])
	_sort_cards()


func _mark_card(id: String) -> void:
	if not class_buttons.has(id):
		return
	var owned := Profile.has("character", id)
	var card: Button = class_buttons[id]
	card.visible = (owned or not _owned_only) and shelf.only_grade in ["", Enhance.rarity("character", id)]
	var art: Artwork = card.get_meta("art")
	if is_visible_in_tree() and card.visible:
		art.display(id)
	_mark_focus(id)
	var tag: Label = _tags[id]
	var level := Enhance.level("character", id)
	tag.visible = id == _selected
	tag.text = " " + T.t("collection.field") + " "
	var rank: Label = _ranks[id]
	rank.visible = owned and level > 0
	rank.text = T.t("enhance.level", [level])


func _mark_focus(id: String) -> void:
	if not class_buttons.has(id):
		return
	var owned := Profile.has("character", id)
	var art: Artwork = class_buttons[id].get_meta("art")
	art.mark(id == _viewing, not owned)
	Layout.caption(self, id, owned)


func _build_actions() -> void:
	_detail.add_child(shelf.controls)
	loadout = LoadoutBox.new()
	loadout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loadout.enhance_started.connect(_remember_stats)
	loadout.enhanced.connect(_on_enhanced)
	loadout.materials_short.connect(_on_shortage)
	loadout.notice_requested.connect(func(text: String) -> void: notice_requested.emit(text))
	shelf.controls.add_child(loadout)
	select_button = _action()
	ClickFx.sounds(select_button, "seal_stamp")
	select_button.pressed.connect(func() -> void: class_selected.emit(_viewing))
	shelf.controls.add_child(select_button)
	_summon = _action()
	_summon.display(LobbyButton.Face.SUMMON, T.t("collection.summon"), preload("res://art/collection/trim/skills.svg"))
	_summon.pressed.connect(func() -> void: summon_requested.emit())
	shelf.controls.add_child(_summon)


## 서버 상태가 도착하면 먼저 화면이 새로 그려지므로, 요청 직전에 장비를 포함한 수치를 보존한다.
func _remember_stats(item: String) -> void:
	_stop_enhance()
	_before = HeroLoadout.stats(item, Profile.worn_weapon(item))


func _stop_enhance() -> void:
	_enhance_fx.stop()
	if _pulse != null:
		_pulse.kill()
		_pulse = null
		_level.scale = Vector2.ONE
		for label: Label in _stats_labels.values():
			label.add_theme_color_override("font_color", INK)


func _on_enhanced(_pool: String, item: String, level: int) -> void:
	_info.clear_stats()
	_mark_card(item)
	_sort_cards()
	_show_card.call_deferred()
	if not is_visible_in_tree():
		return
	if item == _viewing or item == _selected:
		view(_viewing)
	if item != _viewing or art_open():
		return
	var now := HeroLoadout.stats(item, Profile.worn_weapon(item))
	var skill_name := ""
	for skill: Dictionary in HeroSkills.of(source[item], level):
		if int(skill["unlock"]) == level:
			skill_name = HeroSkills.skill_name(str(skill["id"]))
			break
	EnhanceRite.train(self, item, loadout.enhance_button.get_global_rect().get_center(), level, Enhance.spent_for(level)).finished.connect(_tell_gains.bind(level, now, skill_name))


## 의식이 끝났다: 오른 능력치가 초록으로 떠올랐다 가라앉는다
func _tell_gains(level: int, now: Dictionary, skill_name: String) -> void:
	_pulse = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_level.pivot_offset = Vector2(_level.size.x * 0.75, _level.size.y * 0.5)
	_pulse.tween_property(_level, "scale", Vector2.ONE, 0.38).from(Vector2.ONE * 1.25)
	var gains := {}
	for entry: Array in STATS:
		var key: String = entry[0]
		var digits: int = entry[2]
		var diff := String.num(float(now[key]), digits).to_float() - String.num(float(_before[key]), digits).to_float()
		gains[key] = ("+" if diff > 0.0 else "") + String.num(diff, digits)
		if not is_zero_approx(diff):
			var label: Label = _stats_labels[key]
			label.add_theme_color_override("font_color", Color("00684d"))
			_pulse.tween_property(label, "theme_override_colors/font_color", INK, 0.42).set_delay(1.1)
	_enhance_fx.success(level, gains["max_hp"], gains["damage"], skill_name)


func _on_shortage(item: String, reason: String) -> void:
	if item != _viewing or not is_visible_in_tree() or art_open():
		return
	if reason == Enhance.ERR_CLAWS:
		_enhance_fx.shortage(Enhance.claws_text("character", item))
		return
	var coins := Enhance.cost("character", item) - Profile.currency("coins")
	var copies := Enhance.dupes_needed("character", item) - Enhance.dupes_have("character", item)
	if reason == Enhance.ERR_COINS:
		_enhance_fx.shortage(T.t("collection.more_coins", [coins]) if coins > 0 else T.t("enhance.short_coins"))
	else:
		_enhance_fx.shortage(T.t("collection.more_copies", [copies]) if copies > 0 else T.t("enhance.short_dupes"))


func _action() -> LobbyButton:
	var button := LobbyButton.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func _update_action() -> void:
	var already := _viewing == _selected
	var mine := Profile.has("character", _viewing)
	select_button.disabled = already or not mine
	select_button.visible = mine
	select_button.display(LobbyButton.Face.ACTIVE if already else LobbyButton.Face.DEPLOY,
			T.t("collection.active" if already else "collection.choose"), ACTIVE_ICON if already else DEPLOY_ICON)
	_summon.visible = not mine


func open_art() -> void:
	if _viewing.is_empty():
		return
	_stop_enhance()
	Sfx.play("page_turn")
	gallery.open(_viewing, _visible_ids)


func close_art() -> void:
	gallery.shut()


## 뒤로 가기: 원화 → 정렬 목록 → 펼친 도감 순으로 하나씩 덮는다. 덮을 것이 없으면 거짓
func go_back() -> bool:
	if art_open():
		close_art()
	elif _order.visible:
		_order.close()
	else:
		return shelf.shut_roster()
	return true


func art_open() -> bool:
	return gallery.visible
