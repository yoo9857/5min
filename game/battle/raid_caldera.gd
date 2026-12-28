## 메아리 골짜기만의 지표. 전투에서 쓰는 경사와 수로를 공유하되 숲 소품은 설치하지 않는다.
extends "res://game/battle/map_view.gd"

const Crossing := preload("res://game/battle/raid_crossing.gd")

var _paving := ShaderMaterial.new()
var _lava := ShaderMaterial.new()
var _rails: Array[ShaderMaterial] = []
var lamps := PackedVector3Array()


func camera_offset(base: Vector3) -> Vector3:
	return super.camera_offset(base).rotated(Vector3.RIGHT, -0.152)


func set_marks(seat: Vector2, pads: PackedVector2Array) -> void:
	_paving.shader = preload("res://game/battle/raid_paving.gdshader")
	_paving.set_shader_parameter("seat", seat)
	_paving.set_shader_parameter("pad", pads[1])


func build(layout: MapLayout) -> void:
	build_floor(layout)
	build_scenery()


func build_floor(layout: MapLayout, sampled: GroundMesh = null) -> void:
	_ground = sampled
	_layout = layout
	_paving.set_shader_parameter("rock", load("res://art/terrain/landmarks/basalt_cap.png"))
	_paving.set_shader_parameter("lattice", NoiseLattice.texture())
	_paving.set_shader_parameter("plaza", load("res://art/terrain/forest/plaza.png"))
	_paving.set_shader_parameter("paths", load("res://art/map/bell_hollow/splat_b.png"))
	var extent := extent_of(layout)
	_paving.set_shader_parameter("span", extent * 2.0)
	_paving.set_shader_parameter("gate_at", layout.gate_position("northeast"))
	_paving.set_shader_parameter("shrine_at", MapLayout.points(layout.terrain.landmarks)[1])
	var visible_extent := extent.min(Vector2(20.0, 24.0))
	_add_ground(Rect2(-visible_extent, visible_extent * 2.0), _paving, GROUND_CELL)
	_ground.finish(self)


func build_scenery() -> void:
	build_lava()
	build_crossings()


func build_lava() -> void:
	_lava.shader = preload("res://game/battle/raid_lava.gdshader")
	_lava.set_shader_parameter("lattice", NoiseLattice.texture())
	_lava.set_shader_parameter("basalt", load("res://art/terrain/landmarks/basalt_cap.png"))
	_add_river()
	_add_ponds()


func build_crossings() -> void:
	Slices.build([_add_bridges, _add_portals.bind(_layout)])


func _add_bridges() -> void:
	_paving.set_shader_parameter("rail_offset", Crossing.rail_offset(_layout))
	var paving := SurfaceTool.new()
	paving.begin(Mesh.PRIMITIVE_TRIANGLES)
	paving.set_material(_paving)
	var count := 0
	for b: Dictionary in _layout.bridges():
		var crossing := Crossing.new(_layout, b.center, b.dir)
		crossing.paving = paving
		crossing.vertex_count = count
		add_child(crossing.bridge(float(b.back), float(b.front), float(b.deck)))
		count = crossing.vertex_count
		_rails.append(crossing.surface)
		lamps.append_array(crossing.lamps)
	if not _rails.is_empty():
		var decks := MeshInstance3D.new()
		decks.mesh = paving.commit()
		decks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(decks)


func _add_water_mesh(st: SurfaceTool, _pond := false) -> void:
	var molten := MeshInstance3D.new()
	molten.mesh = st.commit()
	molten.material_override = _lava
	molten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(molten)


func impact(remaining: float, radius: float) -> void:
	_paving.set_shader_parameter("shock", Vector2(remaining, radius))


func animate(beat: Vector4, dawn: float, contact: float, charge: Vector2, lane: Vector3) -> void:
	_paving.set_shader_parameter("resonance", Vector3(contact, charge.x, charge.y))
	_paving.set_shader_parameter("beat", beat)
	_paving.set_shader_parameter("phase", _layout.road_phase)
	_paving.set_shader_parameter("dawn", dawn)
	_lava.set_shader_parameter("beat", beat)
	_lava.set_shader_parameter("dawn", dawn)
	_paving.set_shader_parameter("advance", Vector2(lane.y, lane.z))
	for rail: ShaderMaterial in _rails:
		rail.set_shader_parameter("signal_state", Vector4(beat.x, lane.x, lane.y, lane.z * (1.0-dawn)))
