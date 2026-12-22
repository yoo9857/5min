## 용사별 자동 스킬의 조건과 효과를 분리한다. 표시 수치는 SkillRunner.fire의 강화 배율과 상한을 따른다.
## 공명 필살기면 twin = balance hero_skills.resonance: 피해 · 회복 · 발 수는 power 배, 둔화 · 광폭은 세기 대신 지속 시간이 power 배 (fire 와 같다)
extends RefCounted

const PASSIVE := {
	"max_hp": "collection.health", "damage": "tower.stat.damage", "attack_interval": "collection.interval",
	"attack_range": "tower.stat.range", "move_speed": "collection.speed", "projectile_count": "collection.shots",
	"pierce": "collection.pierce", "crit_chance": "collection.crit", "guard": "collection.guard", "skill_rate": "collection.skill_rate",
	"projectile_speed": "collection.shot_speed",
}
## 확률 · 비율이라 더하기여도 % 로 보이는 능력치
const RATIO_STATS: Array[String] = ["crit_chance", "guard"]


static func lines(skill: Dictionary, twin := {}) -> Array[String]:
	var data: Dictionary = skill["def"]
	var level := int(skill["level"])
	var power := float(twin.get("power", 1.0))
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
			var resonant := not twin.is_empty()
			var mods := HeroSkills.resonant_passive(data, level) if resonant else HeroSkills.passive_mods(data, level)
			var bonus := HeroSkills.resonance_bonus(data).size() if resonant else 0
			var parts := PackedStringArray()
			for i: int in mods.size() - bonus:
				parts.append(_stat_text(mods[i]))
			effect = " · ".join(parts)
			if bonus > 0:
				var extra := PackedStringArray()
				for i: int in range(mods.size() - bonus, mods.size()):
					extra.append(_stat_text(mods[i]))
				effect += "\n" + T.t("collection.resonance_bonus", [" · ".join(extra)])
		"nova", "strike", "heal":
			effect = T.t(key, [_percent(value * power)])
		"volley":
			effect = T.t(key, [roundi(value * power)])
		"frost", "frenzy":
			var cap := 0.9 if data["effect"] == "frost" else 0.8
			effect = T.t(key, [_percent(clampf(value, 0.0, cap)), _number(float(data["duration"]) * power)])
	return [when, effect]


static func _percent(value: float) -> String:
	return _number(value * 100.0) + "%"


static func _number(value: float) -> String:
	return String.num(value, 2).trim_suffix(".0")


## 보정 한 줄 글자: "공격력 +12%" · "사거리 +0.6" · "치명타 확률 +10%" (투사체 · 관통은 정수)
static func _stat_text(mod: Dictionary) -> String:
	var stat := str(mod["stat"])
	var mul: bool = mod["op"] == "mul"
	var delta := float(mod["value"]) - (1.0 if mul else 0.0)
	if stat in ["projectile_count", "pierce"]:
		delta = roundf(delta)
	var amount := _percent(delta) if mul or stat in RATIO_STATS else _number(delta)
	return T.t(str(PASSIVE.get(stat, stat))) + (" +" if delta >= 0 else " ") + amount

