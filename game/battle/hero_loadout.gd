## 출전 용사의 최종 능력치와 스킬 목록: 무기 mods · 용사 강화 · 무기 강화 · 두 오로라 · 용사 · 무기 패시브(강화 단계 반영)를 HeroWeapons.combine 한 규칙으로 합친다.
## 로비 화면도 부르므로 전투 노드(Player · SkillRunner)를 이름으로 부르지 않는다. 전투 용사에게 붙이는 것은 SkillRunner.equip.
class_name HeroLoadout
extends RefCounted


## 전투에 들고 가는 최종 능력치 = (기본 + 덧셈 합) × 곱셈 곱 (무기 · 강화 · 패시브). 화면 표시와 전투(SkillRunner.equip)가 함께 쓴다 — 노드 없이 계산
static func stats(class_id: String, weapon_id: String) -> Dictionary:
	var out := HeroWeapons.base_stats(GameDB.classes.get(class_id, {}))
	var mods: Array[Dictionary] = []
	mods.append_array(HeroWeapons.mods(GameDB.weapons.get(weapon_id, {})))
	mods.append_array(HeroSkills.level_mods("character", Profile.enhance_level("character", class_id)))
	mods.append_array(HeroSkills.level_mods("weapon", Profile.enhance_level("weapon", weapon_id), Enhance.rarity("weapon", weapon_id)))
	mods.append_array(Aura.mods("character", class_id))
	mods.append_array(Aura.mods(Aura.STRIKE, Aura.SHARED))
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
