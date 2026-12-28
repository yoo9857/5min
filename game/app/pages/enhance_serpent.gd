## 마법진에서 솟는 연기의 용 (+6 ~ +10 의 용사 강화). 그림 한 장을 띄우는 것이 아니라 길 위를 난다:
## 착지하기 전에는 바닥 밑을 빛의 그림자로 돌고 → 진을 뚫고 솟아 용사를 한 바퀴 감고 → 머리 위에서 멈춰 포효하고 → 하늘로 빠져나간다. 몸은 머리가 지나간 길을 그대로 따라간다.
## 길 = 입체의 자리 (x 오른쪽, y 위, z 보는 사람 쪽). z 가 0 보다 크면 용사의 앞을, 작으면 뒤를 지난다. 길이의 단위 = 용사의 키
extends RefCounted

const Background := preload("res://core/background.gd")
const SHADER := preload("res://game/ui/enhance_serpent.gdshader")
const ART := "res://art/fx/rite_serpent.png"
const SHEET := Vector2(1024, 848)
const TILT := 0.30
## 몸의 길이 · 굵기 (반지름) · 마디 수 · 비늘 한 바퀴의 길이
const LONG := 5.7
const THICK := 0.165
const LINKS := 72
const LAP := 0.92
const FUR := 1.55
## 길을 재는 눈금
const STEP := 0.05
## 바닥 밑을 도는 반지름 · 빠르기 (키 / 초)
const SWIM := 1.16
const PACE := 3.4
## 솟아서 멈출 때까지 (초)
const CLIMB := 0.92
## 길의 매듭: 왼쪽 바닥 → 뒤 → 오른쪽 → 발 앞 → 왼쪽 → 머리 위 (여기서 멈춘다) → 하늘
const KNOTS: Array[Vector3] = [Vector3(-1.16, 0.0, 0.0), Vector3(-0.80, 0.02, -0.82), Vector3(0.0, 0.10, -1.08), Vector3(0.78, 0.18, -0.72), Vector3(1.04, 0.25, 0.0), Vector3(0.76, 0.27, 0.70), Vector3(0.0, 0.28, 0.98),
		Vector3(-0.74, 0.42, 0.66), Vector3(-1.02, 0.80, 0.06), Vector3(-0.92, 1.24, -0.20), Vector3(-0.58, 1.60, -0.10), Vector3(-0.12, 1.74, 0.06), Vector3(0.24, 1.66, 0.14), Vector3(0.80, 1.62, 0.10), Vector3(1.30, 1.95, 0.0), Vector3(1.20, 2.60, -0.1), Vector3(0.70, 3.4, -0.2), Vector3(0.40, 4.6, -0.2), Vector3(0.30, 6.4, -0.2), Vector3(0.30, 9.0, -0.2)]
const REST := 12
## 머리 그림의 자리 (그림의 px): 상자 · 목이 붙는 데 · 눈 · 턱의 경첩, 그리고 키 1 이 그림의 몇 px 인가
const HEAD := Rect2(8, 8, 935, 330)
const NAPE := Vector2(452, 196)
const EYE := Vector2(686, 138)
const JAW := Vector2(655, 200)
const SCALE := 400.0
const CELLS := Vector2i(17, 7)
const CLAW := Rect2(520, 356, 324, 206)
const SHOULDER := Vector2(800, 432)
const TUFT := Rect2(520, 570, 448, 262)
const ROOT := Vector2(890, 806)

static var _tex: Texture2D
static var _path := PackedVector3Array()
static var _belly := PackedVector3Array()
static var _halt := 0.0

var under := Control.new()
var behind := Control.new()
var front := Control.new()
## 지금 머리의 자리 (px) · 보는 쪽 · 눈의 자리
var skull := Vector2.ZERO
var gaze := Vector2.RIGHT
var eye := Vector2.ZERO
var roar := 0.0
var _mat := ShaderMaterial.new()
var _foot := Vector2.ZERO
var _unit := 100.0
var _high := 1.0
## 좁은 화면 (세로) 에서는 옆으로만 좁힌다
var _slim := 1.0
## 판마다 그릴 것들: [차례, 자리, 색, 그림의 자리]
var _batches: Dictionary[Control, Array] = {}
## 셰이더는 처음 그릴 때 준비되느라 화면이 멈칫한다 → 용이 나오기 전에 보이지 않는 점 하나를 먼저 그린다
var _ready_drawn := false


func _init() -> void:
	_mat.shader = SHADER
	for layer: Control in [under, behind, front]:
		layer.material = _mat
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_batches[layer] = []
		layer.draw.connect(_flush.bind(layer))
	if _path.is_empty():
		_survey()


## 매듭을 매끈하게 이어 같은 간격으로 잰다. 배가 보는 쪽: 감는 동안은 용사를, 목은 아래를
static func _survey() -> void:
	var fine := PackedVector3Array()
	var part := PackedFloat32Array()
	for i: int in KNOTS.size() - 1:
		var a := KNOTS[maxi(0, i - 1)] if i > 0 else Vector3(-0.80, 0.0, 0.82)
		var d := KNOTS[mini(KNOTS.size() - 1, i + 2)]
		for k: int in 24:
			fine.append(KNOTS[i].cubic_interpolate(KNOTS[i + 1], a, d, k / 24.0))
			part.append(i + k / 24.0)
	var walked := 0.0
	var due := 0.0
	for i: int in fine.size() - 1:
		var span := fine[i].distance_to(fine[i + 1])
		while due <= walked + span:
			var at := fine[i].lerp(fine[i + 1], (due - walked) / maxf(0.0001, span))
			var way := (fine[i + 1] - fine[i]).normalized()
			var inward := Vector3(-at.x, 0.0, -at.z).normalized()
			var lower := Vector3(way.y, -way.x, 0.0).normalized()
			_path.append(at)
			_belly.append(inward.slerp(lower, smoothstep(7.6, 10.0, part[i])))
			due += STEP
		if part[i] < REST:
			_halt = walked + span
		walked += span


static func prefetch() -> void:
	if _tex == null and ResourceLoader.load_threaded_get_status(ART) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		Background.read(ART, "Texture2D")


static func let_go() -> void:
	_tex = null
	Background.take(ART)


func dress(tone: Color, foot: Vector2, unit: float, room: float) -> void:
	if _tex == null:
		_tex = ResourceLoader.load_threaded_get(ART) if ResourceLoader.load_threaded_get_status(ART) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(ART)
	_foot = foot
	_unit = unit
	_high = clampf((foot.y / unit - 0.10) / 2.16, 0.72, 1.0)
	_slim = clampf(room / unit / 2.45, 0.6, 1.0)
	_mat.set_shader_parameter("serpent_tone", tone)


## 길 위에서 머리가 있는 데. since = 착지한 뒤의 초, leave = 떠나기 시작한 뒤의 초 (아직이면 음수)
static func reach(since: float, leave: float) -> float:
	if since < 0.0:
		return since * PACE
	var k := clampf(since / CLIMB, 0.0, 1.0)
	return _halt * (1.0 - pow(1.0 - k, 2.3)) + (maxf(0.0, leave) * 1.2 + 26.0 * pow(maxf(0.0, leave), 2.4) if leave > 0.0 else 0.0)


static func _pick(list: PackedVector3Array, s: float) -> Vector3:
	var x := clampf(s / STEP, 0.0, list.size() - 1.001)
	var i := int(x)
	return list[i].lerp(list[i + 1], x - i)


## 길 위의 입체 자리: 0 보다 앞이면 바닥 밑의 고리를 돈다
static func place(s: float) -> Vector3:
	if s < 0.0:
		var turn := PI + s / SWIM
		return Vector3(cos(turn), 0.0, sin(turn)) * SWIM
	return _pick(_path, s)


## 길 위의 자리 (px). z = 깊이. 연기가 이 길을 따라 남는다
func spot(s: float) -> Vector3:
	var at := place(s)
	return Vector3(_foot.x + at.x * _slim * _unit, _foot.y - (at.y * _high - at.z * TILT) * _unit, at.z)


func clear() -> void:
	for layer: Control in _batches:
		_batches[layer].clear()
		layer.queue_redraw()


func _flush(layer: Control) -> void:
	for batch: Array in _batches[layer]:
		RenderingServer.canvas_item_add_triangle_array(layer.get_canvas_item(), batch[0], batch[1], batch[2], batch[3], PackedInt32Array(), PackedFloat32Array(), _tex.get_rid())


## since = 착지한 뒤의 초 (음수 = 바닥 밑을 도는 중), age = 때, seen = 보이는 몫, cry = 포효하는 몫, leave = 떠나기 시작한 뒤의 초
func paint(since: float, age: float, seen: float, cry: float, leave: float) -> void:
	clear()
	if seen <= 0.0:
		if not _ready_drawn:
			_ready_drawn = true
			var speck := PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(0, 1)])
			var faint := Color(1, 1, 1, 0.004)
			_batches[under].append([PackedInt32Array([0, 1, 2]), speck, PackedColorArray([faint, faint, faint]), PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])])
		return
	roar = cry
	_mat.set_shader_parameter("clock", age)
	_mat.set_shader_parameter("serpent_flare", cry)
	var head_s := reach(since, leave)
	var calm := smoothstep(CLIMB * 0.7, CLIMB * 1.3, since) * (1.0 - smoothstep(0.0, 0.3, leave))
	var at := PackedVector2Array()
	var deep := PackedFloat32Array()
	var air := PackedFloat32Array()
	var belly := PackedVector3Array()
	for i: int in LINKS + 1:
		var s := head_s - LONG * i / LINKS
		var body := place(s)
		var up := smoothstep(0.02, 0.16, body.y) if s >= 0.0 else 0.0
		var sway := (0.012 + 0.050 * float(i) / LINKS) * up * (0.6 + 0.4 * calm)
		body += Vector3(0.35, 1.0, 0.0) * sway * sin(age * 3.6 - i * 0.22)
		if i < 14:
			body += Vector3(0.020 * sin(age * 1.7), 0.026 * sin(age * 2.3), 0.0) * calm * (1.0 - i / 14.0)
		at.append(_foot + Vector2(body.x * _slim, -body.y * _high + body.z * TILT) * _unit)
		deep.append(body.z)
		air.append(up)
		belly.append(_pick(_belly, s) if s >= 0.0 else Vector3.DOWN)
	_paint_body(head_s, at, deep, air, belly, seen)
	_paint_limbs(at, deep, air, age, seen)
	_paint_head(at, air, age, seen)


static func _girth(k: float) -> float:
	return THICK * (0.80 + 0.28 * smoothstep(0.0, 0.22, k)) * (1.0 - 0.86 * pow(smoothstep(0.34, 1.0, k), 1.25))


func _paint_body(head_s: float, at: PackedVector2Array, deep: PackedFloat32Array, air: PackedFloat32Array, belly: PackedVector3Array, seen: float) -> void:
	var ends := PackedVector2Array()
	var inks := PackedColorArray()
	var uvs := PackedVector2Array()
	for i: int in LINKS + 1:
		var way := (at[maxi(0, i - 1)] - at[mini(LINKS, i + 1)])
		way = way.normalized() if way.length_squared() > 0.0001 else Vector2.RIGHT
		var across := way.orthogonal() * -1.0
		var wide := _girth(float(i) / LINKS) * _unit * _slim * FUR
		var flat := Vector2(across.x, across.y * 0.55)
		var side := flat.lerp(across, air[i]) * wide * lerpf(0.72, 1.0, air[i])
		var up := belly[i]
		var face := Vector2(up.z, up.x * across.x - up.y * across.y)
		face = face.normalized() if face.length_squared() > 0.0001 else Vector2.RIGHT
		var tip := smoothstep(0.0, 0.10, float(i) / LINKS) if air[i] < 0.5 else 1.0
		var ink := Color(face.x * 0.5 + 0.5, face.y * 0.5 + 0.5, 1.0 - air[i], seen * tip * (1.0 - smoothstep(0.93, 1.0, float(i) / LINKS)))
		var lap := (head_s - LONG * i / LINKS) / LAP + 8.0
		ends.append_array([at[i] - side, at[i] + side])
		inks.append_array([ink, ink])
		uvs.append_array([Vector2(lap, -1.0), Vector2(lap, 1.0)])
	var orders: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for i: int in range(LINKS - 1, -1, -1):
		var a := i * 2
		var which := 0 if maxf(air[i], air[i + 1]) < 0.02 else 2 if deep[i] + deep[i + 1] > 0.0 else 1
		orders[which].append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	for k: int in 3:
		if not orders[k].is_empty():
			_batches[[under, behind, front][k]].append([orders[k], ends, inks, uvs])


## 그림 한 조각을 놓는다. frame = 그림의 px → 화면 (pin 이 원점으로 간다), lit = 받는 빛
func _stamp(layer: Control, box: Rect2, pin: Vector2, frame: Transform2D, lit: float, seen: float) -> void:
	var corners := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	var ends := PackedVector2Array()
	var uvs := PackedVector2Array()
	for c: Vector2 in corners:
		ends.append(frame * (c - pin))
		uvs.append(c / SHEET + Vector2(100.0, 0.0))
	var ink := Color(1.0, 1.0, lit, seen)
	_batches[layer].append([PackedInt32Array([0, 1, 2, 0, 2, 3]), ends, PackedColorArray([ink, ink, ink, ink]), uvs])


## 네 발과 꼬리의 술
func _paint_limbs(at: PackedVector2Array, deep: PackedFloat32Array, air: PackedFloat32Array, age: float, seen: float) -> void:
	for i: int in 4:
		var link := [16, 20, 32, 35][i] as int
		if air[link] < 0.9:
			continue
		var way := (at[link - 1] - at[link + 1]).normalized()
		var hand := 1.0 if i % 2 == 0 else -1.0
		var down := way.orthogonal() * hand
		var k := _unit * _slim / SCALE * (0.86 if i < 2 else 0.70)
		var reach_out := (down * 0.92 - way * (0.30 + 0.30 * sin(age * 2.6 + i * 1.9))).normalized()
		var axis := -reach_out * k
		var frame := Transform2D(axis, axis.orthogonal() * hand, at[link] + down * _girth(float(link) / LINKS) * _unit * 0.45)
		_stamp(front if deep[link] > 0.0 else behind, CLAW, SHOULDER, frame, 0.55, seen)
	if air[LINKS] > 0.5 or air[LINKS - 6] > 0.5:
		var last := LINKS - 5
		var way := (at[last - 3] - at[last + 2]).normalized()
		var axis := way.rotated(-0.75 + 0.22 * sin(age * 3.0)) * _unit * _slim / SCALE * 0.95
		_stamp(front if deep[last] > 0.0 else behind, TUFT, ROOT, Transform2D(axis, axis.orthogonal() * -1.0, at[last]), 0.5, seen * smoothstep(0.4, 0.9, air[last]))


## 머리: 갈기는 지나온 쪽으로 날리고, 포효하면 턱이 벌어진다
func _paint_head(at: PackedVector2Array, air: PackedFloat32Array, age: float, seen: float) -> void:
	skull = at[1]
	if air[0] < 0.5:
		return
	var way := (at[0] - at[5]).normalized()
	gaze = way
	var k := _unit * _slim / SCALE
	var upright := clampf(way.x * 3.0, -1.0, 1.0)
	upright = signf(upright + 0.0001) * maxf(0.35, absf(upright))
	var frame := Transform2D(way * k, Vector2(-way.y, way.x) * k * upright, at[1])
	eye = frame * (EYE - NAPE)
	var ends := PackedVector2Array()
	var uvs := PackedVector2Array()
	var inks := PackedColorArray()
	var order := PackedInt32Array()
	for r: int in CELLS.y + 1:
		for c: int in CELLS.x + 1:
			var p := HEAD.position + HEAD.size * Vector2(float(c) / CELLS.x, float(r) / CELLS.y)
			var q := p
			var mane := smoothstep(480.0, 40.0, p.x)
			q.y += mane * (26.0 * sin(age * 5.2 + p.x * 0.013) + 12.0 * sin(age * 8.0 + p.x * 0.026 + p.y * 0.02)) + mane * mane * 26.0
			var beard := smoothstep(790.0, 860.0, p.x) * smoothstep(150.0, 200.0, p.y)
			q.y += beard * 14.0 * sin(age * 4.4 + p.x * 0.03)
			var jaw := smoothstep(JAW.x - 40.0, JAW.x + 40.0, p.x) * smoothstep(196.0, 236.0, p.y) * (1.0 - smoothstep(790.0, 830.0, p.x))
			q = q.lerp(JAW + (q - JAW).rotated(lerpf(-0.10, 0.20, roar)), jaw)
			ends.append(frame * (q - NAPE))
			uvs.append(p / SHEET + Vector2(100.0, 0.0))
			inks.append(Color(1.0, 1.0, 0.62 + 0.38 * smoothstep(120.0, 330.0, p.y), seen))
			if r < CELLS.y and c < CELLS.x:
				var a := r * (CELLS.x + 1) + c
				order.append_array([a, a + 1, a + CELLS.x + 1, a + 1, a + CELLS.x + 2, a + CELLS.x + 1])
	_batches[front].append([order, ends, inks, uvs])
