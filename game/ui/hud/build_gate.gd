## 건설 터 왼쪽의 문: 누르면 일반 ↔ 특별 타워 묶음을 바꾼다. 명판에 지나가면 만날 묶음의 이름이 적힌다. 문의 빛은 build_yard.gd 가 그린다.
extends Button

const COPY := preload("res://game/ui/hud/build_copy.gd")
const Yard := preload("res://game/ui/hud/build_yard.gd")
var title: Label
var _k := 0.5


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	set_meta(ClickFx.KEEP_SCALE, true)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	title = HudKit.plain("", 16, Color("fff5de"))
	title.add_theme_constant_override("line_spacing", 0)
	add_child(title)


## 이 단추의 왼쪽 위 = 원화의 Yard.GATE.position
func fit(k: float) -> void:
	_k = k
	position = Yard.GATE.position * k + Vector2(0.0, Yard.HEAD * k)
	size = Yard.GATE.size * k
	_letter()


func lead(special: bool) -> void:
	title.text = COPY.swap(special)
	accessibility_name = title.text.replace("\n", " ")
	_letter()


func _letter() -> void:
	var px := roundi(Yard.TEXT * _k)
	var room := (Yard.PLAQUE.x - 44.0) * _k
	var font := title.get_theme_font("font")
	while px > HudKit.MIN_FONT and font.get_multiline_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	title.add_theme_font_size_override("font_size", px)
	title.size = Yard.PLAQUE * _k
	title.position = _mid() - title.size * 0.5
	queue_redraw()


func _mid() -> Vector2:
	return (Vector2(Yard.GATE_PLAQUE, Yard.PLAQUE_Y) - Yard.GATE.position) * _k


func _draw() -> void:
	Yard.plate(self, _mid(), _k, "navy", Color(0.86, 0.86, 0.92) if button_pressed else Color.WHITE)
