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


## 달이 왼쪽 위에서 든다: 그림자는 오른쪽 아래로 눕는다
const MOON := Vector2(0.62, 0.40)
## 불탄 땅의 그늘 (선형). 숲의 푸른 그늘을 그대로 쓰면 갈색 흙에 초록 얼룩이 진다
const SOOT := Vector3(0.013, 0.008, 0.017)


## lit(자리) → 곁의 불빛 (PropBatches.lit). 주어지면 큰 소품마다 달과 불의 반대쪽으로 눕는 그림자를 하나씩 더 깐다
func bake(root: Node3D, layout: MapLayout = null, lit := Callable()) -> void:
	if _shadows.is_empty():
		return
	if lit.is_valid():
		for i: int in _shadows.size():
			if _shadow_types[i].r >= 0.0:
				_cast(layout, _shadows[i], lit)
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/battle/prop_billboard_shadow.gdshader")
	mat.render_priority = -9
	if lit.is_valid():
		mat.set_shader_parameter("tone", SOOT)
	if layout != null:
		mat.set_shader_parameter("weight", float(layout.lighting.get("prop_shade", 1.0)))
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
	mm.set_meta(TowerClearing.SHADES, _shadows.duplicate())
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	_shadows.clear()
	_shadow_types.clear()


## 눕는 그림자 한 줄기: x 축 = 빛의 반대쪽으로 뻗은 길이, 끝으로 갈수록 옅다. 불 가까이에서는 길고 짙고 불꽃을 따라 떨린다
func _cast(layout: MapLayout, spot: Transform3D, lit: Callable) -> void:
	var at := Vector2(spot.origin.x, spot.origin.z)
	var width := spot.basis.x.x
	var glow: Vector3 = lit.call(at)
	var way := MOON - Vector2(glow.x, glow.y) * 2.2
	if way.length() < 0.2:
		return
	var near := clampf(glow.z, 0.0, 1.0)
	var run := way.normalized() * width * (0.95 + 0.75 * near)
	var wide := Vector2(-run.y, run.x).normalized() * width * 0.62
	var tip := layout.ground_height_at(at + run) - layout.ground_height_at(at)
	_shadows.append(Transform3D(Basis(Vector3(run.x, tip, run.y), Vector3.UP, Vector3(wide.x, 0.0, wide.y)), spot.origin))
	_shadow_types.append(Color(2.0, fposmod(at.x * 0.31 + at.y * 0.17, 1.0), 0.52 + 0.34 * near, near))
