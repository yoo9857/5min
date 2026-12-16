## 전투 중 자동 스킬을 돌린다 (용사 하나에 하나): 용사 · 무기의 열린 자동 스킬을 발동 조건대로 터뜨린다.
## attacks = 용사가 공격을 every 번 시작할 때마다 / cooldown = every 초마다 / low_hp = 체력이 every 비율 아래면 (hero_skills.low_hp_lock_sec 에 한 번).
## 효과는 skills.csv effect (HeroSkills 머리말). 터질 때 Events.hero_skill_fired → BattleFx 가 이름 · 빛을 보여 준다.
## 시간은 _process 의 delta 로만 센다 (일시정지 · 보급 창에서는 멈춘다).
class_name SkillRunner
extends Node

const TAG := "SkillRunner"
const FRENZY_STAT := "attack_interval"

var player: Player
var _runs: Array[Dictionary] = []
var _frenzy_left := 0.0
var _frenzy_mul := 1.0


## 용사에게 붙인다. skills = HeroSkills.of(...) 를 합친 것 (열린 자동 스킬만 쓴다)
func setup(p_player: Player, skills: Array[Dictionary]) -> void:
	player = p_player
	for s: Dictionary in skills:
		var def: Dictionary = s["def"]
		if str(def.get("kind", "")) != "auto" or not bool(s.get("open", false)):
			continue
		_runs.append({ "id": s["id"], "def": def, "level": int(s["level"]), "count": 0, "clock": 0.0, "lock": 0.0 })
	player.attacked.connect(_on_attacked)


func skill_count() -> int:
	return _runs.size()


func _on_attacked() -> void:
	for run: Dictionary in _runs:
		var def: Dictionary = run["def"]
		if str(def["trigger"]) != "attacks":
			continue
		run["count"] = int(run["count"]) + 1
		if int(run["count"]) >= int(def["every"]):
			run["count"] = 0
			fire(run)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.downed:
		return
	if _frenzy_left > 0.0:
		_frenzy_left -= delta
		if _frenzy_left <= 0.0:
			player.apply_modifier(FRENZY_STAT, "mul", 1.0 / _frenzy_mul)
	for run: Dictionary in _runs:
		var def: Dictionary = run["def"]
		match str(def["trigger"]):
			"cooldown":
				run["clock"] = float(run["clock"]) + delta
				if float(run["clock"]) >= float(def["every"]):
					run["clock"] = 0.0
					fire(run)
			"low_hp":
				run["lock"] = maxf(0.0, float(run["lock"]) - delta)
				if float(run["lock"]) <= 0.0 and player.hp <= float(player.stats["max_hp"]) * float(def["every"]):
					run["lock"] = float(GameDB.bal("hero_skills.low_hp_lock_sec", 20.0))
					fire(run)


## 스킬 하나를 터뜨린다 (테스트도 부른다)
func fire(run: Dictionary) -> void:
	var def: Dictionary = run["def"]
	var k := HeroSkills.scale(def, int(run["level"]))
	var value := float(def["value"]) * k
	var radius := float(def.get("radius", 0.0))
	var at := player.global_position
	match str(def["effect"]):
		"nova":
			_hurt_around(at, radius, float(player.stats["damage"]) * value)
		"strike":
			var target := _nearest(at, float(player.stats["attack_range"]) * 1.6)
			if target == null:
				return
			at = target.global_position
			_hurt_around(at, maxf(radius, 0.6), float(player.stats["damage"]) * value)
		"volley":
			player.fire_ring(roundi(value), str(run["id"]))
		"heal":
			player.heal(float(player.stats["max_hp"]) * value)
		"frost":
			for m: Monster in _monsters_in(at, radius):
				m.apply_slow(clampf(value, 0.0, 0.9), float(def.get("duration", 1.0)))
		"frenzy":
			if _frenzy_left <= 0.0:
				_frenzy_mul = clampf(1.0 - value, 0.2, 1.0)
				player.apply_modifier(FRENZY_STAT, "mul", _frenzy_mul)
			_frenzy_left = float(def.get("duration", 3.0))
		_:
			GameLog.warn_once("skill:" + str(run["id"]), TAG, "모르는 스킬 효과 '%s'" % str(def["effect"]))
			return
	Events.hero_skill_fired.emit(str(run["id"]), at, radius)


func _hurt_around(at: Vector3, radius: float, amount: float) -> void:
	for m: Monster in _monsters_in(at, radius):
		m.take_damage(amount, player, true)


func _monsters_in(at: Vector3, radius: float) -> Array[Monster]:
	var out: Array[Monster] = []
	var r2 := radius * radius
	for node: Node in get_tree().get_nodes_in_group("monsters"):
		var m := node as Monster
		if m != null and m.is_alive() and at.distance_squared_to(m.global_position) <= r2:
			out.append(m)
	return out


func _nearest(at: Vector3, max_range: float) -> Monster:
	var best: Monster = null
	var best_d := max_range * max_range
	for node: Node in get_tree().get_nodes_in_group("monsters"):
		var m := node as Monster
		if m == null or not m.is_alive():
			continue
		var d := at.distance_squared_to(m.global_position)
		if d <= best_d:
			best_d = d
			best = m
	return best
