## 출전 용사의 무기 도감. 카드는 미리보기만 변경하고 장착과 강화는 별도 동작으로 확정한다.
class_name WeaponPage
extends Control

signal aura_requested(cls: String, weapon: String, slot: String)
signal weapon_equipped(class_id: String, weapon_id: String)
signal summon_requested
signal notice_requested(text: String)

const WeaponCard := preload("res://game/app/pages/weapon_card.gd")
const Detail := preload("res://game/app/pages/weapon_detail.gd")
const Artwork := preload("res://game/app/pages/collection_art.gd")
const Crest := preload("res://game/app/pages/collection_crest.gd")
const Choice := preload("res://game/app/pages/collection_choice.gd")
const Slip := preload("res://game/app/pages/collection_slip.gd")
const EnhanceFx := preload("res://game/app/pages/collection_enhance_fx.gd")
const EnhanceRite := preload("res://game/app/pages/enhance_rite.gd")
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const WidePage := preload("res://game/app/wide_page.gd")
const Layout := preload("res://game/app/pages/weapon_layout.gd")
const Shelf := preload("res://game/app/pages/collection_layout.gd")
const COLUMNS := 5
const WEAPON := preload("res://art/ui/icons/weapon.png")
const ART_DIR := WeaponArt.DIR
## 타워 부품 격자의 미보유 실루엣에도 사용한다.
const LOCKED_TINT := Color(0.16, 0.16, 0.22, 0.85)
const SORTS := ["weapon.by_owned", "weapon.by_rarity", "weapon.by_level", "weapon.by_attack", "weapon.by_name"]
const TOP := Rect2(0, 0, 1, 0)
const LEFT := Rect2(0, 0, 0, 1)

## 가로 배치에서 자리를 옮기는 부품은 모두 shelf 가 들고 있다
var wide := false
var shelf := Shelf.new()
var scenery: TextureRect
var source: Dictionary = {}
var weapon_buttons: Dictionary = {}
var equip_button: LobbyButton
var art_view: WeaponArtView
var loadout: LoadoutBox
var _viewing := ""
var _hero := ""
var _worn := ""
var _owned := false
var _sort_key := "weapon.by_owned"
var _enhance_fx := EnhanceFx.new()
var _before_attack := ""
var _before_hero := ""
var _detail := Control.new()
var _column := VBoxContainer.new()
var _head := Control.new()
var _info := Detail.new()
var _target: Label
var _target_icon: TextureRect
var _equipped_art: TextureRect
var _return := Button.new()
var _worn_name: Label
var mask: Control
## 펼친 책의 이름 줄: 강화 단계 · 스킬 이름들
var level_tag := ShopSkin.text("", 21, ShopSkin.GOLD)
var note := ShopSkin.text("", 17, Shelf.INK)
var _ring: TextureRect
var _crest := Crest.new()
var _grade: Label
var _scroll := ScrollContainer.new()
var _grid := GridContainer.new()
var _base_columns := COLUMNS
var _filters: Array[Choice] = []
var _sort := Choice.new()
var _menu := Control.new()
## 가로 화면의 정렬 목록: 책에 끼운 종이 쪽지
var slip := Slip.new()
var _dusk := ShopSkin.panel(Color("05081d78"), Color.TRANSPARENT, 0, 0)
var _options := VBoxContainer.new()
var _count: Label
var _progress := ProgressBar.new()
var _summon := LobbyButton.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if source.is_empty():
		source = GameDB.weapons
	ShopSkin.place(self, ShopSkin.panel(Color("0b1223cc"), Color.TRANSPARENT, 0, 0), 0, 0, 0, 0)
	ShopSkin.place(self, _column, 16, 12, -16, -11)
	_column.add_child(_detail)
	_build_detail()
	_build_roster(_column)
	_build_actions(_column)
	_build_menu()
	shelf.page = self
	shelf.column = _column
	shelf.detail = _detail
	shelf.info = _info
	shelf.head = _head
	shelf.tallest = 509.0
	shelf.buttons = [loadout.enhance_button, equip_button, _summon]
	resized.connect(_resize)
	WidePage.follow(self, _fit_screen)
	visibility_changed.connect(_visibility)
	Profile.server_state_applied.connect(renew)
	refresh()


func _fit_screen() -> void:
	if not is_inside_tree():
		return
	var on := WidePage.suits(self)
	if on != wide:
		wide = on
		Layout.arrange(self, on)
	WidePage.place(self, on)
	_resize()


func _resize() -> void:
	Layout.fit(self)
	_close_menu()


func _visibility() -> void:
	_close_menu()
	_enhance_fx.stop()
	if is_visible_in_tree():
		refresh()


func _build_detail() -> void:
	var paper := Panel.new()
	paper.add_theme_stylebox_override("panel", UiTheme.skin_or("panel", UiTheme.box(Color("ffe19c"), ShopSkin.GOLD, 3)))
	ShopSkin.place(_detail, paper, 0, 0, 0, 0)
	var stage := shelf.holder
	ShopSkin.place(_detail, stage, 12, 12, 12, -12, Rect2(0, 0, 0.47, 1))
	scenery = _image(preload("res://art/gacha/summon_bg.jpg"))
	ShopSkin.place(stage, scenery, 0, 0, 0, 0)
	art_view = WeaponArtView.new()
	ShopSkin.place(stage, art_view, 0, 0, 0, 0)
	shelf.blend = 38.0
	shelf.seam = Artwork.blend_into_paper(_detail, stage, shelf.blend)
	_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(stage, _crest, 16, 0, 100, 92, Rect2())
	_grade = ShopSkin.text("", 19, ShopSkin.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_grade.add_theme_constant_override("outline_size", 4)
	ShopSkin.place(_crest, _grade, 5, 43, -5, 71, TOP)
	_build_target(stage)
	_enhance_fx.bottom_inset = 104
	ShopSkin.place(stage, _enhance_fx, 0, 0, 0, 0)
	ShopSkin.place(_detail, _info, 17, 21, -31, -19, Rect2(0.47, 0, 0.53, 1))
	for label: Label in [level_tag, note]:
		label.hide()
		_info.add_child(label)
	var frame := NinePatchRect.new()
	frame.texture = StoryArt.tex("frame_map")
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var corner := int(StoryArt.meta("frame_map").get("corner", 198))
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_patch_margin(side, corner)
	frame.scale = Vector2.ONE * 0.25
	ShopSkin.place(_detail, frame, 0, 0, 0, 0, Rect2(0, 0, 4, 4))
	shelf.panels = [paper, frame]


func _image(tex: Texture2D) -> TextureRect:
	var image := TextureRect.new()
	image.texture = tex
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image


func _build_target(stage: Control) -> void:
	_return.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		_return.add_theme_stylebox_override(state, plate(state))
	_return.pressed.connect(_show_worn)
	ClickFx.sounds(_return, "page_pick")
	ShopSkin.place(stage, _return, 18, -80, -30, -14, Rect2(0, 1, 1, 0))
	mask = ShopSkin.panel(Color.WHITE, Color.TRANSPARENT, 27, 0)
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	ShopSkin.place(_return, mask, 7, 7, 59, 59, Rect2())
	_target_icon = _image(null)
	_target_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ShopSkin.place(mask, _target_icon, 0, 0, 0, 0)
	_ring = _image(preload("res://art/collection/trim/portrait_ring.svg"))
	_ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ShopSkin.place(_return, _ring, 1, 1, 65, 65, Rect2())
	_target = ShopSkin.text("", 18, ShopSkin.GOLD)
	ShopSkin.place(_return, _target, 69, 6, -57, 30, TOP)
	_worn_name = ShopSkin.text("", 21, ShopSkin.IVORY)
	ShopSkin.place(_return, _worn_name, 69, 28, -57, 58, TOP)
	_equipped_art = _image(null)
	_equipped_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ShopSkin.place(_return, _equipped_art, -54, 8, -7, -8, Rect2(1, 0, 0, 1))
	_return.resized.connect(_fit_target)


func plate(state: String) -> StyleBox:
	return UiTheme.box(Color("0a112bea") if state == "normal" else Color("243357"), ShopSkin.GOLD, 1, 0, 12)


func _fit_target() -> void:
	_info._fit(_target, 18)
	_info._fit(_worn_name, 21)


func _build_roster(col: VBoxContainer) -> void:
	var head := _head
	head.custom_minimum_size.y = 62
	col.add_child(head)
	var plaque := shelf.plaque
	ShopSkin.place(head, plaque, 0, 0, 307, 0, LEFT)
	ShopSkin.place(plaque, _image(preload("res://art/ui/kit_battle/ribbon.png")), 0, 1, 307, 0, LEFT)
	ShopSkin.place(plaque, _image(WEAPON), 3, -7, 73, 63, Rect2())
	var heading := ShopSkin.text(T.t("weapon.roster"), 25, Color("fff2c7"), HORIZONTAL_ALIGNMENT_CENTER)
	heading.add_theme_constant_override("outline_size", 4)
	heading.add_theme_color_override("font_outline_color", Color("611524"))
	ShopSkin.place(plaque, heading, 71, 0, 186, -2, LEFT)
	ShopSkin.fit(heading, 25, 19)
	_count = ShopSkin.text("", 20, ShopSkin.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	ShopSkin.place(plaque, _count, 187, 6, 270, 39, Rect2())
	_progress.show_percentage = false
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.add_theme_stylebox_override("background", UiTheme.box(Color("321423"), Color("6d211c"), 1, 0, 4))
	_progress.add_theme_stylebox_override("fill", UiTheme.box(Color("ffc64f"), Color("ffe8a0"), 1, 0, 4))
	ShopSkin.place(plaque, _progress, 188, 39, 269, 46, Rect2())
	var filters := shelf.filters
	ShopSkin.place(head, filters, 314, 2, 0, -1)
	for key: String in ["collection.all", "collection.owned"]:
		var filter := Choice.new()
		filter.setup(key)
		filter.pressed.connect(_set_filter.bind(key == "collection.owned"))
		filters.add_child(filter)
		_filters.append(filter)
	_sort.setup(_sort_key, true)
	_sort.size_flags_stretch_ratio = 1.21
	_sort.pressed.connect(_open_menu)
	filters.add_child(_sort)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 8
	col.add_child(_scroll)
	_grid.columns = _base_columns
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)
	for id: String in source:
		var card := WeaponCard.new()
		card.setup(weapon_name(id), art(id), _color(id), str(source[id].get("rarity", "common")))
		card.pressed.connect(view.bind(id))
		ClickFx.sounds(card, "page_pick")
		weapon_buttons[id] = card
		_grid.add_child(card)
		if card.minimum_caption_width() > 116.0:
			_base_columns = 4
			_grid.columns = 4
	_scroll.resized.connect(_fit_grid)


func _fit_grid() -> void:
	Layout.fit_roster(self)


func _build_actions(col: VBoxContainer) -> void:
	var actions := shelf.controls
	col.add_child(actions)
	loadout = LoadoutBox.new()
	loadout.collection_mode = true
	loadout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loadout.enhance_started.connect(func(id: String) -> void:
		_enhance_fx.stop()
		_before_hero = _hero
		_before_attack = String.num(HeroLoadout.stats(_hero, id)["damage"], 1))
	loadout.enhanced.connect(_on_enhanced)
	loadout.materials_short.connect(_on_shortage)
	loadout.notice_requested.connect(func(text: String) -> void: notice_requested.emit(text))
	actions.add_child(loadout)
	equip_button = LobbyButton.new()
	for button: LobbyButton in [equip_button, _summon]:
		button.custom_minimum_size.y = 90
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(button)
	equip_button.pressed.connect(_on_equip_pressed)
	ClickFx.sounds(equip_button, "seal_stamp")
	_summon.display(LobbyButton.Face.SUMMON, T.t("weapon.summon"), preload("res://art/collection/trim/skills.svg"))
	_summon.pressed.connect(func() -> void: summon_requested.emit())


func _build_menu() -> void:
	ShopSkin.place(self, _menu, 0, 0, 0, 0)
	var outside := Button.new()
	outside.flat = true
	outside.focus_mode = Control.FOCUS_NONE
	outside.pressed.connect(_close_menu)
	for state: String in ["normal", "hover", "pressed"]:
		outside.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	ShopSkin.place(_menu, outside, 0, 0, 0, 0)
	ShopSkin.place(outside, _dusk, 0, 0, 0, 0)
	_menu.add_child(slip)
	slip.chosen.connect(_sort_by)
	_menu.add_child(_options)
	_options.add_theme_constant_override("separation", 2)
	for key: String in SORTS:
		var item := LobbyButton.new()
		item.custom_minimum_size = Vector2(224, 64)
		item.pressed.connect(_sort_by.bind(key))
		_options.add_child(item)
	_close_menu()


func _open_menu() -> void:
	_options.visible = not wide
	slip.visible = wide
	_dusk.self_modulate = Color("2b1408", 0.4) if wide else Color.WHITE
	if wide:
		_menu.show()
		slip.offer(SORTS, _sort_key, WidePage.spot(self, _sort), size.y - Slip.Album.BOTTOM)
		set_process_input(true)
		return
	for i: int in SORTS.size():
		var item: LobbyButton = _options.get_child(i)
		item.display(LobbyButton.Face.DEPLOY if SORTS[i] == _sort_key else LobbyButton.Face.LOCKED, T.t(SORTS[i]))
	var at := WidePage.spot(self, _sort).position
	_options.size = _options.get_combined_minimum_size()
	_options.position.x = at.x + _sort.size.x - _options.size.x
	_options.position.y = at.y - _options.size.y - 4 if at.y + _sort.size.y + _options.size.y > size.y else at.y + _sort.size.y + 4
	_menu.show()
	set_process_input(true)


func _close_menu() -> void:
	_menu.hide()
	set_process_input(false)


func _input(event: InputEvent) -> void:
	if _menu.visible and event.is_action_pressed("ui_cancel"):
		_close_menu()
		get_viewport().set_input_as_handled()


func _sort_by(key: String) -> void:
	_close_menu()
	_sort_key = key
	_sort.sort_caption(key)
	_order()
	_scroll.scroll_vertical = 0
	_reveal.call_deferred()


func _set_filter(only_owned: bool) -> void:
	_owned = only_owned
	if _owned and not Profile.has("weapon", _viewing):
		view(_worn)
	_sync_cards(true)
	_reveal.call_deferred()


func _order() -> void:
	var ids := source.keys()
	var priority := {}
	var names := {}
	for id: String in ids:
		var level := Enhance.level("weapon", id)
		var grade := Gacha.rank(str(source[id].get("rarity", "common")))
		names[id] = weapon_name(id)
		match _sort_key:
			"weapon.by_attack":
				priority[id] = float(_info.combat_stats(_hero, id)["damage"])
			"weapon.by_name":
				priority[id] = 0
			"weapon.by_level":
				priority[id] = level * 10 + grade
			"weapon.by_rarity":
				priority[id] = grade * 100 + level
			_:
				priority[id] = grade * 100 + level + (10000 if Profile.has("weapon", id) else 0)
		var card: WeaponCard = weapon_buttons[id]
		card.show_damage(String.num(priority[id], 1) if _sort_key == "weapon.by_attack" else "")
	ids.sort_custom(func(a: String, b: String) -> bool:
		if _sort_key == "weapon.by_owned" and (a == _worn or b == _worn):
			return a == _worn and b != _worn
		return priority[a] > priority[b] if priority[a] != priority[b] else names[a] < names[b])
	for i: int in ids.size():
		var card: WeaponCard = weapon_buttons[ids[i]]
		if card.get_index() != i:
			_grid.move_child(card, i)


func _color(id: String) -> Color:
	return TowerPage.RARITY_COLORS.get(str(source[id].get("rarity", "common")), Color.WHITE)


func _sync_card(id: String) -> void:
	var card: WeaponCard = weapon_buttons[id]
	var owned := Profile.has("weapon", id)
	card.visible = (owned or not _owned) and shelf.only_grade in ["", str(source[id].get("rarity", "common"))]
	card.set_resonance(resonance_of(_hero, id))
	card.update_state(id == _viewing, id == _worn, owned, Enhance.level("weapon", id))


func _sync_cards(animate := false) -> void:
	var count := 0
	for id: String in source:
		_sync_card(id)
		if Profile.has("weapon", id):
			count += 1
	_count.text = T.t("story.progress", [count, source.size()])
	_progress.max_value = source.size()
	_progress.value = count
	_filters[0].highlight(not _owned, animate)
	_filters[1].highlight(_owned, animate)


func _show_worn() -> void:
	view(_worn)
	_reveal.call_deferred()


func _reveal() -> void:
	if weapon_buttons.has(_viewing) and is_visible_in_tree():
		_scroll.ensure_control_visible(weapon_buttons[_viewing])


func view(id: String) -> void:
	if not source.has(id):
		return
	var previous := _viewing
	if previous != id:
		_enhance_fx.stop()
	_viewing = id
	Layout.Spread.expand(shelf, false)
	if _owned and not Profile.has("weapon", id):
		_set_filter(false)
	if weapon_buttons.has(previous):
		_sync_card(previous)
	_sync_card(id)
	_show_detail()


## 전시대의 무기와 그 빛: 강화 단계를 따라 번진다
func _shine() -> void:
	art_view.show_weapon((weapon_buttons[_viewing] as WeaponCard).artwork(), _color(_viewing), HeroLook.glow_of(source[_viewing])[0], AuraLook.power(Enhance.level("weapon", _viewing)))


func _show_detail() -> void:
	if not source.has(_viewing):
		return
	var w: Dictionary = source[_viewing]
	var rarity := str(w.get("rarity", "common"))
	_shine()
	Layout.AuraButton.tell(shelf)
	_crest.display(rarity)
	_grade.text = TowerPage.rarity_name(rarity)
	_info.display(_hero, _worn, _viewing, _enhanced_name(_viewing), _enhanced_name(_worn), w)
	Layout.seat(self)
	loadout.show_item("weapon", _viewing)
	var mine := Profile.has("weapon", _viewing)
	var wearing := _worn == _viewing
	var starter := _viewing == GameDB.starter_weapon(_hero)
	equip_button.disabled = not mine or (wearing and starter)
	equip_button.visible = mine
	_summon.visible = not mine
	if not mine:
		equip_button.display(LobbyButton.Face.LOCKED, T.t("gacha.locked"))
	elif wearing:
		equip_button.display(LobbyButton.Face.ACTIVE, T.t("weapon.default" if starter else "weapon.unequip"),
				preload("res://art/collection/trim/active.svg") if starter else null)
	else:
		equip_button.display(LobbyButton.Face.DEPLOY, T.t("weapon.equip"), WEAPON)


func _enhanced_name(id: String) -> String:
	var level := Enhance.level("weapon", id)
	return weapon_name(id) + ("  " + T.t("enhance.level", [level]) if level > 0 else "")


## 밖에서 값이 바뀌었다 (서버 응답 · 오로라): 보이는 동안만 다시 그린다
func renew() -> void:
	if is_visible_in_tree():
		refresh()


func refresh() -> void:
	if equip_button == null:
		return
	var cls := target()
	var changed := cls != _hero or not source.has(_viewing)
	_hero = cls
	_worn = Profile.worn_weapon(cls)
	_info.clear_stats()
	if changed:
		_enhance_fx.stop()
		_target_icon.texture = Artwork.avatar(cls)
		_viewing = _worn if source.has(_worn) else str(source.keys().front()) if not source.is_empty() else ""
		_scroll.scroll_vertical = 0
	_target.text = T.t("weapon.target", [Gacha.item_name("character", cls)])
	_worn_name.text = _enhanced_name(_worn)
	_equipped_art.texture = art(_worn)
	_return.accessibility_name = T.t("weapon.worn") + " " + _worn_name.text
	_fit_target()
	_order()
	_sync_cards()
	_show_detail()
	if changed:
		_reveal.call_deferred()


func _on_equip_pressed() -> void:
	if equip_button.disabled or target() != _hero:
		refresh()
		return
	var next := "" if _worn == _viewing else _viewing
	if Profile.equip_weapon(_hero, next):
		refresh()
		_reveal.call_deferred()
		equip_button.flash()
		if next != "":
			art_view.play_equip()
		weapon_equipped.emit(_hero, next)


func _on_enhanced(_pool: String, item: String, level: int) -> void:
	refresh()
	if not is_visible_in_tree():
		return
	if item != _viewing or _hero != _before_hero:
		notice_requested.emit(weapon_name(item) + "  " + T.t("enhance.done", [level]))
		return
	(loadout.enhance_button as LobbyButton).flash()
	_reveal.call_deferred()
	var skill_name := ""
	for skill: Dictionary in HeroSkills.of(source[item], level):
		if int(skill["unlock"]) == level:
			skill_name = HeroSkills.skill_name(str(skill["id"]))
			break
	var attack := String.num(HeroLoadout.stats(_hero, item)["damage"], 1)
	var rite := EnhanceRite.forge(self, art_view.texture(), art_view.seat(), art_view.tilt(), loadout.enhance_button.get_global_rect().get_center(), level,
			HeroLook.glow_of(source[item])[0], Vector2(AuraLook.power(level - 1), AuraLook.power(level)), Enhance.spent_for(level))
	art_view.lend(true)
	rite.finished.connect(func() -> void:
		art_view.lend(false)
		_shine()
		art_view.bloom()
		_enhance_fx.success(level, "", _before_attack + " → " + attack, skill_name))


func _on_shortage(item: String, reason: String) -> void:
	if item != _viewing or not is_visible_in_tree():
		return
	if reason == Enhance.ERR_CLAWS:
		_enhance_fx.shortage(Enhance.claws_text("weapon", item))
	elif reason == Enhance.ERR_COINS:
		var coins := Enhance.cost("weapon", item) - Profile.currency("coins")
		_enhance_fx.shortage(T.t("collection.more_coins", [coins]) if coins > 0 else T.t("enhance.short_coins"))
	else:
		var copies := Enhance.dupes_needed("weapon", item) - Enhance.dupes_have("weapon", item)
		_enhance_fx.shortage(T.t("weapon.more_copies", [copies]) if copies > 0 else T.t("enhance.short_dupes"))


func viewing() -> String:
	return _viewing


func card_count() -> int:
	return _grid.get_child_count()


## 그 용사가 이 무기를 끼우면 공명 필살기가 되나 (같은 자동 스킬): 지금 / 강화하면 / 없음 (카드의 금빛 겹고리)
static func resonance_of(cls: String, weapon: String) -> WeaponCard.Resonance:
	if not GameDB.classes.has(cls) or not GameDB.weapons.has(weapon):
		return WeaponCard.Resonance.NONE
	var mates := HeroSkills.shared(HeroSkills.of(GameDB.weapons[weapon], Profile.enhance_level("weapon", weapon)),
			HeroSkills.of(GameDB.classes[cls], Profile.enhance_level("character", cls)), ["auto"])
	if mates.is_empty():
		return WeaponCard.Resonance.NONE
	return WeaponCard.Resonance.NOW if mates.values().has(true) else WeaponCard.Resonance.LATER


## 장착 대상: 지금 출전 용사
static func target() -> String:
	return Profile.selected_class()


static func weapon_name(id: String) -> String:
	return T.data("weapon", id, "name", str((GameDB.weapons.get(id, {}) as Dictionary).get("name", id)))


## 능력치 변화 문구: "공격력 14 → 18.9 · 사거리 4.0 → 4.4" (그 용사의 기본 능력치 기준)
static func change_text(class_id: String, weapon: Dictionary) -> String:
	var diff := HeroWeapons.preview(GameDB.classes.get(class_id, {}), weapon)
	var lines := PackedStringArray()
	for row: Array in HeroWeapons.SHOWN:
		if diff.has(row[0]):
			var fmt := "%." + str(row[2]) + "f"
			lines.append("%s %s → %s" % [row[1], fmt % float(diff[row[0]][0]), fmt % float(diff[row[0]][1])])
	return "\n".join(lines)


static func art(id: String) -> Texture2D:
	return WeaponArt.of(id)
