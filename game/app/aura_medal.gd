## 오로라 창의 메달: 1 · 2 · 3단계 = 동 · 은 · 금 월계관 안에 그 단계의 불이 소용돌이치는 유리 구슬, 「지금」 = 용사 얼굴. 누르면 무대의 용사가 입어 본다
extends Button

const Row := preload("res://game/app/aura_row.gd")
const FIRE := preload("res://game/ui/aura_orb.gdshader")
const CRESTS := [preload("res://art/ui/battle/crest_bronze.png"), preload("res://art/ui/battle/crest_silver.png"), preload("res://art/ui/battle/crest_gold.png")]
const GLOW := preload("res://art/gacha/spark_dot.png")
const TONES: Array[Color] = [Color("ff9a45"), Color("ffcf5c"), Color("ff6a3a")]
const GOLD := Color("f5cc7e")
const NIGHT := Color("0a1226")
## 그림 안에서 구슬의 가운데와 지름, 방패 글자의 자리 (그림 한 변의 배수)
const EYE := Vector2(0.5, 0.455)
const EYE_WIDE := 0.63
const SHIELD := Vector2(0.5, 0.845)

var step := 0
## 이 단계에 닿았나 (용사나 무기 가운데 하나라도)
var reached := false
var chosen := false
var face: Texture2D
var _orb: ColorRect
var _fire: ShaderMaterial
var _lift := 0.0
var _stamp := 1.0


func _init(p_step: int, side: Vector2) -> void:
	step = p_step
	custom_minimum_size = side
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_meta("no_click_fx", true)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	if step == 0:
		return
	_fire = ShaderMaterial.new()
	_fire.shader = FIRE
	_fire.set_shader_parameter("grade", float(step))
	_orb = ColorRect.new()
	_orb.material = _fire
	_orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_orb.show_behind_parent = true
	add_child(_orb)


## 새로 닿은 순간: 도장처럼 내려앉는다
func stamp() -> void:
	_stamp = 0.0


func tell(on: bool, lit: bool) -> void:
	chosen = on
	reached = lit
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_stamp = minf(1.0, _stamp + delta / 0.42)
	_lift = lerpf(_lift, 1.0 if chosen else 0.0, 1.0 - exp(-12.0 * delta))
	if _fire != null:
		_fire.set_shader_parameter("clock", Time.get_ticks_msec() * 0.001 + step * 7.0)
		_fire.set_shader_parameter("strength", 1.15 if reached or chosen else 0.72)
	queue_redraw()


func _side() -> float:
	var land := 1.0 + 0.55 * pow(1.0 - _stamp, 3.0) - 0.05 * sin(_stamp * PI) * (1.0 - _stamp)
	return minf(size.x, size.y) * (0.88 + 0.12 * _lift) * land * (0.95 if button_pressed or is_pressed() else 1.0)


func _draw() -> void:
	var side := _side()
	var box := Rect2((size - Vector2.ONE * side) * 0.5, Vector2.ONE * side)
	var tone := GOLD if step == 0 else TONES[(step - 1) % TONES.size()]
	if _lift > 0.02:
		draw_texture_rect(GLOW, Rect2(box.get_center() - Vector2.ONE * side * 0.82, Vector2.ONE * side * 1.64), false, Color(tone, 0.55 * _lift))
	var eye := box.position + EYE * side
	if step == 0:
		_portrait(box.get_center(), side * 0.36, tone)
		return
	var wide := side * EYE_WIDE
	_orb.position = eye - Vector2.ONE * wide * 0.5
	_orb.size = Vector2.ONE * wide
	var dim := Color.WHITE if reached else Color(0.66, 0.70, 0.86).lerp(Color.WHITE, _lift * 0.8)
	draw_texture_rect(CRESTS[mini(step, CRESTS.size()) - 1], box, false, dim)
	_word(str(step), box.position + SHIELD * side, roundi(side * 0.19), Color("fff4d2"))


func _portrait(at: Vector2, radius: float, tone: Color) -> void:
	draw_circle(at + Vector2(0, 3), radius + 5.0, Color(0.0, 0.0, 0.05, 0.5), true, -1.0, true)
	draw_circle(at, radius + 4.0, Color("6b3f16"), true, -1.0, true)
	draw_circle(at, radius + 2.5, tone if chosen else Color("b98a4a"), true, -1.0, true)
	draw_circle(at, radius, NIGHT, true, -1.0, true)
	if face != null:
		Row.disc(self, face, at, radius - 0.5, Color.WHITE if chosen else Color(0.82, 0.84, 0.92))
	var words := T.t("aura.now")
	var font := get_theme_font("font")
	var px := 18
	while px > 12 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > radius * 2.2:
		px -= 1
	var plate := Rect2(at + Vector2(-radius * 0.95, radius * 0.62), Vector2(radius * 1.9, 25))
	draw_style_box(UiTheme.box(Color("14223f"), tone, 2, 0, 12), plate)
	_word(words, plate.get_center(), px, Color("fff1c9"))


func _word(words: String, middle: Vector2, px: int, ink: Color) -> void:
	var font := get_theme_font("font")
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2(roundf(middle.x - wide * 0.5), roundf(middle.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5))
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0.06, 0.03, 0.08, 0.85))
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
