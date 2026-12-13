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


## 강화 단계를 반영한 배율 (1 + per_level × 단계)
static func scale(def: Dictionary, level: int) -> float:
	return 1.0 + float(def.get("per_level", 0.0)) * level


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


## 강화 단계마다 오르는 능력치 (balance enhance.stat_per_level[pool]): [{ stat, op: "mul", value }]
static func level_mods(pool: String, level: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var table: Dictionary = GameDB.bal("enhance.stat_per_level", {}).get(pool, {})
	for stat: String in table:
		if level > 0:
			out.append({ "stat": stat, "op": "mul", "value": 1.0 + float(table[stat]) * level })
	return out


static func skill_name(id: String) -> String:
	return T.data("skill", id, "name", str((GameDB.skills.get(id, {}) as Dictionary).get("name", id)))


static func skill_desc(id: String) -> String:
	return T.data("skill", id, "desc", str((GameDB.skills.get(id, {}) as Dictionary).get("desc", "")))
