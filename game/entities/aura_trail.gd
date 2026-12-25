## 오로라의 불자락 (AuraLight 가 달고 움직인다): 2단계부터 달린 자리에 불길이 남아 스러지고,
## 3단계는 불길 두 줄기가 발밑을 휘감아 돈다. 판 몇 장을 돌려 쓰고, 셰이더가 나이만 보고 그린다
extends MultiMeshInstance3D

const SHADER := preload("res://game/entities/aura_trail.gdshader")
const LIFE := 0.9
## 이만큼 달릴 때마다 하나 (용사 키의 배수)
const STRIDE := 0.27
## 이 빠르기(m/초)로 내내 달려도 앞의 불이 다 탈 때까지 자리가 남는다
const FASTEST := 9.0
const PLATE := Vector2(0.62, 0.62)
## 발밑을 도는 불길: 시작하는 단계 · 줄기 수 · 반지름 (용사 키의 배수) · 한 바퀴의 빠르기 (rad/초) · 하나를 세우는 사이 (초)
const RING_FROM := 3
const HEADS := 2
const RING := 0.56
const SPIN := 3.3
const BEAT := 0.085
## 불자락의 크기 (달린 자리 · 도는 불길)
const SIZE := Vector2(1.0, 0.72)

var _ages := PackedFloat32Array()
var _sizes := PackedFloat32Array()
var _next := 0
var _tall := 1.0
var _last := Vector3.ZERO
var _left := 1.0
var _turn := 0.0
var _beat := 0.0
var _ring := false


func setup(tall: float, step: int, gain: float) -> void:
	_tall = tall
	_ring = step >= RING_FROM
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = PLATE * tall
	quad.center_offset = Vector3(0.0, PLATE.y * tall * 0.36, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = -1
	mat.set_shader_parameter("grade", float(step))
	mat.set_shader_parameter("gain", gain)
	quad.material = mat
	var slots := ceili(LIFE * FASTEST / (STRIDE * tall)) + 2 + (ceili(LIFE / BEAT) * HEADS if _ring else 0)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = slots
	multimesh.custom_aabb = AABB(-Vector3.ONE * 400.0, Vector3.ONE * 800.0)
	_ages.resize(slots)
	_ages.fill(1.0)
	_sizes.resize(slots)
	for i: int in slots:
		multimesh.set_instance_custom_data(i, Color(1.0, 0.0, 0.0, 0.0))


## at = 발밑 (월드), running = 달리는 중, burning = 용사가 보인다 (쓰러지면 새 불이 서지 않는다)
func follow(delta: float, at: Vector3, running: bool, burning: bool) -> void:
	global_transform = Transform3D.IDENTITY
	for i: int in _ages.size():
		if _ages[i] < 1.0:
			_ages[i] = minf(1.0, _ages[i] + delta / LIFE)
			multimesh.set_instance_custom_data(i, Color(_ages[i], i * 0.37, _sizes[i], 0.0))
	var moved := at.distance_to(_last)
	_last = at
	if not burning:
		return
	if _ring:
		_spin(delta, at)
	if not running or moved > _tall:
		_left = STRIDE * 0.5 * _tall
		return
	_left -= moved
	if _left <= 0.0:
		_left = STRIDE * _tall
		_light(at, SIZE.x)


## 마무리 일격이 닿은 자리에 불을 흩뿌린다
func scatter(at: Vector3, count: int) -> void:
	for i: int in count:
		var way := TAU * (i + 0.35 * sin(_next * 5.0)) / count
		_light(at + Vector3(cos(way), 0.0, sin(way)) * _tall * (0.22 + 0.13 * (i % 3)), 0.62 + 0.13 * (i % 3))


func _spin(delta: float, at: Vector3) -> void:
	_turn = fposmod(_turn + SPIN * delta, TAU)
	_beat -= delta
	if _beat > 0.0:
		return
	_beat = BEAT
	for head: int in HEADS:
		var way := _turn + TAU * head / HEADS
		var sway := 1.0 + 0.09 * sin(way * 3.0 + _next)
		_light(at + Vector3(cos(way), 0.0, sin(way)) * RING * _tall * sway, SIZE.y * (1.0 + 0.22 * sin(_next * 2.4)))


func _light(at: Vector3, size: float) -> void:
	_ages[_next] = 0.0
	_sizes[_next] = size
	multimesh.set_instance_transform(_next, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.04, 0.0)))
	multimesh.set_instance_custom_data(_next, Color(0.0, _next * 0.37, size, 0.0))
	_next = (_next + 1) % _ages.size()
