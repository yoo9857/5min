## 타워 설치 미리보기: 용사 발밑의 사각형 판. 지을 수 있으면 초록, 못 지으면 빨강, 전투가 아니면 숨김.
## 설치 판에서 타워를 고르면 그 타워의 사거리를 옅은 원으로 함께 보여 준다 (show_range).
class_name BuildGhost
extends Node3D

const OK_COLOR := Color(0.35, 1.0, 0.45, 0.45)
const NO_COLOR := Color(1.0, 0.3, 0.25, 0.35)
const EDGE := 0.12
const LIFT := 0.06
const RANGE_COLOR := Color(1.0, 0.95, 0.6, 0.16)
const RANGE_NO_COLOR := Color(1.0, 0.4, 0.35, 0.12)

var _fill: MeshInstance3D
var _edges: Array[MeshInstance3D] = []
var valid := false
var range_shown := 0.0
var _range: MeshInstance3D


func setup(size: float) -> void:
	_fill = Visuals.box(Vector3(size, 0.02, size), OK_COLOR)
	_fill.position.y = LIFT
	add_child(_fill)
	var h := size * 0.5
	for e: Array in [[Vector3(0, LIFT, -h), Vector3(size, 0.04, EDGE)], [Vector3(0, LIFT, h), Vector3(size, 0.04, EDGE)],
			[Vector3(-h, LIFT, 0), Vector3(EDGE, 0.04, size)], [Vector3(h, LIFT, 0), Vector3(EDGE, 0.04, size)]]:
		var bar := Visuals.box(e[1], OK_COLOR)
		bar.position = e[0]
		add_child(bar)
		_edges.append(bar)
	_range = Visuals.disc(1.0, RANGE_COLOR)
	_range.position.y = LIFT * 0.5
	_range.visible = false
	add_child(_range)
	for mi: MeshInstance3D in [_fill, _range] + _edges:
		var mat := mi.material_override as StandardMaterial3D
		if mat != null:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func show_at(pos: Vector3, can_build: bool) -> void:
	visible = true
	global_position = pos
	valid = can_build
	Visuals.set_color(_range, RANGE_COLOR if can_build else RANGE_NO_COLOR)
	var fill := OK_COLOR if can_build else NO_COLOR
	Visuals.set_color(_fill, fill)
	for bar: MeshInstance3D in _edges:
		Visuals.set_color(bar, Color(fill, minf(1.0, fill.a * 2.0)))


## 고른 타워의 사거리 원 (0 이면 숨김)
func show_range(radius: float) -> void:
	range_shown = maxf(0.0, radius)
	_range.visible = range_shown > 0.0
	_range.scale = Vector3(maxf(range_shown, 0.01), 1.0, maxf(range_shown, 0.01))
