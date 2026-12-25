## 전장의 낮은 안개 (긴 밤은 WarField, 이야기 전장은 FieldScenery 가 단다): 웅덩이 · 강처럼 낮은 곳에 고여 바람을 따라 흐른다.
## 땅의 높이를 따라 편 판들을 메시 하나로 모아 그리기 호출은 한 번이고, 마물과 타워보다 땅에 가까워 그 앞을 가리지 않는다.
extends MeshInstance3D

const FX := preload("res://game/battle/war_mist.gdshader")
## 떨어지는 돌의 그을음과 같은 층: 불빛 웅덩이가 그 위에 더해져 불 곁의 안개는 붉게 물든다
const PRIORITY := -8
const CELLS := 7
const LIFT := 0.30
## 강을 따라 이만큼마다 한 장
const RIVER_STEP := 8.0


## look = 이야기 전장의 안개 { at: [water · gates], tone: 빛깔, thick: 짙기 } (stories.json). 비면 긴 밤의 안개
func build(layout: MapLayout, look := {}) -> void:
	name = "WarMist"
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at: Array = look.get("at", ["water"])
	var seats: Array[Vector3] = beds(layout) if "water" in at else ([] as Array[Vector3])
	if "gates" in at:
		seats.append_array(gates(layout))
	if seats.is_empty():
		return
	for i: int in seats.size():
		_spread(tool, layout, seats[i], i * (CELLS + 1) * (CELLS + 1))
	mesh = tool.commit()
	var mat := ShaderMaterial.new()
	mat.shader = FX
	mat.render_priority = PRIORITY
	mat.set_shader_parameter("noise_lattice", NoiseLattice.texture())
	if look.has("tone"):
		mat.set_shader_parameter("moon", Color.from_string(str(look["tone"]), Color.WHITE))
		mat.set_shader_parameter("thick", float(look.get("thick", 0.44)))
		mat.set_shader_parameter("glow", clampf(float(layout.lighting.get("power", 1.0)), 0.55, 1.15) * 1.5)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 안개가 고이는 자리 [Vector3(x, z, 반지름)]
static func beds(layout: MapLayout) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for c: Vector4 in layout.circles("ponds"):
		found.append(Vector3(c.x, c.y, c.z * 1.55 + 4.2))
	var path := layout.river_path()
	var left := RIVER_STEP * 0.5
	for i: int in range(1, path.size()):
		left -= path[i].distance_to(path[i - 1])
		if left <= 0.0:
			left = RIVER_STEP
			found.append(Vector3(path[i].x, path[i].y, layout.river_width() * 0.5 + 4.6))
	return found


## 관문에서 안쪽으로 이어지는 길목: 숲 가장자리가 안개에 잠긴다
static func gates(layout: MapLayout) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for id: String in layout.common_gate_ids():
		for run: float in [5.0, 14.0, 22.0]:
			var at := layout.gate_position(id) + layout.gate_inward(id) * run
			found.append(Vector3(at.x, at.y, 11.0 - run * 0.12))
	return found


## 다리에는 끼지 않는다: 낮은 안개가 널을 덮으면 다리 끝이 녹은 것처럼 보인다
static func _off_bridges(layout: MapLayout, at: Vector2) -> float:
	var open := 1.0
	for bridge: Dictionary in layout.bridges():
		open = minf(open, smoothstep(3.4, 7.0, at.distance_to(bridge["center"])))
	return open


func _spread(tool: SurfaceTool, layout: MapLayout, seat: Vector3, first: int) -> void:
	for row: int in CELLS + 1:
		for col: int in CELLS + 1:
			var uv := Vector2(col, row) / float(CELLS)
			var at := Vector2(seat.x, seat.y) + (uv * 2.0 - Vector2.ONE) * seat.z
			tool.set_uv(uv)
			tool.set_color(Color(1.0, 1.0, 1.0, _off_bridges(layout, at)))
			tool.add_vertex(Vector3(at.x, layout.ground_height_at(at) + LIFT, at.y))
	for row: int in CELLS:
		for col: int in CELLS:
			var a := first + row * (CELLS + 1) + col
			for corner: int in [a, a + 1, a + CELLS + 1, a + 1, a + CELLS + 2, a + CELLS + 1]:
				tool.add_index(corner)
