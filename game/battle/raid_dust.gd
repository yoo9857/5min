## 잿불룡이 디딘 두 자리에서 일어나는 재. 발 뒤에서 말려 올라오는 재와 발 앞을 스치는 낮은 재를 한 번에 그린다.
## 길이는 가로 720 시안의 px. 한 컷 정지 · 재도전 · 건너뛰기는 RaidCinema 가 건네는 같은 시계만 따른다.
class_name RaidDust
extends MultiMeshInstance3D

class Plume:
	var born: float
	var life: float
	var root: Vector3
	var travel: Vector3
	var size: Vector2
	var tint: Color
	var seed: float
	var heat: float


var _plumes: Array[Plume] = []
var _unit := 1.0
var _rng := RandomNumberGenerator.new()


## paws 는 착지할 때와 다시 앞발을 디딜 때 각각의 중심부터 발톱까지 거리.
func setup(cuts: Dictionary, unit: float, paws: Vector2, pull: float) -> void:
	_unit = unit
	_rng.seed = 11
	var hit := float(cuts.impact)
	_fan(hit, paws.x, 4, Vector2(91, 89), Vector3(145, 15, -12), 0.79, 0.56, 0.86)
	_fan(hit + 0.035, paws.x, 3, Vector2(71, 126), Vector3(181, 68, -26), 1.03, 0.38, 0.64)
	_fan(hit, paws.x, 5, Vector2(91, 61), Vector3(172, 13, 35), 0.68, 0.56, 0.93)
	_fan(hit + 0.012, paws.x, 3, Vector2(72, 44), Vector3(-72, 8, 37), 0.53, 0.38, 0.73)
	_fan(hit + 0.032, paws.x, 3, Vector2(125, 35), Vector3(37, 3, 110), 0.49, 0.41, 0.76)
	var stomp := float(cuts.ready)
	_fan(stomp, paws.y, 3, Vector2(73, 64), Vector3(110, 16, -14), 0.61, 0.49, 0.59)
	_fan(stomp, paws.y, 4, Vector2(74, 51), Vector3(89, 6, 32), 0.48, 0.51, 0.75)
	_fan(float(cuts.r_start) + 0.09, paws.y + 32.0, 4, Vector2(109, 50), Vector3(222, 12, 9), 0.57, 0.35, 0.36)

	var plate := QuadMesh.new()
	plate.size = Vector2(2.0, 1.0)
	var ash := ShaderMaterial.new()
	ash.shader = preload("res://game/battle/raid_dust.gdshader")
	ash.set_shader_parameter("lattice", NoiseLattice.texture())
	ash.set_shader_parameter("front_pull", pull)
	plate.material = ash
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = plate
	multimesh.instance_count = _plumes.size()
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-14, -1, -3), Vector3(28, 8, 8))


## travel 의 x 는 발 바깥쪽 거리, y 는 상승량, z 는 카메라 방향 거리. 먼지마다 도달 거리 · 시차 · 수명을 조금씩 다르게 둔다.
func _fan(at: float, paw: float, pairs: int, span: Vector2, travel: Vector3, life: float, opacity: float, heat: float) -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in pairs:
			var p := Plume.new()
			var spread := (float(i) + _rng.randf()) / pairs
			p.born = at + spread * 0.066
			p.life = life * _rng.randf_range(0.85, 1.12)
			var depth := _rng.randf_range(7.0, 16.0) if travel.z > 0.0 else _rng.randf_range(-8.0, 4.0)
			p.root = Vector3(side * (paw + _rng.randf_range(-24.0, 24.0)), 0.6, depth)
			p.travel = travel * Vector3(side * lerpf(1.16, 0.47, spread), _rng.randf_range(0.55, 1.12), _rng.randf_range(0.55, 1.15))
			p.size = span * Vector2(_rng.randf_range(0.8, 1.19), _rng.randf_range(0.74, 1.16))
			p.tint = Color("8d6b75").lerp(Color("e6ad7c"), _rng.randf_range(0.22, 0.85)).srgb_to_linear()
			p.tint.a = opacity * _rng.randf_range(0.74, 1.0)
			p.seed = _rng.randf()
			p.heat = heat if travel.z > 0.0 else -heat
			_plumes.append(p)


## 사용 중인 판만 연속으로 채운다. 순간 속도는 빠르게 줄고 부피는 커지면서 농도가 풀린다.
func show_at(at: float) -> void:
	if at <= 0.0:
		multimesh.visible_instance_count = 0
		return
	var count := 0
	for p: Plume in _plumes:
		var age := at - p.born
		if age <= 0.0 or age >= p.life:
			continue
		var u := age / p.life
		var drift := 1.0 - exp(-4.35 * u)
		var rise := smoothstep(0.0, 0.86, u)
		var pos := p.root + p.travel * Vector3(drift, rise, drift)
		var width := p.size.x * (0.32 + 0.87 * drift)
		var height := p.size.y * (0.22 + 0.88 * (1.0 - exp(-6.0 * u)))
		var span := Basis.from_scale(Vector3(width * _unit, height * _unit, 1.0))
		multimesh.set_instance_transform(count, Transform3D(span, pos * _unit))
		var tint := p.tint
		tint.a *= smoothstep(0.0, 0.042, age) * (1.0 - smoothstep(0.13, 1.0, u))
		multimesh.set_instance_color(count, tint)
		multimesh.set_instance_custom_data(count, Color(p.seed, u, signf(p.travel.x), p.heat))
		count += 1
	multimesh.visible_instance_count = count
