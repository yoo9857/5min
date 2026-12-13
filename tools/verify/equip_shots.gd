## 무기 착용 실행 검증 (docs/DESIGN_HERO_EQUIP.md 8장): 실제 전투 장면에서 용사 × 무기 × (오른쪽 · 왼쪽) × (대기 · 달리기 · 공격 4단계)를
## 가까이서 찍고, 로비 [무기] 탭의 입어 보기 · 착용 샷을 찍는다. 사람은 코드 대신 이 사진을 본다. 화면이 필요하므로 --headless 없이:
##   godot --path . res://tools/verify/equip_shots.tscn
## 결과: evidence/equip_<날짜_시각>/ (<직업>_<무기>_<자세>.png, lobby_*.png, summary.json)
extends Node

## 자를 크기 (뷰포트 1280 높이 기준), 가까이 찍는 카메라 (전투 카메라와 같은 각도, 거리만 가깝게)
const CROP := Vector2i(520, 560)
const CLOSE_CAM := Vector3(0, 7.5, 6.75)
## 공격 한 번을 몇 장으로 나눠 찍나 (예비 동작 → 휘두르기 → 타격 → 마무리)
const ATTACK_STEPS := 4
## 방향 대기: 그 방향으로 잠깐 움직였다 멈춘 모습 (화면 x 오른쪽 · y 아래)
## 달리기 연속 사진: 그 방향으로 달리는 동안 RUN_GAP_SEC 마다 RUN_STEPS 장 (한 바퀴의 서로 다른 자세가 찍히게)
const RUN_DIRS := { "se": Vector2(1, 1), "sw": Vector2(-1, 1), "ne": Vector2(1, -1), "nw": Vector2(-1, -1) }
const RUN_STEPS := 6
const RUN_GAP_SEC := 0.14
const IDLE_DIRS := { "se": Vector2(1, 1), "s": Vector2(0, 1), "sw": Vector2(-1, 1), "w": Vector2(-1, 0),
		"nw": Vector2(-1, -1), "n": Vector2(0, -1), "ne": Vector2(1, -1), "e": Vector2(1, 0) }

var _dir := ""
var _errors_before := 0
var _shots: Array[String] = []
var _problems: Array[String] = []


func _ready() -> void:
	Profile.unlock_all = true
	_dir = "res://evidence/equip_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_errors_before = GameLog.error_count
	Profile.open("user://verify_profile.json")
	await _battle_shots()
	await _lobby_shots()
	Profile.equip_weapon("swordsman", "")
	Profile.equip_weapon("mage", "")
	var result := { "shots": _shots, "problems": _problems, "errors_logged": GameLog.error_count - _errors_before }
	JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "착용 증거 저장: %s  %s" % [ProjectSettings.globalize_path(_dir), str(result)])
	get_tree().quit(0 if result["errors_logged"] == 0 and _problems.is_empty() else 1)


func _battle_shots() -> void:
	for cls: String in ["swordsman", "mage"]:
		for wid: String in GameDB.weapons:
			if str(GameDB.weapons[wid]["class"]) != cls:
				continue
			Profile.equip_weapon(cls, wid)
			var battle: Node = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
			battle.enter({ "class_id": cls })
			add_child(battle)
			await _wait(0.2)
			var hero: Player = battle._players[0]
			battle._cam_offset = CLOSE_CAM
			battle._cam.position = hero.global_position + CLOSE_CAM
			var rig := hero._sprite
			if rig == null or not rig.has_weapon():
				_problems.append("%s/%s: 손에 든 무기 없음" % [cls, wid])
			var moves := { "idle_r": Vector2.ZERO, "run_r": Vector2(1, 0), "run_l": Vector2(-1, 0), "idle_l": Vector2.ZERO }
			for label: String in moves:
				var v: Vector2 = moves[label]
				hero.set_move_driver(func() -> Vector2: return v)
				await _wait(0.45 if v != Vector2.ZERO else 0.25)
				await _shot_at(hero, "%s_%s_%s" % [cls, wid, label])
			for dir_name: String in IDLE_DIRS:
				var d: Vector2 = IDLE_DIRS[dir_name]
				hero.set_move_driver(func() -> Vector2: return d)
				await _wait(0.08)
				hero.set_move_driver(func() -> Vector2: return Vector2.ZERO)
				await _wait(0.2)
				await _shot_at(hero, "%s_%s_idle_%s" % [cls, wid, dir_name])
			for dir_name: String in RUN_DIRS:
				var rd: Vector2 = RUN_DIRS[dir_name]
				hero.global_position = Vector3.ZERO
				hero.set_move_driver(func() -> Vector2: return rd)
				await _wait(0.2)
				for k: int in RUN_STEPS:
					await _wait(RUN_GAP_SEC)
					await _shot_at(hero, "%s_%s_run_%s_%d" % [cls, wid, dir_name, k])
			hero.set_move_driver(func() -> Vector2: return Vector2.ZERO)
			hero.global_position = Vector3.ZERO
			for side: float in [1.0, -1.0]:
				if rig == null:
					continue
				rig.face(side)
				rig.attack(1.0)
				var length := rig.anim_length(&"attack")
				var done := 0.0
				for k: int in ATTACK_STEPS:
					var at := length * (k + 0.5) / ATTACK_STEPS
					await _wait(at - done)
					done = at
					await _shot_at(hero, "%s_%s_attack_%s_%d" % [cls, wid, "r" if side > 0.0 else "l", k])
				await _wait(0.3)
			await _combat_shots(battle, hero, cls, wid)
			get_tree().paused = false
			battle.queue_free()
			await _wait(0.05)


## 실제 자동 공격: 앞에 몬스터를 두고 공격 쿨이 돌 때를 몇 장 (검 궤적, 지팡이 끝에서 나가는 탄)
func _combat_shots(battle: Node, hero: Player, cls: String, wid: String) -> void:
	var target := Monster.new()
	battle._world.add_child(target)
	target.spawn("slime", GameDB.get_monster("slime"), hero.global_position + Vector3(3.0, 0, -0.4), 50.0)
	target.set_physics_process(false)
	hero._attack_cd = 0.0
	await _wait(0.06)
	await _shot_at(hero, "%s_%s_combat_a" % [cls, wid])
	await _wait(0.06)
	await _shot_at(hero, "%s_%s_combat_b" % [cls, wid])
	target.on_despawn()
	target.queue_free()


func _lobby_shots() -> void:
	var page := WeaponPage.new()
	page.size = get_viewport().get_visible_rect().size
	add_child(page)
	await _wait(0.2)
	for wid: String in GameDB.weapons:
		page.view(wid)
		await _wait(0.25)
		await _shot_rect(Rect2i(0, 0, int(page.size.x), 430), "lobby_try_%s" % wid)
	page.view("obsidian_greatsword")
	await _wait(0.2)
	page.equip_button.pressed.emit()
	for t: float in [0.12, 0.3, 0.55]:
		await _wait(t)
		await _shot_rect(Rect2i(0, 0, int(page.size.x), 430), "lobby_equip_shot_%03d" % int(t * 1000))
	page.queue_free()


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()


func _shot_at(hero: Node3D, label: String) -> void:
	await RenderingServer.frame_post_draw
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var c := cam.unproject_position(hero.global_position + Vector3(0, Player.height() * 0.5, 0))
	var crop := Vector2(CROP) * get_viewport().get_visible_rect().size.y / 1280.0
	await _shot_rect(Rect2i(Vector2i(c - crop * 0.5), Vector2i(crop)), label)


## rect 는 뷰포트 좌표 (720×1280). 창 크기가 달라도 화면 사진 크기에 맞춰 자른다
func _shot_rect(rect: Rect2i, label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		GameLog.error("Verify", "스크린샷 실패 (--headless 로 실행했나요?)")
		return
	var k := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
	var scaled := Rect2i(Vector2i(Vector2(rect.position) * k), Vector2i(Vector2(rect.size) * k))
	var r := scaled.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if r.size.x <= 0 or r.size.y <= 0:
		_problems.append("%s: 화면 밖" % label)
		return
	img.get_region(r).save_png(_dir + label + ".png")
	_shots.append(label)
