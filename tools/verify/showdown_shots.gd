## 마지막 결전(보스까지 잡아야 이기는 판의 5:00)을 순간마다 찍는다 → evidence/showdown_<가로 · 세로>_<시각>/<언어>_<순간>.png
##   godot --path . res://tools/verify/showdown_shots.tscn [-- wide] [lang=ko]
## 4:58 → 수호석의 빛이 작은 마물을 쓸고 → 보스와 정예만 남아 +초를 세고 → 보스를 잡아 이긴다. 결전이 열리지 않거나 이기지 못하면 종료 코드 1
extends Node

const STAGE := "forest_10"
var _dir := ""
var _wide := "wide" in OS.get_cmdline_user_args()
var _bad := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_dir = "res://evidence/showdown_%s_%s/" % ["wide" if _wide else "tall", Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.unlock_all = true
	Profile.open("user://verify_showdown.json")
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
		var stars := {}
		for id: String in GameDB.stage_ids():
			if id == STAGE:
				break
			stars[id] = 3
		Profile.data.story = { "stars": stars, "stage": STAGE }
		await _battle(code)
	print("showdown: ", ProjectSettings.globalize_path(_dir), " bad=", _bad)
	get_tree().quit(mini(_bad, 1))


func _battle(code: String) -> void:
	seed(5)
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "mage", "stage_id": STAGE })
	add_child(battle)
	while battle.elapsed <= 0.2:
		await _wait(0.1)
	battle._supplies._next = 99
	var gate: String = battle._layout.common_gate_ids()[0]
	for i: int in 26:
		battle._spawner.call_one({ "monster": "goblin" if i % 3 == 0 else "slime" }, 0.0, gate)
	battle._spawner.call_one({ "monster": "orc_elite" }, 0.0, gate)
	battle._spawner.call_one({ "monster": "golem_boss" }, 0.0, gate)
	var at := 0
	var boss: Monster
	for node: Node in get_tree().get_nodes_in_group("monsters"):
		var foe := node as Monster
		if foe.is_boss():
			boss = foe
			foe.global_position = Vector3(1.2, 0.0, -3.4)
		else:
			foe.global_position = Vector3(5.5 * cos(at * 0.7), 0.0, 5.0 * sin(at * 0.7)) * (0.8 + at * 0.02)
		at += 1
	battle.elapsed = battle.duration - 1.2
	for moment: String in ["before", "light", "sweep", "left", "fight"]:
		await _shot(code, moment, 0.8 if moment == "light" else 0.4)
	_bad += int(battle.showdown.step != Showdown.Step.FIGHT or battle._hud.build_bar.buttons["cannon"]._edge <= 1.0)
	boss.take_damage(boss.max_hp * 3.0, battle._players[0], true)
	for moment: String in ["down", "won", "result"]:
		await _shot(code, moment, 0.5 if moment == "down" else 1.6)
	_bad += int(battle.state != Battle.State.ENDED)
	var row := battle._hud.header
	var letters := BattlePage.text_need(row.boss_name, false)
	if letters > row.boss_name.size.x or row.boss_name.get_global_rect().intersects(row.boss_weak.get_child(0).get_global_rect()):
		_bad += 1
		print("보스 이름이 약점 메달과 겹침: ", code, " ", row.boss_name.text)
	get_tree().paused = false
	battle.queue_free()
	await _wait(0.2)


func _shot(code: String, what: String, after: float) -> void:
	await _wait(after)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s%s_%s.png" % [_dir, code, what])


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
