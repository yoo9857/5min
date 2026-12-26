## 상성 (docs/DESIGN_ELEMENTS.md): 때리는 쪽의 속성 · 방식과 맞는 쪽의 속성 · 몸으로 피해 배수를 정한다. 노드를 모르는 순수 규칙이다.
##   속성: elements.csv beats — 이기면 strong 배, 진 쪽이거나 같은 속성이면 dull 배 (서로 이기는 빛 · 어둠은 서로 strong)
##   장갑: hides.csv — 때리는 방식(찌르기 · 베기 · 부수기 · 마법)마다의 배수
##   타워 = 속성 + 방식, 용사의 기본 공격 = 무기 종류의 방식, 용사의 기술 = 기술의 속성 (skills.csv element).
## 보스 모드의 용은 기록 겨루기라 상성을 받지 않는다 (raid_keeper.gd take_damage).
class_name Affinity
extends RefCounted

const MEDAL := "res://art/elements/%s.png"
const STRIKES: Array[String] = ["pierce", "slash", "crush", "magic"]
## 타워의 공격 방식 → 때리는 방식 (둔화 · 회복은 때리지 않는다)
const TOWER_STRIKES := { "single": "pierce", "splash": "crush", "beam": "magic" }


static func beats(id: String) -> PackedStringArray:
	return (GameDB.elements.get(id, {}) as Dictionary).get("beats", PackedStringArray())


## 이 속성을 이기는 속성들 = 약점
static func losses(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	for other: String in GameDB.elements:
		if id in beats(other):
			out.append(other)
	return out


static func element_edge(mine: String, theirs: String) -> float:
	if mine == "" or theirs == "":
		return 1.0
	if theirs in beats(mine):
		return float(GameDB.bal("elements.strong", 1.0))
	return float(GameDB.bal("elements.dull", 1.0)) if mine == theirs or mine in beats(theirs) else 1.0


static func strike_edge(strike: String, hide: String) -> float:
	return float((GameDB.hides.get(hide, {}) as Dictionary).get(strike, 1.0)) if strike != "" else 1.0


## 피해 배수. foe = 몬스터 정의 (GameDB.foe_def)
static func edge(element: String, strike: String, foe: Dictionary) -> float:
	return element_edge(element, str(foe.get("element", ""))) * strike_edge(strike, str(foe.get("hide", "")))


static func tower_strike(def: Dictionary) -> String:
	return TOWER_STRIKES.get(str(def.get("attack", "")), "")


static func skill_element(skill_id: String) -> String:
	return str((GameDB.skills.get(skill_id, {}) as Dictionary).get("element", ""))


## 용사의 기본 공격: 손에 보이는 무기(그 직업의 처음 무기)의 종류가 정한다. 장착한 무기는 능력치만 준다
static func hero_strike(class_id: String) -> String:
	var type := str((GameDB.weapons.get(GameDB.starter_weapon(class_id), {}) as Dictionary).get("type", ""))
	return str((GameDB.weapon_types.get(type, {}) as Dictionary).get("strike", ""))


static func name_of(id: String) -> String:
	return T.t("element.%s.name" % id) if id != "" else ""


static func color(id: String) -> Color:
	return Color(str((GameDB.elements.get(id, {}) as Dictionary).get("color", "#ffffff")))


static func medal(id: String) -> Texture2D:
	var path := MEDAL % id
	return load(path) as Texture2D if id != "" and ResourceLoader.exists(path) else null
