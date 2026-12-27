## 용사 · 무기 도감이 함께 쓰는 틀: 책 한 권에 인쇄한 그림 · 능력치 · 단추 · 도감. 화면을 돌려도 같은 부품의 자리만 옮긴다.
## 가로 = 펼친 책 (collection_spread), 세로 = 그 책의 오른쪽 한 쪽 (collection_leaf). 가로의 좌표는 wide_page 가 키우기 전 값.
extends RefCounted

const LobbyButton := preload("res://game/ui/lobby_button.gd")
const Detail := preload("res://game/app/pages/collection_detail.gd")
const Crest := preload("res://game/app/pages/collection_crest.gd")
const Album := preload("res://game/app/pages/collection_album.gd")
const CARD_GAP := 8.0
const INK := UiTheme.PAPER_TEXT

var page: Control
var column: VBoxContainer
var detail: Control
var info: Detail
var head: Control
## 여기서 만들어 두고 페이지가 채운다: 그림이 걸리는 칸, 거르기 단추 줄, 행동 단추 줄
var holder := Control.new()
var filters := HBoxContainer.new()
var controls := BoxContainer.new()
## [신의 축복] 큰 단추 (용사 · 무기 탭, aura_button)
var aura: Button
var buttons: Array[Button] = []
## 화면 전체에 깔린 책 · 도감의 제목과 모은 수
var album := Album.new()
var heading := Label.new()
var tally := "":
	set(value):
		tally = value
		_entitle()
## 도감을 장 전체에 펼쳤나 (두 줄에 다 안 들어갈 때) · 그 단추
var expanded := false
var more: Button
## 원화를 책에 인쇄하는 물감 · 도감의 작은 삽화를 인쇄하는 물감
var paint := Album.ink_plate(34.0, 30.0)
var speck := Album.ink_plate(3.5, 4.5)
## 소개 글의 높이 (한 줄 / 두 줄 / 세로의 세 줄)
var story := 27.0
## 책이 도감을 다루는 데 쓰는 것: 풀 이름, 카드 (id → 단추), 스크롤 · 칸, 제목 키, 다시 그리기 · 고른 카드로 가기 · 다시 펴기
var pool := "character"
var cards: Dictionary
var scroll: ScrollContainer
var grid: GridContainer
var title := "collection.roster"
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
	filters.add_theme_constant_override("separation", 5)
	controls.add_theme_constant_override("separation", 12)
	for action: Control in [heading, filters]:
		action.mouse_filter = Control.MOUSE_FILTER_IGNORE


## 부품이 다 만들어진 뒤 한 번: 책을 깔고 모두 종이에 인쇄한 모습으로. 상세 칸은 도감 위를 덮으므로 입력을 흘려보낸다 (가로채면 도감이 안 눌리고 안 밀린다)
func bind() -> void:
	Album.BookArt.open()
	page.add_child(album)
	page.move_child(album, column.get_index())
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_color_override("font_color", Album.INK)
	heading.add_theme_constant_override("outline_size", 0)
	heading.add_theme_font_size_override("font_size", 26)
	heading.clip_text = true
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.resized.connect(info._fit.bind(heading, 26))
	head.add_child(heading)
	head.add_child(filters)
	column.add_theme_constant_override("separation", 8)
	Album.dress_bar(scroll.get_v_scroll_bar())
	speck.set_shader_parameter("spread", 90.0)
	Album.keep_range(scroll, grid)
	for action: LobbyButton in buttons:
		action.paper = true
	_entitle()


func _entitle() -> void:
	heading.text = "%s   %s" % [T.t(title), tally]
	if info != null:
		info._fit(heading, 26)


## 화면을 돌리면 펼쳤던 도감을 접고 모든 등급으로
func fold() -> void:
	expanded = false
	if only_grade != "":
		only_grade = ""
		refresh.call()


## 종이 위의 글은 갈색 잉크로
static func ink(label: Label) -> void:
	label.add_theme_color_override("font_color", INK)
	label.add_theme_constant_override("outline_size", 0)


## 거르기 줄의 칸 폭: 세로는 좁아서 글자 길이대로 나눈다
func share_filters() -> void:
	for tab: Node in filters.get_children():
		if tab.has_method("share"):
			tab.call("share", not page.wide)


## 펼친 도감을 접는다. 접을 것이 없었으면 거짓
func shut_roster() -> bool:
	if not expanded:
		return false
	more.pressed.emit()
	return true
