## 한 관문의 소환 예고·출현·퇴색과 바닥 반사광을 같은 시간으로 갱신한다.
extends Node3D

const FIELD_ART := preload("res://game/battle/field_art.gd")
const STRUCTURE := preload("res://game/battle/field_structures.gd")
const CLEAR_SEC := 4.5

var _arch: ShaderMaterial
var _floor_light: ShaderMaterial
var _back := 0.0
var _lead := 0.0
var _duration := 0.0
var _burst := 0.0
var _hold := 0.0
var _clearance := 0.0


func build(layout: MapLayout, id: String) -> void:
	set_process(false)
	name = "Portal_" + id
	var pos := layout.gate_position(id)
	var inward := layout.gate_inward(id)
	var lateral := absf(pos.x) > layout.half_size.x
	var gate := FIELD_ART.create(layout, FIELD_ART.PORTAL, pos, 0.83 if lateral else 1.0)
	if gate == null:
		add_child(STRUCTURE.new(layout, pos, inward).gate())
		return
	_arch = gate.material_override as ShaderMaterial
	_floor_light = _gate_floor(layout, pos, inward, (gate.mesh as QuadMesh).size.x)
	_back = smoothstep(0.3, 0.9, -inward.y)
	add_child(gate)


## 문의 그림자와 반사광은 실제 길과 같은 격자·삼각형으로 깐다.
func _gate_floor(layout: MapLayout, pos: Vector2, inward: Vector2, width: float) -> ShaderMaterial:
	var steps := ceili(width / MapLayout.HEIGHT_CELL) * 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: int in steps + 1:
		for x: int in steps + 1:
			var offset := (Vector2(x, z) - Vector2.ONE * steps * 0.5) * MapLayout.HEIGHT_CELL
			var p := pos + offset
			st.set_uv(offset / width)
			st.add_vertex(Vector3(p.x, layout.ground_height_at(p) - 0.018, p.y))
			if x < steps and z < steps:
				var k := z * (steps + 1) + x
				for index: int in [k, k+1, k+steps+1, k+1, k+steps+2, k+steps+1]:
					st.add_index(index)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/battle/portal_floor.gdshader")
	mat.render_priority = -10
	mat.set_shader_parameter("inward", inward)
	var floor_light := MeshInstance3D.new()
	floor_light.mesh = st.commit()
	floor_light.material_override = mat
	floor_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_light)
	return mat


func warn(lead_sec: float) -> void:
	if _arch == null:
		return
	_lead = maxf(0.0, lead_sec)
	_duration = _lead
	set_process(true)


func flash() -> void:
	if _arch == null:
		return
	_burst = 1.0
	if _back > 0.0:
		_hold = CLEAR_SEC
	set_process(true)


## 카메라 반대쪽으로 행군하는 적이 문에 가려지지 않도록, 연속 소환 중에는 길을 계속 보여 준다.
func _process(delta: float) -> void:
	if _hold + _clearance > 0.0:
		_hold = maxf(0.0, _hold - delta)
		var rate := 2.1 if _hold > 0.0 else 0.95
		_clearance = move_toward(_clearance, _back if _hold > 0.0 else 0.0, delta * rate)
		_arch.set_shader_parameter("clearance", smoothstep(0.0, 1.0, _clearance))
	_lead = maxf(0.0, _lead - delta)
	_burst = maxf(0.0, _burst - delta * 1.45)
	var charge := 0.0
	if _lead > 0.0:
		var ramp := 1.0 - smoothstep(0.0, 1.3, _lead)
		charge = smoothstep(0.0, 0.32, _duration - _lead) * (0.38 + 0.14 * cos(_lead * 7.0) + 0.48 * ramp)
	var activity := Vector2(charge, _burst)
	_arch.set_shader_parameter("activity", activity)
	_floor_light.set_shader_parameter("activity", activity)
	set_process(_lead + _burst + _hold + _clearance > 0.0)
