## 타워 설치 위치와 사거리를 지면에 함께 그린다. 발밑 판정은 표시 여부와 무관하게 유지한다.
class_name BuildGhost
extends MeshInstance3D

const CELL := MapLayout.HEIGHT_CELL
const LIFT := 0.035

var valid := false
var range_shown := 0.0
var _layout: MapLayout
var _half_size := 0.0
var _preview := ShaderMaterial.new()
var _patch := ArrayMesh.new()
var _indices := PackedInt32Array()
var _anchor := Vector2.INF
var _center := Vector2.INF
var _cells := 0


func setup(size: float, layout: MapLayout) -> void:
	_layout = layout
	_half_size = size * 0.5
	_preview.shader = preload("res://game/entities/build_ghost.gdshader")
	_preview.set_shader_parameter("half_size", _half_size)
	_preview.render_priority = 2
	mesh = _patch
	material_override = _preview
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func coverage_color(color: Color) -> void:
	_preview.render_priority = 1
	_preview.set_shader_parameter("coverage", color)


func show_at(pos: Vector3, can_build: bool, show_preview := true) -> void:
	var at := Vector2(pos.x, pos.z)
	if at == _center and can_build == valid and visible == show_preview:
		return
	_center = at
	valid = can_build
	visible = show_preview
	if visible:
		_update_patch()


func show_range(radius: float) -> void:
	range_shown = maxf(0.0, radius)
	_preview.set_shader_parameter("radius", range_shown)
	if _center.is_finite() and (visible or range_shown > 0.0):
		visible = true
		_update_patch()


## 한 칸 안쪽에서는 셰이더의 중심만 움직이고 바깥 한 칸은 고리의 빛 번짐에 쓴다.
func _update_patch() -> void:
	var cells := ceili(maxf(_half_size, range_shown) / CELL) + 2
	var delta := (_center - _anchor).abs()
	if _cells != cells or maxf(delta.x, delta.y) > CELL:
		_anchor = (_center / CELL).round() * CELL
		global_position = Vector3(_anchor.x, 0, _anchor.y)
		if _cells != cells:
			_cells = cells
			_build_indices()
		_sample_surface()
	_preview.set_shader_parameter("offset", _center - _anchor)
	_preview.set_shader_parameter("can_build", valid)


## MapView와 대각선을 맞춘다. 사거리 크기가 바뀔 때만 삼각형 목록을 다시 만든다.
func _build_indices() -> void:
	_indices.clear()
	var side := _cells * 2
	for z: int in side:
		for x: int in side:
			var k := z * (side + 1) + x
			_indices.append(k)
			_indices.append(k + 1)
			_indices.append(k + side + 1)
			_indices.append(k + 1)
			_indices.append(k + side + 2)
			_indices.append(k + side + 1)


## 상판에서는 걸을 수 있는 높이를 따르고 물속으로 파인 곳에서는 수면 위로 올린다.
func _sample_surface() -> void:
	var points := PackedVector3Array()
	var width := _cells * 2 + 1
	points.resize(width * width)
	for z: int in width:
		for x: int in width:
			var p := Vector2(x - _cells, z - _cells) * CELL
			var y := maxf(_layout.height_at(_anchor + p), MapLayout.WATER_LEVEL)
			points[z * width + x] = Vector3(p.x, y + LIFT, p.y)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = _indices
	_patch.clear_surfaces()
	_patch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
