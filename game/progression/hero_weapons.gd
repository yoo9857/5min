## 용사 무기: weapons.csv 의 mods 를 용사 능력치(Player.stats)에 적용한다. 노드를 모르는 계산은 순수 함수라 테스트에서 그대로 검증.
## 전투 시작 때 Battle 이 장착 무기를 apply 로 붙이고, 로비 [무기] 탭은 preview 로 바뀌는 값을 보여 준다.
class_name HeroWeapons
extends RefCounted

const STATS: Array[String] = ["max_hp", "move_speed", "damage", "attack_interval", "attack_range", "projectile_speed", "projectile_count", "pierce"]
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
	}


## 무기를 끼우면 바뀌는 값 { stat: [전, 후] } (바뀌는 것만)
static func preview(class_def: Dictionary, weapon: Dictionary) -> Dictionary:
	var before := base_stats(class_def)
	var after := before.duplicate()
	for m: Dictionary in mods(weapon):
		var stat: String = m["stat"]
		after[stat] = float(after[stat]) * float(m["value"]) if m["op"] == "mul" else float(after[stat]) + float(m["value"])
	var out := {}
	for k: String in before:
		if not is_equal_approx(float(before[k]), float(after[k])):
			out[k] = [before[k], after[k]]
	return out


## 전투 시작 때: 용사에게 무기 보정을 붙인다 (Player.apply_modifier — 안전 범위 클램프 포함). 붙은 개수.
static func apply(player: Player, weapon: Dictionary) -> int:
	var n := 0
	for m: Dictionary in mods(weapon):
		if player.apply_modifier(m["stat"], m["op"], float(m["value"])):
			n += 1
	return n
