## 인물 위에서 움직이는 제목과 잿불룡. 멀티 프레임 초상화에서 보통 자세의 영역만 읽는다.
extends Node2D

const GUARD := preload("res://game/app/arrival_guardian.gdshader")
const COAT := preload("res://game/app/arrival_title.gdshader")
var _guardian := MeshInstance2D.new()
var _nameplate := Sprite2D.new()
var _skin := ShaderMaterial.new()
var _foil := ShaderMaterial.new()


func _init() -> void:
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE
	plane.subdivide_width = 66
	plane.subdivide_depth = 56
	_guardian.mesh = plane
	_skin.shader = GUARD
	_guardian.material = _skin
	_foil.shader = COAT
	_nameplate.material = _foil
	add_child(_guardian)
	add_child(_nameplate)
	clear()


func show_dragon(art: AtlasTexture, center: Vector2, size_px: float, age: float) -> void:
	if _guardian.texture != art.atlas:
		_guardian.texture = art.atlas
		var uv := Rect2(art.region.position/art.atlas.get_size(),art.region.size/art.atlas.get_size())
		_skin.set_shader_parameter("region",Vector4(uv.position.x,uv.position.y,uv.size.x,uv.size.y))
	_skin.set_shader_parameter("clock",age)
	_guardian.scale = Vector2.ONE*size_px
	_guardian.position = center
	_guardian.show()


func show_title(art: Texture2D, center: Vector2, width: float, age: float, opacity: float) -> void:
	_nameplate.texture = art
	_nameplate.position = center
	_nameplate.scale = Vector2.ONE*(width/art.get_width())
	_nameplate.self_modulate.a = opacity
	_foil.set_shader_parameter("time_s",age)
	_nameplate.show()


func clear() -> void:
	_guardian.hide()
	_guardian.texture = null
	_nameplate.hide()
	_nameplate.texture = null
