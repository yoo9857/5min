## 하늘에서 떨어지는 투석기의 돌 (WarField 가 단다, docs/DESIGN_ENDLESS.md 「전장」): 구르며 날아와 땅에 그림자를 드리우고, 흙을 튀기며 박혀, 식어 가다 땅에 묻힌다.
## 보이는 것뿐이다: 피해도 판정도 없다. 길 밖의 빈 땅에만 떨어지고 탑과 용사 곁은 비키며, 박힌 자리에 탑을 지으면 바로 묻힌다. 한 번에 셋까지, 쉬는 돌은 그리지 않는다.
extends Node3D

const STONE := preload("res://game/battle/war_boulder.gdshader")
const TRAIL := preload("res://game/battle/war_shot.gdshader")
const GLOW := preload("res://game/battle/war_glow.gdshader")
enum Part { STONE, BURST, FLOOR }
const COUNT := 3
const FLIGHT := 1.9
## 꼬리가 다 따라 들어오는 때 (나는 시간의 배수) · 터지는 빛 · 흙먼지 · 땅에 박혀 있는 시간
const TAIL := 1.34
const FLASH := 0.85
const BURST := 1.7
const REST := 9.0
## 날아오는 소리는 가장 큰 순간이 튼 뒤 0.6초에 온다 → 박히기 직전에 가장 크게 스치도록 이때 튼다 · 화면 한가운데에서 이보다 가까이 박히면 흙이 튀는 소리로
const RUSH := FLIGHT - 0.68
const NEAR := 12.0
## 떨어지는 곳: 카메라가 보는 자리에서 이 거리 안팎. 탑 · 용사와는 이만큼 뗀다
const REACH := Vector2(5.0, 26.0)
const CLEAR := 3.4
## 보이는 자리를 고르는 몫 (나머지는 화면 밖에서 소리와 빛만) · 탑이 이만큼 다가오면 묻히기 시작하는 때 (남은 초)
const SEEN := 0.75
const SINK := 2.6
const PRIORITY := 2

## 전쟁의 세기 (WarField): 셀수록 자주 떨어진다
var heat := 0.0
var _cfg: Dictionary
var _layout: MapLayout
var _spots: PackedVector2Array
## [{ at, from, apex, size, t: 던진 뒤 지난 초 (음수 = 쉼), stone, burst, floor, trail, flash }]
var _stones: Array[Dictionary] = []
var _wait := 4.0
var _rng := RandomNumberGenerator.new()


func build(layout: MapLayout, spots: PackedVector2Array, cfg: Dictionary) -> void:
	name = "WarShots"
	_layout = layout
	_spots = spots
	_cfg = cfg
	_rng.seed = layout.map_id.hash() + 7
	for i: int in COUNT:
		var card := QuadMesh.new()
		card.size = Vector2.ONE
		var strip := QuadMesh.new()
		strip.size = Vector2.ONE
		strip.subdivide_depth = 18
		var trail := _part(strip, TRAIL, PRIORITY)
		trail.custom_aabb = AABB(Vector3(-90, -5, -110), Vector3(180, 40, 220))
		var disc := PlaneMesh.new()
		disc.size = Vector2.ONE
		_stones.append({ "t": -1.0, "stone": _part(card, STONE, PRIORITY + 1, Part.STONE), "burst": _part(card, STONE, PRIORITY + 2, Part.BURST),
			"floor": _part(disc, STONE, -8, Part.FLOOR), "trail": trail, "flash": _part(disc, GLOW, -7) })


func _part(mesh: Mesh, shader: Shader, order: int, part := -1) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = order
	mat.set_shader_parameter("noise_lattice", NoiseLattice.texture())
	if part >= 0:
		mat.set_shader_parameter("part", part)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 4.0
	node.visible = false
	add_child(node)
	return node


func _process(delta: float) -> void:
	for stone: Dictionary in _stones:
		if float(stone["t"]) >= 0.0:
			_step(stone, delta)
	_wait -= delta
	if _wait <= 0.0:
		_wait = lerpf(float(_cfg.get("shot_first", 9.0)), float(_cfg.get("shot_last", 3.2)), heat) * _rng.randf_range(0.7, 1.3)
		_launch()


func _launch() -> void:
	var idle := _stones.filter(func(s: Dictionary) -> bool: return float(s["t"]) < 0.0)
	var cam := get_viewport().get_camera_3d()
	if idle.is_empty() or cam == null:
		return
	var eye := Vector2(cam.global_position.x, cam.global_position.z - cam.global_position.y * 0.9)
	var near := Array(_spots).filter(func(p: Vector2) -> bool: return p.distance_to(eye) > REACH.x and p.distance_to(eye) < REACH.y and _empty(p))
	var seen := near.filter(func(p: Vector2) -> bool: return _on_screen(cam, p))
	if not seen.is_empty() and _rng.randf() < SEEN:
		near = seen
	if not near.is_empty():
		throw(idle[0], near[_rng.randi_range(0, near.size() - 1)])


## 위의 정보 줄과 아래의 타워 줄에 가리지 않는 자리
func _on_screen(cam: Camera3D, at: Vector2) -> bool:
	var spot := cam.unproject_position(Vector3(at.x, _layout.ground_height_at(at), at.y)) / get_viewport().get_visible_rect().size
	return Rect2(0.06, 0.20, 0.88, 0.44).has_point(spot)


## 탑과 용사 곁이 아닌가
func _empty(at: Vector2) -> bool:
	if _crowded("towers", at, CLEAR) or _crowded("players", at, CLEAR):
		return false
	return _stones.all(func(s: Dictionary) -> bool: return float(s["t"]) < 0.0 or (s["at"] as Vector2).distance_to(at) > CLEAR)


func _crowded(group: String, at: Vector2, reach: float) -> bool:
	return get_tree().get_nodes_in_group(group).any(func(node: Node) -> bool:
		var body := node as Node3D
		return body != null and Vector2(body.global_position.x, body.global_position.z).distance_to(at) < reach)


func throw(stone: Dictionary, at: Vector2) -> void:
	var size := _rng.randf_range(1.75, 2.2)
	var from := at + Vector2(_rng.randf_range(-24.0, 24.0), -34.0)
	stone["t"] = 0.0
	stone["at"] = at
	stone["size"] = size
	stone["from"] = Vector3(from.x, 3.0, from.y)
	stone["to"] = Vector3(at.x, _layout.ground_height_at(at) + 0.24 * size, at.y)
	stone["apex"] = _rng.randf_range(8.0, 12.0)
	var ground := _lying(at, size * 3.0)
	(stone["floor"] as Node3D).transform = ground
	(stone["flash"] as Node3D).transform = _lying(at, 5.2)
	(stone["burst"] as Node3D).transform = Transform3D(Basis.from_scale(Vector3(7.0, 5.0, 1.0) * (size / 1.95)), Vector3(at.x, _layout.ground_height_at(at), at.y))
	for key: String in ["stone", "burst", "floor"]:
		_tell(stone, key, "seed", _rng.randf())
	_tell(stone, "trail", "from", stone["from"])
	_tell(stone, "trail", "to", stone["to"])
	_tell(stone, "trail", "apex", stone["apex"])
	_tell(stone, "trail", "width", size * 1.0)
	_step(stone, 0.0)


func _step(stone: Dictionary, delta: float) -> void:
	var before := float(stone["t"])
	var now := before + delta
	if now > FLIGHT + BURST and now < FLIGHT + REST - SINK and _crowded("towers", stone["at"], 1.9):
		now = FLIGHT + REST - SINK
	var flight := now / FLIGHT
	var age := now - FLIGHT
	stone["t"] = now if age < REST else -1.0
	if before < RUSH and now >= RUSH:
		var goal: Vector3 = stone["to"]
		Sfx.play("war_fly", goal)
	if before < FLIGHT and age >= 0.0:
		_tell(stone, "flash", "calm", Calm.light())
		_tell(stone, "burst", "calm", Calm.light())
		var at: Vector2 = stone["at"]
		if _beside(at):
			Sfx.play("war_near", Vector3(at.x, 0.0, at.y))
		else:
			Sfx.play("war_far", Vector3(at.x, 0.0, at.y))
		Events.ground_shook.emit(Vector3(at.x, 0.0, at.y), float(_cfg.get("shot_shake", 0.5)))
	var body: Node3D = stone["stone"]
	var far := minf(flight, 1.0)
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE * float(stone["size"])),
		(stone["from"] as Vector3).lerp(stone["to"], far) + Vector3(0.0, float(stone["apex"]) * 4.0 * far * (1.0 - far), 0.0))
	_tell(stone, "trail", "flight", flight)
	for key: String in ["stone", "burst", "floor"]:
		_tell(stone, key, "flight", far)
		_tell(stone, key, "age", age)
	_tell(stone, "stone", "rest", REST)
	_tell(stone, "floor", "rest", REST)
	_tell(stone, "flash", "blast", clampf(age / FLASH, 0.0, 1.0))
	body.visible = age < REST
	(stone["floor"] as Node3D).visible = flight > 0.45 and age < REST
	(stone["trail"] as Node3D).visible = flight < TAIL
	(stone["flash"] as Node3D).visible = age >= 0.0 and age < FLASH
	(stone["burst"] as Node3D).visible = age >= 0.0 and age < BURST


func _beside(at: Vector2) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and Vector2(cam.global_position.x, cam.global_position.z - cam.global_position.y * 0.9).distance_to(at) < NEAR


func _tell(stone: Dictionary, key: String, param: String, value: Variant) -> void:
	((stone[key] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(param, value)


## 땅의 기울기를 따라 눕힌 판
func _lying(at: Vector2, width: float) -> Transform3D:
	var base := Basis.from_scale(Vector3(width, 1.0, width))
	var d := width * 0.3
	base.x.y = (_layout.ground_height_at(at + Vector2(d, 0)) - _layout.ground_height_at(at - Vector2(d, 0))) * 1.6
	base.z.y = (_layout.ground_height_at(at + Vector2(0, d)) - _layout.ground_height_at(at - Vector2(0, d))) * 1.6
	return Transform3D(base, Vector3(at.x, _layout.ground_height_at(at) + 0.06, at.y))
