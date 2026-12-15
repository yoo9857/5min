## 용사별 자동 스킬의 조건과 효과를 분리한다. 표시 수치는 SkillRunner.fire의 강화 배율과 상한을 따른다.
extends RefCounted

const PASSIVE := {
	"max_hp": "collection.health", "damage": "tower.stat.damage", "attack_interval": "collection.interval",
	"attack_range": "tower.stat.range", "move_speed": "collection.speed", "projectile_count": "collection.shots",
	"pierce": "collection.pierce",
}


static func lines(skill: Dictionary) -> Array[String]:
	var data: Dictionary = skill["def"]
	var level := int(skill["level"])
	var value := float(data["value"]) * HeroSkills.scale(data, level)
	var every := float(data["every"])
	var fallback := HeroSkills.skill_desc(str(skill["id"]))
	var when := ""
	match str(data["trigger"]):
		"always":
			when = T.t("collection.always")
		"attacks":
			when = T.t("collection.on.attacks", [int(every)])
		"cooldown":
			when = T.t("collection.on.cooldown", [_number(every)])
		"low_hp":
			var lock := float(GameDB.bal("hero_skills.low_hp_lock_sec", 20.0))
			when = T.t("collection.on.low_hp", [_percent(every), _number(lock)])
	var effect := fallback
	var key := "collection.fx." + str(data["effect"])
	match str(data["effect"]):
		"stat":
			for mod: Dictionary in HeroSkills.passive_mods(data, level):
				if PASSIVE.has(mod["stat"]):
					var mul: bool = mod["op"] == "mul"
					var delta := float(mod["value"]) - (1.0 if mul else 0.0)
					var amount := _percent(delta) if mul else _number(delta)
					effect = T.t(str(PASSIVE[mod["stat"]])) + (" +" if delta >= 0 else " ") + amount
					break
		"nova", "strike", "heal":
			effect = T.t(key, [_percent(value)])
		"volley":
			effect = T.t(key, [roundi(value)])
		"frost", "frenzy":
			var cap := 0.9 if data["effect"] == "frost" else 0.8
			effect = T.t(key, [_percent(clampf(value, 0.0, cap)), _number(float(data["duration"]))])
	return [when, effect]


static func _percent(value: float) -> String:
	return _number(value * 100.0) + "%"


static func _number(value: float) -> String:
	return String.num(value, 2).trim_suffix(".0")
