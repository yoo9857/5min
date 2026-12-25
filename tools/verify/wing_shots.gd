## 빛 날개(HeroWings)를 용사 × 여덟 방향으로 찍는다. 사용: godot --path . res://tools/verify/wing_shots.tscn -- [날개 id] [용사 id ...]
##   -- battle [용사 id] [wide] : 실제 전투에서 좌 → 우 → 위 → 아래로 달리며 찍은 battle.png (줄 = 방향, 칸 = 0.1초마다)
##   -- review [용사 id] : 방향마다 한 장씩 크게 review_idle.png · review_run.png · review_attack.png (방향 여덟, 두 줄)
##   --fixed-fps 30 ... -- battle motion [용사 id] : 달리고 싸우는 모습을 연속으로 motion_<용사>/ 에 (영상으로 묶어 본다)
##   -- battle cost : 찍지 않고, 전투에서 날개를 켰다 껐다 하며 그래픽 칩 · 처리기 시간 차이(ms)를 잰다
##   -- lobby [언어] [wide] : 얼리 억세스 우편 → 받기 → 캐릭터 탭의 날개 단추 → 날개 창 → 지도 위 용사
##   -- icon : 셰이더로 그린 날개를 아이콘 그림 art/ui/icons/wings.png 로 굽는다 (모양 · 색을 고쳤을 때)
## evidence/wing_shots/ 에 idle.png · run.png · attack.png (줄 = 용사, 칸 = 방향)와 확대 그림 near.png
extends Node

const LIMIT_SEC := 50.0
const DIRS: Array[Vector2] = [Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)]
const CELL := Vector2i(230, 210)
const HEIGHT := 120.0
const GRASS := Color("6f9a4e")
var _dir := "res://evidence/wing_shots/"


func _ready() -> void:
	get_tree().create_timer(LIMIT_SEC).timeout.connect(func() -> void:
		push_error("wing_shots: 시간 초과")
		get_tree().quit(2))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var args := OS.get_cmdline_user_args()
	if "battle" in args:
		await _battle(args)
		return
	if "lobby" in args:
		await _lobby(args)
		return
	if "icon" in args:
		await _icon()
		return
	var id: String = args[0] if args.size() > 0 and GameDB.wings.has(args[0]) else str(GameDB.wings.keys()[0])
	var heroes: Array[String] = []
	for arg: String in args:
		if GameDB.classes.has(arg):
			heroes.append(arg)
	if heroes.is_empty():
		heroes.assign(GameDB.classes.keys())
	if "review" in args:
		for motion: String in ["idle", "run", "attack"]:
			await _sheet(id, [heroes[0], heroes[0]] as Array[String], motion, 300.0, Vector2i(560, 520), "review_" + motion, DIRS.slice(0, 4), DIRS.slice(4))
		get_tree().quit()
		return
	for motion: String in ["idle", "run", "attack"]:
		await _sheet(id, heroes, motion, HEIGHT, CELL, motion)
	await _sheet(id, [heroes[0]] as Array[String], "idle", 330.0, Vector2i(620, 580), "near", [Vector2(0, 1), Vector2(-1, 1), Vector2(0, -1)])
	await _sheet(id, [heroes[0]] as Array[String], "run", 330.0, Vector2i(620, 580), "near_run", [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, -1)])
	print("wing_shots: ", ProjectSettings.globalize_path(_dir), " errors=", GameLog.error_count)
	get_tree().quit(0 if GameLog.error_count == 0 else 1)


func _sheet(id: String, heroes: Array[String], motion: String, height: float, cell: Vector2i, file: String, dirs := DIRS, second: Array[Vector2] = []) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(cell.x * dirs.size(), cell.y * heroes.size())
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var camera := Camera3D.new()
	camera.set_orthogonal(float(view.size.y), 0.1, 100.0)
	camera.position = Vector3(view.size.x * 0.5, view.size.y * -0.5, 10.0)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = GRASS
	view.add_child(camera)
	var rigs: Array[HeroRig] = []
	for row: int in heroes.size():
		for column: int in dirs.size():
			var rig := HeroRig.create(heroes[row], "", height)
			var foot := Node3D.new()
			foot.position = Vector3((column + 0.5) * cell.x, -(row + 0.92) * cell.y, 0.0)
			view.add_child(foot)
			foot.add_child(rig)
			rig.face_dir(second[column] if row == 1 and not second.is_empty() else dirs[column])
			rig.set_base_anim(&"run" if motion == "run" else &"idle")
			WingLight.attach(rig, id)
			rigs.append(rig)
	await _wait(1.3)
	if motion == "attack":
		for rig: HeroRig in rigs:
			rig.attack(0.6)
		await _wait(0.16)
	view.get_texture().get_image().save_png(_dir + file + ".png")
	view.queue_free()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
	await RenderingServer.frame_post_draw


## 여덟 걸음씩 네 방향으로 달리는 용사 둘레만 잘라 이어 붙인다
func _battle(args: PackedStringArray) -> void:
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://verify_wings_%d.json" % OS.get_process_id())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language", "ko")
	var hero_id := "bellkeeper"
	for arg: String in args:
		if GameDB.classes.has(arg):
			hero_id = arg
	Profile.gain("character", hero_id)
	Profile.gain(HeroWings.POOL, "golden_wings")
	Profile.select_class(hero_id)
	var screen := SubViewport.new()
	screen.size = Vector2i(2560, 1440) if "motion" in args else Vector2i(1280, 720) if "wide" in args else Vector2i(720, 1280)
	screen.own_world_3d = true
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": hero_id })
	screen.add_child(battle)
	await _wait(1.2)
	var hero := battle._players[0]
	if "cost" in args:
		await _cost(screen, hero)
		return
	if "motion" in args:
		await _motion(screen, battle, hero, hero_id)
		return
	var way := [Vector2.ZERO]
	hero.set_move_driver(func() -> Vector2: return way[0])
	var ways: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(-1, -1).normalized(), Vector2(1, 1).normalized()]
	var cell := Vector2i(300, 260)
	var sheet := Image.create_empty(cell.x * 6, cell.y * ways.size(), false, Image.FORMAT_RGB8)
	for row: int in ways.size():
		way[0] = ways[row]
		await _wait(0.45)
		for column: int in 6:
			await _wait(0.07)
			var shot := screen.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			var at := Vector2i(battle._cam.unproject_position(hero.global_position + Vector3.UP * 1.2))
			sheet.blit_rect(shot, Rect2i(at - cell / 2, cell), Vector2i(column * cell.x, row * cell.y))
			if row == 1 and column == 3:
				shot.save_png(_dir + "battle_full_%s.png" % ("wide" if "wide" in args else "tall"))
	way[0] = Vector2.ZERO
	sheet.save_png(_dir + "battle_%s.png" % hero_id)
	print("wing_shots battle: errors=", GameLog.error_count)
	battle.queue_free()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit(0 if GameLog.error_count == 0 else 1)


func _icon() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1024, 1024)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var wings := WingLight2D.new("golden_wings")
	wings.position = Vector2(512, 610)
	wings.scale = Vector2.ONE * 1.5
	wings._sides[0].position.x = WingSeats.APART
	wings._sides[1].position.x = -WingSeats.APART
	view.add_child(wings)
	for i: int in 90:
		wings.step(1.0 / 60.0, Vector2.DOWN, false, false)
	await _wait(0.2)
	var shot := view.get_texture().get_image()
	shot.convert(Image.FORMAT_RGBA8)
	for y: int in shot.get_height():
		for x: int in shot.get_width():
			var c := shot.get_pixel(x, y)
			var a := maxf(c.a, maxf(c.r, maxf(c.g, c.b)))
			shot.set_pixel(x, y, Color(c.r / a, c.g / a, c.b / a, a) if a > 0.004 else Color(1, 0.8, 0.3, 0))
	var ink := shot.get_used_rect()
	var span := maxi(ink.size.x, ink.size.y)
	shot = shot.get_region(Rect2i(ink.get_center() - Vector2i.ONE * (span / 2), Vector2i.ONE * span))
	shot.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	shot.save_png("res://art/ui/icons/wings.png")
	print("wing_shots icon: errors=", GameLog.error_count)
	get_tree().quit()


## 스팀 정식판의 새 세이브처럼: 우편이 오는 데서 다는 데까지 그대로 눌러 본다
func _lobby(args: PackedStringArray) -> void:
	var lang := "ko"
	for arg: String in args:
		if arg in ["en", "ja", "zh"]:
			lang = arg
	var shape := "wide" if "wide" in args else "tall"
	Backend.use_mode(Backend.MODE_LOCAL)
	Edition.steam = true
	Profile.open("user://verify_wings_%d.json" % OS.get_process_id())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language", lang)
	Profile.gain("character", "bellkeeper")
	Profile.select_class("bellkeeper")
	var screen := SubViewport.new()
	screen.size = Vector2i(2276, 1280) if shape == "wide" else Vector2i(720, 1280)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": "battle" })
	screen.add_child(lobby)
	await _wait(0.8)
	lobby._attendance.hide()
	lobby.consent.hide()
	var name_of := func(step: String) -> String: return "%slobby_%s_%s_%s.png" % [_dir, step, lang, shape]
	lobby.open_mail()
	await _wait(0.7)
	screen.get_texture().get_image().save_png(name_of.call("1_mail"))
	var early := Profile.local_mails().filter(func(m: Dictionary) -> bool: return str(m["kind"]) == EarlyGift.KIND)
	var snap := func(step: String) -> void: screen.get_texture().get_image().save_png(name_of.call(step))
	if not early.is_empty():
		lobby._mail.claim(int(early[0]["id"]))
	await _wait(1.15)
	snap.call("2a_gather")
	while lobby._wings != null and lobby._wings._unveil >= 0.0 and lobby._wings._unveil < WingSheet.GATHER_SEC + 0.12:
		await get_tree().process_frame
	snap.call("2b_burst")
	await _wait(0.35)
	snap.call("2c_open")
	await _wait(1.0)
	snap.call("2d_admire")
	await _wait(1.9)
	snap.call("3_wings")
	await _wait(2.2)
	snap.call("4_wings_run")
	lobby._wings.hide()
	lobby._mail.hide()
	lobby.select_tab("character", false)
	await _wait(1.0)
	snap.call("2_hero")
	lobby.select_tab("battle", false)
	await _wait(1.2)
	screen.get_texture().get_image().save_png(name_of.call("5_map"))
	print("wing_shots lobby: gems=", Profile.currency("gems"), " worn=", HeroWings.worn(), " errors=", GameLog.error_count)
	lobby.queue_free()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit(0 if GameLog.error_count == 0 and HeroWings.worn() != "" else 1)


func _cost(screen: SubViewport, hero: Player) -> void:
	var rid := screen.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var wings: WingLight = null
	for child: Node in hero._sprite._stance.get_children():
		if child is WingLight:
			wings = child
	hero.set_move_driver(func() -> Vector2: return Vector2.ZERO)
	var sums := { true: [0.0, 0.0, 0], false: [0.0, 0.0, 0] }
	for turn: int in 12:
		var on := turn % 2 == 0
		wings.visible = on
		wings.set_process(on)
		for i: int in 60:
			await RenderingServer.frame_post_draw
			if i > 12:
				sums[on][0] += RenderingServer.viewport_get_measured_render_time_gpu(rid)
				sums[on][1] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
				sums[on][2] += 1
	var began := Time.get_ticks_usec()
	for i: int in 1000:
		wings._process(0.016)
	print("wing_shots cost: gpu %.3f → %.3f ms · 날개 한 프레임 처리 %.4f ms" % [sums[false][0] / sums[false][2], sums[true][0] / sums[true][2], (Time.get_ticks_usec() - began) / 1.0e6])
	get_tree().quit()


func _motion(screen: SubViewport, battle: Battle, hero: Player, hero_id: String) -> void:
	var folder := _dir + "motion_%s/" % hero_id
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var start := Vector2(-5.0, 1.6)
	hero.global_position = Vector3(start.x, battle._layout.height_at(start), start.y)
	battle._cam.position = battle._camera_goal(start)
	var route := [[Vector2.LEFT, 1.3], [Vector2.RIGHT, 1.7], [Vector2(-1, -1).normalized(), 0.8], [Vector2.DOWN, 0.8], [Vector2.UP, 0.7],
			[Vector2.LEFT, 0.7], [Vector2(1, 1).normalized(), 0.7], [Vector2.ZERO, 2.6]]
	var leg := [0, 0.0]
	hero.set_move_driver(func() -> Vector2: return route[mini(leg[0], route.size() - 1)][0])
	var cell := Vector2i(640, 560)
	var frame := 0
	while leg[0] < route.size():
		await RenderingServer.frame_post_draw
		var shot := screen.get_texture().get_image()
		var at := Vector2i(battle._cam.unproject_position(hero.global_position + Vector3.UP * 1.3))
		at = at.clamp(cell / 2, screen.size - cell / 2)
		shot.get_region(Rect2i(at - cell / 2, cell)).save_jpg(folder + "%04d.jpg" % frame, 0.95)
		frame += 1
		leg[1] += 1.0 / 30.0
		if leg[1] >= float(route[leg[0]][1]):
			leg[0] += 1
			leg[1] = 0.0
			if leg[0] == route.size() - 1:
				for offset: Vector2 in [Vector2(3.0, 0.2), Vector2(-3.0, 0.6), Vector2(2.4, -1.6)]:
					var loc := Vector2(hero.global_position.x, hero.global_position.z) + offset
					var foe := (battle._monster_pools["goblin"] as ObjectPool).acquire() as Monster
					foe.spawn("goblin", GameDB.get_monster("goblin"), Vector3(loc.x, battle._layout.height_at(loc), loc.y), 6.0, PackedVector2Array(), 0.0, battle._layout)
	print("wing_shots motion: ", frame, " errors=", GameLog.error_count)
	get_tree().quit()
