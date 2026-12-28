## 긴 밤 증거 → evidence/night_<시각>/: 전용 전장의 자리(마법진 · 시계판 · 관문 · 봉인 · 강) · 여섯 시대의 틈(갈라짐 → 열림 → 문지기 → 닫힘/상처) · 가로와 세로.
##   godot --path . res://tools/verify/night_shots.tscn -- [map] [rift] [tall] [world=frost] [lang=ko] [heat]
##   film = 갈라짐부터 닫힘까지를 초당 30장으로 (`--fixed-fps 30` 과 함께, 뒤에 ffmpeg 로 묶고 그림은 지운다)
##   gpu = 찍지 않고 재기만: 틈을 켰다 껐다 하며 단계마다 그래픽 칩 시간(ms)의 차이 (3D 를 두 배 해상도로 그린다)
##   movie = film 을 그림으로 저장하지 않는다: `--write-movie <파일>.avi` 로 소리까지 담을 때 (시작 프레임을 적는다)
##   miss = 문지기를 놓쳤을 때 (없으면 쓰러뜨려 닫는다)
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
		var slot := i % night._slots.size()
		var gate := night._slots[slot]
		var hero := _battle._players[0]
		hero._invuln = 1e9  # 쓰러지면 남은 장면에 결과 창이 찍힌다
		var at := _battle._layout.gate_position(gate)
		hero.global_position = Vector3(at.x + 2.6, _battle._layout.height_at(at + Vector2(2.6, 3.4)), at.y + 3.4)
		_battle._cam.position = _battle._camera_goal(Vector2(hero.global_position.x, hero.global_position.z))
		var lead := float(GameDB.bal("endless.rift.omen_sec", 5.0))
		night._stir({ "at": _battle.elapsed + lead, "world": world, "slot": slot })
		var rift: Dictionary = night.rifts.back()
		if "gpu" in _args:
			await _gauge(rift, lead)
			continue
		if "film" in _args:
			await _film(rift, lead)
			continue
		for share: float in [0.35, 0.7, 0.97]:
			await _until(func() -> bool: return _battle.elapsed >= float(rift["at"]) - lead * (1.0 - share))
			await _shot("%s_1_crack_%d" % [world["id"], roundi(share * 100)])
		await _until(func() -> bool: return rift["phase"] == NightWatch.Phase.OPEN)
		var full := float(rift["left"])
		for sec: float in [0.08, 0.3, 0.9, 1.7, 2.3]:
			await _until(func() -> bool: return full - float(rift["left"]) >= sec)
			await _shot("%s_2_open_%03d" % [world["id"], roundi(sec * 100)])
		await _until(func() -> bool: return rift["keeper"] != null)
		var keeper := rift["keeper"] as Monster
		keeper.max_hp = 1e7
		keeper.hp = 1e7
		await _wait(1.0)
		await _shot("%s_3_keeper_a" % world["id"])
		for k: int in 5:
			keeper.take_damage(1.4e6)
			await _wait(0.12)
			await _shot("%s_3_keeper_hit%d" % [world["id"], k])
		await _wait(2.0)
		await _shot("%s_3_keeper_worn" % world["id"])
		if "miss" in _args:
			rift["left"] = 0.01
		else:
			keeper.take_damage(1e9)
		var began := Time.get_ticks_msec()
		for sec: float in [0.12, 0.35, 0.5, 0.62, 0.8, 1.1, 1.9]:
			_battle._supplies.pending = 0
			await _until(func() -> bool: return Time.get_ticks_msec() - began >= int(sec * 1000.0))
			await _shot("%s_4_shut_%03d" % [world["id"], roundi(sec * 100)])
		await _wait(1.6)
		await _shot("%s_5_after" % world["id"])


## 문지기를 4초 동안 베어 쓰러뜨리며 닫힌 뒤 2.5초까지
func _film(rift: Dictionary, lead: float) -> void:
	await _until(func() -> bool: return _battle.elapsed >= float(rift["at"]) - lead)
	var fought := 0.0
	var after := 0.0
	var k := 0
	while after < 2.5:
		await RenderingServer.frame_post_draw
		if k == 0:
			print("film_from %d" % Engine.get_frames_drawn())
		if "movie" not in _args:
			get_viewport().get_texture().get_image().save_jpg(_dir + "f%04d.jpg" % k, 0.92)
		k += 1
		_battle._supplies.pending = 0
		if rift["phase"] == NightWatch.Phase.OPEN and rift["keeper"] != null:
			var keeper := rift["keeper"] as Monster
			if fought == 0.0:
				keeper.max_hp = 1e7
				keeper.hp = 1e7
			fought += 1.0 / 30.0
			if int(fought * 30.0) % 12 == 0:
				if "miss" in _args and fought > 3.0:
					rift["left"] = 0.01
				else:
					keeper.take_damage(1e6)
		elif rift["phase"] != NightWatch.Phase.OPEN and fought > 0.0:
			after += 1.0 / 30.0


## 여덟 프레임마다 틈을 켜고 끄며 잰다. 바꾼 직후 넷은 앞 장면의 값이 섞여 버린다
func _gauge(rift: Dictionary, lead: float) -> void:
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 120
	get_viewport().scaling_3d_scale = 2.0
	var look := rift["look"] as Node3D
	var sums := {}
	var k := 0
	var full := 0.0
	var shut := 0.0
	while shut < 1.2:
		await RenderingServer.frame_post_draw
		_battle._supplies.pending = 0
		k += 1
		var step := "1 갈라짐"
		if rift["phase"] == NightWatch.Phase.OPEN:
			full = maxf(full, float(rift["left"]))
			step = "2 터짐" if full - float(rift["left"]) < 1.6 else "3 열려 있음"
			if full - float(rift["left"]) > 6.0 and rift["keeper"] != null:
				(rift["keeper"] as Monster).take_damage(1e12)
		elif rift["phase"] != NightWatch.Phase.OMEN:
			step = "4 닫힘"
			shut += get_process_delta_time()
		if not is_instance_valid(look):
			break
		var on := int(k / 8.0) % 2 == 0
		look.visible = on
		if k % 8 >= 4:
			var row: Dictionary = sums.get_or_add(step, { true: [], false: [] })
			(row[on] as Array).append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	for step: String in sums:
		var both: Dictionary = sums[step]
		var mid := func(list: Array) -> float:
			list.sort()
			return float(list[int(list.size() / 2.0)]) if not list.is_empty() else 0.0
		var with_it: float = mid.call(both[true])
		var bare: float = mid.call(both[false])
		print("gpu %s %s: 전체 %.2f ms · 틈 %.2f ms (%s, %s)" % [rift["world"]["id"], step, with_it, with_it - bare, RenderingServer.get_video_adapter_name(), str(get_viewport().get_visible_rect().size)])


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
