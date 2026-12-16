## 전투 중 두 개의 MultiMesh로 지면 문양, 공중 타격, 흩날리는 파편을 그린다.
## 마법 종류, 시간, 난수, 방향을 INSTANCE_CUSTOM으로 보낸다. 피해와 이동에는 관여하지 않는다.
extends RefCounted

const LAYER := preload("res://game/battle/fx_layer.gd")
const FLOOR_SHADER := preload("res://game/battle/skill_floor.gdshader")
const AIR_SHADER := preload("res://game/battle/skill_air.gdshader")
const CAP := 6
const HIT_CAP := 8
const MOTES := 18
const MOTES_OFFSET := 32
const ATTACK_OFFSET := 20
## 문양 번호, 색, 잔광 시간, 판정 반경이 없는 기술의 표시 크기, 공중 그림 반폭과 반높이
const CAST := {
	"whirl":       [0, Color("41e6ff"), 0.58, 0.0, 2.25, 1.40],
	"earth_slam":  [1, Color("ffa33b"), 0.88, 0.0, 2.10, 1.75],
	"fireball":    [2, Color("ff6020"), 0.71, 0.0, 1.80, 2.10],
	"meteor":      [3, Color("ff7926"), 1.02, 0.0, 2.87, 3.30],
	"ring_shot":   [4, Color("ffe25c"), 0.57, 1.85, 1.85, 1.40],
	"star_rain":   [5, Color("af89ff"), 0.85, 2.45, 2.25, 1.95],
	"frost_nova":  [6, Color("58deff"), 1.05, 0.0, 2.40, 1.75],
	"chill_touch": [7, Color("66a6ff"), 0.82, 0.0, 1.70, 1.55],
	"second_wind": [8, Color("46ff94"), 1.02, 1.90, 1.54, 1.95],
	"prayer":      [9, Color("fff18b"), 1.18, 2.15, 1.83, 2.60],
	"battle_cry":  [10, Color("ffc22b"), 0.88, 2.38, 2.20, 1.85],
	"bloodlust":   [11, Color("ff294e"), 1.04, 1.91, 1.92, 1.84],
	"holy_light":  [12, Color("ffe594"), 1.02, 0.0, 2.87, 2.92],
	"lightning":   [13, Color("79afff"), 0.63, 0.0, 1.98, 3.15],
	"thorns":      [14, Color("9aef40"), 0.93, 0.0, 1.92, 1.65],
	"shadow_step": [15, Color("cf70ff"), 0.59, 0.0, 1.78, 1.63],
	"void_burst":  [16, Color("ad56ff"), 1.15, 0.0, 2.10, 1.68]
}
const STRIKES := {
	"slime": [0, Color("d1ff5b"), 0.56],
	"goblin": [1, Color("ffb449"), 0.76],
	"bat": [2, Color("e996ff"), 0.61],
	"orc_elite": [3, Color("ff7440"), 1.03],
	"golem_boss": [4, Color("ff4521"), 1.42]
}

var _floor: MultiMesh
var _air: MultiMesh
var _casts: Array[Dictionary] = []
var _hits: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _contacts := 0
var _criticals := 0
var _cursor := 0
var _active := false


func setup(root: Node3D) -> void:
	_floor = _batch(root, PlaneMesh.new(), FLOOR_SHADER, CAP, -2)
	var face := QuadMesh.new()
	face.size = Vector2(2,2)
	_air = _batch(root, face, AIR_SHADER, CAP * (MOTES + 1) + HIT_CAP, 7)


func _batch(root: Node3D, shape: PrimitiveMesh, shader: Shader, capacity: int, priority: int) -> MultiMesh:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	shape.material = mat
	var batch := LAYER.new()
	batch.attach(root, shape, capacity)
	return batch


func cast(id: String, at: Vector3, radius: float, hero: Player = null) -> Color:
	if not CAST.has(id):
		return Color("a6eeff")
	var fx: Array = CAST[id]
	var hue: Color = fx[1]
	if _casts.size() >= CAP:
		_casts.pop_front()
	var follow := id in ["second_wind","prayer","battle_cry","bloodlust"] and hero != null and hero.global_position.is_equal_approx(at)
	_casts.append({ "spec": fx, "at": at, "follow": hero if follow else null, "size": radius if radius > 0.0 else float(fx[3]),
			"age": 0.0, "seed": _rng.randf(), "tint": hue.srgb_to_linear() })
	return hue.lightened(0.54)


func contact(id: String, origin: Vector3, target: Vector3) -> void:
	if not STRIKES.has(id):
		return
	var spec: Array = STRIKES[id]
	var boss := int(spec[0]) >= 3
	if not boss and _contacts >= 2:
		return
	var at := target.lerp(origin, 0.46)
	for active: Dictionary in _hits:
		if active["age"] < 0.09 and at.distance_squared_to(active["at"]) < 0.28 and int(active["mode"]) < 25 and int(active["mode"]) >= ATTACK_OFFSET + int(spec[0]):
			return
	if _hits.size() == HIT_CAP:
		_hits.pop_front()
	_contacts += 1
	var aim := target - origin
	var hue: Color = spec[1]
	_hits.append({ "mode": ATTACK_OFFSET + int(spec[0]), "age": 0.0, "life": 0.36 if boss else 0.22,
			"angle": atan2(-aim.z * 0.72, aim.x), "size": spec[2], "at": at, "tint": hue.srgb_to_linear() })


func critical(at: Vector3) -> void:
	if _criticals >= 4 or _hits.size() >= HIT_CAP:
		return
	_criticals += 1
	_hits.append({ "mode": 25, "age": 0.0, "life": 0.21, "angle": _rng.randf()*TAU,
			"size": 0.68, "at": at, "tint": Color("ffac41").srgb_to_linear() })


func tick(delta: float) -> void:
	_contacts = 0
	_criticals = 0
	if not _active and _casts.is_empty() and _hits.is_empty():
		return
	_cursor = 0
	var floors := 0
	for i: int in range(_casts.size()-1, -1, -1):
		var run := _casts[i]
		var spec: Array = run["spec"]
		var t := float(run["age"]) / float(spec[2])
		if t >= 1.0:
			_casts.remove_at(i)
			continue
		run["age"] += delta
		var mode := int(spec[0])
		var radius := float(run["size"])
		var at: Vector3 = run["at"]
		if is_instance_valid(run["follow"]):
			at = (run["follow"] as Player).global_position
		var seed := float(run["seed"])
		var tint: Color = run["tint"]
		var scale := radius * 1.11
		_floor.set_instance_transform(floors, Transform3D(Basis.from_scale(Vector3(scale,1,scale)), at + Vector3.UP*0.075))
		_floor.set_instance_custom_data(floors, Color(mode,t,seed,0))
		_floor.set_instance_color(floors, tint)
		floors += 1
		_quad(at, spec[4], spec[5], tint, Color(mode,t,seed,0))
		_scatter(mode, at, radius, t, seed, tint)
	for i: int in range(_hits.size()-1, -1, -1):
		var hit := _hits[i]
		var t := float(hit["age"]) / float(hit["life"])
		if t >= 1.0:
			_hits.remove_at(i)
			continue
		hit["age"] += delta
		_quad(hit["at"], hit["size"], hit["size"], hit["tint"], Color(hit["mode"], t, 0, hit["angle"]))
	_floor.visible_instance_count = floors
	_air.visible_instance_count = _cursor
	_active = _cursor > 0


func _quad(at: Vector3, sx: float, sy: float, tint: Color, params: Color) -> void:
	_air.set_instance_transform(_cursor, Transform3D(Basis.from_scale(Vector3(sx, sy, 1)), at))
	_air.set_instance_color(_cursor, tint)
	_air.set_instance_custom_data(_cursor, params)
	_cursor += 1


## 조각은 지면에서 솟아 중력으로 떨어진다. 회복·기도는 가벼운 빛으로 떠오르고 공허는 안으로 빨아들인다.
func _scatter(mode: int, at: Vector3, radius: float, t: float, seed: float, tint: Color) -> void:
	var lift := mode in [5,8,9,10,11,12]
	for j: int in MOTES:
		var u := fposmod(seed + float(j) * 0.618034, 1.0)
		var v := fposmod(seed * 3.0 + float(j) * 0.36472, 1.0)
		var k := (t - 0.19 * v) / (0.6 + 0.21 * u)
		if k <= 0.0 or k >= 1.0:
			continue
		var a := float(j) * TAU / MOTES + seed * TAU + v * 0.24
		var distance := (0.26 + 0.67 * v) * radius
		var height := (0.64 + 2.3 * u) * k * (1.0 - k) * 3.6
		if lift:
			height = k * (2.0 + 2.6 * u)
			a += k * 1.1
		elif mode == 16:
			distance *= 1.0 - k
			a += 3.4 * k
		elif mode != 6 and mode != 14:
			distance *= 1.0 - pow(1.0-k, 3.0)
		else:
			height *= 0.56
		var size := (0.10 + 0.13 * u) * (1.0 - k * k)
		var p := at + Vector3(cos(a)*distance,height+0.16,sin(a)*distance)
		_quad(p, size, size, tint, Color(MOTES_OFFSET + mode,k,u,a))


func clear() -> void:
	_casts.clear()
	_hits.clear()
	_contacts = 0
	_criticals = 0
	_cursor = 0
	_air.visible_instance_count = 0
	_floor.visible_instance_count = 0
	_active = false
