## 순서대로 수호석을 노리는 무리, 추격자, 비행, 정예, 보스. 전투 수치와 처치 기록은 원래 역할을 쓴다.
## 1장은 원래 역할의 그림 그대로, 2장(설원)과 3장(성의 무리)은 판마다 다른 종이 그 역할을 맡는다.
extends RefCounted

const ROLES := ["slime","goblin","bat","orc_elite","golem_boss"]
## 무한 모드는 전장 없이 설원의 종을 바로 부른다: "frost/yeti" (그림 폴더와 같은 이름). 숲의 종은 원래 이름 그대로
const KIN := "frost/"
const CASTLE := "castle/"
## 3장 성의 무리 (그림 폴더 art/sprites/castle). 여기 없는 종은 설원이다
const COURT := ["skeleton","candle","topiary","hound","mimic","rogue","helm","gargoyle","tome","bulwark","rider","jailer","bishop","captain","knight"]
## 판의 얼굴 (지도 카드에 나오는 마물)
const FEATURED := {
	"pass_1": "slime", "pass_2": "hare", "pass_3": "owl", "pass_4": "crab", "pass_5": "boar", "pass_6": "wisp", "pass_7": "kobold", "pass_8": "turtle", "pass_9": "yeti", "pass_10": "belfry",
	"isle_1": "candle", "isle_2": "helm", "isle_3": "gargoyle", "isle_4": "bulwark", "isle_5": "rogue", "isle_6": "skeleton", "isle_7": "tome", "isle_8": "rider", "isle_9": "hound", "isle_10": "knight"
}
const SETS := {
	"pass_1": ["slime","hare","owl","boar","belfry"],
	"pass_2": ["slime","hare","wisp","turtle","belfry"],
	"pass_3": ["slime","kobold","owl","boar","belfry"],
	"pass_4": ["crab","hare","wisp","turtle","belfry"],
	"pass_5": ["crab","kobold","owl","boar","belfry"],
	"pass_6": ["slime","hare","wisp","boar","belfry"],
	"pass_7": ["slime","kobold","wisp","yeti","belfry"],
	"pass_8": ["crab","kobold","owl","turtle","belfry"],
	"pass_9": ["slime","hare","wisp","yeti","belfry"],
	"pass_10": ["crab","kobold","owl","yeti","belfry"],
	"isle_1": ["candle","hound","helm","jailer","captain"],
	"isle_2": ["skeleton","mimic","helm","bulwark","captain"],
	"isle_3": ["topiary","rogue","gargoyle","rider","captain"],
	"isle_4": ["skeleton","hound","gargoyle","bulwark","captain"],
	"isle_5": ["skeleton","rogue","helm","jailer","captain"],
	"isle_6": ["skeleton","hound","tome","bulwark","captain"],
	"isle_7": ["candle","hound","tome","bulwark","bishop"],
	"isle_8": ["skeleton","mimic","gargoyle","rider","captain"],
	"isle_9": ["topiary","hound","helm","bulwark","captain"],
	"isle_10": ["skeleton","hound","gargoyle","rider","knight"]
}


## "frost/yeti" · "castle/knight" 처럼 종을 바로 부른 이름인가
static func is_kin(id: String) -> bool:
	return id.begins_with(KIN) or id.begins_with(CASTLE)


static func species(stage: String, role: String) -> String:
	if is_kin(role):
		return role.get_file()
	var slot := ROLES.find(role)
	if slot < 0 or not SETS.has(stage):
		return ""
	return SETS[stage][slot]


static func featured_role(stage: String, fallback: String) -> String:
	if not SETS.has(stage):
		return fallback
	var key: String = FEATURED[stage]
	var slot: int = SETS[stage].find(key)
	return ROLES[slot] if slot >= 0 else fallback


## 모습마다 다른 타격 효과 · 소리의 이름 (foe_fx.json, sfx.json 의 foe_ · kill_ · rise_). 얼음 슬라임은 숲의 슬라임과 이름이 겹쳐 앞에 frost_ 를 붙인다
static func look(stage: String, role: String) -> String:
	var key := species(stage,role)
	if key.is_empty():
		return role
	return "frost_"+key if ROLES.has(key) else key


## 모습 이름의 역할 (정예 · 보스를 가릴 때). 숲의 마물은 이름이 곧 역할이다
static func role_of(look_name: String) -> String:
	var key := look_name.trim_prefix("frost_")
	for slots: Array in SETS.values():
		var slot := slots.find(key)
		if slot >= 0:
			return ROLES[slot]
	return look_name


## 전투가 부르는 이름("slime" · "frost/yeti")의 역할 = monsters.csv 의 id
static func role_id(id: String) -> String:
	return role_of(id.get_file()) if is_kin(id) else id


static func sprite(stage: String, role: String) -> String:
	var key := species(stage,role)
	return role if key.is_empty() else folder(key)


## 종의 그림 폴더 이름: "frost/yeti" · "castle/knight"
static func folder(kin: String) -> String:
	return (CASTLE if kin in COURT else KIN)+kin
