## 캐릭터 탭의 배치 (공용 틀 = collection_layout).
## 가로 = 펼친 책 (공용 배치 = collection_spread). 여기에는 용사에게만 있는 것: 소개 글, [날개] · [원화 보기], 장착 무기, 얼굴 카드.
extends RefCounted

const Shelf := preload("res://game/app/pages/collection_layout.gd")
const Spread := preload("res://game/app/pages/collection_spread.gd")
const CARD_GAP := Shelf.CARD_GAP
const CARD_MIN := 78.0
## 카드의 가장 낮은 높이 (두 줄 · 모두 펼쳤을 때). 이보다 낮아져야 다 들어간다면 크기를 지키고 민다
const CARD_LOW := 100.0
const CARD_LOW_ALL := 86.0
const CARD_USUAL := Vector2(94.0, 118.0)
## 이름 줄의 오른쪽 끝: [날개] [원화 보기]
const AuraButton := preload("res://game/app/pages/aura_button.gd")
const ZOOM := 146.0
const WING := 62.0
const BIO_TALL := Rect2(0, 1, 1, 0)


static func arrange(page: CharacterPage, on: bool) -> void:
	page._picture.sharpen(on)
	if page.shelf.speck == null:
		page.shelf.speck = Shelf.Album.ink_plate(3.5, 4.5)
		page.shelf.speck.set_shader_parameter("spread", 90.0)
	if page.shelf.album == null:
		_bind(page)
	page.shelf.arrange(on)
	page._picture.material = page.shelf.paint if on else null
	page.shelf.hang(page._crest, page._grade, page._art_button, Rect2(17, 0, 84, 94), Vector3(6, 44, 72), on)
	for veil: Control in page._veils:
		veil.visible = not on
	page._enhance_fx.settle(34.0 if on else 131.0, on)
	_bio(page, on)
	_wings(page, on)
	AuraButton.mount(page, (page._info as Control) if on else (page._art_button as Control), on)
	_gear(page, on)
	_rival(page, on)
	seat(page)
	if page._viewing != "":
		page._present()


static func _bind(page: CharacterPage) -> void:
	var shelf := page.shelf
	shelf.bind_album(shelf.panels)
	shelf.cards = page.class_buttons
	shelf.scroll = page._scroll
	shelf.grid = page._grid
	shelf.count = page._list_title
	shelf.refresh = page._refresh_roster
	shelf.seek = page._show_card
	shelf.reopen = _open_book.bind(page)


## 이름 줄. 세로 = 이름과 끝의 강화 단계
static func seat(page: CharacterPage) -> void:
	var level := page._level
	if page.wide:
		var winged := page.shelf.wings != null and page.shelf.wings.visible
		AuraButton.seat(page.shelf, true, ZOOM + 8.0 + (WING + 8.0 if winged else 0.0))
		var aside := ZOOM + 14.0 + (WING + 8.0 if winged else 0.0) + AuraButton.room(page.shelf)
		Spread.headline(page.shelf, page._crest, page._grade, level, page._detail_bio, aside)
		return
	level.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	level.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	level.add_theme_font_size_override("font_size", 26)
	level.add_theme_color_override("font_color", UiTheme.PAPER_ACCENT)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ShopSkin.pin(level, -54, 0, -2, 36, Rect2(1, 0, 0, 0))
	page.shelf.seat(page._grade, level)


static func _bio(page: CharacterPage, on: bool) -> void:
	var bio := page._detail_bio
	bio.reparent((page._info as Control) if on else (page._art_button as Control), false)
	bio.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if on else HORIZONTAL_ALIGNMENT_CENTER
	Shelf.ink(bio, on, ShopSkin.IVORY, 2)
	if page.zoom == null:
		page.zoom = Button.new()
		page.zoom.text = T.t("collection.gallery")
		page.zoom.focus_mode = Control.FOCUS_NONE
		page.zoom.add_theme_font_size_override("font_size", 17)
		page.zoom.pressed.connect(page.open_art)
		ClickFx.sounds(page.zoom, "")
		page.zoom.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_dye(page.zoom, true)
		page.zoom.icon = Shelf.Album.gilt("gallery")
		page.zoom.add_theme_constant_override("icon_max_width", 28)
		page.zoom.add_theme_constant_override("h_separation", 5)
		page._info.add_child(page.zoom)
		ShopSkin.pin(page.zoom, -ZOOM, 2, 0, 42, Rect2(1, 0, 0, 0))
	page.zoom.visible = on
	if not on:
		bio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ShopSkin.pin(bio, 12, -113, -22, -53, BIO_TALL)
	if page._viewing != "":
		tell(page, page._viewing)


## 소개 글: 세로의 그림 위에서는 문장마다 줄을 바꾸고, 책에서는 한 줄로 잇는다
static func tell(page: CharacterPage, id: String) -> void:
	Spread.expand(page.shelf, false)
	AuraButton.tell(page.shelf)
	page._detail_bio.text = _story(id, page.wide)
	page._detail_bio.visible = page._detail_bio.text != ""
	page._fit_copy()


static func _story(id: String, one_line: bool) -> String:
	var hero := T.data("class", id, "hero", "")
	var bio := T.data("class", id, "bio", "")
	if not one_line and TranslationServer.get_locale().begins_with("ko"):
		bio = bio.replace(". ", ".\n")
	return hero + (" · " if hero != "" and bio != "" else "") + bio


## 가장 긴 소개가 한 줄에 들어가면 한 줄, 아니면 두 줄 (용사를 바꿔도 아래 줄이 움직이지 않게 모두 같은 높이)
static func _bio_height(page: CharacterPage, width: float) -> float:
	var font := page._detail_bio.get_theme_font("font")
	var lead := Spread.SEAL + Spread.SEAL_GAP + 18.0 + Spread._width(page._grade, TowerPage.rarity_name("legend"))
	for id: String in page.source:
		if font.get_string_size(_story(id, true), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > width - lead:
			return Spread.BIO_LINE * 1.75
	return Spread.BIO_LINE


## 날개 단추: 세로 = 원화 위 등급 문장 아래, 가로 = 이름 줄의 [원화 보기] 옆
static func _wings(page: CharacterPage, on: bool) -> void:
	var b := page.shelf.wings
	if b == null:
		b = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.draw.connect(func() -> void:
			if page.wide:
				Shelf.Album.token(page.shelf.wings, "wings"))
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.tooltip_text = T.t("wings.title")
		b.accessibility_name = b.tooltip_text
		b.pressed.connect(page.wings_requested.emit)
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, UiTheme.box(Color("182342e8") if state == "normal" else Color("2b3d68"), Color("dcbc82"), 1, 0, 16))
		page.shelf.wings = b
		page._art_button.add_child(b)
		page.visibility_changed.connect(_show_wings.bind(page))
	_dye(b, on)
	b.icon = null if on else load("res://art/ui/icons/wings.png") as Texture2D
	if on:
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.queue_redraw()
	b.reparent((page._info as Control) if on else (page._art_button as Control), false)
	if on:
		ShopSkin.pin(b, -ZOOM - 8 - WING, 2, -ZOOM - 8, 42, Rect2(1, 0, 0, 0))
	else:
		ShopSkin.pin(b, 22, 100, 96, 174, Rect2())
	_show_wings(page)


static func _show_wings(page: CharacterPage) -> void:
	page.shelf.wings.visible = not HeroWings.owned().is_empty()
	if page.wide:
		seat(page)
	else:
		AuraButton.seat(page.shelf, false, 182.0 if page.shelf.wings.visible else 100.0)


## 책 위의 작은 단추 [날개] · [원화 보기]: 고른 탭과 같은 남색 물감
static func _dye(b: Button, on: bool) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		var box: StyleBox = Shelf.Album.plate_box(Shelf.Album.TAB, Vector2.ZERO, Color.WHITE if state == "normal" else Color(1.15, 1.15, 1.15) if state == "hover" else Color(0.8, 0.8, 0.8))
		box.content_margin_left = 17
		box.content_margin_right = 14
		if not on:
			box = UiTheme.box(Color("182342e8") if state == "normal" else Color("2b3d68"), Color("dcbc82"), 1, 0, 16)
		b.add_theme_stylebox_override(state, box)
	b.add_theme_constant_override("outline_size", 0 if on else 4)


static func _gear(page: CharacterPage, on: bool) -> void:
	page._portrait_bar.reparent((page._info as Control) if on else (page._art_button as Control), false)
	Shelf.ink(page._gear_name, on, ShopSkin.GOLD, 2)
	if on:
		ShopSkin.pin(page._gear_icon, 0, 3, 28, 31, Rect2())
		ShopSkin.pin(page._gear_name, 32, 0, 0, 0)
	else:
		ShopSkin.pin(page._portrait_bar, 14, -51, -116, -7, BIO_TALL)
		ShopSkin.pin(page._gear_icon, 0, 3, 38, 41, Rect2())
		ShopSkin.pin(page._gear_name, 40, 0, 0, 0)


static func pill(state: String) -> StyleBox:
	return UiTheme.box(Color("10162bef") if state == "normal" else Color("26375a"), ShopSkin.GOLD, 1, 0, 22)


## 비교 상대(출전 중인 용사)로 돌아가는 단추: 가로에서는 "검사 +2 대비" 글이 곧 단추다
static func _rival(page: CharacterPage, on: bool) -> void:
	page._return.reparent((page._info as Control) if on else page.shelf.holder, false)
	page._return_note.visible = not on
	page._return_mask.scale = Vector2.ONE * (0.69 if on else 1.0)
	Shelf.ink(page._return_name, on, ShopSkin.IVORY, 2)
	Spread.chip(page.shelf, page._return, on, pill)
	if on:
		ShopSkin.pin(page._return_mask, 4, 4, 43, 43, Rect2())
		ShopSkin.pin(page._return_name, 35, 0, -8, 0)
	else:
		ShopSkin.pin(page._return, -201, 9, -27, 62, Rect2(1, 0, 0, 0))
		ShopSkin.pin(page._return_mask, 7, 7, 46, 46, Rect2())
		ShopSkin.pin(page._return_name, 46, 23, -10, 47, Rect2(0, 0, 1, 0))


static func fit(page: CharacterPage) -> void:
	if page.shelf.wings == null:
		_wings(page, page.wide)
		AuraButton.mount(page, (page._info as Control) if page.wide else (page._art_button as Control), page.wide)
		_show_wings(page)
	if not page.wide:
		page.shelf.fit_tall()
		return
	_open_book(page)
	seat(page)


static func _open_book(page: CharacterPage) -> void:
	var span := Spread.leaves(page.shelf)
	Spread.lines(page.shelf, span, _bio_height(page, span.y), page._return, page._portrait_bar)


## 용사가 바뀔 때: 책 = 물감이 번지며 새 원화가 드러난다, 세로 = 짧게 밝아지며 자리를 잡는다
static func reveal(page: CharacterPage) -> void:
	if page.shelf.swap != null:
		page.shelf.swap.kill()
	page.shelf.swap = page.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_parallel()
	page.shelf.swap.tween_property(page._info, "modulate:a", 1.0, 0.16).from(0.55 if page.wide else 1.0)
	if page.wide:
		page._picture.melt()
		Sfx.play("ink_bloom")
		return
	page._picture.pivot_offset = page._picture.size * Vector2(0.5, 0.28)
	page.shelf.swap.tween_property(page._picture, "modulate:a", 1.0, 0.16).from(0.7)
	page.shelf.swap.tween_property(page._picture, "scale", Vector2.ONE, 0.22).from(Vector2.ONE * 1.045)


static func grid(room: Vector2, count: int, low := CARD_LOW) -> Dictionary:
	return Spread.roster(room, count, low, CARD_MIN, CARD_USUAL)


static func fit_roster(page: CharacterPage) -> void:
	var room := page._scroll.size
	var count := page.class_buttons.size()
	var columns := CharacterPage.GRID_COLUMNS
	var height := 0.0
	if page.wide:
		var look := grid(room, count, CARD_LOW_ALL if page.shelf.expanded else CARD_LOW)
		if page.shelf.more != null:
			page.shelf.more.visible = page.shelf.expanded or not bool(look["all"])
		columns = int(look["columns"])
		height = float(look["height"])
	else:
		var rows := clampi(floori((room.y + 8) / 102.0), 2, 4)
		height = clampf(floorf((room.y + 8) / rows) - 8, 88, 154)
		var need := ceili(float(count) / columns)
		if need < rows:
			height = minf(floorf((room.y + 8) / need) - 8, height * 1.6)
	page._grid.columns = columns
	if page.wide:
		var each := (room.x - (0.0 if page._grid.get_combined_minimum_size().y <= room.y else Shelf.Album.BAR) - CARD_GAP * (columns - 1)) / columns
		page.shelf.speck.set_shader_parameter("extent", Vector2(each - Shelf.Album.PAD * 2.0, height - Shelf.Album.PAD - Shelf.Album.CAPTION))
	if not page._grid.draw.is_connected(_vacant.bind(page)):
		page._grid.draw.connect(_vacant.bind(page))
	page._grid.queue_redraw()
	for id: String in page.class_buttons:
		var card: Button = page.class_buttons[id]
		card.custom_minimum_size.y = height
		(card.get_meta("art") as Shelf.Artwork).pasted = page.wide
		page._mark_focus(id)


## 마지막 줄이 덜 찼으면 빈 칸을 옅은 사진 자리로 채운다 (다음 용사가 올 자리)
static func _vacant(page: CharacterPage) -> void:
	var last: Control = null
	var count := 0
	for card: Control in page.class_buttons.values():
		if card.visible:
			count += 1
			if last == null or card.get_index() > last.get_index():
				last = card
	if not page.wide or last == null or count <= page._grid.columns:
		return
	var left := (page._grid.columns - count % page._grid.columns) % page._grid.columns
	for i: int in left:
		Shelf.Album.vacant(page._grid, Rect2(last.position + Vector2((last.size.x + page._grid.get_theme_constant("h_separation")) * (i + 1), 0), last.size))


## 도감 칸의 등급 봉인 (책 위에서만) 과, 고른 칸의 금박
static func stamp(page: CharacterPage, card: Button, id: String) -> void:
	var mark := Shelf.Crest.new()
	card.set_meta("seal", mark)
	mark.look = Shelf.Crest.Look.SEAL
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.display(Enhance.rarity("character", id))
	mark.hide()
	ShopSkin.place(card, mark, -34, -Shelf.Album.CAPTION - 30, -8, -Shelf.Album.CAPTION - 4, Rect2(1, 1, 0, 0))
	card.resized.connect(func() -> void:
		if page.wide and page.class_buttons.has(id):
			_badges(page, id))
	card.draw.connect(func() -> void:
		if page.wide and id == page._viewing:
			Shelf.Album.gild(card, Rect2(1, 1, card.size.x - 2, card.size.y - Shelf.Album.CAPTION + 1)))


## 도감 칸 이름: 책 위에서는 사진 아래에 잉크로, 세로 화면에서는 그림 위에 밝게
static func caption(page: CharacterPage, id: String, owned: bool) -> void:
	var label: Label = page._card_names[id]
	var chosen := id == page._viewing
	var tone := Color("432109") if chosen else ShopSkin.IVORY if owned else Color("cbd4e9")
	if page.wide:
		tone = Color("9a2020") if chosen else Shelf.Album.INK if owned else Shelf.Album.FAINT
		(page.class_buttons[id] as Button).queue_redraw()
	label.add_theme_color_override("font_color", tone)
	label.add_theme_constant_override("outline_size", 0 if chosen or page.wide else 4)
	ShopSkin.pin(label, -3 if page.wide else 6, -29 if page.wide else -34, 3 if page.wide else -6, -1 if page.wide else -5, Rect2(0, 1, 1, 0))
	_badges(page, id)


## 출전 · 강화 단계: 책 위에서는 삽화 안에, 붉은 물감과 남색 물감으로
static func _badges(page: CharacterPage, id: String) -> void:
	var on := page.wide
	var tag: Label = page._tags[id]
	var rank: Label = page._ranks[id]
	tag.position = Vector2(12, 11) if on else Vector2(7, 7)
	ShopSkin.pin(rank, -54 if on else -72, 11 if on else 7, -13 if on else -34, 32 if on else 31, Rect2(1, 0, 0, 0))
	for label: Label in [tag, rank]:
		label.add_theme_font_size_override("font_size", 15 if on else 17 if label == tag else 18)
		label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if on else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	var flag: StyleBox = Shelf.Album.label_box(Shelf.Album.LABEL, 9, 9)
	var brass: StyleBox = Shelf.Album.label_box(Shelf.Album.TAG, 9, 9)
	if not on:
		flag = UiTheme.box(Color("a12831"), ShopSkin.GOLD, 1, 3, 5)
		brass = UiTheme.box(Color("142141"), Color("dda54d"), 1, 3, 5)
	tag.add_theme_stylebox_override("normal", flag)
	rank.add_theme_stylebox_override("normal", brass)
	tag.reset_size()
	if on:
		tag.position.x = clampf((page.class_buttons[id] as Button).size.x - Shelf.Album.PAD - tag.size.x, 1.0, 12.0)
	var art: Control = page.class_buttons[id].get_meta("art")
	var pad := Shelf.Album.PAD if on else 0.0
	ShopSkin.pin(art, pad, pad, -pad, -Shelf.Album.CAPTION if on else 0.0)
	art.material = page.shelf.speck if on else null
	(page.class_buttons[id].get_meta("seal") as Control).visible = on
