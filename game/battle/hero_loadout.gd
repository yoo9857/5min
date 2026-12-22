## 출전 용사의 무기 · 강화 · 스킬을 전투 용사에게 붙인다 (전투 시작 때 한 번):
## 무기 mods · 용사 강화 · 무기 강화 · 용사 · 무기 패시브(강화 단계 반영)를 HeroWeapons.combine 한 규칙으로 합친 최종값을 붙이고
## (로비 화면의 stats 와 같은 값), 자동 스킬은 SkillRunner 로.
class_name HeroLoadout
extends RefCounted


## 붙이고 SkillRunner 를 돌려준다 (부르는 쪽이 add_child)
static func apply(player: Player, class_id: String, weapon_id: String) -> SkillRunner:
	var final := stats(class_id, weapon_id)
	for stat: String in final:
		if player.stats.has(stat):
			player.apply_modifier(stat, "add", float(final[stat]) - float(player.stats[stat]))
	var runner := SkillRunner.new()
	runner.setup(player, skills_of(class_id, weapon_id))
	return runner


## 전투에 들고 가는 최종 능력치 = (기본 + 덧셈 합) × 곱셈 곱 (무기 · 강화 · 패시브). 화면 표시와 전투(apply)가 함께 쓴다 — 노드 없이 계산
static func stats(class_id: String, weapon_id: String) -> Dictionary:
	var out := HeroWeapons.base_stats(GameDB.classes.get(class_id, {}))
	var mods: Array[Dictionary] = []
	mods.append_array(HeroWeapons.mods(GameDB.weapons.get(weapon_id, {})))
	mods.append_array(HeroSkills.level_mods("character", Profile.enhance_level("character", class_id)))
	mods.append_array(HeroSkills.level_mods("weapon", Profile.enhance_level("weapon", weapon_id)))
	mods.append_array(HeroSkills.passive_set(skills_of(class_id, weapon_id)))
	return HeroWeapons.combine(out, mods)


## 용사 스킬 + 무기 스킬 (각자의 강화 단계로). 무기 스킬에는 from = "weapon" · weapon = 무기 id (전투 화면이 무기 표시를 붙인다)
static func skills_of(class_id: String, weapon_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(HeroSkills.of(GameDB.classes.get(class_id, {}), Profile.enhance_level("character", class_id)))
	for s: Dictionary in HeroSkills.of(GameDB.weapons.get(weapon_id, {}), Profile.enhance_level("weapon", weapon_id)):
		s["from"] = "weapon"
		s["weapon"] = weapon_id
		out.append(s)
	return out
