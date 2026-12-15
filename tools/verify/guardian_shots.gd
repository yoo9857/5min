## 실제 전투 장면에서 수호석의 충전과 손상을 따로 비교한다. 화면이 필요하므로 --headless 없이 실행한다.
## godot --path . --resolution 720x1280 res://tools/verify/guardian_shots.tscn
## evidence/guardian_<시각>/ 에 PNG와 각 사진의 입력값·실제 체력을 담은 summary.json을 남긴다.
extends Node

const DETAIL_FOV := 27.0
const LOW_HP := 0.18
const SHOT_AUDIO := preload("res://tools/verify/shot_audio.gd")

var _dir := ""
var _shots: Array[String] = []
var _records: Array[Dictionary] = []
var _problems: Array[String] = []


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		GameLog.error("Verify", "수호석 촬영에는 화면이 필요합니다. --headless 없이 실행하세요.")
		get_tree().quit(1)
		return
	var before := GameLog.error_count
	_dir = "res://evidence/guardian_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.unlock_all = true
	Profile.open("user://verify_guardian.json")
	Profile.set_setting("language", "ko")
	var scene: PackedScene = load(Routes.BATTLE)
	for stage: String in ["forest_1", "forest_7", "forest_10"]:
		var battle := scene.instantiate() as Battle
		battle.enter({ "stage_id": stage, "class_id": "swordsman" })
		add_child(battle)
		await get_tree().process_frame
		await _wait(0.45)
		if battle.state != Battle.State.RUNNING or battle.stage_id != stage or battle._layout == null or battle._layout.map_id != stage or battle._players.is_empty():
			_problems.append(stage + ": 전투 시작 실패")
		else:
			await _capture(battle)
		battle.queue_free()
		get_tree().paused = false
		await SHOT_AUDIO.drain(get_tree())
	var result := { "shots": _shots, "states": _records, "problems": _problems, "errors_logged": GameLog.error_count - before }
	var message := JsonIO.write(_dir + "summary.json", result, false)
	if message != "":
		GameLog.error("Verify", message)
	GameLog.info("Verify", "수호석 촬영: %s (PNG %d장) %s" % [ProjectSettings.globalize_path(_dir), _shots.size(), str(_problems)])
	get_tree().quit(0 if message == "" and result["errors_logged"] == 0 and _problems.is_empty() else 1)


func _capture(battle: Battle) -> void:
	## 입장은 평소와 같은 카메라·용사·HUD와 첫 웨이브를 그대로 담는다.
	if battle.stage_id == "forest_10":
		await _shot(battle, "12_forest_10_entry", "1-10 입장")
		# 마지막 0.1초에 진입시켜 실전과 같은 종료 경로로 결계와 결과창을 확인한다.
		battle._spawner._entries.clear()
		battle._supplies = SupplySchedule.new([], false)
		battle.elapsed = battle.duration - 0.1
		battle._process(0.1)
		await _shot(battle, "13_homecoming", "5분 직후 귀환길", 0.65)
		await _shot(battle, "14_result", "결계 완성 결과창", 0.95)
		return
	if battle.stage_id == "forest_1":
		await _shot(battle, "01_entry", "1-1 입장")
	## 시계·보급·스폰·카메라 추적만 고정한다. 수호석과 전장 연출은 계속 재생한다.
	battle.set_process(false)
	battle._skills.set_process(false)
	battle._players[0].set_physics_process(false)
	for pool: ObjectPool in battle._monster_pools.values():
		pool.release_all()
	battle._hud._process(HudNotices.BANNER_SEC)
	var play_camera := battle._cam.transform
	_detail(battle)
	_charge(battle, 0.0)
	if battle.stage_id == "forest_7":
		await _shot(battle, "11_forest_7_night", "1-7 밤의 수호석", 0.2)
		return
	var stone := battle._circle
	await _shot(battle, "02_clear", "맑은 수호석", 0.2)
	_charge(battle, 60.0)
	await _shot(battle, "03_minute_1", "1분 충전", 0.3)
	_charge(battle, 240.0)
	await _shot(battle, "04_minute_4", "4분 충전", 0.3)
	stone.take_damage(stone.max_hp * 0.25)
	await _shot(battle, "05_hit", "피격 직후", 0.06)
	stone.take_damage(stone.hp - stone.max_hp * LOW_HP)
	await _shot(battle, "06_low", "체력 18% 경고", 0.7)
	if not is_equal_approx(stone.hp / stone.max_hp, LOW_HP):
		_problems.append("체력 18% 재현 실패")
	battle._cam.transform = play_camera
	battle._cam.fov = Battle.CAMERA_FOV
	battle._players[0].visible = true
	battle._hud.visible = true
	await _shot(battle, "07_low_hud", "18% 경고와 전투 HUD", 0.18)
	_detail(battle)
	stone.heal(stone.max_hp)
	await _shot(battle, "08_heal", "완전 회복 직후", 0.08)
	if not is_equal_approx(stone.hp, stone.max_hp):
		_problems.append("수호석 회복 실패")
	await _wait(0.6)
	_charge(battle, battle.duration)
	await _shot(battle, "09_complete", "5분 충전 완료", 0.35)
	## 파괴는 완성과 다른 결말이다. 4분으로 되돌리고 이 촬영 장면만 패배 기록·결과창을 분리한다.
	_charge(battle, 240.0)
	Events.circle_destroyed.disconnect(battle._on_circle_destroyed)
	stone.take_damage(stone.max_hp)
	await _shot(battle, "10_destroyed", "4분에 파괴", 0.7)
	if stone.is_targetable() or not is_zero_approx(stone.hp):
		_problems.append("수호석 파괴 실패")


func _detail(battle: Battle) -> void:
	battle._hud.visible = false
	battle._players[0].visible = false
	battle._cam.position = battle._circle.position + battle._cam_offset
	battle._cam.fov = DETAIL_FOV


func _charge(battle: Battle, elapsed_sec: float) -> void:
	battle.elapsed = elapsed_sec
	battle._circle.set_charge(elapsed_sec / battle.duration)
	Events.time_changed.emit(battle.duration - elapsed_sec, battle.duration)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _shot(battle: Battle, label: String, description: String, delay := 0.0) -> void:
	if delay > 0.0:
		await _wait(delay)
	await RenderingServer.frame_post_draw
	var ending := label in ["13_homecoming", "14_result"]
	if get_tree().paused != ending or battle._hud.is_modal_open() != (label == "14_result"):
		_problems.append(label + ": 전투 정지 또는 모달 상태 불일치")
	if ending and (not battle._circle.passage_open() or battle.state != Battle.State.ENDED or battle._hud.visible != (label == "14_result")):
		_problems.append(label + ": 귀환길 또는 전투 종료 상태 불일치")
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		_problems.append(label + ": 화면 캡처 실패")
		return
	var err := img.save_png(_dir + label + ".png")
	if err != OK:
		_problems.append(label + ": " + error_string(err))
		return
	var stone := battle._circle
	_shots.append(label)
	_records.append({ "shot": label, "state": description, "stage": battle.stage_id, "hud": battle._hud.visible,
			"fov": battle._cam.fov, "elapsed_sec": battle.elapsed, "charge_input": battle.elapsed / battle.duration,
			"hp": stone.hp, "max_hp": stone.max_hp, "hp_ratio": stone.hp / stone.max_hp, "destroyed": not stone.is_targetable() })
