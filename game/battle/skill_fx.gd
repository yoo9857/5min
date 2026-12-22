## 전투 중 MultiMesh로 지면 문양, 공중 타격, 흩날리는 파편을 그린다.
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
const FLASH_MODE := 51
const SHOCK_MODE := 27
const MOTES := 18
const MOTES_OFFSET := 32
const ATTACK_OFFSET := 20
const STYLE := preload("res://game/battle/skill_style.gd")
const CAST := STYLE.CAST
const STACK := preload("res://game/battle/spell_stack.gd")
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

var _stacks := STACK.new()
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
	prepare_stack(root)
	prepare_layers(root)


func prepare_stack(root: Node3D) -> void:
	_stacks.setup(root, CAP)


func prepare_layers(root: Node3D) -> void:
	_floor = _batch(root, PlaneMesh.new(), FLOOR_SHADER, CAP + SEAL_CAP, -2)
	_floor_mat = (_floor.mesh as PrimitiveMesh).material as ShaderMaterial
	_floor_mat.set_shader_parameter("lattice", NoiseLattice.texture())
	var face := QuadMesh.new()
	face.size = Vector2(2,2)
	_air = _batch(root, face, AIR_SHADER, CAP * (MOTES + 3) + HIT_CAP, 7)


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
	var tip := at
	var point := at + Vector3.UP * .85
	var aim := 0.0
	if hero != null and hero.is_inside_tree():
		tip = hero.cast_origin()
		var cam := hero.get_viewport().get_camera_3d()
		if cam != null:
			point = at + cam.global_basis.y * .83
		var to := at - hero.global_position
		if to.length_squared() < 0.01:
			to = tip - at
		aim = atan2(to.z, to.x)
		hero.cast_release(hue, id)
	for hit: Dictionary in _hits:
		if hit["mode"] == 25 and hit["age"] == 0.0 and at.distance_squared_to(hit["at"]) <= radius * radius + .04:
			hit["tint"] = hue.srgb_to_linear()
			var radial: Vector3 = hit["at"] - at
			hit["angle"] = atan2(-.74*radial.z,radial.x) if radial.length_squared() > .01 else -aim
	_casts.append({ "tip": tip, "point": point, "aim": aim, "spec": fx, "at": at, "follow": hero if follow else null, "size": radius if radius > 0.0 else float(fx[3]),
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
	_hits.append({ "mode": ATTACK_OFFSET + int(spec[0]), "age": 0.0, "life": 0.48 if boss else 0.22,
			"angle": atan2(-aim.z * 0.72, aim.x), "size": spec[2], "at": at, "tint": hue.srgb_to_linear() })


## 큰 타격의 한두 프레임짜리 빛
func flash(at: Vector3, hue: Color, size: float) -> void:
	_mark(FLASH_MODE, at, size, 0.17, hue.lightened(0.35))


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
	_hits.append({ "mode": 25, "age": 0.0, "life": 0.21, "angle": _rng.randf()*TAU,
			"size": 0.68, "at": at, "tint": hue.srgb_to_linear() })


func tick(delta: float) -> void:
	_contacts = 0
	_criticals = 0
	if not _active and _casts.is_empty() and _hits.is_empty() and _seals.is_empty():
		return
	_clock += delta
	_floor_mat.set_shader_parameter("clock", _clock)
	_cursor = 0
	_stacks.begin()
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
		var glare := 1.0 + 0.9 * float(run["flash"])
		run["flash"] = maxf(0.0, float(run["flash"]) - delta * 4.0)
		_floor.set_instance_color(floors, Color(tint.r * glare, tint.g * glare, tint.b * glare, STYLE.floor_strength(mode)))
		floors += 1
		var hide := STYLE.hidden(mode)
		if hide & STYLE.STACK == 0:
			_stacks.draw(mode, at, radius, t, seed, tint, run["aim"])
		if hide & STYLE.AIR == 0:
			_quad(at, spec[4], spec[5], tint, Color(mode,t,seed,run["aim"]))
		var age := float(run["age"])-delta
		if age < .30:
			var tip: Vector3 = run["tip"]
			var point: Vector3 = run["point"]
			if mode in [2,3,13,15] and tip.distance_squared_to(point) > .10:
				_link(tip, point, tint, Color(64+mode,age/.30,seed,0))
			_quad(tip,.72,.72,tint,Color(60,age/.30,seed,0))
		if hide & STYLE.MOTES == 0:
			_scatter(mode, at, radius, t, seed, tint)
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
	_stacks.submit()
	_floor.visible_instance_count = floors
	_air.visible_instance_count = _cursor
	_active = _cursor > 0 or floors > 0


## 시작점과 끝점을 같은 카메라로 투영해 무기 끝과 피격점을 한 획으로 잇는다.
func _link(tip: Vector3, target: Vector3, tint: Color, params: Color) -> void:
	var half := (target - tip)*.5
	var ortho := half.cross(Vector3.UP if absf(half.normalized().y) < .98 else Vector3.RIGHT).normalized()
	var basis := Basis(half,ortho,half.cross(ortho).normalized())
	_air.set_instance_transform(_cursor, Transform3D(basis,tip+half))
	_air.set_instance_color(_cursor,tint)
	_air.set_instance_custom_data(_cursor,params)
	_cursor += 1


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
	_stacks.begin()
	_stacks.submit()
	_casts.clear()
	_hits.clear()
	_seals.clear()
	_contacts = 0
	_criticals = 0
	_cursor = 0
	_air.visible_instance_count = 0
	_floor.visible_instance_count = 0
	_active = false
