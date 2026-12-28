## 3장의 석축과 물: 벽 · 길 테두리 돌 · 수로의 턱 · 돌다리 · 물 · 등불의 빛무리 (자리는 court_plan.gd, 그림은 art/terrain/sluice).
## 그림 띠 하나가 표면 하나다: 한 전장의 석축은 메시 하나 · 그리기 호출 대여섯 번으로 끝난다.
extends RefCounted

const Slices := preload("res://core/slices.gd")
const STONE := preload("res://game/battle/court_stone.gdshader")
const WATER := preload("res://game/battle/court_water.gdshader")
const HALO := preload("res://game/battle/court_halo.gdshader")
const BEAM := preload("res://game/battle/court_beam.gdshader")
const PLAN := preload("res://game/battle/court_plan.gd")
const WATER_NET := "res://art/terrain/water_net.png"
const MARKS := "res://art/terrain/landmarks/floor_marks.png"
const STRIPS := "res://art/terrain/sluice/%s.png"
const ROUND := "res://art/terrain/landmarks/round.png"
const MEDAL := "res://art/terrain/landmarks/medal.png"
const MEDALS := 12
## 눕힌 돌이 바닥에서 뜬 높이 · 길 테두리와 수로 턱의 폭
const LIFT := 0.035
const KERB_WIDE := 0.46
## 턱돌은 물 바깥에 놓인다: 물 위로 나오면 북쪽 석축의 안쪽 면을 가린다
const QUAY_WIDE := 0.62
## 윗돌 그림을 길이로 줄이는 몫: 돌 하나가 벽 두께만큼만 길다
const CAP_TIGHT := 0.56
const PARAPET := Vector2(0.44, 0.52)
## 나무다리 들보의 두께 · 높이, 바위 윗면 그림 한 장의 크기, 겹치는 윗돌 사이의 높이 차
const TIMBER := Vector2(0.24, 0.42)
const ROCK_TILE := 8.0
const STACK := 0.008
## 섬 위의 길 빛깔 (data/config/terrain/isle.json road) · 상판은 길보다 이만큼 옅게 잡아야 같은 빛으로 보인다
const ISLE_ROAD := Color(0.92, 0.86, 0.86)
const DECK_PALE := 0.82
## 등불의 빛깔 (선형)
const LAMP := Color(1.0, 0.36, 0.075)
enum { FLAT, FACE, ARCH }

var _plan: PLAN
var _layout: MapLayout
var _tools: Dictionary[String, SurfaceTool] = {}
var _spans: Dictionary[String, float] = {}
var _lights: Array[Vector4] = []


## 바닥 재질 한 벌에 거리 그림 · 물빛 · 둥근 광장과 방바닥의 문양을 준다 (GroundMesh 가 사본마다 부른다)
static func dress(mat: ShaderMaterial, layout: MapLayout) -> void:
	mat.set_shader_parameter("ground_map", layout.court.picture())
	mat.set_shader_parameter("map_frame", layout.court.frame())
	mat.set_shader_parameter("reach", PLAN.REACH)
	mat.set_shader_parameter("water_glow", float(layout.lighting.get("water_glow", 0.0)))
	mat.set_shader_parameter("relief", float(layout.lighting.get("relief", 1.0)))
	var plaza: Array = layout.terrain.get("plaza", [])
	if plaza.size() == 3 and ResourceLoader.exists(ROUND):
		mat.set_shader_parameter("plaza_map", load(ROUND))
		mat.set_shader_parameter("plaza", Vector3(plaza[0], plaza[1], float(plaza[2]) - KERB_WIDE * 0.35))
		mat.set_shader_parameter("plaza_tint", layout.tone("round", Color.WHITE))
	var medals := PackedVector3Array()
	for row: Array in layout.court.list("medals").slice(0, MEDALS):
		medals.append(Vector3(row[0], row[1], row[2]))
	if not medals.is_empty() and ResourceLoader.exists(MEDAL):
		mat.set_shader_parameter("medal_map", load(MEDAL))
		mat.set_shader_parameter("medal_count", medals.size())
		mat.set_shader_parameter("medal_power", float(layout.lighting.get("medal_power", 1.0)))
		medals.resize(MEDALS)
		mat.set_shader_parameter("medals", medals)


func build(field: Node3D, layout: MapLayout) -> void:
	_layout = layout
	_plan = layout.court
	for row: Array in _plan.list("lamps"):
		_lights.append(Vector4(row[0], row[1], row[2], row[3]))
	var steps: Array[Callable] = [_water.bind(field)]
	for ring: PackedVector2Array in _plan.kerbs:
		steps.append(_kerb.bind(ring))
	steps.append(_borders)
	for rim: PackedVector2Array in _plan.rims:
		steps.append(_rim.bind(rim))
	steps.append_array([_marks, _masonry])
	for bridge: Dictionary in layout.bridges():
		steps.append(_footbridge.bind(bridge) if bridge.has("wood") else _bridge.bind(bridge))
	steps.append(_finish.bind(field))
	Slices.build(steps)


## 물가와 광장의 둘레 (섬에는 없다)
func _borders() -> void:
	var layout := _layout
	if not _plan.isle():
		for ring: PackedVector2Array in _plan.pools:
			for rim: PackedVector2Array in Geometry2D.offset_polygon(ring, QUAY_WIDE * 0.5 - 0.05, Geometry2D.JOIN_MITER):
				_ribbon("quay", rim, QUAY_WIDE, true, func(_p: Vector2) -> float: return LIFT * 2.0)
			_drop(ring)
	if not _plan.isle():
		var plaza: Array = layout.terrain["plaza"]
		var hoop := PackedVector2Array()
		for i: int in 72:
			hoop.append(Vector2(plaza[0], plaza[1]) + Vector2.from_angle(TAU * i / 72.0) * (float(plaza[2]) - KERB_WIDE * 0.35))
		_ribbon("kerb", hoop, KERB_WIDE * 0.8, true, func(p: Vector2) -> float: return layout.height_at(p) + LIFT * 0.4)


func _rim(rim: PackedVector2Array) -> void:
	var loop := rim[0].distance_to(rim[rim.size() - 1]) < 0.01
	_ribbon("quay" if _plan.isle() else "kerb", rim.slice(0, rim.size() - 1) if loop else rim, KERB_WIDE, loop, func(p: Vector2) -> float: return _layout.height_at(p) + LIFT * 0.6)


func _finish(field: Node3D) -> void:
	var mesh := ArrayMesh.new()
	for id: String in _tools:
		_tools[id].index()
		_tools[id].commit(mesh)
	var node := MeshInstance3D.new()
	node.name = "Stonework"
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.add_child(node)
	_beams(field)


## 길의 테두리 돌: 다리 위에서는 난간이 대신하므로 비운다
func _kerb(ring: PackedVector2Array) -> void:
	var id := "quay" if _plan.isle() else "kerb"
	var lift := func(p: Vector2) -> float: return _layout.height_at(p) + LIFT
	var line := even(ring, true, 0.5)
	var spans := _layout.bridges()
	var open := PackedInt32Array()
	for i: int in line.size():
		if spans.any(func(b: Dictionary) -> bool: return _over(b, line[i])):
			open.append(i)
	if open.is_empty():
		_ribbon(id, ring, KERB_WIDE, true, lift)
		return
	for k: int in open.size():
		var from := open[k]
		var to := open[(k + 1) % open.size()] + (line.size() if k == open.size() - 1 else 0)
		if to - from < 3:
			continue
		var run := PackedVector2Array()
		for i: int in range(from + 1, to):
			run.append(line[i % line.size()])
		_ribbon(id, run, KERB_WIDE, false, lift)


func _over(b: Dictionary, p: Vector2) -> bool:
	var away: Vector2 = p - b["center"]
	var dir: Vector2 = b["dir"]
	return absf(away.dot(dir)) < float(b["front"]) + 0.3 and absf(away.cross(dir)) < _layout.road_width


func _strip(id: String) -> SurfaceTool:
	if _tools.has(id):
		return _tools[id]
	var tex := load(_road()["texture"] if id == "deck" else MARKS if id == "marks" else STRIPS % id) as Texture2D
	var mat := ShaderMaterial.new()
	mat.shader = STONE
	mat.set_shader_parameter("paint", tex)
	mat.set_shader_parameter("tint", _layout.tone(id, _layout.tone("stone", Color.WHITE)))
	mat.set_shader_parameter("saturation", float(_layout.lighting.get("stone_saturation", 1.0)))
	if id == "deck":
		_match_road(mat)
	mat.set_shader_parameter("power", float((_layout.lighting.get("stone_power", {}) as Dictionary).get(id, 1.0)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	_tools[id] = st
	_spans[id] = float(tex.get_width()) / maxf(1.0, tex.get_height()) * (CAP_TIGHT if id == "cap" else 1.0) if tex != null else 4.0
	return st


func _lit(at: Vector3) -> Color:
	var sum := Color(0, 0, 0)
	for i: int in _lights.size():
		var light := _lights[i]
		var near := 1.0 - Vector2(at.x - light.x, at.z - light.y).length() / (light.z * 1.35)
		if near > 0.0:
			sum += LAMP * near * near * light.w * 1.5
	return sum


func _road() -> Dictionary:
	return MapView.SET.config(str(_layout.terrain.get("set", MapView.DEFAULT_TERRAIN_SET)))["layers"]["road"]


## 다리의 상판은 이어지는 길과 같은 빛깔이다: 지형 세트의 길(road) 이 섬의 길에서 달라진 만큼 물들인다
func _match_road(mat: ShaderMaterial) -> void:
	var road := _road()
	var tone := _layout.tone("deck", Color.WHITE)
	var tint: Array = road["tint"]
	mat.set_shader_parameter("tint", Color(tone.r * float(tint[0]) / ISLE_ROAD.r, tone.g * float(tint[1]) / ISLE_ROAD.g, tone.b * float(tint[2]) / ISLE_ROAD.b))
	mat.set_shader_parameter("saturation", float(road["saturation"]) * DECK_PALE)


## decks = 다리 옆면의 네 귀에서 잰 상판의 높이 (홍예가 그 밑에 파인다)
func _quad(st: SurfaceTool, spots: Array[Vector3], uvs: Array[Vector2], normal: Vector3, kind: int, seconds: Array[float], decks := Vector2.ZERO) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		var shine := _lit(spots[i] + normal * 0.5)
		shine.a = decks.x if i < 2 else decks.y
		st.set_color(shine)
		st.set_uv(uvs[i])
		st.set_uv2(Vector2(kind, seconds[i]))
		st.add_vertex(spots[i])


## 선을 따라 눕힌 띠. 모퉁이는 두 토막의 결을 이등분해 잇는다
func _ribbon(id: String, path: PackedVector2Array, wide: float, closed: bool, lift: Callable) -> void:
	var st := _strip(id)
	var line := even(path, closed, 0.7)
	var long := _spans[id] * wide
	var count := line.size()
	var run := 0.0
	var last: Array[Vector3] = []
	for i: int in count + (1 if closed else 0):
		var at := line[i % count]
		var before := line[(i - 1 + count) % count] if closed or i > 0 else at
		var after := line[(i + 1) % count] if closed or i < count - 1 else at
		var a := (at - before).normalized() if at != before else (after - at).normalized()
		var b := (after - at).normalized() if after != at else a
		var side := Vector2(-(a.y + b.y), a.x + b.x).normalized() if a.dot(b) > -0.96 else Vector2(-a.y, a.x)
		side *= wide * 0.5 / maxf(0.55, side.dot(Vector2(-a.y, a.x)))
		var next: Array[Vector3] = []
		for way: float in [-1.0, 1.0]:
			var p := at + side * way
			next.append(Vector3(p.x, lift.call(p), p.y))
		if i > 0:
			var u0 := run / long
			run += at.distance_to(before)
			var u1 := run / long
			_quad(st, [last[0], last[1], next[1], next[0]], [Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0)], Vector3.UP, FLAT, [0.0, 0.0, 0.0, 0.0])
		last = next


## 물속으로 내려가는 석축의 안쪽 면: 카메라가 보는 쪽(북쪽 가장자리)만
func _drop(ring: PackedVector2Array) -> void:
	for i: int in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var out := Vector2(-(b - a).y, (b - a).x).normalized()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.05, ring):
			_face(a, b, out, LIFT, -PLAN.BED, 0.55, true)


## 세운 돌 한 면. 면이 카메라 쪽을 보지 않으면 짓지 않는다
func _face(a: Vector2, b: Vector2, out: Vector2, top: float, foot: float, share := 1.0, deep := false) -> void:
	if out.y < -0.30 or a.distance_to(b) < 0.02:
		return
	var st := _strip("wall")
	var long := _spans["wall"] * PLAN.WALL_HIGH
	var steps := maxi(1, ceili(a.distance_to(b) / 1.4))
	var way := (b - a).normalized()
	var from := a.dot(way)
	for i: int in steps:
		var p := a.lerp(b, float(i) / steps)
		var q := a.lerp(b, float(i + 1) / steps)
		var u0 := (from + p.distance_to(a)) / long
		var u1 := (from + q.distance_to(a)) / long
		var shade := 0.75 if deep else 0.0
		_quad(st, [Vector3(p.x, top, p.y), Vector3(p.x, foot, p.y), Vector3(q.x, foot, q.y), Vector3(q.x, top, q.y)],
				[Vector2(u0, 0), Vector2(u0, share), Vector2(u1, share), Vector2(u1, 0)], Vector3(out.x, 0, out.y), FACE, [shade, 1.0, 1.0, shade])


## 던전은 속이 꽉 찬 바위를 파낸 방이다: 바위의 윗면 · 방을 두른 앞면 · 윗돌 · 모퉁이 기둥.
## 겹치는 윗돌은 저마다 STACK 만큼 높이가 달라 서로 번갈아 비치지 않는다 (같은 높이면 걸을 때 반짝거린다)
func _masonry() -> void:
	for row: Array in _plan.list("tops"):
		var ring: Array[Vector3] = [Vector3(row[0], row[4], row[1]), Vector3(row[2], row[4], row[1]), Vector3(row[2], row[4], row[3]), Vector3(row[0], row[4], row[3])]
		var uvs: Array[Vector2] = []
		for at: Vector3 in ring:
			uvs.append(Vector2(at.x, at.z) / ROCK_TILE)
		_quad(_strip("rock"), ring, uvs, Vector3.UP, FLAT, [0.0, 0.0, 0.0, 0.0])
	for mass: Dictionary in _plan.list("masses"):
		for raw: Array in mass["rings"]:
			var ring := MapLayout.points(raw)
			for i: int in ring.size():
				var a := ring[i]
				var b := ring[(i + 1) % ring.size()]
				_face(a, b, Vector2((b - a).y, -(b - a).x).normalized(), float(mass["high"]), -0.06)
	var lift := STACK
	for wall: Dictionary in _plan.walls:
		var path: PackedVector2Array = wall["path"]
		var top := float(wall["high"]) + lift
		_ribbon("cap", path.slice(0, path.size() - 1) if wall["closed"] else path, float(wall["wide"]) + 0.16, wall["closed"], func(_p: Vector2) -> float: return top)
		lift += STACK
	for row: Array in _plan.list("posts"):
		_post(Vector2(row[0], row[1]), row[2], float(row[3]) + lift)
		lift += STACK


## 네모 기둥: 윗돌 하나와 카메라가 보는 세 면
func _post(at: Vector2, wide: float, high: float) -> void:
	var h := wide * 0.5
	var ring := PackedVector2Array([at + Vector2(-h, -h), at + Vector2(h, -h), at + Vector2(h, h), at + Vector2(-h, h)])
	for i: int in 4:
		var a := ring[i]
		var b := ring[(i + 1) % 4]
		_face(a, b, ((a + b) * 0.5 - at).normalized(), high, -0.06)
	var st := _strip("cap")
	var brim := h + 0.09
	_quad(st, [Vector3(at.x - brim, high + 0.01, at.y - brim), Vector3(at.x - brim, high + 0.01, at.y + brim), Vector3(at.x + brim, high + 0.01, at.y + brim), Vector3(at.x + brim, high + 0.01, at.y - brim)],
			[Vector2(0.150, 0), Vector2(0.150, 1), Vector2(0.292, 1), Vector2(0.292, 0)], Vector3.UP, FLAT, [0.0, 0.0, 0.0, 0.0])


## 좁은 물길에 걸친 나무다리: 가로로 깐 널빤지와 양옆의 들보. 카메라를 따라 돌지 않고 물길을 가로질러 누워 있다
func _footbridge(b: Dictionary) -> void:
	var center: Vector2 = b["center"]
	var dir: Vector2 = b["dir"]
	var side := Vector2(-dir.y, dir.x)
	var long := float(b["front"]) + 0.45
	var half := _layout.road_width * _layout.side_scale * 0.5 - TIMBER.x
	var top := float(b["deck"]) + 0.02
	var span := _spans_of("plank") * half * 2.0
	var plan := func(x: float, z: float, y: float) -> Vector3:
		var p := center + side * x + dir * z
		return Vector3(p.x, y, p.y)
	_quad(_strip("plank"), [plan.call(-half, -long, top), plan.call(half, -long, top), plan.call(half, long, top), plan.call(-half, long, top)],
			[Vector2(-long / span, 0), Vector2(-long / span, 1), Vector2(long / span, 1), Vector2(long / span, 0)], Vector3.UP, FLAT, [0.0, 0.0, 0.0, 0.0])
	var log_span := _spans_of("beam") * TIMBER.y
	var ends := [Vector2(-long / log_span, 0), Vector2(long / log_span, 0)]
	for way: float in [-1.0, 1.0]:
		var near := way * half
		var far := way * (half + TIMBER.x)
		var crown := top + 0.10
		_quad(_strip("beam"), [plan.call(near, -long, crown), plan.call(far, -long, crown), plan.call(far, long, crown), plan.call(near, long, crown)],
				[ends[0], ends[0] + Vector2(0, 0.5), ends[1] + Vector2(0, 0.5), ends[1]], Vector3.UP, FLAT, [0.0, 0.0, 0.0, 0.0])
		for edge: float in [near, far]:
			_quad(_strip("beam"), [plan.call(edge, -long, crown), plan.call(edge, -long, crown - TIMBER.y), plan.call(edge, long, crown - TIMBER.y), plan.call(edge, long, crown)],
					[ends[0], ends[0] + Vector2(0, 1), ends[1] + Vector2(0, 1), ends[1]], Vector3(side.x, 0, side.y) * way, FACE, [0.2, 0.9, 0.9, 0.2])
		for end: float in [-long, long]:
			_quad(_strip("beam"), [plan.call(near, end, crown), plan.call(near, end, crown - TIMBER.y), plan.call(far, end, crown - TIMBER.y), plan.call(far, end, crown)],
					[Vector2.ZERO, Vector2(0, 1), Vector2(0.03, 1), Vector2(0.03, 0)], Vector3(dir.x, 0, dir.y) * signf(end), FACE, [0.2, 0.9, 0.9, 0.2])


## 바닥에 누운 장식 (배수구 · 깨진 돌 · 분필 지도 …): [x, z, 가로, 세로, 그림의 왼쪽 · 위 · 오른쪽 · 아래]. 그림은 똑바로 위에서 본 것이라 바닥에 눕혀 깐다
func _marks() -> void:
	for row: Array in _plan.list("marks"):
		var at := Vector2(row[0], row[1])
		var half := Vector2(row[2], row[3]) * 0.5
		var spots: Array[Vector3] = []
		var uvs: Array[Vector2] = []
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := at + corner * half
			spots.append(Vector3(p.x, _layout.height_at(p) + LIFT * 0.3, p.y))
			uvs.append(Vector2(row[6] if corner.x > 0.0 else row[4], row[7] if corner.y > 0.0 else row[5]))
		_quad(_strip("marks"), spots, uvs, Vector3.UP, FLAT, [0.0, 0.0, 0.0, 0.0])


func _spans_of(id: String) -> float:
	_strip(id)
	return _spans[id]


## 홍예다리: 길과 같은 판돌 상판, 양옆의 낮은 난간, 물에 선 옆면의 아치
func _bridge(b: Dictionary) -> void:
	var center: Vector2 = b["center"]
	var dir: Vector2 = b["dir"]
	var side := Vector2(-dir.y, dir.x)
	var long := float(b["front"]) + 0.35
	var half := _layout.road_width * (_layout.main_scale if b["main"] else _layout.side_scale) * 0.5
	var deck := _strip("deck")
	var steps := maxi(4, ceili(long * 2.0 / 0.6))
	var arches := maxf(1.0, roundf(long * 2.0 / 3.4))
	for i: int in steps:
		var z0 := lerpf(-long, long, float(i) / steps)
		var z1 := lerpf(-long, long, float(i + 1) / steps)
		var spots: Array[Vector3] = []
		var uvs: Array[Vector2] = []
		for corner: Vector2 in [Vector2(-half, z0), Vector2(half, z0), Vector2(half, z1), Vector2(-half, z1)]:
			var p := center + side * corner.x + dir * corner.y
			spots.append(Vector3(p.x, _layout.height_at(center + dir * corner.y) + 0.015, p.y))
			uvs.append(p / 6.0)
		_quad(deck, spots, uvs, Vector3.UP, FLAT, [0.0, 0.0, 0.0, 0.0])
		for way: float in [-1.0, 1.0]:
			_parapet(center, dir, side * way, half, z0, z1, long, arches)
	for way: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			_post(center + side * way * (half + PARAPET.x * 0.5) + dir * end * long, PARAPET.x + 0.30, _layout.height_at(center + dir * end * long) + 0.86)


func _parapet(center: Vector2, dir: Vector2, out: Vector2, half: float, z0: float, z1: float, long: float, arches: float) -> void:
	var y0 := _layout.height_at(center + dir * z0) + PARAPET.y
	var y1 := _layout.height_at(center + dir * z1) + PARAPET.y
	var a := center + dir * z0 + out * half
	var b := center + dir * z1 + out * half
	var wide := out * PARAPET.x
	var cap := _strip("cap")
	var long_cap := _spans["cap"] * PARAPET.x
	_quad(cap, [Vector3(a.x, y0, a.y), Vector3(a.x + wide.x, y0, a.y + wide.y), Vector3(b.x + wide.x, y1, b.y + wide.y), Vector3(b.x, y1, b.y)],
			[Vector2(z0 / long_cap, 0), Vector2(z0 / long_cap, 1), Vector2(z1 / long_cap, 1), Vector2(z1 / long_cap, 0)], Vector3.UP, FLAT, [0.0, 0.0, 0.0, 0.0])
	var wall := _strip("wall")
	var long_wall := _spans["wall"] * PLAN.WALL_HIGH
	if out.y < 0.30:
		_quad(wall, [Vector3(a.x, y0, a.y), Vector3(a.x, y0 - PARAPET.y, a.y), Vector3(b.x, y1 - PARAPET.y, b.y), Vector3(b.x, y1, b.y)],
				[Vector2(z0 / long_wall, 0), Vector2(z0 / long_wall, 0.25), Vector2(z1 / long_wall, 0.25), Vector2(z1 / long_wall, 0)], Vector3(-out.x, 0, -out.y), FACE, [0.0, 0.7, 0.7, 0.0])
	if out.y > -0.45:
		var u0 := (z0 + long) / (long * 2.0) * arches
		var u1 := minf((z1 + long) / (long * 2.0) * arches, floorf(u0) + 0.9999)
		var p := a + wide
		var q := b + wide
		_quad(wall, [Vector3(p.x, y0, p.y), Vector3(p.x, -0.75, p.y), Vector3(q.x, -0.75, q.y), Vector3(q.x, y1, q.y)],
				[Vector2(z0 / long_wall, 0), Vector2(z0 / long_wall, 0.75), Vector2(z1 / long_wall, 0.75), Vector2(z1 / long_wall, 0)], Vector3(out.x, 0, out.y), ARCH, [u0, u0, u1, u1], Vector2(y0 - PARAPET.y, y1 - PARAPET.y) * 0.5)


## 섬은 끝없이 넓은 물 한 판, 던전은 수로마다의 물
func _water(field: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shapes: Array[PackedVector2Array] = _plan.pools
	if _plan.isle():
		var far := MapView.extent_of(_layout) + Vector2.ONE * MapView.SKIRT
		shapes = [PackedVector2Array([-far, Vector2(far.x, -far.y), far, Vector2(-far.x, far.y)])]
	for shape: PackedVector2Array in shapes:
		for i: int in Geometry2D.triangulate_polygon(shape):
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(shape[i].x, MapLayout.WATER_LEVEL, shape[i].y))
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	mat.render_priority = -15
	mat.set_shader_parameter("ground_map", _plan.picture())
	mat.set_shader_parameter("map_frame", _plan.frame())
	mat.set_shader_parameter("reach", PLAN.REACH)
	mat.set_shader_parameter("noise_lattice", NoiseLattice.texture())
	mat.set_shader_parameter("net_map", load(WATER_NET))
	mat.set_shader_parameter("glow", float(_layout.lighting.get("water_glow", 0.0)))
	mat.set_shader_parameter("grain", float(_layout.lighting.get("water_grain", 1.0)))
	var tones: Array = _layout.lighting.get("water", [])
	if tones.size() >= 2:
		mat.set_shader_parameter("shallow_color", Color(str(tones[0])))
		mat.set_shader_parameter("deep_color", Color(str(tones[1])))
	var node := MeshInstance3D.new()
	node.name = "CourtWater"
	node.mesh = st.commit()
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.add_child(node)


## 등불의 빛무리: spots = 물건이 선 자리(xyz) 와 반지름(w), offsets = 등까지의 (옆, 위)
static func halos(field: Node3D, spots: Array[Vector4], offsets: PackedVector2Array) -> void:
	if spots.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in spots.size():
		for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			st.set_color(Color(LAMP, spots[i].w * 0.25))
			st.set_uv(uv)
			st.set_uv2(offsets[i])
			st.add_vertex(Vector3(spots[i].x, spots[i].y, spots[i].z))
	var mat := ShaderMaterial.new()
	mat.shader = HALO
	mat.render_priority = 42
	hang(field, "Halos", st, mat)


## 무너진 틈으로 드는 햇살 [x, z, 너비, 길이]
func _beams(field: Node3D) -> void:
	var rays: Array = _plan.list("rays")
	if not rays.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ray: Array in rays:
			var foot := Vector3(ray[0], 0.06, ray[1])
			var head := foot + Vector3(float(ray[3]) * 0.72, float(ray[3]) * 0.85, -float(ray[3]) * 0.55)
			var wide := Vector3(float(ray[2]) * 0.5, 0, float(ray[2]) * 0.16)
			var spots: Array[Vector3] = [head - wide * 0.55, head + wide * 0.55, foot + wide, foot - wide]
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][i])
				st.add_vertex(spots[i])
		var mat := ShaderMaterial.new()
		mat.shader = BEAM
		mat.render_priority = 40
		mat.set_shader_parameter("noise_lattice", NoiseLattice.texture())
		mat.set_shader_parameter("paint", _layout.tone("sun", Color("ffd68a")))
		hang(field, "Daylight", st, mat)


static func hang(field: Node3D, title: String, st: SurfaceTool, mat: ShaderMaterial) -> void:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = st.commit()
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 4.0
	field.add_child(node)


## 점 사이를 고르게: 둥근 모퉁이에 촘촘히 찍힌 점은 합치고 긴 직선은 나눈다
static func even(path: PackedVector2Array, closed: bool, step: float) -> PackedVector2Array:
	var out := PackedVector2Array([path[0]])
	var count := path.size()
	for i: int in range(1, count + (1 if closed else 0)):
		var at := path[i % count]
		var last := out[out.size() - 1]
		var gap := last.distance_to(at)
		if gap < 0.16 and i < count - 1:
			continue
		var parts := maxi(1, roundi(gap / step))
		for k: int in parts:
			out.append(last.lerp(at, (k + 1.0) / parts))
	if closed:
		out.remove_at(out.size() - 1)
	return out
