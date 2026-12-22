## 잿불룡의 몸짓마다 전신과 좌우 조준 · 얼굴 확대. -- [폴더] [몸짓,몸짓,...] [guide]
extends Node

const VIEWS := { "front": 0.0, "left": -0.94, "right": 0.94, "detail": 0.0 }

var _screen := SubViewport.new()
var _cam := Camera3D.new()
var _dragon: RaidDragon


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args.size() > 0 else "dragon"
	var poses: Array = (args[1].split(",") as Array) if args.size() > 1 else RaidDragon.CLIPS.keys()
	var guide := args.size() > 2 and args[2] == "guide"
	var dir := "res://evidence/boss/%s/" % folder
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	_screen.size = Vector2i(720, 720)
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_screen.own_world_3d = true
	add_child(_screen)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.86, 0.86, 0.86) if guide else Color(0.62, 0.78, 0.74)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.2
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_hdr_threshold = 1.1
	var world := WorldEnvironment.new()
	world.environment = env
	_screen.add_child(world)
	_cam.fov = 52.0
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_screen.add_child(_cam)
	_dragon = RaidDragon.new()
	_screen.add_child(_dragon)
	for pose: String in poses:
		_dragon.settle(Vector3.ZERO)
		_dragon.act(pose, true)
		_dragon.heart = 1.0 if pose in ["stagger", "inhale"] else 0.0
		_dragon.mouth = 1.0 if pose in ["breath", "sweep", "herald"] else 0.0
		_dragon.hit = 1.0 if pose == "stagger" else 0.0
		var sheet := Image.create_empty(960, 960, false, Image.FORMAT_RGBA8)
		var slot := 0
		for view: String in VIEWS:
			_dragon.look = float(VIEWS[view])
			_dragon.act(pose, true)
			var aim := Vector3.UP * 4.2
			if view == "detail":
				aim = _dragon.head_point() + Vector3.DOWN * 0.35
			_cam.position = aim + Vector3.BACK * (6.8 if view == "detail" else 19.0)
			_cam.look_at(aim)
			for i: int in 3:
				_dragon.advance(0.09)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var shot := _screen.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			if guide:
				shot.save_png("%s%s_%s.png" % [dir, pose, view])
			shot.resize(480, 480, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(shot, Rect2i(0, 0, 480, 480), Vector2i(slot % 2, slot / 2) * 480)
			slot += 1
		sheet.save_png("%s%s.png" % [dir, pose])
	print("dragon_shots ", ProjectSettings.globalize_path(dir))
	get_tree().quit()
