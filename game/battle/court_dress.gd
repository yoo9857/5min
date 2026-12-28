## 3장의 전장에 서는 것: 집 · 석상 · 성문 같은 큰 물건(한 장 그림)과 땅에 눕는 그 그림자 · 물가의 바위와 갈대 · 나무숲 · 다리 어귀의 가로등 · 등불의 빛무리.
## 자리는 맵 json 의 terrain.court, 등이 달린 자리는 지형 세트의 scenery.lights.
extends RefCounted

const Slices := preload("res://core/slices.gd")
## 로딩 화면이 도는 동안 한 번에 심고 세우는 수
const PROPS_AT_ONCE := 40
const ART_AT_ONCE := 16
const PAINT := preload("res://game/battle/field_art.gdshader")
const SHADOW := preload("res://game/battle/court_shadow.gdshader")
const HUNG := preload("res://game/battle/court_hung.gdshader")
const TRACK := preload("res://game/battle/court_track.gdshader")
const STONEWORK := preload("res://game/battle/stonework.gd")
const SHEETS := "res://art/terrain/landmarks/%s.png"
const BOXES := "res://art/terrain/landmarks/%s.json"
## 소품 세트의 칸 (art/terrain/isle/prompts.json props_isle · props_isle_b)
enum { BOULDER = 5, CLUSTER = 6, LAMP = 11, SHRUB = 12, CATTAIL = 14, REED = 15, LILY = 16, FLAT_ROCK = 18, FERN = 19 }
## 자리마다의 소품 세트 (지형 세트의 sets 셋째: 장터 · 빈민가 · 묘지): 맵 json 의 props 번호가 100 부터면 이 세트의 칸이다
const THEME := 2
const THEME_FROM := 100
## 물가를 따라 놓는 간격
const SHORE_STEP := 0.92
## 그림자가 눕는 쪽: 물건의 키 1 마다 (옆, 앞). 늦은 오후의 해가 왼쪽 앞에서 든다
## 발치 그늘: 그림의 높이 1 이 땅에서 차지하는 깊이 (카메라가 48도로 내려다본다) · 윤곽 밖으로 번지는 몫
const FOOT_DEEP := 1.345
const FOOT_ROOM := 0.07
const LEAN := Vector2(0.88, -0.42)
## 소품의 그림자도 같은 쪽으로 (PropShadows.bake 의 lit)
const SLANT := Vector3(-0.10, 0.32, 0.0)

static var _boxes: Dictionary = {}

var _field: MapView
var _layout: MapLayout
var _halos: Array[Vector4] = []
var _offsets := PackedVector2Array()


## 나무와 바위 (MapView 의 난수 · 간격 규칙을 그대로 쓴다)
func plant(field: MapView, layout: MapLayout) -> void:
	_field = field
	_layout = layout
	var props := layout.court.list("props")
	var steps: Array[Callable] = []
	for from: int in range(0, props.size(), PROPS_AT_ONCE):
		steps.append(_props.bind(props.slice(from, from + PROPS_AT_ONCE)))
	Slices.build(steps + ([_edge_of_land, _finish_plants] as Array[Callable]))


func _props(rows: Array) -> void:
	for row: Array in rows:
		_prop(int(row[0]), Vector2(row[1], row[2]), float(row[3]))


func _edge_of_land() -> void:
	var layout := _layout
	if layout.court.isle():
		for b: Dictionary in layout.bridges():
			_bridge_lamps(b)
		_shore()


func _finish_plants() -> void:
	_tracks()
	if _layout.post_gate() != "":
		_field.add_child(preload("res://game/battle/court_sleeper.gd").new(_layout))
	STONEWORK.halos(_field, _halos, _offsets)


## 먼저 지나간 사람의 발자국: 왼발 오른발이 길을 따라 이어진다
func _tracks() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 0
	for row: Array in _layout.court.list("tracks"):
		var path := STONEWORK.even(_layout.court.bent(MapLayout.points(row), 6), false, 0.46)
		for i: int in path.size() - 1:
			var way := (path[i + 1] - path[i]).normalized()
			var side := Vector2(-way.y, way.x)
			var at := path[i] + side * (0.15 if i % 2 == 0 else -0.15)
			steps += 1
			for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
				var p := at + side * (uv.x - 0.5) * 0.30 - way * (uv.y - 0.5) * 0.44
				st.set_uv(uv)
				st.add_vertex(Vector3(p.x, _layout.height_at(p) + 0.06, p.y))
	if steps == 0:
		return
	var mat := ShaderMaterial.new()
	mat.shader = TRACK
	mat.render_priority = -13
	STONEWORK.hang(_field, "Tracks", st, mat)


func _prop(frame: int, p: Vector2, size: float, sunk := 0.05) -> void:
	var rise := maxf(_layout.height_at(p), MapLayout.WATER_LEVEL)
	var themed := frame >= THEME_FROM
	var cell := frame - THEME_FROM if themed else frame
	_field._add_instance(THEME if themed else MapView.FOREST_SET, cell, Vector3(p.x, rise - sunk, p.y), size)
	if _layout.court.shore(p) > 0.2:
		var wide := float((_field._scenery["shadows_theme"] as Array)[cell]) if themed else _field._shade_width(cell)
		_field._shadows.add(_layout, p, _layout.ground_height_at(p), size * wide, 0.0)
	var tall := float((_field._scenery["sets"] as Array)[THEME if themed else MapView.FOREST_SET][1])
	for light: Array in _lights("theme" if themed else "props").get(str(cell), []):
		_halo(Vector3(p.x, rise - sunk, p.y), Vector2(float(light[0]), float(light[1])) * tall * size, float(light[2]))


func _bridge_lamps(b: Dictionary) -> void:
	var dir: Vector2 = b["dir"]
	var side := Vector2(-dir.y, dir.x)
	var wide := _layout.road_width * (_layout.main_scale if b["main"] else _layout.side_scale) * 0.5 + 0.22
	for way: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var p: Vector2 = b["center"] + dir * end * (float(b["front"]) + 0.35) + side * way * wide
			_prop(LAMP, p, 0.56, -0.62 - maxf(0.0, 0.12 - _layout.height_at(p)))
			for foot: Array in [[0.62, -0.25, BOULDER, 0.52], [0.95, -1.05, CLUSTER, 0.5], [0.72, 0.5, FERN, 0.46], [1.0, -1.7, CATTAIL, 0.5]]:
				var at := p + side * way * float(foot[0]) + dir * end * float(foot[1])
				_prop(int(foot[2]), at, float(foot[3]), 0.12)


func _lights(key: String) -> Dictionary:
	return (_field._scenery.get("lights", {}) as Dictionary).get(key, {})


func _halo(at: Vector3, offset: Vector2, wide: float) -> void:
	_halos.append(Vector4(at.x, at.y, at.z, wide))
	_offsets.append(offset)


## 섬 둘레: 크고 작은 바위가 이어지고 사이사이 갈대 · 덤불이 끼고, 얕은 물에는 연잎과 젖은 바위가 뜬다. 다리가 닿는 곳은 비운다
func _shore() -> void:
	var rng := _field._rng
	var court := _layout.court
	for land: PackedVector2Array in court.lands:
		var walked := 0.0
		for i: int in land.size():
			var a := land[i]
			var b := land[(i + 1) % land.size()]
			var run := a.distance_to(b)
			while walked < run:
				var p := a.lerp(b, walked / run)
				walked += SHORE_STEP * rng.randf_range(0.7, 1.25)
				if not _field.inside_view(p) or court.on_road(p) > -0.2:
					continue
				var out := Vector2((b - a).y, -(b - a).x).normalized()
				if court.shore(p + out * 0.6) > 0.0:
					out = -out
				if court.on_road(p) > -0.85:
					_prop(CLUSTER if rng.randf() < 0.6 else BOULDER, p, rng.randf_range(0.30, 0.44), 0.14)
				else:
					_edge(p, out, rng)
			walked -= run


func _edge(p: Vector2, out: Vector2, rng: RandomNumberGenerator) -> void:
	var dice := rng.randf()
	if dice < 0.66:
		_prop(BOULDER if rng.randf() < 0.55 else CLUSTER, p + out * rng.randf_range(-0.15, 0.22), rng.randf_range(0.36, 0.78), 0.16)
	elif dice < 0.84:
		_prop(CATTAIL if rng.randf() < 0.5 else REED, p + out * 0.42, rng.randf_range(0.46, 0.68), 0.12)
		_prop(BOULDER, p - out * 0.1, rng.randf_range(0.30, 0.46), 0.14)
	else:
		_prop(SHRUB if rng.randf() < 0.55 else FERN, p - out * 0.55, rng.randf_range(0.42, 0.62))
		_prop(CLUSTER, p + out * 0.2, rng.randf_range(0.34, 0.52), 0.16)
	if rng.randf() < 0.13:
		var afloat := p + out * rng.randf_range(1.3, 2.5)
		if not _layout.court.list("art").any(func(row: Array) -> bool: return afloat.distance_to(Vector2(row[2], row[3])) < float(row[4]) * 0.5 + 1.0):
			_prop(LILY if rng.randf() < 0.66 else FLAT_ROCK, afloat, rng.randf_range(0.5, 0.8), 0.02)


## 벽면에 붙인 그림 [시트, 칸, x, z, 너비, 바닥에서 뜬 높이, 뒤집기, 그림에서 오려 쓸 자리(왼쪽 · 위 · 오른쪽 · 아래 0 ~ 1)]
func _hang_on_walls() -> void:
	var hung: Dictionary[String, SurfaceTool] = {}
	for row: Array in _layout.court.list("hung"):
		var sheet := str(row[0])
		if int(row[1]) >= boxes(sheet).size():
			continue
		if not hung.has(sheet):
			hung[sheet] = SurfaceTool.new()
			hung[sheet].begin(Mesh.PRIMITIVE_TRIANGLES)
		var box: Array = boxes(sheet)[int(row[1])]
		var cut := Rect2(row[7], row[8], float(row[9]) - float(row[7]), float(row[10]) - float(row[8])) if row.size() > 10 else Rect2(0, 0, 1, 1)
		var size := Vector2(row[4], float(row[4]) * float(box[3]) * cut.size.y / (float(box[2]) * cut.size.x))
		for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			var u := 1.0 - uv.x if bool(row[6]) else uv.x
			var at := cut.position + Vector2(u, uv.y) * cut.size
			hung[sheet].set_uv(Vector2(float(box[0]) + at.x * float(box[2]), float(box[1]) + at.y * float(box[3])) / (load(SHEETS % sheet) as Texture2D).get_size())
			hung[sheet].set_uv2(uv)
			hung[sheet].add_vertex(Vector3(float(row[2]) + (uv.x - 0.5) * size.x, float(row[5]) + (1.0 - uv.y) * size.y, float(row[3])))
		for light: Array in _lights(sheet).get(str(row[1]), []):
			_halo(Vector3(row[2], float(row[5]) + (1.0 - float(light[1])) * size.y, row[3]), Vector2((float(light[0]) - 0.5) * size.x * (-1.0 if bool(row[6]) else 1.0), 0.0), float(light[2]))
	for sheet: String in hung:
		var mat := ShaderMaterial.new()
		mat.shader = HUNG
		mat.set_shader_parameter("atlas", load(SHEETS % sheet))
		mat.set_shader_parameter("power", float(_layout.lighting.get("art_power", 1.0)))
		STONEWORK.hang(_field, "Hung_" + sheet, hung[sheet], mat)


## 큰 물건 [시트, 칸, x, z, 너비, 뒤집기]
func raise(field: MapView, layout: MapLayout) -> void:
	_field = field
	_layout = layout
	var cast: Dictionary[String, SurfaceTool] = {}
	var art := layout.court.list("art")
	var steps: Array[Callable] = []
	for from: int in range(0, art.size(), ART_AT_ONCE):
		steps.append(_stand.bind(art.slice(from, from + ART_AT_ONCE), cast))
	steps.append(_shade.bind(cast))
	Slices.build(steps)


func _stand(rows: Array, cast: Dictionary[String, SurfaceTool]) -> void:
	var field := _field
	var layout := _layout
	for row: Array in rows:
		var sheet := str(row[0])
		var at := Vector2(row[2], row[3])
		var flip := row.size() > 5 and bool(row[5])
		var sprite := create(layout, sheet, int(row[1]), at, float(row[4]), flip)
		if sprite == null:
			continue
		var skin := sprite.material_override as ShaderMaterial
		skin.set_shader_parameter("reveal", true)
		skin.set_shader_parameter("air", layout.tone("air", Color.WHITE))
		skin.set_shader_parameter("fire", _fire_at(at))
		sprite.set_meta(TowerClearing.MARK, true)
		field.add_child(sprite)
		var size := (sprite.mesh as QuadMesh).size
		for light: Array in _lights(sheet).get(str(row[1]), []):
			_halo(sprite.position, Vector2((float(light[0]) - 0.5) * size.x * (-1.0 if flip else 1.0), (1.0 - float(light[1])) * size.y), float(light[2]))
		if layout.court.shore(at) > 0.0:
			_cast(cast, sheet, int(row[1]), sprite.position, size, flip)


func _shade(cast: Dictionary[String, SurfaceTool]) -> void:
	var field := _field
	var layout := _layout
	for sheet: String in cast:
		var mat := ShaderMaterial.new()
		mat.shader = SHADOW
		mat.render_priority = -12
		mat.set_shader_parameter("atlas", load(SHEETS % sheet))
		mat.set_shader_parameter("shade", layout.tone("cast", Color("0e2030")))
		mat.set_shader_parameter("power", float(layout.lighting.get("cast_power", 0.5)))
		STONEWORK.hang(field, "Shade_" + sheet, cast[sheet], mat)
	_hang_on_walls()
	STONEWORK.halos(field, _halos, _offsets)


## 이 자리에 닿는 등불의 빛 (terrain.court.lamps)
func _fire_at(at: Vector2) -> float:
	var sum := 0.0
	for row: Array in _layout.court.list("lamps"):
		var near := 1.0 - at.distance_to(Vector2(row[0], row[1])) / (float(row[2]) * 1.35)
		if near > 0.0:
			sum += near * near * float(row[3])
	return minf(sum, 0.8)


## 물건의 윤곽을 땅에 비스듬히 편 네모 한 장
func _cast(cast: Dictionary[String, SurfaceTool], sheet: String, index: int, at: Vector3, size: Vector2, flip: bool) -> void:
	if not cast.has(sheet):
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		cast[sheet] = made
	var tex := load(SHEETS % sheet) as Texture2D
	var box: Array = boxes(sheet)[index]
	var corners: Array[Vector2] = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]
	for corner: Vector2 in corners:
		var side := lerpf(-FOOT_ROOM, 1.0 + FOOT_ROOM, corner.x)
		var rise := lerpf(0.62, -FOOT_ROOM, corner.y)
		var u := 1.0 - side if flip else side
		cast[sheet].set_color(Color(1, 0, 0))
		cast[sheet].set_uv(Vector2(float(box[0]) + u * float(box[2]), float(box[1]) + (1.0 - rise) * float(box[3])) / tex.get_size())
		cast[sheet].set_uv2(Vector2(side, rise))
		cast[sheet].add_vertex(Vector3(at.x + (side - 0.5) * size.x, at.y + 0.04, at.z - rise * size.y * FOOT_DEEP))
	for uv: Vector2 in corners:
		var up := 1.0 - uv.y
		var u := 1.0 - uv.x if flip else uv.x
		cast[sheet].set_color(Color(0, 0, 0))
		var p := Vector2(at.x + (uv.x - 0.5) * size.x + LEAN.x * size.y * up, at.z - size.x * 0.06 + LEAN.y * size.y * up)
		cast[sheet].set_uv(Vector2(float(box[0]) + u * float(box[2]), float(box[1]) + uv.y * float(box[3])) / tex.get_size())
		cast[sheet].set_uv2(Vector2(uv.x, up))
		cast[sheet].add_vertex(Vector3(p.x, at.y + 0.05, p.y))


static func boxes(sheet: String) -> Array:
	if not _boxes.has(sheet):
		var data: Variant = JsonIO.read(BOXES % sheet)["data"]
		_boxes[sheet] = data["boxes"] if data is Dictionary else []
	return _boxes[sheet]


static func create(layout: MapLayout, sheet: String, index: int, at: Vector2, wide: float, flip: bool) -> MeshInstance3D:
	var tex := load(SHEETS % sheet) as Texture2D if ResourceLoader.exists(SHEETS % sheet) else null
	if tex == null or index >= boxes(sheet).size():
		GameLog.warn_once("court-art:" + sheet, "Map", "큰 물건 그림 '%s' %d 없음 → 빼고 표시" % [sheet, index])
		return null
	var box: Array = boxes(sheet)[index]
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, wide * float(box[3]) / float(box[2]))
	quad.center_offset.y = quad.size.y * 0.5
	var mat := ShaderMaterial.new()
	mat.shader = PAINT
	mat.set_shader_parameter("atlas", tex)
	mat.set_shader_parameter("region", Vector4(float(box[0]) / tex.get_width(), float(box[1]) / tex.get_height(), float(box[2]) / tex.get_width(), float(box[3]) / tex.get_height()))
	mat.set_shader_parameter("kind", -1)
	mat.set_shader_parameter("flip", flip)
	mat.set_shader_parameter("sun", layout.tone("sun", Color.WHITE))
	mat.set_shader_parameter("shade", layout.tone("shade", Color("98b3cb")))
	mat.set_shader_parameter("power", float(layout.lighting.get("art_power", layout.lighting.get("power", 1.0))))
	var sprite := MeshInstance3D.new()
	sprite.name = "%s_%d" % [sheet, index]
	var rise := MapLayout.WATER_LEVEL
	for step: float in [-0.4, 0.0, 0.4]:
		rise = maxf(rise, layout.ground_height_at(at + Vector2(step * wide, 0.0)))
	sprite.position = Vector3(at.x, rise + 0.02, at.y)
	sprite.mesh = quad
	sprite.material_override = mat
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.extra_cull_margin = wide
	return sprite
