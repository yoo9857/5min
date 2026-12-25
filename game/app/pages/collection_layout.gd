## 용사 · 무기 도감이 함께 쓰는 배치. 세로 = 위 상세 → 가운데 도감 → 아래 행동.
## 가로 = 펼친 책 (collection_spread). 두 배치는 같은 부품을 옮겨 쓴다. 가로의 좌표는 wide_page 가 키우기 전 값.
extends RefCounted

const Artwork := preload("res://game/app/pages/collection_art.gd")
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const Detail := preload("res://game/app/pages/collection_detail.gd")
const Choice := preload("res://game/app/pages/collection_choice.gd")
const Crest := preload("res://game/app/pages/collection_crest.gd")
const Album := preload("res://game/app/pages/collection_album.gd")
const CARD_GAP := 8.0
const INK := UiTheme.PAPER_TEXT

var page: Control
var column: VBoxContainer
var detail: Control
var info: Detail
var head: Control
## 여기서 만들어 두고 페이지가 채운다: 그림이 걸리는 칸, 도감 이름표, 거르기 단추 줄, 행동 단추 줄
var holder := Control.new()
var plaque := Control.new()
var filters := HBoxContainer.new()
var controls := BoxContainer.new()
## 날개 단추 (캐릭터 탭, 가진 날개가 있을 때만)
var wings: Button
## 오로라 단추 (용사 · 무기 탭, aura_button)
var aura: Button
## 그 옆의 용의 발톱 · 비늘
var purse: DragonPurse
## 그림 칸의 오른쪽 가장자리를 종이에 녹이는 띠
var seam: TextureRect
var blend := 30.0
var buttons: Array[Button] = []
## 세로에서 상세 칸의 가장 큰 높이
var tallest := 515.0
## 가로에서 화면 전체에 펼친 책 (있으면). panels = 책이 대신하는 종이 · 금테, heading = 왼쪽 장의 제목
var album: Album
var panels: Array[Control] = []
var heading: Label
## 도감을 오른쪽 장 전체에 펼쳤나 (용사가 많아 두 줄에 다 안 들어갈 때, character_layout) · 그 단추
var expanded := false
## 원화를 책에 인쇄하는 물감 (가로)
var paint: ShaderMaterial
## 도감의 작은 삽화를 인쇄하는 물감
var speck: ShaderMaterial
## 펼친 책에서 소개 글의 높이 (한 줄 / 두 줄)
var story := 27.0
var more: Button
## 펼친 책이 도감을 다루는 데 쓰는 것: 풀 이름, 카드 (id → 단추), 스크롤 · 칸, 제목 키 · 모은 수, 다시 그리기 · 고른 카드로 가기 · 다시 펴기
var pool := "character"
var cards: Dictionary
var scroll: ScrollContainer
var grid: GridContainer
var title := "collection.roster"
var count: Label
var refresh: Callable
var seek: Callable
var reopen: Callable
## 용사가 바뀔 때 글과 그림이 자리를 잡는 움직임
var swap: Tween
## 펼친 도감의 등급 고르기 (비었으면 모든 등급)
var sieve: HBoxContainer
var only_grade := ""


func _init() -> void:
	holder.clip_contents = true
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filters.add_theme_constant_override("separation", 5)
	controls.add_theme_constant_override("separation", 10)


## 책에서는 상세 칸이 오른쪽 장 전체를 덮으므로 입력을 흘려보낸다 (가로채면 도감이 안 눌리고 안 밀린다)
func arrange(on: bool) -> void:
	if on:
		Album.BookArt.open()
	detail.reparent(page if on else column as Control, false)
	controls.reparent(detail if on else column as Control, false)
	controls.vertical = false
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP
	if scroll != null:
		Album.dress_bar(scroll.get_v_scroll_bar(), on)
	expanded = false
	for part: Control in [more, sieve]:
		if part != null:
			part.hide()
	if only_grade != "":
		only_grade = ""
		refresh.call()
	info.show()
	controls.show()
	info.roomy = on
	if album != null:
		for box: Control in controls.get_children():
			if box is LoadoutBox:
				(box as LoadoutBox).print_price(on)
		album.visible = on
		heading.visible = on
		plaque.visible = not on
		for old: Control in panels:
			old.visible = not on
		for i: int in filters.get_child_count():
			(filters.get_child(i) as Choice).paper = on
		info.darken(on)
		for tab: Choice in info._tabs:
			tab.paper = on
		for glyph: Detail.Glyph in info._glyphs:
			glyph.inked = on
		for action: Button in buttons:
			(action as LobbyButton).paper = on
	if on:
		page.move_child(detail, column.get_index() + 1)
		return
	column.move_child(detail, 0)
	ShopSkin.pin(holder, 12, 12, 12, -12, Rect2(0, 0, 0.47, 1))
	Artwork.follow_edge(seam, holder, blend)
	ShopSkin.pin(info, 17, 21, -31, -19, Rect2(0.47, 0, 0.53, 1))
	ShopSkin.pin(filters, 314, 2, 0, -1)
	ShopSkin.pin(plaque, 0, 0, 307, 0, Rect2(0, 0, 0, 1))
	ShopSkin.pin(column, 16, 12, -16, -11)


## 등급: 세로 = 그림 왼쪽 위에 거는 깃발 (line = 깃발 안에서 글자의 옆 여백 · 위 · 아래), 책 = 이름 앞의 봉인과 소개 앞의 글자 (collection_spread.headline)
func hang(crest: Crest, grade: Label, home: Control, spot: Rect2, line: Vector3, on: bool) -> void:
	crest.reparent(info if on else home, false)
	grade.reparent((info as Control) if on else (crest as Control), false)
	grade.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if on else HORIZONTAL_ALIGNMENT_CENTER
	if not on:
		crest.look = Crest.Look.BANNER
		ShopSkin.pin(crest, spot.position.x, spot.position.y, spot.end.x, spot.end.y, Rect2())
		ShopSkin.pin(grade, line.x, line.y, -line.x, line.z, Rect2(0, 0, 1, 0))


## 세로 화면의 이름 줄: 이름과 그 끝의 강화 단계
func seat(grade: Label, level: Label = null) -> void:
	info._title.offset_right = -55.0 if level != null and level.visible else 0.0
	grade.add_theme_constant_override("outline_size", 4)
	grade.add_theme_color_override("font_color", ShopSkin.IVORY)
	info._fit(grade, 19)


## 종이 위의 글은 갈색 잉크로, 어두운 그림 위의 글은 밝게 (세로)
static func ink(label: Label, on: bool, bright: Color, outline: int) -> void:
	label.add_theme_color_override("font_color", INK if on else bright)
	label.add_theme_constant_override("outline_size", 0 if on else outline)


func fit_tall() -> void:
	var compact := page.size.y < 800
	column.offset_top = 8 if compact else 12
	column.offset_bottom = -6 if compact else -11
	column.add_theme_constant_override("separation", 6 if compact else 8)
	head.custom_minimum_size.y = 56 if compact else 62
	detail.custom_minimum_size.y = clampf(page.size.y - 366, 352, 383) if compact else clampf(roundf(page.size.y * 0.45), 386, tallest)
	controls.add_theme_constant_override("separation", 10)
	for action: Button in buttons:
		action.custom_minimum_size.y = 74 if compact else 90
	info.compact_layout(compact)


## 페이지의 맨 뒤에 책을 깔고 도감 제목과 그림을 인쇄할 물감을 마련한다
func bind_album(old_panels: Array[Control]) -> void:
	album = Album.new()
	album.hide()
	page.add_child(album)
	page.move_child(album, column.get_index())
	ShopSkin.pin(album, 0, 0, 0, 0)
	panels = old_panels
	panels.append(seam)
	heading = Label.new()
	heading.hide()
	heading.add_theme_color_override("font_color", Album.INK)
	heading.add_theme_constant_override("outline_size", 0)
	heading.add_theme_font_size_override("font_size", 28)
	head.add_child(heading)
	paint = Album.ink_plate(34.0, 30.0)
