## 상점의 가로 배치. 왼쪽 세로 탭 → 대표 상품(원화 크게) → 나머지 상품 순서로 한 화면에 모두 보인다 (세로처럼 아래로 밀지 않는다).
## 세로 배치는 ShopPage 가 만든 자리 그대로이고, 여기서는 같은 부품의 자리만 옮긴다. 좌표는 wide_page 가 키우기 전 값.
extends RefCounted

const Split := preload("res://game/app/pages/wide_split.gd")
const WidePage := preload("res://game/app/wide_page.gd")
const PAD := 14.0
## 세로 탭에서 글자 · 그림과 칸 테두리 사이
const TAB_SIDE := 10.0
const RAIL := 146.0
const GAP := 14.0
const TOP := Rect2(0, 0, 1, 0)
const LOW := Rect2(0, 1, 1, 0)
const MIDDLE := Rect2(0.44, 0.5, 0.56, 0)


static func arrange(page: ShopPage, on: bool) -> void:
	_tabs(page, on)
	for id: String in page._hosts:
		var host: Control = page._hosts[id]
		if on:
			ShopSkin.pin(host, PAD + RAIL + GAP, PAD, -PAD, -PAD)
		else:
			var inset := 0 if id == "gacha" else ShopSkin.SIDE
			ShopSkin.pin(host, inset, ShopPage.TAB_HEIGHT + 6, -inset, -10)
	page.top = PAD if on else ShopPage.TAB_HEIGHT + 6.0
	page.gacha.arrange(on)
	_special(page, on)
	_packages(page, on)
	_currency(page, on)


static func backdrop(page: ShopPage) -> void:
	var sky := TextureRect.new()
	sky.texture = preload("res://art/gacha/summon_bg.jpg")
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.modulate = Color("757ca2")
	ShopSkin.place(page, sky, 0, 0, 0, 0)
	ShopSkin.place(page, ShopSkin.panel(Color("0c1526ac"), Color.TRANSPARENT, 0, 0), 0, 0, 0, 0)


static func cards(parts: Array[Dictionary]) -> Array[Control]:
	var out: Array[Control] = []
	for part: Dictionary in parts:
		out.append(part.card)
	return out


## 칸 크기가 정해진 뒤 단 너비를 맞춘다
static func fit(page: ShopPage) -> void:
	page.splits["special"].arrange(page.wide, 0.42, 430.0, 640.0)
	page.splits["packages"].arrange(page.wide, 0.49, 480.0, 780.0)
	page.splits["currency"].arrange(page.wide, 0.62 if Edition.steam else 0.69, 640.0, 1160.0)


static func _tabs(page: ShopPage, on: bool) -> void:
	if on:
		ShopSkin.pin(page.bar, PAD, PAD, PAD + RAIL, -PAD, Rect2(0, 0, 0, 1))
	else:
		ShopSkin.pin(page.bar, ShopSkin.SIDE, 5, -ShopSkin.SIDE, ShopPage.TAB_HEIGHT - 3, TOP)
	page.bar.queue_redraw()
	for i: int in ShopPage.SECTIONS.size():
		var chip: Button = page._chips[ShopPage.SECTIONS[i]]
		var line: BoxContainer = chip.get_meta("line")
		var icon: TextureRect = chip.get_meta("icon")
		var few: bool = on and page.bar.parts < 3
		var side := 112.0 if few else 74.0 if on else 36.0
		_tab_note(line, ShopPage.SECTIONS[i], few)
		tint_note(chip, ShopPage.SECTIONS[i] == page.section())
		line.vertical = on
		ShopSkin.pin(line, TAB_SIDE if on else 0.0, 0, -TAB_SIDE if on else 0.0, 0)
		line.add_theme_constant_override("separation", 8 if on else 6)
		icon.custom_minimum_size = Vector2(side, side)
		icon.pivot_offset = Vector2(side, side) * 0.5
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if on else Control.SIZE_FILL
		(chip.get_meta("title") as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if on else HORIZONTAL_ALIGNMENT_LEFT
		var span := Edition.section_span(ShopPage.SECTIONS[i], ShopPage.SECTIONS)
		var slot := Rect2(0, span.x, 1, span.y) if on else Rect2(span.x, 0, span.y, 1)
		ShopSkin.pin(chip, 4 if on else 3, 4, -4 if on else -3, -4, slot)


## 탭이 둘뿐인 스팀판은 칸이 길다: 그림을 키우고 무엇이 있는지 한 줄 덧붙인다
static func _tab_note(line: BoxContainer, id: String, on: bool) -> void:
	var note := line.get_node_or_null("note") as Label
	if note == null and on and Edition.has_section(id):
		note = ShopSkin.text(T.t("shop.tab.%s.note" % id), 17, ShopSkin.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		note.name = "note"
		ShopSkin.fit(note, 17, 13)
		line.add_child(note)
	if note != null:
		note.visible = on


## 고른 탭은 금색 판이라 작은 글을 어둡게
static func tint_note(chip: Button, on: bool) -> void:
	var note := (chip.get_meta("line") as BoxContainer).get_node_or_null("note") as Label
	if note != null:
		note.add_theme_color_override("font_color", Color("6b3a16") if on else ShopSkin.MUTED)


## 용사 묶음: 가로에서는 네 사람을 두 줄로 크게, 글과 단추는 왼쪽 아래에 모은다
static func _special(page: ShopPage, on: bool) -> void:
	for part: Dictionary in page.bundles:
		if on:
			ShopSkin.pin(part.title, 28, -190, -28, -138, LOW)
			ShopSkin.pin(part.desc, 29, -136, -28, -102, LOW)
			ShopSkin.pin(part.buy, 26, -92, 346, -20, Rect2(0, 1, 0, 0))
		else:
			ShopSkin.pin(part.title, 24, -105, -282, -51, LOW)
			ShopSkin.pin(part.desc, 25, -53, -274, -15, LOW)
			ShopSkin.pin(part.buy, -256, -91, -19, -19, Rect2(1, 1, 0, 0))


static func _packages(page: ShopPage, on: bool) -> void:
	var grid := page.single_grid
	grid.columns = 1 if on else 2
	for part: Dictionary in page.offers:
		fit_package(page, part)
	for part: Dictionary in page.singles:
		fit_single(page, part)


static func fit_package(page: ShopPage, part: Dictionary) -> void:
	var card: Control = part.card
	var title: Label = part.title
	var list: VBoxContainer = part.list
	var buy: Button = part.buy
	if page.wide:
		ShopSkin.pin(title, 28, -338, -28, -280, LOW)
		ShopSkin.fit_now(title, 46)
		list.alignment = BoxContainer.ALIGNMENT_BEGIN
		list.add_theme_constant_override("separation", 7)
		ShopSkin.pin(list, 30, -272, -214, -104, LOW)
		ShopSkin.pin(buy, 26, -92, 346, -20, Rect2(0, 1, 0, 0))
		return
	var tight := card.size.y < 376
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	ShopSkin.pin(title, 25, 44 if tight else 51, 388, 92 if tight else 114, Rect2())
	ShopSkin.fit_now(title, 38 if tight else 46)
	list.add_theme_constant_override("separation", 4 if tight else 8)
	ShopSkin.pin(list, 29, 92 if tight else 114, 366, -86 if tight else -104, Rect2(0, 0, 0, 1))
	ShopSkin.pin(buy, 23, -82 if tight else -94, 325, -12 if tight else -17, Rect2(0, 1, 0, 0))


## 가로: 그림은 왼쪽, 이름 · 구성 · 단추는 오른쪽 가운데. 세로의 작은 칸에서는 긴 계정 제한 표식과 그림을 좌우로 나눈다.
static func fit_single(page: ShopPage, part: Dictionary) -> void:
	var card: Control = part.card
	var title: Label = part.title
	var art: Control = part.art
	var rows: Array = part.rows
	var buy: Button = part.buy
	if page.wide:
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ShopSkin.pin(art, 14, 48, 0, -18, Rect2(0, 0, 0.44, 1))
		ShopSkin.pin(title, 6, -128, -18, -80, MIDDLE)
		if rows.size() == 1:
			ShopSkin.pin(rows[0], 6, -72, -18, 8, MIDDLE)
		else:
			ShopSkin.pin(rows[0], 6, -70, -18, -34, MIDDLE)
			ShopSkin.pin(rows[1], 6, -30, -18, 6, MIDDLE)
		ShopSkin.pin(buy, -140, 34, 140, 106, Rect2(0.71, 0.5, 0, 0))
		return
	var compact := card.size.y < 355
	ShopSkin.pin(art, card.size.x - 116.0 if compact else 8.0, 12 if compact else 47,
			-14 if compact else -8, -170 if compact else -195)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if compact else HORIZONTAL_ALIGNMENT_CENTER
	ShopSkin.pin(title, 18, -card.size.y + 48.0 if compact else -200.0, -122 if compact else -18, -170 if compact else -158, LOW)
	if rows.size() == 1:
		ShopSkin.pin(rows[0], 20, -157, -20, -88, LOW)
	else:
		ShopSkin.pin(rows[0], 10, -156, -10, -124, LOW)
		ShopSkin.pin(rows[1], 10, -123, -10, -88, LOW)
	ShopSkin.pin(buy, 20, -81, -20, -12, LOW)


## 코인 교환: 세로 = 가로로 긴 줄, 가로 = 그림 옆에 양과 단추를 세운 칸. 보유 보석은 가로에서 위 막대와 같은 화면이라 뺀다 (긴 언어에서 단을 밀어냄)
static func _currency(page: ShopPage, on: bool) -> void:
	page._coin_group.add_theme_constant_override("separation", 12 if on else 5)
	page._balance.visible = not on
	for part: Dictionary in page.coins:
		if on:
			ShopSkin.pin(part.art, 8, 10, 0, -10, Rect2(0, 0, 0.44, 1))
			ShopSkin.pin(part.amount, 4, -58, -14, -12, MIDDLE)
			ShopSkin.pin(part.buy, 0, 0, -16, 66, MIDDLE)
			part.amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			ShopSkin.pin(part.art, 4, 1, 155, -1, Rect2(0, 0, 0, 1))
			ShopSkin.pin(part.amount, 165, 0, -258, 0)
			ShopSkin.pin(part.buy, -236, -33, -12, 33, Rect2(1, 0.5, 0, 0))
			part.amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


## 구매 확인 창은 로비 전체를 덮으므로 페이지와 따로 키운다
static func fit_review(page: ShopPage) -> void:
	var view: Control = page._confirm
	var center := page._center
	var safe := page.safe
	var k := 1.0
	if page.wide and page.mounted:
		k = WidePage.zoom(page.get_parent_control().size)
	page._dialog.zoom = k
	page._dialog.safe_height = float(safe.top) + float(safe.bottom)
	center.scale = Vector2.ONE * k
	if k > 1.0:
		var room := (view.size - Vector2(float(safe.left) + float(safe.right), page._dialog.safe_height)) / k
		ShopSkin.pin(center, safe.left, safe.top, float(safe.left) + room.x, float(safe.top) + room.y, Rect2())
	else:
		ShopSkin.pin(center, safe.left, safe.top, -float(safe.right), -float(safe.bottom))
