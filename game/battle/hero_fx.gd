## 용사 기술의 장면. 기술마다 무엇이 언제 일어나는지는 data/config/skill_fx.json 이 정한다: cast(터지는 순간) · pulse(뒤따르는 타격) ·
## main(결정타)에 겹칠 조각들. 기체 조각은 StrikeParts, 땅에서 솟는 얼음 · 바위 · 덩굴 · 공허 결정은 SkillMatter, 갈라진 땅은 FoeScars 가 그린다.
## 기본 공격의 적중 · 처치 · 둘레 사격도 같은 판 묶음(SkillPlasma)을 쓴다. 피해와 판정 시각은 SkillRunner 가 정하고 여기서는 관여하지 않는다.
extends "res://game/battle/strike_scene.gd"

const SPIRITS := preload("res://game/battle/skill_spirit.gd")
const DUSK := preload("res://game/battle/skill_dusk.gd")
const SPEC_PATH := "res://data/config/skill_fx.json"
enum { GATHER = 110 }

var spirits := SPIRITS.new()
var dusk := DUSK.new()
## 보스전인가 (BattleFx.raid_dragon). 수호령은 작고 옅게, 바뀐 땅과 어두워지는 빛은 약하게 해서 예고선을 살린다
var duel := false:
	set(value):
		duel = value
		spirits.veil = Vector2(float(_light.get("duel_size", 1.0)), float(_light.get("duel_power", 1.0))) if value else Vector2.ONE
		beds.veil = float(_light.get("duel_bed", 1.0)) if value else 1.0
var _light: Dictionary = {}
var _fates: Dictionary = {}
## 이번 프레임에 속성으로 쓰러진 마물 수 (한꺼번에 쓰러지면 몇 마리만 흩어진다)
var _fell := 0
var _skills: Dictionary = {}
var _gather: Dictionary = {}
var _stomp: Dictionary = {}


func _init() -> void:
	var read := JsonIO.read(SPEC_PATH)
	if not (read["data"] is Dictionary):
		GameLog.error("HeroFx", "용사 기술 효과 읽기 실패: %s" % read.get("error", ""))
		return
	var spec: Dictionary = read["data"]
	_gather = spec.get("gather", {})
	_skills = spec.get("skills", {})
	_light = spec.get("light", {})
	_stomp = spec.get("stomp", {})
	for step: String in ["step", "heavy"]:
		read_tones(_stomp.get(step, []))
	_fates = spec.get("fates", {})
	for fate: String in _fates:
		if not _fates[fate] is Dictionary:
			continue
		read_tones((_fates[fate] as Dictionary).get("parts", []))
	for id: String in _skills:
		var def: Dictionary = _skills[id]
		for moment: String in ["cast", "pulse", "main"]:
			read_tones(def.get(moment, []))


func setup(root: Node3D) -> void:
	super(root)
	spirits.setup(root)
	dusk.setup(root, _light)


func clear() -> void:
	super()
	spirits.clear()
	dusk.clear()


func tick(delta: float, cam: Camera3D, hero: Player) -> void:
	super(delta, cam, hero)
	spirits.tick(delta, _right, _up)
	dusk.tick(delta)
	_fell = 0


## 리허설 (BattleFx.rehearse): 수호령 · 어두워지는 빛 · 솟는 물체를 한 번씩 그려 셰이더를 미리 준비한다
func rehearse(at: Vector3) -> void:
	spirits.call_up({ "look": "lion", "sec": 0.3 }, at, Color.WHITE, null, at, 0.1)
	matter.add(at, { "hold": 0.1 }, Color.WHITE, 1.0, 0.0, 0.0)
	beds.lay(at, "ice", 1.0, 0.1, Color.WHITE)
	dusk.fall(at, 2.0, Color.WHITE, 0.3, 0.05, 0.1)
	dusk.wash(at, 2.0, Color.WHITE, 0.3)
	dusk.rested()


## 전장이 어두워진다: 준비(sec)하는 동안 어두워지고 결정타까지 머문다
func darken(id: String, at: Vector3, radius: float, hue: Color, sec: float) -> void:
	var amount := float(spec_of(id).get("dusk", 0.0)) * (float(_light.get("duel_dusk", 1.0)) if duel else 1.0)
	if amount > 0.0:
		var plan := SkillRunner.plan(id)
		var wait := float(plan[SkillRunner.main_pulse(id)][0]) if not plan.is_empty() else 0.0
		dusk.fall(at, radius, hue, amount, sec, float(spec_of(id).get("held", wait)))


## 시간표가 없는 기술(포효 · 회복)이 수호령이 나서는 순간까지 기다리는 초
func held(id: String) -> float:
	return float(spec_of(id).get("held", 0.0)) if SkillRunner.plan(id).size() <= 1 else 0.0


## 결정타의 빛이 땅과 마물을 물들인다. 시간표가 없는 기술(포효 · 회복)은 held 초 뒤 수호령이 나서는 순간에
func wash(id: String, at: Vector3, radius: float, hue: Color) -> void:
	var amount := float(spec_of(id).get("glow", 0.0))
	if amount > 0.0:
		dusk.wash(at, radius, hue, amount, held(id))


## 속성으로 쓰러진 마물이 흩어지는 조각 (fates). 한 프레임에 per_frame 마리까지
func fell(fate: StringName, at: Vector3, height: float, push: Vector3) -> void:
	var def: Dictionary = _fates.get(str(fate), {})
	if def.is_empty() or _fell >= int(_fates.get("per_frame", 6)) or _runs.size() > int(_fates.get("busy", 10)):
		return
	_fell += 1
	var scene: Array[Dictionary] = []
	var life := 0.05
	for part: Dictionary in def.get("parts", []):
		var piece := part.duplicate()
		for key: String in ["wide", "tall", "size", "unit", "radius", "span", "weight"]:
			if piece.has(key):
				piece[key] = float(piece[key]) * height
		scene.append(piece)
		life = maxf(life, float(piece.get("lag", 0.0)) + float(piece.get("sec", 0.4)))
	_start(STRIKE, at, life, Color.html(str(def.get("hue", "#ffffff"))), float(def.get("fire", 0.0)),
			{ "def": { "lift": height * 0.42, "parts": scene }, "way": push.normalized() if push.length_squared() > 0.01 else Vector3.RIGHT })


## 용사가 앞발을 구른 자리의 땅 (stomp). 눈밭에서는 흙 대신 눈가루가 인다
func stomp(foot: Vector3, way: Vector3, heavy: bool, snow: bool) -> void:
	var parts: Array = _stomp.get("heavy" if heavy else "step", [])
	if snow:
		parts = parts.map(func(part: Dictionary) -> Dictionary: return part.merged({ "tone": Color.html(str(_stomp.get("snow", "#eaf4fc"))) }, true))
	stage(parts, _stomp, foot, float(_stomp.get("radius", 1.0)), Color.WHITE, foot, 0.0, way, null)


func spec_of(id: String) -> Dictionary:
	return _skills.get(id, {})


## 시전 준비: 둘레의 빛이 무기 끝으로 모여든다 (sec = 터지기까지)
func charge(hero: Player, hue: Color, sec: float) -> void:
	if hero != null and sec > 0.0 and not _gather.is_empty():
		_start(GATHER, hero.global_position, sec, hue, 0.0, { "follow": hero })


## 기술이 터진 순간. at = 판정 중심(발밑), tip = 용사의 무기 끝, lead = 첫 타격이 떨어지기까지의 시간 (그동안 불덩이 · 유성이 날아간다)
func cast(id: String, at: Vector3, radius: float, hue: Color, hero: Player, tip: Vector3, lead: float) -> void:
	_play(id, "cast", at, radius, hue, hero, tip, lead)


## 뒤따르는 타격 (둘째부터, 또는 늦게 떨어지는 첫 타격). main = 그 기술의 결정타
func pulse(id: String, at: Vector3, radius: float, hue: Color, hero: Player, main: bool) -> void:
	_play(id, "main" if main and spec_of(id).has("main") else "pulse", at, radius, hue, hero, at, 0.0)


func _play(id: String, moment: String, at: Vector3, radius: float, hue: Color, hero: Player, tip: Vector3, lead: float) -> void:
	var def := spec_of(id)
	var way := at - hero.global_position if hero != null and hero.is_inside_tree() else Vector3.ZERO
	if way.length_squared() < 0.04:
		way = tip - at
	way.y = 0.0
	stage(def.get(moment, []), def, at, radius, hue, tip, lead, way.normalized(), hero if bool(def.get("follow", false)) else null)


func _call_up(part: Dictionary, at: Vector3, tone: Color, follow: Node3D, tip: Vector3, lead: float, fire: float) -> void:
	spirits.call_up(part, at, tone, follow, tip, lead, fire)


func _draw(run: Dictionary, t: float) -> void:
	if int(run["recipe"]) == GATHER:
		_draw_gather(run, t)
	else:
		super(run, t)


func _draw_gather(run: Dictionary, t: float) -> void:
	_ink = false
	if not is_instance_valid(run["follow"]):
		return
	var hero := run["follow"] as Player
	if not hero.is_visible_in_tree():
		return
	var hue: Color = run["hue"]
	var seed0 := float(run["seed"])
	var hand := hero.cast_origin()
	var size := float(_gather.get("size", 1.0))
	var charge_now := smoothstep(0.0, 0.8, t) * (1.0 - smoothstep(0.92, 1.0, t))
	for i: int in int(_gather.get("n", 16)):
		var seed := fposmod(i * 0.618034 + seed0, 1.0)
		var k := clampf((t - 0.5 * fposmod(i * 0.754877 + seed0, 1.0)) / 0.5, 0.0, 1.0)
		if k <= 0.0 or k >= 1.0:
			continue
		var a := i * 2.39996 + seed0 * TAU
		var out := _right * cos(a) + _up * sin(a)
		var swirl := (_up * cos(a) - _right * sin(a)) * sin(PI * k) * 0.6
		var far := size * (1.6 + 1.5 * seed) * (1.0 - k * k)
		_spark(hand + out * far + swirl * size, (-out * (6.0 + 6.0 * k) + swirl * 4.0) * size, smoothstep(0.0, 0.2, k), seed, hue, 0.0)
	for i: int in 3:
		_tongue(hand - _up * 0.35 * size, Vector2(0.9, 1.5) * size * (0.3 + 0.8 * charge_now), (i - 1) * 0.9, 0.25 + 0.2 * t, fposmod(seed0 + i * 0.37, 1.0), 0.8 * charge_now, hue, 0.0)
