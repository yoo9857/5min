## 메아리 골짜기 북벽. 종과 추, 사슬은 한 메시로 묶고 종을 치는 순간에만 매달린 부분을 흔든다.
extends "res://game/battle/field_structures.gd"

const BODY := Color("516169")
const RIM := Color("b67a42")
const LIP := Color("dcaa64")
const PATINA := Color("254147")
const LINKS := Color("705057")
const SEGMENTS := 32
enum Piece { CASE, BAND, TONGUE, CHAIN, BASALT, CREST }

var _metal := ShaderMaterial.new()
var relief := MeshInstance3D.new()


func hang(world: Node3D, seat: Vector3) -> void:
	_metal.shader = preload("res://game/battle/raid_bell.gdshader")
	_metal.render_priority = -30
	_metal.set_shader_parameter("basalt", preload("res://art/terrain/landmarks/basalt_cap.png"))
	_solid.set_material(_metal)
	_profile([
		[0.01,0.28,PATINA], [1.46,0.0,IRON], [1.80,0.0,RIM], [1.87,0.09,LIP],
		[1.86,0.18,RIM], [1.63,0.33,PATINA], [1.52,0.46,RIM], [1.50,0.52,LIP],
		[1.47,0.59,BODY], [1.37,1.04,BODY], [1.26,2.25,BODY], [1.30,2.31,RIM],
		[1.30,2.42,LIP], [1.21,2.48,PATINA], [1.14,2.75,BODY], [1.04,2.79,RIM],
		[1.01,2.89,LIP], [0.77,3.06,RIM], [0.43,3.14,PATINA], [0.35,3.27,LIP],
		[0.01,3.27,RIM]])
	_profile([[0.01,-0.63,IRON],[0.23,-0.45,RIM],[0.29,-0.26,LIP],[0.13,-0.13,RIM],[0.12,0.31,IRON]], true)
	var eye := Vector3(0,3.53,0)
	_link(eye, Vector3.RIGHT, Vector3.UP, 0.51, 0.46, 0.125, RIM)
	for side: float in [-1.0,1.0]:
		var start := eye + Vector3(side*0.4,0.08,0)
		var end := Vector3(side*6.62,4.21,-3.72)
		_pier(end)
		for i: int in 16:
			var k := i/15.0
			var center := start.lerp(end,k) - Vector3.UP * (3.5*k*(1.0-k))
			var along := (end-start + Vector3.UP * (7.0*k-3.5)).normalized()
			var crosswise := along.cross(Vector3.BACK).normalized().rotated(along,0.21 if i%2 == 0 else 1.78)
			_link(center,along,crosswise,0.334,0.195,0.068,LINKS if i%4 else RIM)
	relief.position = seat + Vector3(0.0,8.15,-8.1)
	relief.scale = Vector3.ONE*0.82
	relief.mesh = _solid.commit()
	relief.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	relief.extra_cull_margin = 0.9
	world.add_child(relief)


func _pier(end: Vector3) -> void:
	var p := end + Vector3.FORWARD*0.52
	_block(p + Vector3.DOWN*10.0, Vector3(1.57,10.6,1.64), BODY, Piece.BASALT)
	_block(p + Vector3.DOWN*1.38, Vector3(1.79,0.28,1.81), RIM, Piece.CREST)
	_block(p + Vector3.DOWN*0.91, Vector3(1.63,0.11,1.7), RIM, Piece.CREST)
	_block(p + Vector3.UP*0.51, Vector3(1.94,0.36,1.96), RIM, Piece.CREST)
	_block(p + Vector3.UP*0.85, Vector3(1.42,0.34,1.48), BODY, Piece.BASALT)
	_join(_rim(p + Vector3.UP*1.18,0.69,0.69,0.35),_rim(p + Vector3.UP*2.31,0.05,0.05,0.026),RIM,Piece.CREST)
	_link(p + Vector3.BACK*0.92,Vector3.RIGHT,Vector3.UP,0.46,0.46,0.116,LIP)


func resonate(beat: Vector4, charge: Vector2, dawn: float) -> void:
	_metal.set_shader_parameter("beat", beat)
	_metal.set_shader_parameter("seals", Vector3(charge.x, charge.y, dawn))


func _profile(rows: Array, tongue := false) -> void:
	var last := PackedVector3Array()
	for row: Array in rows:
		var ring := PackedVector3Array()
		for i: int in SEGMENTS:
			var angle := TAU*(i+0.5)/SEGMENTS
			ring.append(Vector3(sin(angle)*float(row[0]),float(row[1]),cos(angle)*float(row[0])))
		if not last.is_empty():
			var kind := Piece.CASE if row[2] == BODY else Piece.BAND
			_join(last,ring,row[2],Piece.TONGUE if tongue else kind)
		last = ring


func _link(at: Vector3, axis: Vector3, radial: Vector3, a: float, b: float, thickness: float, tint: Color) -> void:
	var last := PackedVector3Array()
	var normal := axis.cross(radial)*thickness
	for j: int in 11:
		var angle := TAU*j/10.0
		var point := at + axis*(cos(angle)*a) + radial*(sin(angle)*b)
		var out := (axis*(cos(angle)*b) + radial*(sin(angle)*a)).normalized()*thickness
		var section := PackedVector3Array([point+out,point+normal,point-out,point-normal])
		if j > 0:
			_join(last,section,tint,Piece.CHAIN)
		last = section

