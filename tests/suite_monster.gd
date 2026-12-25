## 마물을 세워 놓고 보는 영역의 도우미
extends "res://tests/suite.gd"


## 상성이 없는 맨몸 — 공격 규칙의 시험은 배수에 흔들리지 않는다 (상성은 suites/elements.gd)
func _dummy_monster(at: Vector3) -> Monster:
	var m := Monster.new()
	add_child(m)
	m.spawn("golem_boss", GameDB.get_monster("golem_boss").merged({ "element": "", "hide": "" }, true), at, 1.0)
	return m


func _tower(id: String) -> Tower:
	var def: Dictionary = (GameDB.towers[id] as Dictionary).duplicate()
	def["id"] = id
	var t := Tower.new()
	add_child(t)
	t.setup(def, UpgradeSystem.compute(def, [], GameDB.bal("towers", {})))
	return t
