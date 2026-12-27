## 3장의 땅 (맵 json 의 terrain.court): 섬(isle)은 물 위의 뭍, 던전(sluice)은 바위 속의 방.
## 집 · 석상(terrain.court.solids [x, z, 가로 절반, 깊이 절반])도 벽처럼 재서 용사가 돌아가고 타워가 비켜 선다.
## 물가 · 벽 · 길까지의 거리를 격자에 한 번 재 두고 땅 높이 · 바닥 · 물결 · 석축 · 용사의 걸음 · 타워 자리가 모두 이 값을 읽는다.
## 같은 도형을 tools/art/map_guide.py 가 바닥 재질로 칠한다 (도형을 고치면 다시 굽는다).
extends RefCounted

const ISLE := "isle"
const SLUICE := "sluice"
const CELL := MapLayout.HEIGHT_CELL
## 물가 · 벽에서 이만큼까지 거리를 잰다 (더 먼 곳은 모두 이 값)
const REACH := 4.0
const BED := 0.95
## 섬의 물가는 바위 턱, 던전의 물가는 곧은 석축이다: 물가에서 이 거리 안에서 바닥으로 떨어진다
const BANK := Vector2(-0.55, 0.60)
const QUAY := Vector2(-0.30, 0.05)
const WALL_HIGH := 1.9
## 용사의 어깨
const SHOULDER := 0.42
## 다리의 가운데가 양 끝보다 솟은 높이
const ARCH := 0.80

## 이보다 짧은 마른 땅은 다리 밑의 바위로 친다
const JOIN := 3.0

var kind := ISLE
var lands: Array[PackedVector2Array] = []
var pools: Array[PackedVector2Array] = []
var halls: Array[PackedVector2Array] = []
## 벽의 윗돌이 지나는 줄: { path, closed, high, wide } (terrain.court.caps, court_maps.py 가 바위에서 방을 파내며 잰다)
var walls: Array[Dictionary] = []
## 길 전체의 둘레 (광장 포함, terrain.court.road, court_maps.py 가 잰다). 석축의 테두리 돌이 이 선을 따라 놓인다. 흙길이면 비어 있다
var kerbs: Array[PackedVector2Array] = []
## 판돌 마당의 테두리 (terrain.court.rims, 열린 선)
var rims: Array[PackedVector2Array] = []
var _raw: Dictionary
## 배치가 땅을 들고 있으므로 땅은 배치를 약하게만 안다 (서로 붙들면 전투를 나가도 둘 다 남는다)
var _host: WeakRef
var _layout: MapLayout:
	get:
		return _host.get_ref()
var _origin := Vector2.ZERO
var _size := Vector2i.ZERO
var _shore := PackedFloat32Array()
var _wall := PackedFloat32Array()
var _road := PackedFloat32Array()
var _picture: ImageTexture
var _sketch: Image


func _init(layout: MapLayout, raw: Dictionary) -> void:
	_host = weakref(layout)
	_raw = raw
	kind = str(raw.get("kind", ISLE))
	lands = _shapes("lands")
	pools = _shapes("pools")
	halls = _shapes("halls")


func isle() -> bool:
	return kind == ISLE


func list(key: String) -> Array:
	return _raw.get(key, [])


## 물결 · 언덕의 몫 (던전 바닥은 평평하다)
func roll() -> float:
	return float(_raw.get("roll", 0.4 if isle() else 0.0))


## 격자를 잰다. 길 · 관문을 다 읽은 뒤, 높이를 굽기 직전에 한 번 부른다
func measure(origin: Vector2, size: Vector2i) -> void:
	_origin = origin
	_size = size
	_road = _distances(_layout.road_polylines(), REACH)
	for ring: Array in list("road") if bool(_raw.get("kerb", true)) else []:
		kerbs.append(MapLayout.points(ring))
	for line: Array in list("rims"):
		rims.append(MapLayout.points(line))
	for row: Dictionary in list("caps"):
		var path := MapLayout.points(row["path"])
		if row["closed"]:
			path.append(path[0])
		walls.append({ "path": path, "closed": row["closed"], "high": float(row["high"]), "wide": float(row["wide"]) })
	var banks := lands if isle() else pools
	_shore = _distances(_closed(banks), REACH)
	var dry := _inside(banks, isle())
	for i: int in _shore.size():
		if dry[i] == 0:
			_shore[i] = -_shore[i]
	_wall.resize(_shore.size())
	_wall.fill(REACH)
	for row: Array in list("solids"):
		var at := Vector2(row[0], row[1])
		var span := Vector2(maxf(0.0, float(row[2]) - float(row[3])), 0.0)
		var paths: Array[PackedVector2Array] = [PackedVector2Array([at - span, at + span])]
		_spread(_wall, paths, REACH, float(row[3]))
	for row: Dictionary in walls:
		var paths: Array[PackedVector2Array] = [row["path"]]
		_spread(_wall, paths, REACH, float(row["wide"]) * 0.5)


## 물가까지의 거리: + = 뭍, - = 물
func shore(p: Vector2) -> float:
	return _read(_shore, p)


func wall(p: Vector2) -> float:
	return _read(_wall, p)


## 길 가운데에서 잰 여유: + = 길 위, - = 길 밖
func on_road(p: Vector2) -> float:
	return _layout.road_width * _layout.main_scale * 0.5 - _read(_road, p)


## 바닥 높이 (다리는 MapLayout 이 이 위에 얹는다)
func height(p: Vector2, rolling: float) -> float:
	var gap := shore(p)
	var edge := BANK if isle() else QUAY
	return lerpf(-BED, rolling * smoothstep(0.4, 2.6, gap), smoothstep(edge.x, edge.y, gap))


## 용사가 서 있을 수 있는 여유: 0 보다 작으면 물이나 벽 속이다. 길과 다리 위는 물이 있어도 걷는다
func room(p: Vector2) -> float:
	var firm := maxf(shore(p), on_road(p)) + 0.1
	for b: Dictionary in _layout.bridges() if firm < SHOULDER else []:
		var away: Vector2 = p - b["center"]
		var dir: Vector2 = b["dir"]
		if absf(away.dot(dir)) < float(b["front"]) + SHOULDER:
			firm = maxf(firm, _layout.road_width * _layout.side_scale * 0.5 - absf(away.cross(dir)) + 0.1)
	return minf(firm, wall(p))


## from 에서 to 로 걷는다: 벽과 물가에 닿으면 결을 따라 미끄러진다
func walk(from: Vector2, to: Vector2) -> Vector2:
	var at := to
	for i: int in 3:
		var gap := room(at)
		if gap >= SHOULDER:
			return at
		var out := Vector2(room(at + Vector2(0.3, 0)) - room(at - Vector2(0.3, 0)), room(at + Vector2(0, 0.3)) - room(at - Vector2(0, 0.3)))
		if out.length_squared() < 0.0001:
			break
		at += out.normalized() * (SHOULDER - gap)
	return at if room(at) > SHOULDER * 0.6 else from


## 이 자리에 타워를 못 짓는 까닭 (지을 수 있으면 OK)
func block(p: Vector2, water_margin: float) -> int:
	if shore(p) < water_margin + (0.5 if isle() else 0.2):
		return MapLayout.Block.WATER
	if wall(p) < 0.75:
		return MapLayout.Block.HOUSE
	return MapLayout.Block.OK if halls.is_empty() or halls.any(func(h: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, h)) else MapLayout.Block.OUTSIDE


## 길이 물 위를 지나는 곳마다 다리 한 채 (MapLayout.bridges 와 같은 꼴 + 솟은 높이). 물가가 들쭉날쭉해 끊긴 토막은 하나로 잇는다
func bridges() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for edge: Dictionary in _layout.edges:
		var path: PackedVector2Array = _dense(edge["points"], 0.25)
		var first := -1
		var last := -1
		for i: int in path.size():
			if shore(path[i]) < 0.35:
				first = i if first < 0 else first
				last = i
			if first >= 0 and (i == path.size() - 1 or (i - last) * 0.25 > JOIN):
				_span(out, path[maxi(0, first - 1)], path[mini(path.size() - 1, last + 1)], bool(edge["main"]))
				first = -1
	for row: Array in list("planks"):
		var half := float(row[3]) * 0.5
		out.append({ "center": Vector2(row[0], row[1]), "dir": Vector2.from_angle(deg_to_rad(row[2])), "back": half, "front": half, "deck": 0.16, "main": false, "wood": true })
	return out


func _span(out: Array[Dictionary], a: Vector2, b: Vector2, main: bool) -> void:
	var center := (a + b) * 0.5
	var half := a.distance_to(b) * 0.5 + 0.45
	for other: Dictionary in out:
		if center.distance_to(other["center"]) < 1.0:
			return
	out.append({ "center": center, "dir": (b - a).normalized(), "back": half, "front": half, "deck": 0.12, "arch": ARCH, "main": main })


## 바닥 · 물 셰이더가 읽는 그림: R = 물가까지 (0.5 = 물가), G = 벽까지, B = 등불의 빛, A = 바깥에서 드는 햇빛
func picture() -> ImageTexture:
	if _picture == null:
		sketch()
		_picture = ImageTexture.create_from_image(_sketch)
		_sketch = null
	return _picture


## 그림의 점을 찍는 일 (13만 칸). 로딩 화면이 멈추지 않게 뒤 스레드에서 미리 부른다 (FieldEntry._sample)
func sketch() -> void:
	if _picture != null or _sketch != null:
		return
	var data := PackedByteArray()
	data.resize(_shore.size() * 4)
	for i: int in _shore.size():
		data[i * 4] = clampi(roundi((_shore[i] / REACH * 0.5 + 0.5) * 255.0), 0, 255)
		data[i * 4 + 1] = clampi(roundi(maxf(_wall[i], 0.0) / REACH * 255.0), 0, 255)
	_glowing(data, "lamps", 2)
	_glowing(data, "days", 3)
	_sketch = Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RGBA8, data)


## 빛 [x, z, 반지름, 세기] 을 그림의 한 칸(channel)에 더한다. 벽 너머로는 덜 샌다
func _glowing(data: PackedByteArray, key: String, channel: int) -> void:
	for row: Array in list(key):
		var at := Vector2(row[0], row[1])
		var wide := float(row[2])
		var lo := ((at - Vector2.ONE * wide - _origin) / CELL).floor()
		var hi := ((at + Vector2.ONE * wide - _origin) / CELL).ceil()
		for z: int in range(maxi(0, int(lo.y)), mini(_size.y, int(hi.y) + 1)):
			for x: int in range(maxi(0, int(lo.x)), mini(_size.x, int(hi.x) + 1)):
				var near := 1.0 - (_origin + Vector2(x, z) * CELL).distance_to(at) / wide
				if near > 0.0:
					var k := (z * _size.x + x) * 4 + channel
					data[k] = mini(255, data[k] + roundi(near * near * (3.0 - 2.0 * near) * float(row[3]) * 255.0))


## 거리 그림이 덮는 자리 (x, z, 너비, 깊이)
func frame() -> Vector4:
	return Vector4(_origin.x - CELL * 0.5, _origin.y - CELL * 0.5, _size.x * CELL, _size.y * CELL)


func _shapes(key: String) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for row: Variant in list(key):
		var ring := MapLayout.points(row["rim"] if row is Dictionary else row)
		out.append(rounded(ring, int(row.get("smooth", 5))) if row is Dictionary else ring)
	return _joined(out)


## 닫힌 선을 부드럽게 (tools/art/map_guide.py 의 rounded 와 같은 식)
static func rounded(ring: PackedVector2Array, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := ring.size()
	for i: int in count:
		var p0 := ring[(i - 1 + count) % count]
		var p1 := ring[i]
		var p2 := ring[(i + 1) % count]
		var p3 := ring[(i + 2) % count]
		for k: int in n:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(k) / n))
	return out


## 열린 선을 부드럽게 (양 끝은 그대로)
static func bent(path: PackedVector2Array, n: int) -> PackedVector2Array:
	if n < 2 or path.size() < 3:
		return path
	var out := PackedVector2Array()
	for i: int in path.size() - 1:
		for k: int in n:
			out.append(path[i].cubic_interpolate(path[i + 1], path[maxi(0, i - 1)], path[mini(path.size() - 1, i + 2)], float(k) / n))
	out.append(path[path.size() - 1])
	return out


## 서로 닿는 도형을 하나로. 안쪽 구멍은 시계 방향 도형으로 남는다
static func _joined(shapes: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for shape: PackedVector2Array in shapes:
		var body := shape
		if Geometry2D.is_polygon_clockwise(body):
			body.reverse()
		var apart: Array[PackedVector2Array] = []
		for other: PackedVector2Array in out:
			if Geometry2D.is_polygon_clockwise(other):
				var gap := other.duplicate()
				gap.reverse()
				for piece: PackedVector2Array in Geometry2D.clip_polygons(gap, shape):
					if not Geometry2D.is_polygon_clockwise(piece):
						piece.reverse()
						apart.append(piece)
				continue
			if Geometry2D.intersect_polygons(body, other).is_empty():
				apart.append(other)
				continue
			for piece: PackedVector2Array in Geometry2D.merge_polygons(body, other):
				if Geometry2D.is_polygon_clockwise(piece):
					apart.append(piece)
				else:
					body = piece
		apart.append(body)
		out = apart
	return out


static func _closed(rings: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for ring: PackedVector2Array in rings:
		var loop := ring.duplicate()
		loop.append(ring[0])
		out.append(loop)
	return out


static func _dense(path: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array([path[0]])
	for i: int in path.size() - 1:
		var n := maxi(1, ceili(path[i].distance_to(path[i + 1]) / step))
		for k: int in n:
			out.append(path[i].lerp(path[i + 1], (k + 1.0) / n))
	return out


func _distances(paths: Array[PackedVector2Array], reach: float) -> PackedFloat32Array:
	var grid := PackedFloat32Array()
	grid.resize(_size.x * _size.y)
	grid.fill(reach)
	_spread(grid, paths, reach, 0.0)
	return grid


## 선마다 둘레의 칸에만 거리를 적는다 (격자 전체를 선마다 훑지 않는다)
func _spread(grid: PackedFloat32Array, paths: Array[PackedVector2Array], reach: float, less: float) -> void:
	var wide := Vector2.ONE * (reach + less)
	for path: PackedVector2Array in paths:
		for i: int in path.size() - 1:
			var a := path[i]
			var b := path[i + 1]
			var lo := ((a.min(b) - wide - _origin) / CELL).floor()
			var hi := ((a.max(b) + wide - _origin) / CELL).ceil()
			for z: int in range(maxi(0, int(lo.y)), mini(_size.y, int(hi.y) + 1)):
				for x: int in range(maxi(0, int(lo.x)), mini(_size.x, int(hi.x) + 1)):
					var k := z * _size.x + x
					var c := _origin + Vector2(x, z) * CELL
					grid[k] = minf(grid[k], c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) - less)


## 칸마다 1 = 도형 안 (keep = false 면 도형 밖이 1). 줄마다 테두리와 만나는 자리를 재서 그 사이를 채운다
func _inside(rings: Array[PackedVector2Array], keep: bool) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(_size.x * _size.y)
	for z: int in _size.y:
		var cuts := PackedFloat32Array()
		var line := _origin.y + z * CELL + 0.0001
		for ring: PackedVector2Array in rings:
			for i: int in ring.size():
				var a := ring[i]
				var b := ring[(i + 1) % ring.size()]
				if (a.y > line) != (b.y > line):
					cuts.append(a.x + (b.x - a.x) * (line - a.y) / (b.y - a.y))
		cuts.sort()
		for c: int in cuts.size() / 2:
			for x: int in range(maxi(0, ceili((cuts[c * 2] - _origin.x) / CELL)), mini(_size.x, floori((cuts[c * 2 + 1] - _origin.x) / CELL) + 1)):
				out[z * _size.x + x] = 1
	if not keep:
		for i: int in out.size():
			out[i] = 1 - out[i]
	return out


func _read(grid: PackedFloat32Array, p: Vector2) -> float:
	if grid.is_empty():
		return REACH
	var g := (p - _origin) / CELL
	var x := clampi(floori(g.x), 0, _size.x - 2)
	var z := clampi(floori(g.y), 0, _size.y - 2)
	var f := Vector2(clampf(g.x - x, 0.0, 1.0), clampf(g.y - z, 0.0, 1.0))
	var i := z * _size.x + x
	return lerpf(lerpf(grid[i], grid[i + 1], f.x), lerpf(grid[i + _size.x], grid[i + _size.x + 1], f.x), f.y)
