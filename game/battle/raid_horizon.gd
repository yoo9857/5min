## 잿불룡이 넘어오는 화산 분지. 산맥의 능선, 가까운 바위 원화, 피어오르는 재를 한 번씩 그린다.
extends RefCounted

const CLIFF := preload("res://game/battle/raid_horizon.gdshader")
const CRAGS := preload("res://game/battle/raid_crags.gdshader")
const ASH := preload("res://game/battle/raid_ash.gdshader")
const QUAD := [Vector2.ZERO, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE]
const INDICES := [0, 2, 1, 2, 3, 1]

var _layout: MapLayout
var _rock_mat := ShaderMaterial.new()
var _ash := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _mesh := SurfaceTool.new()
var _next_vertex := 0
var _rock_order: Array[Vector2] = []


func build(world: Node3D, seat: Vector3, layout: MapLayout, lamps: PackedVector3Array) -> void:
	_layout = layout
	var peaks := ShaderMaterial.new()
	peaks.shader = CLIFF
	peaks.set_shader_parameter("lattice", NoiseLattice.texture())
	var at := Vector3(seat.x, 0.0, seat.z + 7.0)
	_rng.seed = 35142
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mesh.set_material(peaks)
	_range(0, 73.0, 20.0, 660)
	_range(1, 48.0, 14.0, 460)
	_range(2, 29.0, 9.5, 340)
	_attach(world, at)
	_rock_mat.shader = CRAGS
	_rock_mat.set_shader_parameter("crag", preload("res://art/sprites/props_forest/frame_05.png"))
	_rock_mat.set_shader_parameter("pair", preload("res://art/sprites/props_forest/frame_06.png"))
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mesh.set_material(_rock_mat)
	_rim()
	_shore()
	_rock_order.sort()
	for key: Vector2 in _rock_order:
		_index_quad(int(key.y))
	_rock_order.clear()
	_rng.seed = 211
	_attach(world, at)
	_ash.shader = ASH
	_ash.render_priority = -16
	_ash.set_shader_parameter("lattice", NoiseLattice.texture())
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mesh.set_material(_ash)
	_smoke()
	for lamp: Vector3 in lamps:
		_lamp(lamp - at)
	_cinders()
	_attach(world, at)


func _attach(world: Node3D, at: Vector3) -> void:
	var ridges := MeshInstance3D.new()
	ridges.mesh = _mesh.commit()
	ridges.position = at
	ridges.extra_cull_margin = 8.0
	ridges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(ridges)
	_mesh.clear()
	_next_vertex = 0


func _index_quad(first: int) -> void:
	for corner: int in INDICES:
		_mesh.add_index(first + corner)


func advance(_delta: float, beat: Vector4, dawn: float) -> void:
	var state := Vector3(beat.x, (beat.y * 0.15 + beat.z + beat.w) * (1.0 - dawn), dawn)
	_rock_mat.set_shader_parameter("state", state)
	_ash.set_shader_parameter("state", state)


## 카메라가 선회하면서 겹치는 세 겹의 산맥. 북쪽은 비행 구간이므로 능선에 고개를 낸다.
func _range(layer: int, radius: float, height: float, steps: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 32 + layer * 752
	noise.frequency = 0.078
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.65
	var tier := 1.0 - layer * 0.30
	for i: int in steps + 1:
		var angle := lerpf(-1.65, 2.21, float(i) / steps)
		var x := angle * radius
		var direction := Vector3(sin(angle), 0, -cos(angle))
		var ridge := 1.0 - absf(noise.get_noise_1d(x))
		var lift := noise.get_noise_1d(x * 0.27 + 160.0)
		var profile := 0.56 + ridge * 0.29 + lift * 0.60 + _rng.randf_range(-0.035, 0.035)
		var gap := smoothstep(0.0, 0.28 + layer * 0.08, absf(angle))
		var top := height * profile * lerpf(0.38, 1.0, gap)
		var peak := direction * (radius + lift * 2.0) + Vector3.UP * top
		var foot := direction * (radius * 0.75 + _rng.randf_range(-1.0, 1.0)) + Vector3.DOWN * 5.0
		foot += direction.cross(Vector3.UP) * (0.18 + lift * 0.48) * height
		_mesh.set_uv(Vector2(tier, 0.0))
		_mesh.add_vertex(foot)
		_mesh.set_uv(Vector2(tier, 1.0))
		_mesh.add_vertex(peak)
		if i > 0:
			_index_quad(_next_vertex - 2)
		_next_vertex += 2


func _rim() -> void:
	_rng.seed = 64824
	_crag(Vector3(0, 0, -17.34), 7.95, 6.3)
	_crag(Vector3(-0.9, 0, -18.9), 8.24, 7.8)
	for side: float in [-1.0, 1.0]:
		for i: int in 12:
			var x := 2.4 + i * 1.52
			var h := 7.7 + 2.4 * sin(x * 0.62) + _rng.randf_range(-1.6, 1.8)
			h *= lerpf(0.69, 0.87, smoothstep(3.2, 7.0, x))
			var z := -18.8 + _rng.randf_range(-1.1, 1.1)
			_crag(Vector3(side * x, 0.0, z), h, _rng.randf_range(4.1, 7.2))
		for i: int in 16:
			var z := -15.4 + i * 2.23
			var h := _rng.randf_range(4.5, 8.3) + cos(z * 0.65) * 1.9
			var inset := 2.5 * (1.0 - smoothstep(10.3, 15.3, absf(z))) if z < -6.5 else 0.0
			var base := Vector3(side * (_rng.randf_range(15.3, 16.5) + inset), 0.0, z)
			_crag(base, h * 0.87, _rng.randf_range(5.8, 8.8))
			_crag(base - Vector3(side * 2.88, 0.0, 0.0), h * _rng.randf_range(0.31, 0.69), 4.4)
			_crag(base - Vector3(side * 4.25, 0.0, 0.0), h * _rng.randf_range(0.19, 0.44), 3.14, true)
		for i: int in 10:
			var p := Vector3(side * _rng.randf_range(12.5, 15.0), 0.0, _rng.randf_range(-15.8, -12.4))
			_crag(p, _rng.randf_range(2.73, 6.47), _rng.randf_range(2.7, 5.8), i % 3 == 1)
		_crag(Vector3(side * 5.0, 0.0, -16.2), 8.46 + side * 0.45, 5.81)
		_crag(Vector3(side * 4.65, 0.0, -14.4), 5.81, 4.14)
		_crag(Vector3(side * 2.92, 0.0, -15.71), 7.86, 5.14, side < 0.0)
		_crag(Vector3(side * 7.8, 0.0, -16.4), 5.68, 5.84, true)
		_crag(Vector3(side * 12.58, 0.0, -10.54), 4.2, 4.26)
		_crag(Vector3(side * 4.49, 0.0, -12.51), 4.32, 2.46)
		_crag(Vector3(side * 4.59, 0.0, -10.73), 1.79, 2.77, true)
		_crag(Vector3(side * 2.08, 0.0, -14.04), 4.55, 2.05)
		_crag(Vector3(side * 2.04, -0.37, -12.74), 1.91, 1.92, true)
		for i: int in 10:
			var p := Vector3(side * (i * 1.74 + 0.56), 0.0, _rng.randf_range(15.9, 18.4))
			_crag(p, _rng.randf_range(3.0, 7.0), _rng.randf_range(3.8, 6.34), i % 3 == 1)
	for i: int in 45:
		var a := -1.66 + i * 0.12
		var p := Vector3(sin(a), 0.0, -cos(a)) * 22.12
		_crag(p, _rng.randf_range(2.62, 6.47), _rng.randf_range(6.45, 9.08), i % 3 < 2)
	for side: float in [-1.0, 1.0]:
		_crag(Vector3(side * 3.03, 0.0, -15.81), 5.93 + side * 0.27, 3.76, true)
		_crag(Vector3(side * 4.26, -0.27, -11.01), 1.48, 1.62, true)
		_crag(Vector3(side * 1.93, 0.0, -15.6), 7.79, 2.15)
		_crag(Vector3(side * 12.27, 0.73, -11.21), 2.15, 2.31, true)
		_crag(Vector3(side * 13.14, 0.72, -12.0), 4.32, 3.51, true)
	for side: float in [-1, 1]:
		_crag(Vector3(side * 10.25, 0.0, -15.67), 7.25 + side * 0.72, 6.38)
		_crag(Vector3(side * 8.7, 0.12, -15.07), 5.53, 5.97, true)
		_crag(Vector3(side * 1.65, -0.44, -12.72), 5.3 - side * 0.84, 5.48)
		_crag(Vector3(side * 2.92, -0.38, -10.98), 2.45 + side * 0.52, 5.43, true)


## 용암 호수의 둑. 가장 높은 바위는 전장 바깥쪽에 둔다. 호수 중심과 반지름은 이동 맵과 공유한다.
func _shore() -> void:
	_rng.seed = 8075
	for pool: Vector4 in _layout.circles("ponds"):
		var center := Vector2(pool.x, pool.y)
		var count := ceili(pool.z * 8.0)
		for i: int in count:
			var n := Vector2.from_angle(TAU * (i + _rng.randf_range(-0.22, 0.22)) / count)
			var p := center + n * (pool.z + _rng.randf_range(-0.27, 0.22))
			var outer := smoothstep(6.6, 10.1, absf(p.x))
			var size := (0.82 + 0.61 * outer) * _rng.randf_range(0.49, 1.18)
			var base := maxf(MapLayout.WATER_LEVEL, _layout.ground_height_at(p)) + 0.035
			_crag(Vector3(p.x, base, p.y), size * _rng.randf_range(0.7, 1.2), size * 1.62, i % 3 != 0)
			if i % 4 == 1:
				var inside := center + n * (pool.z - 0.57)
				_crag(Vector3(inside.x, MapLayout.WATER_LEVEL - 0.09, inside.y), 0.4, 0.87, true)
	for s: float in [-1, 1]:
		for i: int in 9:
			var x := s * (10.05 + _rng.randf_range(0.0, 1.41))
			_crag(Vector3(x, -0.38, -5.37 + 0.25*i), _rng.randf_range(0.47, 1.34), _rng.randf_range(0.96, 2.01), i % 3 == 1)
		_crag(Vector3(3.64 * s, -0.31, -9.62), 0.66, 2.29, true)
		_crag(Vector3(5.52 * s, -0.31, -8.36), 0.87, 1.7)
		_crag(Vector3(3.99 * s, -0.34, -9.56), 1.18, 1.87)
		_crag(Vector3(0.99 * s, -0.32, -10.0), 0.56, 2.12, true)
		var shore_rock := Vector2(5.18 * s, -7.59)
		_crag(Vector3(shore_rock.x, maxf(MapLayout.WATER_LEVEL, _layout.ground_height_at(shore_rock)) - 0.06, shore_rock.y), 0.39, 1.30, true)
	for mark: Vector2 in MapLayout.points(_layout.terrain.landmarks).slice(0, 2):
		var side := signf(mark.x)
		_crag(Vector3(side * 5.04, -0.27, -8.42), 1.59, 2.56, true)
		_crag(Vector3(side * 5.68, -0.31, -8.07), 1.24, 1.4)


## 두 가지 바위 그림을 서로 다른 폭과 높이로 겹친다. 밑동은 살짝 흙에 묻는다.
func _crag(at: Vector3, height: float, width: float, pair := false) -> void:
	if at.z > -7.0 and at.z < -3.8 and absf(at.x) > 8.0:
		at.x = signf(at.x)*maxf(absf(at.x),9.06+width*0.44)
	_rock_order.append(Vector2(-at.z, _next_vertex))
	_next_vertex += 4
	var tilt := _rng.randf_range(-0.24, 0.24)
	var flip := -1.0 if _rng.randf() < 0.5 else 1.0
	_mesh.set_color(Color(_rng.randf_range(0.34, 1.0), float(pair), 1.0 - smoothstep(1.65, 2.57, height)))
	for q: Vector2 in QUAD:
		_mesh.set_uv(q)
		_mesh.set_uv2(Vector2((q.x - 0.5) * width * flip + tilt * width * (1.0 - q.y), height * (1.0 - q.y * 1.085)))
		_mesh.add_vertex(at)


func _smoke() -> void:
	for i: int in 15:
		var angle := -1.42 + i * 0.31
		var at := Vector3(sin(angle), 0.0, -cos(angle)) * _rng.randf_range(20.2, 24.1)
		_plume(at, _rng.randf_range(9.0, 18.0), _rng.randf_range(12.0, 19.0), false)
	for side: float in [-1.0, 1.0]:
		_plume(Vector3(side * 6.15, 0.25, -11.78), 3.56, 6.15, true)
		_plume(Vector3(side * 10.12, 0.24, -8.83), 5.42, 7.14, true)
		_plume(Vector3(side * 12.45, 0.12, 3.31), 5.34, 7.38, true)


func _lamp(at: Vector3) -> void:
	_mesh.set_color(Color(0.5,0.5,0.29))
	for q: Vector2 in QUAD:
		_mesh.set_uv(q)
		_mesh.set_uv2((q-Vector2.ONE*0.5)*1.54)
		_mesh.add_vertex(at)
	_index_quad(_next_vertex)
	_next_vertex += 4


func _cinders() -> void:
	_rng.seed = 6471
	for pool: Vector4 in _layout.circles("ponds"):
		var count := ceili(pool.z * 6.0)
		for i: int in count:
			var offset := Vector2.from_angle(i * 2.39996) * pool.z * _rng.randf_range(0.08, 0.78)
			var at := Vector3(pool.x + offset.x, MapLayout.WATER_LEVEL, pool.y + offset.y)
			_mesh.set_color(Color(_rng.randf(), _rng.randf(), 1.0))
			for q: Vector2 in QUAD:
				_mesh.set_uv(q)
				_mesh.set_uv2(q - Vector2.ONE*0.5)
				_mesh.add_vertex(at)
			_index_quad(_next_vertex)
			_next_vertex += 4


func _plume(at: Vector3, width: float, height: float, close: bool) -> void:
	_mesh.set_color(Color(_rng.randf(), float(close), 0.0))
	for q: Vector2 in QUAD:
		_mesh.set_uv(q)
		_mesh.set_uv2(Vector2((q.x - 0.5) * width, (1.0 - q.y) * height))
		_mesh.add_vertex(at)
	_index_quad(_next_vertex)
	_next_vertex += 4
