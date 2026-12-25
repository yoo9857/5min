## 충격점에서 갈라지는 조각 (유리판 · 봉인 카드). open = 틈이 벌어진 정도, age = 터진 뒤 지난 시간 (아직이면 음수).
## 모양은 data/config/summon_cracks.json (tools/art/bake_summon.py), 조각마다 기울기 · 도는 속도 · 앞으로 튀어 나오는 정도가 다르다.
## 좌표는 크기 1 기준이고 그릴 때 size 를 곱한다. 조각 전부를 삼각형 한 묶음으로 그려 그리기 호출이 하나다.
extends RefCounted

const SHAPES := "res://data/config/summon_cracks.json"
const HOT := Color(1.0, 0.97, 0.85)
const PANE := Color(0.014, 0.013, 0.036)
const SKY := Color(0.42, 0.50, 0.85)

class Piece:
	var home := Vector2.ZERO
	var shape := PackedVector2Array()
	## 1 = 판의 외곽이라 금이 아닌 변
	var outer := PackedByteArray()
	var way := Vector2.ZERO
	var speed := 0.0
	var spin := 0.0
	var tip := 0.0
	var flip := 0.0
	var near := 0.0
	var gleam := 0.0
	var loose := 0.0
	var reach := 0.0

static var _shapes: Dictionary = {}

var pieces: Array[Piece] = []
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _faces := PackedInt32Array()
var _edges := PackedVector2Array()
var _edge_colors := PackedColorArray()


func _init(kind: String, number: int) -> void:
	if _shapes.is_empty():
		_shapes = JsonIO.read(SHAPES).get("data", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	for raw: Array in _shapes.get(kind, []):
		var bit := Piece.new()
		for point: Array in raw:
			bit.home += Vector2(point[0], point[1]) / raw.size()
		for point: Array in raw:
			bit.shape.append(Vector2(point[0], point[1]) - bit.home)
			bit.outer.append(1 if point.size() > 2 else 0)
		bit.way = (bit.home.normalized() + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.6, 0.35))).normalized()
		bit.speed = rng.randf_range(0.55, 1.75)
		bit.spin = rng.randf_range(-3.6, 3.6)
		bit.tip = rng.randf_range(0.0, TAU)
		bit.flip = rng.randf_range(3.0, 11.0)
		bit.near = pow(rng.randf(), 3.0) * 3.4
		bit.gleam = rng.randf()
		bit.loose = 0.12 + 0.88 * pow(rng.randf(), 1.6)
		for point: Vector2 in bit.shape:
			bit.reach = maxf(bit.reach, point.length())
		pieces.append(bit)


## 지금 이 조각의 꼭짓점들
func _place(bit: Piece, center: Vector2, size: float, open: float, age: float) -> PackedVector2Array:
	var wide := open * bit.loose
	var bend := Transform2D(bit.spin * 0.006 * wide, Vector2.ZERO)
	var at := center + bit.home * size * (1.0 + 0.007 * open) + Vector2.from_angle(bit.tip) * size * 0.004 * wide
	var grow := maxf(0.55, 1.0 - (0.0065 * wide + 0.0012 * open) * (1.25 - 0.75 * minf(1.0, bit.home.length())) / bit.reach)
	if age > 0.0:
		bend = Transform2D(bit.tip, Vector2.ZERO) * Transform2D(0.0, Vector2(cos(bit.flip * age), 1.0), 0.0, Vector2.ZERO) \
				* Transform2D(-bit.tip, Vector2.ZERO) * Transform2D(bit.spin * age, Vector2.ZERO)
		at += bit.way * size * bit.speed * (1.0 - exp(-2.6 * age)) + Vector2.DOWN * size * 1.15 * age * age
		grow *= 1.0 + bit.near * age
	var out := PackedVector2Array()
	for point: Vector2 in bit.shape:
		out.append(at + bend * point * size * grow)
	return out


## 금이 가운데에서 퍼져 나가며 닿은 조각만 벌어진다
static func _reached(bit: Piece, k: float) -> float:
	return smoothstep(0.0, 0.25, k * 1.3 - bit.home.length())


func _begin() -> void:
	for list: Variant in [_points, _colors, _uvs, _faces, _edges, _edge_colors]:
		list.clear()


func _add(bit: Piece, shape: PackedVector2Array, edge: Color) -> void:
	var first := _points.size()
	_points.append_array(shape)
	for j: int in range(1, shape.size() - 1):
		_faces.append_array(PackedInt32Array([first, first + j, first + j + 1]))
	if edge.a <= 0.01:
		return
	for j: int in shape.size():
		if bit.outer[j] == 1:
			continue
		_edges.append(shape[j])
		_edges.append(shape[(j + 1) % shape.size()])
		_edge_colors.append(edge)


func _flush(c: Control, width: float, tex: Texture2D = null) -> void:
	if _faces.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _faces, _points, _colors, _uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid() if tex != null else RID())
	if not _edges.is_empty():
		c.draw_multiline_colors(_edges, _edge_colors, width, true)


## 검은 유리판. 뒤에서 새는 빛은 부르는 쪽이 먼저 그려 둔다
func glass(c: Control, center: Vector2, size: float, k: float, age: float, tint: Color, alpha: float) -> void:
	var fade := alpha * (1.0 - smoothstep(0.32, 0.85, age))
	if fade <= 0.0:
		return
	_begin()
	for bit: Piece in pieces:
		var open := _reached(bit, k)
		var turn := bit.flip * maxf(0.0, age) + bit.gleam * TAU
		var glint := pow(maxf(0.0, sin(turn)), 10.0) * minf(1.0, maxf(0.0, age) * 8.0)
		var sheen := 0.30 * bit.gleam * bit.gleam * open
		for point: Vector2 in bit.shape:
			var side := 0.5 + 0.5 * point.normalized().dot(Vector2.from_angle(bit.tip))
			_colors.append(Color(PANE.lerp(SKY, sheen * side * side).lerp(tint.lightened(0.4), 0.8 * glint * side), fade))
		var near := 1.0 - smoothstep(0.0, 1.0, bit.home.length())
		_add(bit, _place(bit, center, size, open, age), Color(tint.lerp(HOT, 0.35 + 0.65 * near), (0.35 + 0.65 * near) * open * fade * smoothstep(0.14, 0.0, age)))
	_flush(c, 1.5)


## 그림이 찍힌 판 (봉인 카드). box = 판의 가로 · 세로
func plate(c: Control, tex: Texture2D, center: Vector2, box: Vector2, k: float, age: float, tint: Color, alpha: float) -> void:
	var fade := alpha * (1.0 - smoothstep(0.35, 0.8, age))
	if fade <= 0.0:
		return
	_begin()
	var ratio := box.y / box.x
	for bit: Piece in pieces:
		var open := _reached(bit, k)
		var shade := 1.0 - (0.08 + 0.34 * bit.gleam) * open
		var glint := pow(maxf(0.0, sin(bit.flip * maxf(0.0, age) + bit.gleam * TAU)), 8.0) * minf(1.0, maxf(0.0, age) * 8.0)
		var color := Color(Color(shade, shade, shade).lerp(tint.lightened(0.3), 0.12 * open + 0.5 * glint), fade)
		for point: Vector2 in bit.shape:
			var on := bit.home + point
			_uvs.append(Vector2(on.x + 0.5, on.y / ratio + 0.5))
			_colors.append(color)
		_add(bit, _place(bit, center, box.x, open * 1.3, age), Color(tint.lerp(HOT, 0.6), 0.8 * open * fade * smoothstep(0.3, 0.0, age)))
	_flush(c, 1.6, tex)
