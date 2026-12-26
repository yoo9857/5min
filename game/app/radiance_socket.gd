## 신의 축복에서 고르는 축복 하나: 날개 달린 금테(손그림) 안에 끼워진 것이 보이고, 찬 만큼 불이 돈다.
## 자리가 넓으면 옆에, 좁으면(세로 화면) 아래에 이름과 단계가 놓인다
extends Button

const Album := preload("res://game/app/pages/collection_album.gd")
const Ink := preload("res://game/app/radiance_ink.gd")
const BEZEL := preload("res://art/skills/special/frame.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const RING := preload("res://game/ui/radiance_ring.gdshader")
## 불이 번지는 네모의 한 변 (금테의 배수) · 금테의 바깥 · 안쪽 반지름과 가운데 (그림의 배수)
const BLAZE := 2.1
const EDGE := 0.455
const HOLE := 0.35
const MIDDLE := Vector2(0.5, 0.515)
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
var _lift := 0.0
var _beat := 1.0
## 창이 열릴 때 불씨가 닿으면 나타난다 (0 아직 ~ 1 다)
var _veil := 1.0
var _here := 1.0
var _waiting := false
var _t := 0.0
var _fire := ShaderMaterial.new()
var _blaze := ColorRect.new()


func _init(p_slot: Dictionary) -> void:
	slot = p_slot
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
	add_child(_blaze)
	resized.connect(_seat_fire)


## 이름이 옆에 놓이나 (가로 화면)
func beside() -> bool:
	return size.x > size.y * 1.7


## 금테가 놓이는 네모
func _bezel() -> Rect2:
	if beside():
		var tall := minf(size.y * 1.04, 134.0)
		return Rect2(-6.0, (size.y - tall) * 0.5, tall, tall)
	var side := minf(size.x * (0.94 if size.x > 120.0 else 0.85), size.y - 24.0)
	return Rect2((size.x - side) * 0.5, 0.0, side, side)


func _seat_fire() -> void:
	var box := _bezel()
	_blaze.size = box.size * BLAZE
	_blaze.position = box.position + box.size * MIDDLE - _blaze.size * 0.5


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


func recede(left: float) -> void:
	modulate.a = left
	_veil = left


func _stand() -> void:
	pivot_offset = _bezel().get_center()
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
		_fire.set_shader_parameter("force", _veil * (0.42 + 0.48 * _lift + 0.5 * pow(1.0 - _beat, 2.0)))
		_fire.set_shader_parameter("flame_tall", 0.24 + 0.34 * _lift)
	if step > 0 or ready_up or _beat < 1.0 or _lift > 0.01:
		queue_redraw()


## 빛줄기가 나가는 자리 (이 칸의 부모 안)
func heart() -> Vector2:
	var box := _bezel()
	return position + box.position + box.size * MIDDLE


func _light(at: Vector2, wide: float, ink: Color, share: float) -> void:
	draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false, Color(ink, share))


func _draw() -> void:
	var box := _bezel()
	var side := box.size.x
	var at := box.position + box.size * MIDDLE
	var ink := tone()
	var grow := (0.95 if is_pressed() else 1.0) * ((0.95 if beside() else 0.86) + (0.05 if beside() else 0.14) * _lift + 0.12 * pow(1.0 - _beat, 2.0))
	var r := side * HOLE * grow
	if beside():
		_draw_plate(at)
	if _lift > 0.01:
		_light(at, side * 1.75, GOLD, 0.42 * _lift)
	if _beat < 1.0:
		_light(at, side * (1.4 + 2.2 * _beat), ink.lightened(0.25), 0.85 * pow(1.0 - _beat, 2.0) * Calm.light())
	draw_circle(at, r + 2.0, Color("0a1226"), true, -1.0, true)
	if step > 0:
		_light(at + Vector2(0.0, r * 0.35), r * 2.1, ink, 0.55)
	_draw_item(at, r)
	var dull := Color(0.66, 0.71, 0.88).lerp(Color.WHITE, 1.0 if step > 0 else 0.75 * _lift)
	draw_texture_rect(BEZEL, Rect2(at - Vector2.ONE * side * grow * 0.5 * Vector2(1.0, MIDDLE.y * 2.0), Vector2.ONE * side * grow), false, dull)
	_draw_runners(at, side * 0.415 * grow, ink)
	if ready_up:
		var dot := at + Vector2(0.70, -0.70) * side * 0.47
		_light(dot, side * 0.5 * (1.0 + 0.18 * sin(_t * 4.0)), DOT, 0.7)
		draw_circle(dot, side * 0.068 + 2.5, Color("ffebbb"), true, -1.0, true)
		draw_circle(dot, side * 0.068, DOT, true, -1.0, true)
	_draw_words(box)


## 이름이 놓이는 판: 고른 것은 밝은 남색 물감, 나머지는 어둠에 잠긴다
func _draw_plate(at: Vector2) -> void:
	var r := Rect2(at.x, size.y * 0.13, size.x - at.x, size.y * 0.74)
	var tint := Color(0.42, 0.46, 0.60, 0.78).lerp(Color(1.18, 1.18, 1.18), _lift)
	if is_hovered() and not chosen:
		tint = tint.lightened(0.22)
	Album.piece(self, Album.TAB, r, Vector2(108, 60), r.size.y / Album.TAB.get_height(), tint)


func _draw_words(box: Rect2) -> void:
	var words := T.t(Radiance.title_key(slot))
	var ink := Color("fff1c9") if chosen else Color("c9d3ea")
	if not beside():
		var tint := Ink.GOLD if chosen else Color("aeb9d6")
		var font := get_theme_font("font")
		var lines: Array[String] = [words]
		if words.contains(" ") and Ink.wide(font, words, 17) > size.x - 4.0:
			lines = Ink.halves(font, words, 16)
		for i: int in lines.size():
			var high := 26.0 if lines.size() == 1 else 17.0
			Ink.line(self, lines[i], Rect2(2, size.y - high * (lines.size() - i) + (0.0 if lines.size() == 1 else 5.0), size.x - 4, high), 16 if lines.size() > 1 else 23 if chosen else 20, tint, 0.5, 6)
		if Radiance.most(slot) > 1:
			_draw_pips(Vector2(size.x * 0.5, box.end.y - 6.0), 8.0)
		return
	var left := box.end.x + 6.0
	var room := size.x - left - 32.0
	Ink.line(self, words, Rect2(left, size.y * 0.5 - 34.0, room, 36), 27, ink)
	if Radiance.most(slot) > 1:
		_draw_pips(Vector2(left + 32.0, size.y * 0.5 + 19.0), 9.5)
	else:
		Ink.line(self, T.t("radiance.on" if step > 0 else "radiance.off"), Rect2(left, size.y * 0.5 + 4.0, room, 28), 20, Ink.GOLD if step > 0 else Ink.DIM)


func _draw_item(at: Vector2, r: float) -> void:
	if _picture == null:
		return
	var dim := Color.WHITE if step > 0 or chosen else Color(0.66, 0.70, 0.84)
	if str(slot["kind"]) == Radiance.WINGS:
		draw_texture_rect(_picture, Rect2(at - Vector2.ONE * r * 0.90, Vector2.ONE * r * 1.80), false, dim)
	else:
		Ink.disc(self, _picture, at, r + 1.0, dim, 0.80 if str(slot["id"]) == Aura.STRIKE else 1.0)


## 도는 불씨: 찬 단계만큼 테두리를 달린다
func _draw_runners(at: Vector2, r: float, ink: Color) -> void:
	for i: int in step:
		var way := Vector2.from_angle(_t * 1.5 + TAU * i / step)
		for tail: int in 5:
			_light(at + way.rotated(-0.13 * tail) * r, r * (0.44 - 0.06 * tail), ink.lightened(0.35 - 0.06 * tail), 0.95 - 0.17 * tail)


func _draw_pips(at: Vector2, gem: float) -> void:
	for i: int in Radiance.most(slot):
		var spot := at + Vector2((i - (Radiance.most(slot) - 1) * 0.5) * gem * 2.7, 0.0)
		var on := i < step
		if on:
			_light(spot, gem * 4.2, TONES[mini(i, 2)], 0.8)
		for layer: Array in [[gem * 1.3, Color("2a1608")], [gem * 1.05, GOLD if on else Color("62708f")], [gem * 0.72, TONES[mini(i, 2)].lightened(0.35) if on else Color("0b1430")]]:
			var k: float = layer[0]
			draw_colored_polygon(PackedVector2Array([spot + Vector2(0, -k), spot + Vector2(k, 0), spot + Vector2(0, k), spot + Vector2(-k, 0)]), layer[1])
