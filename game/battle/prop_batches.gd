## 맵에 심은 소품을 종류마다 MultiMesh 하나로 그린다 (수천 개도 그리기 호출 수십 번). 자리는 MapView 가 정한다.
## 한 장에 모은 세트(<이름>_sheet.png, 전쟁터)는 세트 전체가 MultiMesh 하나다: 칸 번호 · 흔들림 · 둘레 불빛을 소품마다 INSTANCE_CUSTOM 으로 준다.
extends RefCounted

const SHADER := "res://game/battle/prop_billboard.gdshader"
## 숲 소품의 용사 투시: 아래 그리기 → 덮개 (본 그리기의 next_pass 사슬, prop_billboard.gdshaderinc 맨 위)
const UNDER := "res://game/battle/prop_billboard_under.gdshader"
const VEIL := "res://game/battle/prop_billboard_veil.gdshader"

## 바람에 펄럭이는 천이 한 세트에 이만큼까지 · 천이 묶인 쪽 (셰이더의 cloth_tie)
const CLOTHS := 4
const TIES: Array[String] = ["", "left", "right", "top"]

## 불 하나(크기 1)가 소품을 비추는 거리 · 칸마다 불을 찾는 격자
const LIGHT_REACH := 4.6
const LIGHT_CELL := 6.0

## 세트마다 { textures: Array[Texture2D], pixel: float, sways: Array, count, size: 판 크기, grid: 한 장에 모은 칸 수 }
var sets: Array[Dictionary] = []
## 불이 있는 전장이면 소품마다의 빛을 여기서 읽는다: 격자 칸 → [Vector3(x, z, 크기)]
var _lights := {}


## entries 의 첫 세트와 셋째 세트(3장의 자리마다의 소품) = 큰 소품: 용사가 뒤에 서면 비치고, 타워를 지으면 치워진다
func read(entries: Array) -> void:
	for entry: Array in entries:
		sets.append(_load(str(entry[0]), float(entry[1]), entry[2]))
		sets[-1]["cloths"] = entry[3] if entry.size() > 3 else {}
		sets[-1]["tall"] = entry == entries[0] or sets.size() > 2


func has(index: int) -> bool:
	return index < sets.size() and frames(index) > 0


func frames(index: int) -> int:
	return int(sets[index]["count"])


func _load(id: String, tallest: float, sways: Array) -> Dictionary:
	var dir := MapView.SPRITE_DIR + id + "/"
	var meta: Variant = JsonIO.read(dir + id + ".json")["data"]
	var textures: Array[Texture2D] = []
	if not (meta is Dictionary):
		GameLog.warn_once("props:" + id, "Map", "소품 스프라이트 '%s' 없음 → 빼고 표시" % id)
		return { "textures": textures, "pixel": 0.01, "sways": sways, "count": 0 }
	var pixel := tallest / maxf(1.0, float(meta.get("frame_h", 256)))
	if meta.has("sheet"):
		var sheet := load(dir + str(meta["sheet"])) as Texture2D
		if sheet == null:
			GameLog.error("Map", "소품 '%s' 한 장 그림 로드 실패" % id)
			return { "textures": textures, "pixel": pixel, "sways": sways, "count": 0 }
		textures.append(sheet)
		return { "textures": textures, "pixel": pixel, "sways": sways, "count": int(meta["frame_count"]),
				"size": Vector2(float(meta["frame_w"]), float(meta["frame_h"])) * pixel, "grid": Vector2(float(meta["cols"]), float(meta["rows"])) }
	for i: int in int(meta.get("frame_count", 0)):
		var tex := load(dir + "frame_%02d.png" % i) as Texture2D
		if tex == null:
			GameLog.error("Map", "소품 '%s' 프레임 %d 로드 실패" % [id, i])
			textures.clear()
			break
		textures.append(tex)
	return { "textures": textures, "pixel": pixel, "sways": sways, "count": textures.size() }


## 소품을 비출 불 [{ at: Vector2, size }]
func light(fires: Array[Dictionary]) -> void:
	_lights.clear()
	for fire: Dictionary in fires:
		var at: Vector2 = fire["at"]
		var size := float(fire["size"])
		var home := Vector2i((at / LIGHT_CELL).floor())
		for dx: int in [-1, 0, 1]:
			for dz: int in [-1, 0, 1]:
				_lights.get_or_add(home + Vector2i(dx, dz), []).append(Vector3(at.x, at.y, size))


## 이 자리에 닿는 불빛: xy = 불이 있는 쪽 × 세기 (y + = 카메라 쪽), z = 세기
func lit(at: Vector2) -> Vector3:
	var sum := Vector3.ZERO
	for fire: Vector3 in _lights.get(Vector2i((at / LIGHT_CELL).floor()), []):
		var gap := Vector2(fire.x, fire.y) - at
		var near := 1.0 - gap.length() / (LIGHT_REACH * fire.z)
		if near > 0.0:
			var way := gap.normalized() * near
			sum += Vector3(way.x, way.y, near)
	return sum


## placed = Vector2i(세트, 프레임) → [Transform3D]
## living = 푸른 잎이 살아 있는 세트의 번호들
func build(root: Node3D, layout: MapLayout, placed: Dictionary, living: Array) -> void:
	for index: int in sets.size():
		if sets[index].has("grid"):
			_build_sheet(root, layout, placed, index, index in living)
	for key: Vector2i in placed:
		if sets[key.x].has("grid"):
			continue
		var quad := _card(key, layout, key.x in living)
		var list: Array = placed[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = list.size()
		for i: int in list.size():
			mm.set_instance_transform(i, list[i])
		if key.x == MapView.FOREST_SET:
			mm.set_meta(TowerClearing.WOODS, list)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)


## 한 장에 모은 세트: 종류가 몇이든 묶음 하나
func _build_sheet(root: Node3D, layout: MapLayout, placed: Dictionary, index: int, alive: bool) -> void:
	var spots: Array[Transform3D] = []
	var kinds := PackedInt32Array()
	for key: Vector2i in placed:
		if key.x == index:
			for spot: Transform3D in placed[key]:
				spots.append(spot)
				kinds.append(key.y)
	if spots.is_empty():
		return
	var sways: Array = sets[index]["sways"]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _card(Vector2i(index, 0), layout, alive)
	mm.instance_count = spots.size()
	for i: int in spots.size():
		var frame := kinds[i]
		var glow := lit(Vector2(spots[i].origin.x, spots[i].origin.z))
		mm.set_instance_transform(i, spots[i])
		mm.set_instance_custom_data(i, Color(frame, float(sways[frame]) if frame < sways.size() else 0.0, glow.x, glow.y))
	if bool(sets[index]["tall"]):
		mm.set_meta(TowerClearing.WOODS, spots)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


## 군기의 천 (terrain 세트의 props 넷째 값): 칸 번호 → [왼쪽, 위, 오른쪽, 아래, 묶인 쪽]
func _hang(mat: ShaderMaterial, cloths: Dictionary) -> void:
	var boxes := PackedVector4Array()
	var ties := PackedVector2Array()
	for frame: String in cloths:
		var c: Array = cloths[frame]
		boxes.append(Vector4(float(c[0]), float(c[1]), float(c[2]), float(c[3])))
		ties.append(Vector2(float(frame), TIES.find(str(c[4]))))
	boxes.resize(CLOTHS)
	ties.resize(CLOTHS)
	mat.set_shader_parameter("cloth_box", boxes)
	mat.set_shader_parameter("cloth_tie", ties)
	mat.set_shader_parameter("cloths", mini(cloths.size(), CLOTHS))


func _card(key: Vector2i, layout: MapLayout, alive: bool) -> QuadMesh:
	var set_def := sets[key.x]
	var packed := set_def.has("grid")
	var tex: Texture2D = set_def["textures"][0 if packed else key.y]
	var sways: Array = set_def["sways"]
	var wood := bool(set_def["tall"])
	var quad := QuadMesh.new()
	if wood and key.y in MapView.TREES:
		quad.subdivide_width = 1
		quad.subdivide_depth = 2
	quad.size = set_def["size"] if packed else Vector2(tex.get_width(), tex.get_height()) * float(set_def["pixel"])
	quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER) as Shader
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("sway", float(sways[key.y]) if not packed and key.y < sways.size() else 0.0)
	if packed:
		mat.set_shader_parameter("grid", set_def["grid"])
		_hang(mat, set_def["cloths"])
	var g := SpriteVisual.world_grade()
	var dusk := layout.tone("prop_tint", Color.WHITE)
	mat.set_shader_parameter("tint", Vector3(g.r * dusk.r, g.g * dusk.g, g.b * dusk.b))
	mat.set_shader_parameter("saturation", float(GameDB.bal("visual.prop_saturation", 1.0)))
	mat.set_shader_parameter("leaf", layout.tone("leaf", Color("81ba56")))
	mat.set_shader_parameter("exposure", clampf(float(layout.lighting.get("power", 1.0)), 0.48, 1.0))
	mat.set_shader_parameter("pull", maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0))))
	mat.set_shader_parameter("can_reveal", wood)
	mat.set_shader_parameter("crown", wood and not packed and key.y in MapView.TREES)
	mat.set_shader_parameter("frost", layout.snowbound())
	mat.set_shader_parameter("leaf_two", layout.tone("leaf2", layout.tone("leaf", Color("81ba56"))))
	mat.set_shader_parameter("living", 1.0 if alive else 0.0)
	mat.set_shader_parameter("moonlit", layout.terrain.has("war"))
	mat.set_shader_parameter("daylight", layout.tone("sun", Color.WHITE))
	mat.set_shader_parameter("lily", alive and not wood and key.y == MapView.LILY)
	mat.set_shader_parameter("quad_size", maxf(quad.size.x, quad.size.y))
	if wood:
		var under := mat.duplicate() as ShaderMaterial
		under.shader = load(UNDER) as Shader
		under.render_priority = Visuals.HERO_UNDER_PRIORITY
		var veil := mat.duplicate() as ShaderMaterial
		veil.shader = load(VEIL) as Shader
		veil.render_priority = Visuals.HERO_VEIL_PRIORITY
		under.next_pass = veil
		mat.next_pass = under
	quad.material = mat
	return quad
