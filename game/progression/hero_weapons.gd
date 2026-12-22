## 용사 무기: weapons.csv 의 mods 를 용사 능력치(Player.stats)에 적용한다. 노드를 모르는 계산은 순수 함수라 테스트에서 그대로 검증.
## 전투 용사의 최종 능력치는 HeroLoadout 이 combine 으로 한 번에 정하고, 로비 [무기] 탭은 preview 로 바뀌는 값을 보여 준다.
class_name HeroWeapons
extends RefCounted

const STATS: Array[String] = ["max_hp", "move_speed", "damage", "attack_interval", "attack_range", "projectile_speed", "projectile_count", "pierce",
	"crit_chance", "guard", "skill_rate"]
## [능력치, 보여 줄 이름, 소수 자리, 큰 값이 좋은가]
const SHOWN := [["damage", "공격력", 0, true], ["attack_interval", "공격 간격", 2, false], ["attack_range", "사거리", 1, true],
	["projectile_count", "투사체", 0, true], ["pierce", "관통", 0, true], ["max_hp", "체력", 0, true], ["move_speed", "이동", 1, true]]


static func mods(weapon: Dictionary) -> Array[Dictionary]:
	return TowerCraft.parse_mods(str(weapon.get("mods", "")), PackedStringArray(), STATS)


## 직업 정의의 기본 능력치 (Player.setup 과 같은 키)
static func base_stats(class_def: Dictionary) -> Dictionary:
	var atk: Dictionary = class_def.get("attack", {})
	return {
		"max_hp": float(class_def.get("max_hp", 100)), "move_speed": float(class_def.get("move_speed", 5)),
		"damage": float(atk.get("damage", 10)), "attack_interval": float(atk.get("interval", 1)), "attack_range": float(atk.get("range", 5)),
		"projectile_speed": float(atk.get("projectile_speed", 10)), "projectile_count": float(atk.get("projectile_count", 1)),
		"pierce": float(atk.get("pierce", 0)),
		"crit_chance": 0.0, "guard": 0.0, "skill_rate": 1.0,
	}


## 보정을 한 규칙으로 합친다: 최종 = (기본 + 모든 덧셈) × 모든 곱셈 — 붙는 순서와 상관없이 같은 값
## (예전에는 순서대로 하나씩 더하고 곱해서, 무기의 +값은 강화 배율을 받고 패시브의 +값은 못 받는 식으로 들쭉날쭉했다).
## 전투 용사(Player.apply_modifier)와 같은 안전 범위: 공격 간격 ≥ 0.08, 투사체 1~8 · 관통 ≥ 0 은 정수, 이동 1~15,
## 치명타 확률 0~0.75 · 받는 피해 감소 0~0.6 · 스킬 충전 0.5~3 배
static func combine(base: Dictionary, all: Array[Dictionary]) -> Dictionary:
	var add := {}
	var mul := {}
	for m: Dictionary in all:
		var stat := str(m["stat"])
		if not base.has(stat):
			continue
		if str(m["op"]) == "mul":
			mul[stat] = float(mul.get(stat, 1.0)) * float(m["value"])
		else:
			add[stat] = float(add.get(stat, 0.0)) + float(m["value"])
	var out := {}
	for stat: String in base:
		out[stat] = (float(base[stat]) + float(add.get(stat, 0.0))) * float(mul.get(stat, 1.0))
	out["attack_interval"] = maxf(0.08, float(out["attack_interval"]))
	out["projectile_count"] = clampf(roundf(float(out["projectile_count"])), 1, 8)
	out["pierce"] = maxf(0.0, roundf(float(out["pierce"])))
	out["move_speed"] = clampf(float(out["move_speed"]), 1, 15)
	out["crit_chance"] = clampf(float(out["crit_chance"]), 0.0, 0.75)
	out["guard"] = clampf(float(out["guard"]), 0.0, 0.6)
	out["skill_rate"] = clampf(float(out["skill_rate"]), 0.5, 3.0)
	return out


## 무기를 끼우면 바뀌는 값 { stat: [전, 후] } (바뀌는 것만, 그 용사의 기본 능력치 기준)
static func preview(class_def: Dictionary, weapon: Dictionary) -> Dictionary:
	var before := base_stats(class_def)
	var after := combine(before, mods(weapon))
	var out := {}
	for k: String in before:
		if not is_equal_approx(float(before[k]), float(after[k])):
			out[k] = [before[k], after[k]]
	return out
