## 로딩 화면(타이틀 · 출전 · 무한 모드 · 보스)을 가로 화면비로 찍는다. 장면을 실제로 바꾸지 않아 1분 안에 끝난다.
## 사용: godot --path . --fixed-fps 60 --resolution 1280x720 res://tools/verify/wide_arrival_shots.tscn -- <폴더> [언어] [film]
extends Node

const Arrival := preload("res://game/app/arrival.gd")
const LIMIT_SEC := 50.0
var _dir := ""
var _view := Arrival.new()
var _tag := ""


func _ready() -> void:
	get_tree().create_timer(LIMIT_SEC, true, false, true).timeout.connect(func() -> void:
		push_error("wide_arrival: 시간 초과")
		get_tree().quit(2))
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var lang := args[1] if args.size() > 1 else "ko"
	_dir = "res://evidence/wide_arrival/%s/" % args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://wide_arrival_%d.json" % Time.get_ticks_usec())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = true
	Profile.set_setting("language", lang)
	Profile.select_class("priest")
	_view.theme = UiTheme.get_theme()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_view)
	var size := get_window().size
	_tag = "%s_%dx%d_" % [lang, size.x, size.y]
	if args.has("film"):
		await _film()
	else:
		await _still("title", Routes.BOOT, Routes.LOBBY, {}, 2.6)
		await _still("lobby", Routes.BATTLE, Routes.LOBBY, {}, 1.2)
		for hero: String in (GameDB.classes.keys() if args.has("heroes") else ["priest", "swordsman", "archivist"]):
			await _still("story_" + hero, Routes.LOBBY, Routes.BATTLE, { "class_id": hero, "stage_id": "pass_3" if hero == "priest" else "forest_1" }, 1.2)
		await _still("endless", Routes.LOBBY, Routes.BATTLE, { "class_id": "pyromancer", "mode": EndlessPlan.MODE }, 1.2)
		await _still("boss", Routes.LOBBY, Routes.BATTLE, { "class_id": "knight", "mode": "boss" }, 1.2)
	print("wide_arrival: ", ProjectSettings.globalize_path(_dir), " errors=", GameLog.error_count)
	get_tree().quit(0 if GameLog.error_count == 0 else 1)


func _still(label: String, from: String, to: String, params: Dictionary, age: float) -> void:
	_view.begin(from, to, params)
	_view.show()
	_view.mounted = false
	_view.load_ratio = 0.7
	for i: int in 16:
		await get_tree().process_frame
	_view._age = age
	_view._lit = 0.58
	for i: int in 3:
		await get_tree().process_frame
	await _save(label)
	_view.finish()


## 타이틀이 열리는 순서를 0.25초마다
func _film() -> void:
	_view.begin(Routes.BOOT, Routes.LOBBY, {})
	_view.show()
	_view.mounted = false
	_view.load_ratio = 0.7
	for i: int in 13:
		_view._age = i * 0.25
		for k: int in 2:
			await get_tree().process_frame
		await _save("film_%02d" % i)


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(_dir + _tag + label + ".jpg", 0.93)
