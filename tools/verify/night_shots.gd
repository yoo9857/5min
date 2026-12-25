## 긴 밤 증거 → evidence/night_<시각>/: 전용 전장의 자리(마법진 · 시계판 · 관문 · 봉인 · 강) · 다섯 시대의 틈(갈라짐 → 열림 → 문지기 → 닫힘/상처) · 가로와 세로.
##   godot --path . res://tools/verify/night_shots.tscn -- [map] [rift] [tall] [world=frost] [lang=ko] [heat]
##   heat = 전쟁터의 불길이 가장 센 고리의 모습 (WarField)
## 종료 코드 = 기록된 오류 수 (map · rift 를 적지 않으면 둘 다).
extends Node

const SPOTS := { "core": Vector2.ZERO, "dial": Vector2(9.0, 5.0), "north": Vector2(1.5, -40.0), "east": Vector2(36.0, -16.0), "west": Vector2(-36.0, -16.0), "south": Vector2(24.0, 38.0) }

var _dir := ""
var _battle: Battle
var _args: PackedStringArray = OS.get_cmdline_user_args()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var before := GameLog.error_count
	var tall := "tall" in _args
	get_window().size = Vector2i(720, 1280) if tall else Vector2i(1280, 720)
	_dir = "res://evidence/night_%s%s/" % [Time.get_datetime_string_from_system().replace(":", "").replace("T", "_"), _arg("world", "")]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.unlock_all = true
	Profile.open("user://verify_night_%s.json" % _arg("world", ""))
	TranslationServer.set_locale(_arg("lang", "ko"))
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	(GameDB.bal("endless.rift", {}) as Dictionary)["cards"] = 0
	_battle.enter({ "class_id": "swordsman", "mode": EndlessPlan.MODE })
	add_child(_battle)
	await _wait(0.8)
	if "heat" in _args:
		var war: Node3D = _battle._world.find_child("WarField", true, false)
		war._heat = 0.99
		war._aim = 1.0
	var all := not ("map" in _args or "rift" in _args)
	if all or "map" in _args:
		await _tour()
	if all or "rift" in _args:
		await _worlds()
	print("night: ", ProjectSettings.globalize_path(_dir))
	get_tree().paused = false
	get_tree().quit(GameLog.error_count - before)


func _tour() -> void:
	_battle.set_process(false)
	for label: String in SPOTS:
		await _look(SPOTS[label])
		await _shot("map_" + label)
	for gate: String in _battle._layout.rift_ids().slice(0, 2):
		await _look(_battle._layout.gate_position(gate))
		await _shot("map_" + gate)
	_battle.set_process(true)


## 시대마다 틈 하나를 바로 열어 순간마다 찍는다
func _worlds() -> void:
	var only := _arg("world", "")
	for i: int in GameDB.endless_rifts.size():
		var world: Dictionary = GameDB.endless_rifts[i]
		if only != "" and only != str(world["id"]):
			continue
		var night := _battle.night
		var gate := night._slots[i]
		var hero := _battle._players[0]
		hero._invuln = 1e9  # 쓰러지면 남은 장면에 결과 창이 찍힌다
		var at := _battle._layout.gate_position(gate)
		hero.global_position = Vector3(at.x + 2.6, _battle._layout.height_at(at + Vector2(2.6, 3.4)), at.y + 3.4)
		_battle._cam.position = _battle._camera_goal(at)
		night._stir({ "at": _battle.elapsed + 2.2, "world": world, "slot": i })
		var rift: Dictionary = night.rifts.back()
		await _until(func() -> bool: return _battle.elapsed >= float(rift["at"]) - 0.5)
		await _shot("%s_1_crack" % world["id"])
		await _until(func() -> bool: return rift["phase"] == NightWatch.Phase.OPEN)
		await _wait(0.7)
		await _shot("%s_2_open" % world["id"])
		await _wait(5.5)
		await _shot("%s_3_keeper" % world["id"])
		if not night.rifts.has(rift):
			pass  # 용사가 문지기를 먼저 쓰러뜨려 이미 닫혔다
		elif ("seal" in _args or i % 2 == 0) and rift["keeper"] != null:
			(rift["keeper"] as Monster).take_damage(1e9)
		else:
			rift["left"] = 0.05
		_battle._supplies.pending = 0
		await _wait(0.3)
		await _shot("%s_4_shut" % world["id"])
		await _wait(1.6)
		await _shot("%s_5_after" % world["id"])


func _until(done: Callable) -> void:
	while not done.call():
		await get_tree().process_frame


func _look(at: Vector2) -> void:
	var r := _battle._layout.camera_range
	var focus := at.clamp(r.position, r.end)
	_battle._cam.position = Vector3(focus.x, 0.0, focus.y) + _battle._cam_offset
	await _wait(0.25)


func _arg(key: String, fallback: String) -> String:
	for a: String in _args:
		if a.begins_with(key + "="):
			return a.trim_prefix(key + "=")
	return fallback


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir + label + ".png")
