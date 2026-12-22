## 주 진입로의 현무암 다리. 탑의 금속 띠와 같은 색으로 가장자리를 묶고 보행 상판의 폭과 높이를 따른다.
extends "res://game/battle/field_structures.gd"

const SKIN := preload("res://game/battle/raid_crossing.gdshader")
const VERGE := Color("45425b")
const BRONZE := Color("9d713e")
const APRON_LENGTH := 1.56
const APRON_ROWS := 8
const APRON_COLS := 12
const GATE_INSET := 0.39
const RING_RADIUS := 7.88
const RAIL := 8
const SHAFT := 9
const FOOT := 10
const CAP := 11

var lamps := PackedVector3Array()

var _insets := Vector2.ZERO
var paving: SurfaceTool
var vertex_count := 0
var surface := ShaderMaterial.new()


static func rail_offset(layout: MapLayout) -> float:
	return layout.road_width * layout.main_scale * 0.5 + 0.26


func bridge(back: float, front: float, deck: float) -> MeshInstance3D:
	surface.shader = SKIN
	surface.set_shader_parameter("basalt", preload("res://art/terrain/landmarks/basalt_cap.png"))
	surface.set_shader_parameter("plaza", preload("res://art/terrain/forest/plaza.png"))
	surface.set_shader_parameter("deck_y", deck)
	_solid.set_material(surface)
	var length := back + front
	var mid := (front - back) * 0.5
	var width := rail_offset(_layout)*2.0
	_footprint(Vector2(0.06, mid), Vector2(width * 1.5, length + 1.7))
	var side := width * 0.5
	surface.set_shader_parameter("rail_offset", side)
	_block(Vector3(0, deck - 0.73, mid), Vector3(width-0.51, 0.65, length), VERGE)
	_insets = Vector2(_landing(-side, front), _landing(side, front))
	for s: float in [-1.0, 1.0]:
		var x := s * side
		var inset := _insets.x if s < 0.0 else _insets.y
		var near := front - inset
		var far := -back + GATE_INSET
		_rail(x, far, near, deck)
		_pillar(Vector3(x,deck,near), 0.92 if inset > 0.4 else 1.0)
		_pillar(Vector3(x,deck,far), 0.85)
	_deck(back, front, side, deck)
	return _finish()


## 안쪽 기둥은 원형 금테와 난간의 교점에, 바깥 기둥은 교대 끝에 세운다.
func _landing(x: float, front: float) -> float:
	var p := _basis * Vector3(x,0,front) - Vector3(0,0,-1.72)
	var along := p.dot(_basis.basis.z)
	var radius_sq := RING_RADIUS * RING_RADIUS
	if p.length_squared() >= radius_sq:
		return 0.18
	return along + sqrt(along * along + radius_sq - p.length_squared())


func _rail(x: float, far: float, near: float, deck: float) -> void:
	var length := near - far - 0.54
	var center := Vector3(x, deck, (near+far)*0.5)
	var count := maxi(3, roundi(length/0.97))
	var step := length/count
	for i: int in count:
		var z := far + 0.27 + (i+0.5)*step
		_block(Vector3(x, deck-0.69, z), Vector3(0.32, 0.868, step-0.004), VERGE.lightened(0.08), RAIL, false)
	_block(center+Vector3.UP*0.155, Vector3(0.164, 0.065, length), BRONZE, CAP, false)
	for side: float in [-1.0, 1.0]:
		var sleeve := center + Vector3(0, 0.018, side*(length*0.5-0.13))
		_block(sleeve+Vector3(0,0,side*0.05), Vector3(0.36, 0.202, 0.33), VERGE, Finish.STONE, false)
		_block(sleeve-Vector3(0, 0, side*0.061), Vector3(0.38, 0.213, 0.064), BRONZE, Finish.METAL, false)


func _pillar(at: Vector3, scale: float) -> void:
	_footprint(Vector2(at.x,at.z),Vector2(1.26,1.24))
	var foot := _rim(at,0.49,0.49,0.281)
	for i: int in foot.size():
		foot[i].y = minf(MapLayout.WATER_LEVEL-0.23, _floor(foot[i].x,foot[i].z)-0.20)
	var sill := _rim(at+Vector3.UP*0.045,0.425,0.425,0.245)
	var seam := _rim(at+Vector3.UP*0.077,0.4,0.4,0.23)
	var base := _rim(at+Vector3.UP*0.082,0.354,0.354,0.20)
	var bevel := _rim(at+Vector3.UP*0.148,0.302,0.31,0.15)
	var belt := _rim(at+Vector3.UP*0.19,0.302,0.31,0.15)
	var neck := _rim(at+Vector3.UP*0.27,0.213,0.22,0.113)
	var crown := _rim(at+Vector3.UP*0.60*scale,0.193,0.19,0.098)
	var lip := _rim(at+Vector3.UP*0.66*scale,0.249,0.25,0.139)
	var rim := _rim(at+Vector3.UP*0.74*scale,0.247,0.25,0.139)
	var socket := _rim(at+Vector3.UP*0.805*scale,0.16,0.16,0.093)
	_join(foot,sill,VERGE,FOOT)
	_join(sill,seam,BRONZE,Finish.METAL)
	_join(seam,base,VERGE.darkened(0.35),Finish.STONE)
	_join(base,bevel,VERGE.lightened(0.22),Finish.STONE)
	_join(bevel,belt,BRONZE,Finish.METAL)
	_join(belt,neck,VERGE.lightened(0.12),Finish.STONE)
	_join(neck,crown,VERGE,SHAFT)
	_join(crown,lip,BRONZE.darkened(0.25),Finish.METAL)
	_join(lip,rim,BRONZE.lightened(0.18),Finish.METAL)
	var cup := _rim(at+Vector3.UP*0.765*scale,0.186,0.186,0.107)
	_join(rim,cup,VERGE.darkened(0.27),Finish.STONE)
	_join(cup,socket,BRONZE,Finish.METAL)
	lamps.append(_basis * (at + Vector3.UP*1.035*scale))
	var shoulder := _rim(at+Vector3.UP*0.99*scale,0.192,0.192,0.112)
	var tip := _rim(at+Vector3.UP*1.42*scale,0.004,0.004,0.002)
	_join(socket,shoulder,GOLD,Finish.FLAME)
	_join(shoulder,tip,GOLD,Finish.FLAME)


## 상판은 광장 좌표계로 굽는다. UV2.x는 기둥까지의 거리(평지와 구분하도록 음수로 저장), y는 교대 밖 거리.
func _deck(back: float, front: float, half: float, deck: float) -> void:
	var rows := ceili((back + front) / 0.64)
	var last := rows + 2 * APRON_ROWS
	var prev := PackedVector3Array()
	for row: int in last + 1:
		var step := row - APRON_ROWS
		var z := lerpf(-back, front, clampf(float(step) / rows, 0.0, 1.0))
		z += (mini(step, 0) + maxi(step - rows, 0)) * APRON_LENGTH / APRON_ROWS
		var reach := maxf(-back - z, z - front)
		var curr := PackedVector3Array()
		var base := vertex_count
		var ramp := _floor(0.0,z) + 0.015 if reach > 0.0 else deck
		for col: int in APRON_COLS + 1:
			var x := half * (2.0 * col / APRON_COLS - 1.0)
			var inset := _insets.x if x < 0.0 else _insets.y
			var joint := minf(z + back - GATE_INSET, front - inset - z)
			var y := deck
			if reach > 0.0:
				var bed := _floor(x,z) - GroundMesh.SINK
				y = lerpf(deck, maxf(ramp, bed + 0.055), smoothstep(0.0,0.64,reach))
				y = lerpf(y,bed-0.09,smoothstep(0.68,APRON_LENGTH,reach))
				var outer := smoothstep(half-0.39,half,absf(x))
				var bury := smoothstep(0.04,0.54,reach) if step < 0 else smoothstep(0.14,0.84,reach)
				y = lerpf(y,bed-0.06,outer*bury)
			if inset > 0.4 and z > front - inset:
				var merge := smoothstep(half-0.36,half,absf(x))*smoothstep(0.0,0.67,-joint)
				y = lerpf(y,_floor(x,z)-GroundMesh.SINK-0.06,merge)
			var point := Vector3(x,y,z)
			curr.append(point)
			paving.set_uv(Vector2(x,z))
			paving.set_uv2(Vector2(-4.0-joint,reach))
			paving.set_normal(Vector3.UP)
			paving.add_vertex(_basis * point)
			vertex_count += 1
			if row > 0 and col > 0:
				var i := base + col - 1
				var a := i - APRON_COLS - 1
				for index: int in [a,a+1,i,a+1,i+1,i]:
					paving.add_index(index)
		if row > 0:
			_buried_edge(prev[0], curr[0])
			_buried_edge(curr[-1], prev[-1])
		prev = curr


func _buried_edge(a: Vector3, b: Vector3) -> void:
	var low_a := Vector3(a.x, minf(a.y - 0.10, _floor(a.x, a.z) - 0.12), a.z)
	var low_b := Vector3(b.x, minf(b.y - 0.10, _floor(b.x, b.z) - 0.12), b.z)
	_face(a, low_a, low_b, b, VERGE, Finish.STONE)

