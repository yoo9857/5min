## 전투 중 자동 스킬을 돌린다 (용사 하나에 하나): 용사 · 무기의 열린 자동 스킬을 발동 조건대로 터뜨린다.
## attacks = 공격 every 번 분량의 시간(지금 공격 간격 × every)만큼 충전되면 준비되고 그다음 공격에 터진다 — 적이 멀어 공격하지 않아도 충전은 멈추지 않는다
## (예전엔 공격 횟수를 세서 적이 없으면 타이머가 멈췄다). 충전은 비율(0~1)로 쌓아 광폭 등으로 공격 간격이 바뀌어도 진행도가 줄지 않는다.
## 계속 싸우면 every 번째 공격마다와 같다 / cooldown = every 초마다 (일격 스킬은 표적이 없으면 준비된 채 기다렸다가 표적이 생기면 터진다) /
## low_hp = 체력이 every 비율 아래면 (hero_skills.low_hp_lock_sec 에 한 번).
## 효과는 skills.csv effect (HeroSkills 머리말). 터질 때 Events.hero_skill_fired → BattleFx 가 이름 · 빛을 보여 준다.
## 레이드에서는 마지막 타격과 같은 시각에 처리하도록 전투 시계가 직접 advance를 호출한다.
## 피해 · 둔화 스킬은 balance hero_skills.pulses 의 시간표대로 여러 번 나눠 때린다 (총 피해는 같다). 둘째 타격부터는 Events.hero_skill_pulsed.
## 공명 필살기: 용사와 무기가 같은 자동 스킬을 가지면 둘을 하나로 합친다 — 같은 순간 두 번 터져 피해 · 연출 · 소리가 겹치던 것을
## 한 번에 hero_skills.resonance.power 배 위력 · reach 배 범위로 (총 피해는 같다: 용사 몫 1 + 무기 몫 weapon_power). 강화 단계는 둘 중 높은 쪽.
class_name SkillRunner
extends Node

const STYLE := preload("res://game/battle/skill_style.gd")
const WINDUP := 0.28
const TAG := "SkillRunner"
## 결정타 전의 타격이 마물을 중심으로 끌어당기는 기술 (그림만, 판정 자리는 그대로)
const PULLING := "void_burst"

var player: Player
var _runs: Array[Dictionary] = []
var _frenzy_left := 0.0
var _frenzy_mul := 1.0
## 아직 떨어지지 않은 뒤따르는 타격 · 둘레 사격의 남은 발 (advance 가 시간이 되면 처리한다)
var _pulses: Array[Dictionary] = []


## 출전 용사에게 최종 능력치(HeroLoadout.stats, 로비 화면과 같은 값)와 자동 스킬을 붙인다 (전투 시작 때 한 번, 부르는 쪽이 add_child)
static func equip(hero: Player, class_id: String, weapon_id: String) -> SkillRunner:
	var final := HeroLoadout.stats(class_id, weapon_id)
	for stat: String in final:
		if hero.stats.has(stat):
			hero.apply_modifier(stat, "add", float(final[stat]) - float(hero.stats[stat]))
	var runner := SkillRunner.new()
	runner.setup(hero, HeroLoadout.skills_of(class_id, weapon_id))
	return runner


## 용사에게 붙인다. skills = HeroSkills.of(...) 를 합친 것 (열린 자동 스킬만 쓴다)
func setup(p_player: Player, skills: Array[Dictionary]) -> void:
	player = p_player
	for s: Dictionary in skills:
		var def: Dictionary = s["def"]
		if str(def.get("kind", "")) != "auto" or not bool(s.get("open", false)):
			continue
		var from := str(s.get("from", "character"))
		var twin := _runs.filter(func(r: Dictionary) -> bool: return r["id"] == s["id"])
		if not twin.is_empty():
			if str(twin[0]["from"]) != from:
				twin[0]["resonance"] = true
				twin[0]["level"] = maxi(int(twin[0]["level"]), int(s["level"]))
			continue
		_runs.append({ "id": s["id"], "def": def, "level": int(s["level"]), "charge": 0.0, "clock": 0.0, "lock": 0.0,
				"from": from, "weapon": str(s.get("weapon", "")), "resonance": false })
	player.attacked.connect(_on_attacked)


## 이 판에 쓰는 자동 기술 id (리허설이 기술 그림을 미리 한 번 띄운다)
func skill_ids() -> Array[String]:
	var ids: Array[String] = []
	for run: Dictionary in _runs:
		ids.append(str(run["id"]))
	return ids


func skill_count() -> int:
	return _runs.size()


func _ready() -> void:
	add_to_group("skill_runners")


## 용사와 무기가 같은 스킬이라 공명 필살기가 된 스킬인가
func is_resonant(id: String) -> bool:
	return _runs.any(func(r: Dictionary) -> bool: return r["id"] == id and bool(r.get("resonance", false)))


## 그 스킬이 이 판에서 쓰는 강화 단계 (공명이면 용사 · 무기 중 높은 쪽), 없으면 -1
func run_level(id: String) -> int:
	for run: Dictionary in _runs:
		if run["id"] == id:
			return int(run["level"])
	return -1


## 이 판의 스킬 러너 중 하나라도 이 스킬을 공명 필살기로 돌리는가 (Events.hero_skill_fired 를 듣는 쪽 — BattleFx 의 금빛 연출 · Sfx 의 공명음)
static func resonant_in(tree: SceneTree, id: String) -> bool:
	return ResonanceCheck.firing(tree, id)


## 자동 스킬마다 [id, 다음 발동까지 남은 초, 한 바퀴 초, 출처 "character" | "weapon", 공명인가, 무기 id, 발동 조건] (HUD 스킬 타이머).
## 공격 횟수 스킬은 터질 수 있는 충전(_ready_at)까지 남은 시간 (0 = 다음 공격에 터짐), 체력 조건 스킬은 다시 쓸 수 있을 때까지의 잠금 시간
## (0 = 체력이 낮아지기를 기다림)
func timers() -> Array[Array]:
	var out: Array[Array] = []
	if player == null or not is_instance_valid(player):
		return out
	for run: Dictionary in _runs:
		var def: Dictionary = run["def"]
		var every := float(def["every"])
		var remain := float(run.get("lock", 0.0))
		var total := float(GameDB.bal("hero_skills.low_hp_lock_sec", 20.0))
		match str(def["trigger"]):
			"attacks":
				total = _ready_at(def) * _period(def)
				remain = maxf(0.0, _ready_at(def) - float(run.get("charge", 0.0))) * _period(def)
			"cooldown":
				remain = maxf(0.0, every - float(run.get("clock", 0.0)))
				total = every
		out.append([str(run["id"]), remain, total, str(run.get("from", "character")), bool(run.get("resonance", false)), str(run.get("weapon", "")),
				str(def["trigger"])])
	return out


## 스킬이 나눠 때리는 시간표 [[지연 초, 피해 몫], …] (없으면 한 번에)
static func plan(id: String) -> Array:
	var steps: Variant = (GameDB.bal("hero_skills.pulses", {}) as Dictionary).get(id)
	return steps if steps is Array and not (steps as Array).is_empty() else [[0.0, 1.0]]


## 시간표에서 몫이 가장 큰 타격 = 결정타 (같으면 뒤의 것)
static func main_pulse(id: String) -> int:
	var steps := plan(id)
	var best := 0
	for i: int in steps.size():
		if float(steps[i][1]) >= float(steps[best][1]):
			best = i
	return best


## 첫 타격이 떨어지기까지의 시간 (불덩이 · 유성이 날아가는 동안, 0 = 바로)
static func lead(id: String) -> float:
	return maxf(0.0, float(plan(id)[0][0]))


## 스킬의 무게 0~1 (화면 흔들림 · 적이 밀리는 정도)
static func weight(id: String) -> float:
	return clampf(float((GameDB.bal("hero_skills.weight", {}) as Dictionary).get(id, 0.5)), 0.0, 1.0)


## 공격 한 번: 충전이 _ready_at 에 이른 공격 횟수 스킬을 터뜨린다
func _on_attacked() -> void:
	for run: Dictionary in _runs:
		var def: Dictionary = run["def"]
		if str(def["trigger"]) != "attacks" or float(run.get("charge", 0.0)) < _ready_at(def):
			continue
		if fire(run):
			run["charge"] = 0.0
			run["primed"] = false


## 터질 수 있는 충전 비율: 반 공격 간격 여유를 둬 계속 싸울 때 every 번째 공격에 맞춘다 (every - 1 번째는 아직)
static func _ready_at(def: Dictionary) -> float:
	return 1.0 - 0.5 / maxf(1.0, float(def["every"]))


## 공격 횟수 스킬의 충전 시간 (초) = every × 지금 공격 간격 (광폭 등으로 빨라지면 같이 빨라진다)
func _period(def: Dictionary) -> float:
	return float(def["every"]) * _interval()


func _interval() -> float:
	return maxf(0.05, player.attack_interval())


## 다음 공격 또는 재사용 대기시간 직전에만 준비 동작을 보인다. 발동과 피해 판정은 기존 시각을 따른다.
func prepare(id: String, remaining: float) -> void:
	if player == null or player.downed or not STYLE.CAST.has(id):
		return
	var aim := Vector2.ZERO
	if GameDB.skills[id]["effect"] == "strike":
		var target := _nearest(player.global_position, float(player.stats["attack_range"]) * 1.6)
		if target == null:
			return
		var to := target.global_position - player.global_position
		aim = Vector2(to.x, to.z)
	Events.hero_skill_charging.emit(id, remaining)
	player.cast_prepare(STYLE.color_of(id), remaining, aim)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.downed:
		return
	if _frenzy_left > 0.0:
		_frenzy_left -= delta
		if _frenzy_left <= 0.0:
			player.attack_speed_mul = 1.0
	var due := 0
	while due < _pulses.size():
		var pulse := _pulses[due]
		pulse["left"] = float(pulse["left"]) - delta
		if float(pulse["left"]) > 0.0:
			due += 1
			continue
		_pulses.remove_at(due)
		_land(pulse)
	var tick := delta * float(player.stats.get("skill_rate", 1.0))
	for run: Dictionary in _runs:
		var def: Dictionary = run["def"]
		match str(def["trigger"]):
			"attacks":
				var period := _period(def)
				run["charge"] = minf(1.0, float(run.get("charge", 0.0)) + tick / period)
				var attack_due := float(run["charge"]) + maxf(0.0, player._attack_cd) / period >= _ready_at(def)
				if attack_due and player._attack_cd > 0.0 and player._attack_cd <= WINDUP and not run.get("primed", false):
					run["primed"] = true
					if player._nearest_monster(player.stats["attack_range"]) != null:
						prepare(run["id"], player._attack_cd)
			"cooldown":
				var left := float(def["every"]) - float(run["clock"])
				if left > WINDUP and left - tick <= WINDUP and left > tick:
					prepare(run["id"], left - tick)
				run["clock"] = minf(float(run["clock"]) + tick, float(def["every"]))
				if float(run["clock"]) >= float(def["every"]) and fire(run):
					run["clock"] = 0.0
			"low_hp":
				run["lock"] = maxf(0.0, float(run["lock"]) - delta)
				if float(run["lock"]) <= 0.0 and player.hp <= float(player.stats["max_hp"]) * float(def["every"]):
					run["lock"] = float(GameDB.bal("hero_skills.low_hp_lock_sec", 20.0))
					fire(run)


## 스킬 하나를 터뜨린다 (테스트도 부른다). 일격인데 표적이 없거나 모르는 효과면 아무것도 하지 않고 false (부르는 쪽이 충전을 그대로 둔다)
func fire(run: Dictionary) -> bool:
	var def: Dictionary = run["def"]
	var k := HeroSkills.scale(def, int(run["level"]))
	var twin: Dictionary = GameDB.bal("hero_skills.resonance", {}) if bool(run.get("resonance", false)) else {}
	var power := HeroSkills.power_of(def, str(run.get("from", "character")), bool(run.get("resonance", false)))
	var value := float(def["value"]) * k * (1.0 if str(def["effect"]) in ["frost", "frenzy"] else power)
	var radius := float(def.get("radius", 0.0)) * float(twin.get("reach", 1.0))
	var at := player.global_position
	var hue := STYLE.color_of(run["id"])
	match str(def["effect"]):
		"nova":
			_schedule(str(run["id"]), at, radius, float(player.stats["damage"]) * value, hue)
		"strike":
			var target := _nearest(at, float(player.stats["attack_range"]) * 1.6)
			if target == null:
				return false
			at = target.global_position
			_schedule(str(run["id"]), at, maxf(radius, 0.6), float(player.stats["damage"]) * value, hue)
		"volley":
			_volley(str(run["id"]), roundi(value))
		"heal":
			player.heal(float(player.stats["max_hp"]) * value)
		"frost":
			_schedule(str(run["id"]), at, radius, 0.0, hue, Vector2(clampf(value, 0.0, 0.9), float(def.get("duration", 1.0)) * power))
		"frenzy":
			if _frenzy_left <= 0.0:
				_frenzy_mul = clampf(1.0 - value, 0.2, 1.0)
				player.attack_speed_mul = _frenzy_mul
			_frenzy_left = float(def.get("duration", 3.0)) * power
		_:
			GameLog.warn_once("skill:" + str(run["id"]), TAG, "모르는 스킬 효과 '%s'" % str(def["effect"]))
			return false
	Events.hero_skill_fired.emit(str(run["id"]), at, radius)
	return true


## 시간표의 첫 타격은 바로 (지연이 있으면 그때), 나머지는 _pulses 에 넣어 둔다. slow = (둔화 비율, 초) — 피해 대신 그 시각마다 둔화를 건다
func _schedule(id: String, at: Vector3, radius: float, amount: float, hue: Color, slow := Vector2.ZERO) -> void:
	var steps := plan(id)
	var main := main_pulse(id)
	for i: int in steps.size():
		var pulse := { "id": id, "left": float(steps[i][0]), "at": at, "radius": radius, "amount": amount * float(steps[i][1]),
				"hue": hue, "main": i == main, "first": i == 0 and float(steps[i][0]) <= 0.0, "slow": slow }
		if bool(pulse["first"]):
			_land(pulse)
		else:
			_pulses.append(pulse)


## 둘레 사격: 한 번에 다 쏘지 않고 volley_gap_sec 간격으로 한 발씩 돌려 쏜다 (발 수는 같다)
func _volley(id: String, count: int) -> void:
	var gap := float(GameDB.bal("hero_skills.volley_gap_sec", 0.0))
	Events.hero_volley_fired.emit(id, player.global_position, count, maxf(0.0, gap),
			float(player.stats["projectile_speed"]), float(player.stats["attack_range"]) * 1.2)
	if gap <= 0.0 or count <= 1:
		player.fire_ring(count, id)
		return
	var volley := {}
	player.fire_shot(0.0, id, volley)
	for i: int in range(1, count):
		_pulses.append({ "id": id, "left": gap * i, "shot": TAU * i / count, "volley": volley })


## 타격 하나: 결정타는 치명타 숫자와 무게만큼 큰 넉백, 나머지는 가볍게.
func _land(pulse: Dictionary) -> void:
	var id := str(pulse["id"])
	if pulse.has("shot"):
		player.fire_shot(float(pulse["shot"]), id, pulse["volley"])
		return
	var at: Vector3 = pulse["at"]
	var radius := float(pulse["radius"])
	var hue: Color = pulse["hue"]
	var main := bool(pulse["main"])
	var slow: Vector2 = pulse["slow"]
	var push := lerpf(0.9, 2.0, weight(id)) if main else (-1.0 if id == PULLING else 0.6)
	var fate := STYLE.fate_of(id)
	for m: Monster in _monsters_in(at, radius):
		if slow.x > 0.0:
			m.apply_slow(minf(slow.x * m.match_up(Affinity.skill_element(id), ""), UpgradeSystem.MAX_SLOW), slow.y)
			m.react_frost(at, hue)
		else:
			m.take_damage(float(pulse["amount"]), player, main, hue, at, push, fate, m.match_up(Affinity.skill_element(id), ""))
	if not bool(pulse["first"]):
		Events.hero_skill_pulsed.emit(id, at, radius, main)


func _monsters_in(at: Vector3, radius: float) -> Array[Monster]:
	return Foes.within(get_tree(), at, radius)


func _nearest(at: Vector3, max_range: float) -> Monster:
	return Foes.nearest(get_tree(), at, max_range)
