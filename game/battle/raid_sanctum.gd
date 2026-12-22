## 해와 달의 수정 받침과 발판 테두리. 한 메시에서 수정은 금속 받침에 고정하고 회전과 반동을 따로 준다.
extends "res://game/battle/field_structures.gd"

const FINISH := preload("res://game/battle/raid_sanctum.gdshader")
const ART := preload("res://game/battle/field_art.gd")
const Caldera := preload("res://game/battle/raid_caldera.gd")
const Bell := preload("res://game/battle/raid_bell.gd")
const EDGE := Color("f6ba61")
const SHRINE_SIZE := Vector2(2.02, 2.03)
const TRIM_GRID := 10
enum Part { SHRINE, PAD, ROUTE }

var _finish_mat := ShaderMaterial.new()
var _clock := 0.0
var _charge := Vector2.ZERO
var _spin := Vector2(0.0, 0.36)
var _pulse := 0.0
var _fracture := 0.0
var _dawn := 0.0
var _broken := false
var _cycle: RaidTimeline
var _dragon: RaidDragon
var _falls := ShaderMaterial.new()
var _ground: Caldera
var _horizon := preload("res://game/battle/raid_horizon.gd").new()
var _bell: Bell


func build_pads(world: Node3D, cycle: RaidTimeline, seat: Vector3, dragon: RaidDragon, ground: Caldera) -> void:
	_ground = ground
	_cycle = cycle
	_dragon = dragon
	var atlas := ART.texture(ART.ARCANA)
	_finish_mat.shader = FINISH
	_finish_mat.set_shader_parameter("atlas", atlas)
	_finish_mat.set_shader_parameter("shrine", ART.uv_rect(atlas, ART.REGIONS[1]))
	_finish_mat.set_shader_parameter("seal", ART.uv_rect(atlas, ART.SEAL))
	_finish_mat.set_shader_parameter("shrine_size", SHRINE_SIZE)
	_finish_mat.set_shader_parameter("seat", seat)
	_solid.set_material(_finish_mat)
	var marks := PackedVector2Array([Vector2(-5.15, -0.28), Vector2(5.15, -0.28)])
	for side: int in 2:
		_trim(cycle.pads[side], float(cycle.cfg.pad_radius) + 0.46)
		var mark := marks[side]
		var foot := Vector3(mark.x, _layout.height_at(mark), mark.y)
		_footprint(mark + Vector2(0.0, 0.016), Vector2(2.16, 0.88))
		var mid := foot + Vector3.UP * SHRINE_SIZE.y * 0.42
		var x := Vector3.RIGHT * SHRINE_SIZE.x * 0.5
		var y := Vector3.UP * SHRINE_SIZE.y * 0.5
		_face(mid - x + y, mid - x - y, mid + x - y, mid + x + y, Color.WHITE, Part.SHRINE)
	var solid := _finish()
	solid.extra_cull_margin = 2.0
	world.add_child(solid)
	_horizon.build(world, seat, _layout, ground.lamps)


func hang_bell(world: Node3D, seat: Vector3) -> void:
	_bell = Bell.new(_layout, Vector2.ZERO, Vector2.DOWN)
	_bell.hang(world, seat)
	_cascade(world)
	_routes(world)
	_cycle.attuned.connect(_attune)
	_cycle.impact.connect(_echo)
	advance(0.0)


## 발판의 그림 아래에 원화에서 잘라 낸 금속 띠를 바닥 기복에 따라 붙인다.
## RaidArena의 발동·경고 표식보다 아래로 두어 같은 자리에 그려져도 깜박이지 않는다.
func _trim(center: Vector2, radius: float) -> void:
	_solid.set_normal(Vector3.UP)
	_solid.set_color(Color.WHITE)
	_solid.set_uv2(Vector2(Part.PAD, 0.0))
	for row: int in TRIM_GRID + 1:
		for col: int in TRIM_GRID + 1:
			var uv := Vector2(float(col) / TRIM_GRID, float(row) / TRIM_GRID)
			var p := center + (2.0 * uv - Vector2.ONE) * radius
			_solid.set_uv(uv)
			_solid.add_vertex(Vector3(p.x, _layout.height_at(p) + 0.012, p.y))
			var k := _solid_count
			if row > 0 and col > 0:
				for idx: int in [k - TRIM_GRID - 2, k - 1, k, k, k - TRIM_GRID - 1, k - TRIM_GRID - 2]:
					_solid.add_index(idx)
			_solid_count += 1


func _attune(side: int) -> void:
	_charge[side] = 1.0


func _echo(_stone: float, _hero: float) -> void:
	_pulse = 1.0


func land() -> void:
	_pulse = 1.0


func show_bell(visible: bool) -> void:
	_bell.relief.visible = visible


func recoil(ages: Vector2) -> void:
	_finish_mat.set_shader_parameter("strike_age", ages)


func advance(delta: float) -> void:
	_clock += delta
	var contact := _dragon.footprint() if is_instance_valid(_dragon) else Vector2.ZERO
	_pulse = maxf(0.0, _pulse - delta * 0.68)
	_charge = (_charge - Vector2.ONE * delta * 0.36).max(Vector2.ZERO)
	if _cycle.broken and not _broken:
		_pulse = 1.0
	_broken = _cycle.broken
	_fracture = move_toward(_fracture, _cycle.phase - 1.0 + float(_broken), delta * 1.2)
	_dawn = move_toward(_dawn, 1.0 if _cycle.hp <= 0.0 else 0.0, delta * 0.83)
	var t := _cycle.time
	var surge := smoothstep(float(_cycle.cfg.lock_sec), float(_cycle.cfg.echo_sec), t)
	var danger := surge * (1.0 - smoothstep(float(_cycle.cfg.echo_sec), float(_cycle.cfg.echo_sec) + 0.24, t))
	var beat := Vector4(_clock, _fracture, _pulse, danger)
	_finish_mat.set_shader_parameter("beat", beat)
	_spin = (_spin + (Vector2.ONE * 1.14 + _charge * 3.8) * delta).posmod(TAU)
	_finish_mat.set_shader_parameter("spin", _spin)
	_finish_mat.set_shader_parameter("charge", _charge)
	_finish_mat.set_shader_parameter("release", _dawn)
	_horizon.advance(delta, beat, _dawn)
	_bell.resonate(beat, _charge, _dawn)
	var open := 1.0 - smoothstep(5.0, 10.0, t)
	var lane := Vector3(_cycle.phase, _cycle.main_side, open if _cycle.elapsed > 0 else 0.0)
	_ground.animate(beat, _dawn, contact.x, _charge, lane)
	_falls.set_shader_parameter("beat", beat)
	_falls.set_shader_parameter("release", _dawn)
	_finish_mat.set_shader_parameter("lane", lane)


func _cascade(world: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_falls.shader = preload("res://game/battle/raid_falls.gdshader")
	_falls.set_shader_parameter("lattice", NoiseLattice.texture())
	_falls.render_priority = -14
	st.set_material(_falls)
	for ribbon: Array in [[-5.88,-9.82,4.56,1.18], [5.88,-9.82,5.08,1.03]]:
		for i: int in 12:
			for q: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE]:
				var u := q.x
				var v := (float(i) + q.y) / 12.0
				var x := float(ribbon[0]) + float(ribbon[3]) * (u - 0.5) * (0.8 + 0.26 * v)
				var y := lerpf(float(ribbon[2]), -0.75, v * v)
				var z := lerpf(-16.5, float(ribbon[1]), pow(v, 0.61))
				st.set_uv(Vector2(u, v))
				st.add_vertex(Vector3(x, y, z))
	var falls := MeshInstance3D.new()
	falls.mesh = st.commit()
	falls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(falls)


## 출발 관문에서 실제로 열리는 갈림길에만 불을 켠다.
func _routes(world: Node3D) -> void:
	_solid = SurfaceTool.new()
	_solid_count = 0
	_solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_solid.set_material(_finish_mat)
	for edge: Dictionary in _layout.edges:
		var path: PackedVector2Array = edge.points
		var dist := 0.0
		var next := 0.48
		for i: int in range(1, path.size()):
			var segment := path[i - 1].distance_to(path[i])
			var dir := path[i - 1].direction_to(path[i])
			while next < dist + segment:
				var at := path[i - 1] + dir * (next - dist)
				if at.length() > 2.6:
					var point := Vector3(at.x, _layout.height_at(at) + 0.056, at.y)
					var front := Vector3(dir.x, 0, dir.y)
					for side: float in [-1, 1]:
						var rim := point + front.cross(Vector3.UP) * side * 0.23
						var k := float(edge.phases[0]) if not edge.phases.is_empty() else 0.0
						_face(point + front * 0.14, point, rim - front * 0.14, rim, EDGE, Part.ROUTE, k, k)
				next += 1.02
			dist += segment
	var routes := MeshInstance3D.new()
	routes.mesh = _solid.commit()
	routes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(routes)
