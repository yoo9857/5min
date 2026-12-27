## 레이드 한 판을 실제 이동·자동 공격·설치로 검증한다. --fixed-fps 60 권장. stand는 발판과 설치만 하고 추가 공격을 피하지 않는다.
## -- [폴더] [swordsman|mage] [960|1280|1560] [ko|en|ja|zh] [clear|miss|idle|stand|focus] [iphone|motion|reel|intro|retry|skip|gems|gpu|bridges|showcase|sigil|review|embers]
## motion 은 --fixed-fps 24 로 실행한다. <폴더>_motion/에 착지·포효 66장과 첫 숨·반사·개방 126장을 이어서 저장한다.
## intro · retry · skip 은 첫 등장 · 재도전 · 건너뛰기부터 전투 시계가 시작되는 순간까지 전 프레임을 담는다.
## gems 는 --fixed-fps 24 에서 전투 시작 후 수호나무와 두 수정을 6초간 담는다.
## reel 은 python tools/verify/dragon_reel.py 로 촬영한다. 등장 장면이 끝난 뒤 첫 반동까지 용을 따라가며 찍는다.
## bridges timing은 전투를 멈추고 예열 후 시점별 GPU 렌더링 시간 60개를 기록한다.
extends Node

const LAND_FRAMES := 66
const MOTION_FRAMES := 192

var _battle: Battle
var _screen := SubViewport.new()
var _dir := ""
var _motion_dir := ""
var _motion_frame := 0
var _data := {}
var _frames := {}
var _review := {}
var _last_jaw := Vector2.ZERO
var _route := PackedVector2Array()
var _run := "clear"
var _dodge: RaidTimeline.Salvo.Strike
var _escape := Vector2.ZERO
var _results := 0
var _bad := false
var _times := { "approach": [], "landing": [], "battle": [], "sigil": [], "breath": [], "twin": [], "sweep": [] }


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run_battle.call_deferred()


func _run_battle() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := Time.get_datetime_string_from_system().replace(":", "")
	if args.size() > 0 and args[0].is_valid_filename():
		folder = args[0]
	_dir = "res://evidence/boss/%s/" % folder
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var hero := args[1] if args.size() > 1 else "swordsman"
	var lang := args[3] if args.size() > 3 else "ko"
	_run = args[4] if args.size() > 4 else "clear"
	if args.size() > 5 and args[5] == "motion" and DisplayServer.get_name() != "headless":
		_motion_dir = "res://evidence/boss/%s_motion/" % folder
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_motion_dir))
	_screen.size = Vector2i(720, int(args[2]) if args.size() > 2 else 960)
	var reel := args.size() > 5 and args[5] == "reel"
	if reel:
		_screen.size = Vector2i(1440, 1080)
	if args.size() > 5 and args[5] == "wide":
		_screen.size = Vector2i(2276, 1280)
	if args.size() > 5 and args[5] == "iphone":
		_screen.size = Vector2i(1320, 2868)
		_screen.size_2d_override = Vector2i(720, 1564)
		_screen.size_2d_override_stretch = true
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_screen.own_world_3d = true
	add_child(_screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.unlock_all = true
	Profile.open("user://verify_boss.json")
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.data.story = { "stars": { str(GameDB.bal("boss.unlock_stage", "")): 1 }, "stage": "forest_1" }
	Profile.set_setting("language", lang)
	Profile.select_class(hero)
	_data = { "hero": hero, "viewport": str(_screen.size), "lang": lang, "pilot": _run,
		"rounds": [], "builds": [], "supplies": [], "shots": _frames, "rules": GameDB.bal("boss.rules_version", 0) }
	Events.battle_ended.connect(_result)
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	var capture := args[5] if args.size() > 5 else ""
	var movie := capture in ["showcase", "gpu", "review", "embers"]
	if capture == "showcase":
		var display := TextureRect.new()
		display.texture = _screen.get_texture()
		display.size = _screen.size
		add_child(display)
	if capture == "gpu":
		RenderingServer.viewport_set_measure_render_time(_screen.get_viewport_rid(), true)
	if movie:
		_data["clips"] = []
	var route := { "mode": "boss", "class_id": hero }
	if capture == "retry":
		Profile.data.raid = { "last_side": "left" }
		route.first_side = "left"
	_battle.enter(route)
	_battle.process_mode = Node.PROCESS_MODE_PAUSABLE
	_screen.add_child(_battle)
	await get_tree().process_frame
	await get_tree().process_frame
	if _battle.state != Battle.State.RUNNING:
		push_error("Raid failed to start")
		get_tree().quit(1)
		return
	if capture == "bridges":
		await _crossings()
		await _finish()
		return
	if capture == "sigil":
		await _sigil()
		await _finish()
		return
	if capture in ["intro", "retry", "skip", "gems"]:
		await _opening(capture)
		await _finish()
		return
	_battle._upgrades._rng.seed = 27
	_battle._spawner._rng.seed = 13
	var before := Profile.currency("coins")
	var expected := Profile.raid_reward()
	var cycle := _battle.raid.timeline
	_data["casts"] = []
	cycle.salvo.struck.connect(func(kind: String, origin: Vector2, damage: float) -> void:
		_data.casts.append([snappedf(cycle.elapsed, 0.001), cycle.phase, kind, origin.x, origin.y, damage]))
	_route = MapLayout.points(cycle.cfg.sites)
	if _run == "focus":
		_route.insert(3, Vector2(-3.2, -7.45))
		_route.insert(4, Vector2(3.2, -7.45))
	_route.append_array(PackedVector2Array([Vector2(-3.0, 4.1), Vector2(3.0, 4.1), Vector2(0.0, 4.8)]))
	_battle._players[0].set_move_driver(_drive)
	if reel:
		var camera := preload("res://tools/verify/dragon_reel.gd").new()
		add_child(camera)
		_bad = not await camera.record(_battle, _screen, _dir) or _bad
		camera.queue_free()
		await _finish()
		return
	Engine.time_scale = 4.0 if _motion_dir.is_empty() and not movie else 1.0
	var last := 0
	var frames := 0
	var record_round := 0
	var filmed_phase := 0
	while _battle.state != Battle.State.ENDED and frames < 14000:
		await get_tree().process_frame
		frames += 1
		if movie:
			var reverse: bool = cycle.phase == 2 and _data.clips.size() == 2 and record_round == 0 and cycle.time >= 24.5
			if cycle.phase != filmed_phase or reverse:
				record_round = cycle.index
				filmed_phase = cycle.phase
				_data.clips.append({ "phase": cycle.phase, "start": Engine.get_frames_drawn(), "at": cycle.elapsed, "side": cycle.first })
				Engine.time_scale = 1.0
			elif record_round != 0 and cycle.index != record_round:
				_data.clips[-1]["end"] = Engine.get_frames_drawn()
				record_round = 0
				if filmed_phase == 3:
					break
				Engine.time_scale = 4.0
			if capture == "gpu" and record_round != 0:
				_sample_raid(cycle)
			var cinder := capture == "embers" and cycle.phase == 1 and cycle.salvo.current != null and cycle.salvo.current.kind == "cinder"
			if capture == "embers" and record_round == 0:
				Engine.time_scale = 1.0 if cinder else 4.0
			if capture in ["review", "embers"] and (record_round != 0 or cinder) and _battle.raid.cinema == null:
				var window_key := _ember_window(cycle) if capture == "embers" else _review_window(cycle)
				if window_key != "":
					await RenderingServer.frame_post_draw
					var frame := int(_frames.get(window_key, 0))
					_measure_motion(window_key, frame)
					var file := _dir + "%s_%04d.jpg" % [window_key, frame]
					_bad = _screen.get_texture().get_image().save_jpg(file, 0.975) != OK or _bad
					_frames[window_key] = frame + 1
		if _battle.state == Battle.State.CHOOSING_UPGRADE:
			var sheet := _battle._hud.upgrade
			var pick: Dictionary = sheet.pending_cards[0]
			for option: Dictionary in sheet.pending_cards:
				if option.target == "arrow" or option.target == "all":
					pick = option
					break
			_data.supplies.append([cycle.elapsed, pick.id])
			sheet.pick(pick)
		if last != cycle.index:
			last = cycle.index
			_data.rounds.append({ "index": last, "phase": cycle.phase, "start_hp": cycle.hp })
			print("round ", last, " phase ", cycle.phase, " hp ", cycle.hp, " stone ", _battle._circle.hp)
		_data.rounds[-1]["end_hp"] = cycle.hp
		_data.rounds[-1]["stone"] = _battle._circle.hp
		_data.rounds[-1]["hero"] = _battle._players[0].hp
		if DisplayServer.get_name() != "headless" and not movie:
			var label := _moment(cycle)
			var still := label != "" and not _frames.has(label)
			var record := not _motion_dir.is_empty() and _recording(cycle)
			if still or record:
				await RenderingServer.frame_post_draw
				var image := _screen.get_texture().get_image()
				if still:
					_frames[label] = snappedf(cycle.elapsed, 0.001)
					_save(image, _dir + label + ".png")
				if record:
					_save(image, _motion_dir + "%03d.png" % _motion_frame)
					_motion_frame += 1
					if _motion_frame == MOTION_FRAMES:
						Engine.time_scale = 4.0
	Engine.time_scale = 1.0
	if movie:
		_bad = _bad or filmed_phase != 3 or not _data.clips[-1].has("end")
		if capture == "gpu":
			_summarize_gpu()
		elif capture in ["review", "embers"]:
			_data["motion"] = _review
			var keys := ["single", "twin", "left", "right", "last", "meteor", "cross"]
			if capture == "embers":
				keys.append_array(["cinder", "rain", "rake", "ring", "nova"])
			for key: String in keys:
				_bad = _bad or int(_frames.get(key, 0)) < 60
		_data["ok"] = not _bad
		JsonIO.write(_dir + "summary.json", _data, false)
		print("showcase ", _data.clips)
		await _finish()
		return
	if DisplayServer.get_name() != "headless":
		for i: int in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save(_screen.get_texture().get_image(), _dir + "result.png")
	if not _motion_dir.is_empty():
		_data["motion_frames"] = _motion_frame
		_bad = _bad or _motion_frame != MOTION_FRAMES
	_data["coins"] = Profile.currency("coins") - before
	_data["best_ms"] = Profile.raid_best_ms()
	_data["results"] = _results
	var won: bool = _data.get("outcome") == "victory"
	_bad = _bad or _results != 1 or won != (_run not in ["idle", "stand"]) or int(_data.coins) != (expected if won else 0)
	_bad = _bad or _battle._hud.result._raid == null or not _battle._hud.result._raid._receipt.get("ok", false)
	_data["ok"] = not _bad
	JsonIO.write(_dir + "summary.json", _data, false)
	print("boss_shots ", ProjectSettings.globalize_path(_dir), " ", JSON.stringify(_data))
	await _finish()


func _measure_motion(key: String, frame: int) -> void:
	if not _review.has(key):
		_review[key] = { "overlap_frames": 0, "outside": 0, "max_numbers": 0, "boss_frames": 0, "jaw_step": 0.0, "steps": 0 }
	var info: Dictionary = _review[key]
	var dragon := _battle.raid.keeper.dragon
	var jaw := _battle._cam.unproject_position(dragon.mouth_point())
	if frame > 0 and (dragon._progress < 1.0 or dragon._state == "torrent"):
		var distance := jaw.distance_to(_last_jaw)
		info.steps += 1
		if info.jaw_step < distance:
			info.jaw_step = distance
			info.jaw_frame = frame
	_last_jaw = jaw
	var boxes: Array[Rect2] = []
	var fx := _battle._fx
	var clash := false
	var boss := false
	for i: int in fx._text_runs.size():
		var run := fx._text_runs[i]
		if run.is_empty() or not fx._texts[i].visible or fx._texts[i].modulate.a < 0.05:
			continue
		var bounds: Rect2 = run.bounds
		if run.boss and not _screen.get_visible_rect().encloses(bounds):
			info.outside += 1
		for box: Rect2 in boxes:
			clash = clash or bounds.intersects(box)
		boss = boss or run.boss
		boxes.append(bounds)
	info.max_numbers = maxi(info.max_numbers, boxes.size())
	info.boss_frames += int(boss)
	info.overlap_frames += int(clash)


## 비늘 파괴 후의 낙진은 통상 녹화를 건너뛰는 회차에서 나온다. 공격 시계로 잘라 전후를 맞춘다.
func _ember_window(c: RaidTimeline) -> String:
	var skill := c.salvo.current
	if skill != null:
		var age := c.time - skill.at
		if skill.kind == "cinder" and c.phase == 1:
			return "cinder" if age >= -1.20 else ""
		if c.phase == 1 and skill.kind in ["rake", "ring", "nova"] and age >= -1.12:
			return skill.kind
		if c.phase == 2 and skill.kind == "meteor" and skill.at < 7.0 and age >= -1.42:
			return "rain"
	return _review_window(c)


## review 모드는 실전 속도의 공격 전후만 저장한다. 좌우 쓸어내기는 같은 공격 시각을 기준으로 비교한다.
func _review_window(c: RaidTimeline) -> String:
	if c.phase > 1 and c.time >= 24.8 and c.time < 29.98:
		return "last" if c.phase == 3 else ("left" if c.first == 0 else "right")
	if c.phase != 2 and c.time >= 11.75 and c.time < 16.65:
		return "single" if c.phase == 1 else "twin"
	if c.phase == 2 and c.time >= 6.65 and c.time < 9.6:
		return "cross"
	if c.phase == 1 and c.time >= 1.0 and c.time < 4.0:
		return "meteor"
	return ""


## 같은 발판 재질을 가림 없는 정사영으로 촬영한다. 60fps로 각인 준비 전 구간과 폭발을 재생한다.
func _sigil() -> void:
	_battle.raid.cut_entrance()
	_battle.process_mode = Node.PROCESS_MODE_DISABLED
	_screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var cfg := _battle.raid.timeline.cfg
	var mat := _battle.raid.stage._mats[0].duplicate() as ShaderMaterial
	mat.set_shader_parameter("blast", float(cfg.blast_radii.max()))
	var view := SubViewport.new()
	view.size = Vector2i(864, 864)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.055
	cam.position.z = 2
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("10090c")
	view.add_child(cam)
	var panel := MeshInstance3D.new()
	panel.mesh = QuadMesh.new()
	panel.material_override = mat
	view.add_child(panel)
	var wind := float(cfg.echo_sec) - float(cfg.lock_sec)
	var count := roundi(60.0 * (wind + RaidArena.IMPACT_SEC))
	var samples := []
	for i: int in count:
		var at := i / 60.0
		mat.set_shader_parameter("clock", float(cfg.lock_sec) + at)
		mat.set_shader_parameter("danger", maxf(0.0001, at / wind) if at < wind else 0.0)
		mat.set_shader_parameter("impact", 1.0 - (at - wind) / RaidArena.IMPACT_SEC if at >= wind else 0.0)
		await RenderingServer.frame_post_draw
		var pic := view.get_texture().get_image()
		_bad = pic.save_jpg(_dir + "%04d.jpg" % i, 0.99) != OK or _bad
		if at < wind and i % 30 == 0:
			var lit := 0
			for y: int in range(48, 816, 4):
				for x: int in range(48, 816, 4):
					var pixel := pic.get_pixel(x, y)
					if pixel.r > 0.75 and pixel.g < 0.65 and pixel.b < 0.55:
						lit += 1
			samples.append(lit)
	_bad = _bad or samples.size() < 5 or samples[-1] <= samples[0] * 3 or samples[2] <= samples[0]
	JsonIO.write(_dir + "summary.json", { "frames": count, "lead": wind, "red_samples": samples, "ok": not _bad }, false)
	view.queue_free()


## 녹화와 동일한 세 단계의 정상 속도 구간만 측정한다. PNG 읽기와 동영상 인코딩은 하지 않는다.
func _sample_raid(c: RaidTimeline) -> void:
	var film := _battle.raid.cinema
	var impact := c.time - float(c.cfg.echo_sec)
	var swipe := c.time - float(c.cfg.sweep_sec)
	var key := "battle"
	if film != null:
		if film.clock < 0.65:
			return
		key = "approach" if film.beat == RaidCinema.Beat.FLIGHT else "landing"
	elif c.time >= float(c.cfg.lock_sec) and impact < -RaidKeeper.BREATH_LEAD:
		key = "sigil"
	elif impact >= -RaidKeeper.BREATH_LEAD and impact < RaidKeeper.BREATH_TAIL:
		key = "twin" if c.phase == 3 else "breath"
	elif c.phase > 1 and not c.broken and swipe >= -RaidKeeper.SWEEP_LEAD and swipe < RaidKeeper.SWEEP_TAIL:
		key = "sweep"
	_times[key].append(RenderingServer.viewport_get_measured_render_time_gpu(_screen.get_viewport_rid()))


func _summarize_gpu() -> void:
	for key: String in _times:
		var series: Array = _times[key]
		series.sort()
		if series.is_empty():
			_bad = true
			continue
		_data[key] = { "median_ms": series[series.size() >> 1], "p95_ms": series[floori(series.size() * 0.95)], "n": series.size() }
	_data["gpu"] = RenderingServer.get_video_adapter_name()



func _crossings() -> void:
	_battle.raid.cut_entrance()
	_battle._hud.visible = false
	_battle.process_mode = Node.PROCESS_MODE_DISABLED
	var layout := _battle._layout
	var camera := _battle._cam
	var game_basis := camera.global_basis
	var game_fov := camera.fov
	var hero := _battle._players[0]
	var home := hero.global_position
	var rid := _screen.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var timing := "timing" in OS.get_cmdline_user_args()
	if timing:
		_data["adapter"] = RenderingServer.get_video_adapter_name()
		_data["warmup_frames"] = 90
		for frame: int in 90:
			await RenderingServer.frame_post_draw
	var index := 0
	for bridge: Dictionary in layout.bridges():
		var center: Vector2 = bridge.center
		var axis: Vector2 = bridge.dir
		var data := []
		var start := _bridge_walk_limit(center, center - axis * (float(bridge.back) + 0.67))
		var end := _bridge_walk_limit(center, center + axis * (float(bridge.front) + 0.67))
		var inbound := _walk_bridge(start, end)
		var outbound := _walk_bridge(end, start)
		_bad = not inbound.ok or not outbound.ok or _bad
		var play := {}
		_battle._hud.visible = true
		for t: float in [0.2, 0.56, 1.0]:
			var pos := start.lerp(end, t)
			hero.global_position = Vector3(pos.x, layout.height_at(pos), pos.y)
			camera.global_basis = game_basis
			camera.fov = game_fov
			camera.global_position = _battle._camera_goal(pos)
			var samples := PackedFloat32Array()
			for frame: int in (76 if timing else 3):
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				if timing and frame >= 16:
					var elapsed := RenderingServer.viewport_get_measured_render_time_gpu(rid)
					if elapsed > 0.0:
						samples.append(elapsed)
			var key := "%d_play_%d" % [index, roundi(t * 100.0)]
			_bad = _screen.get_texture().get_image().save_png(_dir + key + ".png") != OK or _bad
			play[key] = {
				"draws": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
				"primitives": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			}
			if not samples.is_empty():
				samples.sort()
				play[key]["samples"] = samples.size()
				play[key]["median_ms"] = samples[samples.size() >> 1]
				play[key]["p95_ms"] = samples[floori(samples.size()*0.95)]
		_battle._hud.visible = false
		hero.global_position = home
		for sign_z: float in [-1.0, 1.0]:
			var endpoint := center + axis * sign_z * float(bridge.back if sign_z < 0.0 else bridge.front)
			var forward := Vector3(axis.x, 0.0, axis.y) * sign_z
			var right := forward.cross(Vector3.UP)
			var aim := Vector3(endpoint.x, float(bridge.deck), endpoint.y)
			camera.fov = 49.0
			var camera_side := 1.0 if sign_z > 0.0 else -1.0
			camera.look_at_from_position(aim + 2.88 * camera_side * forward + 1.13 * right + 2.26 * Vector3.UP, aim - 0.18 * forward)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var label := "%d_%s" % [index, "back" if sign_z < 0.0 else "front"]
			var img := _screen.get_texture().get_image()
			_bad = img.save_png(_dir + label + ".png") != OK or _bad
			var section := []
			for step: int in range(-5, 13):
				var p := endpoint + axis * sign_z * (step * 0.125)
				section.append([step * 0.125, layout.height_at(p), layout.ground_height_at(p)])
			data.append({ "end": label, "position": [endpoint.x, endpoint.y], "cross_section": section })
		_data["bridge_%d" % index] = { "deck": bridge.deck, "axis": [axis.x, axis.y], "sections": data, "inbound": inbound, "outbound": outbound, "play": play }
		index += 1
	_bad = _bad or index == 0
	_data["ok"] = not _bad
	JsonIO.write(_dir + "summary.json", _data, false)
	print("bridge shots=", index * 2, " ok=", _data["ok"])



func _bridge_walk_limit(center: Vector2, target: Vector2) -> Vector2:
	var bounds := _battle._layout.move_bounds().grow(-0.04)
	if bounds.has_point(target):
		return target
	var low := 0.0
	var high := 1.0
	for i: int in 12:
		var middle := (low + high) * 0.5
		if bounds.has_point(center.lerp(target, middle)):
			low = middle
		else:
			high = middle
	return center.lerp(target, low)


func _walk_bridge(start: Vector2, end: Vector2) -> Dictionary:
	var hero := _battle._players[0]
	var layout := _battle._layout
	var original := hero.global_position
	var direction := start.direction_to(end)
	var step := 1.0 / 60.0
	var max_step := 0.0
	hero.global_position = Vector3(start.x, layout.height_at(start), start.y)
	hero.set_move_driver(func() -> Vector2: return direction)
	for i: int in 360:
		var before := hero.global_position
		hero._move(step)
		var p := hero.global_position
		max_step = maxf(max_step, absf(before.y - p.y))
		if (Vector2(p.x, p.z) - end).dot(direction) >= 0.0:
			hero.set_move_driver(Callable())
			hero.global_position = original
			return { "ok": max_step < 0.16, "steps": i + 1, "max_step": max_step }
	hero.set_move_driver(Callable())
	hero.global_position = original
	return { "ok": false, "steps": 360, "max_step": max_step }


func _opening(capture: String) -> void:
	var raid := _battle.raid
	var frames := []
	var camera := _battle._cam
	var dragon := raid.keeper.dragon
	var post := 0
	var heard := false
	var post_frames := 144 if capture == "gems" else 9
	if capture == "gems":
		raid.cut_entrance()
	while post < post_frames and frames.size() < 1500:
		await RenderingServer.frame_post_draw
		var film := raid.cinema
		if film == null:
			post += 1
		elif capture == "skip" and film.clock >= 1.45:
			film.skip()
		var head := camera.unproject_position(dragon.head_point())
		var chest := camera.unproject_position(dragon.heart_point())
		heard = heard or (film != null and film._voice != null and film._voice.playing)
		var image := _screen.get_texture().get_image()
		if image.save_jpg(_dir + "%04d.jpg" % frames.size(), 0.956) != OK:
			_bad = true
			break
		frames.append([snappedf(film.clock, 0.0001) if film != null else -1.0,
				dragon._cut if dragon.visible else "-", dragon._state, head.x, head.y, chest.x, chest.y,
				camera.fov, dragon._clip, raid.timeline.elapsed])
		await get_tree().process_frame
	_bad = _bad or post != post_frames or raid.timeline.elapsed <= 0.0 or not _battle._hud.visible
	_data["frames"] = frames
	_data["sound"] = heard
	_data["ok"] = not _bad
	JsonIO.write(_dir + "summary.json", _data, false)
	print("opening ", capture, " frames=", frames.size(), " ready=", not _bad)


func _finish() -> void:
	get_tree().paused = false
	_battle.queue_free()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit(1 if _bad else 0)


func _result(_won: bool, _reason: String, summary: Dictionary) -> void:
	_results += 1
	_data["outcome"] = summary.outcome
	_data["attempts"] = summary.rounds
	_data["elapsed"] = summary.survived_sec
	_data["kills"] = summary.kills


func _recording(c: RaidTimeline) -> bool:
	var film := _battle.raid.cinema
	if film != null:
		return _motion_frame < LAND_FRAMES and film.clock >= float(c.cfg.intro.land_sec) - 0.45
	return c.index == 1 and c.time >= float(c.cfg.lock_sec) - 0.2 and _motion_frame < MOTION_FRAMES


func _moment(c: RaidTimeline) -> String:
	var film := _battle.raid.cinema
	if film != null:
		match film.beat:
			RaidCinema.Beat.FLIGHT:
				if film.clock >= float(c.cfg.intro.turn_sec) + 0.2 and film.clock < float(c.cfg.intro.black_sec) - 0.1:
					return "intro_1"
				if film.clock >= 1.3 and film.clock < float(c.cfg.intro.turn_sec):
					return "intro_0"
			RaidCinema.Beat.LAND:
				if film._struck:
					return "intro_land"
				if film._scene() >= float(c.cfg.intro.cuts.brake) + 0.1:
					return "intro_2"
			RaidCinema.Beat.ROAR:
				if film._scene() >= float(c.cfg.intro.cuts.r_peak) + 0.5:
					return "intro_roar"
		return ""
	var echo := float(c.cfg.echo_sec)
	var mark := c.salvo.current
	if mark != null:
		var age := c.time - mark.at
		if age >= -0.56 and age < -0.42:
			return "warn_%s_%d" % [mark.kind, c.phase]
		if age >= 0.08 and age < 0.21:
			return "hit_%s_%d" % [mark.kind, c.phase]
	if c.time >= echo - 0.12 and c.time < echo + 0.05:
		if c.index == 1:
			return "breath"
		if c.phase == 3 and c.locked.size() == 2:
			return "twin_breath"
	var swipe := c.time - float(c.cfg.sweep_sec)
	if c.phase > 1 and not c.broken:
		if swipe >= 0.1 and swipe < 0.32:
			return "sweep_fire"
		if swipe >= 0.61 and swipe < 0.79:
			return "sweep_mid_%d" % c.phase
		if swipe >= 1.11 and swipe < 1.23:
			return "sweep_end_%d" % c.phase
		if swipe >= -0.36 and swipe < -0.20:
			return "sweep_cast_%d" % c.phase
	if c.phase == 3 and c.locked.size() == 2 and c.time >= float(c.cfg.lock_sec) and c.time < echo:
		var progress := inverse_lerp(float(c.cfg.lock_sec), echo, c.time)
		for step: int in [8, 24, 48, 64, 80, 94]:
			if progress >= step * 0.01 and progress < step * 0.01 + 0.04:
				return "seal_%02d" % step
	if c.index == 1:
		if c.time > 0.25 and c.time < 1.0:
			return "entrance"
		if c.hold > 0.12:
			return "charging"
		if c.time >= 12.7 and c.time < 14.0:
			return "exit"
		if c.time >= echo + 0.08 and c.time < echo + 0.22:
			return "breath_impact"
		if c.time >= echo + 0.61 and c.time < echo + 0.76 and c.reflected:
			return "echo"
		if c.time >= 16.6 and c.time < 20.0:
			return "attack" if c.reflected else "miss"
	if c.phase > 1 and c.time > 25.9 and c.time < 27.0 and not c.broken:
		return "sweep"
	if c.phase == 3 and c.time > 1.0 and c.time < 3.0:
		return "double"
	if c.phase == 3 and c.locked.size() == 1 and c.time > 4.7:
		return "second"
	if c.phase == 3 and c.time > 13.0 and c.time < 14.0:
		return "both"
	if c.broken and c.phase < 3:
		return "shell"
	return ""


func _save(image: Image, path: String) -> void:
	if image.save_png(path) != OK:
		_bad = true


func _drive() -> Vector2:
	var c := _battle.raid.timeline
	var hero := _battle._players[0].global_position
	var p := Vector2(hero.x, hero.z)
	if _run == "idle" or (_run == "miss" and c.index == 1):
		return Vector2.ZERO
	var goal := Vector2(0, -5.4)
	if c.target() >= 0:
		goal = c.pads[c.target()]
	elif not _route.is_empty() and _battle._wallet.gold >= int(GameDB.towers.arrow.cost) and (c.time < 11.0 or c.broken):
		goal = _route[0]
		if p.distance_to(goal) < 0.12:
			var built := _battle.request_build("arrow")
			_data.builds.append([c.elapsed, p.x, p.y, built])
			_bad = _bad or not built
			_route.remove_at(0)
	elif c.broken:
		goal = Vector2(0, -2.3)
	if _run != "stand":
		goal = _avoid(c, p, goal)
	var step := float(_battle._players[0].stats.move_speed) * get_physics_process_delta_time()
	return ((goal - p) / maxf(step, 0.001)).limit_length() if p.distance_to(goal) > 0.09 else Vector2.ZERO


## 0.4초 반응 뒤 보이는 예고만 피한다. 다가올 공격 좌표는 읽지 않으며 이동과 무적은 실제 용사와 같다.
func _avoid(c: RaidTimeline, p: Vector2, goal: Vector2) -> Vector2:
	if c.phase > 1 and not c.broken and c.time >= float(c.cfg.fade_sec) + 0.4 and c.time < float(c.cfg.sweep_sec):
		goal.x = (0.75 - c.sweep_gap()) * (1.0 if c.first == 0 else -1.0)
	if c.time >= float(c.cfg.lock_sec) + 0.4 and c.time < float(c.cfg.echo_sec) and c.blast_hits(goal):
		goal = Vector2(c.cfg.boss_at[0], c.cfg.boss_at[1]) + Vector2.DOWN * 0.35
	var s := c.salvo.current
	if s == null or s.fired or c.time < s.at - s.lead + 0.4:
		return goal
	if _dodge == s:
		return _escape
	var speed := float(_battle._players[0].stats.move_speed)
	var reach := (s.at - c.time - 0.1) * speed
	if s.distance(p.move_toward(goal, maxf(0, reach))) >= 0.48 and s.distance(goal) >= 0.48:
		return goal
	_dodge = s
	_escape = p
	var best := INF
	var bounds := _battle._layout.move_bounds()
	for k: int in range(0, floori(reach / 0.35) + 1):
		var stride := 0.35 * k
		for direction: int in 32:
			var option := p + Vector2.from_angle(direction * TAU / 32.0) * stride
			if not bounds.has_point(option) or s.distance(option) < 0.48:
				continue
			var cost := option.distance_to(goal) + stride * 0.35
			if cost < best:
				best = cost
				_escape = option
	return _escape
