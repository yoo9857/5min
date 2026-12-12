## 전투 HUD 실행 검증: 실제 전투 화면에서 HUD 상태마다 한 장씩 찍는다. 사람은 코드 대신 이 사진을 본다. 화면이 필요하므로 --headless 없이:
##   godot --path . res://tools/verify/hud_shots.tscn
## 결과: evidence/hud_<날짜_시각>/ (play · build · skills · minimap · boss · pause .png, summary.json)
extends Node

var _dir := ""
var _errors_before := 0
var _shots: Array[String] = []


func _ready() -> void:
	_dir = "res://evidence/hud_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_errors_before = GameLog.error_count
	Profile.open("user://verify_profile.json")
	var battle: Node = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await _wait(0.5)
	var hud: Hud = battle._hud
	Events.gold_changed.emit(120)
	Events.circle_hp_changed.emit(640.0, 1000.0)
	Events.player_hp_changed.emit(90.0, 160.0)
	battle.set_process(false)
	hud.set_build_available(false)
	await _shot("play")
	hud.set_build_available(true)
	await _shot("build")
	(hud._build_buttons["arrow"] as Button).pressed.emit()
	await _shot("build_pick")
	hud._select("")
	Events.gold_changed.emit(22)
	await _shot("build_short")
	Events.gold_changed.emit(120)
	hud.swap_deck()
	await _wait(0.12)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir + "swap_mid.png")
	await _shot("build_special")
	hud.swap_deck()
	hud.set_build_reason("길 위에는 지을 수 없어요")
	hud.set_build_available(false)
	await _shot("build_blocked")
	hud.set_build_reason("")
	hud.set_skill(0, "돌진")
	hud.set_skill(1, "방패")
	hud.set_skill_cooldown(1, 5.0, 8.0)
	hud.start_skill(0, "돌진", 100.0, 5.0)
	hud._update_skill_runs(62.0)
	await _shot("skills")
	hud._skill_runs.clear()
	hud._skill_buttons[0].set_cast(0.0, 0.0)
	hud._update_skill_runs(0.0)
	hud.set_skill(0, "")
	hud.set_skill(1, "")
	hud.toggle_minimap()
	await _shot("minimap")
	hud.toggle_minimap()
	Events.boss_spawned.emit("golem_boss")
	Events.boss_hp_changed.emit(700.0, 1000.0)
	await _shot("boss")
	battle.pause()
	await _shot("pause")
	get_tree().paused = false
	var result := { "shots": _shots, "errors_logged": GameLog.error_count - _errors_before }
	JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "HUD 증거 저장: %s  %s" % [ProjectSettings.globalize_path(_dir), str(result)])
	get_tree().quit(0 if result["errors_logged"] == 0 else 1)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(label: String) -> void:
	await _wait(0.35)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		GameLog.error("Verify", "스크린샷 실패 (--headless 로 실행했나요?)")
		return
	img.save_png(_dir + "%s.png" % label)
	_shots.append(label)
