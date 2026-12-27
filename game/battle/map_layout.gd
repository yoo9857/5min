## 전투 맵 배치 (data/config/maps/*.json): 이동 가능 범위, 도로망(갈림목 노드 + 길), 관문, 지형.
## 웨이브 표의 gate 값("all", "random", 관문 id)을 실제 관문으로 풀어 주고, 몬스터마다 관문 → 마법진 경로를 고른다.
## 경로: 갈림목마다 마법진까지 남은 거리가 줄어드는 길 중 하나를 무작위로(짧을수록 자주) 고른다 → 같은 관문에서도 길이 갈린다.
class_name MapLayout
extends RefCounted

const TAG := "Map"
const GATE_ALL := "all"
const GATE_RANDOM := "random"
const PASS_TERRAIN := preload("res://game/battle/pass_terrain.gd")
const COURT := preload("res://game/battle/court_plan.gd")
const RowBands := preload("res://core/row_bands.gd")

var map_id := ""
var map_name := ""
var half_size := Vector2(11, 19)
var camera_range := Rect2(-8, -8, 16, 16)
var road_width := 2.4
var road_smooth := 1
## 0은 전체 지도를 표시할 때. 이미 출발한 적의 경로는 출발 당시의 것을 유지한다.
var road_phase := 0
## 그리는 길 폭 배율 (맵 json road_scale): 큰길(관문 → 마법진 최단 길) · 샛길. 바닥 그림과 몬스터가 걷는 줄이 같은 값을 쓴다
var main_scale := 1.1
var side_scale := 0.72
var gates: Dictionary = {}
## 관문 이름의 글자 키 앞에 붙는 말 (맵 json gate_prefix)
var gate_prefix := ""
## 안쪽 고리 길 위로 초침이 도는 시계판의 반지름 (x · z, 무한 모드 전장. 없으면 0)
var dial_radius := Vector2.ZERO
var nodes: Dictionary = {}
var core_node := ""
## 길: [{ from, to, points: PackedVector2Array(from → to 곡선), length, main(관문 → 마법진 최단 길에 드는 큰길인가) }]
var edges: Array[Dictionary] = []
var _adj: Dictionary = {}
var _dist: Dictionary = {}
## 지형 원본 (강·다리·여울·숲·언덕·동굴). 그리는 쪽(MapView)과 2단계 지형 규칙이 같이 읽는다.
var terrain: Dictionary = {}
var lighting: Dictionary = {}
## 3장의 섬 · 던전 (terrain.court 가 있는 맵만)
var court: COURT
var _hills: Array[Vector4] = []
var _ponds: Array[Vector4] = []
var _fords: Array[Vector4] = []
var _roll := FastNoiseLite.new()
var _river_pts := PackedVector2Array()
var _bridge_cache: Array[Dictionary] = []
var _height_grid := PackedFloat32Array()
var _bed_grid := PackedFloat32Array()
var _height_origin := Vector2.ZERO
var _height_size := Vector2i.ZERO
## 걷는 줄이 그려진 길 반폭에서 차지하는 비율 (map_guide.py 의 WIDTH_WOBBLE 로 좁아지는 곳 + 몸 폭 여유)
const WALK_INSET := 0.75
const HEIGHT_CELL := 0.5
const ROLL_AMPLITUDE := 0.55
const ROLL_FREQUENCY := 0.045
const RIVER_DEPTH := 0.9
const POND_DEPTH := 0.7
const FORD_DEPTH := 0.35
const BANK_SLOPE := 1.6
const RIDGE_HEIGHT := 4.5
const RIDGE_WIDTH := 7.0
## 물 높이: 파인 물길 바닥과 둑 사이 (MapView 가 물 표면을 여기에 놓는다)
const WATER_LEVEL := -0.38


## 문제 있는 관문은 빼고 오류를 남긴다. 관문이 하나도 없으면 is_valid() == false.
static func from_dict(d: Dictionary, p_map_id := "", defer_height := false) -> MapLayout:
	var m := MapLayout.new()
	m.map_id = p_map_id
	var raw_terrain: Variant = d.get("terrain", {})
	m.terrain = raw_terrain if raw_terrain is Dictionary else {}
	m._hills = m.circles("hills")
	m._ponds = m.circles("ponds")
	m._fords = m.circles("fords")
	m.map_name = str(d.get("name", ""))
	m.half_size = _vec2(d.get("half_size"), m.half_size)
	var cam: Variant = d.get("camera_range")
	if cam is Array and (cam as Array).size() == 2:
		var cx := _vec2(cam[0], Vector2(-8, 8))
		var cz := _vec2(cam[1], Vector2(-8, 8))
		m.camera_range = Rect2(cx.x, cz.x, cx.y - cx.x, cz.y - cz.x)
	m.road_width = maxf(0.5, float(d.get("road_width", m.road_width)))
	m.road_smooth = clampi(int(d.get("road_smooth", 1)), 1, 16)
	var scale: Variant = d.get("road_scale")
	if scale is Dictionary:
		m.main_scale = clampf(float((scale as Dictionary).get("main", m.main_scale)), 0.2, 2.0)
		m.side_scale = clampf(float((scale as Dictionary).get("side", m.side_scale)), 0.2, 2.0)
	m._load_network(d)
	m.gate_prefix = str(d.get("gate_prefix", ""))
	m.dial_radius = _vec2((d.get("dial", {}) as Dictionary).get("radius"), Vector2.ZERO)
	m._load_gates(d.get("gates", {}))
	m._mark_main_roads()
	m._roll.seed = 7
	m._roll.frequency = ROLL_FREQUENCY
	m._river_pts = m.river_path()
	if m.terrain.has("court"):
		m.court = COURT.new(m, m.terrain["court"])
	if not defer_height:
		m.bake_height()
	return m


func bake_height() -> void:
	if _height_grid.is_empty():
		var ext: Variant = terrain.get("extent")
		var extent := _vec2(ext, half_size + Vector2(3, 3)) + Vector2(RIDGE_WIDTH, RIDGE_WIDTH)
		_build_height_grid(extent)


func tone(key: String, fallback: Color) -> Color:
	return Color.from_string(str(lighting.get(key, "")), fallback)


func snowbound() -> bool:
	return str(lighting.get("motes", "")) in ["snow", "ashfall"]


func _load_network(d: Dictionary) -> void:
	var raw_nodes: Variant = d.get("nodes", {})
	if raw_nodes is Dictionary:
		for id: String in raw_nodes:
			nodes[id] = _vec2(raw_nodes[id], Vector2.ZERO)
	core_node = str(d.get("core", ""))
	if not nodes.has(core_node):
		GameLog.error(TAG, "맵 core 노드 '%s' 없음" % core_node)
		return
	var raw_roads: Variant = d.get("roads", [])
	for r: Variant in (raw_roads if raw_roads is Array else []):
		if not (r is Dictionary) or not nodes.has(r.get("from", "")) or not nodes.has(r.get("to", "")):
			GameLog.error(TAG, "길 형식 오류 또는 없는 노드: %s" % str(r))
			continue
		var pts := PackedVector2Array([nodes[r["from"]]])
		pts.append_array(points(r.get("via", [])))
		pts.append(nodes[r["to"]])
		pts = smooth(pts, road_smooth)
		var length := 0.0
		for i: int in pts.size() - 1:
			length += pts[i].distance_to(pts[i + 1])
		var index := edges.size()
		edges.append({ "from": r["from"], "to": r["to"], "points": pts, "length": length, "main": false,
				"phases": PackedInt32Array(r.get("phases", [])) })
		for pair: Array in [[r["from"], r["to"], false], [r["to"], r["from"], true]]:
			if not _adj.has(pair[0]):
				_adj[pair[0]] = []
			(_adj[pair[0]] as Array).append({ "to": pair[1], "edge": index, "reversed": pair[2], "length": length })
	_compute_distances()


## 마법진(core)까지 길 따라 가장 짧은 거리 (다익스트라, 노드 수십 개라 단순 구현).
func _compute_distances() -> void:
	_dist = { core_node: 0.0 }
	var open: Array[String] = [core_node]
	while not open.is_empty():
		var best_i := 0
		for i: int in open.size():
			if float(_dist[open[i]]) < float(_dist[open[best_i]]):
				best_i = i
		var cur: String = open.pop_at(best_i)
		for link: Dictionary in _adj.get(cur, []):
			var nd := float(_dist[cur]) + float(link["length"])
			if not _dist.has(link["to"]) or nd < float(_dist[link["to"]]) - 0.001:
				_dist[link["to"]] = nd
				open.append(link["to"])


func _load_gates(raw_gates: Variant) -> void:
	if not (raw_gates is Dictionary):
		GameLog.error(TAG, "맵 gates 는 객체여야 함")
		return
	for id: String in raw_gates:
		var g: Variant = raw_gates[id]
		var node := str((g as Dictionary).get("node", "")) if g is Dictionary else ""
		if not _dist.has(node):
			GameLog.error(TAG, "관문 '%s' 의 노드 '%s' 가 없거나 마법진까지 길이 이어지지 않음" % [id, node])
			continue
		gates[id] = { "name": str(g.get("name", id)), "common": bool(g.get("common", true)), "rift": bool(g.get("rift", false)), "inner": bool(g.get("inner", false)), "node": node }


## 맵 가장자리의 관문인가. 틈(rift)과 보스가 처음부터 서 있는 자리(inner)에는 석문도, 맵 밖으로 이어지는 길도 없다
func outer(id: String) -> bool:
	return not bool(gates[id]["rift"]) and not bool(gates[id]["inner"])


## 보스가 싸움이 시작될 때부터 서 있는 자리 (없으면 빈 이름)
func post_gate() -> String:
	for id: String in gates:
		if bool(gates[id]["inner"]):
			return id
	return ""


## 관문 → 마법진 경로 하나 (곡선 점 목록). 갈림목마다 마법진에 가까워지는 길 중에서 고르되, 그 길로 가면 남는 거리가 짧을수록 자주 고른다.
func route(gate_id: String, rng: RandomNumberGenerator) -> PackedVector2Array:
	return _walk(gate_id, rng)["points"]


## 몬스터 한 마리가 실제로 걷는 줄: 경로를 옆으로 side(-1..1) × 그 구간의 걷는 반폭만큼 민다.
## 큰길은 넓게, 샛길은 좁게 — 그려진 흙길 밖(풀밭)으로 벗어나지 않는다.
## main_road = 갈림목마다 가장 짧은 큰길로 (이야기 보스: 돌아가는 샛길은 두 배나 길어 5분 안에 닿지 못했다)
func march(gate_id: String, rng: RandomNumberGenerator, side: float, main_road := false) -> PackedVector2Array:
	var walk := _walk(gate_id, rng, main_road)
	var src: PackedVector2Array = walk["points"]
	var halves: PackedFloat32Array = walk["halves"]
	var out := PackedVector2Array()
	for i: int in src.size():
		var dir_in := (src[i] - src[i - 1]).normalized() if i > 0 else Vector2.ZERO
		var dir_out := (src[i + 1] - src[i]).normalized() if i < src.size() - 1 else Vector2.ZERO
		var dir := (dir_in + dir_out).normalized()
		if dir == Vector2.ZERO:
			dir = dir_in if dir_in != Vector2.ZERO else dir_out
		out.append(src[i] + Vector2(-dir.y, dir.x) * clampf(side, -1.0, 1.0) * halves[i])
	return out


## 이 길에서 몬스터가 중심선에서 벗어날 수 있는 가장 먼 거리 (그려진 폭이 출렁여 좁아지는 곳에서도 흙길 안)
func walk_half(edge: Dictionary) -> float:
	return road_width * (main_scale if bool(edge.get("main", false)) else side_scale) * 0.5 * WALK_INSET


func road_open(edge: Dictionary) -> bool:
	return road_phase == 0 or edge.phases.is_empty() or road_phase in edge.phases


func _walk(gate_id: String, rng: RandomNumberGenerator, main_road := false) -> Dictionary:
	var out := PackedVector2Array()
	var halves := PackedFloat32Array()
	if not gates.has(gate_id):
		return { "points": out, "halves": halves }
	var cur: String = gates[gate_id]["node"]
	out.append(nodes[cur])
	halves.append(0.0)
	for step: int in nodes.size():
		if cur == core_node:
			break
		var options: Array[Dictionary] = []
		var weights: Array[float] = []
		for link: Dictionary in _adj.get(cur, []):
			if road_open(edges[link.edge]) and _dist.has(link["to"]) and float(_dist[link["to"]]) < float(_dist[cur]) - 0.01:
				options.append(link)
				var remaining := float(link["length"]) + float(_dist[link["to"]])
				weights.append(1.0 / (remaining * remaining))
		if options.is_empty():
			break
		var link := options[weights.find(weights.max()) if main_road else _pick_weighted(weights, rng)]
		var pts: PackedVector2Array = edges[link["edge"]]["points"]
		if link["reversed"]:
			pts = pts.duplicate()
			pts.reverse()
		var half := walk_half(edges[link["edge"]])
		if halves.size() == 1:
			halves[0] = half
		halves[halves.size() - 1] = minf(halves[halves.size() - 1], half)
		for i: int in range(1, pts.size()):
			out.append(pts[i])
			halves.append(half)
		cur = link["to"]
	return { "points": out, "halves": halves }


## 큰길 표시: 관문마다 마법진까지 가장 짧은 길에 든 길 (tools/art/map_guide.py 의 main_roads 와 같은 규칙)
func _mark_main_roads() -> void:
	for id: String in gates:
		if bool(gates[id]["rift"]):
			continue
		var cur: String = gates[id]["node"]
		for step: int in nodes.size():
			if cur == core_node or not _dist.has(cur):
				break
			var best: Dictionary = {}
			for link: Dictionary in _adj.get(cur, []):
				if _dist.has(link["to"]) and (best.is_empty() or float(link["length"]) + float(_dist[link["to"]]) < float(best["length"]) + float(_dist[best["to"]])):
					best = link
			if best.is_empty():
				break
			edges[best["edge"]]["main"] = true
			cur = best["to"]


static func _pick_weighted(weights: Array[float], rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for w: float in weights:
		total += w
	var r := rng.randf() * total
	for i: int in weights.size():
		r -= weights[i]
		if r <= 0.0:
			return i
	return weights.size() - 1


func road_polylines() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for e: Dictionary in edges:
		out.append(e["points"])
	return out


## 관문 길이 맵 안쪽으로 들어가는 방향 (관문 기둥 방향·맵 밖으로 길 잇기에 씀)
func gate_inward(id: String) -> Vector2:
	if not gates.has(id):
		return Vector2.DOWN
	var node: String = gates[id]["node"]
	for link: Dictionary in _adj.get(node, []):
		var pts: PackedVector2Array = edges[link["edge"]]["points"]
		var next := pts[pts.size() - 2] if link["reversed"] else pts[1]
		return (next - nodes[node]).normalized()
	return Vector2.DOWN


## Catmull-Rom (uniform) 으로 조절점 사이를 n 등분. tools/art/map_guide.py 의 smooth() 와 같은 식이라 그림 속 길과 겹친다.
static func smooth(pts: PackedVector2Array, n: int) -> PackedVector2Array:
	if n <= 1 or pts.size() < 3:
		return pts
	var out := PackedVector2Array()
	for i: int in pts.size() - 1:
		var p0 := pts[i - 1] if i > 0 else pts[i]
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p3 := pts[i + 2] if i + 2 < pts.size() else pts[i + 1]
		for k: int in n:
			var s := float(k) / n
			out.append(0.5 * (2.0 * p1 + (p2 - p0) * s + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * s * s
					+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * s * s * s))
	out.append(pts[pts.size() - 1])
	return out


static func points(raw: Variant) -> PackedVector2Array:
	var out := PackedVector2Array()
	if raw is Array:
		for p: Variant in raw:
			if p is Array and (p as Array).size() >= 2:
				out.append(Vector2(float(p[0]), float(p[1])))
	return out


## 지형 원 목록 (terrain[key]) → [Vector4(x, z, 반지름, 높이)]. 높이가 없으면 0.
func circles(key: String) -> Array[Vector4]:
	var out: Array[Vector4] = []
	var raw: Variant = terrain.get(key, [])
	if raw is Array:
		for c: Variant in raw:
			if c is Array and (c as Array).size() >= 3:
				out.append(Vector4(float(c[0]), float(c[1]), float(c[2]), float(c[3]) if (c as Array).size() >= 4 else 0.0))
	return out


func river_path() -> PackedVector2Array:
	var river: Variant = terrain.get("river")
	return smooth(points((river as Dictionary).get("path", [])), road_smooth) if river is Dictionary else PackedVector2Array()


func river_width() -> float:
	var river: Variant = terrain.get("river")
	return float((river as Dictionary).get("width", 2.0)) if river is Dictionary else 0.0


## 실제 강둑에서 양쪽 길이와 상판 높이를 재서 지형·보행·구조물이 함께 사용한다.
func bridges() -> Array[Dictionary]:
	return _bridge_cache


func _measure_bridges() -> Array[Dictionary]:
	if court != null:
		return court.bridges()
	var out: Array[Dictionary] = []
	var river := _river_pts
	for e: Dictionary in edges:
		var path: PackedVector2Array = e["points"]
		for i: int in path.size() - 1:
			for j: int in river.size() - 1:
				var hit: Variant = Geometry2D.segment_intersects_segment(path[i], path[i + 1], river[j], river[j + 1])
				if hit is Vector2:
					var center: Vector2 = hit
					if out.any(func(b: Dictionary) -> bool: return center.distance_to(b["center"]) < HEIGHT_CELL):
						continue
					var dir := (path[i + 1] - path[i]).normalized()
					var back := _bank_distance(center, -dir)
					var front := _bank_distance(center, dir)
					var deck := maxf(ground_height_at(center - dir * back), ground_height_at(center + dir * front)) + 0.08
					out.append({ "center": center, "dir": dir, "back": back, "front": front, "deck": deck })
	return out


func _bank_distance(center: Vector2, dir: Vector2) -> float:
	var dist := river_width() * 0.5
	while dist < river_width() * 2.0 + BANK_SLOPE and ground_height_at(center + dir * dist) < 0.02:
		dist += HEIGHT_CELL * 0.5
	return dist + HEIGHT_CELL * 0.5


## 전투는 한 층의 XZ 평면에서 벌어진다. 다리·물가·비탈의 표시 높이는 사거리에서 제외한다.
static func ground_distance_squared(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length_squared()


## 땅 높이 (미리 계산한 격자에서 쌍선형 보간). 유닛·소품·바닥 메시가 모두 이 값을 쓴다.
func height_at(p: Vector2) -> float:
	if _height_grid.is_empty():
		return _raw_height(p)
	return _sample(_height_grid, p)


## 땅의 기울기를 따라 눕힌 판 (빛 웅덩이 · 그을음), lift = 땅에서 띄우는 높이 (m)
func lying(at: Vector2, width: float, lift: float) -> Transform3D:
	var base := Basis.from_scale(Vector3(width, 1.0, width))
	var d := width * 0.3
	base.x.y = (ground_height_at(at + Vector2(d, 0)) - ground_height_at(at - Vector2(d, 0))) * 1.6
	base.z.y = (ground_height_at(at + Vector2(0, d)) - ground_height_at(at - Vector2(0, d))) * 1.6
	return Transform3D(base, Vector3(at.x, ground_height_at(at) + lift, at.y))


## 바닥 메시의 높이: height_at 과 같되 다리 밑은 메우지 않는다 (강물이 다리 아래로 이어져 흐르게). 유닛은 height_at(다리 상판 높이)으로 걷는다.
func ground_height_at(p: Vector2) -> float:
	if _bed_grid.is_empty():
		return height_at(p)
	return _sample(_bed_grid, p)


func _sample(grid: PackedFloat32Array, p: Vector2) -> float:
	var g := (p - _height_origin) / HEIGHT_CELL
	var x0 := clampi(floori(g.x), 0, _height_size.x - 2)
	var z0 := clampi(floori(g.y), 0, _height_size.y - 2)
	var f := Vector2(clampf(g.x - x0, 0.0, 1.0), clampf(g.y - z0, 0.0, 1.0))
	var i := z0 * _height_size.x + x0
	var top := lerpf(grid[i], grid[i + 1], f.x)
	var bottom := lerpf(grid[i + _height_size.x], grid[i + _height_size.x + 1], f.x)
	return lerpf(top, bottom, f.y)


## 둑 끝에서 지형의 기복이 한 칸 만에 사라지지 않도록 물길 깊이에 따라 서서히 낮춘다.
func _raw_height(p: Vector2, river_dist := INF) -> float:
	var h := (_roll.get_noise_2dv(p) * 0.5 + 0.5) * ROLL_AMPLITUDE
	if court != null:
		return court.height(p, h * court.roll())
	for c: Vector4 in _hills:
		var d := p.distance_to(Vector2(c.x, c.y))
		if d < c.z:
			var t := 1.0 - d / c.z
			h = maxf(h, c.w * t * t * (3.0 - 2.0 * t))
	var outside := maxf(absf(p.x) - half_size.x, absf(p.y) - half_size.y)
	if outside > 0.0:
		h += RIDGE_HEIGHT * smoothstep(0.0, RIDGE_WIDTH, outside)
	var cut := 0.0
	if river_dist < INF:
		var d := river_dist
		cut = RIVER_DEPTH * (1.0 - smoothstep(river_width() * 0.5 - 0.2, river_width() * 0.5 + BANK_SLOPE, d))
	for c: Vector4 in _ponds:
		var d := p.distance_to(Vector2(c.x, c.y))
		cut = maxf(cut, POND_DEPTH * (1.0 - smoothstep(c.z - 0.2, c.z + BANK_SLOPE, d)))
	for c: Vector4 in _fords:
		if p.distance_to(Vector2(c.x, c.y)) < c.z:
			cut = minf(cut, FORD_DEPTH)
	if cut > 0.0:
		h = lerpf(h, minf(h, 0.0), smoothstep(0.0, FORD_DEPTH, cut)) - cut
	return h


func _build_height_grid(extent: Vector2) -> void:
	_height_origin = -extent
	_height_size = Vector2i(ceili(extent.x * 2.0 / HEIGHT_CELL) + 1, ceili(extent.y * 2.0 / HEIGHT_CELL) + 1)
	if court != null:
		court.measure(_height_origin, _height_size)
	var count := _height_size.x * _height_size.y
	var river_dist := PackedFloat32Array()
	river_dist.resize(count)
	river_dist.fill(INF)
	var reach := river_width() * 0.5 + BANK_SLOPE + 0.5
	for i: int in _river_pts.size() - 1:
		var a := _river_pts[i]
		var b := _river_pts[i + 1]
		var lo := ((Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(reach, reach) - _height_origin) / HEIGHT_CELL).floor()
		var hi := ((Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(reach, reach) - _height_origin) / HEIGHT_CELL).ceil()
		for z: int in range(maxi(0, int(lo.y)), mini(_height_size.y, int(hi.y) + 1)):
			for x: int in range(maxi(0, int(lo.x)), mini(_height_size.x, int(hi.x) + 1)):
				var c := _height_origin + Vector2(x, z) * HEIGHT_CELL
				var k := z * _height_size.x + x
				river_dist[k] = minf(river_dist[k], c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)))
	_height_grid = RowBands.floats(_height_size.y, _raw_rows.bind(river_dist))
	if terrain.has("winter"):
		PASS_TERRAIN.carve(terrain.winter.ridges, _height_grid, _height_origin, _height_size, HEIGHT_CELL)
	_bake_terraces()
	_bed_grid = _height_grid.duplicate()
	_bridge_cache = _measure_bridges()
	_bake_bridges()


func _raw_rows(from: int, to: int, river_dist: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize((to - from) * _height_size.x)
	for z: int in range(from, to):
		for x: int in _height_size.x:
			out[(z - from) * _height_size.x + x] = _raw_height(_height_origin + Vector2(x, z) * HEIGHT_CELL, river_dist[z * _height_size.x + x])
	return out


## 평탄부는 지면과 보행에 공통으로 굽는다. 비탈 바깥은 기존 물길과 둑 높이를 유지한다.
func _bake_terraces() -> void:
	for row: Array in terrain.get("terraces", []):
		var center := Vector2(row[0], row[1])
		var radius := float(row[2])
		var rim := radius + float(row[4])
		var lo := ((center - _height_origin - Vector2.ONE * rim) / HEIGHT_CELL).floor()
		var hi := ((center - _height_origin + Vector2.ONE * rim) / HEIGHT_CELL).ceil()
		for z: int in range(maxi(0, int(lo.y)), mini(_height_size.y, int(hi.y) + 1)):
			for x: int in range(maxi(0, int(lo.x)), mini(_height_size.x, int(hi.x) + 1)):
				var k := z * _height_size.x + x
				var d := center.distance_to(_height_origin + Vector2(x, z) * HEIGHT_CELL)
				_height_grid[k] = lerpf(float(row[3]), _height_grid[k], smoothstep(radius, rim, d))


func _bake_bridges() -> void:
	for b: Dictionary in _bridge_cache:
		var center: Vector2 = b["center"]
		var dir: Vector2 = b["dir"]
		var half := road_width * main_scale * 0.5 + 0.26
		var span := Vector2.ONE * (maxf(b["back"], b["front"]) + half + HEIGHT_CELL)
		var lo := ((center - span - _height_origin) / HEIGHT_CELL).floor()
		var hi := ((center + span - _height_origin) / HEIGHT_CELL).ceil()
		for z: int in range(maxi(0, int(lo.y)), mini(_height_size.y, int(hi.y) + 1)):
			for x: int in range(maxi(0, int(lo.x)), mini(_height_size.x, int(hi.x) + 1)):
				var k := z * _height_size.x + x
				var offset := _height_origin + Vector2(x, z) * HEIGHT_CELL - center
				var along := offset.dot(dir)
				var beyond := maxf(along - float(b["front"]), -along - float(b["back"]))
				var edge := maxf(beyond, absf(offset.cross(dir)) - half)
				if edge < HEIGHT_CELL:
					var rise := float(b.get("arch", 0.0)) * smoothstep(0.0, 2.4, float(b["front"]) - along)
					_height_grid[k] = lerpf(float(b["deck"]) + rise, _bed_grid[k], smoothstep(0.0, HEIGHT_CELL, edge))


func is_valid() -> bool:
	return not gates.is_empty()


func knows_gate_key(key: String) -> bool:
	return key == GATE_ALL or key == GATE_RANDOM or gates.has(key)


func common_gate_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in gates:
		if gates[id]["common"]:
			ids.append(id)
	if ids.is_empty():
		ids.assign(gates.keys())
	return ids


## "all" → 일반 관문 전부, "random" → 일반 관문 중 하나, 관문 id → 그 관문. 모르는 값이면 빈 배열.
func resolve(key: String, rng: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = []
	if key == GATE_ALL:
		out = common_gate_ids()
	elif key == GATE_RANDOM:
		var ids := common_gate_ids()
		out.append(ids[rng.randi_range(0, ids.size() - 1)])
	elif gates.has(key):
		out.append(key)
	return out


func gate_name(id: String) -> String:
	return gates[id]["name"] if gates.has(id) else id


## 관문 이름의 글자 키 (gate.<이것>.name)
func gate_text(id: String) -> String:
	return (gate_prefix if gate_prefix != "" else "pass_" if snowbound() else "") + id


## 시공의 틈이 열리는 자리 (무한 모드 전장). 관문 석문은 서지 않는다
func rift_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in gates:
		if bool(gates[id]["rift"]):
			ids.append(id)
	return ids


func gate_position(id: String) -> Vector2:
	return nodes[gates[id]["node"]] if gates.has(id) else Vector2.ZERO


## 경로를 옆으로 lane 만큼 평행 이동. 모서리에서는 앞뒤 구간 방향의 평균으로 민다.
static func lane_offset(src: PackedVector2Array, lane: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in src.size():
		var dir_in := (src[i] - src[i - 1]).normalized() if i > 0 else Vector2.ZERO
		var dir_out := (src[i + 1] - src[i]).normalized() if i < src.size() - 1 else Vector2.ZERO
		var dir := (dir_in + dir_out).normalized()
		if dir == Vector2.ZERO:
			dir = dir_in if dir_in != Vector2.ZERO else dir_out
		out.append(src[i] + Vector2(-dir.y, dir.x) * lane)
	return out


func move_bounds() -> Rect2:
	return Rect2(-half_size, half_size * 2.0)


static func _vec2(v: Variant, fallback: Vector2) -> Vector2:
	if v is Array and (v as Array).size() == 2:
		return Vector2(float(v[0]), float(v[1]))
	return fallback

## ── 타워 자유 배치 ──
## 막힌 곳을 PLACE_CELL 격자에 한 번 칠해 두고(configure_placement) placement_block 으로 즉시 조회한다.
## 막힘 = 맵 바깥 · 길(관문 밖 연장 포함) · 강 · 연못 · 여울 · 광장 · 동굴 · 숲. 여유 폭은 balance placement.
enum Block { OK, OUTSIDE, ROAD, WATER, PLAZA, FOREST, BELL, LIMIT, HOUSE }
const PLACE_CELL := 0.5
const LANDMARK_CLEAR := 1.75
var _place: PackedByteArray = PackedByteArray()
var _place_origin := Vector2.ZERO
var _place_size := Vector2i.ZERO
var _place_margin := 1.0


func configure_placement(cfg: Dictionary) -> void:
	_place_margin = float(cfg.get("bounds_margin", 1.0))
	var half := half_size
	_place_origin = -half
	_place_size = Vector2i(ceili(half.x * 2.0 / PLACE_CELL), ceili(half.y * 2.0 / PLACE_CELL))
	_place = PackedByteArray()
	_place.resize(_place_size.x * _place_size.y)
	var road_half := road_width * 0.5 + float(cfg.get("road_margin", 0.6))
	for path: PackedVector2Array in road_polylines():
		_paint(path, road_half, Block.ROAD)
	for id: String in gates:
		var gate := gate_position(id)
		_paint(PackedVector2Array([gate, gate - gate_inward(id) * 8.0 * float(outer(id))]), road_half, Block.ROAD)
	var water := float(cfg.get("water_margin", 0.5))
	_paint(river_path(), river_width() * 0.5 + water, Block.WATER)
	for key: String in ["ponds", "fords"]:
		for c: Vector4 in circles(key):
			_paint_dot(Vector2(c.x, c.y), c.z + water, Block.WATER)
	for c: Vector4 in circles("forests"):
		_paint_dot(Vector2(c.x, c.y), c.z, Block.FOREST)
	for at: Vector2 in points(terrain.get("landmarks", [])):
		_paint_dot(at, LANDMARK_CLEAR, Block.FOREST)
	for area: Vector3 in PASS_TERRAIN.footprints(terrain):
		_paint_dot(Vector2(area.x,area.y),area.z,Block.FOREST)
	for ridge: Array in terrain.get("winter",{}).get("ridges",[]):
		_paint(PackedVector2Array([Vector2(ridge[0],ridge[1]),Vector2(ridge[2],ridge[3])]),float(ridge[4])*0.91,Block.FOREST)
	for key: String in ["plaza", "cave"]:
		var raw: Variant = terrain.get(key)
		if raw is Array and (raw as Array).size() >= 3:
			_paint_dot(Vector2(float(raw[0]), float(raw[1])), float(raw[2]) + float(cfg.get("plaza_margin", 1.0)), Block.PLAZA)


## 이 자리에 타워를 지을 수 있으면 Block.OK, 아니면 막힌 이유
func placement_block(p: Vector2) -> int:
	if absf(p.x) > half_size.x - _place_margin or absf(p.y) > half_size.y - _place_margin:
		return Block.OUTSIDE
	if court != null:
		var why := court.block(p, 0.5)
		if why != Block.OK:
			return why
	if _place.is_empty():
		return Block.OK
	var g := Vector2i(((p - _place_origin) / PLACE_CELL).floor())
	if g.x < 0 or g.y < 0 or g.x >= _place_size.x or g.y >= _place_size.y:
		return Block.OUTSIDE
	return _place[g.y * _place_size.x + g.x]


## 자동 조종·튜토리얼용: near 에서 가까운 순으로, 길에서 road_reach 안쪽이면서 지을 수 있는 자리 count 개 (서로 gap 이상 떨어짐)
func build_spots(near: Vector2, count: int, gap: float, road_reach: float) -> Array[Vector2]:
	var picked: Array[Vector2] = []
	var cands: Array[Vector2] = []
	for gy: int in _place_size.y:
		for gx: int in _place_size.x:
			if _place[gy * _place_size.x + gx] != Block.OK:
				continue
			var c := _place_origin + (Vector2(gx, gy) + Vector2(0.5, 0.5)) * PLACE_CELL
			if placement_block(c) == Block.OK and _road_distance(c) <= road_reach:
				cands.append(c)
	cands.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(near) < b.distance_squared_to(near))
	for c: Vector2 in cands:
		if picked.size() >= count:
			break
		if picked.all(func(q: Vector2) -> bool: return q.distance_to(c) >= gap):
			picked.append(c)
	return picked


func _road_distance(p: Vector2) -> float:
	var best := INF
	for path: PackedVector2Array in road_polylines():
		for i: int in path.size() - 1:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1])))
	return best


func _paint_dot(c: Vector2, r: float, kind: int) -> void:
	_paint(PackedVector2Array([c, c]), r, kind)


func _paint(pts: PackedVector2Array, half: float, kind: int) -> void:
	for i: int in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var lo := (Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(half, half) - _place_origin) / PLACE_CELL
		var hi := (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(half, half) - _place_origin) / PLACE_CELL
		for gy: int in range(maxi(0, floori(lo.y)), mini(_place_size.y, ceili(hi.y) + 1)):
			for gx: int in range(maxi(0, floori(lo.x)), mini(_place_size.x, ceili(hi.x) + 1)):
				var c := _place_origin + (Vector2(gx, gy) + Vector2(0.5, 0.5)) * PLACE_CELL
				if c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) < half:
					var idx := gy * _place_size.x + gx
					if _place[idx] == Block.OK:
						_place[idx] = kind
