## 무기 · 용사 스킬 (data/source/skills.csv): 패시브 1 (늘 붙는 능력치 보정) + 자동 발동 2 (전투 중 저절로).
## 용사와 무기가 각각 passive · skill1 · skill2 를 가진다 (classes.csv · weapons.csv). 자동 스킬은 강화 단계가 balance enhance.unlock 이상이면 열린다.
## 강화 1단계마다 스킬 수치가 per_level 비율로 커진다: 값 × (1 + per_level × 단계), mods 는 보정 폭((배율 − 1) 또는 더하는 값)이 같은 비율로.
## 순수 계산만 (노드를 모른다) — 전투는 SkillRunner, 화면은 이 결과를 보여 준다.
class_name HeroSkills
extends RefCounted

const SLOTS: Array[String] = ["passive", "skill1", "skill2"]


## 그 정의(용사 · 무기 한 줄)의 스킬들: [{ id, slot, def, level, open, unlock }] (빈 칸은 빼고)
static func of(owner: Dictionary, level: int) -> Array[Dictionary]:
	var unlock: Array = GameDB.bal("enhance.unlock", [0, 3])
	var out: Array[Dictionary] = []
	for i: int in SLOTS.size():
		var id := str(owner.get(SLOTS[i], ""))
		if id == "" or not GameDB.skills.has(id):
			continue
		var need := 0 if i == 0 else int(unlock[mini(i - 1, unlock.size() - 1)])
		out.append({ "id": id, "slot": SLOTS[i], "def": GameDB.skills[id], "level": level, "open": level >= need, "unlock": need })
	return out


## 용사와 무기가 같이 가진 스킬 = 공명 후보: { id: 둘 다 열렸는가 } (of() 결과 둘을 받는다).
## 자동 스킬은 둘 다 열린 것만 하나로 합쳐 필살기 (SkillRunner.setup), 패시브는 하나로 합쳐 효과 폭 × resonance.passive + 공명 보너스
## (passive_set) — 한쪽이 잠겨 있으면 false 로 남겨 화면이 "강화하면 공명"을 알린다
## kinds = 셀 스킬 종류 (무기 카드의 필살기 겹고리는 ["auto"] 만)
static func shared(a: Array[Dictionary], b: Array[Dictionary], kinds: Array[String] = ["auto", "passive"]) -> Dictionary:
	var out := {}
	for x: Dictionary in a:
		if not (str(x["def"].get("kind", "")) in kinds):
			continue
		for y: Dictionary in b:
			if y["id"] == x["id"]:
				out[str(x["id"])] = bool(x["open"]) and bool(y["open"])
	return out


## 강화 단계를 반영한 배율 (1 + per_level × 단계)
static func scale(def: Dictionary, level: int) -> float:
	return 1.0 + float(def.get("per_level", 0.0)) * level


## 자동 스킬의 위력 배율: 공명이면 resonance.power, 무기에 딸린 피해 기술이면 weapon_power, 나머지는 그대로 (전투 · 설명 글 · DPS 장부가 함께 쓴다)
static func power_of(def: Dictionary, from: String, resonant: bool) -> float:
	if resonant:
		return float(GameDB.bal("hero_skills.resonance.power", 1.0))
	return float(GameDB.bal("hero_skills.weapon_power", 1.0)) if from == "weapon" and str(def["effect"]) in ["nova", "strike", "frenzy"] else 1.0


## 패시브의 능력치 보정 (강화 반영): [{ stat, op, value }]
static func passive_mods(def: Dictionary, level: int) -> Array[Dictionary]:
	var errors := PackedStringArray()
	var k := scale(def, level)
	var out: Array[Dictionary] = []
	for m: Dictionary in TowerCraft.parse_mods(str(def.get("mods", "")), errors, HeroWeapons.STATS):
		var value := float(m["value"])
		value = 1.0 + (value - 1.0) * k if m["op"] == "mul" else value * k
		out.append({ "stat": m["stat"], "op": m["op"], "value": value })
	return out


## 용사 + 무기 스킬 목록(HeroLoadout.skills_of, 무기 쪽은 from = "weapon")의 패시브 보정 전부.
## 같은 패시브가 용사와 무기에 다 있으면 두 번 붙지 않고 하나로: 높은 강화 단계의 효과 폭 × resonance.passive + 그 패시브의 공명 보너스(resonance 열)
static func passive_set(skills: Array[Dictionary]) -> Array[Dictionary]:
	var groups := {}
	for s: Dictionary in skills:
		if str((s["def"] as Dictionary).get("kind", "")) != "passive":
			continue
		var id := str(s["id"])
		if not groups.has(id):
			groups[id] = []
		(groups[id] as Array).append(s)
	var out: Array[Dictionary] = []
	for id: String in groups:
		var same: Array = groups[id]
		var froms := {}
		for s: Dictionary in same:
			froms[str(s.get("from", "character"))] = true
		if froms.size() < 2:
			for s: Dictionary in same:
				out.append_array(passive_mods(s["def"], int(s["level"])))
			continue
		var level := 0
		for s: Dictionary in same:
			level = maxi(level, int(s["level"]))
		out.append_array(resonant_passive(GameDB.skills[id], level))
	return out


## 공명한 패시브 하나의 보정: 효과 폭 × resonance.passive (배율이면 (배율 − 1) 을, 더하기면 값을) + 공명 보너스
static func resonant_passive(def: Dictionary, level: int) -> Array[Dictionary]:
	var power := float(GameDB.bal("hero_skills.resonance.passive", 1.2))
	var out: Array[Dictionary] = []
	for m: Dictionary in passive_mods(def, level):
		var value := float(m["value"])
		value = 1.0 + (value - 1.0) * power if m["op"] == "mul" else value * power
		out.append({ "stat": m["stat"], "op": m["op"], "value": value })
	out.append_array(resonance_bonus(def))
	return out


## 패시브의 공명 보너스 (skills.csv resonance 열): [{ stat, op, value }]
static func resonance_bonus(def: Dictionary) -> Array[Dictionary]:
	return TowerCraft.parse_mods(str(def.get("resonance", "")), PackedStringArray(), HeroWeapons.STATS)


## 강화 단계마다 오르는 능력치 (balance enhance.stat_per_level[pool], 무기는 그 아래 등급마다): [{ stat, op: "mul", value }]
static func level_mods(pool: String, level: int, rarity := "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var table: Dictionary = GameDB.bal("enhance.stat_per_level", {}).get(pool, {})
	table = table.get(rarity, table)
	for stat: String in table:
		if level > 0:
			out.append({ "stat": stat, "op": "mul", "value": 1.0 + float(table[stat]) * level })
	return out


static func skill_name(id: String) -> String:
	return T.data("skill", id, "name", str((GameDB.skills.get(id, {}) as Dictionary).get("name", id)))


## 강화해서 이 단계가 되는 순간 새로 열린 스킬의 이름 ("" = 없음)
static func opened_at(def: Dictionary, level: int) -> String:
	for skill: Dictionary in of(def, level):
		if int(skill["unlock"]) == level:
			return skill_name(str(skill["id"]))
	return ""


static func skill_desc(id: String) -> String:
	return T.data("skill", id, "desc", str((GameDB.skills.get(id, {}) as Dictionary).get("desc", "")))
