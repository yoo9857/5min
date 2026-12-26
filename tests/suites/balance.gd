## 밸런스 규칙 (docs/BALANCE.md): 스테이지마다의 예산 · 도착 · 급증 · 개성. 숫자는 tests/balance_targets.json
extends "res://tests/suite.gd"

const Book := preload("res://tests/balance_book.gd")


func test_stage_rules() -> void:
	var book := Book.new()
	var sheets := []
	for id: String in GameDB.stage_ids():
		check(book.targets.stages.has(id), "밸런스 %s: 목표가 적혀 있다" % id)
		sheets.append(book.sheet(id))
	var broken := book.problems(sheets)
	check(broken.is_empty(), "밸런스: 스테이지 %d개 규칙 통과 %s" % [sheets.size(), "" if broken.is_empty() else "→ " + " / ".join(broken)])
	# 규칙이 정말 가려내는가: 한 판을 앞 판과 똑같이 만들고 골드를 반으로
	var bad: Array = sheets.duplicate(true)
	bad[1].kinds = bad[0].kinds.duplicate(true)
	bad[2].gold *= 0.5
	bad[3].rows[-1].arrive = 299.0
	var found := " ".join(book.problems(bad))
	check(found.contains("개성 1-2") and found.contains("골드 1-3") and found.contains("도착 1-4"), "밸런스: 어긋난 표를 규칙이 가려낸다")


func test_frost_stats() -> void:
	var seen := {}
	for stage: String in GameDB.FROST.SETS:
		for role: String in GameDB.FROST.ROLES:
			var kind: String = GameDB.FROST.species(stage, role)
			var def := GameDB.foe_def(stage, role)
			var base := GameDB.get_monster(role)
			var row: Dictionary = GameDB.frost_foes.get(kind, {})
			if row.is_empty() or row.role != role or not is_equal_approx(def.max_hp, base.max_hp * row.hp) or not is_equal_approx(def.move_speed, base.move_speed * row.speed) or def.gold != base.gold:
				check(false, "설원 마물 %s(%s): 수치표가 역할과 맞는다" % [kind, stage])
			seen[kind] = [def.max_hp, def.move_speed, def.damage]
	check(seen.size() == GameDB.frost_foes.size() and seen.size() == 25, "설원 마물 열 종과 성의 무리 열다섯 종이 모두 자기 수치를 쓴다")
	check(seen.hound[1] > seen.skeleton[1] and seen.gargoyle[0] > seen.helm[0] and seen.gargoyle[1] < seen.helm[1] and seen.knight[0] > seen.captain[0], "성의 무리: 사냥개는 빠르고, 가고일은 투구보다 느리고 단단하며, 문지기가 기사단장보다 질기다")
	check(seen.hare[1] > seen.kobold[1] and seen.hare[0] < seen.kobold[0] and seen.turtle[0] > seen.boar[0] and seen.turtle[1] < seen.boar[1], "설원 마물: 토끼는 빠르고 약하며 거북은 느리고 단단하다")
	check(GameDB.foe_def("forest_1", "slime") == GameDB.get_monster("slime") and GameDB.foe_def("", "slime") == GameDB.get_monster("slime"), "숲 · 무한 모드의 마물은 원래 수치 그대로")
