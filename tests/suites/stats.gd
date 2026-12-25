## 능력치: (기본 + 덧셈) × 곱셈 · 공명 · 전투와 화면이 같은 값
extends "res://tests/suite.gd"


func test_stats() -> void:
	await preload("res://tests/stat_checks.gd").new().run(check, self)
