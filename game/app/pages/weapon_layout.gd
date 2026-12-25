## 무기 탭의 배치 (공용 틀 = collection_layout). 가로 = 용사 탭과 똑같은 펼친 책 (collection_spread): 왼쪽 장에 전시대를 인쇄하고 무기를 세워 크게,
## 소개 자리에는 이 무기의 스킬 이름, 비교 상대 자리에는 지금 장착한 무기.
extends RefCounted

const Shelf := preload("res://game/app/pages/collection_layout.gd")
const AuraButton := preload("res://game/app/pages/aura_button.gd")
const Spread := preload("res://game/app/pages/collection_spread.gd")
## 이름이 읽히는 가장 좁은 카드 폭 (글이 긴 언어는 LONG) · 높이
const CARD_WIDTH := 110.0
const CARD_WIDTH_LONG := 136.0
const CARD_LOW := 92.0
const CARD_USUAL := 100.0
const ROOM := preload("res://art/gacha/summon_bg.jpg")
const BookArt := preload("res://game/app/pages/book_art.gd")


static func arrange(page: WeaponPage, on: bool) -> void:
	if page.shelf.album == null:
		_bind(page)
	page.equip_button.deploy_mark = "equip"
	page.shelf.arrange(on)
	page.scenery.texture = BookArt.tex(BookArt.NICHE) if on else ROOM as Texture2D
	page.scenery.material = page.shelf.paint if on else null
	page.scenery.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if on else TextureRect.STRETCH_SCALE
	page.art_view.ground = 0.83 if on else WeaponArtView.CIRCLE
	page.art_view.standing = on
	page._enhance_fx.settle(34.0 if on else 104.0, on)
	page.shelf.hang(page._crest, page._grade, page.shelf.holder, Rect2(16, 0, 84, 92), Vector3(5, 43, 71), on)
	page.level_tag.visible = false
	page.note.visible = on
	_worn(page, on)
	seat(page)


static func _bind(page: WeaponPage) -> void:
	var shelf := page.shelf
	shelf.pool = "weapon"
	shelf.title = "weapon.roster"
	shelf.bind_album(shelf.panels)
	shelf.cards = page.weapon_buttons
	shelf.scroll = page._scroll
	shelf.grid = page._grid
	shelf.count = page._count
	shelf.refresh = page._sync_cards
	shelf.seek = page._reveal
	shelf.reopen = _open_book.bind(page)
	for label: Label in [page.level_tag, page.note]:
		label.add_theme_constant_override("outline_size", 0)
	page.note.add_theme_color_override("font_color", Shelf.INK)
	page.note.resized.connect(page._info._fit.bind(page.note, 19))


## 지금 장착한 무기: 세로 = 전시대 아래 명패, 책 = 용사 탭과 같은 "○○ 대비" 단추
static func _worn(page: WeaponPage, on: bool) -> void:
	page._return.reparent((page._info as Control) if on else page.shelf.holder, false)
	Spread.chip(page.shelf, page._return, on, page.plate)
	page._ring.visible = not on
	page._target.visible = not on
	page._equipped_art.visible = not on
	page.mask.scale = Vector2.ONE * (0.69 if on else 1.0)
	page._worn_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if on else HORIZONTAL_ALIGNMENT_LEFT
	Shelf.ink(page._worn_name, on, ShopSkin.IVORY, 2)
	if on:
		ShopSkin.pin(page.mask, 3, 1, 55, 53, Rect2())
		ShopSkin.pin(page._worn_name, 42, 0, -12, 0)
	else:
		page._return.show()
		ShopSkin.pin(page._return, 18, -80, -30, -14, Rect2(0, 1, 1, 0))
		ShopSkin.pin(page.mask, 7, 7, 59, 59, Rect2())
		ShopSkin.pin(page._worn_name, 69, 28, -57, 58, Rect2(0, 0, 1, 0))
		page._worn_name.text = page._enhanced_name(page._worn)
	page._fit_target()


static func seat(page: WeaponPage) -> void:
	if not page.wide:
		page.shelf.seat(page._grade)
		return
	var id := page._viewing
	if not page.source.has(id):
		return
	var level := Enhance.level("weapon", id)
	page.level_tag.visible = Profile.has("weapon", id) and level > 0
	page.level_tag.text = T.t("enhance.level", [level])
	page._info._title.text = WeaponPage.weapon_name(id)
	page.note.text = " · ".join(HeroSkills.of(page.source[id], level).map(func(skill: Dictionary) -> String: return HeroSkills.skill_name(str(skill["id"]))))
	Spread.headline(page.shelf, page._crest, page._grade, page.level_tag, page.note, AuraButton.WIDTH + 8.0)
	page._info._fit(page.note, 19)
	page._return.visible = id != page._worn
	page._info._summary.self_modulate.a = 0.0 if page._return.visible else 1.0
	page._worn_name.text = T.t("collection.compare", [page._enhanced_name(page._worn)])
	page._fit_target()


static func fit(page: WeaponPage) -> void:
	AuraButton.mount(page, (page._info as Control) if page.wide else page.shelf.holder, page.wide)
	AuraButton.seat(page.shelf.aura, page.wide, 0.0 if page.wide else 100.0)
	if page.wide:
		_open_book(page)
		seat(page)
	else:
		page._info._summary.self_modulate.a = 1.0
		page.shelf.fit_tall()


static func _open_book(page: WeaponPage) -> void:
	Spread.lines(page.shelf, Spread.leaves(page.shelf), Spread.BIO_LINE, page._return)


static func fit_roster(page: WeaponPage) -> void:
	var room := page._scroll.size
	var height := 0.0
	if page.wide:
		var least := CARD_WIDTH if page._base_columns == WeaponPage.COLUMNS else CARD_WIDTH_LONG
		var look := Spread.roster(room, page.weapon_buttons.size(), CARD_LOW, least, Vector2(least, CARD_USUAL))
		if page.shelf.more != null:
			page.shelf.more.visible = page.shelf.expanded or not bool(look["all"])
		page._grid.columns = int(look["columns"])
		height = float(look["height"])
	else:
		var rows := maxi(2, roundi((room.y + 8) / 130.0))
		height = clampf(floorf((room.y + 8) / rows) - 8, 94, 139)
		page._grid.columns = ScreenMode.grid_columns(page._scroll, height, page._base_columns, 1.5, 10)
	for card: WeaponPage.WeaponCard in page.weapon_buttons.values():
		card.custom_minimum_size.y = height
		card.paper = page.wide
