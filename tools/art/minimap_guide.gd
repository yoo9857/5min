## 손그림 미니맵의 배치 밑그림: 전장마다 실제 땅 · 길 · 물 · 나무를 위에서 통째로 찍어 art/build/minimap/<전장>.png 로 둔다 (git 에 안 들어감).
## tools/art/gen_minimap.py 가 이 그림을 ChatGPT 에 주어 길 · 강 자리는 그대로 두고 그림만 새로 그리게 한다. 전장(data/config/maps)을 고쳤으면 다시 찍는다.
##   godot --path . --resolution 600x600 res://tools/art/minimap_guide.tscn [-- 전장 …]      (창이 필요하다)
extends Node

const DIR := "res://art/build/minimap/"
const WIDTH := 768


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Profile.unlock_all = true
	Profile.open("user://verify_minimaps.json")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var wanted := OS.get_cmdline_user_args()
	for id: String in Minimap.painted_maps():
		if not wanted.is_empty() and id not in wanted:
			continue
		await _take(id)
	get_tree().quit()


func _take(id: String) -> void:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "stage_id": id, "class_id": "swordsman" } if id != "long_night" else { "class_id": "swordsman", "mode": "endless" })
	view.add_child(battle)
	await get_tree().process_frame
	battle.set_process(false)
	battle._hud.visible = false
	battle._circle.visible = false
	for hero: Node3D in battle._players:
		hero.visible = false
	var layout := battle._layout
	var half := MapView.extent_of(layout)
	var from := battle._cam
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = half.x * 2.0
	view.add_child(cam)
	cam.global_basis = from.global_basis
	var tilt := absf(from.global_basis.z.y)
	cam.global_position = from.global_basis.z * 70.0
	cam.far = 200.0
	cam.environment = Environment.new()
	cam.current = true
	view.size = Vector2i(WIDTH, roundi(WIDTH * half.y / half.x * tilt))
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var picture := view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(WIDTH, roundi(WIDTH * half.y / half.x), Image.INTERPOLATE_LANCZOS)
	picture.save_png(ProjectSettings.globalize_path(DIR + id + ".png"))
	print("밑그림 ", id, " ", picture.get_size())
	view.queue_free()
	await get_tree().process_frame
