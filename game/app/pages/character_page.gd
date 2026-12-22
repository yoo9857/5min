## 캐릭터 탭. 위쪽 도감과 아래쪽 행동은 고정하고 가운데 용사 목록만 스크롤한다.
class_name CharacterPage
extends Control

signal class_selected(class_id: String)
signal summon_requested
signal notice_requested(text: String)

const Artwork := preload("res://game/app/pages/collection_art.gd")
const Choice := preload("res://game/app/pages/collection_choice.gd")
const Crest := preload("res://game/app/pages/collection_crest.gd")
const EnhanceFx := preload("res://game/app/pages/collection_enhance_fx.gd")
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const DEPLOY_ICON := preload("res://art/collection/trim/deploy.svg")
const ACTIVE_ICON := preload("res://art/collection/trim/active.svg")
const Detail := preload("res://game/app/pages/collection_detail.gd")
const HeroOrder := preload("res://game/app/pages/hero_order.gd")
const GRID_COLUMNS := 4
const GOLD := ShopSkin.GOLD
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
var _return_name: Label
var _card_names := {}
var _sort_badges := {}
var _visible_ids: Array[String] = []
var _inspect := LobbyButton.new()
var _portrait_bar := Control.new()
var _biography_sizes := {}
var _equipped := {}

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
var _list_title: Label
var _grid: GridContainer
var _scroll: ScrollContainer
var _stats_labels: Dictionary = {}
var _delta: Dictionary = {}
var _skills: VBoxContainer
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
var _progress: ProgressBar
var _swap: Tween
var _gallery: CanvasLayer
var _poster: TextureRect
var _caption: Label
var _gallery_bar: Control
var _down := Vector2.ZERO
var _gallery_id := ""
var _gallery_fade: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if source.is_empty():
		for row: Dictionary in GameDB.gacha:
			if row["pool"] == "character" and GameDB.classes.has(row["item"]):
				source[row["item"]] = GameDB.classes[row["item"]]
		source.merge(GameDB.classes)
	ShopSkin.place(self, ShopSkin.panel(Color("0b1223cc"), Color.TRANSPARENT, 0, 0), 0, 0, 0, 0)
	var col := _column
	ShopSkin.place(self, col, 16, 12, -16, -11)
	_detail = Control.new()
	col.add_child(_detail)
	_build_detail()
	_build_roster(col)
	_build_actions(col)
	ShopSkin.place(self, _order, 0, 0, 0, 0)
	_order.chosen.connect(_on_order)
	_build_gallery()
	resized.connect(_fit_detail)
	_fit_detail()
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


func _fit_detail() -> void:
	var compact := size.y < 800
	_column.offset_top = 8 if compact else 12
	_column.offset_bottom = -6 if compact else -11
	_column.add_theme_constant_override("separation", 6 if compact else 8)
	_head.custom_minimum_size.y = 56 if compact else 62
	_detail.custom_minimum_size.y = clampf(size.y - 366, 352, 383) if compact else clampf(roundf(size.y * 0.45), 386, 515)
	for action: Button in [loadout.enhance_button, select_button, _summon]:
		action.custom_minimum_size.y = 74 if compact else 90
	_info.compact_layout(compact)
	_order.close()
	_show_card.call_deferred()


func _fit_roster() -> void:
	var rows := clampi(floori((_scroll.size.y + 8) / 102.0), 2, 4)
	var height := clampf(floorf((_scroll.size.y + 8) / rows) - 8, 88, 154)
	_grid.columns = ScreenMode.grid_columns(_scroll, height, GRID_COLUMNS, 2.0, 8)
	var need := ceili(float(class_buttons.size()) / _grid.columns)
	if need < rows:
		height = minf(floorf((_scroll.size.y + 8) / need) - 8, height * 1.6)
		_grid.columns = ScreenMode.grid_columns(_scroll, height, GRID_COLUMNS, 2.0, 8)
	for card: Button in class_buttons.values():
		card.custom_minimum_size.y = height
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
	var hero := T.data("class", id, "hero", "")
	var bio := T.data("class", id, "bio", "")
	if TranslationServer.get_locale().begins_with("ko"):
		bio = bio.replace(". ", ".\n")
	_detail_bio.text = hero + (" · " if hero != "" and bio != "" else "") + bio
	_detail_bio.visible = _detail_bio.text != ""
	_fit_copy()
	var level := Enhance.level("character", id)
	var rarity := Enhance.rarity("character", id)
	_crest.display(rarity)
	_grade.text = TowerPage.rarity_name(rarity)
	_info._fit(_grade, 19)
	_level.visible = Profile.has("character", id) and level > 0
	_level.text = T.t("enhance.level", [level])
	_detail_name.offset_right = -55 if _level.visible else 0
	_show_gear(id)
	loadout.show_item("character", id)
	_present()
	if is_visible_in_tree():
		var art: Artwork = class_buttons[id].get_meta("art")
		_picture.display(id, art.texture if art.hero == id and art._original else null)
		if previous != id:
			_reveal()
	if previous != id:
		_mark_focus(previous)
		_mark_focus(id)
		_show_card.call_deferred()
	_update_action()


func _reveal() -> void:
	if _swap != null:
		_swap.kill()
	_swap = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_parallel()
	_picture.pivot_offset = _picture.size * Vector2(0.5, 0.28)
	_swap.tween_property(_picture, "modulate:a", 1.0, 0.16).from(0.7)
	_swap.tween_property(_picture, "scale", Vector2.ONE, 0.22).from(Vector2.ONE * 1.045)


func _with_level(id: String) -> String:
	var level := Enhance.level("character", id)
	return _name_of(id) + (" " + T.t("enhance.level", [level]) if level > 0 else "")


func _present() -> void:
	var base := _selected if source.has(_selected) else _viewing
	_info.present(base, _viewing, _name_of(_viewing), _with_level(base), source[_viewing])
	_return.visible = _viewing != base
	_return_name.text = _with_level(base)
	_info._fit(_return_name, 17)
	if _return.visible and _return.get_meta("hero", "") != base:
		_return.set_meta("hero", base)
		_return_face.texture = Artwork.avatar(base)
	_return.accessibility_name = T.t("collection.active") + " " + _return_name.text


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
		if art_open():
			_display_art(_gallery_id if _gallery_id in _visible_ids else _viewing)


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
	var paper := Panel.new()
	paper.add_theme_stylebox_override("panel", UiTheme.skin_or("panel", UiTheme.box(Color("ffe19c"), GOLD, 3)))
	ShopSkin.place(_detail, paper, 0, 0, 0, 0)
	var holder := Control.new()
	holder.clip_contents = true
	ShopSkin.place(_detail, holder, 12, 12, 12, -12, Rect2(0, 0, 0.47, 1))
	_build_art(holder)
	Artwork.blend_into_paper(_detail, holder, 30)
	_enhance_fx = EnhanceFx.new()
	_enhance_fx.bottom_inset = 131
	ShopSkin.place(holder, _enhance_fx, 0, 0, 0, 0)
	ShopSkin.place(_detail, _info, 17, 21, -31, -19, Rect2(0.47, 0, 0.53, 1))
	_build_info()
	var frame := NinePatchRect.new()
	frame.texture = StoryArt.tex("frame_map")
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var corner := int(StoryArt.meta("frame_map").get("corner", 198))
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_patch_margin(side, corner)
	frame.scale = Vector2.ONE * 0.25
	ShopSkin.place(_detail, frame, 0, 0, 0, 0, Rect2(0, 0, 4, 4))


func _build_art(holder: Control) -> void:
	_art_button = Button.new()
	_art_button.set_meta("no_click_fx", true)
	_art_button.focus_mode = Control.FOCUS_NONE
	_art_button.clip_contents = true
	for state: String in ["normal", "hover", "pressed"]:
		_art_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_art_button.pressed.connect(open_art)
	ShopSkin.place(holder, _art_button, 0, 0, 0, 0)
	_picture = Artwork.new()
	ShopSkin.place(_art_button, _picture, 0, 0, 0, 0)
	_crest = Crest.new()
	_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(_art_button, _crest, 17, 0, 101, 94, Rect2())
	_grade = ShopSkin.text("", 20, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_grade.add_theme_constant_override("outline_size", 4)
	ShopSkin.place(_crest, _grade, 6, 44, -6, 72, TOP)
	_art_button.accessibility_name = T.t("collection.gallery")
	var shade := TextureRect.new()
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
	gradient.gradient.colors = PackedColorArray([Color("060b1b00"), Color("060b1bcd"), Color("080f21fa")])
	gradient.fill_to = Vector2.DOWN
	shade.texture = gradient
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(_art_button, shade, 0, -162, 0, 0, Rect2(0, 1, 1, 0))
	_detail_bio = ShopSkin.text("", 18, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_detail_bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_bio.add_theme_constant_override("line_spacing", 0)
	_detail_bio.resized.connect(_fit_copy)
	ShopSkin.place(_art_button, _detail_bio, 12, -113, -22, -53, Rect2(0, 1, 1, 0))
	ShopSkin.place(_art_button, ShopSkin.panel(Color("e8c07a82"), Color.TRANSPARENT, 0, 0), 20, -53, -31, -52, Rect2(0, 1, 1, 0))
	_portrait_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(_art_button, _portrait_bar, 14, -51, -116, -7, Rect2(0, 1, 1, 0))
	_gear_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gear_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_gear_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(_portrait_bar, _gear_icon, 0, 3, 38, 41, CORNER)
	_gear_name = ShopSkin.text("", 19, GOLD)
	ShopSkin.place(_portrait_bar, _gear_name, 40, 0, 0, 0)
	_gear_name.resized.connect(_info._fit.bind(_gear_name, 19))
	var expand := ShopSkin.text(T.t("collection.gallery"), 17, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	expand.add_theme_stylebox_override("normal", UiTheme.box(Color("182342ed"), Color("dcbc82d9"), 1, 0, 15))
	ShopSkin.place(_art_button, expand, -111, -47, -24, -12, Rect2(1, 1, 0, 0))
	ShopSkin.fit(expand, 17, 14)
	_return.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		_return.add_theme_stylebox_override(state, UiTheme.box(Color("10162bef") if state == "normal" else Color("26375a"), GOLD, 1, 0, 22))
	_return.pressed.connect(_return_to_active)
	ShopSkin.place(holder, _return, -201, 9, -27, 62, RIGHT)
	var mask := ShopSkin.panel(Color.WHITE, Color.TRANSPARENT, 19, 0)
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	ShopSkin.place(_return, mask, 7, 7, 46, 46, CORNER)
	_return_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_return_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_return_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ShopSkin.place(mask, _return_face, 0, 0, 0, 0)
	var active := ShopSkin.text(T.t("collection.active"), 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	ShopSkin.place(_return, active, 46, 4, -10, 25, TOP)
	_return_name = ShopSkin.text("", 17, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	ShopSkin.place(_return, _return_name, 46, 23, -10, 47, TOP)
	_return_name.resized.connect(_info._fit.bind(_return_name, 17))


func _return_to_active() -> void:
	view(_selected)
	_show_card.call_deferred()


func _build_info() -> void:
	_detail_name = _info._title
	_level = ShopSkin.text("", 26, UiTheme.PAPER_ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	_level.add_theme_constant_override("outline_size", 0)
	ShopSkin.place(_info, _level, -54, 0, -2, 36, RIGHT)
	_delta = _info.changes
	_stats_labels = _info.values
	_skills = _info._skills
	_switches.assign(_info._tabs)
	for row: Array in _info._rows:
		_skill_icons.append(row[0])
		_skill_rows.append(row.slice(1))


func _fit_copy() -> void:
	if _detail_bio == null or _detail_bio.size.x < 1 or _detail_bio.text.is_empty():
		return
	var key := str(_detail_bio.size) + _detail_bio.text
	if not _biography_sizes.has(key):
		BattlePage.fit_font(_detail_bio, [19, 18, 17, 16, 15, 14], _detail_bio.size)
		_biography_sizes[key] = _detail_bio.get_theme_font_size("font_size")
	else:
		if _detail_bio.get_theme_font_size("font_size") != _biography_sizes[key]:
			_detail_bio.add_theme_font_size_override("font_size", _biography_sizes[key])


func _highlight(group: Array[Button], second: bool, animate: bool) -> void:
	for i: int in group.size():
		(group[i] as Choice).highlight(i == int(second), animate)


func show_skills(on: bool) -> void:
	_info.show_skills(on)


func _build_roster(col: VBoxContainer) -> void:
	var head := _head
	col.add_child(head)
	var ribbon := TextureRect.new()
	ribbon.texture = preload("res://art/ui/kit_battle/ribbon.png")
	ribbon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(head, ribbon, 0, 1, 307, 0, Rect2(0, 0, 0, 1))
	var book := TextureRect.new()
	book.texture = preload("res://art/collection/trim/codex.svg")
	book.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(head, book, 0, -6, 74, 66, CORNER)
	var title := ShopSkin.text(T.t("collection.roster"), 25, Color("fff2c7"), HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", Color("611524"))
	ShopSkin.fit(title, 25, 19)
	ShopSkin.place(head, title, 73, 0, 187, -2, Rect2(0, 0, 0, 1))
	_list_title = ShopSkin.text("", 20, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	ShopSkin.place(head, _list_title, 188, 5, 270, 37, CORNER)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.add_theme_stylebox_override("background", UiTheme.box(Color("321423"), Color("6d211c"), 1, 0, 4))
	_progress.add_theme_stylebox_override("fill", UiTheme.box(Color("ffc64f"), Color("ffe8a0"), 1, 0, 4))
	ShopSkin.place(head, _progress, 190, 37, 268, 44, CORNER)
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 5)
	ShopSkin.place(head, filters, 314, 2, 0, -1)
	for key: String in ["collection.all", "collection.owned"]:
		var tab := Choice.new()
		tab.setup(key)
		tab.pressed.connect(_set_filter.bind(key == "collection.owned"))
		filters.add_child(tab)
		_filters.append(tab)
	filters.add_child(_order.button)
	_highlight(_filters, false, false)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 8
	col.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = GRID_COLUMNS
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)
	for id: String in source:
		_grid.add_child(_card(id))
	_scroll.resized.connect(_fit_roster)
	_fit_roster()


func _card(id: String) -> Button:
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(view.bind(id))
	button.accessibility_name = _name_of(id)
	button.set_meta(ClickFx.KEEP_SCALE, true)
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var art := Artwork.new()
	art.thumbnail = true
	art.prepare(id)
	ShopSkin.place(button, art, 0, 0, 0, 0)
	button.set_meta("art", art)
	var caption := ShopSkin.text(_name_of(id), 21, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	caption.add_theme_constant_override("outline_size", 5)
	caption.add_theme_color_override("font_outline_color", Color("080f20"))
	ShopSkin.fit(caption, 21)
	ShopSkin.place(button, caption, 6, -34, -6, -5, Rect2(0, 1, 1, 0))
	_card_names[id] = caption
	var score := ShopSkin.text("", 16, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	score.add_theme_stylebox_override("normal", UiTheme.box(Color("121929ed"), GOLD, 1, 0, 6))
	ShopSkin.place(button, score, -57, -57, -6, -34, Rect2(1, 1, 0, 0))
	score.hide()
	_sort_badges[id] = score
	var tag := ShopSkin.text("", 17, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	tag.add_theme_constant_override("outline_size", 1)
	tag.clip_text = false
	tag.add_theme_stylebox_override("normal", UiTheme.box(Color("a12831"), GOLD, 1, 3, 5))
	tag.position = Vector2(7, 7)
	button.add_child(tag)
	_tags[id] = tag
	var rank := ShopSkin.text("", 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	rank.clip_text = false
	rank.add_theme_constant_override("outline_size", 1)
	rank.add_theme_stylebox_override("normal", UiTheme.box(Color("142141"), Color("dda54d"), 1, 3, 5))
	rank.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ShopSkin.place(button, rank, -45, 7, -7, 31, RIGHT)
	_ranks[id] = rank
	class_buttons[id] = button
	return button


func _set_filter(owned: bool) -> void:
	_owned_only = owned
	_highlight(_filters, owned, true)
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
	_list_title.text = T.t("story.progress", [count, source.size()])
	_progress.max_value = source.size()
	_progress.value = count
	_sort_cards()


func _mark_card(id: String) -> void:
	if not class_buttons.has(id):
		return
	var owned := Profile.has("character", id)
	var card: Button = class_buttons[id]
	card.visible = owned or not _owned_only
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
	var caption: Label = _card_names[id]
	caption.add_theme_color_override("font_color", Color("432109") if id == _viewing else IVORY if owned else Color("cbd4e9"))
	caption.add_theme_constant_override("outline_size", 0 if id == _viewing else 4)


func _build_actions(col: VBoxContainer) -> void:
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	col.add_child(controls)
	loadout = LoadoutBox.new()
	loadout.collection_mode = true
	loadout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loadout.enhance_started.connect(_remember_stats)
	loadout.enhanced.connect(_on_enhanced)
	loadout.materials_short.connect(_on_shortage)
	loadout.notice_requested.connect(func(text: String) -> void: notice_requested.emit(text))
	controls.add_child(loadout)
	select_button = _action()
	select_button.pressed.connect(func() -> void: class_selected.emit(_viewing))
	controls.add_child(select_button)
	_summon = _action()
	_summon.display(LobbyButton.Face.SUMMON, T.t("collection.summon"), preload("res://art/collection/trim/skills.svg"))
	_summon.pressed.connect(func() -> void: summon_requested.emit())
	controls.add_child(_summon)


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
	var coins := Enhance.cost("character", item) - Profile.currency("coins")
	var copies := Enhance.dupes_needed("character", item) - Enhance.dupes_have("character", item)
	if reason == Enhance.ERR_COINS:
		_enhance_fx.shortage(T.t("collection.more_coins", [coins]) if coins > 0 else T.t("enhance.short_coins"))
	else:
		_enhance_fx.shortage(T.t("collection.more_copies", [copies]) if copies > 0 else T.t("enhance.short_dupes"))


func _action() -> LobbyButton:
	var button := LobbyButton.new()
	button.custom_minimum_size.y = 90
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


## 확대 중에는 로비 입력을 가린다. 좌우 탐색은 출전 선택이나 현재 상세를 바꾸지 않는다.
func _build_gallery() -> void:
	_gallery = CanvasLayer.new()
	_gallery.layer = 30
	_gallery.visible = false
	add_child(_gallery)
	var theater := ColorRect.new()
	theater.color = Color("060a14")
	theater.theme = UiTheme.get_theme()
	theater.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theater.gui_input.connect(_gallery_input)
	_gallery.add_child(theater)
	_poster = TextureRect.new()
	_poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_poster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(theater, _poster, 0, 0, 0, 0)
	_gallery_bar = Control.new()
	_gallery_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(theater, _gallery_bar, 0, 0, 0, 0)
	var safe := SafeArea.margins(get_viewport())
	var head := ShopSkin.panel(Color("0b1427cc"), Color("796045"), 12)
	ShopSkin.place(_gallery_bar, head, 18, 15 + float(safe["top"]), -18, 83 + float(safe["top"]), Rect2(0, 0, 1, 0))
	_caption = ShopSkin.text("", 25, IVORY)
	ShopSkin.place(head, _caption, 20, 0, -158, 0)
	var close := UiTheme.button(T.t("settings.close"), 52)
	ShopSkin.action(close, 21, true)
	close.pressed.connect(close_art)
	ShopSkin.place(head, close, -144, 6, -9, -9, Rect2(1, 0, 0, 1))
	var bottom := -18.0 - float(safe["bottom"])
	_inspect.display(LobbyButton.Face.DEPLOY, T.t("collection.inspect"))
	_inspect.pressed.connect(_inspect_hero)
	ShopSkin.place(_gallery_bar, _inspect, -143, bottom - 73, 143, bottom, Rect2(0.5, 1, 0, 0))
	for right: bool in [false, true]:
		var button := UiTheme.button(T.t("collection.next" if right else "collection.prev"), 60)
		ShopSkin.action(button, 21, true)
		button.pressed.connect(_cycle.bind(1 if right else -1))
		ShopSkin.place(_gallery_bar, button, -159 if right else 22, bottom - 60, -22 if right else 159, bottom, Rect2(1.0 if right else 0.0, 1, 0, 0))


func _inspect_hero() -> void:
	var id := _gallery_id
	close_art()
	view(id)


func open_art() -> void:
	if _viewing.is_empty():
		return
	_stop_enhance()
	_gallery.visible = true
	_gallery_bar.visible = true
	_display_art(_viewing)


func close_art() -> void:
	if _gallery != null:
		_gallery.visible = false
		_poster.texture = null
		_gallery_id = ""


func art_open() -> bool:
	return _gallery != null and _gallery.visible


func _display_art(id: String) -> void:
	_gallery_id = id
	var tex := Artwork.full(id)
	_poster.texture = tex if tex != null else HeroLook.portrait(id)
	var title := T.data("class", id, "hero", "")
	_caption.text = "%02d / %02d    %s  ·  %s" % [_visible_ids.find(id) + 1, _visible_ids.size(), title, _name_of(id)]
	_info._fit(_caption, 25)
	if _gallery_fade != null:
		_gallery_fade.kill()
	_gallery_fade = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_gallery_fade.tween_property(_poster, "modulate:a", 1.0, 0.22).from(0.34)


func _cycle(step: int) -> void:
	if not _visible_ids.is_empty():
		_display_art(_visible_ids[posmod(_visible_ids.find(_gallery_id) + step, _visible_ids.size())])


func _gallery_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = event.position
		else:
			var diff: Vector2 = event.position - _down
			if absf(diff.x) > maxf(48.0, absf(diff.y)):
				_cycle(-1 if diff.x > 0 else 1)
			elif diff.length() < 20.0:
				_gallery_bar.visible = not _gallery_bar.visible


func _unhandled_key_input(event: InputEvent) -> void:
	if not _gallery.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_art()
	elif event.is_action_pressed("ui_left"):
		_cycle(-1)
	elif event.is_action_pressed("ui_right"):
		_cycle(1)
	else:
		return
	get_viewport().set_input_as_handled()
