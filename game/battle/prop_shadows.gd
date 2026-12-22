## 맵에 심은 나무, 돌, 풀의 그림자를 하나의 배치에 모은다.
extends RefCounted

const SHADOW_LIFT := 0.04
var _shadows: Array[Transform3D] = []
var _shadow_types := PackedColorArray()


## 큰 그림자는 흙의 기울기를 따르고 발밑의 작은 그림자는 땅과 거의 같은 높이에 둔다.
func add(layout: MapLayout, p: Vector2, rise: float, width: float, kind: float) -> void:
	var base := Basis.from_scale(Vector3(width, 1.0, width))
	if kind >= 0.0:
		var d := width * 0.4
		base.x.y = (layout.ground_height_at(p + Vector2(d, 0)) - layout.ground_height_at(p - Vector2(d, 0))) * 1.25
		base.z.y = (layout.ground_height_at(p + Vector2(0, d)) - layout.ground_height_at(p - Vector2(0, d))) * 1.25
	_shadows.append(Transform3D(base, Vector3(p.x, rise + SHADOW_LIFT, p.y)))
	_shadow_types.append(Color(kind, 0.5 + 0.5 * sin(p.x * 0.37 + p.y * 0.29), 0.0, 0.0))


func bake(root: Node3D) -> void:
	if _shadows.is_empty():
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/battle/prop_billboard_shadow.gdshader")
	mat.render_priority = -9
	plane.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = plane
	mm.instance_count = _shadows.size()
	for i: int in _shadows.size():
		mm.set_instance_transform(i, _shadows[i])
		mm.set_instance_custom_data(i, _shadow_types[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	_shadows.clear()
	_shadow_types.clear()
