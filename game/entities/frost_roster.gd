## 순서대로 수호석을 노리는 무리, 추격자, 비행, 정예, 보스. 전투 수치와 처치 기록은 원래 역할을 쓴다.
extends RefCounted

const ROLES := ["slime","goblin","bat","orc_elite","golem_boss"]
const FEATURED := ["slime","hare","owl","crab","boar","wisp","kobold","turtle","yeti","belfry"]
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
	"pass_10": ["crab","kobold","owl","yeti","belfry"]
}


static func species(stage: String, role: String) -> String:
	var slot := ROLES.find(role)
	if slot < 0 or not SETS.has(stage):
		return ""
	return SETS[stage][slot]


static func featured_role(stage: String, fallback: String) -> String:
	if not SETS.has(stage):
		return fallback
	var key: String = FEATURED[stage.trim_prefix("pass_").to_int()-1]
	var slot: int = SETS[stage].find(key)
	return ROLES[slot] if slot >= 0 else fallback


static func sprite(stage: String, role: String) -> String:
	var key := species(stage,role)
	return "frost/"+key if not key.is_empty() else role
