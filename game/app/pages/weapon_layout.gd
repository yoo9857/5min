## 무기 탭의 배치 (공용 틀 = collection_layout). 용사 탭과 똑같은 책 (collection_spread · collection_leaf): 전시대를 인쇄하고 무기를 세워 크게,
## 소개 자리에는 이 무기의 스킬 이름, 비교 상대 자리에는 지금 장착한 무기.
extends RefCounted

const Shelf := preload("res://game/app/pages/collection_layout.gd")
const AuraButton := preload("res://game/app/pages/aura_button.gd")
const Spread := preload("res://game/app/pages/collection_spread.gd")
const BookArt := preload("res://game/app/pages/book_art.gd")
## 이름이 읽히는 가장 좁은 카드 폭 (글이 긴 언어는 LONG) · 높이
const CARD_WIDTH := 110.0
const CARD_WIDTH_LONG := 136.0
const CARD_LOW := 92.0
const CARD_USUAL := 100.0
## 세로에서 스킬 이름들이 쓰는 높이 (두 줄)
const NOTE_TALL := 46.0


static func bind(page: WeaponPage) -> void:
	var shelf := page.shelf
	shelf.pool = "weapon"
	shelf.title = "weapon.roster"
	shelf.cards = page.weapon_buttons
	shelf.scroll = page._scroll
	shelf.grid = page._grid
	shelf.refresh = page._sync_cards
	shelf.seek = page._reveal
	shelf.reopen = _open_book.bind(page)
	shelf.bind()
	AuraButton.mount(page)
	page.equip_button.deploy_mark = "equip"
	page.scenery.texture = BookArt.tex(BookArt.NICHE)
	page.scenery.material = shelf.paint
	page.scenery.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	page.art_view.ground = 0.83
	Spread.dye(page._grade, page.level_tag)
	for label: Label in [page.note, page._worn_name]:
		Shelf.ink(label)
	page.note.resized.connect(page._fit_note)
	Spread.chip(page._return)
	page._worn_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.mask.scale = Vector2.ONE * 0.69
	ShopSkin.pin(page.mask, 3, 1, 55, 53, Rect2())
	ShopSkin.pin(page._worn_name, 42, 0, -12, 0)


static func seat(page: WeaponPage) -> void:
	var id := page._viewing
	if not page.source.has(id):
		return
	var level := Enhance.level("weapon", id)
	page.level_tag.visible = Profile.has("weapon", id) and level > 0
	page.level_tag.text = T.t("enhance.level", [level])
	page._info._title.text = WeaponPage.weapon_name(id)
	page.note.text = " · ".join(HeroSkills.of(page.source[id], level).map(func(skill: Dictionary) -> String: return HeroSkills.skill_name(str(skill["id"]))))
	Spread.headline(page.shelf, page.wide, page._crest, page._grade, page.level_tag, page.note)
	page._fit_note()
	page._return.visible = id != page._worn
	page._worn_name.text = T.t("collection.compare", [page._enhanced_name(page._worn)])
	page._info._fit(page._worn_name, 21)


static func fit(page: WeaponPage) -> void:
	_open_book(page)
	seat(page)


static func _open_book(page: WeaponPage) -> void:
	var high := Spread.BIO_LINE if page.wide else NOTE_TALL
	page.note.autowrap_mode = TextServer.AUTOWRAP_OFF if page.wide else TextServer.AUTOWRAP_WORD_SMART
	Spread.lay(page.shelf, page.wide, func(_width: float) -> float: return high, page._return)


static func fit_roster(page: WeaponPage) -> void:
	var least := CARD_WIDTH_LONG if page.long_names else CARD_WIDTH
	var look := Spread.roster(page._scroll.size, page.weapon_buttons.size(), CARD_LOW, least, Vector2(least, CARD_USUAL))
	if page.shelf.more != null:
		page.shelf.more.visible = page.shelf.expanded or not bool(look["all"])
	page._grid.columns = int(look["columns"])
	for card: WeaponPage.WeaponCard in page.weapon_buttons.values():
		card.custom_minimum_size.y = float(look["height"])
