## 전투 맵 그리기: 바닥은 재질 섞기(스플랫) — 지형 세트(data/config/terrain/<set>.json)의 반복 재질 8종을
## 맵마다 구운 비율(art/map/<id>/splat_a·b.png + splat.json, tools/art/map_guide.py)대로 ground.gdshader 가 섞는다.
## 그 위에 흐르는 물·다리·관문을 3D 로 얹고,
## 숲·언덕·동굴·맵 테두리에 나무·바위(art/sprites/props_forest), 들판·물가에 풀·꽃·갈대·연잎(art/sprites/props_detail)을 흩어 심는다.
## 소품은 종류마다 MultiMesh 하나 + 바람에 흔들리는 빌보드 셰이더(prop_billboard.gdshader)로 그린다.
## 스플랫이나 지형 세트가 없으면 도형(초록 바닥 + 흙길)으로 대신한다. 배치는 맵 json 좌표만 따르고, 같은 맵은 항상 같은 모양(고정 시드).
class_name MapView
extends Node3D

const SPLAT_DIR := "res://art/map/%s/"
const TERRAIN_DIR := "res://data/config/terrain/%s.json"
const DEFAULT_TERRAIN_SET := "forest"
## ground.gdshader 의 칸 수와 같아야 한다 (재질 layer_0..7, 스탬프 stamp_0..2, 스탬프 자리 stamps[8], 무늬 무리 road·meadow·forest)
const LAYER_SLOTS := 8
const STAMP_SLOTS := 3
const MAX_STAMP_SPOTS := 8
const DECAL_GROUPS: Array[String] = ["road", "meadow", "forest"]
const DECAL_FRAME_SLOTS := 4
const WATER_SHADER := "res://game/battle/water.gdshader"
const PROP_SHADER := "res://game/battle/prop_billboard.gdshader"
## 숲 소품의 용사 투시: 아래 그리기 → 덮개 (본 그리기의 next_pass 사슬, prop_billboard.gdshaderinc 맨 위)
const PROP_UNDER_SHADER := "res://game/battle/prop_billboard_under.gdshader"
const PROP_VEIL_SHADER := "res://game/battle/prop_billboard_veil.gdshader"
const GROUND_SHADER := "res://game/battle/ground.gdshader"
const SPRITE_DIR := "res://art/sprites/"
const FOREST_SET := 0
const DETAIL_SET := 1
## [스프라이트 id, 가장 큰 칸의 월드 높이, 프레임별 흔들림]
const PROP_SETS: Array = [
	["props_forest", 3.8, [0.05, 0.05, 0.04, 0.05, 0.06, 0.0, 0.0, 0.0]],
	["props_detail", 0.75, [0.12, 0.1, 0.1, 0.1, 0.1, 0.1, 0.08, 0.06, 0.1, 0.0, 0.0, 0.0]],
]
const TREES: Array[int] = [0, 1, 2, 3]
const BUSH := 4
const ROCKS: Array[int] = [5, 6]
const STUMP := 7
## props_forest 프레임별 발밑 그림자 폭 (월드, 나무 4 · 덤불 · 바위 2 · 그루터기) · 땅에서 띄움 · 이동 범위 밖 어디까지
const PROP_SHADOWS: Array[float] = [2.6, 2.6, 2.4, 2.6, 1.7, 2.0, 2.0, 1.3]
const SHADOW_REACH := 4.0
const GRASS: Array[int] = [0, 1]
const FLOWERS: Array[int] = [2, 3, 4, 5, 7]
const FERN := 6
const REEDS := 8
const LILY := 9
const PEBBLES := 10
const MUSHROOMS := 11
const DETAIL_DENSITY := 0.119
const SCATTER_SEED := 20261210
const PROP_GAP := 1.15
const GROUND_CELL := 0.5
## 재질·무늬 격자 한 칸의 최소 월드 크기 (설정이 0 이나 음수여도 셰이더가 0 으로 나누지 않게)
const MIN_TILE := 0.5
const WATER_Y := MapLayout.WATER_LEVEL
const STRUCTURE := preload("res://game/battle/field_structures.gd")
const PORTAL := preload("res://game/battle/field_portal.gd")
const SKIRT := 54.0
const SKIRT_CELL := 2.0

const GROUND_COLOR := Color(0.36, 0.62, 0.32)
const OUTER_COLOR := Color(0.13, 0.33, 0.16)
const ROAD_COLOR := Color(0.72, 0.6, 0.42)

var _ground: GroundMesh
var _layout: MapLayout
var _rng := RandomNumberGenerator.new()
## 세트마다 { textures: Array[Texture2D], pixel: float }
var _sets: Array[Dictionary] = []
var _flower_noise := FastNoiseLite.new()
var _placed: Dictionary = {}
var _blocked: PackedByteArray = PackedByteArray()
var _blocked_origin := Vector2.ZERO
var _blocked_size := Vector2i.ZERO
const BLOCK_CELL := 0.5
## Vector2i(세트, 프레임) → [Transform3D]. 다 심은 뒤 종류마다 MultiMesh 하나로 그린다 (수천 개도 그리기 호출 수십 번).
var _instances: Dictionary = {}
var _plaza := Vector3.ZERO
var _portals: Dictionary = {}
var _gate_clearings: Array[Rect2] = []
## 소품 발밑 그림자 자리 (MultiMesh 하나로 그린다)
var _shadows := preload("res://game/battle/prop_shadows.gd").new()


func camera_offset(base: Vector3) -> Vector3:
	return Vector3(0.0, float(GameDB.bal("camera.height", base.y)), float(GameDB.bal("camera.back", base.z)))


func build(layout: MapLayout) -> void:
	build_floor(layout)
	build_scenery()


func build_floor(layout: MapLayout, sampled: GroundMesh = null) -> void:
	_ground = sampled
	_layout = layout
	_rng.seed = SCATTER_SEED + (0 if layout.map_id == "forest_edge" else layout.map_id.hash())
	var extent := extent_of(layout)
	_build_blocked_grid(extent + Vector2(4, 4))
	var terrain := _terrain_material()
	for r: Rect2 in GroundMesh.skirt(extent,SKIRT):
		_add_ground(r, terrain if terrain != null else _flat_material(OUTER_COLOR), SKIRT_CELL)
	_add_ground(Rect2(-extent, extent * 2.0), terrain if terrain != null else _flat_material(GROUND_COLOR), GROUND_CELL)
	if _ground.deferred:
		_ground.assemble()
	else:
		_ground.finish(self)
	if terrain == null:
		_add_fallback_roads()


func build_scenery() -> void:
	var brush := preload("res://game/battle/field_scenery.gd").new()
	while not brush.advance(self):
		pass


func _add_portals(layout: MapLayout) -> void:
	for id: String in layout.gates:
		var gate := PORTAL.new()
		add_child(gate)
		gate.build(layout, id)
		_portals[id] = gate
	if not _portals.is_empty():
		Events.gate_warning.connect(_warn_gates)
		Events.gate_spawned.connect(_flash_gate)


## 바닥 재질 섞기 재료: 이 맵의 스플랫 + 지형 세트. 하나라도 빠지거나 깨졌으면 null (도형으로 대신).
func _terrain_material() -> ShaderMaterial:
	var dir := SPLAT_DIR % _layout.map_id
	var splat: Variant = JsonIO.read(dir + "splat.json")["data"] if _layout.map_id != "" else null
	if not (splat is Dictionary):
		GameLog.warn_once("splat:" + dir, "Map", "바닥 스플랫 없음 → 도형으로 표시 (python tools/art/map_guide.py 로 굽기)")
		return null
	var set_id := str(_layout.terrain.get("set", DEFAULT_TERRAIN_SET))
	var read := JsonIO.read(TERRAIN_DIR % set_id)
	if not (read["data"] is Dictionary):
		GameLog.error("Map", "지형 세트 '%s' 읽기 실패: %s → 도형으로 표시" % [set_id, read.get("error", "")])
		return null
	var cfg: Dictionary = read["data"]
	var names: Array = (splat as Dictionary).get("layers", [])
	var files: Array = (splat as Dictionary).get("files", [])
	if names.size() != LAYER_SLOTS or files.size() != 2:
		GameLog.error("Map", "스플랫 형식이 셰이더와 다름 (재질 %d개, 파일 %d개) → 다시 굽기" % [names.size(), files.size()])
		return null
	var mat := _flat_material(GROUND_COLOR)
	var layers: Dictionary = cfg.get("layers", {})
	var tiles := PackedFloat32Array()
	var heights := PackedFloat32Array()
	var saturations := PackedFloat32Array()
	var tints := PackedVector3Array()
	for i: int in LAYER_SLOTS:
		var def: Variant = layers.get(str(names[i]))
		var tex := _texture(str((def as Dictionary).get("texture", ""))) if def is Dictionary else null
		if tex == null:
			GameLog.error("Map", "지형 세트 '%s' 재질 '%s' 없음 → 도형으로 표시" % [set_id, names[i]])
			return null
		mat.set_shader_parameter("layer_%d" % i, tex)
		tiles.append(maxf(MIN_TILE, float((def as Dictionary).get("tile", MIN_TILE))))
		heights.append(float((def as Dictionary).get("height", 0.0)))
		saturations.append(clampf(float((def as Dictionary).get("saturation", 1.0)), 0.0, 2.0))
		tints.append(_vec3((def as Dictionary).get("tint"), Vector3.ONE))
	for k: int in files.size():
		var tex := _texture(dir + str(files[k]))
		if tex == null:
			GameLog.error("Map", "스플랫 %s 로드 실패 → 도형으로 표시" % files[k])
			return null
		mat.set_shader_parameter("splat_" + "ab"[k], tex)
	var ext := _vec2((splat as Dictionary).get("extent"), extent_of(_layout))
	mat.set_shader_parameter("has_splat", true)
	mat.set_meta(&"snowbound", _layout.snowbound())
	mat.set_shader_parameter("splat_rect", Vector4(-ext.x, -ext.y, ext.x * 2.0, ext.y * 2.0))
	mat.set_shader_parameter("outside_layer", maxi(0, names.find(str(cfg.get("outside", "")))))
	mat.set_shader_parameter("layer_tile", tiles)
	mat.set_shader_parameter("layer_height", heights)
	mat.set_shader_parameter("layer_saturation", saturations)
	mat.set_shader_parameter("layer_tint", tints)
	for key: String in ["blend_depth", "edge_warp", "macro_strength", "bump_strength"]:
		if cfg.has(key):
			mat.set_shader_parameter(key, float(cfg[key]))
	_apply_decals(mat, cfg.get("decals"))
	_apply_stamps(mat, cfg.get("stamps"))
	mat.set_shader_parameter("meadow", _layout.tone("leaf", Color("81ba56")))
	mat.set_shader_parameter("trail", _layout.tone("trail", Color("d8b57f")))
	mat.set_shader_parameter("patch_offset", Vector2(_rng.seed % 131, _rng.seed % 71))
	return mat


## 바닥 무늬: 무리(길·들판·숲)마다 격자 칸 크기·확률·크기·쓸 아틀라스 칸. 없으면 무늬 없이.
func _apply_decals(mat: ShaderMaterial, raw: Variant) -> void:
	if not (raw is Dictionary):
		return
	var d: Dictionary = raw
	var atlas := _texture(str(d.get("texture", "")))
	if atlas == null:
		GameLog.warn_once("decals", "Map", "바닥 무늬 아틀라스 없음 → 무늬 없이 표시")
		return
	mat.set_shader_parameter("has_decals", true)
	mat.set_shader_parameter("decal_atlas", atlas)
	var grid := Vector2(maxf(1.0, float(d.get("cols", 1))), maxf(1.0, float(d.get("rows", 1))))
	mat.set_shader_parameter("decal_grid", grid)
	for group: String in DECAL_GROUPS:
		var g: Variant = d.get(group)
		if not (g is Dictionary):
			continue
		var frames := Vector4(-1, -1, -1, -1)
		var count := 0
		for f: Variant in (g as Dictionary).get("frames", []):
			if count < DECAL_FRAME_SLOTS and int(f) >= 0 and int(f) < int(grid.x * grid.y):
				frames[count] = float(f)
				count += 1
		var cell := maxf(MIN_TILE, float((g as Dictionary).get("cell", MIN_TILE)))
		mat.set_shader_parameter("decal_" + group, Vector4(cell, clampf(float((g as Dictionary).get("chance", 0.0)), 0.0, 1.0),
				clampf(float((g as Dictionary).get("size", 1.0)), 0.1, cell), count))
		mat.set_shader_parameter("decal_%s_frames" % group, frames)


## 스탬프: 지형의 원(광장 하나, 여울 여러 개 …)마다 그림 한 장을 찍는다. 자리 = Vector4(x, 반 크기, z, 스탬프 칸).
func _apply_stamps(mat: ShaderMaterial, raw: Variant) -> void:
	if not (raw is Array):
		return
	var spots := PackedVector4Array()
	var slot := 0
	for s: Variant in raw:
		if not (s is Dictionary) or slot >= STAMP_SLOTS:
			continue
		var tex := _texture(str((s as Dictionary).get("texture", "")))
		if tex == null:
			GameLog.warn_once("stamp:%s" % (s as Dictionary).get("id", ""), "Map", "스탬프 '%s' 그림 없음 → 빼고 표시" % (s as Dictionary).get("id", ""))
			continue
		mat.set_shader_parameter("stamp_%d" % slot, tex)
		var grow := float((s as Dictionary).get("scale", 1.0))
		for c: Vector3 in _terrain_circles(str((s as Dictionary).get("terrain", ""))):
			if spots.size() < MAX_STAMP_SPOTS:
				spots.append(Vector4(c.x, c.z * grow, c.y, slot))
		slot += 1
	while spots.size() < MAX_STAMP_SPOTS:
		spots.append(Vector4.ZERO)
	mat.set_shader_parameter("stamps", spots)
	mat.set_shader_parameter("stamp_count", mini(MAX_STAMP_SPOTS, _count_spots(spots)))


static func _count_spots(spots: PackedVector4Array) -> int:
	var n := 0
	for v: Vector4 in spots:
		if v.y > 0.0:
			n += 1
	return n


## terrain[key] 가 원 하나 [x, z, r] 이든 원 목록이든 → [Vector3(x, z, r)]
func _terrain_circles(key: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var raw: Variant = _layout.terrain.get(key)
	if raw is Array and not (raw as Array).is_empty() and not ((raw as Array)[0] is Array):
		raw = [raw]
	if raw is Array:
		for c: Variant in raw:
			if c is Array and (c as Array).size() >= 3:
				out.append(_circle(c))
	return out


func _flat_material(color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(GROUND_SHADER) as Shader
	mat.set_shader_parameter("has_splat", false)
	mat.set_shader_parameter("base_color", color)
	mat.set_shader_parameter("noise_lattice", NoiseLattice.texture())
	return mat


static func _texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


## 바닥 한 조각: rect 를 cell 격자로 나누고 언덕 높이(MapLayout.ground_height_at — 다리 밑은 강바닥 그대로)만큼 올린 메시. 재질은 월드 좌표로 입히므로 UV 가 필요 없다.
## 바닥 한 판을 모은다 (조각마다 필요한 셰이더 사본으로, GroundMesh — build 가 다 모은 뒤 finish 로 노드를 붙인다)
func _add_ground(rect: Rect2, mat: ShaderMaterial, cell: float) -> void:
	if _ground == null:
		_ground = GroundMesh.new(_layout)
	_ground.add(rect, mat, cell)


func _add_fallback_roads() -> void:
	for path: PackedVector2Array in _layout.road_polylines():
		for i: int in path.size() - 1:
			_add_road(path[i], path[i + 1])


func _add_road(a: Vector2, b: Vector2) -> void:
	var seg := b - a
	var road := Visuals.box(Vector3(_layout.road_width, 0.02, seg.length() + _layout.road_width), ROAD_COLOR)
	road.position = Vector3((a.x + b.x) * 0.5, -0.04, (a.y + b.y) * 0.5)
	road.rotation.y = atan2(seg.x, seg.y)
	add_child(road)


## 강 길을 따라 띠 모양 메시를 만들고 흐르는 물 셰이더를 입힌다 (UV.x = 흐름 방향 거리, UV.y = 강 폭 0..1).
func _add_river() -> void:
	var pts := _layout.river_path()
	if pts.size() < 2:
		return
	## 둑 경사 안까지 수면을 뻗어 물과 땅이 실제로 만나는 지점에서 물결이 끝나게 한다.
	var half := _layout.river_width() * 0.5 + MapLayout.BANK_SLOPE * 0.53
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dist := 0.0
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i: int in pts.size():
		var dir_in := (pts[i] - pts[i - 1]).normalized() if i > 0 else Vector2.ZERO
		var dir_out := (pts[i + 1] - pts[i]).normalized() if i < pts.size() - 1 else Vector2.ZERO
		var dir := (dir_in + dir_out).normalized()
		var side := Vector2(-dir.y, dir.x) * half
		var l := Vector3(pts[i].x + side.x, WATER_Y, pts[i].y + side.y)
		var r := Vector3(pts[i].x - side.x, WATER_Y, pts[i].y - side.y)
		if i > 0:
			var d0 := dist
			dist += pts[i].distance_to(pts[i - 1])
			_quad(st, prev_l, prev_r, l, r, d0, dist)
		prev_l = l
		prev_r = r
	_add_water_mesh(st)


## 연못은 강보다 물살이 약하다. 지형이 물가보다 높게 올라오는 부분과 작은 굴곡으로 윤곽을 잡는다.
func _add_ponds() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for c: Vector4 in _layout.circles("ponds"):
		any = true
		var steps := 28
		for k: int in steps:
			var a0 := TAU * k / steps
			var a1 := TAU * (k + 1) / steps
			var rim0 := _pond_shore(c, a0)
			var rim1 := _pond_shore(c, a1)
			for v: Vector3 in [Vector3(c.x, 0.5, c.y), Vector3(rim0.x, 1.0, rim0.y), Vector3(rim1.x, 1.0, rim1.y)]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v.x * 0.4, v.y))
				st.add_vertex(Vector3(v.x, WATER_Y, v.z))
	if any:
		_add_water_mesh(st, true)


func _pond_shore(c: Vector4, angle: float) -> Vector2:
	var bank := 1.08 + 0.087 * sin(angle * 3.0 + c.x) + 0.052 * cos(angle * 5.0 + c.y)
	return Vector2(c.x, c.y) + Vector2.from_angle(angle) * c.z * bank


## 먼 쪽 물이 앞쪽의 반투명 세계수, 포탈과 결계를 덮지 않게 한다.
func _add_water_mesh(st: SurfaceTool, pond := false) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load(WATER_SHADER) as Shader
	mat.render_priority = -15
	mat.set_shader_parameter("pond", pond)
	mat.set_shader_parameter("glacial", _layout.snowbound())
	mat.set_shader_parameter("noise_lattice", NoiseLattice.texture())
	var tones: Array = _layout.lighting.get("water", [])
	if tones.size() >= 2:
		mat.set_shader_parameter("shallow_color", Color(Color(str(tones[0])), 0.56))
		mat.set_shader_parameter("deep_color", Color(Color(str(tones[1])), 0.91))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


func _quad(st: SurfaceTool, a_l: Vector3, a_r: Vector3, b_l: Vector3, b_r: Vector3, u0: float, u1: float) -> void:
	var verts: Array[Vector3] = [a_l, a_r, b_l, b_l, a_r, b_r]
	var uvs: Array[Vector2] = [Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 0), Vector2(u1, 0), Vector2(u0, 1), Vector2(u1, 1)]
	for k: int in verts.size():
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[k])
		st.add_vertex(verts[k])


## 보행 판정과 같은 양쪽 길이와 높이로 시각 상판을 맞춘다.
func _add_bridges() -> void:
	for b: Dictionary in _layout.bridges():
		var structure := STRUCTURE.new(_layout, b["center"], b["dir"])
		add_child(structure.bridge(float(b["back"]), float(b["front"]), float(b["deck"])))


## 각 문이 예고와 실제 소환에 따로 반응한다. 동시 소환은 빛 한 번으로 합친다.
func _warn_gates(warnings: Array[Dictionary], lead_sec: float) -> void:
	for warning: Dictionary in warnings:
		var id := str(warning.get("id", ""))
		if _portals.has(id):
			_portals[id].warn(lead_sec)


func _flash_gate(id: String) -> void:
	if _portals.has(id):
		_portals[id].flash()


func _load_prop_set(id: String, tallest: float) -> Dictionary:
	var dir := SPRITE_DIR + id + "/"
	var meta: Variant = JsonIO.read(dir + id + ".json")["data"]
	var textures: Array[Texture2D] = []
	if not (meta is Dictionary):
		GameLog.warn_once("props:" + id, "Map", "소품 스프라이트 '%s' 없음 → 빼고 표시" % id)
		return { "textures": textures, "pixel": 0.01 }
	for i: int in int(meta.get("frame_count", 0)):
		var tex := load(dir + "frame_%02d.png" % i) as Texture2D
		if tex == null:
			GameLog.error("Map", "소품 '%s' 프레임 %d 로드 실패" % [id, i])
			textures.clear()
			break
		textures.append(tex)
	return { "textures": textures, "pixel": tallest / maxf(1.0, float(meta.get("frame_h", 256))) }


func _has_set(index: int) -> bool:
	return index < _sets.size() and not (_sets[index]["textures"] as Array).is_empty()


func _plant_props(extent: Vector2) -> void:
	for c: Vector4 in _layout.circles("forests"):
		_scatter(Vector2(c.x, c.y), c.z, c.z * c.z * PI / 1.5, func(edge: float) -> int:
			if edge > 0.75 and _rng.randf() < 0.45:
				return BUSH if _rng.randf() < 0.8 else STUMP
			return TREES[_rng.randi_range(0, TREES.size() - 1)])
	for c: Vector4 in _layout.circles("hills"):
		_scatter(Vector2(c.x, c.y), c.z, 3.0, func(_edge: float) -> int: return ROCKS[_rng.randi_range(0, 1)] if _rng.randf() < 0.7 else BUSH)
	var cave: Variant = _layout.terrain.get("cave")
	if cave is Array:
		var c := _circle(cave)
		for k: int in 5:
			var a := PI + PI * (k + 0.5) / 5.0
			_plant(Vector2(c.x, c.y) + Vector2(cos(a), sin(a)) * c.z * 1.1, ROCKS[k % 2], 1.3)
	_plant_border(extent)
	_plant_north_backdrop(extent)


func _plant_north_backdrop(extent: Vector2) -> void:
	for row: int in 5:
		for x: int in range(-int(extent.x) - 9, int(extent.x) + 10, 2):
			var p := Vector2(x + _rng.randf_range(-0.7, 0.7), -extent.y - 10.0 - 1.7 * row)
			_plant(p, TREES[_rng.randi_range(0, TREES.size() - 1)], _rng.randf_range(1.1, 1.55))


## 이동 범위 밖 테두리를 나무로 두른다. 관문 길이 지나가는 자리는 비운다.
func _plant_border(extent: Vector2) -> void:
	var inner := _layout.half_size + Vector2(0.8, 0.8)
	var outer := extent + Vector2(9.0, 9.0)
	var step := 1.6
	var x := -outer.x
	while x <= outer.x:
		var z := -outer.y
		while z <= outer.y:
			var p := Vector2(x, z) + Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.5, 0.5))
			if absf(p.x) > inner.x or absf(p.y) > inner.y:
				var kind := TREES[_rng.randi_range(0, TREES.size() - 1)] if _rng.randf() < 0.85 else BUSH
				_plant(p, kind, _rng.randf_range(0.9, 1.15))
			z += step
		x += step


## 원 안에 서로 PROP_GAP 이상 떨어지게 count 개를 심는다. pick(가장자리 비율 0..1) 이 소품 번호를 고른다.
func _scatter(center: Vector2, radius: float, count: float, pick: Callable) -> void:
	var want := int(count)
	var tries := want * 12
	while want > 0 and tries > 0:
		tries -= 1
		var r := radius * sqrt(_rng.randf())
		var a := _rng.randf() * TAU
		var p := center + Vector2(cos(a), sin(a)) * r
		if _plant(p, pick.call(r / maxf(0.01, radius)), _rng.randf_range(0.85, 1.15)):
			want -= 1


func _plant(p: Vector2, frame: int, size: float) -> bool:
	if frame < 0 or frame >= (_sets[FOREST_SET]["textures"] as Array).size() or _is_blocked(p):
		return false
	var cell := Vector2i(floori(p.x / PROP_GAP), floori(p.y / PROP_GAP))
	for dx: int in [-1, 0, 1]:
		for dz: int in [-1, 0, 1]:
			for q: Vector2 in _placed.get(cell + Vector2i(dx, dz), []):
				if q.distance_squared_to(p) < PROP_GAP * PROP_GAP:
					return false
	if not _placed.has(cell):
		_placed[cell] = []
	(_placed[cell] as Array).append(p)
	if frame in TREES:
		for clearing: Rect2 in _gate_clearings:
			if clearing.has_point(p):
				frame = BUSH
				size *= 0.75
				break
	var tall := frame in TREES
	var rise := _layout.ground_height_at(p)
	if tall:
		size *= 0.92 + 0.16 * sin(p.x * 2.3 + p.y * 4.17)
	_add_instance(FOREST_SET, frame, Vector3(p.x, rise - 0.07 * size, p.y), size)
	if inside_view(p):
		_shadows.add(_layout, p, rise, size * PROP_SHADOWS[frame], 1.0 if tall else 0.0)
	return true


func _add_instance(set_index: int, frame: int, pos: Vector3, size: float) -> void:
	var flip := -1.0 if _rng.randf() < 0.5 else 1.0
	var span := 1.0 + 0.115 * sin(pos.x * 7.23 + pos.z * 2.17)
	var key := Vector2i(set_index, frame)
	if not _instances.has(key):
		_instances[key] = []
	(_instances[key] as Array).append(Transform3D(Basis.from_scale(Vector3(size * flip * span, size, size)), pos))


## 들판에 풀·꽃 (꽃은 노이즈로 군락을 이룸), 숲 바닥에 고사리·버섯, 길가에 자갈, 강가·연못가에 갈대, 연못에 연잎.
func _plant_details() -> void:
	_flower_noise.seed = _rng.seed
	_flower_noise.frequency = 0.115
	var bounds := _layout.move_bounds().grow(1.0)
	var count := int(bounds.get_area() * DETAIL_DENSITY)
	var forests := _layout.circles("forests")
	for i: int in count:
		var p := bounds.position + Vector2(_rng.randf(), _rng.randf()) * bounds.size
		if _is_blocked(p):
			continue
		var wet := _flower_noise.get_noise_2dv(p)
		if wet > -0.36:
			_tuft(p, _in_any(p, forests), wet > 0.18)
	for c: Vector4 in forests:
		for j: int in ceili(c.z * 2.2):
			var p := Vector2(c.x, c.y) + Vector2.from_angle(_rng.randf() * TAU) * (c.z + 0.24)
			if not _is_blocked(p):
				_tuft(p, true, false)
	for i: int in 17:
		var p := Vector2(_plaza.x, _plaza.y) + Vector2.from_angle(TAU * (i + 0.35) / 17.0) * _rng.randf_range(5.3, 6.5)
		if not _is_blocked(p):
			_tuft(p, false, i % 3 != 0)
	for path: PackedVector2Array in _layout.road_polylines():
		_line_details(path, _layout.road_width * _layout.main_scale * 0.5 + 0.54, 3.0, PEBBLES, 0.12)
	for c: Vector4 in _layout.circles("ponds"):
		var steps := int(TAU * c.z / 0.9)
		for k: int in steps:
			if _rng.randf() < 0.6:
				var a := TAU * k / steps + _rng.randf_range(-0.1, 0.1)
				var bank := _pond_shore(c, a)
				_add_detail(bank, REEDS, _rng.randf_range(1.05, 1.65))
				if _rng.randf() < 0.44:
					_add_detail(bank + Vector2.from_angle(a) * 0.51, FERN, _rng.randf_range(0.9, 1.45))
		if _layout.snowbound():
			continue
		for k: int in int(c.z * c.z * 0.6):
			var r := c.z * 0.75 * sqrt(_rng.randf())
			var a := _rng.randf() * TAU
			var lily := Vector2(c.x, c.y) + Vector2(cos(a), sin(a)) * r
			var size := _rng.randf_range(0.60, 1.29)
			_add_instance(DETAIL_SET, LILY, Vector3(lily.x, WATER_Y + 0.03, lily.y), size)
			_shadows.add(_layout, lily, WATER_Y, 1.11 * size, -0.5)
	_river_reeds(_layout.river_path())


## 한쪽씩 물길을 따라가며 갈대 군락 사이에 여백을 남긴다. 물속의 낮은 포기부터 둑 위의 잎까지 이어 준다.
func _river_reeds(pts: PackedVector2Array) -> void:
	var half := _layout.river_width() * 0.5
	var fords := _layout.circles("fords")
	for s: float in [-1.0, 1.0]:
		var along := _rng.randf_range(0.0, 1.2)
		for i: int in pts.size() - 1:
			var seg := pts[i + 1] - pts[i]
			var run := seg.length()
			var tangent := seg.normalized()
			var outward := Vector2(-tangent.y, tangent.x) * s
			while along < run:
				var base := pts[i] + tangent * along + outward * half
				along += _rng.randf_range(1.14, 2.93)
				if _in_any(base, fords):
					continue
				var size := _rng.randf_range(1.0, 1.98)
				var clump := base + outward * _rng.randf_range(0.42, 1.09)
				var spread := tangent * (1.0 if _rng.randf() < 0.5 else -1.0)
				if _rng.randf() < 0.74:
					_add_detail(clump, REEDS, size)
					_add_detail(clump + spread * 0.46 - outward * 0.21, REEDS, size * 0.58)
				else:
					_add_detail(base + outward * 1.05, PEBBLES, size * 1.44)
				var crest := base + outward * _rng.randf_range(1.21, 1.64)
				_add_detail(crest - spread * 0.26, FERN, _rng.randf_range(0.86, 1.62))
				_add_detail(crest + spread * 0.34, GRASS[_rng.randi_range(0, 1)], size * 0.82)
			along -= run


## 군락의 큰 포기 한쪽으로 낮은 잎과 같은 꽃이 이어지게 한다. 숲 가장자리의 양치류와 버섯은 키가 더 낮다.
func _tuft(p: Vector2, shade: bool, blooms: bool) -> void:
	var frame := GRASS[_rng.randi_range(0, 1)]
	if shade:
		frame = MUSHROOMS if _rng.randf() < 0.24 else FERN
	elif blooms:
		frame = FLOWERS[_rng.randi_range(0, FLOWERS.size() - 1)]
	var size := _rng.randf_range(0.96, 1.42) if blooms or shade else _rng.randf_range(0.75, 1.19)
	_add_detail(p, frame, size)
	var angle := _rng.randf() * TAU
	for j: int in (3 if blooms else 2):
		angle += _rng.randf_range(1.32, 2.43)
		var q := p + Vector2.from_angle(angle) * size * _rng.randf_range(0.42, 0.87)
		if _is_blocked(q):
			continue
		var next := frame if j == 0 and blooms and not shade else GRASS[_rng.randi_range(0, 1)]
		_add_detail(q, next, size * _rng.randf_range(0.48, 0.85))


## 선을 따라 양옆(offset)에 spacing 간격으로 chance 확률로 심는다.
func _line_details(pts: PackedVector2Array, offset: float, spacing: float, frame: int, chance: float) -> void:
	for i: int in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var seg := b - a
		var n := maxi(1, int(seg.length() / spacing))
		var side := Vector2(-seg.y, seg.x).normalized()
		for k: int in n:
			var base := a + seg * (k + _rng.randf()) / n
			for s: float in [-1.0, 1.0]:
				if _rng.randf() < chance:
					_add_detail(base + side * s * (offset + _rng.randf_range(0.0, 0.4)), frame, _rng.randf_range(0.85, 1.25))


## 광장과 다리 주변은 비워 두고 길이 갈라지는 곳에서는 자갈끼리 간격을 확보한다.
func _add_detail(p: Vector2, frame: int, size: float) -> void:
	var delta := p - Vector2(_plaza.x, _plaza.y)
	if _plaza.z > 0.0 and (delta.length() < _plaza.z + 0.58 or (absf(delta.x) < 3.65 and delta.y < 0.0 and delta.y > -6.0)):
		return
	for bridge: Dictionary in _layout.bridges():
		var offset: Vector2 = p - bridge["center"]
		var dir: Vector2 = bridge["dir"]
		var along := offset.dot(dir)
		if absf(offset.cross(dir)) < _layout.road_width * _layout.main_scale * 0.5 + 0.68 and along > -float(bridge["back"]) - 0.4 and along < float(bridge["front"]) + 0.4:
			return
	var rise := _layout.ground_height_at(p)
	if rise < WATER_Y and frame != REEDS:
		return
	if frame == PEBBLES:
		for rock: Transform3D in _instances.get(Vector2i(DETAIL_SET, PEBBLES), []):
			if p.distance_squared_to(Vector2(rock.origin.x, rock.origin.z)) < 1.85 * 1.85:
				return
		size *= 0.74
	_add_instance(DETAIL_SET, frame, Vector3(p.x, rise - 0.024 * size, p.y), size)
	if size > 0.67 and rise > WATER_Y:
		_shadows.add(_layout, p, rise, 0.76 * size, -0.5)


static func _in_any(p: Vector2, circles: Array[Vector4]) -> bool:
	for c: Vector4 in circles:
		if p.distance_squared_to(Vector2(c.x, c.y)) < c.z * c.z:
			return true
	return false


## 카메라가 닿는 범위(이동 범위 + 여유) 안인가 — 맵 밖 테두리 숲까지 그림자를 깔지는 않는다
func inside_view(p: Vector2) -> bool:
	return absf(p.x) <= _layout.half_size.x + SHADOW_REACH and absf(p.y) <= _layout.half_size.y + SHADOW_REACH


func _build_prop_meshes() -> void:
	var shader := load(PROP_SHADER) as Shader
	for key: Vector2i in _instances:
		var set_def: Dictionary = _sets[key.x]
		var tex: Texture2D = set_def["textures"][key.y]
		var sways: Array = PROP_SETS[key.x][2]
		var quad := QuadMesh.new()
		if key.x == FOREST_SET and key.y in TREES:
			quad.subdivide_width = 1
			quad.subdivide_depth = 2
		quad.size = Vector2(tex.get_width(), tex.get_height()) * float(set_def["pixel"])
		quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("albedo_tex", tex)
		mat.set_shader_parameter("sway", float(sways[key.y]) if key.y < sways.size() else 0.0)
		var g := SpriteVisual.world_grade()
		mat.set_shader_parameter("tint", Vector3(g.r, g.g, g.b))
		mat.set_shader_parameter("saturation", float(GameDB.bal("visual.prop_saturation", 1.0)))
		mat.set_shader_parameter("leaf", _layout.tone("leaf", Color("81ba56")))
		mat.set_shader_parameter("exposure", clampf(float(_layout.lighting.get("power", 1.0)), 0.48, 1.0))
		mat.set_shader_parameter("pull", maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0))))
		mat.set_shader_parameter("can_reveal", key.x == FOREST_SET)
		mat.set_shader_parameter("crown", key.x == FOREST_SET and key.y in TREES)
		mat.set_shader_parameter("frost", _layout.snowbound())
		mat.set_shader_parameter("lily", key.x == DETAIL_SET and key.y == LILY)
		mat.set_shader_parameter("quad_size", maxf(quad.size.x, quad.size.y))
		if key.x == FOREST_SET:
			var under := mat.duplicate() as ShaderMaterial
			under.shader = load(PROP_UNDER_SHADER) as Shader
			under.render_priority = Visuals.HERO_UNDER_PRIORITY
			var veil := mat.duplicate() as ShaderMaterial
			veil.shader = load(PROP_VEIL_SHADER) as Shader
			veil.render_priority = Visuals.HERO_VEIL_PRIORITY
			under.next_pass = veil
			mat.next_pass = under
		quad.material = mat
		var list: Array = _instances[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = list.size()
		for i: int in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


## 소품을 심으면 안 되는 곳을 BLOCK_CELL 격자에 한 번 칠해 둔다: 길(관문 밖까지 연장), 강, 연못, 광장.
func _build_blocked_grid(half: Vector2) -> void:
	_blocked_origin = -half
	_blocked_size = Vector2i(ceili(half.x * 2.0 / BLOCK_CELL), ceili(half.y * 2.0 / BLOCK_CELL))
	_blocked = PackedByteArray()
	_blocked.resize(_blocked_size.x * _blocked_size.y)
	var road_half := _layout.road_width * 0.5 + 0.7
	for path: PackedVector2Array in _layout.road_polylines():
		_paint_line(path, road_half)
	for id: String in _layout.gates:
		var gate := _layout.gate_position(id)
		_paint_line(PackedVector2Array([gate, gate - _layout.gate_inward(id) * 8.0]), road_half)
		_paint_line(PackedVector2Array([gate, gate + Vector2.DOWN * 1.5]), 3.1)
		_gate_clearings.append(Rect2(gate - Vector2(3.55, 0.5), Vector2(7.1, 7.2)))
	_paint_line(_layout.river_path(), _layout.river_width() * 0.5 + 0.4)
	for c: Vector4 in _layout.circles("clearings"):
		var center := Vector2(c.x, c.y)
		_paint_line(PackedVector2Array([center, center]), c.z)
	for at: Vector2 in MapLayout.points(_layout.terrain.get("landmarks", [])):
		_paint_line(PackedVector2Array([at, at]), MapLayout.LANDMARK_CLEAR)
	for area: Vector3 in MapLayout.PASS_TERRAIN.footprints(_layout.terrain):
		var at := Vector2(area.x,area.y)
		_paint_line(PackedVector2Array([at,at+Vector2.DOWN*1.18]),area.z+0.46)
	for ridge: Array in _layout.terrain.get("winter",{}).get("ridges",[]):
		_paint_line(PackedVector2Array([Vector2(ridge[0],ridge[1]),Vector2(ridge[2],ridge[3])]),float(ridge[4])*0.91)
	for c: Vector4 in _layout.circles("ponds"):
		_paint_line(PackedVector2Array([Vector2(c.x, c.y), Vector2(c.x, c.y)]), c.z + 0.5)
	var plaza: Variant = _layout.terrain.get("plaza")
	if plaza is Array:
		_plaza = _circle(plaza)
		var at := Vector2(_plaza.x, _plaza.y)
		_paint_line(PackedVector2Array([at, at]), _plaza.z + 1.0)


func _paint_line(pts: PackedVector2Array, half: float) -> void:
	for i: int in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var lo := (Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(half, half) - _blocked_origin) / BLOCK_CELL
		var hi := (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(half, half) - _blocked_origin) / BLOCK_CELL
		for gz: int in range(maxi(0, floori(lo.y)), mini(_blocked_size.y, ceili(hi.y) + 1)):
			for gx: int in range(maxi(0, floori(lo.x)), mini(_blocked_size.x, ceili(hi.x) + 1)):
				var c := _blocked_origin + (Vector2(gx, gz) + Vector2(0.5, 0.5)) * BLOCK_CELL
				if c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) < half:
					_blocked[gz * _blocked_size.x + gx] = 1


func _is_blocked(p: Vector2) -> bool:
	var g := Vector2i(((p - _blocked_origin) / BLOCK_CELL).floor())
	if g.x < 0 or g.y < 0 or g.x >= _blocked_size.x or g.y >= _blocked_size.y:
		return false
	return _blocked[g.y * _blocked_size.x + g.x] == 1


## 바닥(스플랫)이 덮는 범위의 절반 (terrain.extent, 없으면 이동 범위 + 3)
static func extent_of(layout: MapLayout) -> Vector2:
	return _vec2(layout.terrain.get("extent"), layout.half_size + Vector2(3, 3))


static func _vec2(v: Variant, fallback: Vector2) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return fallback


static func _vec3(v: Variant, fallback: Vector3) -> Vector3:
	if v is Array and (v as Array).size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return fallback


static func _circle(v: Variant) -> Vector3:
	if v is Array and (v as Array).size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return Vector3.ZERO
