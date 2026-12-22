## boss_shots의 첫 판을 따라가며 용의 움직임을 기록한다. 실시간 전투 연출과 판정은 그대로 두고 카메라와 HUD만 바꾼다.
## 등장 장면은 제 카메라로 찍으므로 (boss_shots 의 intro) 여기서는 착지 뒤의 첫 숨까지만 따라간다.
extends Node

var _battle: Battle
var _clip := ""
var _done := false


func record(battle: Battle, screen: SubViewport, dir: String) -> bool:
	if DisplayServer.get_name() == "headless" or battle.raid.cinema == null or battle.raid.keeper.dragon == null:
		set_process(false)
		push_error("Dragon reel requires a graphics device and a full raid entrance")
		return false
	process_priority = 100
	_battle = battle
	_battle._cam_follow = 0.0
	_battle.raid.cinema._curtain.hide()
	var raid := battle.raid
	var marks := {}
	var clips := {}
	var cels := {}
	var spray := []
	var reflect := []
	var touch := -1
	var frames := 0
	var last := ""
	var shots := dir + "frames/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shots))
	for tick: int in 2400:
		await RenderingServer.frame_post_draw
		if _done:
			break
		if _clip.is_empty():
			continue
		if not clips.has(_clip):
			clips[_clip] = frames
		var dragon := raid.keeper.dragon
		var pose := dragon._state
		if pose != last:
			last = pose
			if not marks.has(pose):
				marks[pose] = frames
			print("dragon_reel ", _clip, " ", pose, " ", frames)
		if not cels.has(dragon._clip):
			cels[dragon._clip] = frames
		if touch == -1 and raid.timeline.reflected:
			touch = frames
		var jet := raid.stage._jets[0]
		if jet.visible:
			var mat := jet.material as ShaderMaterial
			if mat.get_shader_parameter("returning"):
				reflect.append(frames)
			else:
				spray.append(frames)
		if screen.get_texture().get_image().save_jpg(shots + "%04d.jpg" % frames, 0.985) != OK:
			return false
		frames += 1
	set_process(false)
	var ok := _done and raid.timeline.reflected and cels.has("breath") and cels.has("stagger")
	for key: String in ["coil", "inhale", "recover", "breath", "stagger", "expose"]:
		ok = ok and marks.has(key)
	ok = ok and spray.size() >= 80 and reflect.size() >= 32 and spray.front() < touch and touch < spray.back()
	var data := { "ok": ok, "frames": frames, "poses": marks, "clips": clips, "size": str(screen.size),
		"cels": cels, "impact": touch, "flame_frames": spray.size(), "reflection_frames": reflect.size() }
	JsonIO.write(dir + "summary.json", data, false)
	print("dragon_reel ", JSON.stringify(data))
	return ok


func _process(_delta: float) -> void:
	var raid := _battle.raid
	var cinema := raid.cinema
	var cycle := raid.timeline
	var camera := _battle._cam
	var at := raid.keeper.dragon.global_position
	_clip = ""
	if cinema != null:
		return
	# 첫 발사 전부터 고정한다. RaidArena가 입과 가슴을 투영할 때도 같은 카메라가 쓰인다.
	_battle._hud.hide()
	_frame(camera, at + Vector3.UP * 3.35, Vector3(0, 6.6, 15.7), 57.0)
	# 이 노드는 전투 카메라 처리 뒤에 실행한다. 입·발판 및 불비 좌표도 같은 시점으로 다시 투영한다.
	raid.stage.refresh()
	if cycle.time >= float(cycle.cfg.lock_sec) - 0.75:
		_clip = "attack"
	_done = cycle.time >= float(cycle.cfg.echo_sec) + 1.75


static func _frame(camera: Camera3D, aim: Vector3, offset: Vector3, fov: float) -> void:
	camera.look_at_from_position(aim + offset, aim)
	camera.fov = fov
