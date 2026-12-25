## 첫 판 안내 · 패드 커서 · 줄인 화면 증거 → evidence/guide_<시각>/: 안내 네 단계(움직이기 · 싸우기 · 짓기 · 지키기) × 언어 4개, 패드로 할 때의 말과 커서, 설정 창의 새 줄.
##   godot --path . res://tools/verify/guide_shots.tscn            세로
##   godot --path . --resolution 1280x720 res://tools/verify/guide_shots.tscn    가로
extends Node

var _dir := ""
var _issues: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_dir = "res://evidence/guide_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.open("user://verify_guide.json")
	for code: String in ["ko", "en", "ja", "zh"]:
		Profile.set_setting("language", code)
		var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate()
		battle.enter({ "class_id": "swordsman", "stage_id": GameDB.stage_ids()[0] })
		add_child(battle)
		await _wait(1.0)
		var guide := FirstSteps.show_on(battle)
		await _wait(0.9)
		await _shot(battle, guide, code + "_1_move")
		guide.touch = true
		await _wait(0.4)
		await _shot(battle, guide, code + "_1_finger")
		battle._players[0].global_position += Vector3(0.0, 0.0, 4.0)
		await _wait(0.7)
		await _shot(battle, guide, code + "_2_fight")
		battle._wallet.add(60)
		Events.gold_changed.emit(battle._wallet.gold)
		await _wait(0.5)
		await _shot(battle, guide, code + "_3_build")
		battle._players[0].global_position += Vector3(4.2, 0.0, 0.0)
		await _wait(0.6)
		await _shot(battle, guide, code + "_3_road")
		battle._players[0].global_position -= Vector3(4.2, 0.0, 0.0)
		battle._hud.press_tower(0)
		await _wait(0.4)
		await _shot(battle, guide, code + "_3_again")
		if code == "ko":
			Pad._wake(true)
			await _wait(0.3)
			await _shot(battle, guide, "ko_3_pad")
			battle.pause()
			await _wait(0.4)
			await _shot(battle, null, "ko_pad_pause")
			battle.resume()
			Pad._wake(false)
		battle._hud.press_tower(0)
		if guide.step != FirstSteps.Step.GUARD:
			_issues.append(code + " 타워를 못 지음")
		await _wait(0.5)
		await _shot(battle, guide, code + "_4_guard")
		battle.queue_free()
		await _wait(0.1)
	JsonIO.write(_dir + "summary.json", { "issues": _issues }, false)
	print("guide: ", ProjectSettings.globalize_path(_dir), " ", _issues)
	get_tree().quit(mini(_issues.size(), 100))


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout


func _shot(battle: Battle, guide: FirstSteps, label: String) -> void:
	await RenderingServer.frame_post_draw
	if guide != null:
		var area := guide.words.get_global_rect()
		if not get_viewport().get_visible_rect().encloses(area) or area.intersects(battle._hud.build_bar.tray.get_global_rect()):
			_issues.append(label + " 자리")
	get_viewport().get_texture().get_image().save_png(_dir + label + ".png")
