## 「수련원 공책」 창 (설정 → 언어 · 지원): 수업을 순서대로 한 장씩 넘겨 본다. 위의 번호 줄이 차례이자 어디까지 배웠는지 — 어느 장이든 눌러 볼 수 있다.
## 처음 열면 다음에 배울 장이 펼쳐진다.
class_name GuideSheet
extends ColorRect

## [해 보기] 를 눌렀다
signal tried(id: String)

const Opt := preload("res://game/ui/option_skin.gd")
const BUTTON_HEIGHT := 70.0
const PICTURE := Vector2(560, 237)
const BODY_HEIGHT := 128.0
const MARK := 50.0
const GOLD := Color("ffd873")

var page := 0
var marks: Array[Button] = []
var back_button: Button
var next_button: Button
var again_button: Button
var try_button: Button
var scene := LessonScene.new(PICTURE)
var _title: Label
var _state: Label
var _body: Label


func _ready() -> void:
	var outer := Opt.mount(self, "settings", T.t("guide.name"))
	outer.add_theme_constant_override("separation", 12)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 7)
	outer.add_child(line)
	for i: int in Guide.order().size():
		var mark := Button.new()
		mark.custom_minimum_size = Vector2(MARK, MARK)
		mark.focus_mode = Control.FOCUS_NONE
		mark.add_theme_font_size_override("font_size", 23)
		mark.pressed.connect(func() -> void:
			Sfx.play("click")
			turn_to(i))
		line.add_child(mark)
		marks.append(mark)
	outer.add_child(scene)
	_title = Opt.ink("", 31, true)
	outer.add_child(_title)
	_state = Opt.ink("", 21, true)
	outer.add_child(_state)
	_body = Opt.ink("", 25)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.y = BODY_HEIGHT
	_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	outer.add_child(_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	outer.add_child(row)
	back_button = _button("guide.back", func() -> void: turn_to(page - 1))
	try_button = _button("guide.try", func() -> void: tried.emit(str(Guide.order()[page])), true)
	next_button = _button("guide.forward", func() -> void: turn_to(page + 1))
	row.add_child(back_button)
	row.add_child(try_button)
	row.add_child(next_button)
	again_button = _button("guide.again", func() -> void:
		Guide.start_over()
		turn_to(0)
		again_button.text = T.t("guide.again_done"))
	outer.add_child(again_button)


func _button(key: String, act: Callable, bright := false) -> Button:
	var button := Opt.action(T.t(key), BUTTON_HEIGHT, bright)
	button.pressed.connect(func() -> void:
		Sfx.play("click")
		act.call())
	return button


## 다음에 배울 장을 편다 (다 배웠으면 첫 장)
func open() -> void:
	show()
	again_button.text = T.t("guide.again")
	var at := Guide.order().find_custom(func(id: String) -> bool: return not Guide.learned(id))
	turn_to(maxi(at, 0))


func turn_to(at: int) -> void:
	var order := Guide.order()
	page = clampi(at, 0, order.size() - 1)
	var id: String = order[page]
	scene.play(id)
	_title.text = "%d. %s" % [page + 1, Guide.title(id)]
	_body.text = Guide.page(id)
	_state.text = _state_of(id)
	_state.add_theme_color_override("font_color", Color("8ff0a4") if Guide.learned(id) else GOLD if Guide.reached(id) else Color("a9b6d6"))
	back_button.disabled = page == 0
	next_button.disabled = page == order.size() - 1
	try_button.visible = Guide.battles_left(id) == 0 and page > 0
	for button: Button in [back_button, next_button]:
		button.modulate.a = 0.45 if button.disabled else 1.0
	for i: int in marks.size():
		_paint(marks[i], i, Guide.learned(order[i]), i == page)


func _state_of(id: String) -> String:
	if Guide.learned(id):
		return T.t("guide.state.done")
	var left := Guide.battles_left(id)
	if left < 0:
		return T.t("guide.state.battle")
	return T.t("guide.state.soon", [left]) if left > 0 else T.t("guide.state.now") if Guide.reached(id) else T.t("guide.state.wait")


## 번호 동그라미: 배운 장 = 초록 ✓, 펼친 장 = 금테, 나머지 = 남색
func _paint(mark: Button, at: int, done: bool, on: bool) -> void:
	mark.text = "✓" if done and not on else str(at + 1)
	var fill := Color("2f8a5a") if done else Color("23407c")
	var box := UiTheme.box(fill.lightened(0.12) if on else fill, GOLD if on else Color("5b78b5"), 4 if on else 2, 0, int(MARK * 0.5))
	for state: String in ["normal", "hover", "pressed", "focus"]:
		mark.add_theme_stylebox_override(state, box)
	for tone: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		mark.add_theme_color_override(tone, Color.WHITE)
