## 강화 의식을 연속으로 찍는다. 사용: godot --fixed-fps 30 --path . res://tools/verify/enhance_shots.tscn -- [weapon|hero] [level=12] [용사] [weapon=무기] [wide | wide=21:9] [lang=ko]
## 가로 화면도 게임처럼 높이를 1280 으로 치고 (ScreenMode) 찍은 뒤 줄여서 남긴다: 1280 × 720 으로 바로 찍으면 실제에는 없는 좁은 화면이 되어 카드가 눌려 보인다
## evidence/enhance_shots/<이름>/f_000.png … (초당 30장) + sheet.png (고른 12장). 종료 코드 = 기록된 오류가 있으면 1
extends Node

const FPS := 30.0
const CELLS := 12
## 터진 뒤 고르는 순간 (초)
const AFTER: Array[float] = [0.03, 0.10, 0.22, 0.42, 0.8, 1.15]

var _screen := SubViewport.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var hero := "swordsman"
	var weapon := ""
	var level := 12
	var lang := "ko"
	var shape := 0.0
	for arg: String in args:
		if GameDB.classes.has(arg):
			hero = arg
		elif arg.begins_with("weapon="):
			weapon = arg.trim_prefix("weapon=")
		elif arg.begins_with("level="):
			level = int(arg.trim_prefix("level="))
		elif arg.begins_with("wide"):
			var sides := arg.trim_prefix("wide").trim_prefix("=").split(":")
			shape = 16.0 / 9.0 if sides.size() < 2 else float(sides[0]) / float(sides[1])
		elif arg.begins_with("lang="):
			lang = arg.trim_prefix("lang=")
	var pool := "character" if "hero" in args else "weapon"
	var wide := shape > 0.0
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://verify_enhance_%d.json" % OS.get_process_id())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = true
	Profile.set_setting("language", lang)
	Profile.gain("character", hero)
	Profile.select_class(hero)
	if weapon != "":
		Profile.gain("weapon", weapon)
		Profile.equip_weapon(hero, weapon)
	var item := hero if pool == "character" else Profile.worn_weapon(hero)
	Profile.set_enhance_level(pool, item, level - 1)
	for i: int in 8:
		Profile.gain(pool, item)
	Profile.data["wallet"] = { "coins": 9000000, "gems": 320, "claws": 30, "scales": 9 }
	_screen.size = Vector2i(roundi(1280.0 * shape), 1280) if wide else Vector2i(720, 1280)
	_screen.own_world_3d = true
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": "character" })
	_screen.add_child(lobby)
	await _frames(30)
	lobby._attendance.hide()
	lobby.consent.hide()
	lobby.select_tab("character" if pool == "character" else "weapon", false)
	await _frames(40)
	var page: Control = lobby._weapon_page
	if pool == "character":
		page = lobby._character_page
	page.call("view", item)
	await _frames(20)
	var dir := "res://evidence/enhance_shots/%s_%d_%s%s/" % [item, level, lang, "" if not wide else "_wide" if absf(shape - 16.0 / 9.0) < 0.01 else "_wide%03d" % roundi(shape * 100.0)]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var box: LoadoutBox = page.get("loadout")
	box.enhance_button.pressed.emit()
	await get_tree().process_frame
	var rites := page.get_children().filter(func(n: Node) -> bool: return n.has_method("burst_time"))
	if rites.is_empty():
		push_error("enhance_shots: 의식이 열리지 않았다")
		get_tree().quit(2)
		return
	var length: float = rites[0].call("length")
	var burst: float = rites[0].call("burst_time")
	var count := int((length + 0.5) * FPS)
	var shots: Array[Image] = []
	for i: int in count:
		await RenderingServer.frame_post_draw
		var shot := _screen.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		if wide:
			shot.resize(roundi(720.0 * shape), 720, Image.INTERPOLATE_BILINEAR)
		shot.save_png("%sf_%03d.png" % [dir, i])
		shots.append(shot)
		await get_tree().process_frame
	var cell := Vector2i(426, 240) if wide else Vector2i(300, 533)
	var sheet := Image.create_empty(cell.x * 6, cell.y * 2, false, Image.FORMAT_RGB8)
	for i: int in CELLS:
		var at: float = lerpf(0.10, burst - 0.02, i / 5.0) if i < 6 else burst + AFTER[i - 6]
		var small: Image = shots[clampi(int(at * FPS), 0, shots.size() - 1)].duplicate()
		small.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(small, Rect2i(Vector2i.ZERO, cell), Vector2i((i % 6) * cell.x, (i / 6) * cell.y))
	sheet.save_png(dir + "sheet.png")
	print("enhance_shots: %s 장면 %d장 · 터짐 %.2f초 · 전체 %.2f초 · 오류 %d" % [ProjectSettings.globalize_path(dir), count, burst, length, GameLog.error_count])
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit(0 if GameLog.error_count == 0 else 1)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame
