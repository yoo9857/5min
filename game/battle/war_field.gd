## 한밤의 전쟁터가 살아 있게 (무한 모드 「긴 밤」, docs/DESIGN_ENDLESS.md 「전장」): 꺼지지 않은 불 · 바람에 눕는 연기 · 땅을 비추는 빛 웅덩이,
## 하늘에서 떨어지는 투석기의 돌(war_shots.gd), 이 모두를 함께 눕히는 돌풍(war_wind.gd)과 낮은 곳의 안개(war_mist.gd). 고리가 오를수록 불이 세지고 하늘이 붉어지고 돌이 잦아진다 (heat).
## 이야기 전장의 장면(stage_scenes.gd)도 불과 빛만 빌려 쓴다: 돌 · 돌풍 · 소리는 없고, 한낮에는 땅에 지는 빛이 옅다.
## 모두 보이는 것뿐이다: 피해도 판정도 없다. 불 · 연기 · 빛은 한 묶음씩이라 수가 늘어도 그리기 호출은 셋 (docs/PERFORMANCE.md).
extends Node3D

const AIR := preload("res://game/audio/war_air.gd")
const FIRE := preload("res://game/battle/war_fire.gdshader")
const GLOW := preload("res://game/battle/war_glow.gdshader")
const SHOTS := preload("res://game/battle/war_shots.gd")
const WIND := preload("res://game/battle/war_wind.gd")
const MIST := preload("res://game/battle/war_mist.gd")
const FIRE_PRIORITY := 1
const GLOW_PRIORITY := -7
## 빛 웅덩이의 폭 (불 크기 1 기준)
const POOL := 5.6

var _cfg: Dictionary = GameDB.bal("endless.war", {})
var _layout: MapLayout
var _air: ShaderMaterial
var _sound: AIR
var _pool: ShaderMaterial
var _clock := 0.0
var _heat := 0.0
var _aim := 0.0
## 떨어지는 돌 (가벼운 화면에서는 없다)
var _shots: SHOTS
var _wind: WIND
var _night: Environment
var _sky := Color.BLACK


## fires = [{ at: Vector2, size, smoke, lift: 땅에서 띄운 높이, flame: 불꽃이 보이나(등불은 빛만),
## broad: 불이 퍼진 몫 (0 횃불 → 1 장작더미. 1 이면 장작 앞으로도 잔불이 핀다), sink: 선 그림에 붙은 불이면 lift 와 같은 값 (war_fire.gdshader), level: 빛 웅덩이를 눕힐 높이 }] (war_camp.gd)
func build(layout: MapLayout, fires: Array[Dictionary], falls := PackedVector2Array()) -> void:
	name = "WarField"
	_layout = layout
	_air = _paint(FIRE, FIRE_PRIORITY)
	_pool = _paint(GLOW, GLOW_PRIORITY)
	var smoking := fires.filter(func(f: Dictionary) -> bool: return bool(f["smoke"]))
	if RenderScale.light:
		smoking.clear()
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	card.center_offset = Vector3(0.0, 0.5, 0.0)
	card.subdivide_depth = 5
	card.material = _air
	var burning := fires.filter(func(f: Dictionary) -> bool: return bool(f.get("flame", true)))
	for f: Dictionary in burning.duplicate():
		if float(f.get("broad", 0.0)) >= 1.0:
			var size := float(f["size"])
			burning.append({ "at": (f["at"] as Vector2) + Vector2(0.16 * size, 0.0), "size": size * 0.50, "lift": 0.24 * size, "sink": 0.24 * size - 0.55, "broad": 0.7 })
	var flames := _batch(card, burning.size() + smoking.size())
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE
	disc.material = _pool
	var pools := _batch(disc, fires.size())
	for i: int in burning.size():
		var at: Vector2 = burning[i]["at"]
		var size := float(burning[i]["size"])
		var foot := Vector3(at.x, layout.ground_height_at(at) + float(burning[i].get("lift", 0.0)) - 0.05 * size, at.y)
		var broad := float(burning[i].get("broad", 0.0))
		flames.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(lerpf(2.3, 3.1, broad), 2.6, 1.0) * size), foot))
		flames.set_instance_custom_data(i, Color(_seed(at) + 0.37 * float(i >= fires.size()), 0.0, float(burning[i].get("sink", 0.0)), broad))
	for i: int in fires.size():
		var at: Vector2 = fires[i]["at"]
		var wide := POOL * float(fires[i]["size"]) * (1.25 if float(fires[i].get("lift", 0.0)) > 0.0 else 1.0)
		var pool := _lying(at, wide)
		if fires[i].has("level"):
			pool = Transform3D(Basis.from_scale(Vector3(wide, 1.0, wide)), Vector3(at.x, float(fires[i]["level"]), at.y))
		pools.set_instance_transform(i, pool)
		pools.set_instance_custom_data(i, Color(_seed(at), 0.5 if float(fires[i].get("lift", 0.0)) > 1.5 else 0.0, 0.0, 0.0))
	for i: int in smoking.size():
		var at: Vector2 = smoking[i]["at"]
		var size := float(smoking[i]["size"])
		var foot := Vector3(at.x, layout.ground_height_at(at) + float(smoking[i].get("lift", 0.0)) + 0.5 * size, at.y - 0.1)
		flames.set_instance_transform(burning.size() + i, Transform3D(Basis.from_scale(Vector3(3.0, 7.0, 1.0) * size), foot))
		flames.set_instance_custom_data(burning.size() + i, Color(fposmod(at.x * 0.219 + at.y * 0.177, 1.0), 1.0, float(smoking[i].get("sink", 0.0)) + 0.5 * size, 0.0))
	Events.ring_started.connect(_on_ring)
	if not layout.terrain.has("war"):
		_pool.set_shader_parameter("heat", lerpf(0.0, -1.1, clampf((float(layout.lighting.get("power", 1.0)) - 0.70) / 0.35, 0.0, 1.0)))
		return
	if not RenderScale.light:
		_shots = SHOTS.new()
		add_child(_shots)
		_shots.build(layout, falls, _cfg)
		var mist := MIST.new()
		add_child(mist)
		mist.build(layout)
	_wind = WIND.new()
	add_child(_wind)
	_wind.build(_cfg)
	_sound = AIR.new()
	add_child(_sound)
	_sound.build(fires, _cfg)
	_wind.rose.connect(_sound.sweep)


## 자리마다 다른 흔들림의 시작
static func _seed(at: Vector2) -> float:
	return fposmod(at.x * 0.137 + at.y * 0.391, 1.0)


func _paint(shader: Shader, order: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = order
	mat.set_shader_parameter("noise_lattice", NoiseLattice.texture())
	return mat


func _batch(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 8.0
	add_child(node)
	return mm


## 땅의 기울기를 따라 눕힌 판
func _lying(at: Vector2, width: float) -> Transform3D:
	var base := Basis.from_scale(Vector3(width, 1.0, width))
	var d := width * 0.3
	base.x.y = (_layout.ground_height_at(at + Vector2(d, 0)) - _layout.ground_height_at(at - Vector2(d, 0))) * 1.6
	base.z.y = (_layout.ground_height_at(at + Vector2(0, d)) - _layout.ground_height_at(at - Vector2(0, d))) * 1.6
	return Transform3D(base, Vector3(at.x, _layout.ground_height_at(at) + 0.05, at.y))


func _on_ring(ring: int) -> void:
	_aim = clampf(float(ring - 1) / maxf(1.0, float(_cfg.get("full_ring", 18.0))), 0.0, 1.0)


func _process(delta: float) -> void:
	_clock += delta
	_air.set_shader_parameter("clock", _clock)
	_pool.set_shader_parameter("clock", _clock)
	if _wind != null:
		_sound.gust = _wind.here
	if not is_equal_approx(_heat, _aim):
		_heat = move_toward(_heat, _aim, delta * 0.05)
		_warm()


## 고리가 오를수록 하늘(안개)이 불빛으로 물든다
func _warm() -> void:
	_air.set_shader_parameter("heat", _heat)
	_pool.set_shader_parameter("heat", _heat)
	_sound.heat = _heat
	_wind.heat = _heat
	if _shots != null:
		_shots.heat = _heat
	if _night == null:
		_night = get_world_3d().environment
		if _night == null:
			return
		_sky = _night.background_color
	var tone := _sky.lerp(Color.from_string(str(_cfg.get("sky_last", "")), _sky), _heat)
	_night.background_color = tone
	_night.fog_light_color = tone
