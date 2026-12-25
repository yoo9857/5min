## 신의 축복 창의 빛줄기: 칸을 고르거나 단계가 오른 순간 그 칸에서 용사에게 불의 강이 흘러들었다가 가라앉는다 (radiance_link.gdshader). 늘 밝으면 날개와 엉킨다. 용사 뒤에 그린다
extends Control

const Socket := preload("res://game/app/radiance_socket.gd")
const STEPS := 20
const WIDE := 26.0

## [칸, 용사 몸의 닿는 자리] 들
var pairs: Array = []
var _flow := ShaderMaterial.new()
var _t := 0.0
var _pulse := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flow.shader = preload("res://game/ui/radiance_link.gdshader")
	material = _flow


## 칸을 새로 골랐거나 단계가 올랐다: 빛이 한 번 몰려간다
func surge() -> void:
	_pulse = 1.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_pulse = maxf(0.0, _pulse - delta * 1.2)
	_flow.set_shader_parameter("clock", _t)
	_flow.set_shader_parameter("surge", _pulse * _pulse * Calm.light())
	queue_redraw()


func _draw() -> void:
	for pair: Array in pairs:
		var cell := pair[0] as Socket
		if cell.step > 0 or cell.chosen:
			_river(cell.heart(), pair[1], Color(cell.tone(), (0.05 if cell.step > 0 else 0.0) + (0.06 + 0.70 * _pulse if cell.chosen else 0.0)))


func _river(from: Vector2, to: Vector2, ink: Color) -> void:
	var bend := (from + to) * 0.5 + Vector2(0.0, -absf(to.x - from.x) * 0.34 + 9.0 * sin(_t * 1.3 + from.y))
	var last := from
	var rail := Vector2.ZERO
	for i: int in STEPS + 1:
		var k := float(i) / STEPS
		var at := from.bezier_interpolate(from.lerp(bend, 0.667), to.lerp(bend, 0.667), to, k)
		var way := (from.bezier_interpolate(from.lerp(bend, 0.667), to.lerp(bend, 0.667), to, k + 0.01) - at).orthogonal().normalized()
		var next := way * WIDE * (0.75 + 0.55 * k)
		if i > 0:
			draw_primitive(PackedVector2Array([last - rail, last + rail, at + next, at - next]), PackedColorArray([ink, ink, ink, ink]),
					PackedVector2Array([Vector2(k - 1.0 / STEPS, 0), Vector2(k - 1.0 / STEPS, 1), Vector2(k, 1), Vector2(k, 0)]))
		last = at
		rail = next
