## 전투 HUD 실행 검증: 실제 전투 화면에서 HUD 상태마다 한 장씩 찍는다. 사람은 코드 대신 이 사진을 본다. 화면이 필요하므로 --headless 없이:
##   godot --path . res://tools/verify/hud_shots.tscn [-- iphone]     iphone = 아이폰 16 의 노치 여백을 흉내 (가로는 --resolution 1388x640)
## 결과: evidence/hud_<날짜_시각>/ (전투 · 건설 · 미니맵 · 관문 경고 · 모달 · 설계도 PNG와 summary.json)
## 사진마다 <이름>.tree.json (HUD 노드 구조 기록, ui_tree.gd) — HUD 코드를 고친 전후를 python tools/verify/ui_tree_diff.py 로 비교한다.
extends Node

const SHOT_AUDIO := preload("res://tools/verify/shot_audio.gd")
const UI_TREE := preload("res://tools/verify/ui_tree.gd")

var _dir := ""
var _errors_before := 0
var _shots: Array[String] = []
var _hud: Hud


func _ready() -> void:
	Profile.unlock_all = true
	_dir = "res://evidence/hud_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_errors_before = GameLog.error_count
	Profile.open("user://verify_profile.json")
	for lang: String in OS.get_cmdline_user_args():
		if lang in GameDB.locales():
			Profile.set_setting("language", lang)
	if "iphone" in OS.get_cmdline_user_args():
		SafeArea.pretend = { "short": 393.0, "top": 59.0, "bottom": 34.0, "side": 59.0, "wide_bottom": 21.0 }
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await _wait(0.5)
	var hud: Hud = battle._hud
	_hud = hud
	Events.gold_changed.emit(120)
	Events.circle_hp_changed.emit(640.0, 1000.0)
	Events.player_hp_changed.emit(90.0, 160.0)
	battle.set_process(false)
	hud.set_build_available(false)
	await _shot("play")
	hud.set_build_available(true)
	await _shot("build")
	(hud.build_bar.buttons["arrow"] as Button).pressed.emit()
	await _shot("build_pick")
	hud.build_bar.select("")
	Events.gold_changed.emit(22)
	await _shot("build_short")
	Events.gold_changed.emit(120)
	Events.gold_changed.emit(999998)
	Events.circle_hp_changed.emit(180.0, 1000.0)
	await _shot("gold_big_circle_low")
	Events.gold_changed.emit(120)
	Events.circle_hp_changed.emit(640.0, 1000.0)
	hud.swap_deck()
	await _shot("swap_mid", 0.12)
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
	hud.hero.update_skill_runs(62.0)
	await _shot("skills")
	hud.hero.skill_runs.clear()
	hud.hero.skill_buttons[0].set_cast(0.0, 0.0)
	hud.hero.update_skill_runs(0.0)
	hud.set_skill(0, "")
	hud.set_skill(1, "")
	hud.toggle_minimap()
	await _shot("minimap")
	hud.toggle_minimap()
	hud.set_wireframe(HudWireframe.Mode.OVERLAY)
	await _shot("wire_overlay")
	hud.set_wireframe(HudWireframe.Mode.BLUEPRINT)
	await _shot("wire_blueprint")
	hud.set_wireframe(HudWireframe.Mode.OFF)
	await _gate_shots(battle)
	Events.time_changed.emit(60.0, 300.0)
	battle._spawner.call_one({ "monster": "golem_boss" }, 240.0, "south")
	var boss := get_tree().get_nodes_in_group("monsters").back() as Monster
	boss.set_physics_process(false)
	boss.global_position = Vector3(4.0, battle._layout.height_at(Vector2(4, -2)), -2.0)
	Events.boss_hp_changed.emit(boss.max_hp * 0.7, boss.max_hp)
	await _shot("boss")
	ObjectPool.release_self(boss)
	Events.boss_hp_changed.emit(0.0, boss.max_hp)
	battle.pause()
	await _shot("pause")
	hud.set_wireframe(HudWireframe.Mode.BLUEPRINT)
	await _shot("wire_pause")
	hud.set_wireframe(HudWireframe.Mode.OFF)
	battle.resume()
	for c: Dictionary in GameDB.upgrades:
		if str(c.get("stat", "")) == "crit_chance":
			battle._upgrades.apply(c)
	battle.show_details()
	await _shot("details")
	battle.resume()
	battle._upgrades._rng.seed = 7
	hud.show_upgrade(battle._upgrades.roll(int(GameDB.bal("supply.choices", 3))), 10.0)
	await _shot("upgrade")
	hud.set_wireframe(HudWireframe.Mode.BLUEPRINT)
	await _shot("wire_upgrade")
	hud.set_wireframe(HudWireframe.Mode.OFF)
	hud.close_modal()
	Events.time_changed.emit(0.0, 300.0)
	Events.battle_ended.emit(true, T.t("battle.stone_ready"), { "survived_sec": 300, "kills": 214, "gold_earned": 486 })
	await _shot("result")
	Events.battle_ended.emit(true, "", { "survived_sec": 300, "kills": 214, "gold_earned": 486, "stage": "forest_5",
			"stars": 2, "circle_ratio": 0.64, "reward": 250, "next": "forest_6" })
	await _shot("story_result")
	get_tree().paused = false
	battle.queue_free()
	await SHOT_AUDIO.drain(get_tree())
	var result := { "shots": _shots, "errors_logged": GameLog.error_count - _errors_before }
	JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "HUD 증거 저장: %s  %s" % [ProjectSettings.globalize_path(_dir), str(result)])
	get_tree().quit(0 if result["errors_logged"] == 0 else 1)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


## 실제 시간표를 진행시키지 않고 같은 스포너에서 예고 신호만 발생시킨다.
func _gate_shots(battle: Battle) -> void:
	var hud := battle._hud
	var cam := battle._cam
	var saved := cam.position
	var layout := battle._layout
	var lead := float(GameDB.bal("march.warn_sec", 4.0))
	hud.notices.update_warnings(INF)
	battle._spawner._warn({ "gate": "north", "start": lead }, 0.0)
	await _shot("gate_single")
	var p := layout.gate_position("north").clamp(layout.camera_range.position, layout.camera_range.end)
	cam.position = Vector3(p.x, 0.0, p.y) + battle._cam_offset
	await _shot("gate_visible")
	cam.position = saved
	hud.notices.update_warnings(INF)
	battle._spawner._warn({ "gate": MapLayout.GATE_ALL, "start": lead }, 0.0)
	await _shot("gate_all")
	hud.toggle_minimap()
	await _shot("gate_minimap")
	hud.toggle_minimap()
	hud.notices.update_warnings(INF)
	cam.position = Vector3(layout.camera_range.end.x, 0.0, layout.camera_range.position.y) + battle._cam_offset
	battle._spawner._warn({ "gate": MapLayout.GATE_ALL, "start": lead }, 0.0)
	await _shot("gate_corner")
	cam.position = saved
	hud.notices.update_warnings(INF)


func _shot(label: String, delay := 0.35) -> void:
	await _wait(delay)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		GameLog.error("Verify", "스크린샷 실패 (--headless 로 실행했나요?)")
		return
	var error := img.save_png(_dir + "%s.png" % label)
	if error != OK:
		GameLog.error("Verify", "%s.png 저장 실패: %s" % [label, error_string(error)])
		return
	JsonIO.write(_dir + "%s.tree.json" % label, UI_TREE.dump(_hud), false)
	_shots.append(label)
