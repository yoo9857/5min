## 용 등장 장면의 화면 효과 (RaidCurtain 의 띠 밑): 일식 앞을 나는 실루엣, 급강하의 바람결, 착지의 돌 조각 · 불티 · 한 컷 정지, 포효의 물결.
## 길이는 시안의 화면 px (가로 720 기준)로 적고 unit 배율로 화면 길이가 된다. RaidCinema 가 값을 넣고 refresh() 를 부른다.
## 비행 실루엣 묶음(art/raid/flight.png · flight.json)은 tools/art/dragon_entry.py 가 만든다. 비행이 끝나면 놓는다.
class_name RaidEntryFx
extends Control

const FLIGHT_META := "res://art/raid/flight.json"
const FLIGHT_SHEET := "res://art/raid/flight.png"
const DOT := preload("res://art/gacha/spark_dot.png")
const DESIGN := Vector2(720, 1280)
const GRAVITY := 2940.0
const CHIP_DRAG := 4.2
const STONE := Color("362539")
const EDGE := Color("cf8262")
const WAVE := Color("ffe2a7")
const WAVE_AT: Array[float] = [0.0, 0.21, 0.46]
const WAVE_SEC := 0.55

class Bit:
	var born := 0.0
	var life := 1.0
	var at := Vector2.ZERO
	var push := Vector2.ZERO
	var size := 1.0
	var sway := 0.0
	var ember := false

## 화면 px / 시안 px
var unit := 1.0
## 용이 딛는 자리와 입 (화면)
var ground := Vector2.ZERO
var mouth := Vector2.ZERO
## 용의 시간. 음수면 착지 장면이 아니다.
var seconds := -1.0
var wind := 0.0
var roar_from := INF
var breath := 0.0
var _origins := PackedVector2Array()
var _bits: Array[Bit] = []
var _shape := Control.new()
var _ink := ShaderMaterial.new()
var _cut := ColorRect.new()
var _stamp := ShaderMaterial.new()
var _flight := {}
var _sheet: Texture2D
var _sample := PackedFloat32Array()
var _cell := -1
var _flying := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.shader = preload("res://game/battle/raid_silhouette.gdshader")
	_shape.material = _ink
	_shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shape.draw.connect(_paint_shape)
	add_child(_shape)
	_stamp.shader = preload("res://game/battle/raid_impact.gdshader")
	_cut.material = _stamp
	_cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cut.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cut.hide()
	add_child(_cut)


func load_flight() -> void:
	_flight = JSON.parse_string(FileAccess.get_file_as_string(FLIGHT_META))
	_sheet = load(FLIGHT_SHEET) as Texture2D
	_ink.set_shader_parameter("spread", float(_flight.spread))


func drop_flight() -> void:
	if _sheet == null:
		return
	_flight = {}
	_sheet = null
	_flying = false
	_shape.queue_redraw()


## 첫 착지와 다음 발 구르기는 발톱 간격도 힘도 다르다. 접지 정지가 풀리기 전에는 파편을 꺼내지 않는다.
func plan(cuts: Dictionary, paws: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	_burst(rng, float(cuts.impact), paws.x, 24, 1.0)
	_burst(rng, float(cuts.ready), paws.y, 10, 0.64)
	roar_from = float(cuts.r_start)
	_burst(rng, roar_from + 0.07, paws.y, 12, 0.76, true)


func _burst(rng: RandomNumberGenerator, born: float, paw: float, count: int, force: float, gust := false) -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in count:
			var bit := Bit.new()
			bit.born = born + rng.randf_range(0.002, 0.24 if gust else 0.055)
			bit.ember = gust or i % 3 != 0
			bit.at = Vector2(side * (paw + rng.randf_range(-38.0, 38.0) * force), rng.randf_range(-2.0, 9.0))
			bit.sway = rng.randf_range(0.0, TAU)
			var outward := side * (-0.48 if not gust and i % 5 == 0 else 1.0)
			if bit.ember:
				bit.push = Vector2(outward * rng.randf_range(150, 890), -rng.randf_range(65, 670)) * force
				bit.size = rng.randf_range(1.15, 2.65) * force
				bit.life = rng.randf_range(0.46, 1.14)
			else:
				bit.push = Vector2(outward * rng.randf_range(152, 330), -rng.randf_range(230, 684)) * force
				bit.size = rng.randf_range(2.3, 5.8) * force
				bit.life = -2.0 * bit.push.y / GRAVITY * 1.27
			_bits.append(bit)


## 비행 시각 at 의 실루엣. 길 밖이면 숨긴다.
func fly(at: float) -> void:
	if _flight.is_empty():
		return
	var track: Array = _flight.track
	var step := (at - float(_flight.first)) * float(_flight.hz)
	if step < 0.0 or step > track.size() - 1.0:
		if _flying:
			_flying = false
			_shape.queue_redraw()
		return
	var i := mini(int(step), track.size() - 2)
	var a: Array = track[i]
	var b: Array = track[i + 1]
	var k := step - i
	_sample = PackedFloat32Array([lerpf(float(a[0]), float(b[0]), k), lerpf(float(a[1]), float(b[1]), k), lerpf(float(a[2]), float(b[2]), k),
			float(a[3]), lerpf(float(a[5]), float(b[5]), k)])
	_cell = int(a[4])
	_flying = true
	var big := _sample[4]
	var lunge := at >= float(_flight.turn)
	_ink.set_shader_parameter("haze", clampf((170.0 - big) / 260.0, 0.0, 0.30))
	_ink.set_shader_parameter("tone", 1.0 + 0.7 * smoothstep(200.0, 700.0, big) - (0.9 if lunge else 0.0))
	_ink.set_shader_parameter("soft", 1.6 if lunge and at - float(_flight.turn) < 0.05 else 0.0)
	_shape.queue_redraw()


func _paint_shape() -> void:
	if not _flying:
		return
	var frame: Array = _flight.frames[_cell]
	var cell := Vector2(float(_flight.cell[0]), float(_flight.cell[1]))
	var cols := int(_flight.cols)
	var region := Rect2(Vector2(_cell % cols, _cell / cols) * cell, cell)
	var grow := _sample[2] * unit / float(frame[0])
	_shape.draw_set_transform(place(Vector2(_sample[0], _sample[1])), _sample[3], Vector2.ONE * grow)
	_shape.draw_texture_rect_region(_sheet, Rect2(-Vector2(float(frame[1]), float(frame[2])), cell), region)


## 시안 화면의 자리 → 지금 화면 (가운데를 맞춘다).
func place(design: Vector2) -> Vector2:
	return size * 0.5 + (design - DESIGN * 0.5) * unit


## 접지의 한 컷과 번쩍임. 셋 다 0 이면 화면을 읽지 않는다.
func strike(press: float, dim: float, lines: float, flash: float) -> void:
	_cut.visible = press > 0.0 or lines > 0.0 or flash > 0.0 or dim < 1.0
	if not _cut.visible:
		return
	_stamp.set_shader_parameter("press", press)
	_stamp.set_shader_parameter("dim", dim)
	_stamp.set_shader_parameter("lines", lines)
	_stamp.set_shader_parameter("flash", flash)
	_stamp.set_shader_parameter("focus", ground - Vector2(0, 40.0 * unit))
	_stamp.set_shader_parameter("extent", size)
	_stamp.set_shader_parameter("reach", 250.0 * unit)


## 이미 입을 떠난 파동과 불티는 고개를 돌려도 발사 당시의 위치에서 퍼진다.
func refresh() -> void:
	while _origins.size() < WAVE_AT.size() and seconds >= roar_from + WAVE_AT[_origins.size()]:
		_origins.append((mouth - ground) / unit)
	queue_redraw()


func _draw() -> void:
	if wind > 0.0:
		_gusts()
	if seconds < 0.0:
		return
	for bit: Bit in _bits:
		var age := seconds - bit.born
		if age < 0.0 or age > bit.life:
			continue
		if bit.ember:
			_ember(bit, age)
		else:
			_chip(bit, age)
	if breath > 0.0:
		var span := Vector2.ONE * (148.0 + 23.0 * sin(23.0 * seconds)) * unit
		draw_texture_rect(DOT, Rect2(mouth - span * 0.5, span), false, Color(1.0, 0.37, 0.06, 0.64 * breath))
	for i: int in _origins.size():
		var u := (seconds - roar_from - WAVE_AT[i]) / WAVE_SEC
		if u < 0.0 or u > 1.0:
			continue
		_wave(ground + _origins[i] * unit, u, i)


## 눈과 입이 보이도록 물결은 좌우로 갈라지며 옅어진다. 불티는 입을 떠난 뒤 위로 휜다.
func _wave(origin: Vector2, u: float, index: int) -> void:
	var radius := 73.0 + 534.0 * (1.0 - pow(1.0 - u, 2.0))
	var alpha := (0.62 - index * 0.11) * smoothstep(0.0, 0.075, u) * pow(1.0 - u, 1.75)
	var path := PackedVector2Array()
	var colors := PackedColorArray()
	for k: int in 33:
		var angle := lerpf(-1.49, 1.49, k / 32.0)
		path.append(Vector2.from_angle(angle) * radius * Vector2(1.0, 0.86))
		colors.append(Color(WAVE, alpha * cos(angle)))
	for side: float in [-1.0, 1.0]:
		draw_set_transform(origin, 0.0, Vector2(side, 1.0) * unit)
		draw_polyline_colors(path, colors, lerpf(6.0, 1.2, u), true)
	draw_set_transform(origin, 0.0, Vector2.ONE * unit)
	for i: int in 16:
		var seed := i + index * 16
		var age := u - fmod(seed * 0.38, 0.15)
		if age <= 0.0:
			continue
		var speed := 115.0 + 293.0 * fmod(0.75488 * seed, 1.0)
		var push := Vector2(speed * (-1.0 if i % 2 == 0 else 1.0), -212.0 + 367.0 * fmod(0.61 * seed, 1.0))
		var p := push * age - Vector2(0, 119 * age * age)
		var trail := (push - Vector2(0, 238 * age)) * 0.038
		var light := smoothstep(0.0, 0.21, age) * (1.0 - smoothstep(0.35, 1.0, u))
		draw_line(p - trail, p, Color(1.0, 0.35, 0.035, 0.70 * light), 3.8, true)
		draw_line(p - trail * 0.66, p, Color(1.0, 0.93, 0.58, light), 1.9, true)
	draw_set_transform(Vector2.ZERO)


## 같은 바람결이 급강하 방향을 따라 내려온다. 매 프레임 다른 자리에 반짝이지 않는다.
func _gusts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 11:
		var x := rng.randf_range(30.0, 690.0)
		var tall := rng.randf_range(370.0, 740.0)
		var wide := rng.randf_range(8.0, 30.0)
		var speed := rng.randf_range(1730.0, 2910.0)
		var y := fposmod(seconds * speed + rng.randf_range(0.0, 2100.0), 2100.0) - 410.0
		var spot := place(Vector2(x, y))
		var span := Vector2(wide, tall) * unit
		draw_texture_rect(DOT, Rect2(spot - span * 0.5, span), false, Color(1, 0.92, 0.77, 0.30 * wind))


## 돌은 한 차례 짧게 튄다. 두 번째 포물선은 첫 번째의 27% 속도로 시작하며 바닥 밑으로 꺼지지 않는다.
func _chip(bit: Bit, age: float) -> void:
	var down := -2.0 * bit.push.y / GRAVITY
	var bounce := maxf(0.0, age - down)
	var t := age if age <= down else bounce
	var dy := (bit.push.y * (1.0 if age <= down else 0.27) + 0.5 * GRAVITY * t) * t
	var dx := bit.push.x * (1.0 - exp(-CHIP_DRAG * (minf(age, down) + 0.48 * bounce))) / CHIP_DRAG
	var c := ground + (bit.at + Vector2(dx, dy + 14.0 * age)) * unit
	var u := age / bit.life
	var alpha := smoothstep(0.0, 0.024, age) * (1.0 - smoothstep(0.78, 1.0, u))
	var spin := (age - 0.58 * bounce) * signf(bit.push.x) * (19.0 - bit.size)
	var x := Vector2.from_angle(bit.sway + spin) * bit.size * unit
	var y := x.orthogonal() * (0.62 + 0.18 * sin(spin * 1.4))
	var heat := 1.0 - smoothstep(0.0, 0.81, u)
	var dark := Color(STONE.lerp(EDGE, 0.39 * heat), alpha)
	var rim := Color(EDGE.lerp(WAVE, heat), alpha)
	draw_polygon(PackedVector2Array([c - x, c - y - 0.16 * x, c + x, c + y + 0.47 * x]), PackedColorArray([dark, rim, dark, dark]))


## 불티는 짧게 꼬리를 남기며 바깥으로 튀었다가, 속도가 줄어든 뒤 뜨거운 공기를 타고 오른다.
func _ember(bit: Bit, age: float) -> void:
	var u := age / bit.life
	var drag := exp(-age * 5.4)
	var p := bit.at + bit.push * (1.0 - drag) / 5.4
	p += Vector2(15.0 * sin(age * 6.0 + bit.sway) * u, -78.0 * age)
	var c := ground + p * unit
	var s := bit.size * unit
	var alpha := smoothstep(0.0, 0.018, age) * (1.0 - smoothstep(0.08, 1.0, u))
	var halo := Vector2.ONE * s * 7.0
	draw_texture_rect(DOT, Rect2(c - halo * 0.5, halo), false, Color(1.0, 0.35, 0.035, alpha))
	var tail := (bit.push * drag + Vector2.UP * 78.0) * minf(0.024, age) * unit
	draw_line(c - tail, c, Color(1.0, 0.43, 0.065, alpha * 0.68), s * 1.7, true)
	draw_line(c - tail * 0.56, c, Color(1.0, 0.91, 0.55, alpha), s, true)
