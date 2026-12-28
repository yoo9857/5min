## godot --path . --fixed-fps 60 --resolution 720x1280 res://tools/verify/arrival_shots.tscn
## 별도 로컬 프로필에서 시작 → 출전 → 복귀 → 레이드와 무한 모드를 실제로 전환한다.
extends Node

const Arrival := preload("res://game/app/arrival.gd")
const DIR := "res://evidence/startup/"
var stage := Node.new()
var logbook := {}
var issues: Array[String] = []
var quick := false
var movie := false
var live := false
var _delayed := false
var _saw_wait := false
var _rendered := PackedFloat32Array()
var _last_render := 0
var _phase := ""
var _stalls: Array = []


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	quick = "quick" in OS.get_cmdline_user_args()
	movie = "movie" in OS.get_cmdline_user_args()
	_delayed = "delayed" in OS.get_cmdline_user_args()
	live = "live" in OS.get_cmdline_user_args()
	quick = quick or live
	if DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	if not movie:
		get_window().size = Vector2i(1280,720) if "wide" in OS.get_cmdline_user_args() else Vector2i(720,1280)
		await _wait(3)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://arrival_%d.json" % Time.get_ticks_usec())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = true
	Profile.set_setting("language","ko")
	Profile.set_setting("landscape","wide" in OS.get_cmdline_user_args())
	Profile.select_class("priest")
	var stars := {}
	for id: String in GameDB.stage_ids():
		if id == "pass_3":
			break
		stars[id] = 3
	Profile.data.story = {"stage":"pass_3","stars":stars}
	Router.stage = stage
	add_child(stage)
	stage.add_child((load(Routes.BOOT) as PackedScene).instantiate())
	await get_tree().process_frame
	await _transition("launch",Routes.LOBBY)
	if not (stage.get_child(-1) is Lobby):
		get_tree().quit(1)
		return
	var lobby := stage.get_child(-1) as Lobby
	lobby._attendance.hide()
	lobby.consent.hide()
	await _wait(54 if movie else 32)
	await _shot("home")
	lobby._battle_page.start_button.pressed.emit()
	await _transition("story", Routes.BATTLE)
	if not (stage.get_child(-1) is Battle):
		get_tree().quit(1)
		return
	await _wait(87 if movie else 38)
	await _shot("field")
	var game := stage.get_child(-1) as Battle
	_check(game.stage_id == "pass_3" and game._class_id == "priest","story_parameters")
	_check(game._warm_towers.get_child_count()==Battle.deck_basic().size()+game._hero_defs.size(),"warmed_once")
	_check(game._upgrades != null and not game._layout._place.is_empty(),"placement_ready")
	game._to_lobby()
	await _transition("return",Routes.LOBBY)
	lobby = stage.get_child(-1) as Lobby
	lobby._attendance.hide()
	lobby.consent.hide()
	lobby._boss.open()
	await _wait(47 if movie else 30)
	await _shot("guide")
	var config := GameDB.balance["backend"] as Dictionary
	var original: float = config.local_delay_sec
	if _delayed:
		config.local_delay_sec = 2.1
	lobby._boss.launch_button.pressed.emit()
	await _transition("raid",Routes.BATTLE)
	config.local_delay_sec = original
	if _delayed:
		_check(_saw_wait,"delayed_confirmation")
		var raid_game := stage.get_child(-1) as Battle
		_check(raid_game != null and raid_game.state==Battle.State.RUNNING and raid_game.raid.keeper!=null,"delayed_admitted")
	await _wait(204 if movie else 54)
	await _shot("dragon")
	if not quick and not movie:
		Router.goto(Routes.LOBBY)
		await _transition("back",Routes.LOBBY)
		Profile.select_class("swordsman")
		lobby = stage.get_child(-1) as Lobby
		lobby.start_endless()
		await _transition("night",Routes.BATTLE)
		await _wait(14)
		await _shot("endless")
		await _previews()
	Router.stage = null
	stage.queue_free()
	Sfx.stop("sortie")
	await _wait(10)
	var output := "live.json" if live else ("film.json" if movie else "result.json")
	if _delayed:
		output = "delayed.json"
	JsonIO.write(DIR+output,{"flows":logbook,"issues":issues,"errors":GameLog.error_count},false)
	print("ARRIVAL ",logbook.size()," ",issues," errors=", GameLog.error_count)
	get_tree().quit(0 if issues.is_empty() and GameLog.error_count==0 else 1)


func _after_render() -> void:
	var now := Time.get_ticks_usec()
	var dt := (now-_last_render)*.001
	_last_render = now
	_rendered.append(dt)
	if dt>=28.0:
		_stalls.append([_rendered.size(),_phase,snappedf(dt,.1)])


func _transition(tag: String, to: String) -> void:
	if not Router.busy:
		await _wait(2)
	var prev := 0.0
	var frames := 0
	var mounted := false
	var begin := Time.get_ticks_msec()
	var spent := 0.0
	var last := Time.get_ticks_usec()
	var samples := PackedFloat32Array()
	var turning := PackedFloat32Array()
	if live:
		_last_render = Time.get_ticks_usec()
		_rendered = PackedFloat32Array()
		_stalls = []
		RenderingServer.frame_post_draw.connect(_after_render)
	while Router.busy and frames < 480:
		var view := Router._view as Arrival
		if view == null:
			break
		_check(view.visible and not Router._loading_box.visible and Router._overlay.mouse_filter == Control.MOUSE_FILTER_STOP,tag+"_mask")
		_check(view._lit >= prev and (view.mounted or view._lit < 1.0),tag+"_bar")
		prev = view._lit
		if _delayed and tag=="raid" and not _saw_wait and view.message==T.t("boss.error.wait"):
			_saw_wait = true
			_check(not view.mounted and view._lit < 1. and view._field.visible,"awaiting_raid")
			await _shot("waiting")
		if live:
			_phase = "fade" if view.mounted else "preload"
			if stage.get_child(-1) is Battle and to==Routes.BATTLE and not view.mounted:
				var battle := stage.get_child(-1) as Battle
				if battle.entry != null:
					_phase = str(battle.entry.Step.keys()[battle.entry._step])
		if live and frames > 0:
			var now := Time.get_ticks_usec()
			var elapsed_ms := float(now-last)*0.001
			samples.append(elapsed_ms)
			if view._sky.visible and view._age < Arrival.REVEAL:
				turning.append(elapsed_ms)
			last = now
		if not live and tag == "launch" and frames in [1,10,30,54,84]:
			_check(view._sky.visible,tag+"_turning")
			await _shot("dawn_"+str(frames))
		if not live and tag=="launch" and frames in [76,95,111,132]:
			await _shot("iris_"+str(frames))
		if frames == (122 if tag=="launch" else 34):
			await _shot(tag)
		if view.mounted and not mounted:
			mounted = true
			_check(not view._sky.visible and (view._wind.texture != null or view._field.texture != null),tag+"_art")
			if to == Routes.LOBBY:
				var home := stage.get_child(-1) as Lobby
				_check(home != null and home._page_host.get_child_count()==Lobby.TABS.size(),tag+"_tabs")
				_check(home != null and is_equal_approx(home.entry.completion(),1.) and home.click_fx != null,tag+"_controls")
			_check(view._lights.visible and view._assembled>0.99,tag+"_lights")
			await _shot(tag+"_ready")
		if stage.get_child(-1) is Battle and to == Routes.BATTLE:
			spent = (stage.get_child(-1) as Battle).elapsed
		frames += 1
		await get_tree().process_frame
	_check(mounted and not Router.busy and Router.current_path == to, tag+"_swapped")
	_check(is_zero_approx(spent) and stage.get_child(-1).can_process(),tag+"_playable_on_arrival")
	var reading := not (Router._view as Arrival)._idle()
	_check(not Router._view.visible and Router._view.is_processing() == reading and Router._overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE,tag+"_released")
	var released := Router._view as Arrival
	_check(released._wind.texture == null and released._field.texture == null, tag+"_freed_art")
	_check(not released._lights.visible and released._figures._nameplate.texture==null and released._figures._guardian.texture==null,tag+"_freed_effects")
	logbook[tag] = {"frames":frames,"ms_with_captures":Time.get_ticks_msec()-begin,"elapsed_behind_view":spent}
	if live:
		RenderingServer.frame_post_draw.disconnect(_after_render)
		logbook[tag]["transition"] = _timing(samples)
		if to==Routes.BATTLE:
			print("FRAMES ",tag," ",_stalls)
			logbook[tag]["drawn_ms"] = Array(_rendered)
			logbook[tag]["drawn"] = _timing(_rendered.duplicate())
		if tag == "launch":
			logbook[tag]["sky"] = _timing(turning)
	var summary: Dictionary = logbook[tag].duplicate()
	summary.erase("drawn_ms")
	print("ARRIVAL ",tag," ",summary)


func _timing(samples: PackedFloat32Array) -> Dictionary:
	if samples.is_empty():
		return {}
	samples.sort()
	var last := samples.size()-1
	return {"samples":samples.size(),"median_ms":samples[last >> 1],"p95_ms":samples[ceili(last*0.95)],"max_ms":samples[last]}


func _previews() -> void:
	var view := Router._view as Arrival
	var window := get_window()
	Router._overlay.modulate.a = 1.0
	for dim: Vector2i in [Vector2i(720,960),Vector2i(720,1560),Vector2i(1280,720)]:
		window.size = dim
		await _wait(6)
		for lang: String in GameDB.locales():
			Profile.set_setting("language",lang)
			var prefix := lang+"_"+str(dim.y)
			await _preview(view,prefix+"_opening","",Routes.LOBBY,{})
			await _preview(view,prefix+"_mission",Routes.LOBBY,Routes.BATTLE,{"class_id":"archivist","stage_id":"pass_3"})
	Profile.set_setting("language","ko")
	for hero: String in GameDB.classes:
		await _preview(view,"hero_"+hero,Routes.LOBBY,Routes.BATTLE,{"class_id":hero,"stage_id":"forest_1"})
	Router._overlay.modulate.a = 0.0


func _preview(view: Arrival, tag: String, origin: String, to: String, params: Dictionary) -> void:
	view.begin(origin,to,params)
	view.show()
	view.mounted = false
	view.load_ratio = 0.7
	view._age = 1.8
	view._lit = 0.58
	await _wait(10)
	_check(view._art != null and not view.message.is_empty(),tag+"_loaded")
	_check(view._wind.visible and not view._wind._parts.is_empty() and view._wind.texture == view._art,tag+"_rig")
	await _shot(tag)
	view.finish()


func _shot(tag: String) -> void:
	if movie or live:
		return
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	_check(frame != null and frame.save_png(DIR+tag+".png")==OK,tag+"_png")


func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


func _check(ok: bool, id: String) -> void:
	if not ok and not issues.has(id):
		issues.append(id)
