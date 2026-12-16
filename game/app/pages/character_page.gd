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
const Glyph := preload("res://game/app/pages/collection_glyph.gd")
const SkillText := preload("res://game/app/pages/collection_skill.gd")
const GRID_COLUMNS := 4
const GOLD := ShopSkin.GOLD
const IVORY := ShopSkin.IVORY
const INK := UiTheme.PAPER_TEXT
const BROWN := UiTheme.PAPER_DIM
const TOP := Rect2(0, 0, 1, 0)
const RIGHT := Rect2(1, 0, 0, 0)
const CORNER := Rect2(0, 0, 0, 0)
## 스킬 줄: 왼쪽 아이콘 크기 · 글자가 시작하는 x (줄 높이 74)
const SKILL_ICON := 60.0
const SKILL_TEXT_X := 70.0
const STATS := [
	["max_hp", "collection.health", 0], ["damage", "tower.stat.damage", 1],
	["move_speed", "collection.speed", 1], ["attack_range", "tower.stat.range", 1],
	["attack_interval", "collection.interval", 2], ["projectile_count", "collection.shots", 0],
]

var source: Dictionary = {}
var class_buttons: Dictionary = {}
var select_button: LobbyButton
var loadout: LoadoutBox
var _summon: LobbyButton
var _viewing := ""
var _selected := ""
var _reference: Dictionary = {}
var _detail: Control
var _detail_name: Label
var _detail_bio: Label
var _list_title: Label
var _grid: GridContainer
var _scroll: ScrollContainer
var _stats: VBoxContainer
var _stats_labels: Dictionary = {}
var _delta: Dictionary = {}
var _compare: Label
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
var _tabs_fade: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if source.is_empty():
		for row: Dictionary in GameDB.gacha:
			if row["pool"] == "character" and GameDB.classes.has(row["item"]):
				source[row["item"]] = GameDB.classes[row["item"]]
		source.merge(GameDB.classes)
	ShopSkin.place(self, ShopSkin.panel(Color("0b1223cc"), Color.TRANSPARENT, 0, 0), 0, 0, 0, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	ShopSkin.place(self, col, 16, 12, -16, -12)
	_detail = Control.new()
	col.add_child(_detail)
	_build_detail()
	_build_roster(col)
	_build_actions(col)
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
	if not is_visible_in_tree():
		_stop_enhance()
		close_art()
	elif _viewing != "":
		refresh_look()
		_show_card.call_deferred()


func _fit_detail() -> void:
	_detail.custom_minimum_size.y = clampf(roundf(0.46 * size.y), 450, 535)


func _fit_roster() -> void:
	var rows := 3 if _scroll.size.y >= 284 else 2
	var height := clampf(floorf((_scroll.size.y + 10.0) / rows) - 10.0, 84, 225)
	for card: Button in class_buttons.values():
		card.custom_minimum_size.y = height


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
	_detail_name.text = _name_of(id)
	if TranslationServer.get_locale().begins_with("ko"):
		bio = bio.replace(". ", ".\n")
	_detail_bio.text = hero + (" · " if hero != "" and bio != "" else "") + bio
	_detail_bio.visible = _detail_bio.text != ""
	_fit_copy()
	var level := Enhance.level("character", id)
	var rarity := Enhance.rarity("character", id)
	_crest.display(rarity)
	_grade.text = TowerPage.rarity_name(rarity)
	_fit_line(_grade, 20, 70)
	_level.visible = Profile.has("character", id) and level > 0
	_level.text = T.t("enhance.level", [level])
	loadout.show_item("character", id)
	if _skills.visible:
		_fill_skills()
	else:
		_fill_stats()
	if is_visible_in_tree():
		_picture.display(id)
		if previous != id:
			_reveal()
	if previous != id:
		_mark_card(previous)
		_mark_card(id)
		_show_card.call_deferred()
	_update_action()


func _reveal() -> void:
	if _swap != null:
		_swap.kill()
	_swap = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_parallel()
	_picture.pivot_offset = _picture.size * Vector2(0.5, 0.28)
	_swap.tween_property(_picture, "modulate:a", 1.0, 0.16).from(0.7)
	_swap.tween_property(_picture, "scale", Vector2.ONE, 0.22).from(Vector2.ONE * 1.045)


func refresh_look() -> void:
	if _viewing == "":
		return
	_reference.clear()
	_refresh_roster()
	if is_visible_in_tree():
		view(_viewing)


func mark_selected(id: String) -> void:
	if not source.has(id):
		return
	var previous := _selected
	_selected = id
	_reference.clear()
	_mark_card(previous)
	_mark_card(id)
	if _viewing == "":
		view(id)
	else:
		_update_action()
		if is_visible_in_tree() and _stats.visible:
			_fill_stats()


func _build_detail() -> void:
	var paper := Panel.new()
	paper.add_theme_stylebox_override("panel", UiTheme.skin_or("panel", UiTheme.box(Color("ffe19c"), GOLD, 3)))
	ShopSkin.place(_detail, paper, 0, 0, 0, 0)
	var holder := Control.new()
	holder.clip_contents = true
	ShopSkin.place(_detail, holder, 12, 12, 16, -12, Rect2(0, 0, 0.5, 1))
	_build_art(holder)
	var seam := TextureRect.new()
	var gradient := GradientTexture1D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color("ffe19c00"), Color("ffe19c")])
	seam.texture = gradient
	seam.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(holder, seam, -54, 0, 0, 0, Rect2(1, 0, 0, 1))
	_enhance_fx = EnhanceFx.new()
	ShopSkin.place(holder, _enhance_fx, 0, 0, 0, 0)
	var info := Control.new()
	ShopSkin.place(_detail, info, 22, 20, -32, -23, Rect2(0.5, 0, 0.5, 1))
	_build_info(info)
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
	var expand := ShopSkin.text(T.t("collection.gallery"), 19, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	expand.add_theme_constant_override("outline_size", 4)
	expand.add_theme_stylebox_override("normal", UiTheme.box(Color("111630ba"), Color("dcbc82d9"), 1, 0, 18))
	ShopSkin.place(_art_button, expand, 22, -58, 143, -19, Rect2(0, 1, 0, 0))


func _paper(text: String, px: int, color := INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := ShopSkin.text(text, px, color, align)
	label.add_theme_constant_override("outline_size", 0)
	return label


func _build_info(info: Control) -> void:
	_detail_name = _paper("", 41)
	ShopSkin.place(info, _detail_name, 0, 0, -68, 51, TOP)
	_level = _paper("", 26, UiTheme.PAPER_ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	ShopSkin.place(info, _level, -67, 4, -5, 49, RIGHT)
	var divider := ShopSkin.panel(Color("b57d36a2"), Color.TRANSPARENT, 0, 0)
	ShopSkin.place(info, divider, 0, 52, 0, 54, TOP)
	_detail_bio = _paper("", 19, BROWN)
	_detail_bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_bio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail_bio.add_theme_constant_override("line_spacing", 0)
	ShopSkin.place(info, _detail_bio, 0, 55, 0, 114, TOP)
	info.resized.connect(_fit_copy)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	ShopSkin.place(info, tabs, -4, 118, 3, 176, TOP)
	for key: String in ["collection.stats", "collection.skills"]:
		var button := Choice.new()
		button.setup(key)
		button.pressed.connect(show_skills.bind(key == "collection.skills"))
		tabs.add_child(button)
		_switches.append(button)
	_compare = _paper("", 17, BROWN, HORIZONTAL_ALIGNMENT_RIGHT)
	ShopSkin.place(info, _compare, 0, 179, 0, 205, TOP)
	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 0)
	ShopSkin.place(info, _stats, 0, 204, 0, 0)
	for entry: Array in STATS:
		var row := _ruled_row(_stats)
		var glyph := Glyph.new()
		glyph.key = entry[0]
		ShopSkin.place(row, glyph, 0, -13, 26, 13, Rect2(0, 0.5, 0, 0))
		var title := _paper(T.t(str(entry[1])), 21, BROWN)
		ShopSkin.place(row, title, 35, 0, -166, 0)
		var value := _paper("", 25, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		ShopSkin.place(row, value, -165, 0, 0, 0, Rect2(1, 0, 0, 1))
		_stats_labels[entry[0]] = value
		var change := _paper("", 20, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		ShopSkin.place(row, change, -78, 0, 0, 0, Rect2(1, 0, 0, 1))
		_delta[entry[0]] = change
	_skills = VBoxContainer.new()
	_skills.add_theme_constant_override("separation", 2)
	ShopSkin.place(info, _skills, 0, 182, 0, 0)
	for slot: String in HeroSkills.SLOTS:
		var line := _ruled_row(_skills)
		var content := Control.new()
		ShopSkin.place(line, content, 0, -37, 0, 37, Rect2(0, 0.5, 1, 0))
		var icon := SkillArt.view(SKILL_ICON)
		var icon_top := (74.0 - SKILL_ICON) * 0.5
		ShopSkin.place(content, icon, 0, icon_top, SKILL_ICON, icon_top + SKILL_ICON, CORNER)
		var title := _paper("", 22)
		ShopSkin.place(content, title, SKILL_TEXT_X, 0, -118, 29, TOP)
		var badge := _paper("", 16, BROWN, HORIZONTAL_ALIGNMENT_RIGHT)
		ShopSkin.place(content, badge, -117, 0, 0, 29, RIGHT)
		var condition := _paper("", 17, BROWN)
		ShopSkin.place(content, condition, SKILL_TEXT_X, 28, 0, 50, TOP)
		var effect := _paper("", 18)
		ShopSkin.place(content, effect, SKILL_TEXT_X, 49, 0, 73, TOP)
		_skill_rows.append([title, badge, condition, effect])
		_skill_icons.append(icon)
	_skills.resized.connect(func() -> void:
		if _skills.visible and _viewing != "":
			_fill_skills())
	show_skills(false)


func _fit_copy() -> void:
	if _detail_name.size.x <= 0:
		return
	_fit_line(_detail_name, 41, _detail_name.size.x)
	BattlePage.fit_font(_detail_bio, [19, 18, 17, 16, 15], _detail_bio.size)


func _fit_line(label: Label, px: int, width: float) -> void:
	var font := label.get_theme_font("font")
	while px > 14 and width > 0 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	if label.get_theme_font_size("font_size") != px:
		label.add_theme_font_size_override("font_size", px)


func _ruled_row(parent: Control) -> Control:
	var line := Control.new()
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(line)
	var rule := ShopSkin.panel(Color("99591466"), Color.TRANSPARENT, 0, 0)
	ShopSkin.place(line, rule, 0, 0, 0, 1, TOP)
	return line


func _highlight(group: Array[Button], second: bool, animate: bool) -> void:
	for i: int in group.size():
		(group[i] as Choice).highlight((i == 1) == second, animate)


func _fill_stats() -> void:
	var compare := _viewing != _selected and source.has(_selected)
	if compare and _reference.is_empty():
		_reference = HeroLoadout.stats(_selected, Profile.worn_weapon(_selected))
	_compare.text = T.t("collection.compare", [_name_of(_selected)]) if compare else T.t("collection.equipped")
	var stats := HeroLoadout.stats(_viewing, Profile.worn_weapon(_viewing))
	for entry: Array in STATS:
		var key: String = entry[0]
		var digits: int = entry[2]
		var n := String.num(float(stats[key]), digits)
		var interval := key == "attack_interval"
		var value: Label = _stats_labels[key]
		value.text = T.t("collection.seconds", [n]) if interval else n
		value.offset_right = -83 if compare else 0
		var change: Label = _delta[key]
		change.visible = compare
		if not compare:
			continue
		var diff := n.to_float() - String.num(float(_reference[key]), digits).to_float()
		if is_zero_approx(diff):
			change.text = "-"
			change.add_theme_color_override("font_color", BROWN)
			continue
		var better := diff < 0.0 if interval else diff > 0.0
		change.text = ("+" if diff > 0.0 else "") + String.num(diff, digits)
		change.add_theme_color_override("font_color", Color("066148") if better else Color("ac2d26"))


func show_skills(on: bool) -> void:
	var changed := _skills.visible != on
	_skills.visible = on
	_compare.visible = not on
	_stats.visible = not on
	if on and _viewing != "":
		_fill_skills()
	elif changed and _viewing != "":
		_fill_stats()
	_highlight(_switches, on, changed and _viewing != "")
	if changed and is_visible_in_tree():
		if _tabs_fade != null:
			_tabs_fade.kill()
		var content := _skills if on else _stats
		_tabs_fade = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tabs_fade.tween_property(content, "modulate:a", 1.0, 0.14).from(0.55)


func _fill_skills() -> void:
	var skills := HeroSkills.of(source[_viewing], Enhance.level("character", _viewing))
	for i: int in _skill_rows.size():
		(_skills.get_child(i) as Control).visible = i < skills.size()
		if i >= skills.size():
			continue
		var skill := skills[i]
		var unlocked := bool(skill["open"])
		var kind := str(skill["def"].get("kind", "auto"))
		var tone := Color("235286") if kind == "passive" else Color("9e350a")
		var lines := SkillText.lines(skill)
		var badge := T.t("skill.kind." + kind) if unlocked else T.t("skill.locked", [int(skill["unlock"])])
		SkillArt.show_in(_skill_icons[i], str(skill["id"]), unlocked)
		var words := [HeroSkills.skill_name(str(skill["id"])), badge, lines[0], lines[1]]
		var colors := [tone, tone, BROWN, INK]
		for j: int in words.size():
			var label: Label = _skill_rows[i][j]
			label.text = words[j]
			label.add_theme_color_override("font_color", colors[j] if unlocked else Color("775332"))
			var px := int([22, 16, 17, 18][j])
			var room := _skills.size.x - 118.0 - SKILL_TEXT_X if j == 0 else 117.0 if j == 1 else _skills.size.x - SKILL_TEXT_X
			_fit_line(label, px, room)


func _build_roster(col: VBoxContainer) -> void:
	var head := Control.new()
	head.custom_minimum_size.y = 68
	col.add_child(head)
	var ribbon := TextureRect.new()
	ribbon.texture = preload("res://art/ui/kit_battle/ribbon.png")
	ribbon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(head, ribbon, 1, 3, 394, -2, Rect2(0, 0, 0, 1))
	var book := TextureRect.new()
	book.texture = preload("res://art/collection/trim/codex.svg")
	book.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(head, book, 3, -10, 90, 77, Rect2())
	var title := ShopSkin.text(T.t("collection.roster"), 29, Color("fff2c7"), HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_constant_override("outline_size", 5)
	title.add_theme_color_override("font_outline_color", Color("611524"))
	ShopSkin.fit(title, 29, 23)
	ShopSkin.place(head, title, 86, 2, 230, -2, Rect2(0, 0, 0, 1))
	_list_title = ShopSkin.text("", 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_list_title.add_theme_constant_override("outline_size", 4)
	ShopSkin.fit(_list_title, 22)
	ShopSkin.place(head, _list_title, 235, 10, 347, 43, Rect2())
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.add_theme_stylebox_override("background", UiTheme.box(Color("321423"), Color("6d211c"), 1, 0, 4))
	_progress.add_theme_stylebox_override("fill", UiTheme.box(Color("ffc64f"), Color("ffe8a0"), 1, 0, 4))
	ShopSkin.place(head, _progress, 235, 43, 347, 50, Rect2())
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 8)
	ShopSkin.place(head, filters, -270, 6, 0, -5, Rect2(1, 0, 0, 1))
	for key: String in ["collection.all", "collection.owned"]:
		var tab := Choice.new()
		tab.setup(key)
		tab.pressed.connect(_set_filter.bind(key == "collection.owned"))
		filters.add_child(tab)
		_filters.append(tab)
	_highlight(_filters, false, false)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 8
	col.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = GRID_COLUMNS
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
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
	ShopSkin.place(button, caption, 6, -36, -6, -6, Rect2(0, 1, 1, 0))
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
	_scroll.scroll_vertical = 0
	_show_card.call_deferred()


func _refresh_roster() -> void:
	var count := 0
	for id: String in class_buttons:
		if Profile.has("character", id):
			count += 1
		_mark_card(id)
	_list_title.text = T.t("story.progress", [count, source.size()])
	_progress.max_value = source.size()
	_progress.value = count


func _mark_card(id: String) -> void:
	if not class_buttons.has(id):
		return
	var owned := Profile.has("character", id)
	var card: Button = class_buttons[id]
	card.visible = owned or not _owned_only
	var art: Artwork = card.get_meta("art")
	if is_visible_in_tree() and card.visible:
		art.display(id)
	art.mark(id == _viewing, not owned)
	var tag: Label = _tags[id]
	var level := Enhance.level("character", id)
	tag.visible = id == _selected
	tag.text = " " + T.t("collection.field") + " "
	var rank: Label = _ranks[id]
	rank.visible = owned and level > 0
	rank.text = T.t("enhance.level", [level])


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
	_mark_card(item)
	if item == _selected:
		_reference.clear()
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
	for right: bool in [false, true]:
		var button := UiTheme.button(T.t("collection.next" if right else "collection.prev"), 60)
		ShopSkin.action(button, 21, true)
		button.pressed.connect(_cycle.bind(1 if right else -1))
		var bottom := -18.0 - float(safe["bottom"])
		ShopSkin.place(_gallery_bar, button, -159 if right else 22, bottom - 60, -22 if right else 159, bottom, Rect2(1.0 if right else 0.0, 1, 0, 0))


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
	_caption.text = "%02d / %02d    %s  ·  %s" % [source.keys().find(id) + 1, source.size(), title, _name_of(id)]
	if _gallery_fade != null:
		_gallery_fade.kill()
	_gallery_fade = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_gallery_fade.tween_property(_poster, "modulate:a", 1.0, 0.22).from(0.34)


func _cycle(step: int) -> void:
	var keys := source.keys()
	_display_art(str(keys[posmod(keys.find(_gallery_id) + step, keys.size())]))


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
