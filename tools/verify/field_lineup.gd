## 실제 전투 카메라로 전 직업의 체력바·발 위치·공격 자세를 비교한다.
## godot --path . --resolution 720x1280 res://tools/verify/field_lineup.tscn
extends Node

const COLUMNS := 4
const TILE := Vector2i(256, 240)
const SHOT_AUDIO := preload("res://tools/verify/shot_audio.gd")
var _dir := ""
var _sheets: Dictionary = {}
var _issues: Array[String] = []
var _shots: Array[String] = []
var _attacks: Dictionary = {}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	var before := GameLog.error_count
	_dir = "res://evidence/lineup_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.unlock_all = true
	Profile.open("user://verify_lineup.json")
	var scene := load(Routes.BATTLE) as PackedScene
	var codes := GameDB.locales()
	var classes := GameDB.classes.keys()
	for i: int in classes.size():
		var id := str(classes[i])
		Profile.set_setting("language", codes[i % codes.size()])
		var battle := scene.instantiate() as Battle
		battle.enter({ "stage_id": "forest_5", "class_id": id })
		add_child(battle)
		await get_tree().create_timer(0.65).timeout
		battle.set_process(false)
		if battle._players.is_empty():
			_issues.append(id + ": 전투 시작 실패")
			battle.queue_free()
			await SHOT_AUDIO.drain(get_tree())
			continue
		var hero := battle._players[0]
		if i < codes.size():
			await _shot("intro_" + codes[i])
		await _cell(battle, i, "idle")
		if hero._sprite == null or hero._mesh != null:
			_issues.append(id + ": 전투 그림 누락")
		else:
			await _check_attack(battle, i, hero)
		if id in ["swordsman", "mage"]:
			battle._cam.position.x += 6.0
			await _shot("edge_" + id)
		battle.queue_free()
		await SHOT_AUDIO.drain(get_tree())
	for kind: String in _sheets:
		_save(_sheets[kind], kind)
	var result := { "classes": classes, "shots": _shots, "first_attacks": _attacks, "issues": _issues, "errors_logged": GameLog.error_count - before }
	var err := JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "%s %s" % [ProjectSettings.globalize_path(_dir), JSON.stringify(result)])
	get_tree().quit(0 if err == "" and _issues.is_empty() and result["errors_logged"] == 0 else 1)


## AnimatedSprite3D는 화면 갱신 때 진행되고 실제 발사는 다음 물리 틱이다. 그 사이에 타격 장이 지나가지 않게 잠시 붙든다.
func _hold_hit(rig: HeroRig) -> void:
	if rig._attacking() and not rig._hit_done and rig._body.frame == rig._hit_index:
		rig._body.pause()
		rig.set_process(false)


func _check_attack(battle: Battle, index: int, hero: Player) -> void:
	var id := hero.class_id
	var rig := hero._sprite
	var body := rig._body
	var start := hero.global_position
	var pool := battle._projectile_pool
	var data := { "starts": 0, "expected_count": int(hero.stats["projectile_count"]), "idle": _layers(hero) }
	_attacks[id] = data
	## 첫 일반 공격만 관찰한다. 기존 웨이브·자동 기술의 투사체는 섞지 않는다.
	battle._skills.set_process(false)
	for monsters: ObjectPool in battle._monster_pools.values():
		monsters.release_all()
	pool.release_all()
	# 이동 전 위치를 마지막 물리 틱마다 기록해 경계에서 제한된 이동량까지 반영한다.
	var step := { "x": start.x, "delta": 0.0 }
	hero.set_move_driver(func() -> Vector2:
		step["x"] = hero.global_position.x
		step["delta"] = hero.get_physics_process_delta_time()
		return Vector2.LEFT)
	await get_tree().physics_frame
	await get_tree().physics_frame
	hero.attacked.connect(func() -> void: data["starts"] += 1)
	body.frame_changed.connect(_hold_hit.bind(rig))
	battle._spawner.call_one({ "monster": "orc_elite" }, 90.0, "north")
	var enemy := get_tree().get_first_node_in_group("monsters") as Monster
	if enemy == null:
		_issues.append(id + ": 공격 대상 없음")
		return
	enemy.set_physics_process(false)
	enemy.global_position = hero.global_position + Vector3.RIGHT * 2.7
	var wait := 0.0
	while pool.active_count() == 0 and wait < 2.0:
		await get_tree().process_frame
		wait += get_process_delta_time()
	var count := pool.active_count()
	var right := count > 0
	for shot: Projectile in pool._active.values():
		right = right and shot._dir.x > 0.0
	var at_hit := (rig._attacking() and body.animation == &"attack_right" and not body.flip_h and rig._hit_done
			and rig._hit_index > 0 and body.frame == rig._hit_index and hero._pending_shots.is_empty())
	data.merge({ "projectiles": count, "first_shot_sec": hero._pending_age if count > 0 else -1.0,
			"interval_sec": float(hero.stats["attack_interval"]), "hit_frame": rig._hit_index, "shot_frame": body.frame,
			"animation": String(body.animation), "at_hit": at_hit, "aim_right": right })
	if not at_hit or not right or count != int(data["expected_count"]) or hero._pending_age >= float(hero.stats["attack_interval"]):
		_issues.append(id + ": 첫 발사 수·시점·방향 불일치")
	## 발사광과 손 그림을 같은 틱에서 갱신하고, 발사체가 이미 생긴 장면을 렌더한다.
	rig._process(0.0)
	data["attack"] = _layers(hero)
	await _cell(battle, index, "attack")
	ObjectPool.release_self(enemy)
	if not rig.is_processing():
		body.play()
		rig.set_process(true)
	wait = 0.0
	while rig._attacking() and wait < 2.0:
		await get_tree().process_frame
		wait += get_process_delta_time()
	await _cell(battle, index, "run")
	var left := body.animation == &"run_left" and not body.flip_h
	var speed := (float(step["x"]) - hero.global_position.x) / maxf(float(step["delta"]), 0.00001)
	var expected := clampf(speed / rig._stride_speed, 0.45, 1.65) if rig._stride_speed > 0.0 else 0.0
	data["move_speed"] = speed
	data["expected_run_scale"] = expected
	data["run_scale"] = body.speed_scale
	data["returned_left"] = left and hero.global_position.x < start.x and speed > 0.0 and is_equal_approx(body.speed_scale, expected)
	data["run"] = _layers(hero)
	if not data["returned_left"] or int(data["starts"]) != 1:
		_issues.append(id + ": 첫 공격 후 왼쪽 달리기 복귀 실패 또는 공격 중복")
	hero.set_move_driver(func() -> Vector2: return Vector2.ZERO)
	hero.global_position = start


## 새 직업은 기본 자세만 얼굴 겹을 쓰고 나머지 방향은 몸에 얼굴까지 그려져 있다.
func _layers(hero: Player) -> Dictionary:
	var rig := hero._sprite
	var body := rig._body
	var frame := rig._current_frame
	var hand := JsonIO.vec2(frame.get("main"), Vector2.INF)
	if body.flip_h:
		hand.x = rig._frame_size.x - hand.x
	var grip: Vector2 = rig.pose().get("grip", Vector2.INF)
	var held := rig._pieces.get("whole" if rig._fixed_art else "grip") as Sprite3D
	var weapon_flip := body.flip_h != bool(frame.get("weapon_flip", false))
	var hand_ok := (rig.has_weapon() and hand.is_finite() and hand.is_equal_approx(grip) and held != null
			and held.visible and held.texture != null and held.flip_h == weapon_flip)
	var grip_error := -1.0
	if hand_ok:
		var center := held.region_rect.get_center() if held.region_enabled else held.texture.get_size() * 0.5
		var offset := JsonIO.vec2(rig.look["held"]["grip"], Vector2.INF) - center
		var actual := held.transform * (Vector3(-offset.x if held.flip_h else offset.x, -offset.y, 0.0) * held.pixel_size)
		var expected := rig._local(hand, 0.0)
		grip_error = Vector2(actual.x - expected.x, actual.y - expected.y).length() / rig._ps
		hand_ok = grip_error < 0.15
	var embedded := rig._frame_number() > 0 if rig._fixed_art else not frame.has("head")
	var head: Dictionary = frame.get("head", {})
	var face_ok: bool = (rig.has_head() and rig._head.visible and rig._head.texture != null and rig._head.flip_h == body.flip_h
			and not head.is_empty() and rig._head.texture == rig._head_tex.get(head.get("variant"))
			and not rig.head_pose().is_empty() and rig._head.position.is_equal_approx(rig._local(rig.head_pose()["center"], EquipPose.LAYER_HEAD)))
	if embedded:
		var tex := body.sprite_frames.get_frame_texture(body.animation, body.frame)
		face_ok = (tex != null and not frame.has("head") and (not rig.has_head() or not rig._head.visible)
				and (not rig._fixed_art or tex is AtlasTexture) and tex.get_image().get_used_rect().size.y >= tex.get_height() * 0.5)
	if not hand_ok or not face_ok:
		_issues.append("%s %s: 손 또는 얼굴 그림 불일치" % [hero.class_id, body.animation])
	return { "animation": String(body.animation), "frame": body.frame, "hand_ok": hand_ok, "face_ok": face_ok,
			"weapon_flip": weapon_flip, "grip_error_px": grip_error, "embedded": embedded }


func _cell(battle: Battle, i: int, kind: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var scale := float(img.get_width()) / get_viewport().get_visible_rect().size.x
	var feet := battle._cam.unproject_position(battle._players[0].global_position)
	var corner := Vector2i(((feet - Vector2(TILE.x * 0.5, TILE.y * 0.75)) * scale).round())
	var tile := img.get_region(Rect2i(corner, Vector2i((Vector2(TILE) * scale).round())))
	tile.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	if not _sheets.has(kind):
		var rows := ceili(float(GameDB.classes.size()) / COLUMNS)
		_sheets[kind] = Image.create_empty(COLUMNS * TILE.x, rows * TILE.y, false, img.get_format())
	var sheet: Image = _sheets[kind]
	sheet.blit_rect(tile, Rect2i(Vector2i.ZERO, TILE), Vector2i(i % COLUMNS, floori(float(i) / COLUMNS)) * TILE)


func _shot(label: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_save(get_viewport().get_texture().get_image(), label)


func _save(img: Image, label: String) -> void:
	if img.save_png(_dir + label + ".png") == OK:
		_shots.append(label)
	else:
		_issues.append(label + ": 캡처 저장 실패")
