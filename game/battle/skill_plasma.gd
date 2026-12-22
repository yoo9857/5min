## 용사 기술 · 기본 공격의 기체 효과 (불혀 · 칼날 줄기 · 유성 · 연기 · 불티). 잿불룡의 불길(RaidSalvoFx)과 같은 방식으로 그린다:
## 그림 한 장이 아니라 난류 격자를 읽는 작은 판 수십 장을 시차를 두고 겹치고, 불티는 식으로 날린다. 판 · 불티마다 상태를 두지 않고
## 효과가 시작한 뒤 지난 시간으로 매 프레임 자리를 다시 구한다 (일시정지 · 배속에도 같은 궤도). 판은 여기서 카메라를 보게 세워
## MultiMesh 하나로 올린다. 길이는 월드 단위 (1 ≈ 화면 43px). 피해 · 판정에는 관여하지 않는다.
extends RefCounted

const LAYER := preload("res://game/battle/fx_layer.gd")
const SHADER := preload("res://game/battle/skill_plasma.gdshader")
## 한 프레임에 그리는 판 + 불티의 상한 · 동시에 도는 효과의 상한 (넘치면 가장 오래된 것부터 뺀다)
const CAP := 320
const RUN_CAP := 16
## 용사 몸을 가리지 않게 불길을 걷어 내는 타원 (720 폭 기준 px, RaidSalvoFx 와 같다)
const HERO_GUARD := Vector2(34.0, 55.0)
enum Kind { COMET, TONGUE, STREAK, SMOKE, SPARK, RAY, INK }
enum Recipe { SPLASH, CROWN, PILLAR, AURA, BOLT, SLASH, COMET, HIT, PUFF, VOLLEY, HALO, INK_STROKE, LIGHT_CUT, INK_HIT }
## 일필휘지 한 획이 둘레를 도는 몫 (끝이 조금 비는 원) · 획을 다 긋는 데 드는 몫 (수명 대비, skill_floor 18 과 같다)
const STROKE_TURN := 0.93
const STROKE_DRAW := 0.35
## 불 종류에 이만큼 더하면 셰이더가 같은 판을 먹으로 칠한다 (skill_plasma.gdshader 의 inked)
const INK_OFFSET := 10

var _mesh: MultiMesh
var _mat: ShaderMaterial
var _runs: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _cursor := 0
var _clock := 0.0
var _beat := 0
var _right := Vector3.RIGHT
var _up := Vector3.UP
var _fwd := Vector3.BACK
## 지금 그리는 효과가 먹(로웬)인가: 용의 불 레시피를 그대로 쓰고 _quad 가 판을 먹으로 바꾼다 (빛줄기는 빼고 불티는 먹방울로)
var _ink := false


func setup(root: Node3D) -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = 12
	_mat.set_shader_parameter("lattice", NoiseLattice.texture())
	_mat.set_shader_parameter("flow_field", RaidArena.flow_field())
	_mat.set_shader_parameter("hero", Vector2(-9.0, -9.0))
	_mat.set_shader_parameter("protect", Vector2.ONE)
	var quad := QuadMesh.new()
	quad.material = _mat
	var batch := LAYER.new()
	batch.attach(root, quad, CAP)
	_mesh = batch


## 기술이 터진 순간. mode = SkillStyle.CAST 의 문양 번호, at = 판정 중심(발밑), tip = 용사의 무기 끝,
## lead = 첫 타격이 떨어지기까지의 시간 (그동안 불덩이 · 유성이 날아간다)
## 먹물 날리기(17)는 펜촉에서 표적 가슴까지 거의 곧게 미끄러지는 먹 덩이 (아주 얕은 호 — 높이 솟았다 떨어지는 곡선은 어색했다).
## 일필휘지(18)의 붓은 SkillFx 바닥 획과 같은 각에서 들어간다 (발밑 기술이면 용사 → 무기 끝 방향). 먹 기술은 용의 불 레시피를 그대로 쓰고 "ink" 로 칠만 바꾼다
func cast(mode: int, at: Vector3, radius: float, hue: Color, hero: Player, tip: Vector3, lead: float) -> void:
	_beat = 0
	var fire := _fire_of(mode)
	match mode:
		0:
			_start(Recipe.CROWN, at, 0.5, hue, fire, { "radius": radius * 0.8, "tall": 0.5, "steps": 12, "swirl": 1.0 })
		1:
			_start(Recipe.SPLASH, at, 0.7, hue, fire, { "weight": 0.72, "sparks": 22 })
			_start(Recipe.CROWN, at, 0.78, hue, fire, { "radius": radius * 0.9, "tall": 0.5, "steps": 14, "gas": true })
		2, 3:
			var from := tip if mode == 2 else at + _right * 3.4 + _up * 8.6
			_start(Recipe.COMET, at + _up * (0.7 if mode == 2 else 0.0), maxf(lead, 0.08), hue, fire,
					{ "from": from, "weight": 0.46 if mode == 2 else 0.8, "arc": 0.5 if mode == 2 else 0.0 })
		4, 5:
			_start(Recipe.CROWN, at, 0.42, hue, fire, { "radius": 1.0 if mode == 4 else 1.25, "tall": 0.34, "steps": 8 if mode == 4 else 10 })
		6, 7:
			_start(Recipe.SPLASH, at, 0.62, hue, fire, { "weight": 0.55 if mode == 6 else 0.42, "sparks": 18 if mode == 6 else 12 })
			_start(Recipe.CROWN, at, 0.9 if mode == 6 else 0.7, hue, fire,
					{ "radius": radius * 0.92, "tall": 0.55 if mode == 6 else 0.46, "steps": 14 if mode == 6 else 10, "gas": true })
		8, 9:
			_start(Recipe.PILLAR, at, 0.8 if mode == 8 else 0.95, hue, fire, { "weight": 0.5 if mode == 8 else 0.56, "follow": hero })
		10, 11:
			_start(Recipe.AURA, at, 0.85 if mode == 10 else 0.95, hue, fire, { "radius": 1.35, "weight": 0.9 if mode == 10 else 0.96, "follow": hero })
		12:
			_start(Recipe.BOLT, at, 0.34, hue, fire, {})
			_start(Recipe.CROWN, at, 0.75, hue, fire, { "radius": radius * 0.88, "tall": 0.55, "steps": 12 })
			_start(Recipe.PILLAR, at, 0.7, hue, fire, { "weight": 0.66 })
		13:
			_strike(at, hue)
		14:
			_start(Recipe.CROWN, at, 0.6, hue, fire, { "radius": radius * 0.85, "tall": 0.42, "steps": 12 })
		15:
			_start(Recipe.SLASH, at, 0.3, hue, fire, { "angle": 0.7, "reach": 3.2 })
		16:
			_start(Recipe.CROWN, at, 0.62, hue, fire, { "radius": radius, "tall": 0.5, "steps": 12, "inward": true })
		17:
			_start(Recipe.COMET, at + _up * 0.55, maxf(lead, 0.08), hue, 0.0, { "from": tip, "weight": 0.52, "arc": 0.12, "ink": true })
		18:
			var to := tip - at
			_start(Recipe.INK_STROKE, at, 1.5, hue, 0.0, { "radius": radius * 1.1, "turn": atan2(to.z, to.x) })


## 뒤따르는 타격 (둘째부터, 또는 늦게 떨어지는 첫 타격). main = 그 기술의 결정타
func pulse(mode: int, at: Vector3, radius: float, hue: Color, main: bool) -> void:
	_beat += 1
	var fire := _fire_of(mode)
	match mode:
		0:
			_start(Recipe.CROWN, at, 0.5, hue, fire, { "radius": radius * (1.0 if main else 0.9), "tall": 0.62 if main else 0.5, "steps": 12, "swirl": -1.0 if _beat % 2 == 1 else 1.0 })
		1:
			_start(Recipe.CROWN, at, 0.5, hue, fire, { "radius": radius * 1.08, "tall": 0.36, "steps": 14, "gas": true })
		2, 3:
			var big := mode == 3
			if main:
				_start(Recipe.SPLASH, at, 0.72 if big else 0.66, hue, fire, { "weight": 0.95 if big else 0.6, "sparks": 26 if big else 16 })
				if big:
					_start(Recipe.CROWN, at, 0.75, hue, fire, { "radius": radius * 0.85, "tall": 0.6, "steps": 14 })
			else:
				_start(Recipe.PILLAR, at, 0.55, hue, fire, { "weight": 0.7 if big else 0.42 })
		6, 7:
			_start(Recipe.CROWN, at, 0.5, hue, fire, { "radius": radius, "tall": 0.36, "steps": 12, "gas": true })
		12:
			_start(Recipe.PILLAR, at, 0.7, hue, fire, { "weight": 0.82 })
			_start(Recipe.CROWN, at, 0.55, hue, fire, { "radius": radius, "tall": 0.46, "steps": 12 })
		13:
			_strike(at, hue)
		14:
			_start(Recipe.CROWN, at, 0.5, hue, fire, { "radius": radius * (1.0 if main else 0.7), "tall": 0.52 if main else 0.36, "steps": 12 })
		15:
			_start(Recipe.SLASH, at, 0.3, hue, fire, { "angle": 1.5708 if main else -0.7, "reach": 4.2 if main else 3.2 })
		16:
			if main:
				_start(Recipe.SPLASH, at, 0.7, hue, fire, { "weight": 0.7, "sparks": 18 })
				_start(Recipe.CROWN, at, 0.6, hue, fire, { "radius": radius * 0.9, "tall": 0.6, "steps": 14 })
			else:
				_start(Recipe.CROWN, at, 0.5, hue, fire, { "radius": radius * 0.8, "tall": 0.4, "steps": 10, "inward": true })
		17:
			_start(Recipe.SPLASH, at, 0.75, hue, 0.0, { "weight": 0.9, "sparks": 24, "ink": true })
			_start(Recipe.CROWN, at, 0.8, hue, 0.0, { "radius": radius * 0.9, "tall": 0.6, "steps": 12, "gas": true, "ink": true })
		18:
			if main:
				_start(Recipe.SPLASH, at, 0.85, hue, 0.0, { "weight": 1.45, "sparks": 34, "ink": true })
				_start(Recipe.CROWN, at, 0.95, hue, 0.0, { "radius": radius * 0.95, "tall": 0.95, "steps": 18, "gas": true, "ink": true })
				_start(Recipe.PILLAR, at, 0.8, hue, 0.0, { "weight": 0.95, "ink": true })
			else:
				_start(Recipe.CROWN, at, 0.7, hue, 0.0, { "radius": radius * 0.7, "tall": 0.6, "steps": 12, "inward": true, "swirl": 1.0, "ink": true })


## 기본 공격이 닿은 자리: 날아간 방향으로 불혀 몇 장과 불티. power > 1 = 마무리 일격 (더 크게 · 연기 한 줌)
func hit(at: Vector3, direction: Vector3, hue: Color, power: float, tip := Vector3.INF) -> void:
	var heavy := power > 1.0
	_start(Recipe.HIT, at, 0.42 if heavy else 0.34, hue, 0.0, { "aim": direction, "tip": tip, "weight": 0.66 if heavy else 0.42, "heavy": heavy })


## 콤보 마무리 일격이 나가는 순간. 근접 무기는 표적까지 뻗는 기운의 칼날, 지팡이 · 완드는 꼬리를 끄는 불덩이 (sec = 닿기까지)
func finisher(from: Vector3, to: Vector3, sec: float, hue: Color, melee: bool) -> void:
	if melee:
		_start(Recipe.SLASH, from, 0.3, hue, 0.0, { "to": to })
	else:
		_start(Recipe.COMET, to, maxf(sec, 0.08), hue, 0.0, { "from": from, "weight": 0.36, "arc": 0.0 })


## 둘레 사격: count 발이 gap 초 간격으로 차례로 나가 speed 로 reach 까지 흩어진다 — 탄마다 불꽃 꼬리와 불티가 따라간다
## (탄의 자리는 쏜 시각과 방향으로 다시 구한다: Player.fire_shot 과 같은 각도)
func volley(origin: Vector3, count: int, gap: float, speed: float, reach: float, hue: Color) -> void:
	if count <= 0 or speed <= 0.0 or reach <= 0.0:
		return
	_start(Recipe.VOLLEY, origin, gap * count + reach / speed, hue, 0.0, { "count": count, "gap": gap, "speed": speed, "reach": reach })


## 마법진 둘레에서 솟는 빛줄기와 천천히 떠오르는 불티 — 바닥의 마법진이 붙여 놓은 그림처럼 보이지 않게 높이를 준다.
## follow 를 주면 그 노드(용사)를 따라간다
func halo(center: Vector3, radius: float, hue: Color, life: float, follow: Node3D) -> void:
	_start(Recipe.HALO, center, maxf(0.1, life), hue, 0.0, { "radius": radius, "follow": follow })


## 먹 기술의 결정타 빛 (로웬): 흰 빛이 붓으로 벤 듯 서너 줄 엇갈려 그어졌다가 (용의 칼날 줄기와 같은 판) 흰 불티로 흩어진다.
## 흔한 별 모양 번쩍임 대신 쓴다 (BattleFx._impact). size = 줄 길이의 기준
func light_cuts(at: Vector3, size: float) -> void:
	_start(Recipe.LIGHT_CUT, at, 0.34, Color("fffaf0"), 0.0, { "size": size })


## 먹 기술에 맞은 적 하나 (로웬): 맞은 쪽으로 흰 빛 한 줄이 비스듬히 그어지고, 작은 먹이 튄다. 별 모양 번쩍임 대신
func ink_hit(at: Vector3, push: Vector3) -> void:
	_start(Recipe.INK_HIT, at, 0.42, Color("fffaf0"), 0.0, { "aim": push })


## 처치: 몬스터 색 연기 한 줌과 불티
func puff(at: Vector3, hue: Color, size: float) -> void:
	_start(Recipe.PUFF, at, 0.42, hue, 0.0, { "weight": size })


func active() -> int:
	return _runs.size()


func clear() -> void:
	_runs.clear()
	_cursor = 0
	_mesh.visible_instance_count = 0


## hero = 지금 조종하는 용사 (그 몸 둘레는 불길을 걷어 낸다 · 없어도 된다)
func tick(delta: float, cam: Camera3D, hero: Player) -> void:
	if _runs.is_empty():
		if _mesh.visible_instance_count > 0:
			_mesh.visible_instance_count = 0
		return
	_clock += delta
	_cursor = 0
	if cam != null:
		var view := cam.global_basis
		_right = view.x
		_up = view.y
		_fwd = view.z
		var port := cam.get_viewport().get_visible_rect().size
		if hero != null and port.x > 0.0 and not cam.is_position_behind(hero.global_position):
			var unit := clampf(port.x / 720.0, 0.65, 2.0)
			_mat.set_shader_parameter("hero", (cam.unproject_position(hero.global_position) - Vector2.DOWN * 43.0 * unit) / port)
			_mat.set_shader_parameter("protect", port / (HERO_GUARD * unit))
	_mat.set_shader_parameter("clock", _clock)
	for i: int in range(_runs.size() - 1, -1, -1):
		var run := _runs[i]
		run["age"] = float(run["age"]) + delta
		var t := float(run["age"]) / float(run["life"])
		if t >= 1.0:
			_runs.remove_at(i)
			continue
		_draw(run, t)
	_mesh.visible_instance_count = _cursor


func _fire_of(mode: int) -> float:
	match mode:
		2, 3:
			return 1.0
		1:
			return 0.35
		10:
			return 0.45
		11:
			return 0.2
	return 0.0


func _start(recipe: int, at: Vector3, life: float, hue: Color, fire: float, more: Dictionary) -> void:
	if _runs.size() >= RUN_CAP:
		_runs.pop_front()
	more["recipe"] = recipe
	more["at"] = at
	more["age"] = 0.0
	more["life"] = life
	more["hue"] = hue
	more["fire"] = fire
	more["seed"] = _rng.randf()
	_runs.append(more)


## 번개: 하늘에서 표적까지 굵은 줄기와 가는 줄기, 닿은 자리에 작은 분출
func _strike(at: Vector3, hue: Color) -> void:
	_start(Recipe.BOLT, at, 0.26, hue, 0.0, {})
	_start(Recipe.SPLASH, at, 0.45, hue, 0.0, { "weight": 0.3, "sparks": 10 })


func _draw(run: Dictionary, t: float) -> void:
	var at: Vector3 = run["at"]
	var follow: Variant = run.get("follow")
	if is_instance_valid(follow):
		at = (follow as Node3D).global_position
	var hue: Color = run["hue"]
	var fire := float(run["fire"])
	var seed := float(run["seed"])
	_ink = bool(run.get("ink", false))
	match int(run["recipe"]):
		Recipe.SPLASH:
			var weight := float(run.get("weight", 0.6))
			_splash(at, t, weight, hue, fire, seed)
			_spray(at + _up * 0.2, t, int(run.get("sparks", 12)), seed * 43.0, weight * 1.5, Vector3.ZERO, hue, fire)
		Recipe.CROWN:
			_crown(at, t, run, hue, fire, seed)
		Recipe.PILLAR:
			_pillar(at, t, float(run.get("weight", 0.5)), hue, fire, seed)
		Recipe.AURA:
			_aura(at, t, float(run.get("radius", 1.1)), float(run.get("weight", 0.6)), hue, fire, seed)
		Recipe.BOLT:
			var sky := at + _up * 9.5
			var glow := 1.0 - smoothstep(0.3, 1.0, t)
			_streak(sky, at, 1.9, 0.04 + 0.7 * t, seed, glow, hue, fire)
			_streak(sky + _right * 0.16, at, 1.0, 0.02 + 0.5 * t, seed + 0.41, glow, hue, fire)
		Recipe.SLASH:
			var fade := 1.0 - smoothstep(0.18, 0.93, t)
			if run.has("to"):
				_streak(at, run["to"], 2.3, t, seed, fade, hue, fire)
			else:
				var angle := float(run.get("angle", 0.7))
				var half := (_right * cos(angle) + _up * sin(angle)) * float(run.get("reach", 3.2)) * 0.5
				var core := at + _up * 0.85
				_streak(core - half, core + half, 1.5, t, seed, fade, hue, fire)
				_spray(core, t, 8, seed * 29.0, 0.7, half * 1.4, hue, fire)
		Recipe.COMET:
			_comet(run["from"], at, t, float(run.get("weight", 0.5)), float(run.get("arc", 0.0)), hue, fire, seed)
		Recipe.HIT:
			_hit(at, t, run, hue, seed)
		Recipe.VOLLEY:
			_volley(run["at"], float(run["age"]), run, hue, seed)
		Recipe.HALO:
			_halo(at, t, float(run["age"]), float(run["radius"]), hue, seed)
		Recipe.PUFF:
			var weight := float(run.get("weight", 1.0))
			var chest := at + _up * 0.55 * weight
			var rise := smoothstep(0.0, 0.6, t)
			_quad(Kind.SMOKE, chest + _up * 0.7 * rise * weight, _right, _up, Vector2(2.3, 2.3) * weight * (0.6 + 0.5 * rise), t, seed, 0.85 * (1.0 - smoothstep(0.5, 1.0, t)), hue, 0.0)
			for i: int in 3:
				var lean := (i - 1) * 0.85
				_tongue(chest - _up * 0.25 * weight, Vector2(1.1, 1.5 * sin(PI * sqrt(t))) * weight, lean, t, seed + i * 0.37, 0.8 * (1.0 - smoothstep(0.2, 0.85, t)), hue, 0.0)
			_spray(chest, t, 9, seed * 17.0, weight * 1.1, _up * 0.8, hue, 0.0)
		Recipe.INK_STROKE:
			_ink_stroke(at, t, float(run["age"]), float(run.get("radius", 3.0)), float(run.get("turn", 0.0)), hue, seed)
		Recipe.LIGHT_CUT:
			var reach := float(run.get("size", 2.0))
			for i: int in 3:
				var angle := -0.42 + 0.47 * i + 0.25 * sin(seed * 9.0 + i)
				var axis := _right * cos(angle) + _up * sin(angle)
				var lag := 0.05 * i
				var k := clampf((t - lag) / 0.22, 0.0, 1.0)
				if k <= 0.0:
					continue
				var half := axis * reach * (0.75 + 0.3 * fposmod(seed * 7.0 + i * 0.37, 1.0))
				var fade := 1.0 - smoothstep(0.45, 1.0, (t - lag) / (1.0 - lag))
				_streak(at - half, (at - half).lerp(at + half, minf(1.0, k * 1.6)), 0.55 - 0.12 * i, 0.15 + 0.6 * k, seed + i * 0.37, fade, hue, 0.0)
			_spray(at, t, 12, seed * 41.0, 0.9, Vector3.ZERO, hue, 0.0)
		Recipe.INK_HIT:
			var aim: Vector3 = run["aim"]
			var lean := atan2(aim.dot(_up) + 0.4, aim.dot(_right) + 0.001) * 0.35 + (seed - 0.5) * 0.6
			var axis := _right * cos(lean - 0.5) + _up * sin(lean - 0.5)
			var k := clampf(t / 0.3, 0.0, 1.0)
			var half := axis * 0.95
			_streak(at - half, (at - half).lerp(at + half, minf(1.0, k * 1.8)), 0.32, 0.15 + 0.6 * k, seed, 1.0 - smoothstep(0.35, 1.0, k), hue, 0.0)
			_ink = true
			_splash(at - _up * 0.3, t, 0.32, hue, 0.0, seed)
			_spray(at, t, 6, seed * 23.0, 0.7, aim.normalized() * 1.5, hue, 0.0)


## 일필휘지: 붓 끝이 용사 둘레를 한 바퀴 가까이(STROKE_TURN) 돌며 먹을 끌고 간다. 붓 끝에는 젖은 먹이 뭉쳐 일렁이며 바깥으로
## 먹방울이 튄다. 바닥의 획과 먹 마법진은 skill_floor 18, 그 먹이 솟구쳐 때리는 것은 pulse 의 18 (용의 불 레시피를 먹으로)
func _ink_stroke(center: Vector3, t: float, age: float, radius: float, turn: float, hue: Color, seed0: float) -> void:
	var draw := smoothstep(0.0, STROKE_DRAW, t)
	var head := 1.0 - pow(1.0 - draw, 1.6)
	if draw < 1.0:
		var a := turn + TAU * STROKE_TURN * head
		var out := Vector3(cos(a), 0.0, sin(a))
		var tip := center + out * radius
		var dim := 0.65 if out.z < -0.2 else 1.0
		_quad(Kind.INK, tip + _up * 0.55, _right, _up, Vector2(1.6, 1.9) * (1.05 - 0.4 * head), 0.06 + 0.1 * sin(age * 21.0), seed0, 0.95 * dim, hue, 0.0)
		var along := Vector3(-sin(a), 0.0, cos(a))
		for j: int in 7:
			var born := fposmod(age * 5.0 + j / 7.0, 1.0)
			var spread := out * (0.5 + 2.2 * born) + along * (0.6 - 0.2 * j) * born
			var drop := tip + spread + _up * (0.6 + 2.0 * born - 3.0 * born * born)
			_quad(Kind.INK, drop, _right, _up, Vector2(0.3, 0.38) * (1.0 - 0.45 * born), 0.2 + 0.6 * born, fposmod(seed0 + j * 0.37, 1.0), (1.0 - born) * dim, hue, 0.0)


## 첫 분출은 지면을 따라 좌우로 흐르고, 한 박자 늦게 가벼운 불혀가 위로 말려 오른다 (RaidSalvoFx._splash 와 같은 짜임).
func _splash(foot: Vector3, age: float, weight: float, hue: Color, fire: float, seed0: float) -> void:
	for side: int in [-1, 1]:
		var smoke := smoothstep(0.03, 0.48, age)
		var drift := _right * (side * (0.67 + 2.19 * smoke)) + _up * (2.47 * age - 0.14)
		_quad(Kind.SMOKE, foot + drift * weight, _right, _up, Vector2(3.5, 4.4) * (0.68 + 0.55 * smoke) * weight, age, seed0 + side * 0.31, smoke, hue, fire)
	for i: int in 10:
		var side := -1.0 if i % 2 == 0 else 1.0
		var seed := fposmod(i * 0.618 + seed0, 1.0)
		var roll := i >= 4
		var delay := 0.10 + 0.16 * seed if roll else 0.015 * i
		var life := clampf((age - delay) / (0.68 if roll else 0.54), 0.0, 1.0)
		if life <= 0.0 or life >= 1.0:
			continue
		var fan := 1.0 - pow(1.0 - life, 3.0)
		var at := foot + (_right * (side * (0.14 + fan * (1.0 + 1.28 * seed))) + _up * (0.56 * seed - 0.3)) * weight
		var lean := side * ((0.29 + seed * 0.35) * (1.0 - life) if roll else 1.23 - 0.41 * life)
		var height := (2.3 + 1.4 * seed) * sin(PI * sqrt(life)) * weight
		_tongue(at, Vector2((2.1 + 0.88 * seed) * weight, height), lean, life, seed, 1.0 - smoothstep(0.14, 0.86, life), hue, fire)


## 둘레에 선 불혀가 물결 두 줄로 바깥으로 (inward 면 안으로) 번진다: 앞줄이 끝까지 퍼지고, 뒷줄이 한 박자 늦게 안쪽을 메우며 따라간다.
## 줄마다 반경을 조금씩 흩어 정원처럼 딱 떨어지지 않게 하고, 카메라에서 먼 쪽 호는 낮고 옅게 그린다. 앞줄 발밑에는 낮게 깔린 연기가
## 함께 밀려 나가고 불티가 반경 밖까지 튄다. swirl = 둘레를 감아 도는 방향 (회전 베기), gas = 연기 · 서리 안개를 짙게
func _crown(center: Vector3, k: float, run: Dictionary, hue: Color, fire: float, seed0: float) -> void:
	var radius := float(run.get("radius", 2.0))
	var tall := float(run.get("tall", 0.5))
	var steps := int(run.get("steps", 12))
	var inward := bool(run.get("inward", false))
	var swirl := float(run.get("swirl", 0.0))
	var gas := bool(run.get("gas", false))
	var from := radius * 1.1 if inward else minf(0.4, radius)
	var to := radius * 0.28 if inward else radius
	for row: int in 2:
		var lag := 0.2 * row
		var kk := (k - lag) / (1.0 - lag)
		if kk <= 0.0:
			continue
		var reach := 1.0 - pow(1.0 - kk, 3.0)
		var count := steps if row == 0 else maxi(4, int(steps * 0.5))
		var goal := to if row == 0 else lerpf(from, to, 0.56)
		var swell := 0.34 + 0.65 * sin(PI * sqrt(kk))
		var fade := (0.9 if row == 0 else 0.72) * (1.0 - smoothstep(0.3, 0.95, kk))
		for i: int in count:
			var jitter := fposmod(i * 0.618034 + seed0 * 7.0 + row * 0.37, 1.0)
			var a := TAU * (i + 0.5 * row) / count + seed0 * TAU + swirl * 2.6 * reach
			var out := Vector3(cos(a), 0.0, sin(a))
			var far := out.z < -0.18
			var at := center + out * lerpf(from, goal, reach) * (0.9 + 0.2 * jitter)
			var height := (3.5 + 0.9 * sin(i * 43.5 + row)) * tall * swell * (0.7 if far else 1.0) * (1.0 if row == 0 else 0.82)
			var lean := out.x * (-0.46 if inward else 0.46) - swirl * 0.8 * sin(a)
			var power := fade * (0.5 if far else 1.0)
			if row == 0 and not far and (gas or i % 3 == 0):
				_quad(Kind.SMOKE, at + _up * 0.3 * tall, _right, _up, Vector2(3.6, 1.9 if not gas else 2.5) * tall * (0.7 + 0.7 * reach),
						kk, seed0 + i * 0.19, (0.8 if gas else 0.5) * fade, hue, fire)
			_tongue(at, Vector2(2.6 * tall, height), lean, kk, i * 0.271 + seed0 + row * 0.5, power, hue, fire)
			if row == 0:
				var born := jitter * 0.39
				_spray(center + out * lerpf(from, to, 1.0 - pow(1.0 - born, 3.0)), (k - born) / (1.0 - born), 3, i * 9.315 + seed0, tall * 1.6,
						out * (-1.6 if inward else 2.4 + 0.45 * radius), hue, fire)


## 둘레의 빛줄기는 제 박자로 숨 쉬고, 불티는 줄기마다 하나씩 되풀이해 떠오른다. 카메라에서 먼 쪽은 옅게
func _halo(center: Vector3, t: float, age: float, radius: float, hue: Color, seed0: float) -> void:
	var presence := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.7, 1.0, t))
	var count := clampi(int(radius * 4.0), 8, 16)
	for i: int in count:
		var seed := fposmod(0.618034 * i + seed0, 1.0)
		var a := TAU * i / count + age * 0.5
		var out := Vector3(cos(a), 0.0, sin(a))
		var base := center + out * radius * 0.93
		var height := (1.2 + 1.5 * seed) * (0.75 + 0.25 * sin(age * 5.0 + seed * TAU)) * minf(1.0, 0.5 + radius * 0.25)
		var dim := 0.6 if out.z < -0.2 else 1.0
		_quad(Kind.RAY, base + _up * height * 0.5, _right, _up, Vector2(0.42 + 0.26 * seed, height), 0.0, seed, 0.95 * presence * dim, hue, 0.0)
		var k := fposmod(age * 0.9 + seed, 1.0)
		_spark(base + _up * (0.2 + 1.8 * k) + _right * 0.12 * sin(k * 9.0 + i), _up * (1.6 - 0.8 * k) + _right * 0.3 * cos(k * 7.0 + i),
				sin(PI * k) * presence * dim, seed, hue, 0.0)


## 흩어져 나가는 탄 하나하나의 뒤로 불꽃 꼬리 두 장과 불티. 끝 거리에 가까워지면 잦아든다
func _volley(origin: Vector3, age: float, run: Dictionary, hue: Color, seed0: float) -> void:
	var count := int(run["count"])
	var gap := float(run["gap"])
	var speed := float(run["speed"])
	var flight := float(run["reach"]) / speed
	for i: int in count:
		var t := age - gap * i
		if t <= 0.0 or t >= flight:
			continue
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / count)
		var head := origin + _up * Projectile.CHEST_HEIGHT + out * speed * t
		var fade := smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.62, 1.0, t / flight))
		var seed := seed0 + i * 0.37
		_wake(head - out * 0.15, -out, Vector2(1.0, 2.1), 0.22 + 0.2 * t / flight, seed, 0.9 * fade, hue, 0.0)
		_wake(head - out * 0.8, -out, Vector2(0.8, 1.6), 0.5, seed + 0.5, 0.55 * fade, hue, 0.0)
		for j: int in 2:
			var born := fposmod(t * 3.2 + j * 0.5 + i * 0.13, 1.0)
			var back := head - out * speed * born * 0.09
			var side := _up * (0.5 * sin(seed * 9.0 + j * 2.3) + 0.6 * born) + _right * 0.4 * cos(seed * 5.0 + j)
			_spark(back + side * born * 0.5, out * speed * 0.35 + side * 2.0 - _up * 2.4 * born, (1.0 - born) * fade, fposmod(seed + j * 0.31, 1.0), hue, 0.0)


## 한 자리에서 차례로 솟는 불기둥 (회복 · 기도의 빛, 불탄 자리의 잔불)
func _pillar(center: Vector3, age: float, weight: float, hue: Color, fire: float, seed0: float) -> void:
	for i: int in 7:
		var seed := fposmod(0.618034 * i + 0.29 + seed0, 1.0)
		var k := (age - 0.3 * seed) / (0.42 + 0.28 * fposmod(i * 0.384, 1.0))
		if k <= 0.0 or k >= 1.0:
			continue
		var jet := sin(PI * sqrt(k))
		var rise := smoothstep(0.02, 0.73, k)
		var foot := center + (Vector3(cos(i * 2.4), 0.0, 0.62 * sin(i * 2.4)) * 1.1 + _up * 0.5 * rise) * weight
		var size := Vector2(1.9 + 0.6 * rise, (2.6 + 2.0 * fposmod(i * 0.847, 1.0)) * (0.45 + 0.6 * jet)) * weight
		_tongue(foot, size, 0.14 * sin(7.0 * k + i), 0.2 + 0.64 * k, seed, 0.72 * jet, hue, fire)
		_spray(foot, k, 2, seed * 31.0, weight * 1.1, _up * 1.6, hue, fire)


## 용사 둘레에서 계속 타오르는 기운 (함성 · 피의 갈망). 불혀마다 제 박자로 솟았다 꺼지기를 되풀이한다
func _aura(center: Vector3, age: float, radius: float, weight: float, hue: Color, fire: float, seed0: float) -> void:
	var swell := sin(PI * clampf(age, 0.0, 1.0))
	for i: int in 12:
		var seed := fposmod(0.618034 * i + seed0, 1.0)
		var k := fposmod(age * 2.3 + seed, 1.0)
		var a := TAU * i / 12.0 + seed0 * TAU
		var out := Vector3(cos(a), 0.0, sin(a))
		var jet := sin(PI * sqrt(k))
		var size := Vector2(1.7, (2.5 + 1.6 * seed) * (0.4 + 0.6 * jet)) * weight
		_tongue(center + out * radius, size, out.x * 0.3 + 0.1 * sin(9.0 * k + i), k * 0.8, seed, 0.8 * jet * swell, hue, fire)
		_spray(center + out * radius, k, 2, i * 7.7 + seed0, weight, _up * 2.2, hue, fire)


## 날아가는 머리 뒤로 지나온 길을 따라 불꽃과 불티가 남는다 (RaidSalvoFx._comet · _wake 와 같은 짜임).
func _comet(from: Vector3, to: Vector3, k: float, weight: float, arc: float, hue: Color, fire: float, seed: float) -> void:
	var p := _flight(from, to, k, arc)
	var heading := _flight(from, to, minf(1.0, k + 0.03), arc) - _flight(from, to, maxf(0.0, k - 0.03), arc)
	var force := smoothstep(0.0, 0.08, k)
	for j: int in range(6, 0, -1):
		var lag := 0.07 * j
		if k <= lag:
			continue
		var life := lag / 0.49
		var past := _flight(from, to, k - lag, arc)
		var back := past - _flight(from, to, minf(1.0, k - lag + 0.03), arc)
		_wake(past, back, Vector2(2.1, 3.0) * weight * (1.0 - 0.53 * life), life, seed + 0.38 * j, (1.0 - life) * force * 0.81, hue, fire)
	var along := Vector2(heading.dot(_right), heading.dot(_up))
	if along.length_squared() < 0.000001:
		along = Vector2.DOWN
	along = along.normalized()
	var tail := -(_right * along.x + _up * along.y)
	var size := Vector2(3.2, 6.4) * weight
	_quad(Kind.COMET, p + tail * size.y * 0.34, _right * tail.dot(_up) - _up * tail.dot(_right), tail, size, k, seed, force, hue, fire)
	var span := (to - from).length()
	for j: int in 10:
		var trail := fposmod(0.618 * j + seed, 1.0)
		var born := floorf(k * 5.0 - trail)
		var t := (born + trail) * 0.2
		if t <= 0.0 or t >= 1.0:
			continue
		var life := (k - t) * 5.0
		var start := _flight(from, to, t, arc)
		var spread := (_right * cos(2.4 * j + born) + _up * sin(2.4 * j + born)) * weight * (0.44 + 1.09 * trail)
		var shift := spread * (1.0 - exp(-2.4 * life))
		var velocity := (spread - shift) * 3.0 - _up * 1.9 * life + heading.normalized() * span * 0.05
		var light := smoothstep(0.0, 0.11, life) * (1.0 - smoothstep(0.45, 1.0, life)) * force
		_spark(start + shift - _up * 0.95 * life * life, velocity, light, trail, hue, fire)


func _flight(from: Vector3, to: Vector3, k: float, arc: float) -> Vector3:
	return from.lerp(to, k) + _up * arc * sin(PI * k)


## 꼬리 불꽃 하나: 밑동이 지나온 자리에 붙고 끝이 온 쪽으로 눕는다
func _wake(base: Vector3, back: Vector3, size: Vector2, k: float, seed: float, power: float, hue: Color, fire: float) -> void:
	var along := Vector2(back.dot(_right), back.dot(_up))
	if along.length_squared() < 0.000001:
		return
	along = along.normalized()
	var top := _right * along.x + _up * along.y
	_quad(Kind.TONGUE, base + top * size.y * 0.3, _right * along.y - _up * along.x, top, size, k, seed, power, hue, fire)


## 기본 공격의 적중: 맞은 쪽으로 쏠린 불혀 부채와 불티
func _hit(chest: Vector3, t: float, run: Dictionary, hue: Color, seed: float) -> void:
	var aim: Vector3 = run["aim"]
	var weight := float(run["weight"])
	var heavy := bool(run["heavy"])
	var toward := atan2(aim.dot(_right), aim.dot(_up) + 0.16)
	var tip: Vector3 = run["tip"]
	if t < 0.40 and tip.is_finite() and tip.distance_squared_to(chest) > 0.36:
		var chase := smoothstep(0.03, 0.40, t)
		_streak(tip.lerp(chest, chase), chest, 1.1 * weight, 0.20 + chase * 0.6, seed, 1.0 - chase, hue, 0.0)
	var fade := 1.0 - smoothstep(0.2, 0.9, t)
	var swell := sin(PI * sqrt(t))
	if heavy:
		_quad(Kind.SMOKE, chest + _up * 0.5 * t, _right, _up, Vector2(3.0, 2.6) * weight * (0.7 + 0.6 * t), t, seed, 0.7 * fade, hue, 0.0)
	var count := 6 if heavy else 4
	for i: int in count:
		var lean := toward + (i - (count - 1) * 0.5) * (0.5 if heavy else 0.62)
		_tongue(chest - _up * 0.3, Vector2(1.9, (2.6 + 0.9 * fposmod(i * 0.618 + seed, 1.0)) * swell) * weight, lean, t, seed + i * 0.31, fade, hue, 0.0)
	_spray(chest, t, 14 if heavy else 8, seed * 23.0, weight * 2.0, aim.normalized() * 2.6, hue, 0.0)


## 가벼운 불티는 공기 저항으로 감속하고, 무거운 조각은 긴 꼬리를 그리며 떨어진다 (RaidEmbers.spray 와 같은 식, 월드 단위).
func _spray(origin: Vector3, age: float, amount: int, seed: float, unit: float, drift: Vector3, hue: Color, fire: float) -> void:
	if age <= 0.0 or age >= 1.0:
		return
	for i: int in amount:
		var id := i + seed
		var mass := fposmod(id * 0.754877 + 0.19, 1.0)
		var k := (age - 0.23 * fposmod(id * 0.43864, 1.0)) / (0.39 + 0.37 * fposmod(id * 0.3153 + 0.46, 1.0))
		if k <= 0.0 or k >= 1.0:
			continue
		var turn := id * 2.39996 + mass * 0.84
		var push := 1.9 + 3.3 * mass
		var speed := _right * (cos(turn) * push) + _up * (0.56 * sin(turn) * push + 1.1 + 2.2 * fposmod(id * 0.176, 1.0)) + drift
		var drag := 3.8 - 1.8 * mass
		var curve := exp(-drag * k)
		var fall := 0.95 + 3.1 * mass
		var p := origin + (speed * (1.0 - curve) - _up * fall * k * k) * unit
		var v := (speed * drag * curve - _up * 2.0 * fall * k) * unit
		_spark(p, v, smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.36, 1.0, k)), mass, hue, fire)


## 불티 하나: 속도 방향으로 늘어난 가는 판 (머리가 앞)
func _spark(p: Vector3, v: Vector3, light: float, mass: float, hue: Color, fire: float) -> void:
	if light <= 0.01:
		return
	var along := Vector2(v.dot(_right), v.dot(_up))
	var pace := along.length()
	if pace < 0.0001:
		return
	along /= pace
	var head := _right * along.x + _up * along.y
	var length := 0.1 + minf(pace * 0.047, 0.52) * (0.54 + 0.62 * mass)
	_quad(Kind.SPARK, p - head * length * 0.5, _right * along.y - _up * along.x, head, Vector2(0.06 + 0.04 * mass, length), 0.0, mass, light, hue, fire)


## 밑동이 foot 에 놓이고 lean(라디안, + = 오른쪽)만큼 기운 불혀
func _tongue(foot: Vector3, size: Vector2, lean: float, k: float, seed: float, power: float, hue: Color, fire: float) -> void:
	var top := _up * cos(lean) + _right * sin(lean)
	_quad(Kind.TONGUE, foot + top * size.y * 0.41, _right * cos(lean) - _up * sin(lean), top, size, k, seed, power, hue, fire)


## a 에서 b 로 뻗는 칼날 줄기 (a 쪽에서 자라난다)
func _streak(a: Vector3, b: Vector3, width: float, k: float, seed: float, power: float, hue: Color, fire: float) -> void:
	var span := a - b
	var along := Vector2(span.dot(_right), span.dot(_up))
	var reach := along.length()
	if reach < 0.01:
		return
	along /= reach
	_quad(Kind.STREAK, (a + b) * 0.5, _right * along.y - _up * along.x, _right * along.x + _up * along.y, Vector2(width, reach), k, seed, power, hue, fire)


## side · top = 판의 가로 · 세로 방향 (카메라 평면의 단위 벡터)
## 먹으로 그릴 때(_ink): 불 종류는 INK_OFFSET 을 더해 먹 판이 되고, 빛줄기는 그리지 않으며, 불티는 날아가는 쪽으로 조금 늘어난 작은 먹방울이 된다
func _quad(kind: int, center: Vector3, side: Vector3, top: Vector3, size: Vector2, k: float, seed: float, power: float, hue: Color, fire: float) -> void:
	if _cursor >= CAP or power <= 0.004 or size.x <= 0.0 or size.y <= 0.0:
		return
	if _ink:
		if kind == Kind.RAY:
			return
		if kind == Kind.SPARK:
			kind = Kind.INK
			size = Vector2(size.y * 0.55 + 0.12, size.y * 0.8 + 0.16)
		elif kind <= Kind.SMOKE:
			kind += INK_OFFSET
	_mesh.set_instance_transform(_cursor, Transform3D(Basis(side * size.x, top * size.y, _fwd), center))
	_mesh.set_instance_color(_cursor, Color(hue.r, hue.g, hue.b, fire))
	_mesh.set_instance_custom_data(_cursor, Color(kind, k, seed, power))
	_cursor += 1
