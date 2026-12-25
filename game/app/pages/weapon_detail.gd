## 무기는 동일 용사에게 서로 다른 무기를 장착한 결과를 비교한다.
extends "res://game/app/pages/collection_detail.gd"

var _hero := ""


func _init() -> void:
	_pool = "weapon"


func _fighter() -> String:
	return _hero


func _everyone() -> Array:
	return GameDB.weapons.keys()


func _stats_for(id: String) -> Dictionary:
	return combat_stats(_hero, id)


## 짝 = 이 무기를 장착할 용사 (무기 탭의 지금 출전 용사)
func _partner_skills() -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	if not GameDB.classes.has(_hero):
		return none
	return HeroSkills.of(GameDB.classes[_hero], Profile.enhance_level("character", _hero))


func display(cls: String, worn: String, id: String, title: String, baseline: String, weapon: Dictionary) -> void:
	_hero = cls
	present(worn, id, title, baseline, weapon)
