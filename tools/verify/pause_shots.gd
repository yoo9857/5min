## 실제 전장에 입장해 멈춤 · 조작 · 보스 포기 취소 · 재개를 확인한다. -- quick 이면 한국어만.
extends Node

var _screen := SubViewport.new()
var _battle: Battle
var _issues: Array[String] = []
var _folder: String
var _tag: String
var _shots := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	_folder = "res://evidence/pause_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T","_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	_screen.own_world_3d = true
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://verify_pause_sheet.json")
	Profile.unlock_all = true
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.data.story = { "stars": { str(GameDB.bal("boss.unlock_stage", "")): 1 }, "stage": "forest_1" }
	var langs := ["ko"] if "quick" in OS.get_cmdline_user_args() else ["ko", "en", "ja", "zh"]
	for lang: String in langs:
		Profile.set_setting("language",lang)
		for mode: String in ["", EndlessPlan.MODE, "boss"]:
			_tag = lang + "_" + ("normal" if mode.is_empty() else mode)
			await _play(mode)
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	var summary := { "captures": _shots, "issues": _issues }
	JsonIO.write(_folder+"summary.json",summary,false)
	print("pause: ",ProjectSettings.globalize_path(_folder)," ",summary)
	get_tree().quit(0 if _issues.is_empty() else 1)


func _play(mode: String) -> void:
	_screen.size = Vector2i(720,1280)
	Profile.set_setting("volume",0.8)
	Profile.set_setting("vibration",true)
	Profile.set_setting("skill_timer",true)
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	var route := { "class_id": "swordsman" }
	if not mode.is_empty():
		route.mode = mode
	_battle.enter(route)
	_battle.process_mode = Node.PROCESS_MODE_PAUSABLE
	_screen.add_child(_battle)
	await _frames(16)
	if mode == "boss":
		_battle.raid.cut_entrance()
		await _frames(12)
	var hud := _battle._hud
	_tap(hud.header.pause_button)
	await _frames(4)
	if not get_tree().paused or _battle.state != Battle.State.PAUSED:
		_expect(false,"pause")
		get_tree().paused = false
		_battle.queue_free()
		await _frames(3)
		return
	var frozen := _battle.elapsed
	await _shot("pause")
	var raid := mode == "boss"
	var actions := hud.layout_zones().filter(func(z: Dictionary) -> bool: return z.group == "action")
	_expect(actions.size() == (4 if raid else 6), "action count")
	for i: int in actions.size():
		for j: int in range(i):
			_expect(not (actions[i].rect as Rect2).grow(-0.5).intersects(actions[j].rect), "overlap")
	var panel := hud.modal.content
	var slider := panel.find_children("*","HSlider",true,false)[0] as HSlider
	_tap(slider)
	_expect(is_equal_approx(float(Profile.setting("volume")),0.5),"sound")
	for child: Node in panel.find_children("*","Control",true,false):
		if child is ToggleSwitch:
			_tap(child)
	await _frames(10)
	_expect(not Profile.setting("vibration") and bool(Profile.setting("skill_timer")) == raid,"switches")
	_screen.size = Vector2i(720,960)
	await _shot("compact")
	if raid:
		_tap(_command("boss.hud.quit"))
		await _shot("confirm")
		_tap(_command("boss.hud.cancel"))
		await _frames(10)
		_expect(_battle.state == Battle.State.PAUSED and get_tree().paused,"cancel")
		var restored := panel.find_children("*","HSlider",true,false)[0] as HSlider
		_expect(is_equal_approx(restored.value,0.5),"restore")
	_expect(is_equal_approx(frozen,_battle.elapsed),"frozen")
	var resume := _command("boss.hud.resume")
	_press(resume,true)
	await _shot("pressed")
	_press(resume,false)
	await _frames(5)
	_expect(not get_tree().paused and _battle.state == Battle.State.RUNNING and not hud.is_modal_open(),"resume")
	get_tree().paused = false
	_battle.queue_free()
	await _frames(3)


func _command(key: String) -> Button:
	for b: Button in _battle._hud.modal.content.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and b.text == T.t(key):
			return b
	_expect(false,"missing "+key)
	return null


func _tap(control: Control) -> void:
	_press(control,true)
	_press(control,false)


func _press(control: Control,down: bool) -> void:
	if control == null:
		return
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = control.get_global_rect().get_center()
	event.global_position = event.position
	_screen.push_input(event,true)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(label: String) -> void:
	await _frames(12)
	await RenderingServer.frame_post_draw
	var frame := _battle._hud.modal.frame
	var bounds := Rect2(Vector2.ZERO,_screen.size)
	_expect(bounds.encloses(frame.get_global_rect()),label+" frame")
	for item: Node in frame.find_children("*","Control",true,false):
		if item is Control and item.is_visible_in_tree() and (item is Button or item is HSlider or item is ToggleSwitch):
			_expect(frame.get_global_rect().encloses(item.get_global_rect()),label+" outside")
	_expect(_screen.get_texture().get_image().save_png(_folder+_tag+"_"+label+".png")==OK,label+" save")
	_shots += 1


func _expect(ok: bool, label: String) -> void:
	if not ok:
		_issues.append(_tag+" "+label)
