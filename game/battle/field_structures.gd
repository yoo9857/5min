## 전장의 나무다리와 관문. 길 진행 방향이 로컬 +Z, 오른쪽이 +X, Y는 맵에서 잰 높이다.
## 각 구조물은 하나의 메시로 묶어 화면 밖에서 통째로 제외한다. 표면은 본체와 지면 그림자 두 장이다.
extends RefCounted

const SURFACE := preload("res://game/battle/field_structures.gdshader")
const OAK := Color("aa5a2d")
const DARK := Color("5f3024")
const ROPE := Color("e8b96b")
const GOLD := Color("ffc350")
const IRON := Color("423744")
const STONE := Color("918b89")
const PALE := Color("ccc0a7")
const FLAG := Color("c62e35")
const FIRE := Color("ff7110")

## 다리 어귀에 내려앉는 흙빛 (길과 같은 빛) · 진입 널의 수
const SOIL := Vector3(0.40, 0.27, 0.15)
const WAR_SOIL := Vector3(0.115, 0.062, 0.050)
const APPROACH := 4
## 돌받침이 물가에서 길 쪽으로 낮아지는 높이
const STEPS: Array[float] = [0.17, 0.25, 0.14, 0.02]

enum Finish { STONE, WOOD, PLANK, ROPE, METAL, CLOTH, FLAME, ICE, MARKET, BELFRY, CREST, SNOW, JEWEL, LANTERN }

static var _material: ShaderMaterial
static var _shade: StandardMaterial3D
var _layout: MapLayout
var _basis: Transform3D
var _solid := SurfaceTool.new()
var _shadow := SurfaceTool.new()
var _solid_count := 0
## 지금 놓는 조각의 묻힌 몫 (셰이더 UV2.y): + = 흙에 덮여 군데군데 사라진다, - = 흙먼지가 앉는다
var _sunk := 0.0
var _shadow_count := 0


func _init(layout: MapLayout, at: Vector2, forward: Vector2) -> void:
	_layout = layout
	_basis = Transform3D(Basis(Vector3.UP, atan2(forward.x, forward.y)), Vector3(at.x, 0.0, at.y))
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SURFACE
		_shade = StandardMaterial3D.new()
		_shade.albedo_texture = Visuals.shadow_texture()
		_shade.albedo_color = Color(0.06, 0.03, 0.08, 0.62)
		_shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shade.render_priority = 1
	_solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_solid.set_material(_material)
	_shadow.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shadow.set_material(_shade)


func _finish() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.transform = _basis
	var mesh := _solid.commit()
	node.mesh = _shadow.commit(mesh)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _floor(x: float, z: float) -> float:
	var p := _basis * Vector3(x, 0, z)
	return _layout.ground_height_at(Vector2(p.x, p.z))


## 경사가 큰 관문 터에서도 접지하도록 삼각형마다 지면을 따라가는 부드러운 그림자.
func _footprint(center: Vector2, span: Vector2) -> void:
	var cols := ceili(span.x / 0.45)
	var rows := ceili(span.y / 0.45)
	var first := _shadow_count
	_shadow_count += (cols + 1) * (rows + 1)
	_shadow.set_normal(Vector3.UP)
	for j: int in rows + 1:
		for i: int in cols + 1:
			var uv := Vector2(float(i) / cols, float(j) / rows)
			var at := center + (uv - Vector2.ONE * 0.5) * span
			var ground := maxf(MapLayout.WATER_LEVEL, _floor(at.x, at.y) - 0.05)
			_shadow.set_uv(uv)
			_shadow.add_vertex(Vector3(at.x, ground + 0.04, at.y))
	for j: int in rows:
		for i: int in cols:
			var k := first + j * (cols + 1) + i
			for idx: int in [k, k + 1, k + cols + 1, k + 1, k + cols + 2, k + cols + 1]:
				_shadow.add_index(idx)


## 모서리 순서대로 전달받아 평면 법선과 UV를 명시한다. UV2.x는 셰이더의 재료 번호.
func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, kind: int, u0 := 0.0, u1 := 1.0) -> void:
	var first := _solid_count
	_solid_count += 4
	_solid.set_normal((b - a).cross(d - a).normalized())
	_solid.set_color(color.srgb_to_linear())
	_solid.set_uv2(Vector2(kind, _sunk))
	_solid.set_uv(Vector2(u0, 0))
	_solid.add_vertex(a)
	_solid.set_uv(Vector2(u0, 1))
	_solid.add_vertex(b)
	_solid.set_uv(Vector2(u1, 1))
	_solid.add_vertex(c)
	_solid.set_uv(Vector2(u1, 0))
	_solid.add_vertex(d)
	for i: int in [0, 2, 1, 0, 3, 2]:
		_solid.add_index(first + i)


## 돌·판자 위쪽 가장자리를 경사지게 깎는다. 기둥은 모서리 네 곳도 잘라 팔각으로 만든다.
func _rim(at: Vector3, w: float, d: float, cut: float) -> PackedVector3Array:
	if cut <= 0.0:
		return PackedVector3Array([at + Vector3(-w, 0, -d), at + Vector3(-w, 0, d), at + Vector3(w, 0, d), at + Vector3(w, 0, -d)])
	return PackedVector3Array([at + Vector3(cut - w, 0, -d), at + Vector3(-w, 0, cut - d), at + Vector3(-w, 0, d - cut), at + Vector3(cut - w, 0, d),
			at + Vector3(w - cut, 0, d), at + Vector3(w, 0, d - cut), at + Vector3(w, 0, cut - d), at + Vector3(w - cut, 0, -d)])


func _join(low: PackedVector3Array, high: PackedVector3Array, color: Color, kind: int) -> void:
	for i: int in low.size():
		var j := (i + 1) % low.size()
		_face(low[i], low[j], high[j], high[i], color, kind)


func _block(at: Vector3, span: Vector3, color: Color, kind: int = Finish.STONE, clipped := true) -> void:
	var w := span.x * 0.5
	var d := span.z * 0.5
	var bevel := minf(0.072, minf(span.y, minf(w, d)) * 0.24)
	var cut := minf(w, d) * 0.4 if clipped else 0.0
	var top := at + Vector3.UP * span.y
	var shoulder := _rim(top - Vector3.UP * bevel, w, d, cut)
	var cap := _rim(top, w - bevel, d - bevel, cut)
	var side := Finish.WOOD if kind == Finish.PLANK else kind
	_join(_rim(at, w, d, cut), shoulder, color.darkened(0.2), side)
	_join(shoulder, cap, color.lightened(0.18), side)
	for i: int in range(1, cap.size() - 2, 2):
		_face(cap[0], cap[i], cap[i + 1], cap[i + 2], color, kind)


func bridge(back: float, front: float, deck: float) -> MeshInstance3D:
	var length := back + front
	var mid := (front - back) * 0.5
	var width := _layout.road_width * _layout.main_scale + 0.52
	_footprint(Vector2(0.19, mid + 0.22), Vector2(width * 1.65, length * 1.43))
	if _layout.snowbound():
		return _frost_bridge(width, back, length, deck)
	var war := _layout.terrain.has("war")
	_material.set_shader_parameter("worn", 1.0 if war else 0.0)
	_material.set_shader_parameter("soil", WAR_SOIL if war else SOIL)
	var boards := maxi(4, roundi(length / 0.44))
	var step := length / boards
	for i: int in boards:
		var z := -back + step * (i + 0.5)
		var tint := Color("d78c49").lerp(Color("914622"), 0.41 + 0.30 * sin(i * 2.31))
		var at := Vector3(0.038 * cos(i * 3.72), deck - 0.16, z)
		var span := Vector3(width + 0.13 * sin(i * 7.7), 0.16, step - 0.022)
		_sunk = -clampf(1.0 - (minf(z + back, front - z) - 0.1) / 1.5, 0.0, 1.0)
		if war and i in [5, boards - 6]:
			## 싸움에 부러진 널: 한쪽만 남아 물이 비친다
			var side := 1.0 if i == 5 else -1.0
			_block(at + Vector3.RIGHT * side * span.x * 0.31, Vector3(span.x * 0.38, 0.16, span.z), tint, Finish.PLANK, false)
			continue
		_block(at, span, tint, Finish.PLANK, false)
	_sunk = 0.0
	for way: float in [-1.0, 1.0]:
		_approach(way, front if way > 0.0 else -back, width, deck)
	var intervals := maxi(2, ceili(length / 3.8))
	for sign_x: float in [-1.0, 1.0]:
		var x := sign_x * (width * 0.5 - 0.15)
		_block(Vector3(x, deck - 0.36, mid), Vector3(0.26, 0.24, length), DARK, Finish.WOOD, false)
		var gap := (length - 0.48) / intervals
		for n: int in intervals + 1:
			var z := -back + 0.24 + n * gap
			var y := minf(_floor(x, z) - 0.3, deck - 0.46)
			_block(Vector3(x, y, z), Vector3(0.36, deck + 0.86 - y, 0.36), DARK, Finish.WOOD)
			_block(Vector3(x, deck + 0.49, z), Vector3(0.43, 0.21, 0.43), ROPE, Finish.ROPE)
			_block(Vector3(x, deck + 0.05, z), Vector3(0.42, 0.16, 0.42), IRON, Finish.METAL)
			_block(Vector3(x, deck + 0.78, z), Vector3(0.4, 0.085, 0.4), GOLD.darkened(0.22), Finish.METAL)
			_block(Vector3(x, deck + 0.86, z), Vector3(0.29, 0.045, 0.29), OAK, Finish.WOOD)
			if n < intervals:
				_cord(Vector3(x, deck + 0.61, z), gap)
	return _finish()


## 다리와 길의 이음매: 강둑을 물고 있는 돌받침, 상판의 머리목, 흙에 묻혀 가며 길이 되는 진입 널.
## 흙은 다리에서 먼 쪽부터 차오른다 (_sunk 에 2 를 더하면 먼 쪽이 -z 라는 뜻, field_structures.gdshader).
## 진입 널은 땅의 굴곡을 따라 눕는다 (걷는 높이는 땅 그대로라 발이 묻히지 않는다).
func _approach(way: float, end: float, width: float, deck: float) -> void:
	for side: float in [-1.0, 1.0]:
		for k: int in 4:
			var at := Vector2(side * (width * 0.5 + 0.10 + 0.17 * sin(k * 2.4 + end)), end + way * (0.52 * k - 0.62))
			var ground := _floor(at.x, at.y)
			var top: float = maxf(ground, deck - 0.12) + STEPS[k]
			var low := minf(ground, MapLayout.WATER_LEVEL) - 0.35 if k < 2 else ground - 0.3
			_block(Vector3(at.x, low, at.y), Vector3(0.66 - 0.06 * k + 0.09 * sin(k * 5.1 + side), top - low, 0.55), STONE.darkened(0.16 + 0.10 * absf(sin(k * 3.7 + end))), Finish.STONE)
	_block(Vector3(0.0, deck - 0.34, end + way * 0.05), Vector3(width + 0.16, 0.372, 0.21), DARK, Finish.WOOD)
	var z := end + way * 0.17
	for i: int in APPROACH:
		var share := (i + 1.0) / APPROACH
		var long := 0.35 + 0.05 * sin(i * 4.3 + end)
		var half := width * (0.50 - 0.035 * share) + 0.07 * sin(i * 5.9 + end)
		_sunk = 0.06 + 0.42 * share * share + (0.0 if way > 0.0 else 2.0)
		_laid_board(Vector2(0.11 * sin(i * 3.1 + end), z + way * long * 0.5), Vector2(half, long * 0.5), deck, 1.0 - share, 0.055 * sin(i * 7.7 + end), Color("b87440").lerp(Color("7d4226"), 0.5 + 0.4 * sin(i * 2.9)))
		z += way * (long + 0.02 + 0.03 * share)
	_sunk = 0.0


## 땅에 눕힌 널 한 장. hold = 아직 상판 높이에 매인 몫 (1 → 0), twist = 비뚤게 놓인 정도
func _laid_board(at: Vector2, half: Vector2, deck: float, hold: float, twist: float, tint: Color) -> void:
	const PARTS := 6
	var rims: Array[PackedVector3Array] = []
	for i: int in PARTS + 1:
		var x := lerpf(-half.x, half.x, float(i) / PARTS)
		var row := PackedVector3Array()
		for edge: float in [-1.0, 1.0]:
			var spot := Vector2(at.x + x, at.y + edge * half.y + x * twist)
			var ground := _floor(spot.x, spot.y) + 0.045
			row.append(Vector3(spot.x, maxf(ground, lerpf(ground, deck, hold * hold)), spot.y))
		rims.append(row)
	for i: int in PARTS:
		_face(rims[i][0], rims[i][1], rims[i + 1][1], rims[i + 1][0], tint, Finish.PLANK, float(i) / PARTS, float(i + 1) / PARTS)
		var drop := Vector3.DOWN * 0.13
		_face(rims[i][1], rims[i][1] + drop, rims[i + 1][1] + drop, rims[i + 1][1], tint.darkened(0.45), Finish.WOOD)


## 상판의 양 끝과 윗면을 보행 격자에 맞추고, 한 장의 UV 안에 교량별 포장과 문양을 넣는다.
func _frost_bridge(width: float, back: float, length: float, deck: float) -> MeshInstance3D:
	var style := Finish.ICE
	var rail := Color("305373")
	var floor_color := Color("51a9c1")
	match _layout.map_id:
		"pass_7":
			style = Finish.MARKET
			rail = Color("6e3540")
			floor_color = Color("bf7850")
		"pass_8":
			style = Finish.BELFRY
			rail = Color("514965")
			floor_color = Color("9a99ac")
		"pass_10":
			style = Finish.CREST
			rail = Color("222e54")
			floor_color = Color("395084")
	var front := length - back
	var mid := 0.5 * length - back
	var w := 0.5 * width
	_join(_rim(Vector3(0, deck-0.63, mid), w, length*0.5, 0.0),
			_rim(Vector3(0, deck, mid), w, length*0.5, 0.0), rail, Finish.STONE)
	_face(Vector3(-w, deck, -back), Vector3(-w, deck, front),
			Vector3(w, deck, front), Vector3(w, deck, -back), floor_color, style)
	var bays := 3 if style == Finish.MARKET else 2
	var span := (length - 0.6) / bays
	for way: float in [-1.0, 1.0]:
		_frost_step(way, front if way > 0.0 else -back, width, deck, rail)
	for side: float in [-1.0, 1.0]:
		var x := side * (w - 0.16)
		_block(Vector3(x, deck-0.46, mid), Vector3(0.42, 0.65, length), rail, Finish.STONE, false)
		_block(Vector3(x, deck+0.15, mid), Vector3(0.46, 0.07, length), Color("bf8744"), Finish.METAL, false)
		for i: int in bays + 1:
			var z := -back + 0.30 + i * span
			_pass_pier(Vector3(x, deck, z), style, rail, i == 0 or i == bays)
			if i == bays:
				continue
			if style == Finish.MARKET:
				_cord(Vector3(x, deck + 0.52, z), span)
			for j: int in 3:
				var seat := Vector3(x, deck+0.22, z + (j+0.5) * span/3.0)
				var block_size := span/3.0 - 0.025
				var h := (0.22 if style == Finish.BELFRY else 0.11) + 0.029 * cos(z*1.36 + j + x)
				_block(seat, Vector3(0.39, h, block_size), rail.lightened(0.10), Finish.STONE, false)
				_block(seat+Vector3.UP*h, Vector3(0.42, 0.083, block_size+0.014), Color("c0dfef"), Finish.SNOW)
	return _finish()


## 얼음 다리의 어귀: 상판 끝에 눈이 소복이 앉은 문턱, 그 앞에 길로 내려서는 디딤돌 두 줄. 디딤돌은 걷는 높이(땅)에서 겨우 드러난다
func _frost_step(way: float, end: float, width: float, deck: float, rail: Color) -> void:
	const STONES := 4
	_block(Vector3(0.0, deck - 0.30, end + way * 0.09), Vector3(width * 0.97, 0.305, 0.24), rail.lightened(0.16), Finish.STONE, false)
	for i: int in STONES + 1:
		var share := (i + 0.5) / (STONES + 1.0) - 0.5
		_block(Vector3(share * width * 0.94, deck - 0.05, end + way * (0.10 + 0.03 * sin(i * 3.1))), Vector3(width * 0.20, 0.066 + 0.016 * sin(i * 5.3 + end), 0.25), Color("dcecf6"), Finish.SNOW)
	for row: int in 2:
		for i: int in STONES:
			var wide := width / STONES
			var at := Vector2((i + 0.5) * wide - width * 0.5 + 0.10 * sin(i * 4.7 + row * 2.0 + end), end + way * (0.49 + 0.50 * row + 0.05 * sin(i * 2.9 + row)))
			var ground := _floor(at.x, at.y)
			var tone := rail.lerp(Color("9cc4da"), 0.52 + 0.16 * sin(i * 3.3 + row * 5.0))
			_block(Vector3(at.x, ground - 0.24, at.y), Vector3(wide * (0.88 - 0.10 * row), 0.295 - 0.018 * row, 0.43 - 0.05 * row), tone, Finish.STONE)
			if (i + row) % 2 == 0:
				_block(Vector3(at.x + 0.08, ground + 0.035, at.y - way * 0.09), Vector3(wide * 0.52, 0.045, 0.22), Color("e6f2fa"), Finish.SNOW)


## 여덟 면의 돌받침과 금동 받침대. 발광부는 같은 메시로 묶고 불빛은 상판에서만 계산한다.
func _pass_pier(at: Vector3, style: int, rail: Color, end: bool) -> void:
	var base := minf(_floor(at.x, at.z) - 0.19, at.y - 0.56)
	var foot := Vector3(at.x, base, at.z)
	var radius := 0.32 if end else 0.27
	var high := 0.70 if end else 0.54
	var lip := at + Vector3.UP * high
	var bronze := Color("d99a41")
	_join(_rim(foot, radius+0.062, radius+0.062, 0.17),
			_rim(lip, radius*0.82, radius*0.82, 0.11), rail, Finish.STONE)
	_block(at+Vector3.UP*0.25, Vector3(0.61, 0.11, 0.61), bronze, Finish.METAL)
	_block(lip-Vector3.UP*0.09, Vector3(radius*2.15, 0.11, radius*2.15), bronze, Finish.METAL)
	var seat := lip + Vector3.UP * 0.02
	if style == Finish.MARKET:
		var centre := seat + Vector3.UP * 0.22
		var belly := _rim(centre, 0.25, 0.25, 0.14)
		_join(_rim(seat, 0.16, 0.16, 0.09), belly, Color("ff8c24"), Finish.LANTERN)
		_join(belly, _rim(centre+Vector3.UP*0.19, 0.18, 0.18, 0.10), Color("ffae38"), Finish.LANTERN)
		_block(seat+Vector3.UP*0.41, Vector3(0.62, 0.073, 0.62), rail, Finish.METAL)
		_block(seat+Vector3.UP*0.483, Vector3(0.57, 0.092, 0.57), Color("dae8ff"), Finish.SNOW)
	elif style == Finish.BELFRY:
		_join(_rim(seat, 0.22, 0.22, 0.13), _rim(seat+Vector3.UP*0.28, 0.075, 0.075, 0.04), bronze, Finish.METAL)
		_block(seat+Vector3.UP*0.28, Vector3(0.23, 0.12, 0.23), Color("ffe0a4"), Finish.LANTERN)
	else:
		var jewel := Color("43c8ef") if style == Finish.ICE else Color("6271e8")
		var band := _rim(seat+Vector3.UP*0.14, 0.21, 0.21, 0.12)
		var point := seat + Vector3.UP * (0.56 if end else 0.40)
		_join(_rim(seat, 0.13, 0.13, 0.07), band, jewel.darkened(0.32), Finish.JEWEL)
		_join(band, _rim(point, 0.01, 0.01, 0.006), jewel, Finish.JEWEL)


## 난간 밧줄은 기둥에 감긴 지점에서 다음 기둥까지 포물선으로 늘어진다.
func _cord(start: Vector3, gap: float) -> void:
	var last := PackedVector3Array()
	for i: int in 7:
		var t := i / 6.0
		var p := start + Vector3(0, -t * (1.0 - t) * 0.87, gap * t)
		var ring := PackedVector3Array([p + Vector3.UP * 0.091, p + Vector3.RIGHT * 0.086, p + Vector3.DOWN * 0.091, p + Vector3.LEFT * 0.086])
		if i > 0:
			_join(ring, last, ROPE, Finish.ROPE)
		last = ring


func gate() -> MeshInstance3D:
	var half := _layout.road_width * _layout.main_scale * 0.5 + 0.65
	var beam := maxf(_floor(0, 0), maxf(_floor(-half, 0), _floor(half, 0))) + 2.5
	for x: float in [-half, half]:
		var ground := _floor(x, 0)
		_footprint(Vector2(x + 0.13, 0.18), Vector2(2.8, 2.45))
		_block(Vector3(x, ground - 1.25, 0), Vector3(1.24, 1.54, 1.23), STONE.darkened(0.24))
		_block(Vector3(x, ground + 0.27, 0), Vector3(1.13, 0.22, 1.13), PALE)
		var height := beam - ground - 0.49
		var rows := maxi(4, roundi(height / 0.51))
		for i: int in rows:
			var tint := STONE.lerp(PALE, 0.29 + 0.17 * cos(i * 3.2 + x))
			_block(Vector3(x, ground + 0.49 + height * i / rows, 0), Vector3(0.93, height / rows, 0.98), tint)
		_block(Vector3(x, beam - 0.09, 0), Vector3(1.08, 0.2, 1.1), IRON, Finish.METAL)
		_block(Vector3(x, beam + 0.08, 0), Vector3(1.11, 0.12, 1.12), GOLD, Finish.METAL)
		_block(Vector3(x, beam + 0.19, 0), Vector3(1.2, 0.32, 1.2), PALE)
		_brazier(Vector3(x, beam + 0.51, 0))
	_block(Vector3(0, beam, 0), Vector3(half * 2.0, 0.42, 0.74), DARK, Finish.WOOD, false)
	_block(Vector3(0, beam + 0.34, 0), Vector3(half * 2.0, 0.14, 0.83), OAK, Finish.WOOD, false)
	for x: float in [-half + 0.82, 0.0, half - 0.82]:
		_block(Vector3(x, beam - 0.035, 0), Vector3(0.19, 0.54, 0.87), GOLD, Finish.METAL, false)
	_banner(beam)
	return _finish()


func _brazier(at: Vector3) -> void:
	_block(at, Vector3(0.6, 0.22, 0.6), IRON, Finish.METAL)
	_block(at + Vector3.UP * 0.17, Vector3(0.78, 0.14, 0.78), GOLD, Finish.METAL)
	var belly := _rim(at + Vector3.UP * 0.53, 0.27, 0.27, 0.15)
	_join(_rim(at + Vector3.UP * 0.3, 0.16, 0.16, 0.09), belly, Color("ffe773"), Finish.FLAME)
	_join(belly, _rim(at + Vector3(0.12, 1.07, 0.08), 0.01, 0.01, 0.006), FIRE, Finish.FLAME)


func _banner(y: float) -> void:
	for i: int in 8:
		var u := i / 8.0
		var v := (i + 1) / 8.0
		var a := Vector3((u - 0.5) * 1.5, y + 0.1, 0)
		var d := Vector3((v - 0.5) * 1.5, y + 0.1, 0)
		var b := a + Vector3(0, absf(a.x) * 0.52 - 1.34, 0.22)
		var c := d + Vector3(0, absf(d.x) * 0.52 - 1.34, 0.22)
		_face(a, b, c, d, FLAG, Finish.CLOTH, u, v)
		_face(d, c, b, a, FLAG, Finish.CLOTH, v, u)
