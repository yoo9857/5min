## 전투 바닥 메시: 높이 격자를 GROUND_CHUNK 크기 조각으로 나눠 만들고, 조각마다 그 안에 없는 셰이더 부분(언덕 바위 · 스탬프)을
## #define 으로 뺀 바닥 셰이더 사본을 입힌다. 폰에서는 쓰지 않는 코드도 레지스터를 차지해 모든 점이 느려지기 때문이다
## (ground.gdshader 머리말, docs/PERFORMANCE.md §4). 뺀 부분은 그 조각에서 원래 그려지지 않는 것이라 모양은 같다.
## 법선은 예전처럼 한 판 전체를 Godot 의 generate_normals 로 구해 조각에 나눠 준다 → 조각 경계에서 빛이 끊기지 않고 예전과 같다.
## 같은 사본을 쓰는 조각은 메시 하나로 모은다 (사본 수만큼, 많아야 4개 노드 — 조각마다 노드를 두면 400개가 넘어 노드 예산을 넘었다).
## MapView 가 맵마다 하나 만들어 add() 로 모으고 finish() 로 노드를 붙인다.
class_name GroundMesh
extends RefCounted

const SHADER_PATH := "res://game/battle/ground.gdshader"
const RowBands := preload("res://core/row_bands.gd")
const Background := preload("res://core/background.gd")
const STONEWORK := preload("res://game/battle/stonework.gd")
const CHUNK := 12.0
## ground.gdshader 가 언덕 바위를 그리는 높이 (world_pos.y > 이 값) — 조각의 가장 높은 꼭짓점이 이 아래면 그 부분을 뺀다
const HILL_FROM_Y := 0.5
## 메시를 높이 함수보다 이만큼 내린다 (물 · 다리 · 소품이 바닥에 묻히지 않게, 전부터 쓰던 값)
const SINK := 0.05
const NO_HILLS := "#define GROUND_NO_HILLS"
const NO_STAMPS := "#define GROUND_NO_STAMPS"
const LITE := "#define GROUND_LITE"

static var _shaders: Dictionary = {}

var _layout: MapLayout
var _samples := {}
var _variants: Dictionary = {}
## 사본 재질마다 { st: 모으는 SurfaceTool, count: 지금까지 넣은 꼭짓점 수, mat }
var _parts: Dictionary = {}
var _chunks: Array[Callable] = []
var _worker := -1
var _oven := -1
## 심을 수 없는 칸의 바탕 (MapView.fence 를 뒤 스레드에서 미리 잰 것, 비면 그 자리에서 잰다)
var fenced := PackedByteArray()
var deferred := false


func assemble() -> void:
	if deferred and not _chunks.is_empty():
		_worker = Background.run(_write_chunks,"Ground vertices")


func _write_chunks() -> void:
	for write: Callable in _chunks:
		write.call()


func assembled() -> bool:
	return _worker<0 or WorkerThreadPool.is_task_completed(_worker)


## 이 판이 쓸 바닥 셰이더의 사본을 다른 스레드에서 하나씩 준비한다 (하나에 10 ~ 40ms: 메시를 붙이는 순간 하면 로딩 화면이 멈춘다). 준비하는 동안 true
func tinting() -> bool:
	if _oven >= 0:
		if not WorkerThreadPool.is_task_completed(_oven):
			return true
		Background.join(_oven)
		_oven = -1
	for part: Dictionary in _parts.values():
		var mat: ShaderMaterial = part.mat
		if mat.shader.resource_path != SHADER_PATH:
			continue
		var made := shader(_defines(mat,part.hills,part.stamps))
		if not made.has_meta(&"baked"):
			made.set_meta(&"baked",true)
			_oven = Background.run(func() -> void: made.get_rid(),"Ground shader")
			return true
	return false


func sample_arena() -> void:
	_layout.bake_height()
	var extent := MapView.extent_of(_layout).min(Vector2(20.,24.))
	sample(Rect2(-extent,extent*2.),MapView.GROUND_CELL)


func _init(layout: MapLayout) -> void:
	_layout = layout


static func skirt(extent: Vector2, width: float) -> Array[Rect2]:
	var big := extent + Vector2(width,width)
	return [Rect2(-big.x,-big.y,big.x*2.0,width), Rect2(-big.x,extent.y,big.x*2.0,width),
			Rect2(-big.x,-extent.y,width,extent.y*2.0), Rect2(extent.x,-extent.y,width,extent.y*2.0)]


func sample_field() -> void:
	_layout.bake_height()
	var extent := MapView.extent_of(_layout)
	for r: Rect2 in skirt(extent,MapView.SKIRT):
		sample(r,MapView.SKIRT_CELL)
	sample(Rect2(-extent,extent*2.0),MapView.GROUND_CELL)


## CPU 계산만 담당한다. 재질, 셰이더 사본, 메시와 노드 생성은 렌더링을 담당하는 쪽에 남겨 둔다.
func sample(rect: Rect2, cell: float) -> void:
	var nx := maxi(1, int(ceil(rect.size.x / cell)))
	var nz := maxi(1, int(ceil(rect.size.y / cell)))
	var heights := RowBands.floats(nz + 1, _height_rows.bind(rect, nx, nz))
	var normals := RowBands.vectors(nz + 1, _normal_rows.bind(rect, nx, nz, heights))
	_samples[rect] = {
		"cell":cell, "nx":nx, "nz":nz, "heights":heights, "normals":normals,
		"road":MapLayout.PASS_TERRAIN.road_uv(_layout,rect,nx,nz),
		"junction":MapLayout.PASS_TERRAIN.junction_uv(_layout,rect,nx,nz)
	}


func _height_rows(from: int, to: int, rect: Rect2, nx: int, nz: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize((to - from) * (nx + 1))
	for iz: int in range(from, to):
		for ix: int in nx + 1:
			out[(iz - from) * (nx + 1) + ix] = _layout.ground_height_at(_point(rect, nx, nz, ix, iz)) - SINK
	return out


func add(rect: Rect2, mat: ShaderMaterial, cell: float) -> void:
	if not _samples.has(rect) or not is_equal_approx(_samples[rect].cell,cell):
		sample(rect,cell)
	var data: Dictionary = _samples[rect]
	_samples.erase(rect)
	var nx: int = data.nx
	var nz: int = data.nz
	var heights: PackedFloat32Array = data.heights
	var span := maxi(1, int(round(CHUNK / cell)))
	for cz: int in range(0, nz, span):
		for cx: int in range(0, nx, span):
			_chunk(rect, nx, nz, heights, Rect2i(cx, cz, mini(span, nx - cx), mini(span, nz - cz)), mat, data)


## 모은 바닥을 사본마다 메시 하나로 parent 에 붙인다
func finish(parent: Node3D) -> void:
	while not commit_one(parent):
		pass


func commit_one(parent: Node3D) -> bool:
	if _worker>=0:
		Background.join(_worker)
		_worker = -1
	_chunks.clear()
	if _parts.is_empty():
		return true
	var key: String = _parts.keys()[0]
	var part: Dictionary = _parts[key]
	var mi := MeshInstance3D.new()
	mi.mesh = (part["st"] as SurfaceTool).commit()
	mi.material_override = _variant(part.mat,part.hills,part.stamps)
	parent.add_child(mi)
	_parts.erase(key)
	return _parts.is_empty()


## 격자 꼭짓점마다 법선: 한 판을 칸마다 삼각형 둘(a b c · b d c)로 풀어 generate_normals 에 맡긴다 (인덱스 없이 넣으면 순서가
## 그대로 남아 칸 q 의 a = 6q, b = 6q+1, c = 6q+2, d = 6q+4 번째). 예전에 한 판 메시로 만들던 법선과 같다.
## 줄 묶음마다 위아래로 맞닿은 칸까지 넣어 푼다 → 묶음 경계의 법선도 한 번에 푼 것과 같다
static func _normal_rows(from: int, to: int, rect: Rect2, nx: int, nz: int, heights: PackedFloat32Array) -> PackedVector3Array:
	var first := maxi(0, mini(from, nz - 1) - 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz: int in range(first, mini(nz, to)):
		for ix: int in nx:
			var a := _vertex(rect, nx, nz, heights, ix, iz)
			var b := _vertex(rect, nx, nz, heights, ix + 1, iz)
			var c := _vertex(rect, nx, nz, heights, ix, iz + 1)
			var d := _vertex(rect, nx, nz, heights, ix + 1, iz + 1)
			for v: Vector3 in [a, b, c, b, d, c]:
				st.add_vertex(v)
	st.generate_normals()
	var flat: PackedVector3Array = st.commit_to_arrays()[Mesh.ARRAY_NORMAL]
	var out := PackedVector3Array()
	out.resize((to - from) * (nx + 1))
	for iz: int in range(from, to):
		for ix: int in nx + 1:
			var qx := mini(ix, nx - 1)
			var qz := mini(iz, nz - 1)
			out[(iz - from) * (nx + 1) + ix] = flat[6 * ((qz - first) * nx + qx) + [0, 1, 2, 4][(ix - qx) + 2 * (iz - qz)]]
	return out


static func _vertex(rect: Rect2, nx: int, nz: int, heights: PackedFloat32Array, ix: int, iz: int) -> Vector3:
	var p := _point(rect, nx, nz, ix, iz)
	return Vector3(p.x, heights[iz * (nx + 1) + ix], p.y)


static func _point(rect: Rect2, nx: int, nz: int, ix: int, iz: int) -> Vector2:
	return rect.position + rect.size * Vector2(float(ix) / nx, float(iz) / nz)


func _chunk(rect: Rect2, nx: int, nz: int, heights: PackedFloat32Array, cells: Rect2i, mat: ShaderMaterial, data: Dictionary) -> void:
	var top := -INF
	for iz: int in range(cells.position.y, cells.end.y + 1):
		for ix: int in range(cells.position.x, cells.end.x + 1):
			top = maxf(top, heights[iz * (nx + 1) + ix])
	var from := _point(rect, nx, nz, cells.position.x, cells.position.y)
	var area := Rect2(from, _point(rect, nx, nz, cells.end.x, cells.end.y) - from)
	var terrain := mat.shader.resource_path == SHADER_PATH
	var hills := terrain and top>HILL_FROM_Y
	var stamps := terrain and stamps_reach(mat,area)
	var key := "%d|%s|%s" % [mat.get_instance_id(), hills, stamps]
	if not _parts.has(key):
		var fresh := SurfaceTool.new()
		fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[key] = { "st":fresh, "count":0, "mat":mat, "hills":hills, "stamps":stamps }
	var part: Dictionary = _parts[key]
	if deferred:
		_chunks.append(_write.bind(rect,cells,part,data,_layout.terrain.has("winter")))
	else:
		_write(rect,cells,part,data,_layout.terrain.has("winter"))


static func _write(rect: Rect2, cells: Rect2i, part: Dictionary, data: Dictionary, winter: bool) -> void:
	var nx: int = data.nx
	var nz: int = data.nz
	var heights: PackedFloat32Array = data.heights
	var normals: PackedVector3Array = data.normals
	var road: PackedVector2Array = data.road
	var junction: PackedVector2Array = data.junction
	var st: SurfaceTool = part["st"]
	var base := int(part["count"])
	for iz: int in range(cells.position.y, cells.end.y + 1):
		for ix: int in range(cells.position.x, cells.end.x + 1):
			st.set_normal(normals[iz * (nx + 1) + ix])
			if not road.is_empty():
				st.set_uv(road[iz*(nx+1)+ix])
				st.set_uv2(junction[iz*(nx+1)+ix])
			elif winter:
				st.set_uv(Vector2(12,0))
				st.set_uv2(Vector2(8,8))
			st.add_vertex(_vertex(rect, nx, nz, heights, ix, iz))
	var w := cells.size.x + 1
	for iz: int in cells.size.y:
		for ix: int in cells.size.x:
			var a := base + iz * w + ix
			var c := a + w
			for k: int in [a, a + 1, c, a + 1, c + 1, c]:
				st.add_index(k)
	part["count"] = base + w * (cells.size.y + 1)


## 이 조각에 닿는 스탬프가 있나 (스탬프 자리 = 가운데 ± 반 크기, ground.gdshader 와 같은 규칙)
static func stamps_reach(mat: ShaderMaterial, area: Rect2) -> bool:
	var spots: Variant = mat.get_shader_parameter("stamps")
	var count: Variant = mat.get_shader_parameter("stamp_count")
	if not (spots is PackedVector4Array) or count == null:
		return false
	for i: int in mini(int(count), (spots as PackedVector4Array).size()):
		var s: Vector4 = (spots as PackedVector4Array)[i]
		if Rect2(s.x - s.y, s.z - s.y, s.y * 2.0, s.y * 2.0).intersects(area, true):
			return true
	return false


## 바닥 재질의 사본 (같은 조합은 한 재질을 함께 쓴다 → 그리기 묶음 · 파이프라인이 늘지 않음)
func _variant(mat: ShaderMaterial, hills: bool, stamps: bool) -> ShaderMaterial:
	if mat.shader.resource_path != SHADER_PATH:
		return mat
	var key := "%d|%s|%s" % [mat.get_instance_id(), hills, stamps]
	if not _variants.has(key):
		var lines := _defines(mat,hills,stamps)
		var copy := mat.duplicate() as ShaderMaterial
		copy.shader = shader(lines)
		copy.set_meta(&"defines", lines)
		if _layout.terrain.has("winter"):
			copy.set_shader_parameter("pass_style",MapLayout.PASS_TERRAIN.material_index(_layout.terrain))
		if _layout.court != null:
			STONEWORK.dress(copy,_layout)
		_variants[key] = copy
	return _variants[key]


func _defines(mat: ShaderMaterial, hills: bool, stamps: bool) -> PackedStringArray:
	var lines: PackedStringArray = []
	if mat.get_meta(&"snowbound", false):
		lines.append("#define GROUND_PASS")
	if _layout.court != null:
		lines.append("#define GROUND_COURT")
	if not hills:
		lines.append(NO_HILLS)
	if not stamps:
		lines.append(NO_STAMPS)
	if RenderScale.light:
		lines.append(LITE)
	return lines


## 전투 도중 느린 기기로 드러났을 때 (RenderScale.lightened): 이미 깔린 바닥도 가벼운 사본으로. 재질 값은 그대로 이어진다
func lighten() -> void:
	for copy: ShaderMaterial in _variants.values():
		var lines: PackedStringArray = copy.get_meta(&"defines")
		if not lines.has(LITE):
			lines.append(LITE)
			copy.set_meta(&"defines", lines)
			copy.shader = shader(lines)


## defines 를 shader_type 줄 다음에 넣은 바닥 셰이더. 같은 조합은 한 번만 만들어 전투가 바뀌어도 다시 쓴다
## (파이프라인을 다시 컴파일하지 않음). 측정 도구가 바닥으로 알아보도록 meta source 에 원본 경로를 둔다
static func shader(defines: PackedStringArray) -> Shader:
	var key := "|".join(defines)
	if not _shaders.has(key):
		var code := (load(SHADER_PATH) as Shader).code
		var first := code.find("\n") + 1
		var made := Shader.new()
		made.code = code.substr(0, first) + "".join(Array(defines).map(func(d: String) -> String: return d + "\n")) + code.substr(first)
		made.set_meta(&"source", SHADER_PATH)
		_shaders[key] = made
	return _shaders[key]
