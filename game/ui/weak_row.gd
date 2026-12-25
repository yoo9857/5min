## "약점" 과 그 적을 이기는 속성 메달들 한 줄 (보스 체력 줄 · 스테이지 카드).
class_name WeakRow
extends HBoxContainer

## 눌렀다 (listen 을 부른 줄만). 그 적의 속성
signal asked(element: String)

const FONT := 17
## 이름까지 적을 때 메달 짝 사이
const PAIR_GAP := 6.0
## 손가락으로 누르기 쉽게 줄 둘레로 넓히는 폭
const REACH := 10.0

## 앞말("약점")의 글자 크기 · 칸 너비: 다른 줄과 세로로 맞출 때 (column)
var _font := FONT
var _word_room := 0.0
## 메달 옆에 속성 이름도 적는다 (자리가 넉넉한 곳)
var named := false
var _px := 26.0
var _shown := ""
var _element := ""


func _init(px := 26.0, at_end := false) -> void:
	_px = px
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 2)
	alignment = BoxContainer.ALIGNMENT_END if at_end else BoxContainer.ALIGNMENT_BEGIN


## 앞말을 정해진 너비의 칸에 넣는다 → 메달이 위 · 아래 줄의 값과 같은 자리에서 시작한다
func column(room: float, font: int) -> void:
	if is_equal_approx(room, _word_room) and font == _font:
		return
	_word_room = room
	_font = font
	if get_child_count() > 0:
		_set_word(get_child(0) as Label)


func _set_word(word: Label) -> void:
	word.add_theme_font_size_override("font_size", _font)
	word.custom_minimum_size.x = _word_room
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _word_room > 0.0 else HORIZONTAL_ALIGNMENT_CENTER


## 누르면 속성표를 여는 줄로 만든다
func listen(open: Callable) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	asked.connect(open)


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, Vector2(get_combined_minimum_size().x, size.y)).grow(REACH).has_point(point)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _element != "":
		accept_event()
		Sfx.play("click")
		asked.emit(_element)


## foe = 몬스터 정의 (GameDB.foe_def). 속성이 없으면 비운다
func of(foe: Dictionary) -> void:
	var element := str(foe.get("element", ""))
	var now := element + TranslationServer.get_locale() + str(named)
	if now == _shown:
		return
	_shown = now
	_element = element
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	var weak := Affinity.losses(element)
	if weak.is_empty():
		return
	var word := UiTheme.label(T.t("element.weak"), FONT, Color("e4d8c4"))
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_set_word(word)
	add_child(word)
	for id: String in weak:
		if named and id != weak[0]:
			var gap := Control.new()
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gap.custom_minimum_size.x = PAIR_GAP
			add_child(gap)
		var medal := ElementMedal.new(id, _px)
		medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(medal)
		if named:
			var called := UiTheme.label(Affinity.name_of(id), _font, Affinity.color(id).lightened(0.45))
			called.mouse_filter = Control.MOUSE_FILTER_IGNORE
			called.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			add_child(called)
