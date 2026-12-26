## 한 장의 그림을 그물로 나눠 관절처럼 휘는 인형: 신의 축복 의식의 불사조와 잿불룡. 그림 한 장을 키우고 옮기기만 하면 굳은 딱지처럼 보인다.
## 자리의 단위 = 그림의 너비, 원점 = 그림의 가운데 위 (x = 0 이 몸의 가운데, 아래가 +y)
extends RefCounted

const COLS := 26
const ROWS := 16
## 사자 그림의 콧등 (그물의 단위)
const LION_NOSE := Vector2(0.028, 0.350)

static var _order := PackedInt32Array()
static var _spots := PackedVector2Array()


## 그물을 bend(자리) 로 휘어 화면의 자리 (px) 로 옮긴다. ratio = 그림의 높이 / 너비
static func bent(ratio: float, bend: Callable) -> PackedVector2Array:
	if _order.is_empty():
		for r: int in ROWS + 1:
			for c: int in COLS + 1:
				_spots.append(Vector2(float(c) / COLS, float(r) / ROWS))
				if r < ROWS and c < COLS:
					var a := r * (COLS + 1) + c
					_order.append_array([a, a + 1, a + COLS + 1, a + 1, a + COLS + 2, a + COLS + 1])
	var ends := PackedVector2Array()
	for spot: Vector2 in _spots:
		ends.append(bend.call(Vector2(spot.x - 0.5, spot.y * ratio)))
	return ends


static func paint(on: Control, tex: Texture2D, ends: PackedVector2Array, ink: Color) -> void:
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), _order, ends, PackedColorArray([ink]), _spots, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


## 어깨 관절에서 도는 날개. joint = 어깨 (오른쪽), turn = 든 각 (라디안, 위가 +), lag = 끝이 뒤따르는 만큼, phase = 날갯짓의 때, share = 이 자리가 날개인 몫.
## 끝으로 갈수록 늦게 따라오므로 판자가 아니라 깃처럼 휜다
static func wing(p: Vector2, joint: Vector2, turn: float, lag: float, phase: float, share: float) -> Vector2:
	var out := absf(p.x) - joint.x
	if out <= 0.0 or share <= 0.0:
		return p
	var angle := turn * sin(phase - out * lag) * smoothstep(0.0, 0.12, out) * share
	var arm := Vector2(out, p.y - joint.y).rotated(-angle)
	arm.x *= 1.0 - 0.16 * share * absf(sin(angle)) - 0.10 * share * maxf(0.0, cos(phase - out * lag))
	return Vector2(signf(p.x) * (joint.x + arm.x), joint.y + arm.y)


## 날개를 치며 오르는 불사조의 그물. at = 가슴의 자리, side = 그림의 너비 (px), phase = 날갯짓의 때, pull = 위로 솟는 빠르기 (꼬리가 끌린다)
static func phoenix(at: Vector2, side: float, phase: float, pull: float) -> PackedVector2Array:
	return bent(1.0, func(p: Vector2) -> Vector2:
		var q := wing(p, Vector2(0.075, 0.36), 0.50, 2.6, phase, 1.0 - smoothstep(0.50, 0.60, p.y + 0.10 * absf(p.x)))
		var tail := maxf(0.0, p.y - 0.54)
		q.x += tail * (0.26 * sin(phase * 0.5 - p.y * 7.0) + 0.10 * sin(phase - p.x * 9.0)) - signf(p.x) * minf(absf(p.x), tail) * 0.35 * pull
		q.y += tail * 0.30 * pull + 0.022 * cos(phase)
		return at + (q - Vector2(0.0, 0.42)) * side)


## 웅크린 채 날개를 펴 올리는 잿불룡의 그물. at = 머리의 자리, wide = 그림의 너비 (px), beat = 때 (초), rear = 몸을 일으킨 몫, lunge = 덮치는 몫, roar = 불을 뿜는 몫
static func dragon(at: Vector2, wide: float, ratio: float, beat: float, rear: float, lunge: float, roar: float) -> PackedVector2Array:
	var phase := beat * 2.5
	return bent(ratio, func(p: Vector2) -> Vector2:
		var y := p.y / ratio
		var q := wing(p, Vector2(0.095, 0.60 * ratio), 0.17 + 0.10 * roar, 2.4, phase, 1.0 - smoothstep(0.66, 0.73, y))
		var fold := (1.0 - rear) * 0.55 * smoothstep(0.10, 0.45, absf(p.x)) * (1.0 - smoothstep(0.66, 0.73, y))
		q = Vector2(q.x * (1.0 - fold), q.y + fold * 0.12)
		var skull := exp(-pow(p.x / 0.105, 4.0) - pow((y - 0.50) / 0.155, 4.0))
		q += skull * (Vector2(0.008 * sin(beat * 1.3), 0.010 * sin(beat * 1.9) + 0.040 * lunge + 0.018 * roar) + (p - Vector2(0.0, 0.50 * ratio)) * (0.16 * lunge + 0.07 * roar + 0.02 * sin(beat * 1.9)))
		q.x *= 1.0 + 0.030 * exp(-pow((y - 0.74) / 0.12, 2.0)) * sin(beat * 1.9 + 0.7)
		if p.x < -0.10 and y > 0.66:
			q.y += 0.020 * sin(beat * 2.2 + p.x * 20.0) * smoothstep(-0.10, -0.19, p.x)
		return at + (q - Vector2(0.0, 0.50 * ratio)) * wide)


## 포효하는 황금 사자의 그물: 갈기는 불처럼 바깥으로 일렁이고, 턱은 벌어지고, 얼굴은 앞으로 나온다. at = 콧등의 자리, side = 그림의 너비 (px), beat = 때 (초), roar = 포효하는 몫
static func lion(at: Vector2, side: float, beat: float, roar: float) -> PackedVector2Array:
	return bent(1.0, func(p: Vector2) -> Vector2:
		var from := p - LION_NOSE
		var far := from.length()
		var way := from.angle()
		var mane := smoothstep(0.17, 0.50, far)
		var flow := sin(beat * 6.0 - far * 15.0 + 2.0 * sin(way * 3.0))
		var q := from + from.normalized() * mane * (0.030 * flow + 0.045 * roar) + from.normalized().orthogonal() * mane * 0.050 * sin(beat * 4.3 - far * 11.0 + way * 2.0)
		q.y -= mane * 0.035 * (1.0 + sin(beat * 3.1 + way * 4.0)) * smoothstep(-0.2, 0.3, from.y)
		var jaw := exp(-pow(from.x / 0.115, 4.0)) * smoothstep(0.08, 0.27, from.y) * (1.0 - smoothstep(0.34, 0.52, from.y))
		q.y += jaw * lerpf(-0.105, 0.035, roar)
		q *= 1.0 + exp(-pow(far / 0.26, 4.0)) * (0.02 * sin(beat * 2.3) + 0.10 * roar)
		return at + q * side)
