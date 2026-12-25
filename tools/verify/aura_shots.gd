## 잿불룡 재화와 오로라를 찍는다. 사용: godot --path . res://tools/verify/aura_shots.tscn -- [battle|lobby] [wide] [lang=ko] [용사 id]
##   battle : 실제 전장(숲 · 눈 · 밤)에서 오로라 1 · 2 · 3단계를 입은 용사 (줄 = 전장, 칸 = 단계 · 자세)
##   motion : 달리며 휘두르는 용사를 초당 30장으로 (없음 · 1 · 2 · 3단계를 한 장에 넷). --fixed-fps 30 으로 돌린다 → motion/f_000.png …
##   lobby  : 오로라 창(단계마다) · 용사 탭 · 무기 탭의 단추 · +11 강화 값 · 잿불룡 준비 창 · 결과 창
## evidence/aura_shots/ 에 PNG. 종료 코드 = 기록된 오류가 있으면 1
extends Node

const LIMIT_SEC := 75.0
const STAGES: Array[String] = ["forest_3", "pass_7", "forest_8"]

var _dir := "res://evidence/aura_shots/"
var _screen := SubViewport.new()
var _hero := "bellkeeper"
var _lang := "ko"
var _weapon := ""
var _field := "forest_3"
var _quick := false
var _shape := "tall"


func _ready() -> void:
	get_tree().create_timer(LIMIT_SEC).timeout.connect(func() -> void:
		push_error("aura_shots: 시간 초과")
		get_tree().quit(2))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if GameDB.classes.has(arg):
			_hero = arg
		if arg.begins_with("lang="):
			_lang = arg.trim_prefix("lang=")
		if arg.begins_with("stage="):
			_field = arg.trim_prefix("stage=")
		_quick = _quick or arg == "quick"
		if arg.begins_with("weapon="):
			_weapon = arg.trim_prefix("weapon=")
	_shape = "wide" if "wide" in args else "tall"
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://verify_aura_%d.json" % OS.get_process_id())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = true
	Profile.set_setting("language", _lang)
	Profile.gain("character", _hero)
	Profile.select_class(_hero)
	if _weapon != "":
		Profile.gain("weapon", _weapon)
		Profile.equip_weapon(_hero, _weapon)
	_screen.size = Vector2i(2276, 1280) if _shape == "wide" else Vector2i(720, 1280)
	_screen.own_world_3d = true
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	if "battle" in args:
		await _battle()
	elif "motion" in args:
		await _motion()
	else:
		await _lobby()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	print("aura_shots: ", ProjectSettings.globalize_path(_dir), " errors=", GameLog.error_count)
	get_tree().quit(0 if GameLog.error_count == 0 else 1)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
	await RenderingServer.frame_post_draw


func _snap(file: String) -> void:
	_screen.get_texture().get_image().save_png("%s%s_%s_%s.png" % [_dir, file, _lang, _shape])


func _wear(step: int) -> void:
	var weapon := Profile.worn_weapon(_hero)
	Profile.data["enhance"]["levels"] = { "character": {}, "weapon": { weapon if weapon != "" else GameDB.starter_weapon(_hero): [0, 7, 11, 15][step] } }
	Profile.data["enhance"]["aura"] = { "character": { _hero: step }, Aura.STRIKE: { Aura.SHARED: step } }


func _battle() -> void:
	_screen.size = (Vector2i(1280, 720) if _shape == "wide" else Vector2i(720, 1280)) * (2 if _quick else 1)
	var cell := Vector2i(300, 300) * (2 if _quick else 1)
	var sheet := Image.create_empty(cell.x * 6, cell.y * STAGES.size(), false, Image.FORMAT_RGB8)
	for row: int in (1 if _quick else STAGES.size()):
		for step: int in range(1, Aura.max_step() + 1):
			_wear(step)
			var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
			battle.enter({ "class_id": _hero, "stage_id": STAGES[row] })
			_screen.add_child(battle)
			await _wait(1.0)
			var hero := battle._players[0]
			var way := [Vector2.ZERO]
			hero.set_move_driver(func() -> Vector2: return way[0])
			await _wait(0.4)
			for pose: int in 2:
				if pose == 1:
					way[0] = Vector2(-1, 0.3).normalized()
					await _wait(0.6)
				var shot := _screen.get_texture().get_image()
				shot.convert(Image.FORMAT_RGB8)
				var at := Vector2i(battle._cam.unproject_position(hero.global_position + Vector3.UP * 1.2))
				sheet.blit_rect(shot, Rect2i(at - cell / 2, cell), Vector2i(((step - 1) * 2 + pose) * cell.x, row * cell.y))
				if pose == 0 and step == Aura.max_step():
					_snap("battle_" + STAGES[row])
			battle.queue_free()
			await get_tree().process_frame
	sheet.save_png(_dir + "battle_%s_%s.png" % [_hero, _shape])


func _motion() -> void:
	const COUNT := 48
	const CELL := 540
	var dir := "%smotion_%s/" % [_dir, _hero]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	_screen.size = Vector2i(1080, 1920)
	var frames: Array[Image] = []
	for i: int in COUNT:
		frames.append(Image.create_empty(CELL * 2, CELL * 2, false, Image.FORMAT_RGB8))
	for step: int in Aura.max_step() + 1:
		_wear(step)
		var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
		battle.enter({ "class_id": _hero, "mode": EndlessPlan.MODE } if _field == "endless" else { "class_id": _hero, "stage_id": _field })
		_screen.add_child(battle)
		for i: int in 40:
			await get_tree().process_frame
		var hero := battle._players[0]
		var clock := [0.0]
		var ids: Array = battle._monster_pools.keys().filter(func(key: String) -> bool: return GameDB.monsters.has(key))
		for n: int in 9:
			var id := str(ids[n % ids.size()])
			var foe := (battle._monster_pools[id] as ObjectPool).acquire() as Monster
			var spot := Vector2(hero.global_position.x, hero.global_position.z) + Vector2.from_angle(2.3 + n * 0.24) * (2.0 + 0.55 * (n % 3))
			foe.spawn(id, GameDB.get_monster(id), Vector3(spot.x, battle._layout.height_at(spot), spot.y), 1.0e6, PackedVector2Array(), 0.0, battle._layout)
		hero.set_move_driver(func() -> Vector2: return Vector2.from_angle(clock[0] * 1.7 + 2.6) if clock[0] > 0.25 and clock[0] < 1.75 else Vector2.ZERO)
		for i: int in COUNT:
			clock[0] = i / 30.0
			if i in [6, 32]:
				hero._sprite.attack(0.5, Vector2(-1.0, 0.25))
			await RenderingServer.frame_post_draw
			var shot := _screen.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			var at := Vector2i(battle._cam.unproject_position(hero.global_position + Vector3.UP * 0.9))
			if i % 2 == 0 or not _quick:
				frames[i].blit_rect(shot, Rect2i(at - Vector2i.ONE * CELL / 2, Vector2i.ONE * CELL), Vector2i(step % 2, step / 2) * CELL)
			await get_tree().process_frame
		battle.queue_free()
		await get_tree().process_frame
	for i: int in COUNT:
		frames[i].save_png("%sf_%03d.png" % [dir, i])


func _lobby() -> void:
	Profile.data["wallet"] = { "coins": 250000, "gems": 320, "claws": 3, "scales": 9 }
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": "character" })
	_screen.add_child(lobby)
	await _wait(0.9)
	lobby._attendance.hide()
	lobby.consent.hide()
	await _wait(0.6)
	_snap("1_hero")
	var page := lobby._character_page
	page.shelf.aura.pressed.emit()
	await _wait(0.8)
	var sheet := lobby._aura as AuraSheet
	_snap("2_preview")
	sheet.rows["character"].button.pressed.emit()
	await _wait(0.25)
	_snap("3_raise")
	await _wait(0.45)
	_snap("3_scales")
	await _wait(0.75)
	_snap("3_bloom")
	await _wait(1.0)
	_snap("4_one")
	for step: int in [2, 3]:
		sheet.looks[step].pressed.emit()
		await _wait(1.3)
		_snap("5_look%d" % step)
	for slot: String in ["weapon", "wings"]:
		sheet.pick(slot)
		await _wait(1.1)
		_snap("5_slot_" + slot)
	HeroWings.wear("golden_wings")
	await _wait(0.5)
	_snap("5_slot_wings_on")
	Profile.data["enhance"]["aura"] = { "character": { _hero: 3 }, "weapon": { Profile.worn_weapon(_hero): 2 } }
	Events.aura_changed.emit()
	sheet.present(_hero, Profile.worn_weapon(_hero), "character")
	await _wait(1.6)
	_snap("5_slot_full")
	page.view(_hero)
	sheet.hide()
	await _wait(0.6)
	_snap("5_entry_full")
	sheet.show()
	sheet.hide()
	Profile.set_enhance_level("character", _hero, 11)
	Profile.set_enhance_level("weapon", Profile.worn_weapon(_hero), 14)
	page.view(_hero)
	await _wait(0.4)
	_snap("6_claws")
	lobby.select_tab("weapon", false)
	await _wait(0.9)
	_snap("7_weapon")
	for level: int in [5, 9, 15]:
		Profile.set_enhance_level("weapon", Profile.worn_weapon(_hero), level)
		lobby._weapon_page._shine()
		await _wait(0.5)
		_snap("7_weapon_%d" % level)
	lobby._weapon_page.art_view.bloom()
	await _wait(0.3)
	_snap("7_weapon_bloom")
	Profile.set_enhance_level("weapon", Profile.worn_weapon(_hero), 14)
	lobby._weapon_page.loadout.enhance_button.pressed.emit()
	await _wait(0.5)
	_snap("8_short")
	lobby.select_tab("battle", false)
	await _wait(0.6)
	lobby._boss.open()
	await _wait(1.2)
	_snap("9_boss")
	lobby.queue_free()
	await get_tree().process_frame
