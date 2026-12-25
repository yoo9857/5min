## 한 번의 드로우로 개방 궤적, 날리는 불씨와 주문의 잔광을 합성한다.
extends MeshInstance2D

const MATERIAL := preload("res://game/app/arrival_light.gdshader")
const ARC_COUNT := 3
const SEGMENTS := 48
const PARTICLES := 180
static var _geometry: ArrayMesh
var _ink := ShaderMaterial.new()


func _init() -> void:
	if _geometry == null:
		_geometry = _make_geometry()
	mesh = _geometry
	_ink.shader = MATERIAL
	material = _ink
	hide()


static func _make_geometry() -> ArrayMesh:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var faces := PackedInt32Array()
	for i: int in ARC_COUNT*SEGMENTS+PARTICLES:
		var base := points.size()
		for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			points.append(Vector2(i,0))
			uvs.append(uv)
		faces.append_array(PackedInt32Array([base,base+1,base+2,base,base+2,base+3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = faces
	var geo := ArrayMesh.new()
	geo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	geo.custom_aabb = AABB(Vector3(-100,-100,-1),Vector3(4000,4000,2))
	return geo


func aim(kind: int, tint: Color) -> void:
	_ink.set_shader_parameter("kind",kind)
	_ink.set_shader_parameter("hue",tint)


## 가로 키아트에서는 칼날의 궤적과 보석 자리가 다르다
func span_wide(on: bool) -> void:
	_ink.set_shader_parameter("wide",on)


func light(time: float, span: Vector2, unit: float, picture: Rect2, origin: Vector2, logo: Vector2) -> void:
	scale = Vector2.ONE*unit
	_ink.set_shader_parameter("clock",time)
	_ink.set_shader_parameter("screen",span)
	_ink.set_shader_parameter("picture",Vector4(picture.position.x,picture.position.y,picture.size.x,picture.size.y))
	_ink.set_shader_parameter("focus",origin)
	_ink.set_shader_parameter("badge",logo)
	show()
