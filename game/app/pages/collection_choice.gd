## 책 위의 탭 · 거르기 · 드롭박스 칸: 고른 것 = 남색 물감, 나머지 = 잉크 선만.
extends Button

const Album := preload("res://game/app/pages/collection_album.gd")
const GOLD := Color("ffd582")
const LIGHT := Color("fff6c8")
const TIGHT := 124.0
## 세로 화면의 가장 좁은 칸: 아이콘을 더 줄이고 글자가 도장과 테두리에 닿지 않게
const SLIM := 108.0

var _key := ""
var _sort := false
var _on := false
var _label: Label
## 가로에서 쓰는 폭의 비율 (정렬 단추는 조금 넓다)
var _ratio := 0.0


func setup(key: String, sort_menu := false) -> void:
	_key = key
	_sort = sort_menu
	ClickFx.sounds(self, "paper_open" if _sort else "pen_tick")
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state: String in ["normal", "pressed", "hover", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	accessibility_name = T.t(key)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_label = ShopSkin.text(T.t(key), 22, Album.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_label.add_theme_constant_override("outline_size", 0)
	ShopSkin.place(self, _label, 9 if _sort else 51, 1, -36 if _sort else -14, -2)
	ShopSkin.fit(_label, 22, 17 if _sort else 13)
	resized.connect(_seat)


func sort_caption(key: String) -> void:
	_label.text = T.t(key)
	accessibility_name = _label.text
	var font := _label.get_theme_font("font")
	var px := 22
	px = FitText.size(font, _label.text, px, 17, _label.size.x)
	_label.add_theme_font_size_override("font_size", px)


func highlight(on: bool) -> void:
	_on = on
	_label.add_theme_color_override("font_color", LIGHT if on else Album.INK)
	queue_redraw()


## 줄의 폭을 정한 비율대로(false) · 글자 길이만큼(true, 세로의 좁은 줄) 나눈다
func share(by_words: bool) -> void:
	if _ratio <= 0.0:
		_ratio = size_flags_stretch_ratio
	var words := _label.get_theme_font("font").get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	size_flags_stretch_ratio = (words + 52.0) / 100.0 if by_words else _ratio


## 단추가 좁으면(4:3 화면의 긴 영어) 아이콘을 줄여 글자 자리를 낸다
func _seat() -> void:
	if not _sort:
		_label.offset_left = 36 if size.x < SLIM else 38 if size.x < TIGHT else 51
		_label.offset_right = -13 if size.x < SLIM else -9 if size.x < TIGHT else -14


func _draw() -> void:
	if size.x < 60 or size.y < 35:
		return
	var down := get_draw_mode() == BaseButton.DRAW_PRESSED
	Album.strip(self, Rect2(0, 1 if down else 0, size.x, size.y), _on, is_hovered())
	if _sort:
		_triangle(Vector2(size.x - 23, size.y * 0.5 - 4), 6.5, GOLD if _on else Album.FAINT)
		return
	var side := minf(size.y - 13.0, 23.0 if size.x < SLIM else 26.0 if size.x < TIGHT else 34.0)
	Album.emblem(self, _key, Rect2(10 if size.x < TIGHT else 15, (size.y - side) * 0.5, side, side))


func _triangle(center: Vector2, r: float, tone: Color) -> void:
	draw_colored_polygon(PackedVector2Array([center - Vector2(r, 0), center + Vector2(r, 0), center + Vector2(0, r)]), tone)
