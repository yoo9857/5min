## 속성이 보이는 화면을 찍는다 → evidence/elements_<가로 · 세로>_<시각>/<언어>_<화면>.png
##   godot --path . res://tools/verify/element_shots.tscn [-- wide] [lang=ko]
## 스테이지 카드(약점 메달) · 타워 화면(속성 이름표 · 특별 1/2/3) · 속성표 창 두 쪽 · 전투(설치 칸 화살표 · 다음 적 · 피해 숫자 · 보스 약점). 글자가 칸을 넘치는지도 센다 (종료 코드 = 넘친 수)
extends Node

const DECK := [["body_fire", "weapon_crossbow"], ["body_orbit", "weapon_moonstar"], ["body_coral", "weapon_cannon"]]
var _dir := ""
var _wide := "wide" in OS.get_cmdline_user_args()
var _spilled := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_dir = "res://evidence/elements_%s_%s/" % ["wide" if _wide else "tall", Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.unlock_all = true
	Profile.open("user://verify_elements.json")
	ScreenMode.apply(_wide)
	await _wait(0.5)
	get_window().size = Vector2i(1280, 720) if _wide else Vector2i(720, 1280)
	await _wait(0.6)
	var langs: Array = ["ko", "en", "ja", "zh"]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("lang="):
			langs = [arg.trim_prefix("lang=")]
	for code: String in langs:
		Profile.data = Profile.DEFAULTS.duplicate(true)
		Profile.set_setting("language", code)
		Profile.set_setting("landscape", _wide)
		Profile.set_setting("damage_numbers", true)
		var ids := GameDB.hero_towers.keys()
		for i: int in DECK.size():
			Profile.data["heroes"][ids[i]] = { "base": "base_stone", "body": DECK[i][0], "weapon": DECK[i][1], "rune": "rune_chain" }
		await _lobby(code)
		await _map(code)
		await _battle(code)
	print("elements: ", ProjectSettings.globalize_path(_dir), " spilled=", _spilled)
	get_tree().quit(_spilled)


func _lobby(code: String) -> void:
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await _wait(0.8)
	lobby.consent.visible = false
	lobby._attendance.visible = false
	await _shot(code, "stage")
	lobby.select_tab("character", false)
	await _wait(0.8)
	lobby._character_page.show_skills(false)
	await _shot(code, "hero_stats")
	_measure(code, lobby._character_page._info)
	lobby._character_page.view("mage")
	await _wait(0.5)
	lobby._character_page.show_skills(true)
	await _shot(code, "hero_skills")
	lobby.select_tab("weapon", false)
	await _wait(0.8)
	await _shot(code, "weapon")
	_measure(code, lobby._weapon_page._info)
	lobby.select_tab("tower", false)
	await _wait(0.8)
	await _shot(code, "tower")
	lobby._tower_page._open_presets()
	await _shot(code, "tower_sets")
	lobby._tower_page._sort_panel.hide()
	lobby.open_elements("mist")
	await _shot(code, "chart")
	_measure(code, lobby._elements)
	lobby.queue_free()
	await _wait(0.2)


## 잘라 보이는 이름표(clip_text)와 줄바꿈 이름표가 칸보다 큰가
func _measure(code: String, sheet: Control) -> void:
	for node: Node in sheet.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text == "":
			continue
		var wide := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		var over := wide > label.size.x + 1.0 if label.autowrap_mode == TextServer.AUTOWRAP_OFF else label.get_line_count() * label.get_line_height() > label.size.y + 2.0
		if over:
			_spilled += 1
			print("넘침 %s: %s (글 %.0f, 칸 %s)" % [code, label.text, wide, label.size])


## 1-6 까지 깬 사람의 지도: 보스가 나오는 판마다 보스 깃발
func _map(code: String) -> void:
	var stars := {}
	for id: String in GameDB.stage_ids().slice(0, 6):
		stars[id] = 3
	Profile.data.story = { "stars": stars, "stage": "forest_7" }
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await _wait(0.8)
	lobby.consent.visible = false
	lobby._attendance.visible = false
	await _shot(code, "map")
	lobby.queue_free()
	await _wait(0.2)


func _battle(code: String) -> void:
	seed(3)
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "mage", "stage_id": "forest_9" })
	add_child(battle)
	while battle.elapsed <= 0.2:
		await _wait(0.1)
	battle._wallet.add(900)
	var hero: Player = battle._players[0]
	for id: String in ["arrow", "cannon", "guardian_2"]:
		for spot: Vector2 in battle._layout.build_spots(Vector2(0.0, 2.0), 40, 2.5, 7.0):
			hero.global_position = Vector3(spot.x, battle._layout.height_at(spot), spot.y)
			if battle.request_build(id):
				break
	hero.global_position = Vector3(0, 0, 3)
	battle._hud.build_bar.versus("forest_9", "golem_boss")
	await _wait(0.4)
	await _shot(code, "bar_basic")
	battle._hud.swap_deck()
	battle._hud.build_bar.versus("forest_9", "golem_boss")
	await _wait(0.4)
	await _shot(code, "bar_special")
	for foe: String in ["golem_boss", "thorn_snail", "lantern_jelly", "goblin", "goblin"]:
		battle._spawner.call_one({ "monster": foe }, 0.0, battle._layout.common_gate_ids()[0])
	var at := 0
	for node: Node in get_tree().get_nodes_in_group("monsters").slice(-5):
		(node as Monster).global_position = Vector3(-3.4 + at * 1.7, 0.0, -0.6)
		at += 1
	for shot: int in 5:
		# 숫자의 세 모양이 한 장에 보이게 한 대씩 더 때린다 (보통 · 약점 · 안 통함)
		for blow: Array in [["golem_boss", 0.5], ["thorn_snail", 1.4], ["lantern_jelly", 1.0]]:
			for node: Node in get_tree().get_nodes_in_group("monsters"):
				if (node as Monster).monster_id == blow[0]:
					(node as Monster).take_damage(26.0, null, false, Color.TRANSPARENT, Vector3.INF, 1.0, &"", blow[1])
					break
		await _wait(0.05)
		await _shot(code, "fight_%d" % shot)
	battle.queue_free()
	await _wait(0.2)


func _shot(code: String, what: String) -> void:
	await _wait(0.35)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s%s_%s.png" % [_dir, code, what])


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
