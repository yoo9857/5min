## 가로 화면: 용사 · 상점 · 무기 · 타워 탭
extends "res://tests/suite.gd"


const Trial := preload("res://tests/tower_trial_checks.gd")
const Wide := preload("res://tests/wide_page_checks.gd")


func test_wide_pages() -> void:
	await Wide.new().run(check, self, ["_heroes", "_crowd", "_shop", "_languages", "_weapons", "_clear_art", "_loading", "_startup"])


func test_tower_book() -> void:
	await Wide.new().run(check, self, ["_towers"])


func test_tower_assembly() -> void:
	await Wide.new().run(check, self, ["_assembling"])


func test_book_lettering() -> void:
	await Wide.new().run(check, self, ["_lettering"])


func test_tower_chain() -> void:
	Trial.chain(check, self)
	Trial.lowering(check, self)
	Trial.flicking(check, self)
	Trial.raising(check, self)
	Trial.bond(check, self)


func test_tower_trial() -> void:
	Trial.muzzles(check)
	Trial.tally(check, self)
	await Trial.battle(check, self)
