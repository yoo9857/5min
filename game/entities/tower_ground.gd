## 타워의 접지 그림자와 지면 파동은 같은 높이 격자를 따른다.
extends RefCounted

const SHADOW := preload("res://game/entities/tower_shadow.gdshader")
## 448픽셀 원화에서 기단의 폭. 상부가 반동으로 움직여도 이 폭은 일정하다.
const BASE_WIDTH := {"arrow": 244, "cannon": 260, "laser": 228, "ice": 246, "heal": 272}


static func shadow(kind: String, tower_height: float, at: Vector3, layout: MapLayout, priority := -1) -> Node3D:
	var radius := tower_height * 0.56
	var mat := ShaderMaterial.new()
	mat.shader = SHADOW
	mat.render_priority = priority
	mat.set_shader_parameter("width_factor", float(BASE_WIDTH.get(kind, 246)) / 246.0)
	var shade := MeshInstance3D.new()
	shade.mesh = surface(at, layout, radius)
	shade.material_override = mat
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.scale = Vector3(radius, 1.0, radius)
	shade.position.y = 0.06
	return shade


## x와 z는 -1부터 1까지, y는 중심에서 잰 실제 높이 차다. 가로·세로에만 반지름을 곱한다.
static func surface(at: Vector3, layout: MapLayout, radius: float) -> Mesh:
	if layout == null:
		return PlaneMesh.new()
	var center := Vector2(at.x, at.z)
	var cells := 2 * maxi(1, ceili(radius / MapLayout.HEIGHT_CELL))
	var grid := SurfaceTool.new()
	grid.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: int in cells + 1:
		for x: int in cells + 1:
			var uv := Vector2(x, z) / float(cells)
			var p := uv * 2.0 - Vector2.ONE
			grid.set_uv(uv)
			grid.add_vertex(Vector3(p.x, layout.height_at(center + p * radius) - at.y, p.y))
	for z: int in cells:
		for x: int in cells:
			var a := z * (cells + 1) + x
			var b := a + cells + 1
			grid.add_index(a)
			grid.add_index(a + 1)
			grid.add_index(b)
			grid.add_index(a + 1)
			grid.add_index(b + 1)
			grid.add_index(b)
	return grid.commit()
