## 가로 화면: 메뉴 · 전투 HUD · 로비 창
extends "res://tests/suite.gd"


func test_landscape() -> void:
	await preload("res://tests/landscape_checks.gd").new().run(check, self)


func test_wide_hud() -> void:
	await preload("res://tests/wide_hud_checks.gd").new().run(check, self)


func test_lobby_windows() -> void:
	await preload("res://tests/lobby_window_checks.gd").new().run(check, self)
