## 빛 날개의 빛줄기: 어깨뼈에서 뿜어져 나와 위로 솟았다가 바깥으로 굽이쳐 흘러내리는 길들 (디아블로의 티리엘 날개처럼) + 그 사이에 드리운 오로라 막.
## 각도 · 길이 · 너비 · 휘어짐은 작은 표 그림(table)에 적고, 셰이더(game/entities/wing_light.gdshaderinc)가 읽어 빛으로 그리고 움직인다.
## 단위는 용사 그림 px(키 420), 원점 = 날개뼈, x = 바깥쪽, y = 위. 각도는 도(0 = 바깥쪽, 90 = 위)
class_name WingPlumage
extends RefCounted

## 셰이더의 COLOR.r × 255: 빛줄기 · 어깨 빛 · 불티
const STREAM := 0
const GLOW := 10
const MOTE := 20
const MOTES := 22
## 빛줄기 하나의 눈금 (너비 × 길이)
const GRID := Vector2i(2, 34)
## 묶음마다: 수, 나오는 각도(아래 → 위), 길이, 너비, 휘어짐(도, 음수 = 바깥으로 흘러내림), 제멋대로인 정도(각도 도, 길이 비율), 종류(0 오로라 막 · 0.5 빛줄기 · 1 가는 실)
const ROWS: Array[Dictionary] = [
	{ "count": 5, "turn": [4.0, 54.0], "long": [150.0, 270.0], "wide": [110.0, 150.0], "bend": [-18.0, -56.0], "stray": [3.0, 0.08], "kind": 0.0 },
	{ "count": 6, "turn": [-20.0, 50.0], "long": [78.0, 150.0], "wide": [40.0, 62.0], "bend": [-12.0, -44.0], "stray": [4.0, 0.10], "kind": 0.5 },
	{ "count": 7, "turn": [-16.0, 58.0], "long": [128.0, 292.0], "wide": [48.0, 98.0], "bend": [-16.0, -70.0], "stray": [4.0, 0.12], "kind": 0.5 },
	{ "count": 5, "turn": [-10.0, 60.0], "long": [140.0, 282.0], "wide": [13.0, 17.0], "bend": [-20.0, -72.0], "stray": [7.0, 0.16], "kind": 1.0 },
]
## 표의 칸 수 (빛줄기 수보다 넉넉히) · 흩은 값의 크기 (셰이더의 GRAIN 과 같게)
const SLOTS := 64
const SIZE := 64

static var _table: ImageTexture
static var _mesh: ArrayMesh
static var _grain: ImageTexture
static var _count := 0


## 빛줄기마다 두 칸: (각도, 길이, 너비, 휘어짐) · (종류, 제멋, 아래 0 ~ 위 1, 0)
static func table() -> ImageTexture:
	if _table != null:
		return _table
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var image := Image.create_empty(SLOTS, 2, false, Image.FORMAT_RGBAF)
	_count = 0
	for r: Dictionary in ROWS:
		var order: Array = range(int(r["count"]))
		for i: int in order:
			var k := i / float(int(r["count"]) - 1)
			var turn := lerpf(r["turn"][0], r["turn"][1], k) + rng.randf_range(-1.0, 1.0) * float(r["stray"][0])
			var long := lerpf(r["long"][0], r["long"][1], pow(k, 0.8)) * (1.0 + rng.randf_range(-1.0, 1.0) * float(r["stray"][1]))
			var bend := lerpf(r["bend"][0], r["bend"][1], k) * rng.randf_range(0.8, 1.2)
			image.set_pixel(_count, 0, Color(deg_to_rad(turn), long, lerpf(r["wide"][0], r["wide"][1], k), deg_to_rad(bend)))
			image.set_pixel(_count, 1, Color(float(r["kind"]), rng.randf(), k, 0.0))
			_count += 1
	_table = ImageTexture.create_from_image(image)
	return _table


## 날개 한쪽의 점: 어깨 빛 → 오로라 막 → 빛줄기 → 실 → 불티. 모든 날개가 한 벌을 같이 쓴다
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	table()
	var uv := PackedVector2Array()
	var kind := PackedColorArray()
	var order := PackedInt32Array()
	var add := func(what: int, number: int, cells: Vector2i) -> void:
		var first := uv.size()
		for x: int in cells.x + 1:
			for y: int in cells.y + 1:
				uv.append(Vector2(x, y) / Vector2(cells))
				kind.append(Color8(what, number, 0))
				if x > 0 and y > 0:
					var n := first + x * (cells.y + 1) + y
					order.append_array([n - cells.y - 2, n - 1, n - cells.y - 1, n - cells.y - 1, n - 1, n])
	add.call(GLOW, 0, Vector2i.ONE)
	for i: int in _count:
		add.call(STREAM, i, GRID)
	for i: int in MOTES:
		add.call(MOTE, i, Vector2i.ONE)
	var points := PackedVector3Array()
	points.resize(uv.size())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = kind
	arrays[Mesh.ARRAY_INDEX] = order
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var far := HeroWings.TALL
	_mesh.custom_aabb = AABB(Vector3(-far, -far, -1.0), Vector3(far * 2.0, far * 2.0, 2.0))
	return _mesh


## 빛의 결을 만드는 고르게 흩은 값. 켤 때마다 같도록 씨앗을 고정한다
static func grain() -> ImageTexture:
	if _grain == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_L8)
		for y: int in SIZE:
			for x: int in SIZE:
				image.set_pixel(x, y, Color(rng.randf(), 0.0, 0.0))
		_grain = ImageTexture.create_from_image(image)
	return _grain
