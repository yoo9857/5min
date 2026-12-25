## 펼친 책 (가로 화면) — 용사 · 무기 도감이 똑같이 쓰는 배치. 왼쪽 장은 통째로 고른 것의 그림 (화면에서 가장 큰 것 = 주인공).
## 오른쪽 장은 위에서 아래로 누구인가(봉인 · 이름 · 소개) → 얼마나 센가(두 단) → 무엇을 할까(강화 · 출전/장착) → 다른 것들.
## 도감이 두 줄에 다 안 들어가면 [펼치기]로 오른쪽 장 전체를 쓰고, 등급 봉인으로 걸러 본다.
extends RefCounted

const Shelf := preload("res://game/app/pages/collection_layout.gd")
const Album := preload("res://game/app/pages/collection_album.gd")
const Blessing := preload("res://game/app/pages/aura_button.gd")
## 그림의 세로 비 (2:3 전체). 덜 긴 화면에서 폭이 모자라면 이만큼까지는 옆을 조금 잘라 키운다
const ART := 1.5
const ART_CROP := 1.07
## 오른쪽 장이 꼭 쓰는 폭 · 이보다 넓으면 남는 폭의 일부를 그림 둘레의 여백으로
const RIGHT_LEAST := 600.0
const RIGHT_EASY := 760.0
## 오른쪽 장의 줄: 소개의 위 · 한 줄 높이, 탭 아래 능력치 네 줄, 단추, 가름줄, 도감 머리, [펼치기] 폭, 등급 단추
const BIO_TOP := 47.0
const BIO_LINE := 27.0
const ROWS := 198.0
const ACTION := 68.0
const RULE := 30.0
const HEAD := 44.0
const MORE := 58.0
const SIEVE := 42.0
## 이름 앞의 봉인 · 봉인과 글 사이
const SEAL := 76.0
const SEAL_GAP := 12.0
## 왼쪽 장에 인쇄한 그림: 왼쪽 위 자리 · 아래 여백 · 접힌 선까지
const PLATE := Vector2(40.0, 20.0)
const PLATE_FOOT := 42.0
const SPINE := 13.0
## 탭 줄: 두 탭의 폭 · 비교 상대의 폭 (좁은 화면, 넓은 화면)
const TABS := Vector2(238.0, 300.0)
const RIVAL := Vector2(158.0, 186.0)


## 왼쪽 장에 그림 자리를 잡고 접힌 선을 정한다 → (오른쪽 장의 왼쪽 끝, 폭)
static func leaves(shelf: Shelf) -> Vector2:
	var page := shelf.page
	var sheet := Vector2(PLATE.x, page.size.y - PLATE.y - (Blessing.foot() if shelf.aura != null else PLATE_FOOT))
	var most := page.size.x - Album.RIGHT - RIGHT_LEAST - Album.INNER - SPINE - PLATE.x
	var art := Vector2(minf(sheet.y / ART * ART_CROP, most), 0)
	art.y = minf(sheet.y, art.x * ART * ART_CROP)
	var air := maxf(0.0, (most - art.x - (RIGHT_EASY - RIGHT_LEAST)) * 0.3)
	shelf.album.fold = PLATE.x + art.x + air + SPINE
	var left := shelf.album.fold + Album.INNER
	shelf.detail.custom_minimum_size = Vector2.ZERO
	ShopSkin.pin(shelf.detail, Album.OUTER, Album.TOP, -Album.RIGHT, -Album.BOTTOM)
	var spot := Rect2(Vector2(PLATE.x + air * 0.6, PLATE.y + (sheet.y - art.y) * 0.5), art)
	var corner := Vector2(Album.OUTER, Album.TOP)
	ShopSkin.pin(shelf.holder, spot.position.x - corner.x, spot.position.y - corner.y, spot.end.x - corner.x, spot.end.y - corner.y, Rect2())
	if shelf.aura != null:
		Blessing.seat(shelf, Rect2(spot.position - corner, spot.size))
	shelf.album.picture = spot
	shelf.paint.set_shader_parameter("extent", art)
	shelf.paint.set_shader_parameter("fold_shade", 0.0 if air > 8.0 else 0.5)
	return Vector2(left, page.size.x - Album.RIGHT - left)


## 오른쪽 장의 줄들. story = 소개 글 높이, gear = 탭과 비교 상대 사이에 놓는 것 (용사의 장착 무기)
static func lines(shelf: Shelf, span: Vector2, story: float, rival: Control, gear: Control = null) -> void:
	shelf.story = story
	var inside := span.x - Album.OUTER
	var tabs := BIO_TOP + story + 12.0
	var end := tabs + ROWS + 4.0
	ShopSkin.pin(shelf.info, inside, 0, 0, end, Rect2(0, 0, 1, 0))
	var ease_in := clampf((span.y - RIGHT_LEAST) / (RIGHT_EASY - RIGHT_LEAST), 0.0, 1.0)
	var switch := lerpf(TABS.x, TABS.y, ease_in)
	var rival_wide := lerpf(RIVAL.x, RIVAL.y, ease_in)
	shelf.info.lay_open(tabs, switch)
	if gear != null:
		ShopSkin.pin(gear, switch + 16, tabs + 6, -rival_wide - 10, tabs + 40, Rect2(0, 0, 1, 0))
	else:
		rival_wide = minf(rival_wide * 1.35, span.y - switch - 16)
	ShopSkin.pin(rival, -rival_wide, tabs + 4, 0, tabs + 42, Rect2(1, 0, 0, 0))
	ShopSkin.pin(shelf.info._summary, -rival_wide, tabs + 6, 0, tabs + 40, Rect2(1, 0, 0, 0))
	ShopSkin.pin(shelf.controls, inside - 4, end + 10, 4, end + 10 + ACTION, Rect2(0, 0, 1, 0))
	shelf.controls.add_theme_constant_override("separation", 12)
	for action: Button in shelf.buttons:
		action.custom_minimum_size.y = ACTION
	var below := Album.TOP + end + 10.0 + ACTION
	shelf.info.visible = not shelf.expanded
	shelf.controls.visible = not shelf.expanded
	shelf.album.divider = Vector3.ZERO if shelf.expanded else Vector3(span.x, below + RULE * 0.5, span.x + span.y)
	shelf.album.queue_redraw()
	ShopSkin.pin(shelf.column, span.x, Album.TOP if shelf.expanded else below + RULE, -Album.RIGHT, -Album.BOTTOM)
	shelf.column.add_theme_constant_override("separation", 8)
	shelf.head.custom_minimum_size.y = HEAD
	shelf.heading.clip_text = true
	shelf.heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shelf.heading.text = "%s   %s" % [T.t(shelf.title), shelf.count.text]
	_more(shelf)
	_sieve(shelf)
	ShopSkin.pin(shelf.heading, 2, 0, -MORE - 12, 0, Rect2(0, 0, 0.42, 1))
	if not shelf.heading.has_meta("fits"):
		shelf.heading.set_meta("fits", true)
		shelf.heading.resized.connect(shelf.info._fit.bind(shelf.heading, 26))
	shelf.info._fit(shelf.heading, 26)
	ShopSkin.pin(shelf.filters, 0, 1, 0, -1, Rect2(0.42, 0, 0.58, 1))


## 이름 줄: 큰 봉인이 앞에서 이름과 소개 두 줄을 묶고, 강화 단계는 이름 바로 뒤 남색 표, 등급은 소개 앞에 제 색으로. aside = 오른쪽 끝 단추들의 폭
static func headline(shelf: Shelf, crest: Shelf.Crest, grade: Label, level: Label, note: Label, aside := 0.0) -> void:
	var title := shelf.info._title
	var start := SEAL + SEAL_GAP
	crest.look = Shelf.Crest.Look.SEAL
	ShopSkin.pin(crest, -2, 0, SEAL - 2, SEAL, Rect2())
	level.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	level.add_theme_stylebox_override("normal", Album.label_box(Album.TAG, 17, 17))
	level.add_theme_font_size_override("font_size", 21)
	level.add_theme_color_override("font_color", Color("ffe9a8"))
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var tag := ceilf(_width(level, level.text)) + 38.0 if level.visible else 0.0
	ShopSkin.pin(title, start, -7, -aside - tag - 12.0, 47, Rect2(0, 0, 1, 0))
	shelf.info._fit(title, Shelf.Detail.TITLE_OPEN)
	var reach := start + minf(title.size.x, _width(title, title.text))
	ShopSkin.pin(level, reach + 11.0, 7, reach + 11.0 + tag, 40, Rect2())
	grade.add_theme_constant_override("outline_size", 0)
	grade.add_theme_color_override("font_color", (Album.TONES[crest.rarity] as Color).darkened(0.3))
	grade.add_theme_font_size_override("font_size", 20)
	var word := ceilf(_width(grade, grade.text)) + 2.0
	ShopSkin.pin(grade, start + 2.0, BIO_TOP, start + 2.0 + word, BIO_TOP + BIO_LINE, Rect2())
	note.vertical_alignment = VERTICAL_ALIGNMENT_TOP if shelf.story > BIO_LINE else VERTICAL_ALIGNMENT_CENTER
	ShopSkin.pin(note, start + word + 14.0, BIO_TOP, 0, BIO_TOP + shelf.story, Rect2(0, 0, 1, 0))


static func _width(label: Label, text: String) -> float:
	return label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x


## 비교 상대 단추의 판: 잉크 선 (세로 화면의 판은 페이지가 정한다)
static func chip(shelf: Shelf, b: Button, on: bool, tall: Callable) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new() if on else tall.call(state) as StyleBox)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if on else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	if not b.has_meta("printed"):
		b.set_meta("printed", true)
		b.draw.connect(func() -> void:
			if shelf.album.visible:
				Album.strip(b, Rect2(Vector2.ZERO, b.size), false, b.is_hovered()))


## 도감이 두 줄에 다 못 들어갈 때만 나오는 단추: 오른쪽 장 전체에 펼친다. 고르거나 다시 누르면 접힌다
static func _more(shelf: Shelf) -> void:
	if shelf.more == null:
		shelf.more = Button.new()
		shelf.more.focus_mode = Control.FOCUS_NONE
		ClickFx.sounds(shelf.more, "paper_open")
		shelf.more.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		shelf.more.accessibility_name = T.t("collection.all")
		for state: String in ["normal", "hover", "pressed"]:
			shelf.more.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		shelf.more.pressed.connect(func() -> void: expand(shelf, not shelf.expanded))
		shelf.more.draw.connect(func() -> void: Album.arrow(shelf.more, not shelf.expanded))
		shelf.head.add_child(shelf.more)
	ShopSkin.pin(shelf.more, -MORE - 8, 1, -8, -1, Rect2(0.42, 0, 0, 1))


static func expand(shelf: Shelf, on: bool) -> void:
	if shelf.expanded == on:
		return
	shelf.expanded = on
	sift(shelf, "")
	if shelf.album.visible:
		shelf.reopen.call()
		shelf.more.queue_redraw()
		shelf.seek.call_deferred()


## 펼친 도감의 등급 단추: 누르면 그 등급만, 다시 누르면 모두. 수십 개여도 두 번이면 찾는다
static func _sieve(shelf: Shelf) -> void:
	if shelf.sieve == null and shelf.expanded:
		shelf.sieve = HBoxContainer.new()
		shelf.sieve.add_theme_constant_override("separation", 10)
		shelf.column.add_child(shelf.sieve)
		shelf.column.move_child(shelf.sieve, shelf.head.get_index() + 1)
		for grade: String in Album.TONES:
			var count := shelf.cards.keys().filter(func(id: String) -> bool: return Enhance.rarity(shelf.pool, id) == grade).size()
			if count > 0:
				shelf.sieve.add_child(_grade_button(shelf, grade, count))
	if shelf.sieve != null:
		shelf.sieve.visible = shelf.expanded


static func _grade_button(shelf: Shelf, grade: String, count: int) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = SIEVE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.accessibility_name = TowerPage.rarity_name(grade)
	b.set_meta("grade", grade)
	ClickFx.sounds(b, "pen_tick")
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var word := ShopSkin.text("%s  %d" % [TowerPage.rarity_name(grade), count], 20, Album.INK, HORIZONTAL_ALIGNMENT_CENTER)
	word.add_theme_constant_override("outline_size", 0)
	ShopSkin.fit(word, 20, 14)
	ShopSkin.place(b, word, 48, 0, -12, 0)
	b.draw.connect(func() -> void:
		var on := shelf.only_grade == grade
		word.add_theme_color_override("font_color", Color("ffe9b8") if on else Album.INK)
		Album.strip(b, Rect2(Vector2.ZERO, b.size), on, b.is_hovered())
		Album.seal(b, Rect2(15, 5, SIEVE - 10, SIEVE - 10), grade))
	b.pressed.connect(func() -> void: sift(shelf, "" if shelf.only_grade == grade else grade))
	return b


static func sift(shelf: Shelf, grade: String) -> void:
	if shelf.only_grade == grade:
		return
	shelf.only_grade = grade
	shelf.refresh.call()
	shelf.grid.queue_redraw()
	shelf.scroll.scroll_vertical = 0
	for b: Button in shelf.sieve.get_children():
		b.queue_redraw()


## 모두 한눈에 들어오는 열 수 가운데 카드가 가장 큰 것. 읽을 수 없을 만큼 작아져야 한다면 (all = false)
## 읽히는 크기(usual)를 지키고, 마지막 줄을 걸쳐 보여 더 있다는 것을 알린다. low · least = 가장 낮은 높이 · 가장 좁은 폭
static func roster(room: Vector2, count: int, low: float, least: float, usual: Vector2) -> Dictionary:
	var gap := Shelf.CARD_GAP
	var best := { "columns": 0, "height": 0.0, "area": 0.0, "all": true }
	for columns: int in range(4, 15):
		var rows := ceili(float(count) / columns)
		var wide := (room.x - gap * (columns - 1)) / columns
		var high := minf(floorf((room.y - gap * (rows - 1)) / rows), wide * 1.42)
		if high < low or wide < least or wide > high * 1.9:
			continue
		if wide * high > float(best["area"]):
			best = { "columns": columns, "height": high, "area": wide * high, "all": true }
	if int(best["columns"]) > 0:
		return best
	var shown := maxf(1.4, roundf((room.y + gap) / (usual.y + gap) - 0.4) + 0.4)
	return { "columns": maxi(3, floori((room.x + gap) / (usual.x + gap))), "height": floorf((room.y + gap) / shown) - gap, "all": false }
