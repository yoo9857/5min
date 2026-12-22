## --fixed-fps 60 --resolution 720x1280 res://tools/verify/vault_shots.tscn -- sky 또는 wind
## 실제 로딩 화면의 시계만 연장해 룬 한 바퀴와 원화의 미세 움직임을 살펴본다.
extends Node

const Arrival := preload("res://game/app/arrival.gd")
const Vault := preload("res://game/app/arrival_vault.gd")
const DIR := "res://evidence/startup/frames/"
var failed := false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	get_window().size = Vector2i(720,1280)
	for i: int in 4:
		await get_tree().process_frame
	if "feature" in OS.get_cmdline_user_args():
		await _feature()
	elif "wind" in OS.get_cmdline_user_args():
		await _wind()
	else:
		await _sky()
	print("VAULT frames ", "fail" if failed else "ok")
	get_tree().quit(1 if failed else 0)


func _sky() -> void:
	var vault := Vault.new()
	add_child(vault)
	for frame: int in 480:
		vault.sky(get_viewport().get_visible_rect().size,frame/60.0)
		await _save("sky",frame)
		await get_tree().process_frame


func _feature() -> void:
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://opening_%d.json" % Time.get_ticks_usec())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language","ko")
	var backdrop := ColorRect.new()
	backdrop.color = Arrival.INK
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view := Arrival.new()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var total := 0
	for tag: String in ["open","story","boss"]:
		var count := 192 if tag=="open" else 156
		view.mounted = false
		view.load_ratio = 0.
		view.show()
		if tag == "open":
			view.begin("",Routes.LOBBY,{})
		else:
			view.begin(Routes.LOBBY,Routes.BATTLE,{"class_id":"priest","stage_id":"pass_3","mode":tag})
		for frame: int in count:
			view.load_ratio = clampf((frame+4.)/(count-32.),0.,1.)
			view.mounted = frame>=count-19
			var fade_in := smoothstep(0.,12.,frame) if tag!="open" else 1.
			view.modulate.a = fade_in*(1.-smoothstep(count-12.,count,frame))
			await _save("feature",total)
			total += 1
			await get_tree().process_frame
		view.finish()


func _wind() -> void:
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://wind_%d.json" % Time.get_ticks_usec())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language","ko")
	var view := Arrival.new()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var index := 0
	for hero: String in ["party","priest","archivist"]:
		if hero == "party":
			view.begin(Routes.BATTLE,Routes.LOBBY,{})
		else:
			view.begin(Routes.LOBBY,Routes.BATTLE,{"class_id":hero,"stage_id":"pass_3"})
		view.load_ratio = 0.87
		view._lit = 0.62
		view.show()
		for step: int in 12:
			await get_tree().process_frame
		for step: int in 150:
			await _save("wind",index)
			index += 1
			await get_tree().process_frame
		view.finish()


func _save(tag: String, frame: int) -> void:
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	if shot == null or shot.get_size() != Vector2i(720,1280):
		failed = true
	elif shot.save_jpg(DIR+"%s%04d.jpg" % [tag,frame],0.985) != OK:
		failed = true
