## 캐릭터 탭의 배치 (공용 틀 = collection_layout, 자리 = collection_spread · collection_leaf).
## 여기에는 용사에게만 있는 것: 소개 글, [원화 보기], 장착 무기, 얼굴 카드.
extends RefCounted

const Shelf := preload("res://game/app/pages/collection_layout.gd")
const Spread := preload("res://game/app/pages/collection_spread.gd")
const AuraButton := preload("res://game/app/pages/aura_button.gd")
const CARD_GAP := Shelf.CARD_GAP
const CARD_MIN := 78.0
## 카드의 가장 낮은 높이 (두 줄 · 모두 펼쳤을 때). 이보다 낮아져야 다 들어간다면 크기를 지키고 민다
const CARD_LOW := 100.0
const CARD_LOW_ALL := 86.0
const CARD_USUAL := Vector2(94.0, 118.0)
## [원화 보기]의 폭
const ZOOM := 146.0
## 소개 한 줄의 높이 (세로는 두세 줄로 접는다)
const TALE_LINE := 23.0


static func bind(page: CharacterPage) -> void:
	var shelf := page.shelf
	shelf.cards = page.class_buttons
	shelf.scroll = page._scroll
	shelf.grid = page._grid
	shelf.refresh = page._refresh_roster
	shelf.seek = page._show_card
	shelf.reopen = _open_book.bind(page)
	shelf.bind()
	AuraButton.mount(page)
	page._picture.material = shelf.paint
	page._grid.draw.connect(_vacant.bind(page))
	page._grid.sort_children.connect(page._grid.queue_redraw)
	for card: Button in page.class_buttons.values():
		(card.get_meta("art") as Control).material = shelf.speck
	Spread.dye(page._grade, page._level)
	_zoom(page)
	for label: Label in [page._detail_bio, page._gear_name, page._return_name]:
		Shelf.ink(label)
	Spread.chip(page._return)
	ShopSkin.pin(page._return_mask, 4, 4, 43, 43, Rect2())
	page._return_mask.scale = Vector2.ONE * 0.69
	ShopSkin.pin(page._return_name, 35, 0, -8, 0)
	ShopSkin.pin(page._gear_icon, 0, 3, 28, 31, Rect2())
	ShopSkin.pin(page._gear_name, 32, 0, 0, 0)


## 화면을 돌렸다: 부품은 그대로, 자리는 바로 뒤의 fit 이 잡는다
static func turn(page: CharacterPage) -> void:
	page.shelf.fold()
	if page._viewing != "":
		tell(page, page._viewing)


static func _zoom(page: CharacterPage) -> void:
	var zoom := page.zoom
	zoom.text = T.t("collection.gallery")
	zoom.focus_mode = Control.FOCUS_NONE
	zoom.custom_minimum_size.x = ZOOM
	zoom.add_theme_font_size_override("font_size", 17)
	zoom.add_theme_constant_override("outline_size", 0)
	zoom.pressed.connect(page.open_art)
	ClickFx.sounds(zoom, "")
	zoom.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal", "hover", "pressed"]:
		var box := Shelf.Album.plate_box(Shelf.Album.TAB, Vector2.ZERO, Color.WHITE if state == "normal" else Color(1.15, 1.15, 1.15) if state == "hover" else Color(0.8, 0.8, 0.8))
		box.content_margin_left = 17
		box.content_margin_right = 14
		zoom.add_theme_stylebox_override(state, box)
	zoom.icon = Shelf.Album.gilt("gallery")
	zoom.add_theme_constant_override("icon_max_width", 28)
	zoom.add_theme_constant_override("h_separation", 5)
	page._info.add_child(zoom)


static func seat(page: CharacterPage) -> void:
	Spread.headline(page.shelf, page.wide, page._crest, page._grade, page._level, page._detail_bio, page.zoom)


static func tell(page: CharacterPage, id: String) -> void:
	Spread.expand(page.shelf, false)
	AuraButton.tell(page.shelf)
	page._detail_bio.text = _story(id) if page.wide else _story(id).replace(". ", ".\n").replace("。", "。\n").strip_edges()
	page._detail_bio.visible = page._detail_bio.text != ""
	page._fit_copy()


static func _story(id: String) -> String:
	var hero := T.data("class", id, "hero", "")
	var bio := T.data("class", id, "bio", "")
	return hero + (" · " if hero != "" and bio != "" else "") + bio


## 가장 긴 소개가 들어가는 높이 (용사를 바꿔도 아래 줄이 움직이지 않게 모두 같은 높이). 가로 = 한 줄이나 두 줄, 세로 = 두 줄이나 세 줄
static func _bio_height(width: float, page: CharacterPage) -> float:
	var font := page._detail_bio.get_theme_font("font")
	var longest := 0.0
	for id: String in page.source:
		longest = maxf(longest, font.get_string_size(_story(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
	if not page.wide:
		return TALE_LINE * (2.0 if longest < width * 1.8 else 3.0)
	var lead := Spread.SEAL + Spread.SEAL_GAP + 18.0 + font.get_string_size(Rarity.title("legend"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	return Spread.BIO_LINE * (1.75 if longest > width - lead else 1.0)


static func fit(page: CharacterPage) -> void:
	_open_book(page)
	seat(page)


static func _open_book(page: CharacterPage) -> void:
	Spread.lay(page.shelf, page.wide, _bio_height.bind(page), page._return, page._portrait_bar)


## 용사가 바뀔 때: 물감이 번지며 새 원화가 드러난다
static func reveal(page: CharacterPage) -> void:
	if page.shelf.swap != null:
		page.shelf.swap.kill()
	page.shelf.swap = page.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	page.shelf.swap.tween_property(page._info, "modulate:a", 1.0, 0.16).from(0.55)
	page._picture.melt()
	Sfx.play("ink_bloom")


static func grid(room: Vector2, count: int, low := CARD_LOW) -> Dictionary:
	return Spread.roster(room, count, low, CARD_MIN, CARD_USUAL)


static func fit_roster(page: CharacterPage) -> void:
	var room := page._scroll.size
	var look := grid(room, page.class_buttons.size(), CARD_LOW_ALL if page.shelf.expanded else CARD_LOW)
	if page.shelf.more != null:
		page.shelf.more.visible = page.shelf.expanded or not bool(look["all"])
	var columns := int(look["columns"])
	var height := float(look["height"])
	page._grid.columns = columns
	var each := (room.x - (0.0 if page._grid.get_combined_minimum_size().y <= room.y else Shelf.Album.BAR) - CARD_GAP * (columns - 1)) / columns
	page.shelf.speck.set_shader_parameter("extent", Vector2(each - Shelf.Album.PAD * 2.0, height - Shelf.Album.PAD - Shelf.Album.CAPTION))
	page._grid.queue_redraw()
	for id: String in page.class_buttons:
		(page.class_buttons[id] as Button).custom_minimum_size.y = height
		var label: Label = page._card_names[id]
		label.offset_left = -3.0 if page.wide else 0.0
		label.offset_right = -label.offset_left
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
	if last == null or count <= page._grid.columns:
		return
	var left := (page._grid.columns - count % page._grid.columns) % page._grid.columns
	for i: int in left:
		Shelf.Album.vacant(page._grid, Rect2(last.position + Vector2((last.size.x + page._grid.get_theme_constant("h_separation")) * (i + 1), 0), last.size - Vector2(0, Shelf.Album.CAPTION - Shelf.Album.PAD)))


## 도감 칸에 찍는 것: 등급 봉인, 고른 칸의 금박, 출전 표(붉은 물감)와 강화 단계(남색 물감)
static func stamp(page: CharacterPage, card: Button, id: String) -> void:
	var mark := Shelf.Crest.new()
	mark.display(Enhance.rarity("character", id))
	ShopSkin.place(card, mark, -34, -Shelf.Album.CAPTION - 30, -8, -Shelf.Album.CAPTION - 4, Rect2(1, 1, 0, 0))
	card.resized.connect(_badge.bind(page, id))
	card.draw.connect(func() -> void:
		if id == page._viewing:
			Shelf.Album.gild(card, Rect2(1, 1, card.size.x - 2, card.size.y - Shelf.Album.CAPTION + 1)))
	for label: Label in [page._tags[id], page._ranks[id]]:
		label.add_theme_font_size_override("font_size", 15)
		label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		label.add_theme_stylebox_override("normal", Shelf.Album.label_box(Shelf.Album.LABEL if label == page._tags[id] else Shelf.Album.TAG, 9, 9))


## 도감 칸 이름: 사진 아래에 잉크로
static func caption(page: CharacterPage, id: String, owned: bool) -> void:
	var tone := Color("9a2020") if id == page._viewing else Shelf.Album.INK if owned else Shelf.Album.FAINT
	(page._card_names[id] as Label).add_theme_color_override("font_color", tone)
	(page.class_buttons[id] as Button).queue_redraw()
	_badge(page, id)


## 좁은 칸에서도 출전 표가 사진 밖으로 나가지 않고, 세로에서 둘이 나란히 못 서면 강화 단계가 아랫줄로 내려간다
static func _badge(page: CharacterPage, id: String) -> void:
	if not page.class_buttons.has(id):
		return
	var tag: Label = page._tags[id]
	tag.reset_size()
	var wide := (page.class_buttons[id] as Button).size.x
	tag.position = Vector2(clampf(wide - Shelf.Album.PAD - tag.size.x, 1.0, 12.0), 11)
	var rank: Label = page._ranks[id]
	var low := 23.0 if not page.wide and tag.visible and tag.position.x + tag.size.x > wide - 56.0 else 0.0
	rank.offset_top = 11.0 + low
	rank.offset_bottom = 32.0 + low
