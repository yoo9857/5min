## 격리한 로컬 프로필에 13개 조합을 실제로 장착한다. --fixed-fps 60, 녹화는 --write-movie 를 추가한다.
extends Node

const Effects := preload("res://game/app/pages/combo_effects.gd")
var _dir := ""
var _checks := 0
var _issues: Array[String] = []
var _page: TowerPage
var _shots := 0
var _cuts := {}
var _start := 0
var _marks := {}
var _frame := 0


func _ready() -> void:
	_start = Engine.get_process_frames()
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() and args[0].is_valid_filename() else "combo"
	_dir = "res://evidence/tower_lab/"+folder+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	if "frames" in args:
		RenderingServer.frame_post_draw.connect(_record)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://verify_combo.json")
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language","ko")
	Profile.data.wallet = {"coins":153700,"gems":8300}
	Profile.unlock_all = true
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({"tab":"tower"})
	add_child(lobby)
	lobby._attendance.hide()
	lobby.consent.hide()
	_page = lobby._tower_page
	await _wait(20)
	if "perf" in args:
		await _measure(lobby)
		return
	var fx := _page._combo_fx
	for recipe: Dictionary in GameDB.part_sets:
		var id: String = recipe.id
		_check(Effects.SETS.has(id),"art "+id)
		if "main" in args and id not in ["dragon_breath","frost_beam","thunder_volley"]:
			continue
		if "sequence" in args:
			if id in ["frost_beam","thunder_volley","heartwood","briar_crown","tidal_echo","daybreak","dragon_breath"]:
				fx.play(T.t("tower.combo_title"),T.data("set",id,"name",recipe.name),Vector2(170,145),recipe,id)
				fx.set_process(false)
				for tick: int in [0,11,20,27,34,38,43,48,58,73,84,91]:
					fx._process(fx._slam+tick/60.-fx._t)
					await _capture(id+"_%02d"%tick)
				fx.stop()
			continue
		if "still" in args:
			fx.play(T.t("tower.combo_title"),T.data("set",id,"name",recipe.name),Vector2(170,145),recipe,id)
			fx.set_process(false)
			fx._process(fx._slam+_moment(id))
			await _capture(id)
			fx.stop()
			continue
		if Profile.hero_parts(_page.hero_id).body!=recipe.body:
			_check(_page.equip(recipe.body),"body "+id)
			await _wait(55)
		_check(not fx.is_playing(),"no false positive "+id)
		_page.select_slot("weapon")
		await _wait(6)
		_cuts[id] = Engine.get_process_frames()-_start
		_check(_page.equip(recipe.weapon),"weapon "+id)
		await _wait(53)
		_check(fx.is_playing() and fx._effect.id==id and fx._flow.visible and fx._trim.visible, "match "+id)
		_check(fx._sigil.visible and fx._runes.get_shader_parameter("motif")==ComboFx.MOTIFS[Effects.SETS[id][0]], "illustration "+id)
		_check(fx._gloss.get_shader_parameter("style")==fx._mist.get_shader_parameter("style") and fx._trim.mouse_filter==Control.MOUSE_FILTER_IGNORE,"reflection "+id)
		_check(fx._ingredients.size()==2 and fx._ingredients[0]==TowerArt.texture(recipe.body),"ingredients "+id)
		if not fx.is_playing():
			continue
		var age := fx._t-fx._slam
		_marks[id] = Engine.get_process_frames()-_start-roundi(age*60.)
		await _wait(maxi(0,roundi(60.*(_moment(id)-age))))
		await _capture(id)
		_check(not fx._effect._sounds.is_empty(),"impact "+id)
		await _wait(maxi(0,ceili((fx.length()-fx._t)*60.)+4))
		_check(not fx.is_playing() and not fx._dim.visible and not fx._flow.visible and not fx._trim.visible and not fx._sigil.visible and fx._effect._sounds.is_empty(),"release "+id)
	var expected := 84 if "sequence" in args else (3 if "main" in args else GameDB.part_sets.size())
	_check(_shots==expected,"captures")
	var report := {"checks":_checks,"shots":_shots,"issues":_issues,"starts":_cuts,"impact":_marks,"frames":_frame}
	if RenderingServer.frame_post_draw.is_connected(_record):
		RenderingServer.frame_post_draw.disconnect(_record)
	JsonIO.write(_dir+"summary.json",report,false)
	print("combo QA ",JSON.stringify(report))
	lobby.queue_free()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit(0 if _issues.is_empty() else 1)


func _moment(id: String) -> float:
	match id:
		"dragon_breath": return 0.26
		"frost_beam": return 0.42
		"thunder_volley": return 0.46
		"lionheart": return 0.29
		"stolen_hour","tidal_echo": return 0.39
		"briar_crown","heartwood": return 0.69
		_: return 0.52


func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_issues.append(context)


func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


## 별도 실행 -- perf. 파일 저장과 화면 읽기 없이 로비 전체를 같은 해상도로 측정한다.
func _measure(lobby: Lobby) -> void:
	var view := get_viewport()
	var rid := view.get_viewport_rid()
	var fx := _page._combo_fx
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var report := {"gpu":RenderingServer.get_video_adapter_name(),"viewport":str(view.size),"samples":{}}
	await _wait(45)
	for pass_index: int in range(-1,GameDB.part_sets.size()):
		var key := "idle"
		if pass_index>=0:
			var recipe: Dictionary = GameDB.part_sets[pass_index]
			key = recipe.id
			fx.play(T.t("tower.combo_title"),T.data("set",key,"name",recipe.name),Vector2(170,145),recipe,key)
			fx.set_process(false)
		var gpu := PackedFloat64Array()
		var cpu := PackedFloat64Array()
		var peak := 0
		for tick: int in 120:
			var start := Time.get_ticks_usec()
			if pass_index>=0:
				fx._process(1./60.)
			await get_tree().process_frame
			cpu.append((Time.get_ticks_usec()-start)*0.001)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			peak = maxi(peak,view.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		fx.stop()
		cpu.sort()
		gpu.sort()
		_check(gpu[60]>0. and peak>0,key+" render")
		report.samples[key] = {"n":gpu.size(),"gpu_p50_ms":gpu[60],"gpu_p95_ms":gpu[114],"frame_p95_ms":cpu[114],"peak_calls":peak}
		await _wait(8)
	report.issues = _issues
	JsonIO.write(_dir+"timing.json",report,false)
	print("combo timings ",JSON.stringify(report))
	lobby.queue_free()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit(0 if _issues.is_empty() else 1)


func _capture(id: String) -> void:
	await RenderingServer.frame_post_draw
	_check(get_viewport().get_texture().get_image().save_png(_dir+id+".png")==OK,"image "+id)
	_shots += 1


## 영화 기록기의 편집기 창 크기 대신 게임 뷰포트를 그대로 저장한다. 음향은 같은 실행의 영화에서 가져온다.
func _record() -> void:
	var path := _dir+"frame%04d.jpg"%_frame
	if get_viewport().get_texture().get_image().save_jpg(path,0.98)!=OK:
		_issues.append(path)
	_frame += 1
