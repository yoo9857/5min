## 전투 중 MultiMesh로 지면의 마법진과 공중의 짧은 빛(적중 · 치명타 · 섬광)을 그린다. 기술의 장면은 HeroFx 가 맡는다.
## 마법 종류, 시간, 난수, 방향을 INSTANCE_CUSTOM으로 보낸다. 피해와 이동에는 관여하지 않는다.
extends RefCounted

const LAYER := preload("res://game/battle/fx_layer.gd")
const FLOOR_SHADER := preload("res://game/battle/skill_floor.gdshader")
const AIR_SHADER := preload("res://game/battle/skill_air.gdshader")
const CAP := 6
const HIT_CAP := 22
## 시전 준비 마법진 (용사 발밑에 써지는 중 · 놓아준 뒤 사그라드는 중) — 스킬 문양과 같은 묶음의 뒤쪽 칸을 쓴다
const SEAL_CAP := 4
const SEAL_MODE := 30
const SEAL_FADE := 0.3
## 터진 뒤 마법진의 진하기. 준비할 때(1)보다 옅어야 그 위에 솟은 바위 · 얼음 · 불길이 주인공이 된다 (먹 기술은 바닥의 획이 주인공이라 그대로)
const FLOOR_GLOW := 0.5
const FLASH_MODE := 51
const SHOCK_MODE := 27
const ATTACK_OFFSET := 20
const STYLE := preload("res://game/battle/skill_style.gd")
const CAST := STYLE.CAST
const STRIKES := {
	"slime": [0, Color("d1ff5b"), 0.56],
	"goblin": [1, Color("ffb449"), 0.76],
	"bat": [2, Color("e996ff"), 0.61],
	"orc_elite": [3, Color("ff7440"), 1.03],
	"golem_boss": [4, Color("ff6b2e"), 2.04],
	"thorn_snail": [0, Color("ff9941"), 0.68],
	"axe_mantis": [1, Color("dcff51"), 0.90],
	"lantern_jelly": [2, Color("51f6ff"), 0.73],
	"iron_pangolin": [3, Color("ffd895"), 1.19],
	"rose_hydra": [4, Color("ff3a79"), 1.79]
}

var _floor: MultiMesh
var _air: MultiMesh
var _casts: Array[Dictionary] = []
var _hits: Array[Dictionary] = []
var _seals: Array[Dictionary] = []
var _floor_mat: ShaderMaterial
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _contacts := 0
var _criticals := 0
var _cursor := 0
var _active := false


func setup(root: Node3D) -> void:
	prepare_layers(root)


func prepare_layers(root: Node3D) -> void:
	_floor = _batch(root, PlaneMesh.new(), FLOOR_SHADER, CAP + SEAL_CAP, -2)
	_floor_mat = (_floor.mesh as PrimitiveMesh).material as ShaderMaterial
	_floor_mat.set_shader_parameter("lattice", NoiseLattice.texture())
	var face := QuadMesh.new()
	face.size = Vector2(2,2)
	_air = _batch(root, face, AIR_SHADER, HIT_CAP, 7)


func _batch(root: Node3D, shape: PrimitiveMesh, shader: Shader, capacity: int, priority: int) -> MultiMesh:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	shape.material = mat
	var batch := LAYER.new()
	batch.attach(root, shape, capacity)
	return batch


## lead = 첫 타격이 떨어지기까지의 시간 — 그동안 문양은 기다린다 (날아가는 불덩이가 닿을 때 펼쳐진다)
## 준비하며 써 둔 마법진(charge)은 같은 자리(용사 발밑)에서 터지면 이 문양이 이어서 타고, 다른 곳에 떨어지는 기술이면 놓아준다
func cast(id: String, at: Vector3, radius: float, hero: Player = null, lead := 0.0) -> Color:
	if not CAST.has(id):
		return Color("a6eeff")
	var fx: Array = CAST[id]
	var hue: Color = fx[1]
	if _casts.size() >= CAP:
		_casts.pop_front()
	var follow := id in ["second_wind","prayer","battle_cry","bloodlust"] and hero != null and hero.global_position.is_equal_approx(at)
	for i: int in range(_seals.size() - 1, -1, -1):
		var seal := _seals[i]
		if seal["id"] != id or float(seal["let_go"]) >= 0.0:
			continue
		if (seal["at"] as Vector3).distance_squared_to(at) < 0.25:
			_seals.remove_at(i)
		else:
			seal["let_go"] = 0.0
	var aim := 0.0
	if hero != null and hero.is_inside_tree():
		var to := at - hero.global_position
		if to.length_squared() < 0.01:
			to = hero.cast_origin() - at
		aim = atan2(to.z, to.x)
		hero.cast_release(hue, id)
	for hit: Dictionary in _hits:
		if hit["mode"] == 25 and hit["age"] == 0.0 and at.distance_squared_to(hit["at"]) <= radius * radius + .04:
			hit["tint"] = hue.srgb_to_linear()
			var radial: Vector3 = hit["at"] - at
			hit["angle"] = atan2(-.74*radial.z,radial.x) if radial.length_squared() > .01 else -aim
	_casts.append({ "aim": aim, "spec": fx, "at": at, "follow": hero if follow else null, "size": radius if radius > 0.0 else float(fx[3]),
			"age": -maxf(0.0, lead), "seed": _rng.randf(), "tint": hue.srgb_to_linear(), "flash": 1.0 })
	return hue.lightened(0.54)


## 시전 준비: 용사 발밑에 마법진이 lead 초에 걸쳐 써진다 (용사를 따라간다). 기술이 터지면 cast 가 넘겨받거나 놓아주고,
## 터지지 않으면 (표적이 사라짐 등) 잠시 뒤 스스로 사그라든다. size = 마법진 반경(월드)
func charge(id: String, hero: Player, size: float, lead: float) -> void:
	if not CAST.has(id) or hero == null:
		return
	for seal: Dictionary in _seals:
		if seal["id"] == id and float(seal["let_go"]) < 0.0:
			return
	if _seals.size() >= SEAL_CAP:
		_seals.pop_front()
	var fx: Array = CAST[id]
	_seals.append({ "id": id, "style": int(fx[0]), "hero": hero, "at": hero.global_position, "size": size, "age": 0.0,
			"lead": maxf(0.05, lead), "let_go": -1.0, "seed": _rng.randf(), "tint": (fx[1] as Color).srgb_to_linear() })


## 타격이 떨어진 순간: 그 자리의 마법진이 한 번 밝게 탄다 (바닥에 퍼져 나가는 고리 대신)
func flare(at: Vector3) -> void:
	for run: Dictionary in _casts:
		if (run["at"] as Vector3).distance_squared_to(at) < 1.0:
			run["flash"] = 1.0


## hue 를 주면 그 색으로 (겨울 마물은 숲 마물과 몸짓은 같아도 색이 다르다)
func contact(id: String, origin: Vector3, target: Vector3, tone := Color.TRANSPARENT) -> void:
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
	var hue: Color = spec[1] if tone.a <= 0.0 else tone
	_hits.append({ "mode": ATTACK_OFFSET + int(spec[0]), "age": 0.0, "life": 0.48 if boss else 0.22,
			"angle": atan2(-aim.z * 0.72, aim.x), "size": spec[2], "at": at, "tint": hue.srgb_to_linear() })


## 큰 타격의 한두 프레임짜리 빛
func flash(at: Vector3, hue: Color, size: float) -> void:
	_mark(FLASH_MODE, at, size * Calm.light(), 0.17, hue.lightened(0.35))


func shock(at: Vector3, hue: Color, axis: Vector2, size: float, life: float, ambient := false) -> void:
	if ambient and _hits.size() >= HIT_CAP - 6:
		return
	_mark(SHOCK_MODE, at, size, life, hue, axis.angle() if not axis.is_zero_approx() else _rng.randf() * TAU)


func _mark(mode: int, at: Vector3, size: float, life: float, hue: Color, angle := INF) -> void:
	if _hits.size() >= HIT_CAP:
		_hits.pop_front()
	_hits.append({ "mode": mode, "age": 0.0, "life": life, "angle": angle if is_finite(angle) else _rng.randf() * TAU, "size": size, "at": at, "tint": hue.srgb_to_linear() })


func critical(at: Vector3, hue := Color("ffac41")) -> void:
	if _criticals >= 4 or _hits.size() >= HIT_CAP:
		return
	_criticals += 1
	_hits.append({ "mode": 25, "age": 0.0, "life": 0.27, "angle": _rng.randf()*TAU,
			"size": 1.05, "at": at, "tint": hue.srgb_to_linear() })


func tick(delta: float) -> void:
	_contacts = 0
	_criticals = 0
	if not _active and _casts.is_empty() and _hits.is_empty() and _seals.is_empty():
		return
	_clock += delta
	_floor_mat.set_shader_parameter("clock", _clock)
	_cursor = 0
	var floors := 0
	for i: int in range(_casts.size()-1, -1, -1):
		var run := _casts[i]
		if float(run["age"]) < 0.0:
			run["age"] = minf(0.0, float(run["age"]) + delta)
			continue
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
		var scale := radius * 1.35
		_floor.set_instance_transform(floors, Transform3D(Basis.from_scale(Vector3(scale,1,scale)), at + Vector3.UP*0.075))
		_floor.set_instance_custom_data(floors, Color(mode,t,seed,run["aim"]))
		var glare := 1.0 + 0.45 * float(run["flash"])
		run["flash"] = maxf(0.0, float(run["flash"]) - delta * 4.0)
		_floor.set_instance_color(floors, Color(tint.r * glare, tint.g * glare, tint.b * glare, 1.0 if mode in STYLE.INKED else FLOOR_GLOW))
		floors += 1
	for i: int in range(_seals.size()-1, -1, -1):
		var seal := _seals[i]
		seal["age"] += delta
		var kind := SEAL_MODE
		var t := float(seal["age"]) / float(seal["lead"])
		if float(seal["let_go"]) >= 0.0:
			seal["let_go"] += delta
			t = float(seal["let_go"]) / SEAL_FADE
			kind = SEAL_MODE + 1
			if t >= 1.0:
				_seals.remove_at(i)
				continue
		else:
			if is_instance_valid(seal["hero"]):
				seal["at"] = (seal["hero"] as Node3D).global_position
			if float(seal["age"]) > float(seal["lead"]) + 0.25:
				seal["let_go"] = 0.0
		var span := float(seal["size"]) * 1.35
		_floor.set_instance_transform(floors, Transform3D(Basis.from_scale(Vector3(span,1,span)), (seal["at"] as Vector3) + Vector3.UP*0.07))
		_floor.set_instance_custom_data(floors, Color(kind,t,seal["seed"],seal["style"]))
		_floor.set_instance_color(floors, seal["tint"])
		floors += 1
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
	_active = _cursor > 0 or floors > 0


func _quad(at: Vector3, sx: float, sy: float, tint: Color, params: Color) -> void:
	_air.set_instance_transform(_cursor, Transform3D(Basis.from_scale(Vector3(sx, sy, 1)), at))
	_air.set_instance_color(_cursor, tint)
	_air.set_instance_custom_data(_cursor, params)
	_cursor += 1


func clear() -> void:
	_casts.clear()
	_hits.clear()
	_seals.clear()
	_contacts = 0
	_criticals = 0
	_cursor = 0
	_air.visible_instance_count = 0
	_floor.visible_instance_count = 0
	_active = false
