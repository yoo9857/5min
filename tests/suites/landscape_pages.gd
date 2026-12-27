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


## 화면을 돌리거나 창 크기를 바꿔도 세 책의 카드 목록은 끝까지 내려가고, 다 보이면 스크롤 막대가 없다
func test_scroll_range() -> void:
	var screen := SubViewport.new()
	screen.size = Vector2i(720, 1280)
	add_child(screen)
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": "character" })
	screen.add_child(lobby)
	for tab: String in ["character", "weapon", "tower"]:
		lobby.select_tab(tab, false)
		await _frames(6)
		var area: ScrollContainer = { "character": lobby._character_page._scroll, "weapon": lobby._weapon_page._scroll, "tower": lobby._tower_page._grid.scroll }[tab]
		var wrong := PackedStringArray()
		for shape: Vector2i in [Vector2i(720, 1280), Vector2i(720, 1680), Vector2i(720, 1280), Vector2i(2276, 1280), Vector2i(720, 1280), Vector2i(1100, 1280), Vector2i(720, 1280)]:
			screen.size = shape
			await _frames(8)
			var bar := area.get_v_scroll_bar()
			var need := (area.get_child(0) as Control).get_combined_minimum_size().y
			if bar.visible != (need > area.size.y + 0.5) or (bar.visible and not is_equal_approx(bar.max_value, need)):
				wrong.append("%s 내용 %.0f · 막대 %.0f" % [shape, need, bar.max_value])
		check(wrong.is_empty(), "카드 목록 %s: 화면을 돌려도 스크롤이 내용의 끝까지 %s" % [tab, wrong])
	screen.queue_free()
	await get_tree().process_frame


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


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
