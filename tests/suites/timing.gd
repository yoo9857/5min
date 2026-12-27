## 시간을 재는 시험. PC 가 바쁘면 흔들리므로 tools/test.py 가 맨 뒤에 혼자 돌린다
extends "res://tests/suite.gd"


func test_router() -> void:
	var stage := Node.new()
	add_child(stage)
	Router.stage = stage
	var old_fade := Router.fade_sec
	var old_min := Router.min_loading_sec
	Router.configure(Routes.LOBBY, 0.0, 0.0, PackedStringArray(["팁"]))
	var ok: bool = await Router.goto(Routes.LOBBY)
	check(ok and Router.current_path == Routes.LOBBY and stage.get_child_count() == 1 and stage.get_child(0) is Lobby, "전환: 로비로 이동")
	var failed := []
	var on_fail := func(path: String, _reason: String) -> void: failed.append(path)
	Router.transition_failed.connect(on_fail)
	var bad: bool = await Router.goto("res://scenes/no_such_scene.tscn")
	await get_tree().process_frame
	check(not bad and failed.size() == 1 and Router.current_path == Routes.LOBBY and stage.get_child(stage.get_child_count() - 1) is Lobby,
			"전환: 없는 장면이면 실패 알림 + 대체 화면(로비)으로")
	Router.transition_failed.disconnect(on_fail)
	var kept: Array[Resource] = [load(Routes.LOBBY), load(Routes.BOOT)]
	Router.fade_sec = 0.02
	get_tree().paused = true
	Router.goto(Routes.LOBBY)
	var second: bool = await Router.goto(Routes.LOBBY)
	check(not second and not Router.has_pending(), "전환: 같은 곳으로 연타하면 거절 (예약 안 함)")
	while Router.busy:
		await get_tree().process_frame
	check(not get_tree().paused and not Router.busy, "전환: 끝나면 일시정지가 풀려 있음")
	var arrived := []
	var on_done := func(path: String) -> void: arrived.append(path)
	Router.transition_finished.connect(on_done)
	Router.goto(Routes.LOBBY)
	Router.goto(Routes.BOOT)
	Router.goto(Routes.LOBBY + "_never")
	Router.goto(Routes.BATTLE)
	check(Router.has_pending(), "전환: 전환 중 다른 목적지는 예약")
	var until := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < until and (arrived.size() < 2 or Router.busy):
		await get_tree().process_frame
	check(arrived == [Routes.LOBBY, Routes.BATTLE], "전환: 예약은 마지막 것만, 지금 전환이 끝난 뒤 이어서 %s" % str(arrived))
	Router.transition_finished.disconnect(on_done)
	kept.clear()
	Router.stage = null
	Router.configure(Routes.LOBBY, old_fade, old_min, PackedStringArray())
	stage.queue_free()
	await get_tree().process_frame


## 멈춘 전투에서 나갈 때: 새 화면을 읽는 동안 옛 전투가 다시 움직이면, 그 사이 진 판이 멈춤을 다시 걸어 새 화면이 얼어붙었다 (2026-12-27)
## 대체 화면까지 못 열면 고른 언어로 알리고, 누르면 다시 시도한다
func test_nowhere_to_go() -> void:
	var stage := Node.new()
	add_child(stage)
	Router.stage = stage
	var home := Router.fallback_path
	var key := Router.trouble_key
	Router.fallback_path = "res://scenes/none.tscn"
	Router.trouble_key = "launch.trouble"
	var went: bool = await Router.goto("res://scenes/no_such_scene.tscn")
	check(not went and Router._status.visible and Router._status.text == T.t("launch.trouble") and not Router.busy, "전환: 갈 곳이 없으면 안내 글 (검은 화면 금지)")
	Router.fallback_path = Routes.LOBBY
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	Router._overlay.gui_input.emit(press)
	while Router.busy:
		await get_tree().process_frame
	check(Router.current_path == Routes.LOBBY and not Router._status.visible and is_zero_approx(Router._overlay.modulate.a), "전환: 안내 글을 누르면 다시 열린다")
	Router.fallback_path = home
	Router.trouble_key = key
	Router.stage = null
	stage.queue_free()
	await get_tree().process_frame


func test_leaving_paused() -> void:
	var stage := Node.new()
	var old := Node.new()
	add_child(stage)
	stage.add_child(old)
	var left: Array[Node.ProcessMode] = []
	old.tree_exiting.connect(func() -> void: left.append(old.process_mode))
	Router.stage = stage
	get_tree().paused = true
	Router.goto(Routes.LOBBY)
	while left.is_empty():
		await get_tree().process_frame
	check(left == [Node.PROCESS_MODE_DISABLED], "전환: 멈춰 둔 장면은 새 장면을 읽는 동안에도 멈춰 있다")
	while Router.busy:
		await get_tree().process_frame
	check(not get_tree().paused and not is_instance_valid(old), "전환: 새 화면은 멈춤 없이 열린다")
	Router.stage = null
	stage.queue_free()
	await get_tree().process_frame


func test_attack_timing() -> void:
	for cls: String in ["swordsman", "mage"]:
		Profile.equip_weapon(cls, "")
		var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
		battle.enter({ "class_id": cls })
		add_child(battle)
		await get_tree().process_frame
		await get_tree().process_frame
		var hero: Player = battle._players[0]
		var rig := hero._sprite
		if rig == null:
			check(false, "공격 타이밍: %s 그림 없음" % cls)
			continue
		rig.attack(0.2)
		var shown := rig.anim_length(&"attack") / rig._body.speed_scale
		check(shown <= 0.2 * HeroRig.ATTACK_FIT + 0.001 or rig.anim_length(&"attack") <= 0.2 * HeroRig.ATTACK_FIT,
				"공격 타이밍: 공격 간격 0.2초면 애니메이션이 %.2f초 (빨라짐 ×%.2f)" % [shown, rig._body.speed_scale])
		var target := Monster.new()
		battle._world.add_child(target)
		target.spawn("slime", GameDB.get_monster("slime"), hero.global_position + Vector3(2.0, 0, 0), 50.0)
		target.set_physics_process(false)
		hero.set_move_driver(func() -> Vector2: return Vector2.LEFT)
		# 실제 이동 거리로 방향을 정하므로 정지 전 왼쪽으로 한 틱 이동한다.
		var start_x := hero.global_position.x
		hero._move(1.0 / Engine.physics_ticks_per_second)
		check(hero.global_position.x < start_x and rig._base_anim == &"run_left", "공격 준비: %s 왼쪽으로 이동" % cls)
		hero._attack_cd = 0.0
		hero._auto_attack(0.0)
		hero.set_move_driver(func() -> Vector2: return Vector2.ZERO)
		hero._move(0.0)
		check(hero._pending_target == target and rig._body.animation == &"attack_right" and not rig._body.flip_h,
				"공격 방향: %s 왼쪽으로 이동 중 오른쪽 몬스터를 노리고 공격" % cls)
		if rig.has_hit_event():
			check(not hero._pending_shots.is_empty(), "공격 타이밍: %s 타격 프레임 전에는 쏘지 않고 기다림" % cls)
			var waited := 0.0
			while not hero._pending_shots.is_empty() and waited < 1.0:
				await get_tree().process_frame
				waited += get_process_delta_time()
			check(hero._pending_shots.is_empty() and waited < float(hero.stats["attack_interval"]) + 0.05,
					"공격 타이밍: %s 타격 프레임에 쏨 (%.2f초 뒤)" % [cls, waited])
			if rig.has_muzzle():
				var shot: Projectile = null
				for id: int in battle._projectile_pool._active:
					shot = battle._projectile_pool._active[id]
				var flat := Vector2(shot.global_position.x - hero.global_position.x, shot.global_position.z - hero.global_position.z) if shot != null else Vector2.INF
				var to_target := Vector2(target.global_position.x - hero.global_position.x, target.global_position.z - hero.global_position.z)
				check(shot != null and absf(flat.normalized().cross(to_target.normalized())) < 0.05 and shot._ball.position.y > Projectile.BALL_Y + 0.3,
						"공격 타이밍: 지팡이 탄은 그림만 무기 끝에서, 판정 경로는 용사 → 몬스터 일직선 (빗나가지 않게)")
		else:
			check(hero._pending_shots.is_empty(), "공격 타이밍: %s 타격 프레임이 없는 그림이면 바로 쏨" % cls)
		target.on_despawn()
		target.queue_free()
		rig.attack(1.0)
		hero._invuln = 0.0
		hero.take_damage(1.0)
		check(HeroRig._same_motion(rig._body.animation, &"attack"), "맞음: %s 공격 중에 맞아도 공격 동작은 끊기지 않음" % cls)
		rig._process(1.0)
		check(rig._body.animation == &"idle_left" and not rig._body.flip_h, "공격 복귀: %s 멈춘 뒤 마지막 이동 방향으로 대기" % cls)
		hero._invuln = 0.0
		hero.take_damage(1.0)
		var has_hit := rig._body.sprite_frames.has_animation(&"hit")
		check(rig._body.animation == (&"hit" if has_hit else rig._base_anim), "맞음: %s 맞으면 움찔 (그림에 hit 가 %s)" % [cls, "있음" if has_hit else "없어 그대로"])
		get_tree().paused = false
		battle.queue_free()
		await get_tree().process_frame


func test_mass_kill_budget() -> void:
	SpriteVisual.clear_cache()
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	add_child(battle)
	await get_tree().process_frame
	battle._start_battle("swordsman")
	battle._spawner._entries.clear()
	var ids: Array = battle._wave_monster_ids()
	check(ids.all(func(id: Variant) -> bool: return SpriteVisual._cache.has(str(id))) and battle._spawner.alive_count() == 0,
			"성능: 몬스터가 나오기 전에 이번 전투의 몬스터 그림 %d종을 미리 읽음" % ids.size())
	var warm := battle._world.get_node_or_null("WarmTowers") as Node3D
	var deck_size := Battle.deck_basic().size() + battle._hero_defs.size()
	check(warm != null and not warm.visible and warm.process_mode == Node.PROCESS_MODE_DISABLED and warm.get_child_count() == deck_size
			and warm.get_children().all(func(t: Node) -> bool: return t is Tower and not t.is_in_group("towers")) and battle._towers.is_empty(),
			"성능: 덱의 타워 %d종을 숨기고 멈춘 채 미리 지어 전투 내내 둠 (타워 무리 · 설치 목록에는 없음, 첫 설치 멈칫 방지)" % deck_size)
	var coin_a := IconView.create("coin", 30.0)
	var coin_b := IconView.create("coin", 30.0)
	var skin_a := UiTheme.battle_skin("btn_primary", null) as StyleBoxTexture
	var skin_b := UiTheme.battle_skin("btn_primary", null) as StyleBoxTexture
	check(coin_a.spin_frames() > 0 and coin_a._frames[0] == coin_b._frames[0] and coin_a._texture == coin_b._texture
			and (skin_a == null or skin_a.texture == skin_b.texture),
			"성능: 아이콘 · 테두리 그림은 한 번 읽어 붙들어 둔다 (창을 열 때마다 디스크에서 다시 풀지 않음 — 금화 하나 40~80ms 였음)")
	coin_a.free()
	coin_b.free()
	var plain: Array = ids.filter(func(id: Variant) -> bool: return not bool(GameDB.get_monster(str(id)).get("is_boss", false)))
	var spawn := func(n: int, hp_mult: float) -> Array[Monster]:
		var out: Array[Monster] = []
		for i: int in n:
			var id := str(plain[i % plain.size()])
			var m := (battle._monster_pools[id] as ObjectPool).acquire() as Monster
			m.spawn(id, GameDB.get_monster(id), battle._circle.global_position + Vector3(3.0 + i * 0.2, 0.0, 2.0), hp_mult)
			out.append(m)
		return out
	var fx: BattleFx = battle._fx
	var cfg: Dictionary = GameDB.bal("fx", {})
	var victims: Array[Monster] = spawn.call(30, 1.0e6)
	await get_tree().process_frame
	fx._process(0.016)
	var texts_before := fx.shown_texts()
	var spill := 0
	for i: int in victims.size():
		if i >= int(cfg["kill_per_frame"]):
			spill += int(GameDB.get_monster(victims[i].monster_id).get("gold", 0))
		victims[i].take_damage(1.0e12)
	var shown := fx.shown_texts() - texts_before
	check(battle.kills >= 30 and shown <= int(cfg["kill_per_frame"]) + int(cfg["text_per_frame"]) and fx.spilled_gold() == spill,
			"성능: 한 프레임에 30마리 처치 → 글자 %d개만 (한도 %d+%d), 넘친 골드 %d 는 모아 둠" % [shown, cfg["kill_per_frame"], cfg["text_per_frame"], spill])
	var hud: Hud = battle._hud
	var buttons_right := true
	for id: String in hud.build_bar.buttons:
		buttons_right = buttons_right and (hud.build_bar.buttons[id] as Button).disabled == (hud.is_short(id) or not hud.is_build_ready())
	check(hud.build_bar.gold_label.text == Hud.format_gold(battle._wallet.gold) and buttons_right,
			"성능: 금화 상자의 숫자는 처치마다 바로 맞고, 설치 칸은 살 수 있는지가 바뀔 때만 다시 그려도 상태가 맞음")
	fx._process(0.016)
	check(fx.spilled_gold() == 0 and fx.shown_texts() >= 1, "성능: 넘친 골드는 다음 프레임에 한 줄로 띄우고 비움")
	var crowd: Array[Monster] = spawn.call(20, 1.0e6)
	fx._process(0.016)
	texts_before = fx.shown_texts()
	for m: Monster in crowd:
		m.take_damage(1.0, null, true)
	shown = fx.shown_texts() - texts_before
	check(shown >= 1 and shown <= int(cfg["crit_per_frame"]), "성능: 범위 치명타 20마리 → 치명타 숫자 %d개만 (한도 %d)" % [shown, cfg["crit_per_frame"]])
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


## 전투 3D 해상도 자동 조절의 판단 (RenderScale.next_scale): 넘치면 내리고, 올려도 예산 안일 때만 올리고, 상한 · 하한을 지킨다
func test_render_scale_steps() -> void:
	check(is_equal_approx(RenderScale.next_scale(1.0, 28.0, 14.0, 0.75, 1.0, 0.05), 0.75), "3D 배율: 예산의 두 배면 하한까지 내림")
	check(is_equal_approx(RenderScale.next_scale(1.0, 15.0, 14.0, 0.75, 1.0, 0.05), 0.95), "3D 배율: 조금 넘치면 적어도 한 칸 내림")
	check(is_equal_approx(RenderScale.next_scale(0.8, 8.0, 14.0, 0.75, 1.0, 0.05), 0.95), "3D 배율: 여유가 있으면 예산 안에 드는 가장 큰 배율로 한 번에 올림 (버퍼를 여러 번 다시 만들지 않게)")
	check(is_equal_approx(RenderScale.next_scale(0.8, 11.0, 14.0, 0.75, 1.0, 0.05), 0.8), "3D 배율: 올리면 예산에 바짝 붙으면 그대로 (흔들림 방지)")
	check(is_equal_approx(RenderScale.next_scale(1.0, 5.0, 14.0, 0.75, 1.0, 0.05), 1.0), "3D 배율: 화면 너비 상한을 넘지 않음")
	check(is_equal_approx(RenderScale.next_scale(0.75, 40.0, 14.0, 0.75, 1.0, 0.05), 0.75), "3D 배율: 하한 아래로 내리지 않음")
	check(is_equal_approx(RenderScale.next_scale(0.9, 0.0, 14.0, 0.75, 1.0, 0.05), 0.9), "3D 배율: 잰 값이 없으면(헤드리스 · 첫 프레임) 그대로")
	var state := { "fps": 60, "tight": 0, "easy": 0 }
	for i: int in 2:
		state = RenderScale.next_fps(state, 20.0, 0.75, 0.75, 0.85, 40, 3, 8)
	check(int(state["fps"]) == 60 and int(state["tight"]) == 2, "자동 프레임: 최저 3D 에서 넘치는 판단이 두 번이면 아직 60")
	state = RenderScale.next_fps(state, 20.0, 0.75, 0.75, 0.85, 40, 3, 8)
	check(int(state["fps"]) == 40, "자동 프레임: 세 번 이어지면 40 으로 고정 (120Hz 화면)")
	var above := RenderScale.next_fps({ "fps": 60, "tight": 2, "easy": 0 }, 20.0, 0.9, 0.75, 0.85, 40, 3, 8)
	check(int(above["fps"]) == 60 and int(above["tight"]) == 0, "자동 프레임: 3D 를 아직 내릴 수 있으면 프레임은 그대로 (배율이 먼저)")
	var calm := { "fps": 40, "tight": 0, "easy": 0 }
	for i: int in 8:
		calm = RenderScale.next_fps(calm, 9.0, 1.0, 0.75, 0.85, 40, 3, 8)
	check(int(calm["fps"]) == 60, "자동 프레임: 최저 3D 로 60 이 여유 있게 들어간다는 판단이 이어지면 60 으로 돌아감")
	var busy := RenderScale.next_fps({ "fps": 40, "tight": 0, "easy": 7 }, 23.0, 1.0, 0.75, 0.85, 40, 3, 8)
	check(int(busy["fps"]) == 40 and int(busy["easy"]) == 0, "자동 프레임: 한 번이라도 빠듯하면 60 으로 돌아가지 않고 처음부터 다시 셈")
	var fixed := RenderScale.next_fps({ "fps": 40, "tight": 0, "easy": 7 }, 19.0, 1.0, 0.75, 0.85, 40, 3, 8, 0.7)
	check(int(fixed["fps"]) == 40, "자동 프레임: 해상도와 무관한 몫(30%)을 셈에 넣으면 19ms 에서는 60 으로 서두르지 않음 (오락가락 방지)")
	check(is_equal_approx(RenderScale.estimate(20.0, 1.0, 0.5, 0.7), 20.0 * (0.3 + 0.7 * 0.25)), "3D 배율 어림: 70% 만 점 수에 비례")
	check(RenderScale.from_interval(16.9, 3.0, 60) == 0.0, "3D 배율(간격): 제때 나온 화면은 알 수 없음 (그대로 둠)")
	check(is_equal_approx(RenderScale.from_interval(33.3, 5.0, 60), 33.3), "3D 배율(간격): 그리는 데 늦으면 간격이 그래픽 칩 시간")
	check(RenderScale.from_interval(33.3, 30.0, 60) == 0.0, "3D 배율(간격): 스크립트가 막은 것이면 그래픽을 낮추지 않음")
	check(RenderScale.heavy_checks(1, 50.0, 0.75, 0.75, 30, 1.15) == 2, "가벼운 화면: 30프레임조차 최저 3D 로 못 지키면 셈을 올림")
	check(RenderScale.heavy_checks(2, 50.0, 0.9, 0.75, 30, 1.15) == 0, "가벼운 화면: 3D 를 더 내릴 수 있으면 아직 아님")
	check(RenderScale.heavy_checks(2, 34.0, 0.75, 0.75, 30, 1.15) == 0, "가벼운 화면: 30프레임을 지키면 원래 화면 그대로")


## 그래픽 칩 시간을 못 재는 기기(OpenGL ES)를 흉내 내 끝까지 돌려 본다: 느리면 낮추고, 자리를 잡으면 더 흔들리지 않는다.
## 화면은 주사율(60)의 배수로만 나온다. full = 원래 바닥을 1.0배로 그리는 시간, 가벼운 바닥은 그 45%
func _blind_phone(full: float) -> Dictionary:
	var scaler := RenderScale.new()
	scaler.set_process(false)
	add_child(scaler)
	var vp := scaler.get_viewport()
	var changes := 0
	var late := 0
	for i: int in 240:
		var gpu := full * (0.45 if RenderScale.light else 1.0) * (0.3 + 0.7 * vp.scaling_3d_scale * vp.scaling_3d_scale)
		var gap := maxf(ceilf(gpu / 16.667) * 16.667, 1000.0 / float(scaler._fps))
		var before := [vp.scaling_3d_scale, scaler._fps, RenderScale.light]
		scaler._gaps = PackedFloat32Array([gap])
		scaler._works = PackedFloat32Array([3.0])
		scaler._judge(scaler._measure())
		if i >= 200:
			changes += int(before != [vp.scaling_3d_scale, scaler._fps, RenderScale.light])
			late += int(gap > 1000.0 / float(scaler._fps) * RenderScale.LATE)
	var out := { "scale": vp.scaling_3d_scale, "fps": scaler._fps, "light": RenderScale.light, "changes": changes, "late": late }
	scaler._measured = false
	scaler.free()
	RenderScale.light = false
	return out


func test_render_scale_without_gpu_timer() -> void:
	var fast := _blind_phone(12.0)
	check(int(fast["fps"]) == 60 and is_equal_approx(float(fast["scale"]), 1.0) and not bool(fast["light"]), "시간을 못 재는 기기: 빠르면 원래 화면 그대로 %s" % [fast])
	var middle := _blind_phone(24.0)
	check(not bool(middle["light"]) and int(middle["late"]) == 0 and int(middle["changes"]) == 0, "시간을 못 재는 기기: 조금 느리면 3D 만 낮추고 자리를 잡음 %s" % [middle])
	var old := _blind_phone(70.0)
	check(int(old["late"]) == 0 and int(old["changes"]) == 0 and int(old["fps"]) < 60, "시간을 못 재는 기기: 많이 느리면 프레임까지 낮춰 제때 나오고 더 흔들리지 않음 %s" % [old])
	var ancient := _blind_phone(130.0)
	check(bool(ancient["light"]) and int(ancient["late"]) == 0 and int(ancient["changes"]) == 0, "시간을 못 재는 기기: 아주 느리면 가벼운 화면으로 바꿔 제때 나옴 %s" % [ancient])


## 기기 측정용 PerfLab: 요청(파일 · 인자)이 없으면 전투에 붙지 않고, 파일은 한 번 쓰고 지우며, 재는 중에 전투가 사라져도 멈춤이 남지 않는다
func test_perf_lab_gate() -> void:
	var host := Node.new()
	add_child(host)
	PerfLab.attach_if_asked(host)
	check(host.get_child_count() == 0, "PerfLab: 요청이 없으면 붙지 않음")
	var f := FileAccess.open(PerfLab.TRIGGER_FILE, FileAccess.WRITE)
	f.store_string("5")
	f.close()
	PerfLab.attach_if_asked(host)
	var lab := host.get_child(0) as PerfLab if host.get_child_count() == 1 else null
	check(lab != null and is_equal_approx(lab.start_after_sec, 5.0) and not FileAccess.file_exists(PerfLab.TRIGGER_FILE),
			"PerfLab: user://perf_lab.txt 가 있으면 한 번 붙고(기다릴 초 5) 파일을 지움")
	if lab != null:
		lab._paused_by_lab = true
		get_tree().paused = true
	host.free()
	check(not get_tree().paused, "PerfLab: 재는 중에 전투가 사라지면 멈춤을 푼다")
	get_tree().paused = false
	await get_tree().process_frame
