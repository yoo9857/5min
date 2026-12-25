## 신의 축복 한 칸: 금테 안에 끼워진 것이 보이고, 찬 만큼 불이 돈다. 창의 무대 옆(큰 칸)과 용사 · 무기 탭의 진입칸(작은 칸)이 같이 쓴다
extends Button

const Row := preload("res://game/app/aura_row.gd")
const GLOW := preload("res://art/gacha/spark_dot.png")
const RING := preload("res://game/ui/radiance_ring.gdshader")
## 불이 번지는 네모의 한 변 (칸의 배수) · 칸 테두리의 반지름 (칸의 배수)
const BLAZE := 2.1
const EDGE := 0.44
const TONES: Array[Color] = [Color("ff9a45"), Color("ffcf5c"), Color("ff6a3a")]
const FEATHER := Color("ffe08a")
const EMPTY := Color("7f93bd")
const GOLD := Color("e8b45c")
const DOT := Color("ed3759")

var slot: Dictionary
var step := 0
var chosen := false
var ready_up := false
var _picture: Texture2D
var _named := false
var _lift := 0.0
var _beat := 1.0
## 창이 열릴 때 불씨가 닿으면 나타난다 (0 아직 ~ 1 다)
var _here := 1.0
var _waiting := false
var _t := 0.0
var _fire := ShaderMaterial.new()
var _blaze := ColorRect.new()


## named = 칸 아래에 이름을 적는다 (큰 칸)
func _init(p_slot: Dictionary, side: float, named := false) -> void:
	slot = p_slot
	_named = named
	custom_minimum_size = Vector2(side, side + (24.0 if named else 0.0))
	size = custom_minimum_size
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_t = float(str(slot["id"]).hash() % 100) * 0.1
	_fire.shader = RING
	_fire.set_shader_parameter("ring_at", EDGE / BLAZE * 2.0)
	_blaze.material = _fire
	_blaze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blaze.show_behind_parent = true
	_blaze.size = Vector2.ONE * side * BLAZE
	_blaze.position = Vector2.ONE * side * (1.0 - BLAZE) * 0.5
	add_child(_blaze)


func tell(pair: Dictionary, on := false) -> void:
	var was := step
	step = Radiance.level(slot, pair)
	ready_up = Radiance.ready(slot, pair)
	_picture = Radiance.picture(slot, pair)
	chosen = on
	if step > was and is_visible_in_tree():
		_beat = 0.0
	_blaze.visible = step > 0
	_fire.set_shader_parameter("grade", 2.0 if str(slot["kind"]) == Radiance.WINGS else float(step))
	accessibility_name = "%s, %s" % [T.t(Radiance.title_key(slot)), T.t("aura.step", [step]) if Radiance.most(slot) > 1 else T.t("radiance.on" if step > 0 else "radiance.off")]
	tooltip_text = accessibility_name
	queue_redraw()


## 창이 열릴 때: 불씨가 올 때까지 숨어 있는다
func wait() -> void:
	_waiting = true
	_here = 0.0
	_stand()


## 불씨가 닿았다: 튀어나오며 켜진다
func arrive() -> void:
	_waiting = false
	if step > 0:
		_beat = 0.0


func _stand() -> void:
	pivot_offset = Vector2.ONE * size.x * 0.5
	var back := _here - 1.0
	scale = Vector2.ONE * (0.4 + 0.6 * (1.0 + back * back * (2.9 * back + 1.9)))
	modulate.a = minf(1.0, _here * 6.0)


func tone() -> Color:
	if step <= 0:
		return EMPTY
	return FEATHER if str(slot["kind"]) == Radiance.WINGS else TONES[clampi(step, 1, TONES.size()) - 1]


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	if _here < 1.0 and not _waiting:
		_here = minf(1.0, _here + delta / 0.34)
		_stand()
	_beat = minf(1.0, _beat + delta / 0.8)
	_lift = lerpf(_lift, 1.0 if chosen else 0.0, 1.0 - exp(-12.0 * delta))
	if step > 0:
		_fire.set_shader_parameter("clock", _t)
		_fire.set_shader_parameter("beat", pow(1.0 - _beat, 2.0) * Calm.light())
		_fire.set_shader_parameter("force", 0.42 + 0.48 * _lift + 0.5 * pow(1.0 - _beat, 2.0))
		_fire.set_shader_parameter("flame_tall", (0.30 + 0.38 * _lift) if _named else 0.30)
	if step > 0 or ready_up or _beat < 1.0 or _lift > 0.01:
		queue_redraw()


## 빛줄기가 나가는 자리 (이 칸의 부모 안)
func heart() -> Vector2:
	return position + Vector2(size.x * 0.5, size.x * 0.5)


func _light(at: Vector2, wide: float, ink: Color, share: float) -> void:
	draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false, Color(ink, share))


func _draw() -> void:
	var side := size.x
	var at := Vector2.ONE * side * 0.5
	var ink := tone()
	var press := 0.94 if is_pressed() else 1.0
	var r := side * 0.40 * press * (1.0 + 0.05 * _lift + 0.10 * pow(1.0 - _beat, 2.0))
	if step <= 0 and _lift > 0.01:
		_light(at, side * 1.9, GOLD, 0.40 * _lift)
	if _beat < 1.0:
		_light(at, side * (1.4 + 2.2 * _beat), ink.lightened(0.25), 0.85 * pow(1.0 - _beat, 2.0) * Calm.light())
	for ring: Array in [[r + side * 0.075, Color(0.0, 0.0, 0.04, 0.62)], [r + side * 0.055, Color("5c3512")], [r + side * 0.035, GOLD if step > 0 or chosen else Color("8d7a5c")], [r, Color("0a1226")]]:
		draw_circle(at, float(ring[0]), ring[1], true, -1.0, true)
	if step > 0:
		_light(at + Vector2(0.0, r * 0.35), r * 2.1, ink, 0.55)
	_draw_item(at, r)
	_draw_runners(at, r + side * 0.045, ink)
	if _lift > 0.01:
		draw_arc(at, r + side * 0.095, 0.0, TAU, 48, Color("fff1c9", 0.85 * _lift), maxf(1.5, side * 0.022), true)
	if Radiance.most(slot) > 1:
		_draw_pips(at + Vector2(0.0, r + side * 0.035))
	if ready_up:
		var dot := at + Vector2(r * 0.78, -r * 0.78)
		_light(dot, side * 0.5 * (1.0 + 0.18 * sin(_t * 4.0)), DOT, 0.7)
		draw_circle(dot, side * 0.085 + 2.0, Color("ffebbb"), true, -1.0, true)
		draw_circle(dot, side * 0.085, DOT, true, -1.0, true)
	if _named:
		_word(T.t(Radiance.title_key(slot)), Vector2(side * 0.5, side + 12.0), Color("fff1c9") if chosen else Color("c9d3ea"))


func _draw_item(at: Vector2, r: float) -> void:
	if _picture == null:
		draw_line(at - Vector2(r * 0.3, 0), at + Vector2(r * 0.3, 0), EMPTY, 2.0, true)
		draw_line(at - Vector2(0, r * 0.3), at + Vector2(0, r * 0.3), EMPTY, 2.0, true)
		return
	var dim := Color.WHITE if step > 0 or chosen else Color(0.66, 0.70, 0.84)
	if str(slot["kind"]) == Radiance.WINGS:
		draw_texture_rect(_picture, Rect2(at - Vector2.ONE * r * 0.86, Vector2.ONE * r * 1.72), false, dim)
	else:
		Row.disc(self, _picture, at, r - 1.0, dim, Row.trim(str(slot["id"])))


## 도는 불씨: 찬 단계만큼 테두리를 달린다
func _draw_runners(at: Vector2, r: float, ink: Color) -> void:
	for i: int in step:
		var way := Vector2.from_angle(_t * 1.5 + TAU * i / step)
		for tail: int in 5:
			_light(at + way.rotated(-0.13 * tail) * r, size.x * (0.20 - 0.028 * tail), ink.lightened(0.35 - 0.06 * tail), 0.95 - 0.17 * tail)


func _draw_pips(at: Vector2) -> void:
	var gem := size.x * 0.072
	for i: int in Radiance.most(slot):
		var spot := at + Vector2((i - (Radiance.most(slot) - 1) * 0.5) * gem * 2.5, 0.0)
		var on := i < step
		for layer: Array in [[gem * 1.3, Color("2a1608")], [gem * 1.05, GOLD if on else Color("62708f")], [gem * 0.72, TONES[mini(i, 2)].lightened(0.35) if on else Color("0b1430")]]:
			var k: float = layer[0]
			draw_colored_polygon(PackedVector2Array([spot + Vector2(0, -k), spot + Vector2(k, 0), spot + Vector2(0, k), spot + Vector2(-k, 0)]), layer[1])


func _word(words: String, middle: Vector2, ink: Color) -> void:
	var font := get_theme_font("font")
	var px := 19
	while px > 12 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x + 22.0:
		px -= 1
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2(roundf(middle.x - wide * 0.5), roundf(middle.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5))
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0.06, 0.03, 0.08, 0.9))
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
