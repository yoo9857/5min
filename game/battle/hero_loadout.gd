## 출전 용사의 강화 · 스킬을 전투 용사에게 붙인다 (전투 시작 때 한 번):
## 용사 강화 능력치 → 무기 강화 능력치 → 용사 · 무기 패시브 (모두 강화 단계 반영) → 자동 스킬은 SkillRunner 로.
## 무기 자체의 mods 는 battle 이 먼저 HeroWeapons.apply 로 붙인다.
class_name HeroLoadout
extends RefCounted


## 붙이고 SkillRunner 를 돌려준다 (부르는 쪽이 add_child)
static func apply(player: Player, class_id: String, weapon_id: String) -> SkillRunner:
	var hero_level := Profile.enhance_level("character", class_id)
	var weapon_level := Profile.enhance_level("weapon", weapon_id)
	var mods: Array[Dictionary] = []
	mods.append_array(HeroSkills.level_mods("character", hero_level))
	mods.append_array(HeroSkills.level_mods("weapon", weapon_level))
	var skills := skills_of(class_id, weapon_id)
	for s: Dictionary in skills:
		var def: Dictionary = s["def"]
		if str(def.get("kind", "")) == "passive":
			mods.append_array(HeroSkills.passive_mods(def, int(s["level"])))
	for m: Dictionary in mods:
		player.apply_modifier(str(m["stat"]), str(m["op"]), float(m["value"]))
	var runner := SkillRunner.new()
	runner.setup(player, skills)
	return runner


## 전투에 들고 가는 최종 능력치 (전투 용사와 같은 순서: 기본 → 무기 → 강화 → 패시브). 화면 표시용 — 노드 없이 계산
static func stats(class_id: String, weapon_id: String) -> Dictionary:
	var out := HeroWeapons.base_stats(GameDB.classes.get(class_id, {}))
	var mods: Array[Dictionary] = []
	mods.append_array(HeroWeapons.mods(GameDB.weapons.get(weapon_id, {})))
	mods.append_array(HeroSkills.level_mods("character", Profile.enhance_level("character", class_id)))
	mods.append_array(HeroSkills.level_mods("weapon", Profile.enhance_level("weapon", weapon_id)))
	for s: Dictionary in skills_of(class_id, weapon_id):
		if str((s["def"] as Dictionary).get("kind", "")) == "passive":
			mods.append_array(HeroSkills.passive_mods(s["def"], int(s["level"])))
	for m: Dictionary in mods:
		var stat := str(m["stat"])
		if out.has(stat):
			out[stat] = float(out[stat]) * float(m["value"]) if str(m["op"]) == "mul" else float(out[stat]) + float(m["value"])
	out["attack_interval"] = maxf(0.08, float(out["attack_interval"]))
	return out


## 용사 스킬 + 무기 스킬 (각자의 강화 단계로)
static func skills_of(class_id: String, weapon_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(HeroSkills.of(GameDB.classes.get(class_id, {}), Profile.enhance_level("character", class_id)))
	out.append_array(HeroSkills.of(GameDB.weapons.get(weapon_id, {}), Profile.enhance_level("weapon", weapon_id)))
	return out
