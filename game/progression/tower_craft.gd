## 조립형 히어로 타워 계산 (docs/DESIGN_TOWER_CRAFT.md 4장). 노드를 모르는 순수 함수라 테스트에서 그대로 검증한다.
## 히어로 타워 기본값 → 부품 4개(mods) → 조합 보너스(part_sets: 몸체 + 무기) → 결과는 UpgradeSystem.compute 의 base 로 그대로 쓴다.
## 공격 방식은 타워 무기의 attack, 속성은 몸체의 element.
class_name TowerCraft
extends RefCounted

const SLOTS: Array[String] = ["base", "body", "weapon", "rune"]
const SLOT_NAMES := { "base": "받침", "body": "몸체", "weapon": "타워 무기", "rune": "룬" }
const STATS: Array[String] = ["damage", "interval", "range", "slow_ratio", "slow_sec", "extra_targets", "splash", "crit_chance", "ramp", "heal"]
const ATTACKS: Array[String] = ["single", "splash", "beam", "heal", "slow"]


## "damage*1.8;splash+1.6" → [{ stat, op: mul/add, value }]. 형식이 틀린 조각은 errors 에 적고 건너뛴다.
## allowed: 쓸 수 있는 능력치 이름 (기본 = 타워 능력치. 용사 무기는 HeroWeapons.STATS)
static func parse_mods(text: String, errors: PackedStringArray = PackedStringArray(), allowed: Array[String] = STATS) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw: String in text.split(";", false):
		var piece := raw.strip_edges()
		var op := "mul" if piece.contains("*") else ("add" if piece.contains("+") else "")
		var parts := piece.split("*" if op == "mul" else "+")
		if op == "" or parts.size() != 2 or not (parts[0].strip_edges() in allowed) or not parts[1].strip_edges().is_valid_float():
			errors.append("'%s' (stat*배율 또는 stat+값, stat: %s)" % [piece, ", ".join(allowed)])
			continue
		out.append({ "stat": parts[0].strip_edges(), "op": op, "value": parts[1].strip_edges().to_float() })
	return out


## equipped: { slot: part_id }. 결과: 타워 기본 능력치 + attack + element + set(켜진 조합 보너스 id·이름)
static func compute(hero: Dictionary, equipped: Dictionary, parts: Dictionary, sets: Array) -> Dictionary:
	var s := {
		"damage": float(hero.get("damage", 0.0)), "interval": float(hero.get("interval", 1.0)), "range": float(hero.get("range", 4.0)),
		"slow_ratio": 0.0, "slow_sec": float(hero.get("slow_sec", 0.0)), "extra_targets": 0.0, "splash": 0.0, "crit_chance": 0.0,
		"ramp": 0.0, "heal": 0.0, "attack": "single", "element": "", "set_id": "", "set_name": "",
	}
	var mods: Array[Dictionary] = []
	for slot: String in SLOTS:
		var part: Dictionary = parts.get(str(equipped.get(slot, "")), {})
		if part.is_empty():
			continue
		if slot == "weapon" and str(part.get("attack", "")) in ATTACKS:
			s["attack"] = str(part["attack"])
		if slot == "body":
			s["element"] = str(part.get("element", ""))
		mods.append_array(parse_mods(str(part.get("mods", ""))))
	for set_def: Dictionary in sets:
		if str(equipped.get("body", "")) == str(set_def.get("body", "")) and str(equipped.get("weapon", "")) == str(set_def.get("weapon", "")):
			mods.append_array(parse_mods(str(set_def.get("mods", ""))))
			s["set_id"] = str(set_def.get("id", ""))
			s["set_name"] = str(set_def.get("name", ""))
	_apply(s, mods)
	return s


## 장착을 반영한 타워 정의 (전투의 Tower.setup·UpgradeSystem.tower_stats 에 기본 타워와 같은 모양으로 넘긴다)
static func tower_def(hero_id: String, hero: Dictionary, equipped: Dictionary, parts: Dictionary, sets: Array) -> Dictionary:
	var def := hero.duplicate()
	def.merge(compute(hero, equipped, parts, sets), true)
	def["id"] = hero_id
	def["kind"] = "hero"
	def["parts"] = equipped.duplicate()
	return def


## 용사(HeroWeapons.combine)와 같은 규칙: (기본 + 모든 덧셈) × 모든 곱셈 — 부품을 끼운 칸의 순서와 상관없다
static func _apply(s: Dictionary, mods: Array[Dictionary]) -> void:
	for op: String in ["add", "mul"]:
		for m: Dictionary in mods:
			if m["op"] == op:
				var stat: String = m["stat"]
				s[stat] = float(s[stat]) * float(m["value"]) if op == "mul" else float(s[stat]) + float(m["value"])
