## 프로토타입용 임시 그래픽 (도형). 아트가 나오면 이 파일만 교체하면 된다.
class_name Visuals
extends RefCounted


static func make_mesh(mesh: Mesh, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	return mi


static func sphere(radius: float, color: Color) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 12
	m.rings = 6
	var mi := make_mesh(m, color)
	mi.position.y = radius
	return mi


static func resize_sphere(mi: MeshInstance3D, radius: float) -> void:
	var m := mi.mesh as SphereMesh
	if m == null:
		return
	m.radius = radius
	m.height = radius * 2.0
	mi.position.y = radius


static func capsule(radius: float, height: float, color: Color) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	var mi := make_mesh(m, color)
	mi.position.y = height * 0.5
	return mi


static func disc(radius: float, color: Color) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = 0.1
	return make_mesh(m, color)


static func box(size: Vector3, color: Color) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := make_mesh(m, color)
	mi.position.y = size.y * 0.5
	return mi


## 발밑 부드러운 그림자: 가운데가 진하고 가장자리로 사라지는 납작한 타원. 땅에서 살짝 띄운다.
static func blob_shadow(width: float, depth: float, strength := 0.45) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, depth)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = shadow_texture()
	mat.albedo_color = Color(0, 0, 0, strength)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = false
	mat.render_priority = -1
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.06
	return mi


static var _shadow_tex: GradientTexture2D


static func shadow_texture() -> GradientTexture2D:
	if _shadow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.55, Color(1, 1, 1, 0.55))
		_shadow_tex = GradientTexture2D.new()
		_shadow_tex.gradient = g
		_shadow_tex.fill = GradientTexture2D.FILL_RADIAL
		_shadow_tex.fill_from = Vector2(0.5, 0.5)
		_shadow_tex.fill_to = Vector2(1.0, 0.5)
		_shadow_tex.width = 64
		_shadow_tex.height = 64
	return _shadow_tex


static func set_color(mi: MeshInstance3D, color: Color) -> void:
	if mi != null and mi.material_override is StandardMaterial3D:
		(mi.material_override as StandardMaterial3D).albedo_color = color


static func parse_color(text: Variant, fallback: Color) -> Color:
	if text is String:
		return Color.from_string(text, fallback)
	return fallback
