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


static func set_color(mi: MeshInstance3D, color: Color) -> void:
	if mi != null and mi.material_override is StandardMaterial3D:
		(mi.material_override as StandardMaterial3D).albedo_color = color


static func parse_color(text: Variant, fallback: Color) -> Color:
	if text is String:
		return Color.from_string(text, fallback)
	return fallback
