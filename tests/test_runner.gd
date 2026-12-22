## 헤드리스 테스트: godot --headless --path . res://tests/test_runner.tscn
## 실패 수를 종료 코드로 돌려준다 (0 = 전부 통과).
extends Node

var _fails := 0
var _passes := 0


const TEST_PROFILE := "user://test_profile.json"
const TEST_SAVE := "user://test_save.json"


## 테스트가 기대하는 화면 글자의 언어. 기기 언어를 따르게 두면 한국어 기기에서는 통과하고 영어 기기(CI)에서는 화면 글자 비교가 실패했다.
## 세이브를 지우고 프로필을 새로 열면 언어 설정도 처음(기기 언어)으로 돌아가므로, 새로 연 뒤에는 다시 둔다
const TEST_LANGUAGE := "ko"


func _ready() -> void:
	_clear_save(TEST_PROFILE)
	Profile.unlock_all = true
	Profile.open(TEST_PROFILE)
	Profile.set_setting("language", TEST_LANGUAGE)
	test_data_loaded()
	test_save_store()
	test_profile()
	test_boot_checks()
	await test_router()
	await test_lobby()
	await test_shop()
	await test_backend()
	await test_dev_mode()
	await test_attendance()
	await test_daily()
	await test_events()
	await test_mail_invite()
	test_tester_gift()
	await test_consent_gate()
	await test_clear_gift_review()
	await preload("res://tests/coupon_checks.gd").new().run(check, self)
	await preload("res://tests/ad_reward_checks.gd").new().run(check, self)
	await preload("res://tests/ranking_checks.gd").new().run(check, self)
	await preload("res://tests/landscape_checks.gd").new().run(check, self)
	await preload("res://tests/stat_checks.gd").new().run(check, self)
	await test_account()
	await test_endless()
	await test_raid()
	await preload("res://tests/raid_entrance_checks.gd").new().run(check, self)
	await test_legal()
	await test_character_page_many()
	await test_battle_entry()
	test_bad_json_is_handled()
	test_bal_fallback()
	test_csv_validation()
	await test_object_pool()
	test_supply_schedule()
	test_upgrade_roll_and_cap()
	await test_battle_scene_boots()
	await test_mass_kill_budget()
	test_ground_gpu_rules()
	test_occlusion_rules()
	test_render_scale_steps()
	await test_perf_lab_gate()
	test_ground_chunks()
	await test_pause_and_hud()
	await test_vip_speed_key()
	test_skill_button_input()
	test_state_transitions()
	test_balance_sanity()
	test_tower_rules()
	await test_monster_slow()
	await test_tower_runes()
	await test_story()
	await preload("res://tests/story_chapter_checks.gd").new().run(check, self)
	await test_texts_and_settings()
	await test_story_layout_stable()
	await test_click_fx()
	test_gacha_rules()
	await test_gacha_page()
	test_gacha_reveal()
	await test_tower_attacks()
	test_tower_cadence()
	test_tower_volley()
	test_tower_craft()
	await test_tower_page()
	await test_hero_tower_in_battle()
	await test_weapons()
	prop_equip_pose()
	test_hero_look()
	test_idle_directions()
	test_hero_directions()
	test_other_hero_directions()
	test_fist_span()
	await test_hero_rig_in_battle()
	await test_depth_rule()
	await test_attack_timing()
	test_ground_hits()
	await test_weapon_try_on()
	test_hero_skills()
	await test_skill_runner()
	await test_combat_feel()
	test_map_layout()
	test_map_terrain()
	test_stage_maps()
	await test_story_battle_field()
	await test_monster_marches_and_breaks_off()
	test_spawner_warns_before_wave()
	prop_wallet_never_negative()
	test_towers_affordable_in_time()
	await prop_object_pool_invariants()
	prop_supply_schedule_invariants()
	prop_upgrade_roll_invariants()
	prop_csv_never_crashes()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	print("\n결과: 통과 %d / 실패 %d" % [_passes, _fails])
	get_tree().quit(_fails)


func check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("  PASS  ", label)
	else:
		_fails += 1
		printerr("  FAIL  ", label)


func test_data_loaded() -> void:
	check(GameDB.load_errors.is_empty(), "데이터 파일 오류 없음 %s" % str(GameDB.load_errors))
	check(GameDB.classes.has("swordsman") and GameDB.classes.has("mage"), "검사·마법사 존재")
	check(GameDB.waves.size() > 0, "웨이브 존재")
	for e: Dictionary in GameDB.waves:
		check(GameDB.monsters.has(e["monster"]), "웨이브 몬스터 '%s' 정의됨" % e["monster"])


func test_bad_json_is_handled() -> void:
	var before := GameDB.load_errors.size()
	check(GameDB.parse_json_text("{ broken", "test") == null, "깨진 JSON → null")
	check(GameDB.load_errors.size() == before + 1, "깨진 JSON → 오류 기록")
	GameDB.load_errors.resize(before)


func test_bal_fallback() -> void:
	check(GameDB.bal("no.such.key", 42) == 42, "없는 밸런스 키 → 기본값")
	check(GameDB.bal("battle_duration_sec", 0) == 300, "밸런스 정수 읽기")


func test_csv_validation() -> void:
	var table := { "output": "map", "key": "id", "columns": {
		"id": { "type": "string" }, "name": { "type": "string" },
		"hp": { "type": "int", "min": 1 }, "kind": { "type": "enum", "values": ["a", "b"] },
		"ref": { "type": "ref", "table": "m" } } }
	var conv := CsvTable.new()
	var out: Dictionary = conv.build("res://tests/fixtures/bad.csv", table, { "m": ["m1"] })
	check(out.has("ok") and out["ok"]["hp"] == 10, "CSV 정상 행 변환·타입")
	check(out.size() == 2, "CSV 오류 행 제외 (ok, dup 첫 행만 남음)")
	var joined := "\n".join(conv.errors)
	check("중복" in joined, "CSV 키 중복 감지")
	check("-3" in joined, "CSV 최소값 위반 감지")
	check("zzz" in joined, "CSV enum 위반 감지")
	check("없음" in joined, "CSV 참조 무결성 감지")
	check("'name' 값이 비어" in joined, "CSV 필수값 누락 감지")
	var missing := CsvTable.new()
	missing.build("res://tests/fixtures/none.csv", table, {})
	check(missing.errors.size() == 1, "CSV 파일 없음 → 오류 1건")


func test_object_pool() -> void:
	var pool := ObjectPool.new()
	add_child(pool)
	pool.setup("t", func() -> Node: return Node3D.new(), 2, 1)
	var a := pool.acquire()
	var b := pool.acquire()
	check(a != null and b != null, "풀에서 2개 꺼냄")
	check(pool.acquire() == null, "최대치 초과 → null")
	check(pool.release(a), "반납 성공")
	check(not pool.release(a), "중복 반납 거부")
	check(pool.acquire() == a, "반납한 노드 재사용")
	b.queue_free()
	await get_tree().process_frame
	pool.release_all()
	check(pool.active_count() == 0, "release_all 후 활성 0")
	var bad := ObjectPool.new()
	add_child(bad)
	bad.setup("bad", func() -> int: return 123, 1)
	check(bad.acquire() == null, "factory 가 Node 아님 → null")
	pool.queue_free()
	bad.queue_free()


func test_supply_schedule() -> void:
	var s := SupplySchedule.new([120, 60, -5, "x"], true)
	check(s.update(30.0) == 0 and s.pending == 0, "보급: 첫 시각 전에는 없음")
	check(s.update(61.0) == 1, "보급: 60초가 지나면 1회")
	check(s.update(500.0) == 1 and s.pending == 2, "보급: 한 번에 여러 시각을 지나도 하나씩 쌓임 (음수·글자 시각은 무시)")
	check(s.on_kill({ "is_boss": true }) == 1 and s.on_kill({}) == 0 and s.pending == 3, "보급: 보스 처치만 보급")
	check(s.take() and s.take() and s.take() and not s.take(), "보급: 쌓인 만큼만 꺼냄")
	check(SupplySchedule.new([], false).on_kill({ "is_boss": true }) == 0, "보급: on_boss_kill=false 면 보스도 보급 없음")


func test_upgrade_roll_and_cap() -> void:
	var up := UpgradeSystem.new(GameDB.upgrades, 1)
	var cards := up.roll(3)
	var ids := cards.map(func(c: Dictionary) -> String: return c["id"])
	check(cards.size() == 3, "카드 3장")
	check(ids.size() == {}.merged(_to_set(ids)).size(), "카드 중복 없음")
	var kinds := {}
	for c: Dictionary in GameDB.upgrades:
		kinds[c["kind"]] = true
	check(kinds.has("tower") and kinds.has("rune"), "보급 카드: 타워 강화와 룬이 둘 다 있음")
	var rules: Dictionary = GameDB.bal("towers", {})
	var fire: Dictionary = GameDB.towers["arrow"]
	var ice: Dictionary = GameDB.towers["ice"]
	var dmg := _card("arrow_dmg")
	for i: int in 9:
		up.apply(dmg)
	check(up.stack_of("arrow_dmg") == int(dmg["max_stack"]), "보급 카드: max_stack 초과 적용 거부")
	var f := up.tower_stats("arrow", fire, rules)
	check(is_equal_approx(f["damage"], float(fire["damage"]) * pow(float(dmg["value"]), int(dmg["max_stack"]))), "타워 강화: 화살 카드가 화살 타워 공격력에 곱해짐")
	check(is_equal_approx(up.tower_stats("ice", ice, rules)["damage"], float(ice["damage"])), "타워 강화: 화살 카드는 얼음 타워에 영향 없음")
	up.apply(_card("rune_chain"))
	check(up.tower_stats("ice", ice, rules)["extra_targets"] == 1 and up.tower_stats("arrow", fire, rules)["runes"] == 1, "룬: all 룬은 모든 타워에 붙고 룬 수로 셈")
	check(not up.apply({ "id": "bad", "op": "pow", "max_stack": 1 }), "보급 카드: 모르는 연산 거부")


func _card(id: String) -> Dictionary:
	return GameDB.upgrades.filter(func(c: Dictionary) -> bool: return c["id"] == id)[0]


func test_tower_runes() -> void:
	var base: Dictionary = GameDB.towers["arrow"]
	var mods := [
		{ "target": "all", "stat": "extra_targets", "op": "add", "value": 1.0, "rune": true },
		{ "target": "all", "stat": "splash", "op": "add", "value": 1.0, "rune": true },
	]
	var st := UpgradeSystem.compute(base, mods, { "splash_ratio": 0.5, "crit_mult": 3.0 })
	st["crit_chance"] = 0.0
	var tower := Tower.new()
	add_child(tower)
	tower.setup(base, st)
	var spots := [Vector3(2, 0, 0), Vector3(2.8, 0, 0), Vector3(-2.2, 0, 0), Vector3(30, 0, 0)]
	var ms: Array[Monster] = []
	for at: Vector3 in spots:
		var m := Monster.new()
		add_child(m)
		m.spawn("golem_boss", GameDB.get_monster("golem_boss"), at, 1.0)
		ms.append(m)
	tower._physics_process(10.0)
	var lost := ms.map(func(m: Monster) -> float: return m.max_hp - m.hp)
	var d := float(base["damage"])
	check(is_equal_approx(lost[0], d) and is_equal_approx(lost[1], d * 0.5), "룬: 폭발 — 맞은 적 주변(1칸 안)에 절반 피해")
	check(is_equal_approx(lost[2], d), "룬: 연쇄 — 다음 가까운 적도 맞음")
	check(is_equal_approx(lost[3], 0.0), "룬: 사거리 밖 적은 안 맞음")
	st["crit_chance"] = 1.0
	st["extra_targets"] = 0
	st["splash"] = 0.0
	tower.apply_stats(st)
	var before := ms[0].hp
	tower._cd = 0.0
	tower._physics_process(0.01)
	check(is_equal_approx(before - ms[0].hp, d * 3.0), "룬: 치명 — crit_mult 배 피해")
	var spike := UpgradeSystem.compute(GameDB.towers["ice"], [{ "target": "ice", "stat": "damage", "op": "add", "value": 6.0, "rune": true }], {})
	check(spike["damage"] == 6.0 and spike["slow_ratio"] > 0.0, "룬: 얼음 가시 — 얼음 타워가 둔화 + 피해")
	var wild := UpgradeSystem.compute(base, [{ "target": "all", "stat": "interval", "op": "mul", "value": 0.0, "rune": false },
		{ "target": "all", "stat": "crit_chance", "op": "add", "value": 9.0, "rune": true }], {})
	check(wild["interval"] >= UpgradeSystem.MIN_INTERVAL and wild["crit_chance"] <= 1.0, "보급 카드: 능력치는 안전 범위로 잘림")
	for m: Monster in ms:
		m.on_despawn()
		m.queue_free()
	tower.queue_free()
	await get_tree().process_frame


func test_battle_scene_boots() -> void:
	var scene: PackedScene = load("res://scenes/battle.tscn")
	var battle := scene.instantiate()
	add_child(battle)
	await get_tree().process_frame
	battle._start_battle("swordsman")
	for i: int in 30:
		battle._process(1.0)   # 30초 빨리 감기
		await get_tree().physics_frame
	check(battle.state != battle.State.CLASS_SELECT, "전투 시작됨")
	check(battle._spawner.alive_count() > 0, "몬스터 생성됨")
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


## 성능 예산 (docs/PERFORMANCE.md): 필살기처럼 한 프레임에 수십 마리가 맞거나 쓰러져도 글자 · 파편 · 설치 칸 갱신은 한도 안에서만,
## 몬스터 그림은 전투 시작 때 미리 읽혀 처음 나올 때 멈칫하지 않는다. 시간 대신 일의 개수로 본다 (CI 의 시간은 흔들린다).
## 바닥 조각 (GroundMesh): 이웃 조각의 경계 꼭짓점 법선이 같고(빛이 끊기지 않음), 한 판으로 만들던 법선과 거의 같으며,
## 언덕 · 스탬프가 없는 조각만 그 부분을 뺀 셰이더를 쓴다 (언덕이 있는 맵 forest_7 의 높은 곳 · 낮은 곳)
func test_ground_chunks() -> void:
	var layout := GameDB.layout_for_stage("forest_7")
	var holder := Node3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = load(GroundMesh.SHADER_PATH) as Shader
	mat.set_shader_parameter("stamps", PackedVector4Array([Vector4(3.0, 2.0, 3.0, 0.0)]))
	mat.set_shader_parameter("stamp_count", 1)
	var rect := Rect2(-30.0, -30.0, 60.0, 60.0)
	var ground := GroundMesh.new(layout)
	ground.add(rect, mat, 0.5)
	ground.finish(holder)
	var normals := {}
	var seam_gap := 0.0
	var defines := {}
	for mi: MeshInstance3D in holder.get_children():
		var arrays := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i: int in verts.size():
			var key := Vector2i(roundi(verts[i].x * 4.0), roundi(verts[i].z * 4.0))
			if normals.has(key):
				seam_gap = maxf(seam_gap, rad_to_deg((normals[key] as Vector3).angle_to(ns[i])))
			normals[key] = ns[i]
		defines[(mi.material_override as ShaderMaterial).shader.code.substr(0, 80)] = true
	check(seam_gap < 0.01, "바닥 조각: 이웃 조각 경계의 법선이 같음 (최대 %.3f도)" % seam_gap)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 120
	for iz: int in n + 1:
		for ix: int in n + 1:
			var p := rect.position + rect.size * Vector2(float(ix) / n, float(iz) / n)
			st.add_vertex(Vector3(p.x, layout.ground_height_at(p) - GroundMesh.SINK, p.y))
	for iz: int in n:
		for ix: int in n:
			var a := iz * (n + 1) + ix
			for k: int in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(k)
	st.generate_normals()
	var old := st.commit_to_arrays()
	var worst := 0.0
	var old_v: PackedVector3Array = old[Mesh.ARRAY_VERTEX]
	var old_n: PackedVector3Array = old[Mesh.ARRAY_NORMAL]
	for i: int in old_v.size():
		var key := Vector2i(roundi(old_v[i].x * 4.0), roundi(old_v[i].z * 4.0))
		if normals.has(key) and absf(old_v[i].x) < 29.0 and absf(old_v[i].z) < 29.0:
			worst = maxf(worst, rad_to_deg((normals[key] as Vector3).angle_to(old_n[i])))
	check(worst < 3.0, "바닥 조각: 한 판으로 만들던 법선과 거의 같음 (최대 %.2f도)" % worst)
	check(defines.size() >= 2 and holder.get_child_count() == defines.size(), "바닥 조각: 조각마다 필요한 부분만 넣은 셰이더 사본을 쓰고, 사본마다 메시 하나 (%d가지 · 노드 %d)" % [defines.size(), holder.get_child_count()])
	holder.free()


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


## 바닥 셰이더는 폰에서 전투 그래픽 칩 시간의 대부분이다 (docs/PERFORMANCE.md §4, S20+ 에서 한 가지씩 재 봄).
## 재서 이득이 확인된 것(셰이더 안 조명 · 노이즈 격자 텍스처)이 빠지지 않게 하고, 셰이더 안 조명이 받는 장면 값이 있는지 본다.
func test_ground_gpu_rules() -> void:
	var code := ""
	for line: String in FileAccess.get_file_as_string("res://game/battle/ground.gdshader").split("\n"):
		code += line.get_slice("//", 0) + "\n"
	var body := code.substr(code.find("void fragment()"))
	check(code.contains("unshaded") and body.contains("scene_light("), "바닥 셰이더: Godot 조명 대신 셰이더 안 조명 (폰에서 약 3ms)")
	check(code.contains("noise_lattice") and not code.contains("corner(i + vec2(1.0, 0.0))"), "바닥 셰이더: 노이즈는 격자 텍스처 한 번 읽기 (해시 네 번 섞기 아님)")
	for g: String in ["scene_sun_dir", "scene_sun_light", "scene_ambient"]:
		check(ProjectSettings.has_setting("shader_globals/" + g), "전역 셰이더 값 %s 이 project.godot 에 있음" % g)
	var tex := NoiseLattice.texture()
	check(tex.get_width() == NoiseLattice.SIZE and tex.get_format() == Image.FORMAT_RH, "노이즈 격자: %d칸 · 반정밀" % NoiseLattice.SIZE)


## 가림 연출 규칙 중 숫자로 지킬 수 있는 것 (화면으로 재는 것은 tools/verify/occlusion_sweep: 깜빡임 · 사라짐 · 뒤 느낌)
func test_occlusion_rules() -> void:
	var reveal := FileAccess.get_file_as_string("res://game/entities/hero_reveal.gdshaderinc")
	var open := float(reveal.get_slice("#define HERO_VEIL_OPEN ", 1).get_slice("\n", 0))
	var margin := float((GameDB.bal("visual.hero_reveal", {}) as Dictionary).get("margin", 1.0))
	check(reveal.contains("#define HERO_VEIL_OPEN ") and margin + open <= 0.0,
			"가림: 투시 창이 용사가 물체 깊이를 넘기 전에 다 열림 (margin %.2f + 여는 거리 %.2f ≤ 0) — 늦으면 나무를 지날 때마다 용사가 깜빡 사라졌다" % [margin, open])
	var hero_lo := HeroRig.BODY_PRIORITY + roundi(EquipPose.LAYER_GLOW * HeroRig.LAYER_STEPS) - 1
	var hero_hi := HeroRig.BODY_PRIORITY + roundi(EquipPose.LAYER_FRONT * HeroRig.LAYER_STEPS)
	check(Visuals.HERO_UNDER_PRIORITY < hero_lo and Visuals.HERO_VEIL_PRIORITY > hero_hi,
			"가림: 그리기 순서 아래 그리기 %d < 용사 겹 %d~%d < 덮개 %d" % [Visuals.HERO_UNDER_PRIORITY, hero_lo, hero_hi, Visuals.HERO_VEIL_PRIORITY])
	var modes := {}
	for path: String in ["res://game/battle/guardian_stone.gdshader", "res://game/battle/guardian_stone_veil.gdshader", "res://game/battle/prop_billboard_under.gdshader",
			"res://game/entities/tower_body_under.gdshader"]:
		modes[path.get_file()] = FileAccess.get_file_as_string(path).get_slice("render_mode", 1).get_slice(";", 0).strip_edges()
	check(modes["guardian_stone.gdshader"] == modes["guardian_stone_veil.gdshader"] and str(modes["guardian_stone.gdshader"]).contains("blend_mix"),
			"가림: 수호 나무 두 번 그리기가 같은 섞기 (방식이 다르면 용사가 오갈 때 잎 모양이 번갈아 바뀌었다)")
	check(str(modes["prop_billboard_under.gdshader"]).contains("depth_draw_always") and str(modes["tower_body_under.gdshader"]).contains("depth_draw_always"),
			"가림: 숲 소품 · 타워 아래 그리기가 깊이를 씀 (겹친 두 그루 · 타워가 섞이지 않게)")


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
	check(hud.header.gold_label.text == Hud.format_gold(battle._wallet.gold) and buttons_right,
			"성능: 골드 칩은 처치마다 바로 맞고, 설치 칸은 살 수 있는지가 바뀔 때만 다시 그려도 상태가 맞음")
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


## VIP 전투 속도 단추: 혜택이 있을 때만 머리줄에 생기고, 누를 때마다 ×1 ↔ ×2 · 설정에 남고 · 레이드 상한을 넘지 않는다
func test_vip_speed_key() -> void:
	var perks := (Profile.data["shop"] as Dictionary)["perks"] as Array
	var had := perks.has("speed_x2")
	var setting_before := bool(Profile.setting("battle_speed_x2"))
	perks.erase("speed_x2")
	var plain: Battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	add_child(plain)
	await get_tree().process_frame
	check(plain._hud.header.speed_button == null and is_equal_approx(Engine.time_scale, 1.0), "전투 속도 단추: VIP 혜택이 없으면 머리줄에 없고 1배")
	plain.free()
	perks.append("speed_x2")
	Profile.set_setting("battle_speed_x2", true)
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var header := battle._hud.header
	var fast := float(GameDB.bal("shop.battle_speed", 2.0))
	var key := header.speed_button
	check(key != null and key.visible and key.get_index() == 0 and is_equal_approx(Engine.time_scale, fast) and header._speed_label.text == "×%d" % roundi(fast),
			"전투 속도 단추: VIP 면 전투 정보 왼쪽에 생기고, 설정대로 ×%d 로 시작" % roundi(fast))
	if key == null:
		battle.free()
		return
	var rect := key.get_global_rect()
	check(not rect.intersects(header.time_plate.get_global_rect()) and rect.end.x <= header.details_button.get_global_rect().position.x + 0.5
			and is_equal_approx(rect.size.y, header.pause_button.get_global_rect().size.y),
			"전투 속도 단추: 시간 판과 겹치지 않고 다른 단추와 같은 크기로 나란히 (%s)" % str(rect))
	key.pressed.emit()
	check(is_equal_approx(Engine.time_scale, 1.0) and not bool(Profile.setting("battle_speed_x2")) and header._speed_label.text == "×1"
			and header._speed_icon.tint == UiTheme.TEXT, "전투 속도 단추: 누르면 ×1 · 설정에도 남음 (다음 전투 · 설정 창이 같은 값)")
	key.pressed.emit()
	check(is_equal_approx(Engine.time_scale, fast) and bool(Profile.setting("battle_speed_x2")) and header._speed_icon.tint == HudKit.GOLD_COLOR
			and key.accessibility_name == T.t("battle.speed_name", [roundi(fast)]), "전투 속도 단추: 다시 누르면 ×%d · 금빛" % roundi(fast))
	check(header.zones().any(func(z: Dictionary) -> bool: return str(z["name"]) == "전투 속도"), "전투 속도 단추: 머리줄 배치 구역에 들어감 (겹침 검사 대상)")
	battle.speed_cap = 1.0
	battle.apply_speed()
	check(is_equal_approx(Engine.time_scale, 1.0) and not key.visible, "전투 속도 단추: 레이드 상한이 1배면 단추를 숨기고 1배")
	battle.speed_cap = fast
	battle.apply_speed()
	check(is_equal_approx(Engine.time_scale, fast) and key.visible, "전투 속도 단추: 레이드 상한 안에서는 그대로 ×%d" % roundi(fast))
	battle.free()
	check(is_equal_approx(Engine.time_scale, 1.0), "전투 속도: 전투를 나가면 보통 속도")
	var raid_battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	raid_battle.enter({ "class_id": "swordsman", "mode": "boss", "stage_id": "forest_3" })
	add_child(raid_battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var raid_header := raid_battle._hud.header
	var raid_key := raid_header.speed_button
	var plate := raid_header.time_plate.get_global_rect()
	check(raid_key != null and raid_key.visible and plate.size.x >= 120.0 and not plate.intersects(raid_key.get_global_rect())
			and not plate.intersects(raid_header.gold_chip.get_global_rect()),
			"전투 속도 단추: 레이드 머리줄에서도 시간 판이 골드 칩 · 속도 단추 사이에 겹치지 않고 들어감 (판 %s)" % str(plate))
	raid_battle.free()
	if not had:
		perks.erase("speed_x2")
	Profile.set_setting("battle_speed_x2", setting_before)


func test_pause_and_hud() -> void:
	var battle: Node = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	add_child(battle)
	await get_tree().process_frame
	battle._start_battle("swordsman")
	var hud: Hud = battle._hud
	hud.header.pause_button.pressed.emit()
	check(battle.state == battle.State.PAUSED and get_tree().paused and hud.is_modal_open(), "일시정지: 골드 칩 옆 버튼 → 상태 PAUSED + 멈춤 + 메뉴")
	battle.pause()
	check(battle.state == battle.State.PAUSED, "일시정지: 두 번 눌러도 그대로")
	await get_tree().process_frame
	var menu := hud.layout_zones().filter(func(z: Dictionary) -> bool: return str(z["group"]) == "action")
	var menu_clash := false
	for i: int in menu.size():
		for j: int in range(i + 1, menu.size()):
			menu_clash = menu_clash or (menu[i]["rect"] as Rect2).grow(-0.5).intersects(menu[j]["rect"])
	check(menu.size() == 6 and not menu_clash, "일시정지 창: 누르는 것 6개(계속 · 다시 · 로비 · 소리 슬라이더 · 진동 · 스킬 타이머 스위치)가 겹치지 않음 (%d개)" % menu.size())
	var vib_before := bool(Profile.setting("vibration"))
	var switches := menu.filter(func(z: Dictionary) -> bool: return str(z["name"]) == "스위치")
	var toggle := ToggleSwitch.create(vib_before)
	toggle.toggled.connect(func(on: bool) -> void: Profile.set_setting("vibration", on))
	toggle.set_on(not vib_before)
	check(switches.size() == 2 and bool(Profile.setting("vibration")) == (not vib_before), "설정 스위치: 누르면 값이 뒤집혀 저장됨")
	toggle.set_on(vib_before)
	toggle.free()
	battle.resume()
	check(battle.state == battle.State.RUNNING and not get_tree().paused and not hud.is_modal_open(), "계속하기: RUNNING + 다시 움직임 + 메뉴 닫힘")
	await get_tree().process_frame
	var slot: SkillButton = hud.hero.skill_buttons[0]
	var timer_on := slot.visible
	Profile.set_setting("skill_timer", false)
	await get_tree().process_frame
	var timer_off := slot.visible
	Profile.set_setting("skill_timer", true)
	check(slot.auto and not slot.is_empty() and timer_on and not timer_off, "스킬 타이머: 기술 칸에 자동 스킬 남은 시간 (누르는 버튼 아님), 설정을 끄면 숨김")
	battle.elapsed = 59.5
	battle._process(1.0)
	check(battle.state == battle.State.CHOOSING_UPGRADE and hud.is_modal_open(), "보급: 전투 60초에 카드 창이 열림")
	var time_before := hud.notices.banner_t
	var remaining_before := hud.upgrade.auto_pick_t
	var warnings_before := hud.notices.warnings.size()
	hud._process(3.0)
	check(time_before > 0.0 and is_equal_approx(hud.notices.banner_t, time_before) and warnings_before > 0
			and hud.notices.warnings.size() == warnings_before and hud.upgrade.auto_pick_t < remaining_before,
			"보급: 선택 중에는 전장 안내와 관문 경고는 멈추고 자동 선택 시간만 흐름")
	hud.upgrade.pick(hud.upgrade.pending_cards[0])
	check(battle.state == battle.State.RUNNING and not get_tree().paused, "보급: 카드를 고르면 전투 재개")
	Events.gold_changed.emit(9999)
	hud.set_build_available(true)
	var all_on := hud.is_build_ready() and hud.build_bar.tray.visible
	for btn: Button in hud.build_bar.buttons.values():
		all_on = all_on and not btn.disabled
	check(all_on, "HUD: 지을 수 있는 땅이면 타워 설치 칸이 모두 켜짐")
	var fx_card: Button = hud.build_bar.buttons["arrow"]
	fx_card.button_down.emit()
	fx_card.button_up.emit()
	check(hud.click_fx != null and hud.build_bar.swap_button.has_meta("click_fx") and fx_card.has_meta("click_fx") and hud.click_fx.live_bursts() == 1
			and fx_card.scale == Vector2.ONE, "눌림 연출: 전투 HUD 의 단추에도 붙음 — 타워 설치 칸은 이펙트만 터지고 크기는 그대로 (고르면 커지는 연출과 안 겹침)")
	hud.set_build_available(false)
	var all_dim := not hud.is_build_ready() and hud.build_bar.tray.visible
	for btn: Button in hud.build_bar.buttons.values():
		all_dim = all_dim and btn.disabled
	check(all_dim, "HUD: 지을 수 없는 땅이어도 타워 설치 판은 그대로 보이고 칸만 꺼짐")
	hud.set_build_available(true)
	Events.gold_changed.emit(0)
	var all_off := true
	for id: String in hud.build_bar.buttons:
		all_off = all_off and (hud.build_bar.buttons[id] as Button).disabled and hud.is_short(id)
	check(all_off, "HUD: 골드가 모자라면 타워 설치 칸이 꺼짐 (값이 빨갛게)")
	battle._update_build_preview()
	check(not hud.has_affordable_tower() and not battle._ghost.visible and not hud.build_bar.hint.visible,
			"설치 판: 골드가 없을 때 시작 지점의 발밑 표시와 설치 불가 사유를 모두 숨김")
	var min_price := int(Battle.deck_basic().map(func(def: Dictionary) -> int: return int(def["cost"])).min())
	Events.gold_changed.emit(min_price)
	battle._update_build_preview()
	check(hud.has_affordable_tower() and battle._ghost.visible and not battle._ghost.valid and hud.build_bar.hint.visible,
			"설치 판: 일반 타워 최저가에 도달하면 막힌 땅에서도 발밑 표시와 사유가 나타남")
	hud.set_build_available(false)
	var heroes := Profile.hero_deck().size()
	var empty_slots := hud.build_bar.hero_row.get_children().filter(func(c: Node) -> bool: return (c as Button).disabled and String(c.name).begins_with("Empty"))
	check(hud.build_bar.hero_row.get_child_count() == 3 and empty_slots.size() == 3 - heroes and hud.build_bar.basic_row.get_child_count() == 5
			and hud.build_bar.buttons.size() == 5 + heroes, "설치 판: 일반 5칸 + 특별 3칸(만든 특별 타워 %d + 빈 칸)" % heroes)
	check(not hud.is_special_deck() and hud.build_bar.basic_row.visible and not hud.build_bar.hero_row.visible, "설치 판: 처음에는 일반 타워 묶음")
	(hud.build_bar.buttons["arrow"] as Button).pressed.emit()
	hud.build_bar.swap_button.pressed.emit()
	check(hud.is_special_deck() and hud.build_bar.hero_row.visible and not hud.build_bar.basic_row.visible and hud.selected_tower() == ""
			and hud.build_bar.swap_button.text == "일반\n타워", "설치 판: 교체 버튼 → 특별 타워 묶음으로 (고르던 타워는 풀림, 버튼은 돌아갈 쪽 이름)")
	battle._update_build_preview()
	check(not hud.has_affordable_tower() and not battle._ghost.visible and not hud.build_bar.hint.visible,
			"설치 판: 일반 타워 값만 있을 때 특별 묶음으로 바꾸면 표시와 사유를 숨김")
	hud.swap_deck()
	check(not hud.is_special_deck() and hud.build_bar.basic_row.visible and not hud.build_bar.hero_row.visible, "설치 판: 한 번 더 → 일반 타워 묶음으로")
	Events.gold_changed.emit(9999)
	hud.set_build_available(true)
	var asked_build: Array[String] = []
	hud.build_requested.connect(func(id: String) -> void: asked_build.append(id))
	var slot_bounds := fx_card.get_global_rect()
	(hud.build_bar.buttons["arrow"] as Button).pressed.emit()
	check(hud.selected_tower() == "arrow" and asked_build.is_empty() and battle._ghost.range_shown > 0.0
			and hud.build_bar.hint.text.contains("화살") and (hud.build_bar.labels["arrow"] as Label).text == "설치!",
			"설치 판: 칸을 한 번 누르면 고르기만 — 사거리 원 + 한 줄 설명, 아직 짓지 않음")
	var coin_label: Label = hud.build_bar.buttons["arrow"].price
	check(slot_bounds == fx_card.get_global_rect(), "설치 판: 선택해도 터치 위치와 크기가 그대로 유지됨")
	check(coin_label.is_visible_in_tree() and coin_label.text == str(int(GameDB.towers["arrow"]["cost"])),
			"설치 판: 선택해도 설치 비용이 정수 골드로 표시됨")
	hud.set_build_available(false)
	check(fx_card.disabled and hud.selected_tower() == "arrow" and hud.build_bar.labels["arrow"].text == "화살",
			"설치 판: 불가 지역에 들어가면 선택을 기억하고 설치 문구만 숨김")
	hud.set_build_available(true)
	check(not fx_card.disabled and hud.build_bar.labels["arrow"].text == "설치!" and coin_label.is_visible_in_tree(),
			"설치 판: 지을 수 있는 땅으로 돌아오면 설치 문구와 가격이 함께 보임")
	(hud.build_bar.buttons["cannon"] as Button).pressed.emit()
	check(hud.selected_tower() == "cannon" and asked_build.is_empty(), "설치 판: 다른 칸을 누르면 그 타워로 바꿔 고름")
	(hud.build_bar.buttons["cannon"] as Button).pressed.emit()
	check(asked_build == ["cannon"] and hud.selected_tower() == "" and is_zero_approx(battle._ghost.range_shown), "설치 판: 고른 칸을 한 번 더 누르면 설치 요청 + 고르기 해제")
	hud.set_build_reason("길 위에는 지을 수 없어요")
	hud.set_build_available(false)
	check(hud.build_bar.hint.text == "길 위에는 지을 수 없어요" and hud.build_bar.hint.visible, "설치 판: 못 짓는 땅이면 판 위에 이유 한 줄")
	hud.set_build_reason("")
	check(not hud.build_bar.hint.visible, "설치 판: 알릴 것이 없으면 안내 알약 판을 숨김")
	Events.time_changed.emit(280.0, 300.0)
	check(hud.next_wave_text().begins_with("다음 적 0:10"), "HUD: 다음 적 예고 — 20초 시점에 30초 웨이브까지 0:10 (%s)" % hud.next_wave_text())
	Events.gold_changed.emit(0)
	check(not hud.is_boss_bar_shown(), "HUD: 보스가 없으면 가운데 위 보스 막대 숨김")
	Events.boss_spawned.emit("golem_boss")
	Events.boss_hp_changed.emit(500.0, 1000.0)
	check(hud.is_boss_bar_shown() and is_equal_approx(hud.header.boss_bar.value, 500.0), "HUD: 보스가 나오면 이름 + 체력 막대")
	Events.boss_hp_changed.emit(0.0, 1000.0)
	hud._process(HudHeader.BOSS_HIDE_DELAY + 0.1)
	check(not hud.is_boss_bar_shown(), "HUD: 보스가 쓰러지면 잠깐 뒤 보스 막대 숨김")
	var view := hud.notices.warn_layer.get_rect()
	hud.hero.place_skill_buttons()
	await get_tree().process_frame
	var fan: Array[Rect2] = []
	for i: int in hud.hero.skill_buttons.size():
		fan.append(hud.skill_rect(i))
	var s0 := fan[0]
	var s1 := fan[1]
	var fan_ok := hud.hero.skill_buttons.size() == int(GameDB.bal("ui.skill_slots", 4)) and s0.size.x > s1.size.x
	for i: int in fan.size():
		fan_ok = fan_ok and view.encloses(fan[i]) and fan[i].get_center().x > view.get_center().x and fan[i].get_center().y > view.get_center().y
		for j: int in range(i + 1, fan.size()):
			fan_ok = fan_ok and not fan[i].intersects(fan[j])
	check(fan_ok and fan[1].get_center().x < s0.get_center().x and fan[fan.size() - 1].get_center().y < s0.get_center().y,
			"HUD: 기술 칸 4개가 오른쪽 아래 부채꼴 — 큰 칸이 모서리, 나머지는 그 왼쪽에서 위로 호를 그리며 화면 안 · 서로 안 겹침 (화면 %s, 칸 %s)" % [view, fan])
	var tray := hud.build_bar.tray.get_global_rect()
	var above_tray := true
	for r: Rect2 in fan:
		above_tray = above_tray and not r.intersects(tray) and not r.intersects(hud.build_bar.hint.get_global_rect())
	check(tray.end.y <= view.end.y and tray.size.x > view.size.x * 0.9 and above_tray,
			"HUD: 타워 설치 판은 화면 아래에 늘 있고 기술 칸은 모두 그 위")
	var asked: Array[int] = []
	hud.skill_requested.connect(func(slot: int) -> void: asked.append(slot))
	hud.hero.skill_buttons[1].pressed_slot.emit(1)
	check(asked == [1], "HUD: 기술 버튼을 누르면 그 칸 번호로 알림")
	hud.set_skill(0, "돌진")
	hud.set_skill_cooldown(0, 3.0, 8.0)
	check(not hud.hero.skill_buttons[0].is_empty() and not hud.hero.skill_buttons[0].is_ready() and hud.hero.skill_buttons[1].is_empty(), "HUD: 기술을 끼우면 채워지고 쿨타임 중에는 준비 안 됨")
	hud.set_skill(0, "")
	check(not hud.hero.skill_buttons[0].visible and hud.hero.skill_buttons[0].mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"HUD: 쿨타임 도중 기술을 빼도 즉시 숨기고 전장 터치를 가로막지 않음")
	hud.set_skill_cooldown(0, 0.0, 0.0)
	var fired: Array[int] = []
	hud.skill_fired.connect(func(slot: int) -> void: fired.append(slot))
	check(hud.start_skill(0, "돌진", 0.5, 2.0) and hud.hero.skill_buttons[0].is_casting() and fired.is_empty(), "기술 시전: 누르면 버튼 둘레 고리가 차기 시작 (아직 발동 전)")
	check(not hud.start_skill(0, "돌진", 0.5, 2.0), "기술 시전: 시전 중에는 다시 못 씀")
	hud.hero.update_skill_runs(0.3)
	check(hud.hero.skill_buttons[0].is_casting() and is_equal_approx(hud.hero.cast_bar.value, 0.3) and hud.hero.cast_name.text == "돌진" and fired.is_empty(),
			"기술 시전: 시전 막대가 흐른 시간만큼 참 + 기술 이름")
	hud.hero.update_skill_runs(0.3)
	check(fired.has(0) and not hud.hero.skill_buttons[0].is_casting() and hud.is_skill_busy(0) and not hud.is_casting(), "기술 시전: 다 차면 발동 → 고리 · 막대가 사라지고 쿨타임")
	hud.hero.update_skill_runs(2.5)
	hud.hero.update_skill_runs(0.1)
	check(not hud.is_skill_busy(0), "기술 시전: 쿨타임이 끝나면 다시 쓸 수 있음")
	check(hud.header.minimap.get_global_rect().position.y < hud.header.circle_bar.get_global_rect().position.y
			and hud.header.minimap.get_global_rect().position.x < 40.0 and not hud.header.minimap.get_global_rect().intersects(hud.header.circle_pct.get_global_rect()),
			"HUD: 미니맵은 왼쪽 위 모서리 (마법진 막대와 겹치지 않음)")
	var small := hud.header.minimap.size.x
	hud.toggle_minimap()
	var big := hud.header.minimap.get_global_rect()
	check(hud.is_minimap_big() and hud.header.minimap.size.x > small * 2.0, "HUD: 미니맵을 누르면 크게")
	check(not big.intersects(hud.header.circle_pct.get_global_rect()) and not big.intersects(hud.header.circle_bar.get_global_rect())
			and not big.intersects(hud.header.wave_label.get_global_rect()) and not big.intersects(hud.header.time_label.get_global_rect()),
			"HUD: 펼친 미니맵은 머리줄 아래로 내려와 시간 · 마법진 체력 · 다음 적 예고를 가리지 않음")
	hud.toggle_minimap()
	Events.gold_changed.emit(37)
	check(hud.header.gold_label.text == "37", "HUD: 골드 칩은 숫자만 (동전 아이콘 옆)")
	var info: Array[Dictionary] = battle.details()
	var crit_card: Dictionary = {}
	for c: Dictionary in GameDB.upgrades:
		if str(c.get("stat", "")) == "crit_chance":
			crit_card = c
	var crit_before := float(battle._tower_stats("arrow")["crit_chance"])
	battle._upgrades.apply(crit_card)
	var crit_after := float(battle._tower_stats("arrow")["crit_chance"])
	var arrow_before: Array = ((info[1]["table"] as Dictionary)["rows"] as Array)[0]["values"]
	var arrow_after: Array = ((battle.details()[1]["table"] as Dictionary)["rows"] as Array)[0]["values"]
	check(info.size() == 4 and (info[0]["chips"] as Array).size() == 3 and ((info[1]["table"] as Dictionary)["rows"] as Array).size() >= 5
			and (((info[2]["table"] as Dictionary)["rows"] as Array)[0]["values"] as Array).size() == Battle.HERO_COLUMNS.size()
			and arrow_before.size() == Battle.TOWER_COLUMNS.size()
			and str(arrow_before[3]["text"]) == "%d%%" % roundi(crit_before * 100.0) and bool(arrow_before[3]["up"]) == (crit_before > 0.0)
			and crit_after > crit_before and str(arrow_after[3]["text"]) == "%d%%" % roundi(crit_after * 100.0) and bool(arrow_after[3]["up"])
			and bool(arrow_after[0]["up"]) == bool(arrow_before[0]["up"])
			and (battle.details()[3]["lines"] as Array).size() >= maxi(1, (info[3]["lines"] as Array).size()),
			"전투 정보: 기록 3칸 · 타워 표 · 용사 표 · 고른 카드, 치명 카드를 고르면 치명 칸만 오르고 초록 표시 (%s)" % str(arrow_after[3]["text"]))
	var heal_row := Battle.tower_row({ "attack": "heal", "heal": 12.0, "interval": 2.0, "range": 4.0, "damage": 0.0 }, { "heal": 10.0, "interval": 2.0, "range": 4.0, "damage": 0.0 })
	var both_row := Battle.tower_row({ "attack": "splash", "damage": 20.0, "interval": 1.0, "range": 4.0, "splash": 1.6, "extra_targets": 2 }, { "damage": 20.0, "interval": 1.0, "range": 4.0, "splash": 1.6 })
	check(str(both_row[4]["text"]).length() <= 10 and bool(both_row[4]["up"]), "전투 정보: 폭발 + 연쇄가 함께 있어도 특수 칸 글자가 짧게 (%s)" % str(both_row[4]["text"]))
	check(str(heal_row[0]["text"]) == "+12" and bool(heal_row[0]["up"]) and not bool(heal_row[1]["up"]) and str(heal_row[3]["text"]) == Hud.DETAILS_NONE and str(heal_row[4]["text"]) == Hud.DETAILS_NONE,
			"전투 정보: 회복 타워는 위력 칸에 회복량, 치명 · 특수 칸은 비움")
	var fx: BattleFx = battle._fx
	var texts_before := fx.shown_texts()
	var hits_before := int(Sfx.played.get("hit", 0)) + int(Sfx.played.get("crit", 0))
	var heard: Array = []
	var listen := func(_at: Vector3, amount: float, crit: bool) -> void: heard.append([amount, crit])
	Events.monster_hit.connect(listen)
	battle._spawner._spawn_one("slime", 0.0, GameDB.map_layout.common_gate_ids()[0])
	var victim: Monster = get_tree().get_nodes_in_group("monsters").back()
	victim.take_damage(3.0, null, true)
	Events.monster_hit.disconnect(listen)
	check(heard.size() == 1 and is_equal_approx(float(heard[0][0]), 3.0) and bool(heard[0][1]) and fx.shown_texts() == texts_before + 1,
			"전투 연출: 몬스터가 맞으면 monster_hit 신호(피해량 · 치명타) + 피해 숫자 하나")
	check(int(Sfx.played.get("hit", 0)) + int(Sfx.played.get("crit", 0)) >= hits_before and Sfx._sounds.size() >= 10 and Sfx._streams.size() == Sfx._sounds.size(),
			"효과음: 목록의 소리 파일이 모두 로드됨 (%d / %d)" % [Sfx._streams.size(), Sfx._sounds.size()])
	var hit_takes: Array = Sfx._streams.get("hit", [])
	var rotated := true
	var previous: AudioStream = null
	for i: int in 12:
		var picked := Sfx._pick("hit")
		rotated = rotated and hit_takes.has(picked) and picked != previous
		previous = picked
	check(hit_takes.size() >= 2 and rotated, "효과음: 자주 나는 소리(hit)는 후보 %d개를 번갈아, 같은 후보를 연달아 틀지 않음" % hit_takes.size())
	for sound: String in ["atk_sword", "kill_slime", "kill"]:
		Sfx._last_ms.erase(sound)
	var sword_before := int(Sfx.played.get("atk_sword", 0))
	var slime_before := int(Sfx.played.get("kill_slime", 0))
	var plain_before := int(Sfx.played.get("kill", 0))
	Events.hero_attacked.emit("sword", Vector3.ZERO)
	Events.hero_attacked.emit("no_such_weapon", Vector3.ZERO)
	Events.monster_killed.emit("slime", Vector3.ZERO, 0)
	Events.monster_killed.emit("no_such_monster", Vector3.ZERO, 0)
	check(int(Sfx.played.get("atk_sword", 0)) == sword_before + 1 and int(Sfx.played.get("kill_slime", 0)) == slime_before + 1
			and int(Sfx.played.get("kill", 0)) == plain_before + 1,
			"효과음: 검으로 치면 atk_sword, 슬라임이 쓰러지면 kill_slime, 전용 소리가 없는 몬스터는 공통 kill, 모르는 무기는 조용히")
	Sfx._last_ms.erase("skill_fireball")
	var skill_before := int(Sfx.played.get("skill_fireball", 0))
	Events.hero_skill_fired.emit("fireball", Vector3.ZERO, 2.0)
	Events.hero_skill_fired.emit("sharp_edge", Vector3.ZERO, 0.0)
	check(int(Sfx.played.get("skill_fireball", 0)) == skill_before + 1 and not Sfx.played.has("skill_sharp_edge"),
			"효과음: 화염구가 터지면 skill_fireball, 소리가 없는 스킬(패시브)은 조용히")
	for sound: String in ["cast_magic", "skill_fireball", "skill_whirl"]:
		Sfx._last_ms.erase(sound)
	var cast_before := int(Sfx.played.get("cast_magic", 0))
	Events.hero_skill_fired.emit("whirl", Vector3.ZERO, 2.0)
	var cast_after_whirl := int(Sfx.played.get("cast_magic", 0))
	Events.hero_skill_fired.emit("fireball", Vector3.ZERO, 2.0)
	check(cast_after_whirl == cast_before and int(Sfx.played.get("cast_magic", 0)) == cast_before + 1,
			"효과음: 마법 스킬(화염구)에는 공통 시전음 cast_magic 을 깔고, 검 스킬(회오리 베기)에는 안 깖")
	var voiced := 0
	var voiceless: Array[String] = []
	for class_id: String in GameDB.classes:
		var lines := ["skill", "hurt", "down"].filter(func(line: String) -> bool: return Sfx._streams.has("vo_%s_%s" % [line, class_id]))
		voiced += 1 if lines.size() == 3 else 0
		if lines.size() in [1, 2]:
			voiceless.append(class_id)
	check(voiced == GameDB.classes.size() and voiceless.is_empty(), "용사 목소리: 모든 용사(%d / %d명)에게 기합 · 피격 · 쓰러짐 목소리가 있음 (빠진 줄이 있는 용사 %s)" % [voiced, GameDB.classes.size(), str(voiceless)])
	var me: String = battle._players[0].class_id
	check(Sfx._hero == me, "용사 목소리: 전투에 나온 용사(%s)의 목소리를 씀 (%s)" % [me, Sfx._hero])
	for voice: AudioStreamPlayer in Sfx._voices:
		voice.stop()
	for line: String in ["skill", "hurt", "down"]:
		Sfx._last_ms.erase("vo_%s_%s" % [line, me])
	Sfx._last_ms.erase("skill_fireball")
	var said := func(line: String) -> int: return int(Sfx.played.get("vo_%s_%s" % [line, me], 0))
	var said_before: Array = [said.call("skill"), said.call("hurt"), said.call("down")]
	Events.hero_skill_fired.emit("fireball", Vector3.ZERO, 2.0)
	Sfx._last_ms.erase("skill_fireball")
	Events.hero_skill_fired.emit("fireball", Vector3.ZERO, 2.0)
	Events.hero_skill_fired.emit("sharp_edge", Vector3.ZERO, 0.0)
	var real_hp: float = battle._players[0].hp
	var real_max := float(battle._players[0].stats["max_hp"])
	Events.player_hp_changed.emit(real_hp - 1.0, real_max)
	Events.player_hp_changed.emit(real_hp - 2.0, real_max)
	Events.player_hp_changed.emit(0.0, real_max)
	Events.player_downed.emit(battle._players[0])
	Events.player_hp_changed.emit(real_hp, real_max)
	check(said.call("skill") == said_before[0] + 1 and said.call("hurt") == said_before[1] + 1 and said.call("down") == said_before[2] + 1,
			"용사 목소리: 스킬에 기합 한 번(6초 안 반복 없음, 패시브는 조용히) · 맞으면 비명 한 번(간격) · 쓰러지는 순간은 비명 대신 쓰러짐 (%s → %s)"
			% [str(said_before), str([said.call("skill"), said.call("hurt"), said.call("down")])])
	Events.hero_spawned.emit(me)
	Events.player_hp_changed.emit(real_hp - 1.0, real_max)
	check(said.call("hurt") == said_before[1] + 1, "용사 목소리: 새 전투의 첫 체력 알림에는 비명이 나지 않음 (지난 전투 체력과 비교 안 함)")
	var music: MusicPlayer = Sfx.music
	var music_scenes: Dictionary = music._spec.get("scenes", {})
	var music_events: Dictionary = music._spec.get("events", {})
	music.leave()
	music.on_scene(Routes.BATTLE)
	var before_delay := music.current
	music._process(1.0)
	var battle_song := music._decks[music._active].stream as AudioStreamOggVorbis
	check(before_delay == "" and music.current != "" and music.current == str(music_scenes.get(Routes.BATTLE, "")) and battle_song != null and battle_song.loop and battle_song.loop_offset > 1.0,
			"배경음악: 전투 화면이 보이고 잠깐 뒤에 music.json 이 정한 전투 곡을 도입부부터, 반복은 도입부 뒤부터 (loop_offset %.2f초)" % (battle_song.loop_offset if battle_song != null else -1.0))
	music._on_event("boss_spawned")
	var boss_song := music.current
	music.play("no_such_track")
	var silent_unknown := music.current == ""
	music.on_scene(Routes.LOBBY)
	music._process(1.0)
	var lobby_song := music.current
	music.leave()
	check(boss_song != "" and boss_song == str(music_events.get("boss_spawned", "")) and silent_unknown and lobby_song != "" and lobby_song == str(music_scenes.get(Routes.LOBBY, "")) and music.current == "",
			"배경음악: 보스가 나오면 보스 곡, 로비는 로비 곡, 출전 버튼(장면을 떠남)에 멈춤, 목록에 없는 곡은 조용히 멈춤")
	var scene_list: Variant = music_scenes.get(Routes.LOBBY)
	music_scenes[Routes.LOBBY] = ["battle_f", "boss"]
	music.on_scene(Routes.LOBBY)
	music._process(1.0)
	var listed_first := music.current
	music._process(float(music._spec.get("rotate_sec", 0.0)) + 0.1)
	var listed_next := music.current
	music.leave()
	music_scenes[Routes.LOBBY] = scene_list
	check(["battle_f", "boss"].has(listed_first) and ["battle_f", "boss"].has(listed_next) and listed_next != listed_first,
			"배경음악: 장면 곡이 배열이면 들어올 때 하나, 머무는 동안 rotate_sec 마다 다음 곡으로")
	var params_before: Dictionary = Router.current_params
	var chapter_songs: Array = (music._spec.get("chapters", {}) as Dictionary).get("pass", [])
	Router.current_params = { "stage_id": "pass_3", "mode": "story" }
	music.on_scene(Routes.BATTLE)
	music._process(1.0)
	var winter_first := music.current
	music._process(float(music._spec.get("rotate_sec", 0.0)) + 0.1)
	var winter_held := music.current
	music._on_event("boss_spawned")
	var pass_boss := music.current
	music.leave()
	music.on_scene(Routes.BATTLE)
	music._process(1.0)
	var winter_second := music.current
	Router.current_params = { "stage_id": "pass_10", "mode": "story" }
	music._on_event("boss_spawned")
	var frost_boss := music.current
	music.leave()
	Router.current_params = params_before
	music.on_scene(Routes.BATTLE)
	music._process(1.0)
	music.hold(true)
	music.play("")
	music.hold(false)
	var stays_quiet := music.current == "" and music._pending == ""
	music.leave()
	check(stays_quiet, "배경음악: 보스 등장 장면으로 곡을 미루던 중 전투가 끝나면(멈춤 요청) 풀린 뒤에도 다시 틀지 않음")
	check(chapter_songs.size() == 2 and chapter_songs.has(winter_first) and winter_held == winter_first and chapter_songs.has(winter_second) and winter_second != winter_first
			and pass_boss == str(music_events.get("boss_spawned", "")) and frost_boss != "" and frost_boss == str((music._spec.get("boss_stages", {}) as Dictionary).get("pass_10", "")),
			"배경음악: 겨울 챕터 전투는 겨울 곡 둘을 판마다 번갈아 (판 도중엔 안 바꿈), 10스테이지 보스는 제 보스 곡 (%s → %s, 보스 %s)" % [winter_first, winter_second, frost_boss])
	Events.player_hp_changed.emit(real_hp, real_max)
	Sfx._last_ms.erase("click")
	check(Sfx.play("click") and not Sfx.play("click") and not Sfx.play("no_such_sound"), "효과음: 같은 소리는 최소 간격 안에 다시 안 틂, 목록에 없는 이름은 조용히 거절")
	victim.take_damage(victim.hp + 1.0)
	hud.header.details_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var column_x: Array[float] = []
	var columns_line_up := true
	var cells_fit := true
	for strip: Node in hud.details.scroll_box.get_children():
		if not (strip is PanelContainer) or not (strip.get_child(0) is HBoxContainer) or strip.get_child(0).get_child_count() != Battle.TOWER_COLUMNS.size() + 2:
			continue
		var crit_cell: Label = strip.get_child(0).get_child(5)
		column_x.append(crit_cell.global_position.x)
		columns_line_up = columns_line_up and is_equal_approx(crit_cell.global_position.x, column_x[0])
		for cell: Node in strip.get_child(0).get_children():
			if cell is Label:
				var label: Label = cell
				cells_fit = cells_fit and HudKit.text_width(label) <= label.size.x
	check(column_x.size() >= 6 and columns_line_up and cells_fit, "전투 정보 표: 머리줄과 타워 줄의 열이 맞고 글자가 칸에서 잘리지 않음 (%d줄, 열 맞음 %s, 안 잘림 %s)" % [column_x.size(), columns_line_up, cells_fit])
	check(battle.state == battle.State.PAUSED and hud.is_modal_open() and hud.modal.title_label.text == "전투 정보", "전투 정보 버튼: 멈추고 정보 창을 연다")
	battle.resume()
	check(battle.state == battle.State.RUNNING and not hud.is_modal_open(), "전투 정보 창: 닫으면 이어서 진행")
	await get_tree().process_frame
	var zones := hud.layout_zones()
	var screen := get_viewport().get_visible_rect()
	var solid := zones.filter(func(z: Dictionary) -> bool: return str(z["group"]) != "area")
	var clashes: Array[String] = []
	var outside: Array[String] = []
	for i: int in solid.size():
		var a: Rect2 = solid[i]["rect"]
		if not screen.grow(0.5).encloses(a) or a.size.x <= 0.0 or a.size.y <= 0.0:
			outside.append(str(solid[i]["id"]))
		for j: int in range(i + 1, solid.size()):
			if a.grow(-0.5).intersects(solid[j]["rect"]):
				clashes.append("%s×%s" % [solid[i]["id"], solid[j]["id"]])
	check(solid.size() >= 14 and clashes.is_empty() and outside.is_empty(),
			"HUD 배치: 구역 %d개가 화면 안에 있고 서로 겹치지 않음 (겹침 %s, 화면 밖 %s)" % [solid.size(), str(clashes), str(outside)])
	check(Hud.format_gold(0) == "0" and Hud.format_gold(1234) == "1,234" and Hud.format_gold(99999) == "99,999" and Hud.format_gold(999998) == "99.9만"
			and Hud.format_gold(12345678) == "1234만" and Hud.format_gold(2000000000) == "20.0억",
			"골드 표기: 10만 미만은 쉼표, 그 위는 만 · 억으로 줄임 (999,998 → %s)" % Hud.format_gold(999998))
	var chip_before: float = hud.header.gold_chip.get_global_rect().size.x
	var gold_fits := true
	for amount: int in [99999, 999998, 12345678, 2000000000]:
		Events.gold_changed.emit(amount)
		await get_tree().process_frame
		var chip: Rect2 = hud.header.gold_chip.get_global_rect()
		gold_fits = gold_fits and is_equal_approx(chip.size.x, chip_before) and not chip.intersects(hud.header.time_plate.get_global_rect()) and chip.end.x <= screen.end.x
	Events.gold_changed.emit(0)
	check(gold_fits and hud.header.gold_chip.get_global_rect().position.x > hud.header.time_plate.get_global_rect().end.x, "골드 칩: 오른쪽 위에 있고, 20억이 들어와도 폭이 그대로 (시간 판을 밀지 않음)")
	Events.circle_hp_changed.emit(640.0, 1000.0)
	var calm: Color = hud.header.circle_bar.color
	Events.circle_hp_changed.emit(400.0, 1000.0)
	var warn: Color = hud.header.circle_bar.color
	Events.circle_hp_changed.emit(200.0, 1000.0)
	check(calm == HudHeader.CIRCLE_COLOR and warn == HudHeader.CIRCLE_WARN_COLOR and hud.header.circle_bar.color == HudHeader.CIRCLE_DANGER_COLOR
			and hud.header.circle_text.text == "200 / 1000" and hud.header.circle_pct.text == "20%", "마법진 체력: 막대 안에 남은 양 / 전체, 절반 이하 노랑 · 4분의 1 이하 빨강")
	Events.boss_spawned.emit("golem")
	await get_tree().process_frame
	await get_tree().process_frame
	var axis: float = get_viewport().get_visible_rect().get_center().x
	var plate_rect: Rect2 = hud.header.time_plate.get_global_rect()
	var strip_rect: Rect2 = hud.header.circle_row.get_global_rect()
	var boss_rect: Rect2 = hud.header.boss_row.get_global_rect()
	var chip_rect: Rect2 = hud.header.gold_chip.get_global_rect()
	check(absf(plate_rect.get_center().x - axis) < 1.0 and absf(strip_rect.get_center().x - axis) < 1.0
			and absf(hud.header.wave_label.get_global_rect().get_center().x - axis) < 1.0 and absf(boss_rect.get_center().x - axis) < 1.0,
			"머리줄: 시간 판 · 마법진 막대 · 다음 적 · 보스 막대가 모두 화면 가운데 축에 맞음")
	check(is_equal_approx(strip_rect.position.x, boss_rect.position.x) and is_equal_approx(strip_rect.size.x, boss_rect.size.x)
			and is_equal_approx(chip_rect.position.x, hud.header.details_button.get_global_rect().position.x)
			and is_equal_approx(chip_rect.end.x, hud.header.pause_button.get_global_rect().end.x)
			and is_equal_approx(chip_rect.position.y, strip_rect.position.y) and is_equal_approx(chip_rect.size.y, strip_rect.size.y)
			and strip_rect.position.x > hud.header.minimap.get_global_rect().end.x and strip_rect.end.x < chip_rect.position.x,
			"머리줄: 마법진 · 보스 막대는 좌우 끝이 같고, 골드 칩은 버튼 두 개와 좌우 끝 · 마법진 줄과 높이가 같음")
	check(hud.header.boss_bar.get_global_rect().encloses(hud.header.boss_name.get_global_rect()) and strip_rect.encloses(hud.header.circle_pct.get_global_rect()),
			"머리줄: 보스 이름은 막대 안, 마법진 %는 틀 안 (떠 있는 글자 없음)")
	hud.header.boss_row.visible = false
	var face := hud.rampart_face()
	var slots := zones.filter(func(z: Dictionary) -> bool: return str(z["id"]).begins_with("slot_"))
	var on_face := slots.all(func(z: Dictionary) -> bool: return face.grow(0.5).encloses(z["rect"]))
	var swap_rect := hud.build_bar.swap_button.get_global_rect()
	check(slots.size() == 5 and on_face and swap_rect.end.x <= face.position.x and swap_rect.position.x >= 0.0
			and hud.build_bar.rampart.get_global_rect().grow(0.5).encloses(hud.build_bar.tray.get_global_rect()),
			"버튼 줄: 타워 5칸과 왼쪽 묶음 교체가 겹치지 않고 버튼 줄 전체가 받침 안에 들어감")
	var top_before: float = hud.header.time_plate.get_global_rect().position.y
	var tray_before: float = hud.build_bar.tray.get_global_rect().end.y
	hud.apply_safe_margins({ "top": 90.0, "bottom": 40.0, "left": 0.0, "right": 0.0 })
	await get_tree().process_frame
	check(is_equal_approx(hud.header.time_plate.get_global_rect().position.y, top_before + 90.0) and is_equal_approx(hud.build_bar.tray.get_global_rect().end.y, tray_before - 40.0)
			and is_zero_approx(hud.modal.overlay.get_global_rect().position.y) and hud.modal.overlay.get_global_rect().end.y >= screen.size.y - 0.5, "HUD 배치: 노치 · 홈 바 여백만큼 머리줄은 내려오고 설치 판은 올라감 (모달 덮개는 화면 전체)")
	hud.apply_safe_margins({})
	await get_tree().process_frame
	hud.cycle_wireframe()
	check(hud._wireframe.visible and hud._wireframe.mode == HudWireframe.Mode.OVERLAY, "와이어프레임: 한 번 돌리면 게임 위에 겹쳐 보기")
	hud.set_wireframe(HudWireframe.Mode.OFF)
	var area := hud.warning_area()
	check(area.position.y >= hud.header.bottom and area.end.y < hud.notices.warn_layer.get_rect().end.y - HudBuildBar.BUILD_BAR_HEIGHT,
			"HUD: 관문 경고는 위 HUD·아래 버튼 자리를 피함")
	_check_gate_markers(battle)
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


func _check_gate_markers(battle: Battle) -> void:
	var hud := battle._hud
	hud.notices.update_warnings(INF)
	hud.apply_safe_margins({ "top": 90.0, "bottom": 40.0 })
	battle._spawner._warn({ "start": 4.0, "gate": MapLayout.GATE_ALL }, 0.0)
	var room := hud._safe_frame.get_global_rect()
	var band := hud.notices.band.get_global_rect()
	var clear := not band.intersects(hud.header.boss_row.get_global_rect())
	var occupied: Array[Rect2] = [band, hud.build_bar.hint.get_global_rect()]
	for warning: Dictionary in hud.notices.warnings:
		var arrow: Control = warning["arrow"]
		var tag: Label = warning["tag"]
		var disc := Rect2(arrow.global_position, Vector2.ZERO).grow(HudNotices.GATE_MARK.RADIUS)
		clear = clear and arrow.visible and tag.visible
		for rect: Rect2 in [disc, tag.get_global_rect()]:
			clear = clear and room.encloses(rect)
			for other: Rect2 in occupied:
				clear = clear and not rect.intersects(other)
			occupied.append(rect)
	check(clear and hud.notices.warnings.size() == battle._layout.common_gate_ids().size(), "관문: 안전 영역 안에 메달과 이름표가 배너 및 설치 안내와 겹치지 않게 배치")
	hud.toggle_minimap()
	hud.notices.update_warnings(0.0)
	check(not hud.header.minimap.get_global_rect().intersects(hud.notices.band.get_global_rect())
			and hud.header.minimap._marked.size() == hud.notices.warnings.size()
			and hud.notices.warnings.all(func(w: Dictionary) -> bool: return not w["arrow"].visible and not w["tag"].visible),
			"관문: 큰 지도에서는 표시를 지도 안으로 옮기고 배너는 지도를 피함")
	hud.toggle_minimap()
	hud.notices.update_warnings(INF)
	check(hud.notices.warnings.is_empty() and hud.header.minimap._marked.is_empty(), "관문: 경고가 끝나면 화면과 미니맵 표시를 함께 해제")
	hud.apply_safe_margins({})


func test_skill_button_input() -> void:
	var btn := SkillButton.create(1, HudHeroDock.SKILL_SIZE)
	add_child(btn)
	var requests: Array[int] = []
	btn.pressed_slot.connect(func(slot: int) -> void: requests.append(slot))
	var mid := btn.size * 0.5
	check(not btn.visible and btn.mouse_filter == Control.MOUSE_FILTER_IGNORE, "기술 버튼: 빈 칸은 전장의 이동 영역")
	btn.set_skill("돌진")
	check(btn.visible and btn.mouse_filter == Control.MOUSE_FILTER_STOP and btn._has_point(mid) and not btn._has_point(Vector2.ONE),
			"기술 버튼: 장착하면 보이고 원형 안에서만 터치를 받음")
	_touch_skill(btn, mid, true)
	_touch_skill(btn, Vector2.ONE, false)
	_touch_skill(btn, mid, true)
	_touch_skill(btn, mid, false, 0, true)
	_touch_skill(btn, mid, true)
	btn.set_skill("방패")
	_touch_skill(btn, mid, false)
	check(requests.is_empty(), "기술 버튼: 원 밖에서 뗌 · 터치 취소 · 누른 채 기술 교체는 발동하지 않음")
	_touch_skill(btn, mid, true)
	_touch_skill(btn, mid, false, 1)
	check(requests.is_empty(), "기술 버튼: 다른 손가락을 떼도 발동하지 않음")
	_touch_skill(btn, mid, false)
	check(requests == [1], "기술 버튼: 처음 누른 손가락을 떼면 해당 칸을 한 번만 요청")
	btn.set_cooldown(1.0, 2.0)
	_touch_skill(btn, mid, true)
	_touch_skill(btn, mid, false)
	check(requests == [1], "기술 버튼: 쿨타임 중에는 다시 요청하지 않음")
	btn.set_skill("")
	btn.set_cooldown(0.0, 0.0)
	btn.set_skill("돌진")
	check(btn.visible and btn.is_ready() and btn.mouse_filter == Control.MOUSE_FILTER_STOP,
			"기술 버튼: 다시 장착하면 같은 칸의 표시와 조작이 복구됨")
	btn.free()


func _touch_skill(button: SkillButton, at: Vector2, pressed: bool, finger := 0, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = pressed
	event.canceled = canceled
	button._gui_input(event)


func test_state_transitions() -> void:
	var battle: Node = load("res://game/battle/battle.gd").new()
	var S: Dictionary = battle.State
	for from_state: int in S.values():
		for to_state: int in S.values():
			battle.state = from_state
			var allowed: bool = to_state in battle.TRANSITIONS[from_state]
			var changed: bool = battle._change_state(to_state)
			if changed != allowed:
				check(false, "상태 전이 %s→%s 기대 %s" % [from_state, to_state, allowed])
				battle.free()
				return
	check(true, "상태 전이표 전체 조합 일치 (%d×%d)" % [S.size(), S.size()])
	battle.free()


func test_balance_sanity() -> void:
	var window: float = GameDB.bal("balance_check.window_sec", 60.0)
	var ratio: float = GameDB.bal("balance_check.min_dps_ratio", 1.3)
	var incoming := 0.0
	for e: Dictionary in GameDB.waves:
		var overlap := minf(window, float(e["end"])) - float(e["start"])
		if overlap <= 0.0:
			continue
		var spawns := 1.0 if e.get("once", false) else overlap / float(e["interval"])
		incoming += spawns * float(e["count"]) * float(GameDB.get_monster(e["monster"])["max_hp"])
	var hp_per_sec := incoming / window
	for id: String in GameDB.classes:
		var atk: Dictionary = GameDB.classes[id]["attack"]
		var dps := float(atk["damage"]) / float(atk["interval"])
		check(dps >= hp_per_sec * ratio, "밸런스: %s 기본 DPS %.1f ≥ 초반 %d초 유입 체력 %.1f/s × %.1f"
				% [id, dps, int(window), hp_per_sec, ratio])


func test_tower_rules() -> void:
	var m: MapLayout = GameDB.map_layout
	m.configure_placement(GameDB.bal("placement", {}))
	var b := TowerBuilder.new(m.placement_block, float(GameDB.bal("placement.min_gap", 2.2)))
	var arrow: Dictionary = GameDB.towers["arrow"]
	var cost := int(arrow["cost"])
	var road := Vector2.INF
	for path: PackedVector2Array in m.road_polylines():
		for q: Vector2 in path:
			if road == Vector2.INF and q.length() > 6.0 and q.length() < 12.0:
				road = q
	check(b.can_place(road) == TowerBuilder.Result.BLOCKED and b.message(TowerBuilder.Result.BLOCKED, road).contains("길"), "자유 배치: 길 위는 거부 + '길' 안내")
	var water := Vector2.INF
	for q: Vector2 in m.river_path():
		if water == Vector2.INF and absf(q.x) < m.half_size.x - 3.0 and absf(q.y) < m.half_size.y - 3.0:
			water = q
	check(b.can_place(water) == TowerBuilder.Result.BLOCKED and b.message(TowerBuilder.Result.BLOCKED, water).contains("물"), "자유 배치: 강 위는 거부 + '물가' 안내")
	check(b.can_place(Vector2.ZERO) == TowerBuilder.Result.BLOCKED, "자유 배치: 마법진 광장은 거부")
	check(b.can_place(Vector2(m.half_size.x - 0.2, 0)) == TowerBuilder.Result.BLOCKED, "자유 배치: 맵 가장자리는 거부")
	var spots := m.build_spots(Vector2.ZERO, 3, 3.0, 4.0)
	check(spots.size() == 3, "자유 배치: 마법진 근처 들판에서 지을 땅을 찾음 (%d)" % spots.size())
	var field: Vector2 = spots[0] if not spots.is_empty() else Vector2(8, 8)
	check(b.check({}, field, 999) == TowerBuilder.Result.UNKNOWN_TOWER, "타워: 모르는 타워 거부")
	check(b.check(arrow, field, cost - 1) == TowerBuilder.Result.NOT_ENOUGH_GOLD, "타워: 골드 부족 거부")
	check(b.check(arrow, field, cost) == TowerBuilder.Result.OK, "타워: 빈 들판 + 골드 충분 → 허용")
	b.occupy(field)
	check(b.can_place(field + Vector2(1.0, 0)) == TowerBuilder.Result.TOO_CLOSE, "타워: 지은 타워 바로 옆은 너무 가까움")
	for r: int in TowerBuilder.Result.values():
		if r != TowerBuilder.Result.OK:
			check(TowerBuilder.MESSAGES.has(r), "타워: 실패 사유 %d 에 안내 문구 있음" % r)


func test_monster_slow() -> void:
	var m := Monster.new()
	add_child(m)
	m.spawn("slime", GameDB.get_monster("slime"), Vector3.ZERO, 1.0)
	var base := m.current_speed()
	m.apply_slow(0.5, 1.0)
	m.apply_slow(0.2, 3.0)
	check(is_equal_approx(m.current_speed(), base * 0.5), "감속: 겹치면 가장 강한 감속만")
	m.apply_slow(5.0, 1.0)
	check(m.current_speed() >= base * 0.1 - 0.001, "감속: 최대 90%로 제한")
	m._physics_process(4.0)
	check(is_equal_approx(m.current_speed(), base), "감속: 시간이 지나면 해제")
	m.on_despawn()
	m.queue_free()
	await get_tree().process_frame


func test_map_layout() -> void:
	var m: MapLayout = GameDB.map_layout
	check(m.is_valid(), "맵: 관문 있음 (%d개)" % m.gates.size())
	for e: Dictionary in GameDB.waves:
		check(m.knows_gate_key(str(e.get("gate", ""))), "맵: 웨이브 관문 '%s' 해석 가능" % e.get("gate", ""))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for id: String in m.gates:
		var route := m.route(id, rng)
		check(route.size() >= 2 and route[route.size() - 1].length() <= 5.0, "맵: '%s' 경로가 마법진 근처(5 이내)에서 끝남" % id)
		var gate := m.gate_position(id)
		check(absf(gate.x) >= m.half_size.x or absf(gate.y) >= m.half_size.y, "맵: '%s' 관문이 이동 범위 가장자리 밖" % id)
		var shapes := {}
		for k: int in 60:
			shapes[snappedf(_route_length(m.route(id, rng)), 0.1)] = true
		check(m.gates[id]["common"] == false or shapes.size() >= 2, "맵: '%s' 관문에서 갈림길로 경로가 갈림 (%d가지)" % [id, shapes.size()])
	var strayed := 0
	var widest := 0.0
	for id: String in m.gates:
		for n: int in 30:
			for p: Vector2 in m.march(id, rng, -1.0 if n % 2 == 0 else 1.0):
				var on_road := false
				for e: Dictionary in m.edges:
					var pts: PackedVector2Array = e["points"]
					var painted := m.road_width * (m.main_scale if bool(e["main"]) else m.side_scale) * 0.5 * 0.8
					for i: int in pts.size() - 1:
						var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1]))
						if d <= painted + 0.01:
							on_road = true
							widest = maxf(widest, d)
							break
					if on_road:
						break
				if not on_road:
					strayed += 1
	check(strayed == 0 and widest > 0.5, "맵: 몬스터가 걷는 줄은 길 가장자리로 걸어도 그려진 흙길 안 (샛길에서도 풀밭으로 벗어나지 않음, 벗어난 점 %d, 가장 먼 줄 %.2f)" % [strayed, widest])
	check(m.edges.any(func(e: Dictionary) -> bool: return bool(e["main"])) and m.edges.any(func(e: Dictionary) -> bool: return not bool(e["main"]))
			and m.walk_half(m.edges.filter(func(e: Dictionary) -> bool: return not bool(e["main"]))[0]) < m.walk_half(m.edges.filter(func(e: Dictionary) -> bool: return bool(e["main"]))[0]),
			"맵: 큰길 · 샛길이 나뉘고 샛길의 걷는 줄이 더 좁음 (큰길 번호 %s)" % str(range(m.edges.size()).filter(func(i: int) -> bool: return bool(m.edges[i]["main"]))))
	var spans: Array[Dictionary] = m.bridges()
	var bridges_ok := not spans.is_empty()
	var nearest_pair := INF
	for i: int in spans.size():
		var at: Vector2 = spans[i]["center"]
		bridges_ok = bridges_ok and m.height_at(at) >= 0.0 and m.ground_height_at(at) < MapLayout.WATER_LEVEL
		for j: int in range(i + 1, spans.size()):
			nearest_pair = minf(nearest_pair, at.distance_to(spans[j]["center"]))
	check(bridges_ok, "맵: 다리 위는 걸을 수 있는 높이, 다리 밑 강바닥은 물 아래 (강물이 다리에서 끊기지 않음, 다리 %d개)" % spans.size())
	check(nearest_pair >= 20.0, "맵: 다리끼리 한 화면에 몰려 있지 않음 (가장 가까운 두 다리 %.1f)" % nearest_pair)
	check(m.resolve("all", rng) == m.common_gate_ids(), "맵: all → 일반 관문 전부")
	var picked := m.resolve("random", rng)
	check(picked.size() == 1 and picked[0] in m.common_gate_ids(), "맵: random → 일반 관문 하나")
	check(m.resolve("nope", rng).is_empty(), "맵: 모르는 관문 → 빈 배열")
	var lane := MapLayout.lane_offset(PackedVector2Array([Vector2(0, -10), Vector2(0, 0)]), 0.8)
	check(is_equal_approx(absf(lane[0].x), 0.8) and is_equal_approx(absf(lane[1].x), 0.8), "맵: 줄(lane)은 길에서 옆으로 정확히 lane 만큼")
	var tiny := { "core": "c", "nodes": { "c": [0, 0], "a": [0, -10], "lost": [5, 5] }, "roads": [{ "from": "a", "to": "c" }],
		"gates": { "ok": { "node": "a" }, "cut": { "node": "lost" } } }
	var small := MapLayout.from_dict(tiny)
	check(small.gates.has("ok") and not small.gates.has("cut"), "맵: 마법진까지 길이 안 이어진 관문은 버림")
	check(not MapLayout.from_dict({ "core": "x" }).is_valid(), "맵: 도로망이 없으면 무효")
	var roads := m.road_polylines()
	m.configure_placement(GameDB.bal("placement", {}))
	for site: Vector2 in m.build_spots(Vector2.ZERO, 6, 4.0, 4.0):
		var nearest := INF
		for path: PackedVector2Array in roads:
			for i: int in path.size() - 1:
				nearest = minf(nearest, site.distance_to(Geometry2D.get_closest_point_to_segment(site, path[i], path[i + 1])))
		check(nearest > m.road_width * 0.5 and nearest <= 4.5 and m.placement_block(site) == MapLayout.Block.OK,
				"맵: 추천 설치 땅 %s 는 길 옆(길 위 아님, 4.5 이내) — %.1f" % [site, nearest])


func test_map_terrain() -> void:
	var view := MapView.new()
	view._layout = GameDB.map_layout
	var mat := view._terrain_material()
	check(mat != null and mat.get_shader_parameter("has_splat") == true, "바닥: 스플랫 + 지형 세트로 재질 섞기")
	if mat != null:
		var missing := []
		for i: int in MapView.LAYER_SLOTS:
			if mat.get_shader_parameter("layer_%d" % i) == null:
				missing.append(i)
		check(missing.is_empty(), "바닥: 재질 8칸 모두 텍스처 있음 %s" % str(missing))
		var spots := 1 + GameDB.map_layout.circles("fords").size() + 1
		check(mat.get_shader_parameter("stamp_count") == spots, "바닥: 광장·여울·동굴 스탬프 %d개 (%s)" % [spots, mat.get_shader_parameter("stamp_count")])
		check(mat.get_shader_parameter("has_decals") == true, "바닥: 바닥 무늬 아틀라스 연결")
	var lost := MapLayout.from_dict({ "core": "c", "nodes": { "c": [0, 0], "a": [0, -10] }, "roads": [{ "from": "a", "to": "c" }],
		"gates": { "a": { "node": "a" } } }, "no_such_map")
	view._layout = lost
	check(view._terrain_material() == null, "바닥: 스플랫 없는 맵은 null → 도형 바닥으로 대신")
	view.free()


## 이야기 전장마다 실제 행군 경로와 마법진 주변 건설 가능 여부를 확인한다.
func test_stage_maps() -> void:
	var base := GameDB.map_layout
	check(base.map_id == "forest_edge" and GameDB.layout_for_stage("") == base and GameDB.layout_for_stage("missing_stage") == base,
			"이야기 전장: 자유 전투와 없는 스테이지는 기본 맵으로")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4382
	var shapes := {}
	var view := MapView.new()
	var story_ids := GameDB.stage_ids()
	for id: String in story_ids:
		var m := GameDB.layout_for_stage(id)
		var linked := GameDB.stages.has(id) and m != null and m.is_valid() and m.map_id == id
		check(linked, "이야기 전장 %s: 전용 맵 연결" % id)
		if not linked:
			continue
		var core: Vector2 = m.nodes[m.core_node]
		var paths_ok := m.gates.size() == 5 and core.is_zero_approx() and m.height_at(core) > MapLayout.WATER_LEVEL
		for wave: Dictionary in GameDB.stage_waves(id):
			paths_ok = paths_ok and m.knows_gate_key(str(wave["gate"]))
		for gate: String in m.gates:
			var path := m.route(gate, rng)
			paths_ok = paths_ok and path.size() >= 2 and path[0].is_equal_approx(m.gate_position(gate)) and path[-1].is_equal_approx(core)
		check(paths_ok, "이야기 전장 %s: 웨이브 관문 해석·관문 5개에서 중앙 마법진까지 연결" % id)
		m.configure_placement(GameDB.bal("placement", {}))
		var sites := 0
		var heal_sites := 0
		for z: int in range(-8, 9):
			for x: int in range(-8, 9):
				if m.placement_block(core + Vector2(x, z)) == MapLayout.Block.OK:
					sites += 1
					if Vector2(x, z).length() <= float(GameDB.towers.heal.range):
						heal_sites += 1
		check(m.placement_block(core) != MapLayout.Block.OK and sites > 0, "이야기 전장 %s: 마법진은 건설 금지·주변은 건설 가능" % id)
		check(heal_sites > 0, "이야기 전장 %s: 회복 타워가 마법진에 닿는 설치 지점" % id)
		var marks := MapLayout.points(m.terrain.get("landmarks", []))
		for at: Vector2 in marks:
			check(m.placement_block(at) != MapLayout.Block.OK, "이야기 전장 %s: 장식물 자리 %s에는 건설 금지" % [id, at])
		_check_stage_crossings(m, core)
		if id.begins_with("pass_"):
			_check_winter_map(m,sites)
			var schedule := GameDB.stage_waves(id)
			check(m.snowbound() and schedule.size() == GameDB.waves.size() and schedule[0].label == "wave.frost_gate"
					and GameDB.waves[0].label == "wave.slimes", "2장 %s: 설원 연출과 관문 배치가 기본 웨이브를 바꾸지 않음" % id)
			if id in ["pass_5", "pass_7", "pass_8", "pass_10"]:
				check(m.bridges().size() == (1 if id in ["pass_5", "pass_7"] else 2), "2장 %s: 설계한 다리 수" % id)
		view._layout = m
		var mat := view._terrain_material()
		check(not marks.is_empty() and mat != null and mat.get_shader_parameter("has_splat") == true,
				"이야기 전장 %s: 장식물 위치·전장 바닥 재질 연결" % id)
		shapes[JSON.stringify([m.road_polylines(), m.river_path(), m.circles("ponds"), m.circles("hills"), m.circles("forests")])] = true
	view.free()
	check(shapes.size() == story_ids.size(), "이야기 전장: 이름과 장식물을 빼고 비교해도 서로 다른 도로·지형 배치 %d개" % shapes.size())
	check(GameDB.map_layout == base, "이야기 전장: 모든 전장 조회 후에도 자유 전투 기본 맵 유지")


func _check_winter_map(m: MapLayout, sites: int) -> void:
	var id := m.map_id
	var surface := MapLayout.PASS_TERRAIN.material_index(m.terrain)
	check(surface == int(id.trim_prefix("pass_"))-1, "2장 %s: 구간별 포장 재질 연결" % id)
	var blocked := MapLayout.PASS_TERRAIN.footprints(m.terrain)
	var free: Array[Vector2] = []
	for area: Vector3 in blocked:
		var p := Vector2(area.x,area.y)
		if m.placement_block(p) == MapLayout.Block.OK:
			free.append(p)
	for ridge: Array in m.terrain.winter.ridges:
		var p := Vector2(ridge[0],ridge[1]).lerp(Vector2(ridge[2],ridge[3]),0.5)
		if m.placement_block(p) == MapLayout.Block.OK or m.ground_height_at(p) < 0.7*float(ridge[5]):
			free.append(p)
	check(not blocked.is_empty() and free.is_empty() and sites>=12,
			"2장 %s: 시설·절벽과 겹치는 건설 자리 %s, 중앙 후보 %d칸" % [id,free,sites])
	if id not in ["pass_2","pass_6"]:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 582
	var branch: Vector2 = m.nodes["shelf" if id == "pass_2" else "ledge"]
	var merge: Vector2 = m.nodes["wall" if id == "pass_2" else "meet"]
	for gate: String in ["north","west"]:
		var split := {}
		var connected := true
		for i: int in 32:
			var path := m.route(gate,rng)
			connected = connected and merge in path and path[-1].is_zero_approx()
			split[branch in path] = true
		check(connected and split.size() == 2, "2장 %s: %s에서 두 길 모두 통과해 재합류" % [id,gate])


func _check_stage_crossings(m: MapLayout, core: Vector2) -> void:
	var nearest := Vector2.INF
	for bridge: Dictionary in m.bridges():
		var at: Vector2 = bridge["center"]
		var dir: Vector2 = bridge["dir"]
		var deck := float(bridge["deck"])
		var clear := m.ground_height_at(at) < MapLayout.WATER_LEVEL and deck > MapLayout.WATER_LEVEL
		for distance: float in [-0.5 * float(bridge["back"]), 0.0, 0.5 * float(bridge["front"])]:
			var p := at + dir * distance
			clear = clear and is_equal_approx(m.height_at(p), deck) and m.placement_block(p) != MapLayout.Block.OK
		check(clear, "이야기 전장 %s: 다리 %s 아래로 물이 흐르고 상판은 보행 가능·건설 금지" % [m.map_id, at])
		if at.distance_to(core) < nearest.length():
			nearest = at - core
	if m.map_id in ["forest_5", "forest_6"]:
		var north := m.map_id == "forest_5"
		check(nearest.is_finite() and absf(nearest.x) <= m.road_width * 0.5 and (nearest.y < 0 if north else nearest.y > 0),
				"이야기 전장 %s: 마법진과 가장 가까운 다리가 %s쪽 길에 있음 (%s)" % [m.map_id, "북" if north else "남", nearest])
	## 교차점만 보면 굽은 길에서 다리 바깥으로 벗어나는 줄을 놓친다. 양 끝 줄도 지형 격자 간격으로 확인한다.
	var wet := PackedVector2Array()
	var spread := float(GameDB.bal("march.lane_spread", 1.0))
	for edge: Dictionary in m.edges:
		var half := m.walk_half(edge) * spread
		for side: float in [-half, 0.0, half]:
			var road := MapLayout.lane_offset(edge["points"], side)
			for i: int in road.size() - 1:
				var steps := maxi(1, ceili(road[i].distance_to(road[i + 1]) / MapLayout.HEIGHT_CELL))
				for j: int in steps:
					var p := road[i].lerp(road[i + 1], float(j) / steps)
					if m.height_at(p) < MapLayout.WATER_LEVEL:
						wet.append(p)
	check(wet.is_empty(), "이야기 전장 %s: 도로 중앙과 양쪽 행군 줄에 잠긴 구간 없음 %s" % [m.map_id, wet])


func test_story_battle_field() -> void:
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "swordsman", "stage_id": "forest_5" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var m := battle._layout
	var running := battle.state == Battle.State.RUNNING and not battle._players.is_empty() and m.map_id == "forest_5"
	check(running, "이야기 전투: 1-5로 출전하면 다리 전장에서 시작")
	if running:
		var hud := battle._hud
		var axis := hud._safe_frame.get_global_rect().get_center().x
		check(not hud.header.circle_text.text.is_empty() and is_equal_approx(hud.header.circle_bar.max_value, battle._circle.max_hp),
				"이야기 전투: 피해를 받기 전부터 마법진의 실제 체력을 표시")
		check(hud.notices.banner.text.begins_with("1-5") and hud.notices.subtitle.text.contains(T.t("wave.slimes"))
				and hud.notices.subtitle.text.contains(T.t("gate.north.name")) and hud.header.minimap._marked.has("north")
				and absf(hud.notices.banner.get_global_rect().get_center().x - axis) < 1.0
				and absf(hud.notices.subtitle.get_global_rect().get_center().x - axis) < 1.0
				and hud.notices.band.get_global_rect().encloses(hud.notices.subtitle.get_global_rect()),
				"이야기 전투: 제목과 첫 관문·웨이브 부제를 가운데 한 띠에 표시")
		var fx := battle._fx
		var hero := battle._players[0]
		var blocked := fx._player_bounds(battle._cam)
		var idx := fx._next_text % fx._texts.size()
		fx._on_monster_hit(hero.global_position, 42.0, true)
		var avoids := fx._text_runs[idx].has("bounds") and not blocked.intersects(fx._text_runs[idx]["bounds"])
		fx._process(0.25)
		check(avoids and not blocked.intersects(fx._text_runs[idx]["bounds"]), "전투 연출: 용사 자리에 뜬 치명타가 커졌다가 올라갈 때도 얼굴과 체력을 피함")
		var monsters := get_tree().get_nodes_in_group("monsters")
		check(battle._players[0]._layout == m and battle._spawner._layout == m and battle._hud.header.minimap._layout == m
				and not monsters.is_empty() and (monsters[0] as Monster)._layout == m,
				"이야기 전투: 용사·첫 웨이브 적·미니맵에 같은 전장 적용")
		var marks := MapLayout.points(m.terrain.get("landmarks", []))
		check(not marks.is_empty() and battle._builder.can_place(marks[0]) == TowerBuilder.Result.BLOCKED,
				"이야기 전투: 타워 건설 판정도 1-5 장식물 위치를 따름")
		var circle := battle._circle
		check(circle._raid_core == null and circle._stone != null and circle._ward != null and not circle.passage_open()
				and Vector2(hero.position.x, hero.position.z).is_equal_approx(Battle.PLAYER_SPAWN_OFFSET),
				"수호석: 광장 중앙에 생명나무와 결계가 보이고 용사는 그 옆에서 시작")
		var tree_mesh := (circle.get_node("GuardianStone") as MeshInstance3D).mesh
		var back := tree_mesh.surface_get_material(1) as ShaderMaterial
		var front := tree_mesh.surface_get_material(2) as ShaderMaterial
		check(tree_mesh.get_surface_count() == 3 and tree_mesh.surface_get_material(0) == circle._stone
				and back.render_priority < circle._stone.render_priority and front.render_priority > circle._stone.render_priority
				and front.render_priority < circle._ward.render_priority, "세계수: 뒷잎·줄기·앞가지·결계가 순서대로 겹침")
		var gem := fx._stone_bounds(battle._cam)
		var gem_text := fx._next_text % fx._texts.size()
		fx._on_monster_hit(circle.global_position, 33.0, true)
		check(gem.has_area() and not gem.intersects(blocked) and fx._text_runs[gem_text].has("bounds")
				and not gem.intersects(fx._text_runs[gem_text]["bounds"]), "수호석: 시작 위치에서 용사와 치명타 숫자가 수정을 가리지 않음")
		battle.set_process(false)
		circle.set_charge(59.99 / 300.0)
		check(circle._lit_rings == 0, "수호석: 1분 전에는 첫 고리가 켜지지 않음")
		for minute: int in range(1, 5):
			circle.set_charge(minute / 5.0)
			check(circle._lit_rings == minute and not circle.passage_open(), "수호석: %d분에 고리 %d개, 귀환길은 닫힘" % [minute, minute])
		check(circle._seal != null, "이야기 전투: 마법진에 전장용 문양 적용")
		if circle._seal != null:
			var safe: Color = circle._seal.get_shader_parameter("magic")
			circle.take_damage(circle.max_hp * 0.85)
			await get_tree().process_frame
			var low: Color = circle._seal.get_shader_parameter("magic")
			var leaf_state: Vector3 = front.get_shader_parameter("life")
			check(leaf_state == back.get_shader_parameter("life") and is_equal_approx(leaf_state.x, 0.15)
					and is_equal_approx(leaf_state.y, 0.8) and leaf_state.z > 0.0, "세계수: 피격 시 앞뒤 잎과 수호석의 체력·충전 동기화")
			check(is_equal_approx(circle._seal.get_shader_parameter("health"), 0.15) and low.r > low.b and low != safe,
					"이야기 전투: 마법진 체력 15%일 때 테두리도 15%로 줄고 붉게 빛남")
			circle.heal(circle.max_hp)
			await get_tree().process_frame
			check(is_equal_approx(circle._seal.get_shader_parameter("health"), 1.0) and circle._seal.get_shader_parameter("magic") == safe,
					"이야기 전투: 마법진을 전부 회복하면 빛과 테두리도 복원")
			leaf_state = front.get_shader_parameter("life")
			check(leaf_state == back.get_shader_parameter("life") and is_equal_approx(leaf_state.x, 1.0)
					and leaf_state.z < 0.0, "세계수: 회복 시 앞뒤 잎의 생기 복원")
		check(circle._lit_rings == 4 and is_equal_approx(circle._stone.get_shader_parameter("health"), 1.0),
				"수호석: 피격·회복은 고리 진행에 영향을 주지 않음")
		circle.set_charge(1.0)
		check(circle._lit_rings == 5 and circle.passage_open(), "수호석: 5분에 귀환길 열림")
		Events.circle_destroyed.disconnect(battle._on_circle_destroyed)
		circle.set_charge(0.8)
		circle.take_damage(circle.max_hp)
		circle.heal(circle.max_hp)
		circle.set_charge(1.0)
		check(not circle.passage_open() and is_zero_approx(circle.hp) and not circle.is_targetable(),
				"수호석: 파괴 후에는 결계 완성과 회복 모두 불가")
	battle.queue_free()
	await get_tree().process_frame


func _route_length(route: PackedVector2Array) -> float:
	var total := 0.0
	for i: int in route.size() - 1:
		total += route[i].distance_to(route[i + 1])
	return total


func test_monster_marches_and_breaks_off() -> void:
	var path := PackedVector2Array([Vector2(0, -10), Vector2(-3, -6), Vector2(0, -2)])
	var m := Monster.new()
	add_child(m)
	m.spawn("slime", GameDB.get_monster("slime"), Vector3(0, 0, -10), 1.0, path, 4.0)
	check(m._sprite != null and m._sprite.scale.x < 1.0 and m._sprite.modulate.a < 1.0
			and m._sprite.offset.y > m._rest_offset, "관문: 적이 소환구 안에서 작게 모습을 드러냄")
	var off_road := 0.0
	for i: int in 200:
		m._physics_process(0.05)
		if i == 7:
			check(m._sprite != null and m._sprite.scale.is_equal_approx(Vector3.ONE) and is_equal_approx(m._sprite.modulate.a, 1.0)
					and is_equal_approx(m._sprite.offset.y, m._rest_offset) and m.global_position.z > -10.0,
					"관문: 일반 적이 등장 중에도 걷고 발을 길에 내림")
		if m.is_marching() and m.global_position.z < -6.0:
			off_road = maxf(off_road, absf(m.global_position.x - (-3.0 * (m.global_position.z + 10.0) / 4.0)))
	check(not m.is_marching(), "행군: 길 끝까지 걸어감")
	check(off_road <= Monster.WAYPOINT_REACH + 0.05, "행군: 모서리를 도는 만큼(%.1f)만 길을 벗어남 (최대 %.2f)" % [Monster.WAYPOINT_REACH, off_road])
	m.on_despawn()
	m.queue_free()
	var hero := Player.new()
	add_child(hero)
	hero.setup("mage", GameDB.get_class_def("mage"), null, Rect2(-20, -20, 40, 40), 0.1)
	check(hero.weapon_type != "" and GameDB.weapon_types.has(hero.weapon_type),
			"용사: 손에 든 무기 종류를 안다 (마법사 = '%s', 공격 소리 atk_<종류>)" % hero.weapon_type)
	hero.position = Vector3(0, 0, -8)
	var g := Monster.new()
	add_child(g)
	g.spawn("goblin", GameDB.get_monster("goblin"), Vector3(0, 0, -10), 1.0, path, 4.0)
	g._physics_process(0.05)
	check(not g.is_marching(), "행군: 용사를 노리는 몬스터는 용사가 가까우면 길을 버리고 쫓음")
	g.on_despawn()
	g.spawn("goblin", GameDB.get_monster("goblin"), Vector3.ZERO, 1.0)
	check(g._sprite != null and g._sprite.scale.is_equal_approx(Vector3.ONE) and is_equal_approx(g._sprite.modulate.a, 1.0)
			and is_equal_approx(g._sprite.offset.y, g._rest_offset) and is_equal_approx(g._shadow.scale.x, g.hit_radius * 2.4),
			"관문: 등장 중 사라진 적도 재사용 시 높이·크기·투명도·그림자가 원래대로 돌아옴")
	for id: String in ["goblin", "bat"]:
		g.on_despawn()
		hero._invuln = 0.0
		hero.position = Vector3(0.6, 1.5, 0)
		g.spawn(id, GameDB.get_monster(id), Vector3.ZERO, 1.0)
		var hp := hero.hp
		g._advance_combat(1.0 / 60.0)
		check(hero.hp == hp and g._attack_cd > 0.0, "%s: 밀착해도 준비 동작보다 먼저 피격되지 않음" % id)
		hero.position.x = 5.0
		for step: int in 14:
			g._advance_combat(1.0 / 60.0)
		check(hero.hp == hp, "%s: 선행 동작에서 이탈하면 사거리 밖 피해 없음" % id)
		hero.position.x = g.position.x + 0.6
		for step: int in 16:
			g._advance_combat(1.0 / 60.0)
		check(is_equal_approx(hp - hero.hp, float(GameDB.get_monster(id).damage)), "%s: 고저 차가 있는 재진입에서 정확히 한 번 피격" % id)
	g.on_despawn()
	g.queue_free()
	hero.queue_free()
	await get_tree().process_frame


func test_spawner_warns_before_wave() -> void:
	var got: Array = []
	var listener := func(warnings: Array[Dictionary], lead: float) -> void: got.append([warnings, lead])
	Events.gate_warning.connect(listener)
	var s := WaveSpawner.new()
	var entry := { "start": 10.0, "end": 20.0, "monster": "slime", "interval": 5.0, "count": 0, "gate": "east", "label": "" }
	s.setup([entry], {}, GameDB.map_layout, 10, 0.0, 300.0, { "warn_sec": 4.0 })
	s.update(5.0)
	check(got.is_empty(), "예고: 시작 4초 전보다 이르면 예고 없음")
	s.update(6.5)
	s.update(7.0)
	check(got.size() == 1, "예고: 웨이브당 한 번만 예고")
	if got.size() == 1:
		var w: Array = got[0][0]
		check(w.size() == 1 and w[0]["name"] == GameDB.map_layout.gate_name("east"), "예고: 웨이브 표의 관문을 알려줌")
		check(is_equal_approx(float(got[0][1]), 3.5), "예고: 남은 시간 전달 (%.1f초)" % float(got[0][1]))
	Events.gate_warning.disconnect(listener)
	var messages: Array[String] = []
	var take := func(label: String) -> void: messages.append(label)
	Events.wave_started.connect(take)
	s.update(10.0)
	Events.wave_started.disconnect(take)
	check(messages.is_empty(), "예고: 제목이 비어 있는 웨이브는 빈 띠를 띄우지 않음")
	s.free()
	var capped := WaveSpawner.new()
	add_child(capped)
	var pools := {}
	for id: String in ["slime", "golem_boss"]:
		var pool := ObjectPool.new()
		capped.add_child(pool)
		pool.setup(id, func() -> Node: return Monster.new(), 2)
		pools[id] = pool
	capped.setup(GameDB.stage_waves("forest_1"), pools, GameDB.layout_for_stage("forest_1"), 2, 0.0, 300.0, {})
	capped._spawn_one("slime", 238.0, "north")
	capped._spawn_one("slime", 239.0, "north")
	capped._spawn_one("golem_boss", 240.0, "south")
	check(capped.alive_count() == 2 and pools.golem_boss.active_count() == 1,
			"숲: 동시 등장 상한 직전에도 골렘 한 자리 확보")
	capped.free()


func prop_wallet_never_negative() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var w := Wallet.new(0)
	var expected := 0
	var income := 0
	var ok := true
	for i: int in PROP_RUNS:
		var n := rng.randi_range(-20, 40)
		if rng.randf() < 0.5:
			w.add(n)
			expected += maxi(0, n)
			income += maxi(0, n)
		elif w.try_spend(n):
			expected -= n
		if w.gold < 0 or w.gold != expected or w.earned != income or w.earned < w.gold:
			ok = false
	check(ok, "속성: 지갑 — 골드는 음수가 되지 않고 장부와 일치, 번 골드는 쓴 것과 상관없이 누적")


func test_towers_affordable_in_time() -> void:
	var by_sec: float = GameDB.bal("towers.affordable_by_sec", 120.0)
	var earned := 0.0
	for e: Dictionary in GameDB.waves:
		var overlap := minf(by_sec, float(e["end"])) - float(e["start"])
		if overlap <= 0.0:
			continue
		var spawns := 1.0 if e.get("once", false) else overlap / float(e["interval"])
		earned += spawns * float(e["count"]) * float(GameDB.get_monster(e["monster"]).get("gold", 0))
	var cheapest := INF
	for id: String in GameDB.towers:
		cheapest = minf(cheapest, float(GameDB.towers[id]["cost"]))
	check(earned * 0.6 >= cheapest, "밸런스: %d초까지 60%%만 잡아도 골드 %.0f ≥ 가장 싼 타워 %.0f (기획서 08장 02:00 방어시설)"
			% [int(by_sec), earned * 0.6, cheapest])


const PROP_RUNS := 300


func prop_object_pool_invariants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var pool := ObjectPool.new()
	add_child(pool)
	pool.setup("prop", func() -> Node: return Node3D.new(), 20, 5)
	var held: Array[Node] = []
	var ok := true
	for i in PROP_RUNS:
		match rng.randi_range(0, 3):
			0, 1:
				var n := pool.acquire()
				if n != null:
					if n in held:
						ok = false
					held.append(n)
			2:
				if not held.is_empty():
					pool.release(held.pop_at(rng.randi_range(0, held.size() - 1)))
			3:
				if not held.is_empty():
					pool.release(held[rng.randi_range(0, held.size() - 1)])
					held = held.filter(func(x: Node) -> bool: return pool._active.has(x.get_instance_id()))
		if pool.active_count() != held.size() or pool.active_count() + pool.free_count() > 20:
			ok = false
	check(ok, "속성: 풀 — 같은 노드 중복 대여 없음, 활성+대기 ≤ 최대, 장부 일치 (%d회 무작위)" % PROP_RUNS)
	pool.queue_free()
	await get_tree().process_frame


func prop_supply_schedule_invariants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var ok := true
	for i in PROP_RUNS:
		var times := []
		for k in rng.randi_range(0, 6):
			times.append(rng.randf_range(-10.0, 300.0))
		var valid := times.filter(func(t: float) -> bool: return t > 0.0).size()
		var s := SupplySchedule.new(times, true)
		var elapsed := 0.0
		var given := 0
		var taken := 0
		for j in 40:
			elapsed += rng.randf_range(0.0, 15.0)
			given += s.update(elapsed)
			if rng.randf() < 0.1:
				given += s.on_kill({ "is_boss": true })
			if rng.randf() < 0.5 and s.take():
				taken += 1
			if s.pending < 0 or s.pending != given - taken:
				ok = false
		s.update(INF)
		if s.remaining_times() != 0 or given + s.update(INF) > valid + 40:
			ok = false
	check(ok, "속성: 보급 — 쌓인 수 = 받은 수 − 꺼낸 수, 음수 없음, 시각마다 한 번만")


func prop_upgrade_roll_invariants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ok := true
	var rules: Dictionary = GameDB.bal("towers", {})
	for i in 50:
		var up := UpgradeSystem.new(GameDB.upgrades, i)
		for j in 40:
			var cards := up.roll(rng.randi_range(0, 5))
			var ids := {}
			for c: Dictionary in cards:
				if ids.has(c["id"]) or up.stack_of(c["id"]) >= int(c["max_stack"]):
					ok = false
				ids[c["id"]] = true
			if not cards.is_empty():
				up.apply(cards[rng.randi_range(0, cards.size() - 1)])
			for id: String in GameDB.towers:
				var st := up.tower_stats(id, GameDB.towers[id], rules)
				if st["interval"] < UpgradeSystem.MIN_INTERVAL or st["slow_ratio"] > UpgradeSystem.MAX_SLOW or st["crit_chance"] > 1.0 \
						or st["damage"] < 0.0 or st["extra_targets"] > UpgradeSystem.MAX_EXTRA_TARGETS or st["range"] > UpgradeSystem.RANGE_LIMIT.y:
					ok = false
	check(ok, "속성: 보급 카드 — 중복·최대치 카드 제시 없음, 타워 능력치가 안전 범위 안")


func prop_csv_never_crashes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var table := { "output": "list", "columns": {
		"a": { "type": "int", "min": 0 }, "b": { "type": "enum", "values": ["x", "y"] },
		"c": { "type": "bool", "required": false, "default": false } } }
	var path := "user://fuzz.csv"
	var alphabet := "ab,c\"\n#xy01-.가 "
	var ok := true
	for i in 200:
		var text := "a,b,c\n"
		for k in rng.randi_range(0, 200):
			text += alphabet[rng.randi_range(0, alphabet.length() - 1)]
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var conv := CsvTable.new()
		var rows: Array = conv.build(path, table, {})
		for r: Dictionary in rows:
			if not (r.get("a") is int) or r["a"] < 0 or not (r.get("b") in ["x", "y"]) or not (r.get("c") is bool):
				ok = false
	check(ok, "속성: CSV — 무작위 깨진 입력 200개에도 멈추지 않고, 통과한 행은 항상 규칙을 만족")


func _to_set(arr: Array) -> Dictionary:
	var d := {}
	for x: Variant in arr:
		d[x] = true
	return d


func _clear_save(path: String) -> void:
	for suffix: String in ["", SaveStore.BACKUP_SUFFIX, SaveStore.TEMP_SUFFIX]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func test_save_store() -> void:
	_clear_save(TEST_SAVE)
	var defaults := { "a": 1, "nested": { "b": "x", "c": true }, "list": [1, 2] }
	var st := SaveStore.new(TEST_SAVE, 2, defaults)
	var first := st.load_data()
	check(st.last_source == SaveStore.SOURCE_DEFAULT and st.last_error == "" and first == defaults, "세이브: 첫 실행은 기본값, 문제 아님")
	first["a"] = 5
	check(st.save_data(first) and FileAccess.file_exists(TEST_SAVE), "세이브: 저장")
	first["a"] = 7
	st.save_data(first)
	check(FileAccess.file_exists(TEST_SAVE + SaveStore.BACKUP_SUFFIX) and not FileAccess.file_exists(TEST_SAVE + SaveStore.TEMP_SUFFIX),
			"세이브: 저장하면 이전 파일은 백업으로, 임시 파일은 남지 않음")
	var again := st.load_data()
	check(st.last_source == SaveStore.SOURCE_MAIN and int(again["a"]) == 7, "세이브: 다시 읽으면 마지막 값")
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{ broken")
	f.close()
	var from_bak := st.load_data()
	check(st.last_source == SaveStore.SOURCE_BACKUP and int(from_bak["a"]) == 5 and st.last_error != "", "세이브: 본 파일이 깨지면 백업에서 복구")
	var text := FileAccess.get_file_as_string(TEST_SAVE + SaveStore.BACKUP_SUFFIX).replace("\"a\": 5", "\"a\": 999")
	f = FileAccess.open(TEST_SAVE + SaveStore.BACKUP_SUFFIX, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	var fresh := st.load_data()
	check(st.last_source == SaveStore.SOURCE_DEFAULT and int(fresh["a"]) == 1, "세이브: 체크섬이 안 맞으면(손상·수정) 버리고 기본값")
	_clear_save(TEST_SAVE)
	SaveStore.new(TEST_SAVE, 1, {}).save_data({ "old_name": 3 })
	var migrated := SaveStore.new(TEST_SAVE, 2, defaults, { 1: func(d: Dictionary) -> Dictionary: return { "a": d["old_name"] } }).load_data()
	check(int(migrated["a"]) == 3 and migrated["nested"]["b"] == "x", "세이브: 옛 버전은 마이그레이션 + 새 항목은 기본값으로 채움")
	var newer := SaveStore.new(TEST_SAVE, 1, defaults)
	SaveStore.new(TEST_SAVE, 9, {}).save_data({ "a": 42 })
	_clear_save(TEST_SAVE + SaveStore.BACKUP_SUFFIX)
	newer.load_data()
	check(newer.last_source != SaveStore.SOURCE_MAIN and newer.last_error.contains("새 버전"), "세이브: 더 새 버전 파일은 읽지 않음 (덮어쓰기 사고 방지)")
	var merged := SaveStore.merge_defaults({ "a": "text", "nested": 5, "extra": 1 }, defaults)
	check(merged["a"] == 1 and merged["nested"] == defaults["nested"] and merged["extra"] == 1, "세이브: 타입이 틀린 값은 기본값, 모르는 키는 보존")
	_clear_save(TEST_SAVE)


func test_profile() -> void:
	var cls: String = GameDB.classes.keys()[0]
	Profile.select_class(cls)
	Profile.select_class("no_such_class")
	check(Profile.selected_class() == cls, "프로필: 없는 직업 선택은 무시")
	Profile.record_battle(false, { "survived_sec": 95.0, "kills": 10, "gold_earned": 30 })
	Profile.record_battle(true, { "survived_sec": 300.0, "kills": 50, "gold_earned": 80 })
	Profile.set_setting("volume", 0.3)
	Profile.open(TEST_PROFILE)
	check(Profile.stat("plays") == 2 and Profile.stat("wins") == 1 and Profile.stat("best_sec") == 300.0 and Profile.stat("total_kills") == 60,
			"프로필: 기록이 파일에 저장되고 다시 열어도 유지")
	check(is_equal_approx(float(Profile.setting("volume")), 0.3) and Profile.selected_class() == cls, "프로필: 설정·직업도 유지")
	var f := FileAccess.open(TEST_PROFILE, FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	Profile.open(TEST_PROFILE)
	check(Profile.recovered_notice != "" and Profile.stat("plays") >= 1, "프로필: 세이브가 깨지면 백업으로 복구하고 안내 문구")
	_clear_save(TEST_PROFILE)
	Profile.open(TEST_PROFILE)
	Profile.set_setting("language", TEST_LANGUAGE)


func test_boot_checks() -> void:
	check(Boot.fatal_problems().is_empty(), "부팅: 필수 데이터·장면 문제 없음 %s" % str(Boot.fatal_problems()))
	for path: String in Routes.ALL:
		check(ResourceLoader.exists(path), "부팅: 장면 파일 있음 %s" % path)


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
	for i: int in 300:
		await get_tree().process_frame
		if arrived.size() >= 2 and not Router.busy:
			break
	check(arrived == [Routes.LOBBY, Routes.BATTLE], "전환: 예약은 마지막 것만, 지금 전환이 끝난 뒤 이어서 %s" % str(arrived))
	Router.transition_finished.disconnect(on_done)
	Router.stage = null
	Router.configure(Routes.LOBBY, old_fade, old_min, PackedStringArray())
	stage.queue_free()
	await get_tree().process_frame


func test_lobby() -> void:
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "notice": "안내 테스트" })
	add_child(lobby)
	await get_tree().process_frame
	check(lobby.current_tab() == Lobby.HOME_TAB, "로비: 처음 탭은 전투")
	check(BattlePage.SIDE_LEFT == ["attendance", "daily", "event", "mail"] and BattlePage.SIDE_RIGHT == ["invite", "ranking", "endless", "boss"],
			"전투 탭: 받을 보상은 왼쪽 네 칸, 오른쪽 무한 모드 바로 아래 보스 모드")
	check(lobby._progress_label.text == Profile.nickname() and lobby._avatar.texture != null, "로비: 왼쪽 위 칩 = 용사 얼굴 + 닉네임")
	var old_name := str(Profile.data.get("nickname", ""))
	Profile.set_nickname("  가나다라마바사아자차  ")
	check(Profile.nickname() == "가나다라마바사아" and Profile.nickname().length() == Profile.NICKNAME_MAX, "닉네임: 앞뒤 빈칸을 빼고 최대 8글자 (%s)" % Profile.nickname())
	Profile.set_nickname(old_name)
	(lobby._battle_page.side_buttons["ranking"] as Button).pressed.emit()
	check(lobby._ranking.visible and lobby._ranking.current_mode() == RankingSheet.default_mode(), "랭킹: 트로피를 누르면 창이 열림 (보스가 열렸으면 보스 칸, 아니면 이야기)")
	lobby._ranking.show_mode("story")
	check(lobby._ranking.rows().size() == 4, "랭킹: 이야기 기록 4줄")
	var best_row: Array = lobby._ranking.rows()[1]
	check(best_row[1] == RankingSheet.clock(Profile.stat("best_sec")), "랭킹: 가장 오래 버틴 시간 = 프로필 기록 (%s)" % best_row[1])
	lobby._ranking.show_mode("endless")
	check(lobby._ranking.rows().size() == 2 and lobby._ranking.rows()[0][1] == (EndlessPlan.clock(Profile.endless_best_sec()) if Profile.endless_best_sec() > 0.0 else "—"),
			"랭킹: 무한 모드 칸 = 내 최고 시간 · 가장 높은 고리")
	check(RankingSheet.clock(125.0) == "2:05", "랭킹: 시간 표기 분:초")
	lobby._ranking.visible = false
	var ids: Array[String] = []
	for t: Dictionary in Lobby.TABS:
		ids.append(t["id"])
	check(ids == ["character", "tower", "battle", "weapon", "gacha"], "로비: 하단 탭 순서 캐릭터·타워·전투·무기·뽑기")
	for id: String in ids:
		lobby.select_tab(id)
		check(lobby.current_tab() == id and (lobby._pages[id] as Control).visible, "로비: [%s] 탭으로 이동하면 그 페이지만 보임" % id)
	lobby.select_tab("weapon")
	var shown := []
	for id: String in ids:
		if ((lobby._nav[id] as Dictionary)["label"] as Label).visible:
			shown.append(id)
	check(shown == ["weapon"], "로비: 하단 탭 이름은 고른 칸에만 %s" % str(shown))
	lobby.set_tab_badge("gacha", true)
	check(lobby.tab_badge("gacha") and not lobby.tab_badge("tower"), "로비: 탭 칸에 알림 점 켜기")
	lobby.set_tab_badge("gacha", false)
	check(not lobby.tab_badge("gacha"), "로비: 알림 점 끄기")
	lobby.select_tab("nope")
	check(lobby.current_tab() == Lobby.HOME_TAB, "로비: 없는 탭은 전투 탭으로")
	lobby.select_tab("character")
	var classes: Array = GameDB.classes.keys()
	var other: String = classes[classes.size() - 1]
	var before := Profile.selected_class()
	(lobby._character_page.class_buttons[other] as Button).pressed.emit()
	check(lobby._character_page.viewing() == other and Profile.selected_class() == before, "로비: 캐릭터 카드를 누르면 보기만 바뀜 (선택은 그대로)")
	lobby._character_page.select_button.pressed.emit()
	check(Profile.selected_class() == other and lobby._battle_page.hero_text().contains(str(GameDB.classes[other]["name"])),
			"로비: [출전 용사로] 를 누르면 저장되고 전투 탭 출전 용사에 반영")
	check(lobby._character_page.select_button.disabled and lobby._character_page.select_button.text == "출전 중", "로비: 이미 출전 중인 용사는 버튼이 '출전 중'")
	check(lobby._weapon_page._target.text == T.t("weapon.target", [Gacha.item_name("character", other)]),
			"로비: 출전을 바꾼 직후 무기 장착 대상도 동기화")
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(lobby.current_tab() == Lobby.HOME_TAB, "로비: 뒤로 가기 → 전투 탭")
	check(lobby._notice.text == "안내 테스트", "로비: 전환 params 의 안내를 보여 줌")
	var side_ids := BattlePage.SIDE_LEFT + BattlePage.SIDE_RIGHT
	var notes := []
	lobby._battle_page.notice_requested.connect(func(text: String) -> void: notes.append(text))
	for id: String in side_ids:
		(lobby._battle_page.side_buttons[id] as Button).pressed.emit()
	check(side_ids.size() == 8 and notes.size() == 0 and lobby._ranking.visible and lobby.attendance_open() and lobby.daily_open() and lobby.events_open() and lobby.mail_open() and lobby.invite_open() and lobby._boss.visible, "전투 탭: 지도 양옆 바로 가기 8개 — 모두 연결됨 (준비 중 안내 %d)" % notes.size())
	lobby._attendance.visible = false
	lobby._daily.visible = false
	lobby._events.visible = false
	lobby._mail.visible = false
	lobby._invite.visible = false
	lobby._ranking.visible = false
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not lobby._boss.visible and lobby.current_tab() == Lobby.HOME_TAB, "로비: 뒤로 가기로 보스 준비 창만 닫기")
	lobby._settings.visible = true
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not lobby.is_settings_open() and lobby.current_tab() == Lobby.HOME_TAB, "로비: 뒤로 가기로 설정 창 먼저 닫기")
	var coins := Profile.currency("coins")
	Profile.record_battle(false, { "survived_sec": 10.0, "kills": 1, "gold_earned": 12 })
	check(Profile.currency("coins") == coins + 12 and lobby._coin_label.text == str(coins + 12), "로비: 판에서 번 골드가 코인으로 쌓이고 상단 바에 바로 반영")
	check(Lobby._short_number(12345) == "12.3K" and Lobby._short_number(999) == "999", "로비: 큰 재화는 줄여서 표시")
	check(Lobby._short_number(999999) == "999.9K" and Lobby._short_number(999999999) == "999.9M"
			and Lobby._short_number(1000000000) == "1.0B", "로비: 단위 경계에서 재화가 실제 잔액보다 높게 보이지 않음")
	lobby.queue_free()
	await get_tree().process_frame


func test_battle_entry() -> void:
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": GameDB.classes.keys()[0] })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	check(battle.state == battle.State.RUNNING and not battle._hud.is_modal_open(), "전투 진입: params 의 직업으로 바로 시작 (직업 선택 창 없음)")
	var hero: Player = battle._players[0]
	var spawn := Vector2(hero.global_position.x, hero.global_position.z)
	check(is_equal_approx(hero.global_position.y, GameDB.map_layout.height_at(spawn)), "용사: 시작부터 땅 높이에 서 있음 (발이 묻히지 않음)")
	await get_tree().process_frame
	var art := hero._sprite
	check(art == null or is_equal_approx(art.position.length(), float(GameDB.bal("visual.billboard_pull", 0.0))),
			"용사 그림: 카메라 쪽으로 당겨져 경사면에 발이 먹히지 않음")
	battle.queue_free()
	var direct: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	direct.enter({ "class_id": "no_such_class" })
	add_child(direct)
	await get_tree().process_frame
	check(direct.state == direct.State.CLASS_SELECT and direct._hud.is_modal_open(), "전투 진입: 직업이 없거나 틀리면 직업 선택 창")
	direct.queue_free()
	get_tree().paused = false
	await get_tree().process_frame


func test_character_page_many() -> void:
	var base: Dictionary = GameDB.classes.values()[0]
	var many := {}
	for i: int in 40:
		var def := base.duplicate(true)
		def["name"] = "용사 %d" % i
		many["hero_%02d" % i] = def
	var page := CharacterPage.new()
	page.source = many
	page.size = Vector2(720, 1000)
	add_child(page)
	await get_tree().process_frame
	var picked := []
	page.class_selected.connect(func(id: String) -> void: picked.append(id))
	check(page.card_count() == 40 and page._list_title.text.contains("40"), "캐릭터 탭: 용사 40명이 모두 목록에 (%d)" % page.card_count())
	check(page._grid.columns == CharacterPage.GRID_COLUMNS and page._scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED,
			"캐릭터 탭: 많으면 격자 + 세로 스크롤")
	page.mark_selected("hero_00")
	(page.class_buttons["hero_37"] as Button).pressed.emit()
	check(page.viewing() == "hero_37" and picked.is_empty() and page._detail_name.text == "용사 37", "캐릭터 탭: 카드는 보기만 바꿈")
	page.select_button.pressed.emit()
	check(picked == ["hero_37"], "캐릭터 탭: [출전 용사로] 로 선택 신호")
	check(not page._detail_bio.visible, "캐릭터 탭: 소개 글이 없는 용사는 소개 줄을 숨김")
	var real := CharacterPage.new()
	real.size = Vector2(720, 1000)
	add_child(real)
	await get_tree().process_frame
	check(real.find_children("*", "HeroPreview", true, false).is_empty(), "도감: 원화 화면에 전투 모델을 생성하지 않음")
	var stage: Control = real._picture
	stage.display("bellkeeper")
	var alive: bool = stage.is_live() and stage.is_processing()
	var first: Rect2 = stage._picture()[1]
	stage._live_frame = int(stage._live["frames"]) - 1
	var last: Rect2 = stage._picture()[1]
	var sheet_size: Vector2 = (stage._picture()[0] as Texture2D).get_size()
	check(alive and first.position == Vector2.ZERO and last.position != first.position and Rect2(Vector2.ZERO, sheet_size).encloses(last)
			and is_equal_approx(first.size.x * 3.0, first.size.y * 2.0), "도감: 살아 움직이는 카드는 시트 안의 2:3 칸을 차례로 그림")
	stage.display("priest")
	check(not stage.is_live() and not stage.is_processing() and stage._live.is_empty(), "도감: 멈춘 카드로 바꾸면 움직이는 시트를 내려놓음")
	real.mark_selected("swordsman")
	real.view("mage")
	var selected_stats := HeroLoadout.stats("swordsman", Profile.worn_weapon("swordsman"))
	var preview_stats := HeroLoadout.stats("mage", Profile.worn_weapon("mage"))
	check(real._stats_labels.size() == 8 and real._stats_labels["pierce"].text == String.num(preview_stats["pierce"], 0)
			and real._stats_labels["projectile_speed"].text == String.num(preview_stats["projectile_speed"], 1),
			"도감: 관통과 탄속까지 여덟 가지 전투 수치 표시")
	check(real._info.previous["max_hp"].text == String.num(selected_stats["max_hp"], 0)
			and real._stats_labels["max_hp"].text == String.num(preview_stats["max_hp"], 0),
			"도감: 출전 용사와 미리 보는 용사 각각의 장비 적용")
	check(real._return.visible and real._gear_icon.texture == WeaponPage.art(Profile.worn_weapon("mage")),
			"도감: 장착한 무기의 그림과 출전 용사로 돌아가는 단추")
	var price := real.loadout._price
	var title_rect := price.title.get_global_rect()
	var cost_rect := price.cost.get_global_rect()
	check(price.cost.is_visible_in_tree() and price.cost.text == str(Enhance.cost("character", "mage"))
			and not title_rect.intersects(cost_rect) and is_equal_approx(title_rect.get_center().y, cost_rect.get_center().y),
			"도감: 강화 단계와 현재 비용이 한 줄 안에서 겹치지 않음")
	real._enhance_fx.success(3, "+6", "+0.6", HeroSkills.skill_name("prayer"))
	check(real._enhance_fx._extra.visible and real._enhance_fx._extra.text.contains(HeroSkills.skill_name("prayer"))
			and not real._enhance_fx._panel.get_global_rect().intersects(real._detail_bio.get_global_rect()),
			"도감: 스킬 해금은 소개문을 가리지 않고 표시")
	var health: Label = real._delta["max_hp"]
	var interval: Label = real._delta["attack_interval"]
	check(health.visible and health.text.begins_with("-") and interval.text.begins_with("+") and
			health.get_theme_color("font_color") == interval.get_theme_color("font_color"), "도감: 체력 감소와 공격 간격 증가는 모두 불리")
	real.show_skills(true)
	var first_row := real._skills.get_child(0)
	real.view("knight")
	check(not real._enhance_fx.visible, "도감: 다른 용사를 보면 이전 강화 연출 종료")
	check(real._skills.visible and real._skills.get_child_count() == 3 and first_row == real._skills.get_child(0),
			"도감: 용사를 바꿔도 스킬 탭과 행을 유지")
	var knight_skills := HeroSkills.of(GameDB.classes["knight"], Enhance.level("character", "knight"))
	var icons_ok := knight_skills.size() == 3
	for i: int in knight_skills.size():
		var icon: TextureRect = real._skill_icons[i]
		var name_label: Label = real._skill_rows[i][0]
		icons_ok = icons_ok and icon.texture != null and icon.texture == SkillArt.icon(str(knight_skills[i]["id"])) \
				and icon.get_global_rect().end.x <= name_label.get_global_rect().position.x
	check(icons_ok, "도감: 스킬 줄마다 그 스킬의 아이콘이 이름 왼쪽에 (겹치지 않음)")
	real.show_skills(false)
	real.mark_selected("knight")
	check(not health.visible and real.select_button.disabled, "도감: 현재 출전 용사의 차이값은 숨김")
	var missing := []
	for cid: String in GameDB.classes:
		real.view(cid)
		if T.data("class", cid, "hero", "") == "" or not real._detail_bio.text.begins_with(T.data("class", cid, "hero", "") + " · "):
			missing.append(cid)
	check(missing.is_empty(), "캐릭터 탭: 모든 용사에 이름 · 한 줄 소개가 보임 %s" % str(missing))
	real._order.select("collection.by_hp")
	var descending := true
	var last_health := INF
	for cid: String in real._visible_ids:
		var hp := float(HeroLoadout.stats(cid, Profile.worn_weapon(cid))["max_hp"])
		descending = descending and hp <= last_health
		last_health = hp
	check(descending and real._visible_ids.size() == GameDB.classes.size(), "도감: 전투 체력순으로 정렬")
	var earlier := Profile.selected_class()
	real.view(real._visible_ids.back())
	real.open_art()
	real._cycle(1)
	real._inspect.pressed.emit()
	check(not real.art_open() and real.viewing() == real._visible_ids.front() and Profile.selected_class() == earlier,
			"도감: 원화는 목록 순서대로 순환하고 상세 보기만으로 출전 용사를 바꾸지 않음")
	real.queue_free()
	page.queue_free()
	await get_tree().process_frame


func _dummy_monster(at: Vector3) -> Monster:
	var m := Monster.new()
	add_child(m)
	m.spawn("golem_boss", GameDB.get_monster("golem_boss"), at, 1.0)
	return m


func _tower(id: String) -> Tower:
	var def: Dictionary = (GameDB.towers[id] as Dictionary).duplicate()
	def["id"] = id
	var t := Tower.new()
	add_child(t)
	t.setup(def, UpgradeSystem.compute(def, [], GameDB.bal("towers", {})))
	return t


func test_tower_attacks() -> void:
	var deck := Battle.deck_basic()
	var ids := deck.map(func(d: Dictionary) -> String: return d["id"])
	check(ids == ["arrow", "cannon", "laser", "ice", "heal"], "덱: 기본 타워 5개를 순서대로 %s" % str(ids))
	var cannon := _tower("cannon")
	var a := _dummy_monster(Vector3(2, 0, 0))
	var b := _dummy_monster(Vector3(2.8, 0, 0))
	cannon._physics_process(10.0)
	var dmg := float(GameDB.towers["cannon"]["damage"])
	check(is_equal_approx(a.max_hp - a.hp, dmg) and is_equal_approx(b.max_hp - b.hp, dmg * 0.5), "캐논: 맞은 적 주변에 범위 피해")
	check(cannon._sprite != null and cannon._sprite.animation == &"attack" and not cannon._sprite.flip_h, "캐논: 오른쪽 적 발포 시 attack 재생")
	check(cannon._fire_fx != null and cannon._fire_fx.is_recoiling() and cannon._fire_fx.active_shots() == 1, "캐논: 발포 시 반동 및 포탄·폭발 연출 시작")
	var base := cannon._sprite.transform
	cannon._fire_fx._process(0.045)
	check(cannon._sprite.transform.is_equal_approx(base) and cannon._fire_fx._body_mat.get_shader_parameter("recoil") > 0.8, "캐논: 포신이 밀릴 때 기단과 건물 크기는 고정")
	cannon._sprite._process(cannon._sprite.anim_length(&"attack") + 0.05)
	for step_i: int in 10:
		cannon._fire_fx._process(0.1)
	check(cannon._sprite.animation == &"idle" and not cannon._fire_fx.is_recoiling() and cannon._fire_fx.active_shots() == 0, "캐논: 발포 동작과 폭발 연출 종료 후 원복")
	check(cannon._sprite.scale.is_equal_approx(Vector3.ONE), "캐논: 반동 종료 후 스프라이트 스케일 원복")
	var left_m := _dummy_monster(Vector3(-2, 0, 0))
	a.global_position = Vector3(20, 0, 0)
	b.global_position = Vector3(20, 0, 0)
	cannon._cd = 0.0
	cannon._physics_process(0.01)
	check(cannon._sprite.animation == &"attack" and cannon._sprite.flip_h, "캐논: 왼쪽 적 발포 시 좌우 반전 후 attack 재생")
	left_m.on_despawn()
	left_m.queue_free()
	a.global_position = Vector3(2, 0, 0)
	b.global_position = Vector3(2.8, 0, 0)
	cannon.queue_free()
	var laser := _tower("laser")
	var hp_before := a.hp
	laser._physics_process(10.0)
	var first := hp_before - a.hp
	a.global_position.x += 0.1
	laser._physics_process(0.01)
	check(laser._hits[0].global_position.is_equal_approx(a.global_position) and is_equal_approx(hp_before - a.hp, first), "레이저: 피해가 없는 틱에도 움직이는 표적 추적")
	for i: int in 4:
		laser._cd = 0.0
		laser._physics_process(0.01)
	var ramped := a.hp
	laser._cd = 0.0
	laser._physics_process(0.01)
	var fifth := ramped - a.hp
	check(laser.beam_hits() == 5 and fifth > first * 1.5, "레이저: 같은 적을 계속 쏘면 피해가 커짐 (%.1f → %.1f)" % [first, fifth])
	b.global_position = Vector3(2, 0, 0)
	laser._cd = 0.0
	laser._physics_process(0.01)
	check(laser.beam_hits() == 6 and laser._beam_target == a, "레이저: 근소한 거리 역전은 기존 광선 증폭 유지")
	b.raid_priority = true
	check(laser._monsters_in_range()[0] == b, "레이저: 고정 중에도 레이드 우선 표적을 먼저 선택")
	b.raid_priority = false
	b.global_position = Vector3(1, 0, 0)
	laser._cd = 0.0
	laser._physics_process(0.01)
	check(laser.beam_hits() == 0, "레이저: 대상이 바뀌면 처음부터")
	laser.queue_free()
	for m: Monster in [a, b]:
		m.on_despawn()
		m.queue_free()
	var circle := MagicCircle.new()
	add_child(circle)
	circle.setup(100.0, 1.0, 0.3)
	circle.take_damage(50.0)
	var player := Player.new()
	add_child(player)
	player.setup("swordsman", GameDB.get_class_def("swordsman"), null, Rect2(-10, -10, 20, 20), 0.0)
	player.global_position = Vector3(1, 0, 0)
	player.take_damage(30.0)
	var hurt := player.hp
	var healer := _tower("heal")
	healer._physics_process(10.0)
	var amount := float(GameDB.towers["heal"]["heal"])
	check(is_equal_approx(circle.hp, 50.0 + amount) and is_equal_approx(player.hp, hurt + amount), "회복 타워: 범위 안 마법진·용사 회복")
	check(healer._fire_fx != null and healer._fire_fx._pulse_mi.visible and healer._fire_fx._marked.has(player), "회복 타워: 치유 파동과 회복한 용사에게 잎 표시")
	player.heal(9999.0)
	healer._physics_process(10.0)
	check(healer._fire_fx._marked.is_empty(), "회복 타워: 체력이 가득 차면 잎 표시를 반복하지 않음")
	var arrow := _tower("arrow")
	var target_a := _dummy_monster(Vector3(2.2, 0, 0))
	arrow._physics_process(10.0)
	check(arrow._fire_fx != null and arrow._fire_fx.is_recoiling() and arrow._fire_fx.active_shots() == 1, "화살 타워: 발포 시 활과 화살 연출")
	arrow._fire_fx._process(0.4)
	var before := target_a.hp
	arrow._cd = 0.07
	arrow._physics_process(0.01)
	arrow._fire_fx._process(0.03)
	check(arrow._fire_fx.approaching(0) and is_equal_approx(target_a.hp, before), "화살 타워: 사전 비행으로 피해가 앞당겨지지 않음")
	arrow._physics_process(0.07)
	check(arrow._fire_fx._slots[0]["detonated"] and is_equal_approx(before - target_a.hp, float(arrow.stats["damage"])), "화살 타워: 피해를 한 번 주는 틱에 적중 효과")
	arrow._fire_fx._process(0.4)
	arrow._cd = 0.16
	arrow._physics_process(0.01)
	arrow._fire_fx._process(0.01)
	target_a.position.x = 100.0
	arrow._physics_process(0.01)
	arrow._fire_fx._process(0.01)
	check(is_zero_approx(arrow._fire_fx._body_mat.get_shader_parameter("charge")), "화살 타워: 장전 중 적이 사라지면 대기 자세로 복귀")
	target_a.position.x = 2.2
	arrow._physics_process(0.09)
	target_a.position.x = 100.0
	arrow._physics_process(0.06)
	check(arrow._fire_fx.active_shots() == 0 and is_equal_approx(before - target_a.hp, float(arrow.stats["damage"])), "화살 타워: 비행 중 적 이탈 시 헛된 피격 연출과 피해 없음")
	target_a.position.x = 2.2
	var ice := _tower("ice")
	ice._physics_process(10.0)
	check(ice._fire_fx != null and ice._fire_fx._pulse_mi.visible and ice._fire_fx._marked.has(target_a), "얼음 타워: 둔화 파동과 대상 발밑의 서리")
	ice._fire_fx._process(0.5)
	check(not ice._fire_fx._pulse_mi.visible and not ice._fire_fx._marks[0].visible, "얼음 타워: 파동 종료 시 대상 표시도 함께 정리")
	ice._fire_fx.reveal(Vector2(0.05, 0.48))
	ice._fire_fx._process(0.055)
	var opened := ice._fire_fx._reveal_alpha
	ice._fire_fx._process(0.45)
	check(opened > 0.9 and is_zero_approx(ice._fire_fx._reveal_alpha), "타워 뒤 레이저 표적: 조준 지점만 비쳤다가 원상 복구")
	target_a.on_despawn()
	for n: Node in [healer, arrow, ice, target_a, circle, player]:
		n.queue_free()
	await get_tree().process_frame


func test_tower_cadence() -> void:
	var beam := UpgradeSystem.compute(GameDB.towers.laser, [], GameDB.bal("towers", {}))
	beam.damage = 3.5
	check(Battle.build_info(GameDB.towers.laser, beam).contains("3.5") and Battle.tower_row(beam, beam)[0].text == "3.5",
			"레이저: 설치 안내와 타워 표는 소수점 위력을 보존")
	for id: String in ["arrow", "cannon", "laser"]:
		for speed: int in [1, 2]:
			var tower := _tower(id)
			var step := float(speed) / 60.0
			tower._physics_process(step)
			var target := _dummy_monster(Vector3(float(tower.stats.range) - 0.01, 1.5, 0.0))
			for tick: int in ceili(0.1 / step):
				tower._physics_process(step)
				if target.hp < target.max_hp:
					break
			check(target.hp < target.max_hp, "%s ×%d: 빈 사거리 대기 후 비탈에 들어온 적을 0.1초 안에 타격" % [id, speed])
			var shots := 1
			for tick: int in range(1, roundi(12.0 / step)):
				var hp := target.hp
				tower._physics_process(step)
				if target.hp < hp:
					shots += 1
			check(shots == ceili(12.0 / float(tower.stats.interval)), "%s ×%d: 첫 타격부터 12초간 간격에 맞춰 %d발" % [id, speed, shots])
			if id == "laser":
				target.position.x = 40.0
				tower._physics_process(1.0)
				check(tower.beam_hits() == 0, "광선: 사거리에서 벗어난 표적은 증폭 해제")
			target.free()
			tower.free()


func test_tower_volley() -> void:
	var tower := _tower("laser")
	var stats := tower.stats.duplicate()
	stats.extra_targets = 1
	stats.splash = 1.0
	tower.apply_stats(stats)
	var a := _dummy_monster(Vector3(2.0, 0, 0))
	var b := _dummy_monster(Vector3(2.4, 0, 0))
	var c := _dummy_monster(Vector3(2.8, 1.6, 0))
	tower._physics_process(0.01)
	var hp := c.hp
	tower._physics_process(float(stats.interval))
	check(tower.beam_hits() == 1 and is_equal_approx(hp - c.hp, float(stats.damage) * float(stats.splash_ratio)),
			"광선: 연쇄 폭발이 겹쳐도 언덕의 주변 적은 증폭 없이 한 번만 맞음")
	b.hp = 0.1
	hp = c.hp
	tower._physics_process(float(stats.interval))
	check(not b.is_alive() and hp - c.hp >= float(stats.damage), "연쇄: 앞선 폭발로 쓰러진 적 다음에 있는 생존자에게 남은 직격 배분")
	for node: Node in [a, b, c, tower]:
		if is_instance_valid(node):
			node.free()


func test_tower_craft() -> void:
	var errs := PackedStringArray()
	var mods := TowerCraft.parse_mods("damage*1.5;splash+2;nope*3;range", errs)
	check(mods.size() == 2 and errs.size() == 2, "조립: 보정 표기 해석 + 틀린 조각은 오류로 (%d, %d)" % [mods.size(), errs.size()])
	var hero: Dictionary = GameDB.hero_towers["guardian"]
	var eq := { "base": "base_stone", "body": "body_fire", "weapon": "weapon_cannon", "rune": "rune_blast" }
	var st := TowerCraft.compute(hero, eq, GameDB.tower_parts, GameDB.part_sets)
	var dmg := float(hero["damage"]) * 1.3 * 1.8 * 1.15
	check(is_equal_approx(st["damage"], dmg) and st["attack"] == "splash" and st["element"] == "fire", "조립: 몸체·무기 보정이 곱해지고 공격 방식·속성이 바뀜")
	check(st["set_id"] == "dragon_breath" and is_equal_approx(st["splash"], (1.6 + 1.0) * 1.4), "조립: 화염 몸체 + 대포 = 용의 숨결 조합 보너스")
	check(is_equal_approx(st["range"], float(hero["range"]) + 0.8), "조립: 받침 보정 (사거리 +0.8)")
	eq["weapon"] = "weapon_crossbow"
	check(TowerCraft.compute(hero, eq, GameDB.tower_parts, GameDB.part_sets)["set_id"] == "", "조립: 레시피가 안 맞으면 조합 보너스 없음")
	var want := { 0: [2, false], 1: [1, false], 2: [0, false], 3: [1, true], 4: [2, true], 5: [3, true], 6: [4, false], 7: [3, false] }
	var dirs := [Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, 0), Vector3(-1, 0, -1), Vector3(0, 0, -1), Vector3(1, 0, -1)]
	var ok := true
	for i: int in dirs.size():
		var d := TowerArt.dir_index(dirs[i])
		ok = ok and d == i and TowerArt.DIR_FRAMES[d] == want[i]
	check(ok, "조립 그림: 8방향 — 동·남동·남·남서·서·북서·북·북동 (왼쪽 3방향은 좌우 반전)")
	var lay := TowerArt.layout(Profile.hero_parts("guardian"))
	check(not lay.is_empty() and lay["body"] > 0.0 and lay["weapon"] > lay["body"] and lay["rune"] > lay["body"], "조립 그림: 받침 → 몸체 → 무기 순으로 쌓임 %s" % str(lay))
	for slot: String in TowerCraft.SLOTS:
		for id: String in GameDB.tower_parts:
			if str(GameDB.tower_parts[id]["slot"]) == slot:
				check(TowerArt.texture(id) != null, "조립 그림: 부품 '%s' 그림 있음" % id)
	check(TowerArt.front_texture("body_fire") != null, "조립 그림: 몸체 앞 난간 그림 (무기가 성벽 안에 앉음)")


func test_tower_page() -> void:
	var page := TowerPage.new()
	page.size = Vector2(720, 1040)
	add_child(page)
	await get_tree().process_frame
	await get_tree().process_frame
	page.select_slot("weapon")
	var before: float = page.current_stats()["damage"]
	var target := "weapon_cannon" if Profile.hero_parts(page.hero_id)["weapon"] != "weapon_cannon" else "weapon_crossbow"
	check(page.equip(target) and Profile.hero_parts(page.hero_id)["weapon"] == target, "조합 화면: 부품을 고르면 장착·저장")
	check(not page.equip(target), "조합 화면: 같은 부품을 또 고르면 아무 일 없음")
	await _until_assembled(page)
	check(not page._assembly.is_busy() and not is_equal_approx(page.current_stats()["damage"], before), "조합 화면: 끼워진 뒤 능력치가 바뀜")
	Profile.equip_part(page.hero_id, "body", "body_fire")
	page.select_slot("weapon")
	page.equip("weapon_cannon")
	await _until_assembled(page)
	check(page.combo_text().contains("용의 숨결"), "조합 화면: 레시피가 맞으면 조합 배지 (%s)" % page.combo_text())
	var fx := page._combo_fx
	check(fx._effect.id=="dragon_breath" and fx._flow.visible and fx._dim.visible, "조합 연출: 장착 결과의 조합 ID로 용의 숨결이 켜짐")
	check(fx._ingredients.size()==2 and fx._ingredients[0]==TowerArt.texture("body_fire") and fx._ingredients[1]==TowerArt.texture("weapon_cannon",1),
			"조합 연출: 완성된 조합의 몸체와 무기를 좌우에 표시")
	check(fx.is_playing() and fx._name.contains("용의 숨결") and fx.length() > 1.5 and fx._sparks.size() >= 20,
			"조합 연출: 조합이 완성되면 띠 · 불꽃 연출이 시작됨 (%.1f초, 불꽃 %d개)" % [fx.length(), fx._sparks.size()])
	fx._process(fx._n("wipe_sec") + 0.01)
	var big := fx.name_scale()
	fx._process(fx._n("slam_sec"))
	check(big > 1.5 and is_equal_approx(fx.name_scale(), 1.0), "조합 연출: 조합 이름이 크게 나타나 제자리로 찍힘 (×%.1f → ×1)" % big)
	fx._process(fx.length())
	check(not fx.is_playing(), "조합 연출: 끝나면 스스로 사라짐")
	check(fx._ingredients.is_empty() and fx._sparks.is_empty() and not fx.is_processing() and fx.mouse_filter==Control.MOUSE_FILTER_IGNORE,
			"조합 연출: 끝나면 그림과 효과를 놓고 입력 영역도 제거")
	_check_tower_effects(page)
	check(not Profile.equip_part(page.hero_id, "base", "body_frost"), "조합 화면: 부위가 다른 부품은 거부")
	page.queue_free()
	await get_tree().process_frame
	await test_tower_inventory()
	await preload("res://tests/tower_journal.gd").run(self,check,TEST_PROFILE)


func _check_tower_effects(page: TowerPage) -> void:
	var fx := page._combo_fx
	var marks := {}
	var origin := Vector2(121.,-25.)
	var target := Vector2(165.,173.)
	var bolt := fx._effect._discharge(origin,target,4.,25.,60)
	check(bolt[0]==origin and bolt[-1]==target and bolt==fx._effect._discharge(origin,target,4.,25.,60),"천둥 연사: 매 프레임 같은 시각의 경로와 접점 유지")
	var brush := fx._effect._paint
	brush.reset(1.)
	brush.strike(bolt,13.,1.)
	var valid := brush._points.size()==122 and brush._indices.size()==360 and brush._colors.size()==brush._uv.size()
	for i: int in bolt.size():
		var mid := (brush._points[2*i]+brush._points[2*i+1])*0.5
		valid = valid and mid.is_equal_approx(bolt[i]) and brush._points[2*i].is_finite()
	check(valid and brush._colors[-1].a==0.,"천둥 연사: 양쪽 외곽선은 줄기를 따라 가늘어지고 끝이 사라짐")
	brush.reset(0.)
	for recipe: Dictionary in GameDB.part_sets:
		fx.play(T.t("tower.combo_title"),"?",Vector2(170,145),recipe,recipe.id)
		var effect := fx._effect
		var index := effect._crest
		check(index>=0 and index<ComboFx.MOTIFS.size() and not marks.has(index) and effect.id==recipe.id,"조합마다 전용 문장 한 칸: "+recipe.id)
		check(fx._sigil.visible and fx._runes.get_shader_parameter("glyph")==index and fx._sigil.mouse_filter==Control.MOUSE_FILTER_IGNORE,"기술 문장과 조합 일치, 입력 통과 "+recipe.id)
		marks[index] = true
		if recipe.id=="thunder_volley":
			check(effect.pulse(0.18)>0.99 and effect.pulse(0.41)>0.99 and effect.pulse(0.30)<0.15,"천둥 연사: 좌우 방전 후 문장에 마지막 낙뢰")
		elif recipe.id=="frost_beam":
			check(effect.pulse(0.35)==0. and effect.pulse(0.57)>0.99,"빙결 광선: 결정 성장 뒤 파쇄")
		var style: int = fx._mist.get_shader_parameter("style")
		check(style==index+1 and (style==1)==(recipe.id=="dragon_breath"),"조합마다 배경 안개를 구분하고 용의 숨결에만 화염이 나옴 "+recipe.id)
		fx._process(fx._slam+0.01)
		fx._process(0.65)
		check(effect._sounds.size()==2,"조합 타격음: 큰 프레임 간격에도 한 번에 하나씩 "+recipe.id)
		check(page.go_back() and not fx.is_processing() and effect.id.is_empty() and effect._sounds.is_empty() and not fx._flow.visible and not fx._dim.visible and not fx._sigil.visible,"뒤로 가기: 조합 연출 중단 "+recipe.id)
	fx.play(T.t("tower.combo_title"),"?",Vector2(170,145))
	check(fx._mist.get_shader_parameter("style")==0 and brush._points.is_empty() and brush._indices.is_empty() and not fx._sigil.visible,"조합 초기화: 이전 입자와 속성 잔상 정리")
	fx._process(fx.length()+1.)
	check(not fx.is_playing() and fx._effect._sounds.is_empty(),"조합 건너뛰기: 지난 타격음이 한꺼번에 나오지 않음")


## 보관함: 부품이 수백 개여도 칸은 화면만큼만, 걸러 보기 · 정렬 · 조합 표시, 누르면 비교 판 → 장착
func test_tower_inventory() -> void:
	var saved_parts: Dictionary = GameDB.tower_parts.duplicate()
	var saved_heroes: Dictionary = (Profile.data["heroes"] as Dictionary).duplicate(true)
	var originals: Array = GameDB.tower_parts.keys()
	var rarities: Array[String] = ["common", "rare", "epic", "legend"]
	for i: int in 400:
		var source := str(originals[i % originals.size()])
		var part: Dictionary = (GameDB.tower_parts[source] as Dictionary).duplicate()
		part["id"] = "%s_t%03d" % [source, i]
		part["art"] = source
		part["rarity"] = rarities[i % rarities.size()]
		GameDB.tower_parts[part["id"]] = part
	var started := Time.get_ticks_msec()
	var page := TowerPage.new()
	page.size = Vector2(720, 1040)
	add_child(page)
	await get_tree().process_frame
	await get_tree().process_frame
	Profile.equip_part(page.hero_id, "body", "body_fire")
	Profile.equip_part(page.hero_id, "weapon", "weapon_crossbow")
	page.select_slot("weapon")
	await get_tree().process_frame
	var opened_ms := Time.get_ticks_msec() - started
	var grid := page._grid
	check(grid.item_count() > 100 and grid.live_cells() <= 60 and grid.live_cells() < grid.item_count() and opened_ms < 3000,
			"보관함: 부품 %d개 중 만든 칸은 %d개뿐, 여는 데 %dms" % [grid.item_count(), grid.live_cells(), opened_ms])
	var total := grid.item_count()
	var first := grid.item_ids()[0]
	var second := grid.item_ids()[1]
	check(first == "weapon_crossbow" and page.combo_with(second) != "", "보관함 정렬(추천): 장착 중인 것 → 조합이 되는 것 순 (%s, %s)" % [first, second])
	var held := grid._cells[0]
	held.button_down.emit()
	grid.scroll.scroll_vertical = int(grid.custom_minimum_size.y)
	grid.on_scrolled()
	await get_tree().process_frame
	held.pressed.emit()
	check(not page.is_sheet_open() and held.get_meta("part_id")!=first, "보관함: 스크롤 도중 재사용된 칸은 다른 부품을 열지 않음")
	var last_shown := 0
	for cell: Button in grid._cells:
		if cell.visible:
			last_shown = maxi(last_shown, int(cell.get_meta("index", -1)))
	check(last_shown == total - 1, "보관함: 끝까지 넘기면 마지막 부품이 칸에 들어옴 (%d / %d)" % [last_shown, total - 1])
	page.set_filter("legend", false)
	var only_legend := true
	for item: Dictionary in page.shown_items("weapon"):
		only_legend = only_legend and str(item["rarity"]) == "legend"
	check(only_legend and grid.item_count() < total and grid.item_count() > 0, "보관함 걸러 보기: 전설만 (%d개)" % grid.item_count())
	page.set_filter("", true)
	var only_combo := true
	for id: String in grid.item_ids():
		only_combo = only_combo and page.combo_with(id) != ""
	check(only_combo and grid.item_count() > 0, "보관함 걸러 보기: 지금 몸체와 조합이 되는 무기만 (%d개)" % grid.item_count())
	page.set_filter("", false)
	page.set_sort("rarity")
	check(str(page.shown_items("weapon")[0]["rarity"]) == "legend", "보관함 정렬(등급): 전설부터")
	page.set_sort("recommend")
	grid.picked.emit("weapon_cannon")
	check(page.is_sheet_open() and page.picked_part() == "weapon_cannon" and Profile.hero_parts(page.hero_id)["weapon"] == "weapon_crossbow"
			and page._sheet.combo_label.visible and not page._sheet.equip_button.disabled, "보관함: 칸을 누르면 바로 끼우지 않고 비교 판이 뜸 (완성되는 조합 표시)")
	page._sheet.next_button.pressed.emit()
	check(page.picked_part() != "weapon_cannon" and Profile.hero_parts(page.hero_id).weapon == "weapon_crossbow", "비교창: 다음 부품을 봐도 장착 상태 유지")
	page._sheet.previous.pressed.emit()
	check(page.picked_part() == "weapon_cannon", "비교창: 정렬 순서대로 이전 부품으로 복귀")
	page._sheet.equip_button.pressed.emit()
	check(Profile.hero_parts(page.hero_id)["weapon"] == "weapon_cannon" and not page.is_sheet_open(), "보관함: 비교 판에서 [장착]을 눌러야 끼워짐")
	await _until_assembled(page)
	var keys_ok := true
	for table: Dictionary in [TowerPage.RARITY_KEYS, TowerPage.SLOT_KEYS, TowerPage.ATTACK_KEYS, TowerPage.ELEMENT_KEYS, TowerPage.SORT_KEYS]:
		for key: Variant in table.values():
			keys_ok = keys_ok and T.has(str(key))
	for row: Array in TowerPage.STAT_ROWS:
		keys_ok = keys_ok and T.has(str(row[1]))
	check(keys_ok and TowerPage.part_name("weapon_cannon") != "", "보관함 글자: 등급 · 부위 · 공격 방식 · 속성 · 정렬 · 능력치 이름이 모두 글자 표에 있음")
	var value_label: Label = page._stat_labels["damage"]
	var plate_rect: Rect2 = (page._stat_labels["dps"] as Label).get_parent().get_parent().get_parent().get_global_rect()
	var inside := true
	for key: String in page._stat_labels:
		var text_rect: Rect2 = (page._stat_labels[key] as Label).get_global_rect()
		inside = inside and plate_rect.grow(-TowerPage.PLATE_PAD_Y * 0.6).encloses(text_rect)
	check(inside and value_label.get_theme_font_size("font_size") >= 24 and TowerPage.CAPTION_FONT >= 18 and TowerPage.TAG_FONT >= 18 and TowerPage.CHIP_FONT >= 18,
			"보관함 가독성: 능력치 글자가 판의 테두리 안쪽에 있고, 작은 글자도 18 이상")
	page.set_filter("epic", false)
	var chip_look: StyleBox = (page._chips["epic"] as Button).get_theme_stylebox("normal")
	check(chip_look is StyleBoxTexture, "보관함: 고른 걸러 보기 알약도 테두리 그림 (단색 상자가 아님)")
	page.set_filter("", false)
	var saved_presets: Variant = Profile.data.get("presets", {})
	Profile.data["presets"] = {}
	var set_one := Profile.hero_parts(page.hero_id)
	check(Profile.preset_index(page.hero_id) == 0 and page.select_preset(1) and Profile.preset_index(page.hero_id) == 1
			and Profile.hero_parts(page.hero_id) == set_one, "조립 세트: 빈 세트로 바꾸면 지금 조립으로 시작")
	Profile.equip_part(page.hero_id, "rune", "rune_crit" if set_one["rune"] != "rune_crit" else "rune_blast")
	var set_two := Profile.hero_parts(page.hero_id)
	page.select_preset(0)
	var back := Profile.hero_parts(page.hero_id)
	page.select_preset(1)
	check(back == set_one and Profile.hero_parts(page.hero_id) == set_two and set_one != set_two and not page.select_preset(1),
			"조립 세트: 세트마다 조립이 따로 저장되고, 바꾸면 그 조립으로 돌아옴")
	Profile.equip_part(page.hero_id, "weapon", "weapon_crystal")
	var weak := float(page.stats_with(Profile.hero_parts(page.hero_id))["dps"])
	var changed := page.auto_equip()
	var strong := float(page.stats_with(Profile.hero_parts(page.hero_id))["dps"])
	check(changed > 0 and strong > weak and page.auto_equip() == 0, "추천 장착: 초당 피해가 오르는 쪽으로만 바꾸고(%.1f → %.1f), 더 나아질 게 없으면 그대로" % [weak, strong])
	Profile.data["presets"] = saved_presets
	var copy := ""
	for id: String in GameDB.tower_parts:
		if id.begins_with("weapon_cannon_t"):
			copy = id
	var borrowed := TowerArt.total_height({ "base": "base_oak", "body": "body_fire", "weapon": copy, "rune": "rune_chain" })
	check(copy != "" and borrowed > 0.0 and TowerArt.texture(copy, 0) != null, "부품 그림: art 로 다른 부품의 그림 · 이음점을 빌려 쓴다 (없는 그림 때문에 탑이 사라지지 않음)")
	page.queue_free()
	GameDB.tower_parts = saved_parts
	Profile.data["heroes"] = saved_heroes
	Profile.save_now()
	await get_tree().process_frame


## 조립 연출이 끝날 때까지 (프레임 수가 아니라 실제 시간 — 헤드리스는 프레임이 아주 빠르다)
func _until_assembled(page: TowerPage) -> void:
	var start := Time.get_ticks_msec()
	while page._assembly.is_busy() and Time.get_ticks_msec() - start < 5000:
		await get_tree().process_frame
	await get_tree().process_frame


func test_hero_tower_in_battle() -> void:
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": GameDB.classes.keys()[0] })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	check(battle._hero_defs.has("guardian") and battle._hero_defs["guardian"].get("parts") is Dictionary, "전투: 덱의 히어로 타워가 조립 부품과 함께 들어옴")
	battle._wallet.add(500)
	var spot: Vector2 = GameDB.map_layout.build_spots(Vector2.ZERO, 1, 3.0, 4.0)[0]
	battle._players[0].global_position = Vector3(spot.x, GameDB.map_layout.height_at(spot), spot.y)
	check(battle.request_build("guardian"), "전투: 히어로 타워 설치 (비용 %d)" % int(battle._hero_defs["guardian"]["cost"]))
	var tower: Tower = battle._towers[battle._towers.size() - 1]
	check(tower._craft != null, "전투: 히어로 타워는 조립 그림(TowerArt)으로 섬")
	var m := _dummy_monster(tower.global_position + Vector3(-2.0, 0, 0))
	tower._cd = 0.0
	tower._physics_process(0.01)
	check(tower._craft.facing() == 4, "전투: 무기가 몬스터 쪽(서쪽)을 봄 (%d)" % tower._craft.facing())
	m.on_despawn()
	m.queue_free()
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


func test_weapons() -> void:
	check(GameDB.weapons.size() >= 2, "무기: 무기 표 (%d개)" % GameDB.weapons.size())
	for id: String in GameDB.weapons:
		check(WeaponPage.art(id) != null, "무기: '%s' 그림 있음" % id)
	Profile.select_class("swordsman")
	var page := WeaponPage.new()
	page.size = Vector2(720, 1000)
	add_child(page)
	await get_tree().process_frame
	check(page.card_count() == GameDB.weapons.size(), "무기 탭: 무기가 모두 목록에")
	check(page.viewing() == Profile.worn_weapon(WeaponPage.target()), "무기 탭: 출전 용사가 장착한 무기부터 표시")
	var levels_book: Variant = Profile.data.get("enhance", {}).duplicate(true)
	Profile.data["enhance"] = { "levels": {}, "spent": {} }
	page.refresh()
	var marks := [page.weapon_buttons["royal_blade"].resonance(), page.weapon_buttons["dawn_saber"].resonance(),
			page.weapon_buttons["training_sword"].resonance()]
	page.view("royal_blade")
	var row_of := func(id: String) -> Array: return (page._info._descriptions().filter(func(d: Dictionary) -> bool: return d["id"] == id)[0] as Dictionary)["words"]
	var blade_whirl: Array = row_of.call("whirl")
	Profile.data["enhance"] = { "levels": { "weapon": { "dawn_saber": 3 } }, "spent": {} }
	page.refresh()
	page.view("dawn_saber")
	var saber_wait: Array = row_of.call("second_wind")
	var saber_later: int = page.weapon_buttons["dawn_saber"].resonance()
	Profile.data["enhance"] = { "levels": { "weapon": { "dawn_saber": 3 }, "character": { "swordsman": 3 } }, "spent": {} }
	page.refresh()
	var saber_now: int = page.weapon_buttons["dawn_saber"].resonance()
	var saber_note: Array = row_of.call("second_wind")
	Profile.data["enhance"] = levels_book
	page.refresh()
	check(marks == [2, 1, 0] and saber_later == 1 and saber_now == 2,
			"무기 탭: 출전 용사와 같은 자동 스킬인 무기 카드에 공명 표시 (지금 공명 / 강화하면 / 없음 = %s, 둘 다 +3 → %d)" % [marks, saber_now])
	var twin: Dictionary = GameDB.bal("hero_skills.resonance", {})
	var Words := preload("res://game/app/pages/collection_skill.gd")
	var whirl_row := { "id": "whirl", "def": GameDB.skills["whirl"], "level": 0 }
	var cry_row := { "id": "battle_cry", "def": GameDB.skills["battle_cry"], "level": 0 }
	var cry_plain: Array[String] = Words.lines(cry_row)
	var cry_twin: Array[String] = Words.lines(cry_row, twin)
	check(blade_whirl[1] == T.t("hud.resonance_tag") and blade_whirl[3] == Words.lines(whirl_row, twin)[1] and blade_whirl[3] != Words.lines(whirl_row)[1]
			and saber_wait[1] == T.t("weapon.resonance_wait", [3]) and saber_note[1] == T.t("hud.resonance_tag"),
			"무기 탭: 공명 스킬 줄은 「공명」 딱지 + 공명 수치(%s), 용사 쪽이 잠겼으면 딱지 자리에 '%s'" % [blade_whirl[3], saber_wait[1]])
	check(cry_twin[1] != cry_plain[1] and cry_twin[1].contains(Words._number(float(GameDB.skills["battle_cry"]["duration"]) * float(twin.get("power", 1.0))))
			and cry_twin[1].contains(Words._percent(clampf(float(GameDB.skills["battle_cry"]["value"]), 0.0, 0.8))),
			"스킬 설명: 공명한 광폭 · 둔화는 세기가 아니라 지속 시간이 늘어난 대로 (%s → %s)" % [cry_plain[1], cry_twin[1]])
	var lonely: Array[String] = []
	for cls: String in GameDB.classes:
		var mine := HeroSkills.of(GameDB.classes[cls], Enhance.max_level())
		if not GameDB.weapons.keys().any(func(w: String) -> bool: return not HeroSkills.shared(mine, HeroSkills.of(GameDB.weapons[w], Enhance.max_level())).is_empty()):
			lonely.append(cls)
	var summonable := Gacha.rates("weapon").map(func(r: Dictionary) -> String: return str(r["item"]))
	var ink_line := ["inkpot_wand", "inkcloud_brush"].all(func(w: String) -> bool: return GameDB.weapons.has(w) and summonable.has(w))
	check(lonely.is_empty() and ink_line, "무기: 모든 용사가 공명하는 무기를 하나 이상 가진다 (로웬 = 먹물병 완드 · 먹구름 붓, 없는 용사: %s)" % [lonely])
	var sword := "obsidian_greatsword"
	Profile.equip_weapon("swordsman", "")
	(page.weapon_buttons[sword] as Button).pressed.emit()
	check(page.viewing() == sword and Profile.weapon_of("swordsman") == "", "무기 탭: 카드는 보기만 바꿈")
	var fitted := HeroLoadout.stats("swordsman", sword)
	check(page._info.values["damage"].text == String.num(fitted["damage"], 1), "무기 탭: 장착 후 전투 공격력으로 미리보기")
	var baseline := HeroLoadout.stats("swordsman", Profile.worn_weapon("swordsman"))
	check(page._info.previous["damage"].text == String.num(baseline["damage"], 1), "무기 탭: 선택 전 장착 무기의 공격력도 표시")
	var shown_delta: float = page._info.values["damage"].text.to_float() - page._info.previous["damage"].text.to_float()
	check(is_equal_approx(shown_delta, page._info.changes["damage"].text.to_float()), "무기 탭: 증감량은 양쪽 표시값의 차이와 일치")
	check(page.loadout._face.cost.text == str(Enhance.cost("weapon", sword)), "무기 탭: 무기 등급과 강화 단계에 맞는 가격")
	check(WeaponPage.change_text("swordsman", GameDB.weapons[sword]).contains("공격력"), "무기 탭: 능력치 변화 표시 (%s)" % WeaponPage.change_text("swordsman", GameDB.weapons[sword]).replace("\n", " / "))
	page.equip_button.pressed.emit()
	check(Profile.weapon_of("swordsman") == sword and page.equip_button.text == "해제", "무기 탭: [장착] → 저장되고 버튼이 '해제'")
	check(page._info.changes["damage"].text == "–", "무기 탭: 장착 후 새 비교 기준으로 변경")
	page.view("starlight_staff")
	check(page._info.changes["attack_interval"].text.begins_with("-") and page._info.changes["attack_interval"].get_theme_color("font_color") == page._info.UP,
			"무기 탭: 공격 간격이 줄면 이득으로 표시")
	page._return.pressed.emit()
	check(page.viewing() == sword, "무기 탭: 용사를 누르면 장착한 무기로 돌아옴")
	check(Profile.equip_weapon("mage", sword) and Profile.worn_weapon("mage") == sword and HeroLook.worn("mage", sword) == GameDB.starter_weapon("mage"),
			"무기: 어느 용사에게나 장착 (마법사에게 대검 — 능력치만, 그림은 마법사의 기본 무기)")
	Profile.equip_weapon("mage", "")
	page.queue_free()
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var base_dmg := float(GameDB.classes["swordsman"]["attack"]["damage"])
	var hero: Player = battle._players[0]
	var want := float(HeroLoadout.stats("swordsman", sword)["damage"])
	check(hero.stats["damage"] > base_dmg * 1.3 and is_equal_approx(hero.stats["damage"], want),
			"무기: 전투에서 검사에게 흑요석 대검 공격력 + 패시브가 붙음 (%.1f, 화면 계산 %.1f)" % [hero.stats["damage"], want])
	get_tree().paused = false
	battle.queue_free()
	Profile.equip_weapon("swordsman", "")
	await get_tree().process_frame



## 무기 착용 계산 (docs/DESIGN_HERO_EQUIP.md 5장): 무작위 리그·무기·각도·반전 수백 번
func prop_equip_pose() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412
	var frame := Vector2(488, 420)
	var bad := PackedStringArray()
	for i: int in 400:
		var held := { "size": [rng.randf_range(60, 260), rng.randf_range(300, 700)], "tip_y": 0, "end_y": 0, "grip": [0, 0] }
		var size := EquipPose.vec(held["size"], Vector2.ONE)
		held["tip_y"] = rng.randf_range(0, 20)
		held["end_y"] = size.y - rng.randf_range(0, 20)
		held["grip"] = [size.x * rng.randf_range(0.4, 0.6), rng.randf_range(float(held["tip_y"]) + 10, float(held["end_y"]) - 5)]
		var rig := { "main": [rng.randf_range(0, frame.x), rng.randf_range(0, frame.y)], "deg": rng.randf_range(-180, 180),
				"layer": "back" if rng.randf() < 0.3 else "front", "tail": "back" if rng.randf() < 0.5 else "front" }
		var s := rng.randf_range(0.1, 0.8)
		var fist := rng.randf_range(0, 60)
		var a := EquipPose.solve(rig, fist, held, s, frame, false)
		var b := EquipPose.solve(rig, fist, held, s, frame, true)
		var grip := EquipPose.vec(held["grip"], Vector2.ZERO)
		var want := (grip.y - float(held["tip_y"])) * s
		if absf((a["tip"] as Vector2).distance_to(a["grip"]) - want) > 0.01:
			bad.append("길이 %d" % i)
		var mirrored := Vector2(frame.x - (a["tip"] as Vector2).x, (a["tip"] as Vector2).y)
		if (b["tip"] as Vector2).distance_to(mirrored) > 0.01 or not is_equal_approx(float(b["deg"]), -float(a["deg"])):
			bad.append("반전 %d" % i)
		var total := 0.0
		for piece: Dictionary in a["pieces"]:
			total += (piece["region"] as Rect2).size.y
			var behind: bool = piece["part"] == "grip" or (piece["part"] == "head" and rig["layer"] == "back") or (piece["part"] == "tail" and rig["tail"] == "back")
			if bool(piece["behind"]) != behind:
				bad.append("층 %d %s" % [i, piece["part"]])
		if absf(total - size.y) > 0.01:
			bad.append("토막 합 %d (%.1f / %.1f)" % [i, total, size.y])
	check(bad.is_empty(), "착용 계산: 길이 불변 · 좌우 반전 대칭 · 세 토막이 무기 전체 · 손잡이는 늘 몸 뒤 · 머리/꼬리 층 (400회) %s" % str(bad.slice(0, 5)))
	var asymmetric := { "portrait_weapon": "test", "size": [80, 120], "grip": [12, 20], "tip": [68, 96] }
	var left_key := { "main": [82, 170], "deg": 45.0, "weapon_flip": true }
	var direct := EquipPose.solve(left_key, 16, asymmetric, 1, frame, false)
	var fallback := EquipPose.solve(left_key, 16, asymmetric, 1, frame, true)
	check(direct["flip"] and not fallback["flip"] and direct["grip"] == Vector2(82, 170)
			and (fallback["tip"] as Vector2).is_equal_approx(Vector2(frame.x - direct["tip"].x, direct["tip"].y)),
			"착용 계산: 왼쪽 전용 그림과 몸 전체 대체 반전에서 손과 끝점 유지")
	var wrap_keys := { "anchors": {}, "frames": {
			"1": { "main": [12, 30], "deg": 175.0 }, "2": { "main": [12, 30], "deg": -175.0 } } }
	check(is_equal_approx(absf(EquipPose.frame_at(wrap_keys, [1, 2], 0, 0.5)["deg"]), 180.0),
			"착용 계산: 각도 경계를 지날 때 손목이 한 바퀴 돌지 않음")
	var up := EquipPose.solve({ "main": [200, 200], "deg": 0.0 }, 20.0, { "size": [100, 400], "grip": [50, 300], "tip_y": 0, "end_y": 400 }, 0.5, Vector2(400, 400), false)
	check((up["tip"] as Vector2).is_equal_approx(Vector2(200, 50)), "착용 계산: 0도 = 끝이 손 바로 위 (%s)" % str(up["tip"]))
	var right := EquipPose.solve({ "main": [200, 200], "deg": 90.0 }, 20.0, { "size": [100, 400], "grip": [50, 300], "tip_y": 0, "end_y": 400 }, 0.5, Vector2(400, 400), false)
	check((right["tip"] as Vector2).is_equal_approx(Vector2(350, 200)), "착용 계산: 90도 = 끝이 오른쪽 (시계 방향 +) (%s)" % str(right["tip"]))
	check(EquipPose.solve({}, 20.0, { "size": [1, 1] }, 0.5, frame, false).is_empty(), "착용 계산: 그 프레임 리그가 없으면 무기를 그리지 않음 (빈 결과)")
	var head_meta := { "size": [200, 180], "anchor": [100, 170] }
	var still := EquipPose.head_place({ "variant": "neutral", "main": [300, 250], "deg": 0.0, "scale": 1.0 }, head_meta, Vector2(600, 580), false)
	check((still["center"] as Vector2).is_equal_approx(Vector2(300, 170)), "얼굴 겹: 기울기 0 · 크기 1 이면 목 자리에서 그림 가운데가 그대로 (%s)" % str(still.get("center")))
	var tilt := { "variant": "shout", "main": [300, 250], "deg": 12.0, "scale": 0.95 }
	var r := EquipPose.head_place(tilt, head_meta, Vector2(600, 580), false)
	var l := EquipPose.head_place(tilt, head_meta, Vector2(600, 580), true)
	check((l["center"] as Vector2).is_equal_approx(Vector2(600.0 - (r["center"] as Vector2).x, (r["center"] as Vector2).y)) and is_equal_approx(float(l["deg"]), -float(r["deg"])),
			"얼굴 겹: 좌우 반전 대칭 (자리 · 기울기)")
	check(EquipPose.head_place({}, head_meta, Vector2(600, 580), false).is_empty(), "얼굴 겹: 그 프레임 머리 자리가 없으면 그리지 않음")
	var grip_piece := { "part": "grip", "behind": true }
	var plain := { "head": { "variant": "neutral" } }
	var raised := { "head": { "variant": "focus", "over": "frame_09_over.png", "fist_over": true } }
	check(EquipPose.layer_of(grip_piece, plain) < 0.0 and EquipPose.layer_of(grip_piece, {}) < 0.0, "겹: 손잡이는 보통 몸 뒤")
	var lifted := EquipPose.layer_of(grip_piece, raised)
	check(lifted > EquipPose.LAYER_HEAD and lifted < EquipPose.LAYER_OVER, "겹: 주먹이 머리 위 덮개 안이면 손잡이는 머리 위 · 덮개 아래 (주먹 구멍으로 손잡이가 보인다)")
	var order := [EquipPose.LAYER_GLOW, EquipPose.LAYER_BACK, EquipPose.LAYER_GRIP, 0.0, EquipPose.LAYER_TRAIL, EquipPose.LAYER_HEAD, EquipPose.LAYER_GRIP_OVER, EquipPose.LAYER_OVER, EquipPose.LAYER_FRONT]
	var rising := true
	for k: int in range(1, order.size()):
		rising = rising and float(order[k]) > float(order[k - 1])
	check(rising and EquipPose.layer_of({ "part": "head", "behind": false }, raised) == EquipPose.LAYER_FRONT and EquipPose.layer_of({ "part": "tail", "behind": true }, raised) == EquipPose.LAYER_BACK,
			"겹: 빛 < 무기 뒤 < 손잡이 < 몸 < 궤적 < 머리 < (덮개 안 손잡이) < 덮개 < 무기 앞")
	var mono := true
	for kind: String in EquipPose.EASES:
		var prev := -1.0
		for k: int in 21:
			var v := EquipPose.ease_t(kind, k / 20.0)
			mono = mono and v >= prev - 1e-6
			prev = v
	check(mono, "착용 계산: 휘두르기 곡선은 모두 단조 증가")
	var held_len := { "tip_y": 10, "end_y": 610 }
	var len_px := EquipPose.scale_of(held_len, { "length": 0.5 }, { "scale": 1.2 }, 420.0, 0.9) * 600.0
	var capped := EquipPose.scale_of(held_len, { "length": 0.8 }, { "scale": 2.0 }, 420.0, 0.9) * 600.0
	check(is_equal_approx(len_px, 420.0 * 0.6) and is_equal_approx(capped, 420.0 * 0.9), "착용 계산: 길이 = 몸 높이 × 종류 × 무기 배율, 상한 max_length")


## 겉모습 고르기 · 기본 무기 (docs/DESIGN_HERO_EQUIP.md 4·6장)
func test_hero_look() -> void:
	var schema: Dictionary = JsonIO.read("res://data/schema.json")["data"]
	var order: Array = (schema["tables"] as Dictionary).keys()
	var type_col: Dictionary = schema["tables"]["weapons"]["columns"]["type"]
	check(type_col.get("type") == "ref" and type_col.get("table") == "weapon_types" and order.find("weapon_types") < order.find("weapons"),
			"무기 데이터: 무기 종류는 weapon_types 참조 (없는 종류는 빌드 실패)")
	for cls: String in GameDB.classes:
		var starter := GameDB.starter_weapon(cls)
		check(starter != "" and str(GameDB.weapons[starter]["class"]) == cls, "무기 데이터: '%s' 기본 무기 '%s'" % [cls, starter])
		check(GameDB.weapon_types.has(str(GameDB.weapons[starter]["type"])), "무기 데이터: '%s' 기본 무기 종류가 표에 있음" % cls)
		check(HeroLook.worn(cls, "") == starter and HeroLook.worn(cls, "no_such") == starter, "겉모습: 안 꼈거나 없는 무기 → 기본 무기 (%s)" % cls)
	check(HeroLook.worn("swordsman", "obsidian_greatsword") == GameDB.starter_weapon("swordsman"), "겉모습: 다른 무기를 껴도 그림은 늘 기본 무기 (무기는 능력치만)")
	Profile.equip_weapon("swordsman", "obsidian_greatsword")
	check(Profile.equip_weapon("swordsman", GameDB.starter_weapon("swordsman")) and Profile.weapon_of("swordsman") == ""
			and Profile.worn_weapon("swordsman") == GameDB.starter_weapon("swordsman"), "프로필: 기본 무기 장착 = 해제 (저장은 빈 값, 손에는 기본 무기)")
	for cls: String in GameDB.classes:
		check(HeroLook.portrait(cls) != null, "겉모습: '%s' 카드 초상" % cls)
	for cls: String in ["swordsman", "mage"]:
		var look := HeroLook.resolve(cls, "")
		check(str(look.get("body", "")) == cls + "_body" and not (look["held"] as Dictionary).is_empty() and not (look["type"] as Dictionary).is_empty(),
				"겉모습: '%s' 몸 · 얼굴 · 무기 세 겹 (%s)" % [cls, look.get("weapon_id", "")])
		if look.is_empty():
			continue
		var frames := SpriteVisual.frames_of(cls + "_body")
		var rig_frames: Dictionary = (look["rig"] as Dictionary).get("frames", {})
		var heads: Dictionary = (look["rig"] as Dictionary).get("heads", {})
		var keep_head: Array = frames["keep_head"]
		var missing := PackedStringArray()
		for anim: String in frames["indices"]:
			for n: int in frames["indices"][anim]:
				var f: Dictionary = rig_frames.get(str(n), {})
				var head_ok := keep_head.has(float(n)) or keep_head.has(n) or heads.has(str((f.get("head", {}) as Dictionary).get("variant", "")))
				if not f.has("main") or not head_ok:
					missing.append("%s:%d" % [anim, n])
		check(missing.is_empty() and not heads.is_empty(), "겉모습: '%s' 모든 프레임의 손 위치와 얼굴 겹 또는 전신 그림 확인 %s" % [cls, str(missing)])
	check(HeroLook.resolve("no_such_hero", "").is_empty(), "겉모습: 몸 세트가 없는 용사는 빈 사전 (옛 무장 그림으로 대신하지 않음)")


## 주먹 범위: 그 프레임에서 잰 주먹 범위(rig frames.N.fist = [끝 쪽, 손잡이 끝 쪽])만큼만 손잡이를 몸 뒤로 — 구멍이 주먹 한가운데가 아니어도 주먹 밑에서만 가린다
func test_fist_span() -> void:
	var held := { "size": [100, 600], "grip": [50.0, 400.0], "tip_y": 10, "end_y": 590 }
	var plain := EquipPose.solve({ "main": [300, 300], "deg": 0.0 }, 40.0, held, 0.5, Vector2(600, 580), false)
	var spanned := EquipPose.solve({ "main": [300, 300], "deg": 0.0, "fist": [6.0, 24.0] }, 40.0, held, 0.5, Vector2(600, 580), false)
	var grip_of := func(pose: Dictionary) -> Rect2:
		for piece: Dictionary in pose["pieces"]:
			if str(piece["part"]) == "grip":
				return piece["region"]
		return Rect2()
	var a: Rect2 = grip_of.call(plain)
	var b: Rect2 = grip_of.call(spanned)
	check(is_equal_approx(a.position.y, 360.0) and is_equal_approx(a.size.y, 80.0), "주먹 범위: 프레임 값이 없으면 기본 주먹 길이를 손잡이 가운데에서 절반씩 (%s)" % str(a))
	check(is_equal_approx(b.position.y, 388.0) and is_equal_approx(b.size.y, 60.0), "주먹 범위: 프레임에서 잰 범위 [끝 쪽 6, 손잡이 끝 쪽 24]px 만큼만 몸 뒤로 (%s)" % str(b))
	check((spanned["grip"] as Vector2).is_equal_approx(Vector2(300, 300)), "주먹 범위: 손 자리(주먹 구멍)는 그대로 손잡이 가운데")


## 이야기: 스테이지는 앞에서부터 열리고, 깨면 별 · 첫 클리어 보상 · 다음 스테이지, 별을 모으면 상자. 로비 지도는 깬 스테이지의 연출을 보여 준다
func test_story() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["story"] = { "stars": {}, "stage": "" }
	Profile.data["paid"] = []
	var ids := GameDB.stage_ids()
	check(ids.size() >= 5 and GameDB.stage_code(ids[0]) == "1-1" and GameDB.next_stage(ids[0]) == ids[1] and GameDB.next_stage(ids.back()) == "",
			"이야기 데이터: 스테이지 %d개가 챕터 · 순서대로 (첫 번호 %s)" % [ids.size(), GameDB.stage_code(ids[0])])
	check(Profile.current_stage() == ids[0] and Profile.stage_open(ids[0]) and not Profile.stage_open(ids[1]) and not Profile.select_stage(ids[1]),
			"이야기 진행: 처음에는 첫 스테이지만 열려 있고 닫힌 스테이지는 고를 수 없음")
	var coins := Profile.currency("coins")
	var lost := Profile.record_stage(ids[0], false, 3)
	check(int(lost["stars"]) == 0 and Profile.stage_stars(ids[0]) == 0 and Profile.currency("coins") == coins, "이야기 진행: 지면 별도 보상도 없음")
	var won := Profile.record_stage(ids[0], true, 2)
	var reward := int(GameDB.stages[ids[0]]["reward"])
	check(bool(won["first_clear"]) and int(won["reward"]) == reward and Profile.currency("coins") == coins + reward and won["next"] == ids[1]
			and Profile.stage_open(ids[1]) and Profile.current_stage() == ids[1], "이야기 진행: 처음 깨면 보상 코인 + 다음 스테이지가 열리고 거기로 넘어감")
	var again := Profile.record_stage(ids[0], true, 1)
	check(not bool(again["first_clear"]) and int(again["reward"]) == 0 and Profile.stage_stars(ids[0]) == 2 and Profile.currency("coins") == coins + reward,
			"이야기 진행: 다시 깨면 보상은 없고 별은 낮아지지 않음")
	check(Battle.stars_for(0.2) == 1 and Battle.stars_for(0.6) == 2 and Battle.stars_for(1.0) == 3, "이야기 별: 마법진 체력이 많이 남을수록 별 1 → 3")
	check(BattlePage.threat_pips(1.0) == 1 and BattlePage.threat_pips(BattlePage.PIP_FULL_HP) == BattlePage.PIPS and BattlePage.threat_pips(1.6) > 1, "이야기 화면: 체력 배수가 클수록 위협 칸이 많음")
	var chapter := str(GameDB.stages[ids[0]]["chapter"])
	check(Profile.claim_chest(chapter, 0) == 0, "별 상자: 별이 모자라면 못 받음")
	for id: String in GameDB.stage_ids(chapter):
		Profile.record_stage(id, true, 3)
	var chest_coins := Profile.claim_chest(chapter, 0)
	check(chest_coins > 0 and Profile.claim_chest(chapter, 0) == 0 and Profile.chest_claimed(chapter, 0), "별 상자: 별을 모으면 한 번만 받음 (+%d)" % chest_coins)
	Profile.data["story"] = { "stars": {}, "stage": "" }
	Profile.record_stage(ids[0], true, 3)
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "cleared": ids[0] })
	add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	var page: BattlePage = lobby._battle_page
	var world: StageMap = page.stage_map
	check(page.stage_id == ids[1] and page.start_button.text.contains(GameDB.stage_code(ids[1])) and world.is_celebrating(),
			"이야기 화면: 깨고 돌아오면 다음 스테이지가 골라지고 지도 연출이 시작됨")
	check(world.state_of(ids[0]) == "open" and world.shown_stars(ids[0]) == 0 and world.state_of(ids[1]) == "locked",
			"지도 연출: 도장이 찍히기 전에는 아직 안 깬 모습, 다음 마디는 잠긴 모습")
	world._process(world._phase_end(1) - 0.01)
	check(world.state_of(ids[0]) == "clear" and world.shown_stars(ids[0]) >= 2 and world.state_of(ids[1]) == "locked", "지도 연출: 도장 뒤에 별이 차례로 뜸")
	world._process(world._phase_end(4))
	check(not world.is_celebrating() and world.state_of(ids[1]) == "open" and world.shown_stars(ids[0]) == 3, "지도 연출: 끝나면 다음 마디가 열린 모습")
	page.select_stage(ids[0])
	check(page.stage_id == ids[0] and Profile.current_stage() == ids[0], "이야기 화면: 깬 스테이지를 다시 고르면 그 스테이지로 출전")
	page._step_chapter(1)
	check(page.start_button.disabled and not world.chapter_open, "이야기 화면: 닫힌 챕터는 예고만 (출전 못 함)")
	lobby.queue_free()
	var spawner := WaveSpawner.new()
	add_child(spawner)
	spawner.setup([{ "start": 0.0, "end": 100.0, "monster": "slime", "interval": 2.0, "count": 1, "gate": "north" }], {}, GameDB.map_layout, 10, 0.0, 300.0, {})
	spawner.set_stage(2.0, 2.0)
	check(spawner.spawn_health("goblin", 0.0) == 2.0, "전장: 이야기 규칙 미지정 시 원래 배수")
	spawner.set_stage(2.0, 2.0, GameDB.bal("story_pressure", {}))
	for id: String in ["forest_10", "pass_9", "pass_10", "pass_5"]:
		var first_hunt: Dictionary = GameDB.stage_waves(id).filter(func(w: Dictionary) -> bool: return w.monster == "goblin")[0]
		var gap := float(first_hunt.interval) / 2.0
		var begin := spawner.interval_at(first_hunt, first_hunt.start)
		var middle := spawner.interval_at(first_hunt, first_hunt.start + 30.0)
		var end := spawner.interval_at(first_hunt, first_hunt.start + 60.0)
		check(is_equal_approx(end, gap) and (is_equal_approx(begin, end) if id == "pass_5" else begin > middle and middle > end),
				"전장 %s: 첫 추격대의 간격은 지정된 전장만 완만하게 줄어듦" % id)
	check(spawner.spawn_health("slime", 0.0) > 1.0 and spawner.spawn_health("goblin", 0.0) < spawner.spawn_health("goblin", 90.0)
			and spawner.spawn_health("goblin", 150.0) == 2.0 and spawner.spawn_health("orc_elite", 90.0) == 2.0
			and spawner.spawn_health("golem_boss", 240.0) == 2.0, "전장: 일반병은 점진 강화, 정예와 골렘은 원래 체력 유지")
	for id: String in ["forest_5", "pass_5"]:
		var late: Array = GameDB.stage_waves(id).filter(func(w: Dictionary) -> bool: return w.get("label", "") in ["wave.swarm", "wave.final"])
		check(late.size() == 2 and late.all(func(w: Dictionary) -> bool: return w.get("rate", 1.0) < 1.0 and w.get("hp", 1.0) > 1.0)
				and GameDB.waves.all(func(w: Dictionary) -> bool: return not w.has("rate")), "전장 %s: 이야기 대군만 간격·체력 분산" % id)
	spawner.update(0.0)
	check(is_equal_approx(float(spawner._entries[0]["_next"]), 1.0) and is_equal_approx(spawner._hp_mul, 2.0), "스테이지 난이도: 등장 빠르기 2배면 다음 등장까지 절반")
	spawner.queue_free()
	Profile.data = saved
	Profile.save_now()
	await get_tree().process_frame


## 글로벌 운영 뼈대: 글자는 표에서 언어별로, 언어를 바꾸면 화면 글자가 바뀌고, 설정은 저장된다
func test_texts_and_settings() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var codes := GameDB.locales()
	check(codes.size() >= 2 and "ko" in codes and "en" in codes, "언어: 지원 언어 목록 %s" % str(codes))
	var rows: Dictionary = GameDB._read_dict(GameDB.GENERATED_DIR + "texts.json")
	var holes := PackedStringArray()
	for key: String in rows:
		var first := str(rows[key][codes[0]])
		for code: String in codes:
			var text := str((rows[key] as Dictionary).get(code, ""))
			if text != "" and (text.count("%s") != first.count("%s") or text.count("%d") != first.count("%d")):
				holes.append("%s[%s]" % [key, code])
	check(rows.size() > 40 and holes.is_empty(), "글자 표: %d개 키의 값 자리 수가 언어마다 같음 %s" % [rows.size(), str(holes)])
	var patched := GameDB.text_in({ "key": "k", "ko": "가", "en": "A", "ja": "" }, "ja", codes) == "A" \
			and GameDB.text_in({ "key": "k", "ko": "가", "en": "", "ja": "" }, "ja", codes) == "가" and GameDB.text_in({ "key": "k" }, "ja", codes) == "k"
	check(patched, "글자 표 예외: 빈 칸은 영어 → 한국어 → 키 순으로 대신")
	var errors_before := GameLog.error_count
	var unsafe := T.t("story.start", [])
	var wrong := T.t("story.start", ["1-1", "남는 값"])
	check(unsafe.contains("%s") and wrong.contains("%s") and GameLog.error_count == errors_before + 1,
			"글자 표 예외: 값 개수가 안 맞으면 멈추지 않고 값을 끼우지 않은 글을 보여 주며 오류를 남김")
	GameLog.error_count = errors_before
	for code: String in codes:
		var font := UiTheme.font_for(code)
		var sample := str((rows["chapter.forest.synopsis"] as Dictionary).get(code, ""))
		var lost := 0
		for i: int in sample.length():
			if sample[i] != " " and not font.has_char(sample.unicode_at(i)):
				lost += 1
		check(font != null and lost == 0 and sample != "", "글꼴: %s 줄거리의 모든 글자가 그 언어 글꼴 묶음에 있음 (없는 글자 %d)" % [code, lost])
	var first_stage := GameDB.stage_ids()[0]
	Profile.set_setting("language", "ko")
	var ko_start := T.t("story.start", ["1-1"])
	var ko_name := T.data("stage", first_stage, "name", "")
	Profile.set_setting("language", "en")
	check(Profile.language() == "en" and T.t("story.start", ["1-1"]) != ko_start and T.t("story.start", ["1-1"]).contains("1-1")
			and T.data("stage", first_stage, "name", "") != ko_name, "언어: 영어로 바꾸면 화면 글자 · 스테이지 이름이 영어 (%s)" % T.t("story.start", ["1-1"]))
	check(T.data("stage", "nope", "name", "원래 값") == "원래 값", "글자 표: 표에 없는 데이터 글자는 원래 값으로")
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	add_child(lobby)
	await get_tree().process_frame
	check(lobby._battle_page.start_button.text == T.t("story.start", [GameDB.stage_code(lobby._battle_page.stage_id)])
			and lobby._progress_label.text == Lobby.badge_text(), "언어: 영어 로비의 출전 단추 '%s', 상단 진행 '%s'" % [lobby._battle_page.start_button.text, lobby._progress_label.text])
	var chips_fit := true
	var worst := ""
	for amount: int in [0, 9999, 61600, 999900, 12345678, 999999999]:
		var text := Lobby._short_number(amount)
		for row: HBoxContainer in lobby._chip_rows:
			var number: Label = row.get_child(1)
			number.text = text
			var need := number.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, number.get_theme_font_size("font_size")).x
			var room := row.size.x - (row.get_child(0) as Control).size.x - (row.get_child(2) as Control).size.x - 8.0
			if need > room or row.size.x > (row.get_parent() as Control).size.x - Lobby.CHIP_PAD_X * 2.0 + 0.5:
				chips_fit = false
				worst = "%s (필요 %.0f / 자리 %.0f)" % [text, need, room]
	check(chips_fit and lobby._chip_rows.size() == 2, "상단 재화 칩: 0 ~ 10억까지 숫자 · 아이콘 · + 가 테두리 안쪽에 들어감 %s" % worst)
	lobby.queue_free()
	Profile.set_setting("language", "")
	check(Profile.language() in codes, "언어: 안 골랐으면 기기 언어(지원할 때) 또는 영어")
	Profile.set_setting("language", TEST_LANGUAGE)
	Profile.set_setting("fps", "30")
	check(Engine.max_fps == FrameRate.SAVER, "설정: 화면 프레임 30 을 고르면 %d프레임 제한" % FrameRate.SAVER)
	Profile.set_setting("fps", "40")
	check(Engine.max_fps == 40, "설정: 화면 프레임 40 을 고르면 40프레임 제한")
	Profile.set_setting("fps", FrameRate.AUTO)
	var old_save := { "smooth_fps": false, "fps": "auto" }
	FrameRate.carry_old(old_save)
	var odd := { "fps": "75" }
	FrameRate.carry_old(odd)
	check(old_save == { "fps": "30" } and odd == { "fps": "auto" }, "설정: 예전 세이브의 부드러운 화면 끔 → 30, 모르는 값 → 자동")
	Profile.data["story"] = { "stars": { first_stage: 3 }, "stage": "" }
	Profile.reset_story()
	check(Profile.stage_stars(first_stage) == 0 and Engine.max_fps == FrameRate.SMOOTH, "설정: 이야기 진행 초기화는 별을 지움 (재화 · 장비는 그대로)")
	Profile.data["paid"] = []
	var first_pay := int(Profile.record_stage(first_stage, true, 3)["reward"])
	Profile.reset_story()
	var second := Profile.record_stage(first_stage, true, 3)
	check(first_pay > 0 and int(second["reward"]) == 0 and bool(second["first_clear"]) and Profile.stage_stars(first_stage) == 3,
			"설정: 초기화하고 다시 깨도 첫 클리어 보상은 한 번만 (%d → %d)" % [first_pay, int(second["reward"])])
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()
	await get_tree().process_frame


## 이야기 화면 배치: 언어 · 스테이지 · 줄거리 보기 · 챕터를 바꿔도 지도 · 카드 · 출전 단추 자리가 움직이지 않고, 글은 칸 안에 들어간다
func test_story_layout_stable() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["story"] = { "stars": {}, "stage": "" }
	for id: String in GameDB.stage_ids():
		Profile.record_stage(id, true, 2)
	var seen: Dictionary = {}
	var moved := PackedStringArray()
	var cramped := PackedStringArray()
	for code: String in GameDB.locales():
		Profile.set_setting("language", code)
		var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
		add_child(lobby)
		await get_tree().process_frame
		await get_tree().process_frame
		var page: BattlePage = lobby._battle_page
		var steps: Array[Callable] = []
		for chapter: String in GameDB.chapter_ids():
			steps.append(page.show_chapter.bind(chapter))
			for id: String in GameDB.stage_ids(chapter):
				steps.append(page.select_stage.bind(id))
			if not GameDB.stage_ids(chapter).is_empty():
				steps.append(func() -> void: page._story_button.pressed.emit())
		steps.append(page.show_chapter.bind("forest"))
		for i: int in steps.size():
			steps[i].call()
			for frame: int in 3:
				await get_tree().process_frame
				var rects := { "지도": page.stage_map.scroll.get_global_rect(), "시나리오 카드": page._card.get_global_rect(),
						"출전 단추": page.start_button.get_global_rect(), "별 막대": page._track.get_global_rect(), "머리": page._head_box.get_global_rect() }
				for part: String in rects:
					if not seen.has(part):
						seen[part] = rects[part]
					elif not (seen[part] as Rect2).is_equal_approx(rects[part]):
						moved.append("%s[%s #%d] %s → %s" % [part, code, i, str(seen[part]), str(rects[part])])
			var need := BattlePage.text_need(page._stage_text, true)
			var title_w := BattlePage.text_need(page._title, false)
			if need > page._text_box.size.y + 0.5 or title_w > page._title_room() + 0.5:
				cramped.append("%s #%d (글 %.0f / 칸 %.0f, 제목 %.0f / %.0f)" % [code, i, need, page._text_box.size.y, title_w, page._title_room()])
		## 지도 양옆의 단추가 짧은 화면에서 출전을 하단 탭 뒤로 밀어내지 않는다.
		for height: int in [960, 1080, 1280, 1560]:
			lobby.size = Vector2(720, height)
			for frame: int in 3:
				await get_tree().process_frame
			var host := lobby._page_host.get_global_rect()
			var inside := host.encloses(page.start_button.get_global_rect())
			var occupied := [page.stage_map.scroll.get_global_rect(), page._card.get_global_rect(), page._track.get_global_rect()]
			for id: String in BattlePage.SIDE_LEFT + BattlePage.SIDE_RIGHT:
				var b: Button = page.side_buttons[id]
				var hit := b.get_global_rect()
				inside = inside and host.encloses(hit) and hit.size.y >= 72 and b.accessibility_name == T.t("side." + id)
				for other: Rect2 in occupied:
					inside = inside and not hit.intersects(other)
				occupied.append(hit)
			check(inside, "이야기 화면 %s 720×%d: 바로 가기 8개와 출전 단추가 겹치거나 잘리지 않음" % [code, height])
		lobby.queue_free()
		await get_tree().process_frame
	check(moved.is_empty(), "이야기 화면 배치: 언어 · 스테이지 · 줄거리 · 챕터를 바꿔도 자리가 그대로 %s" % str(moved.slice(0, 3)))
	check(cramped.is_empty(), "이야기 화면 배치: 줄거리 글 · 챕터 이름이 칸 안에 들어감 %s" % str(cramped.slice(0, 3)))
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()
	await get_tree().process_frame


## 눌림 연출: 로비의 단추는 누르면 작아지고 떼면 튀었다 제자리로, 누른 자리에서 탭 이펙트가 한 번 터졌다 사라진다. 코인 아이콘은 프레임으로 돈다
func test_click_fx() -> void:
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	var fx := lobby.click_fx
	var button := lobby._battle_page.start_button
	var hooked := button.has_meta("click_fx")
	var late := Button.new()
	lobby.add_child(late)
	check(fx != null and hooked and late.has_meta("click_fx"), "눌림 연출: 로비의 단추에 저절로 붙음 (나중에 생긴 단추도)")
	button.button_down.emit()
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 120:
		await get_tree().process_frame
	var pressed_scale := button.scale.x
	var bursts := fx.live_bursts()
	button.button_up.emit()
	started = Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 700:
		await get_tree().process_frame
	check(pressed_scale < 0.97 and bursts == 1 and is_equal_approx(button.scale.x, 1.0) and fx.live_bursts() == 0,
			"눌림 연출: 누르면 작아지고(×%.2f) 이펙트가 하나 터짐 → 떼면 제자리로, 이펙트는 사라짐" % pressed_scale)
	var coin := IconView.create("coin", 30.0)
	check(coin.spin_frames() == 0 or coin.spin_frames() >= 6, "돌아가는 아이콘: 코인 프레임 %d장 (없으면 멈춘 그림)" % coin.spin_frames())
	coin.free()
	late.queue_free()
	lobby.queue_free()
	await get_tree().process_frame


## 방향 그림: 그 방향을 직접 그린 그림이 먼저, 없으면 반대쪽을 뒤집어 (뒤집으면 무기 든 손이 바뀐다). 대기 · 달리기 같은 규칙
func test_idle_directions() -> void:
	var cases := [[Vector2(1, 0), "right", "right", false], [Vector2(1, 1), "", "", false], [Vector2(0, 1), "down", "down", false],
			[Vector2(-1, 1), "down_left", "", true], [Vector2(-1, 0), "left", "right", true],
			[Vector2(-1, -1), "up_left", "up_right", true], [Vector2(0, -1), "up", "up", false],
			[Vector2(1, -1), "up_right", "up_right", false], [Vector2(0.95, 0.3), "right", "right", false]]
	for base: String in ["idle", "run", "attack"]:
		var ok := true
		for c: Array in cases:
			var d := HeroRig.dir_anims(StringName(base), c[0])
			var want := StringName(base if str(c[1]) == "" else "%s_%s" % [base, c[1]])
			var want_alt := StringName(base if str(c[2]) == "" else "%s_%s" % [base, c[2]])
			ok = ok and d["anim"] == want and not bool(d["flip"]) and d["alt"] == want_alt and bool(d["alt_flip"]) == bool(c[3])
		check(ok, "방향 그림(%s): 8방향 → 직접 그린 그림 먼저, 없으면 반대쪽 뒤집기 (아래 · 위는 안 뒤집음)" % base)
	check(HeroRig._same_motion(&"run", &"run_up_right") and HeroRig._same_motion(&"idle_left", &"idle")
			and not HeroRig._same_motion(&"run", &"idle_up"),
		"방향 그림: 같은 동작끼리 방향이 바뀌면 걸음 위치를 이어 간다 (처음부터 다시 틀면 같은 장면이 되풀이)")


## 모든 직업의 방향별 대기 · 달리기 · 공격과 타격 시점을 확인한다.
func test_hero_directions() -> void:
	var directions := [Vector2.RIGHT, Vector2(1, 1), Vector2.DOWN, Vector2(-1, 1),
			Vector2.LEFT, Vector2(-1, -1), Vector2.UP, Vector2(1, -1)]
	for cls: String in GameDB.classes:
		var rig := HeroRig.create(cls, "", Player.height())
		if rig == null:
			check(false, "방향 그림: %s 리그 없음" % cls)
			continue
		var body := rig._body
		var frames := body.sprite_frames
		var run_count := frames.get_frame_count(&"run")
		var run_sec := rig.anim_length(&"run")
		check(run_count == 8, "달리기: %s 한 주기에 8장" % cls)
		var run_slots := {}
		for direction: Vector2 in directions:
			rig.face_dir(direction)
			for motion: StringName in [&"idle", &"run"]:
				var expected: StringName = HeroRig.dir_anims(motion, direction)["anim"]
				rig.set_base_anim(motion)
				check(body.animation == expected and not body.flip_h and frames.get_animation_loop(expected)
						and frames.get_frame_count(expected) >= (2 if motion == &"run" else 1),
						"방향 그림: %s %s 직접 재생 · 반복" % [cls, expected])
				var aligned := true
				for i: int in frames.get_frame_count(expected):
					body.frame = i
					var hand: Vector2 = rig.pose()["grip"]
					var tip: Vector2 = rig.pose()["tip"]
					if direction.x != 0.0:
						aligned = aligned and (tip.x - hand.x) * direction.x > 0.0
						if motion == &"run" or absf(direction.y) > 0.0:
							aligned = aligned and (hand.x - rig._frame_size.x * 0.5) * direction.x > 0.0
					if cls == "swordsman" and motion == &"idle":
						aligned = aligned and tip.y <= rig._frame_size.y
					if cls == "berserker":
						check(hand.y - tip.y > hand.distance_to(tip) * 0.5, "광전사 %s %d번 도끼날이 주먹 위로 서 있음" % [expected, i])
				check(aligned, "무기 방향: %s %s 손과 끝점의 좌우 및 대기 높이" % [cls, expected])
			for i: int in run_count:
				var texture := frames.get_frame_texture(body.animation, i) as AtlasTexture
				if texture != null and texture.atlas != null and texture.filter_clip:
					run_slots[texture.region] = true
			var half_sec := 0.0
			for i: int in range(run_count >> 1):
				half_sec += frames.get_frame_duration(body.animation, i) / frames.get_animation_speed(body.animation)
			check(frames.get_frame_count(body.animation) == run_count and is_equal_approx(rig.anim_length(body.animation), run_sec)
					and is_equal_approx(2.0 * half_sec, run_sec),
					"달리기: %s %s 방향에 관계없이 같은 주기로 양발을 번갈아 디딤" % [cls, body.animation])
			body.set_frame_and_progress(run_count - 1, 0.375)
			var attack: StringName = HeroRig.dir_anims(&"attack", direction)["anim"]
			rig.attack(0.2)
			var hit := int((rig._events.get(String(attack), {}) as Dictionary).get("hit", -1))
			var count := frames.get_frame_count(body.animation)
			check(body.animation == attack and not body.flip_h and not frames.get_animation_loop(attack)
					and rig._attacking() and rig.has_hit_event() and rig._hit_index == hit and hit > 0 and hit < count - 1,
					"방향 공격: %s %s 직접 재생 · 준비 → 타격 → 마무리" % [cls, attack])
			var shown := rig.anim_length(body.animation) / body.speed_scale
			var grip: Vector2 = rig.pose().get("grip", Vector2.ZERO)
			rig.face_dir(Vector2.LEFT)
			var locked := not body.flip_h
			rig.set_base_anim(&"run")
			rig._update_layers()
			check(locked and not body.flip_h and body.animation == attack and rig.pose().get("grip") == grip,
					"방향 공격: %s %s 이동 입력에도 공격 자세와 손 위치 유지" % [cls, attack])
			var hits: Array[int] = []
			var flash_pos := Vector3.ZERO
			var trail_ok := true
			for i: int in count:
				body.frame = i
				if i == hit and not (rig.look["rig"] as Dictionary).get("drawn_arms", false):
					var axis: Vector2 = rig.pose()["tip"] - rig.pose()["grip"]
					check(axis.normalized().dot(direction.normalized()) > cos(PI / 8.0),
							"무기 방향: %s %s 타격 때 끝점이 조준 방향 안에 있음" % [cls, attack])
				if cls == "mage" and attack == &"attack_down_left":
					check(rig.pose()["grip"].x < rig._frame_size.x * 0.5, "마법사 왼쪽 아래 시전 중 손이 바뀌지 않음")
				if rig._trail != null:
					var priority := rig._trail.material_override.render_priority
					trail_ok = trail_ok and (priority < rig._head.render_priority if rig._head.visible else priority < body.render_priority)
					if rig._fixed_art:
						var before := rig._trail_pts.size()
						rig._update_trail(0.01)
						if i == count - 1:
							check(before > 0 and rig._trail_pts.size() == before, "무기 궤적: %s %s 대기 복귀 시 역방향 잔상 없음" % [cls, attack])
						elif i == hit:
							var end := rig._weapon_local(rig.pose()["tip"], EquipPose.LAYER_TRAIL)
							check(not rig._trail_pts.is_empty() and end.distance_to(rig._trail_pts.back()["a"]) < rig._ps * 0.01,
									"무기 궤적: %s %s 타격 끝점 일치" % [cls, attack])
				for poll: int in 2:
					if rig.take_hit():
						hits.append(i)
						if rig.has_muzzle():
							flash_pos = rig._weapon_local(rig.pose()["tip"], HeroRig.Z_FLASH)
			if rig.has_muzzle():
				rig._update_flash(0.05)
				check(rig._flash.visible and rig._flash.position.is_equal_approx(flash_pos),
						"방향 공격: %s 발사광이 마무리 자세로 튀지 않음" % attack)
			if rig._trail != null:
				check(trail_ok, "방향 공격: %s 검 궤적을 얼굴 뒤에 표시" % attack)
			check(hits == [hit], "방향 공격: %s %s 타격은 %d번 장에서 한 번만 (%s)" % [cls, attack, hit, str(hits)])
			rig._process(0.2)
			check(shown <= 0.2 * HeroRig.ATTACK_FIT + 0.001 and not rig._attacking() and body.animation == &"run_left"
					and not body.flip_h and is_equal_approx(body.speed_scale, 1.0),
					"방향 공격: %s %s 공속에 맞춰 끝낸 뒤 최근 이동 방향으로 정상 속도 복귀" % [cls, attack])
			check(body.frame == run_count - 1 and is_equal_approx(body.frame_progress, 0.375),
					"달리기: %s %s 공격 도중 방향을 바꿔도 이전 발과 진행률 유지" % [cls, attack])
		check(run_slots.size() == 64, "달리기: %s 여덟 방향의 64칸이 서로 다름" % cls)
		var speed := float(GameDB.get_class_def(cls)["move_speed"])
		rig.set_base_anim(&"run", speed)
		check(rig._stride_speed > 0 and is_equal_approx(rig._stride_speed * body.speed_scale, speed),
				"달리기: %s 실제 이동 속도와 발 디딤 속도 일치" % cls)
		rig.attack(0.2)
		var attack_speed := body.speed_scale
		rig.set_base_anim(&"run", speed * 0.75)
		check(is_equal_approx(body.speed_scale, attack_speed), "달리기: %s 이동 속도가 공격 속도를 바꾸지 않음" % cls)
		rig._process(0.2)
		check(is_equal_approx(rig._stride_speed * body.speed_scale, speed * 0.75),
				"달리기: %s 공격 후 새 이동 속도 반영" % cls)
		for direction: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			rig.face_dir(direction)
			rig.set_base_anim(&"run")
			check(_matches_view(body, &"run", direction) and body.frame == 7 and is_equal_approx(body.frame_progress, 0.375),
					"달리기: %s 사선 전환 시 보폭과 진행률 유지" % cls)
		rig.face_dir(Vector2.UP)
		rig.set_base_anim(&"run")
		check(body.animation == &"run_up" and body.frame == run_count - 1 and is_equal_approx(body.frame_progress, 0.375),
				"달리기: %s 왼쪽에서 위로 꺾을 때 걸음 유지" % cls)
		rig.attack(0.2)
		rig.set_base_anim(&"idle")
		rig.set_base_anim(&"run")
		rig._process(0.2)
		check(body.animation == &"run_up" and body.frame == 0 and is_zero_approx(body.frame_progress),
				"달리기: %s 공격 중 한 번 멈췄다가 출발하면 새 걸음" % cls)
		rig._breath_amp = 0.0
		rig._update_breath(0.0)
		var drawn: bool = (rig.look["rig"] as Dictionary).get("drawn_arms", false)
		for direction: Vector2 in directions:
			if drawn:
				_check_drawn_attack(cls, rig, direction, false)
				_check_drawn_attack(cls, rig, direction, true)
				continue
			_check_attack_path(cls, rig, direction, false)
			_check_attack_path(cls, rig, direction, true)
			if cls == "pyromancer":
				_check_cast_tempo(rig, direction)
			if cls in ["swordsman", "knight", "berserker", "assassin", "paladin"] and direction.y >= 0.0:
				_check_slash_path(cls, rig, direction)
			if cls in ["knight", "berserker"]:
				_check_elbow_swing(cls, rig, direction, false)
				_check_elbow_swing(cls, rig, direction, true)
		_check_skipped_contact(cls, rig)
		if not drawn:
			_check_late_turn(cls, rig)
			_check_stride_turn(cls, rig)
		rig.face_dir(Vector2.LEFT)
		rig.set_base_anim(&"idle")
		rig.attack(1.0, Vector2.RIGHT)
		rig._process(1.0)
		check(body.animation == &"idle_right" and is_zero_approx(rig._stance.rotation.z),
				"정지 공격: %s 연속 공격 때 마지막 목표 방향으로 똑바로 복귀" % cls)
		rig.free()


## 타격점과 복귀 사이에 렌더 한 장이 통째로 지나도 발사점과 이벤트는 사라지지 않는다.
func _check_skipped_contact(cls: String, rig: HeroRig) -> void:
	var body := rig._body
	rig.face_dir(Vector2.LEFT)
	rig.set_base_anim(&"run")
	rig.attack(0.2, Vector2(1.0, -1.0))
	var hit := rig._hit_index
	body.set_frame_and_progress(hit, 0.0)
	rig._update_layers()
	var tip := rig._weapon_local(rig.pose()["tip"], 0.0)
	body.set_frame_and_progress(hit, 0.8)
	rig._update_layers()
	if rig._trail != null:
		rig._update_trail(0.01)
		var count := rig._trail_pts.size()
		var contact := tip + Vector3.BACK * EquipPose.LAYER_TRAIL * rig._gap
		var landed := count > 0 and (rig._trail_pts.back()["a"] as Vector3).distance_to(contact) < rig._ps * 0.01
		if cls in ["knight", "berserker"]:
			for point: Dictionary in rig._trail_pts:
				landed = landed or (point["a"] as Vector3).distance_to(contact) < rig._ps * 0.01
			body.set_frame_and_progress(hit + 1, 0.0)
			rig._update_layers()
			rig._update_trail(0.01)
			var finish := rig._stance.basis * rig._weapon_local(rig.pose()["tip"], EquipPose.LAYER_TRAIL)
			check(rig._trail_pts.size() > count and (rig._trail_pts.back()["a"] as Vector3).distance_to(finish) < rig._ps * 0.01,
					"궤적: %s 위쪽 내려치기도 마무리 자세까지 이어짐" % cls)
			count = rig._trail_pts.size()
		body.set_frame_and_progress(hit + 1, 0.5)
		rig._update_layers()
		rig._update_trail(0.01)
		check(landed and rig._trail_pts.size() == count, "궤적: %s 위쪽 공격도 적중점을 포함하고 회수 중 늘지 않음" % cls)
	rig._process(0.3)
	check(body.animation == &"run_left" and rig.take_hit() and not rig.take_hit() and rig._hit_tip.distance_to(tip) < rig._ps * 0.01,
			"공격: %s 낮은 화면 갱신률에서도 적중 지점과 한 번의 발사 유지" % cls)


## 어느 발을 딛고 있든 같은 쪽으로 돌아선다. 중간 방향과 실제 손잡이·끝점도 같이 검사한다.
func _check_stride_turn(cls: String, rig: HeroRig) -> void:
	var body := rig._body
	var first := Vector2.ZERO
	var spread := 0.0
	var aligned := true
	for stride: int in 8:
		rig.face_dir(Vector2.LEFT)
		rig.set_base_anim(&"run")
		body.set_frame_and_progress(stride, 0.375)
		rig._update_layers()
		rig.attack(1.0, Vector2.RIGHT)
		var lead := 0.0
		for i: int in rig._hit_index:
			lead += body.sprite_frames.get_frame_duration(body.animation, i) / body.sprite_frames.get_animation_speed(body.animation)
		var axis := _slash_axis(rig, -0.58 * lead)
		if stride == 0:
			first = axis
		spread = maxf(spread, absf(rad_to_deg(first.angle_to(axis))))
		var points := _weapon_points(rig)
		var tip := rig._weapon_local(rig.pose()["tip"], 0.0)
		aligned = aligned and rig._turn_body.visible and rig._turn_body.texture == body.sprite_frames.get_frame_texture(&"attack_down", 0) \
				and _arm_joined(rig, points[0]) and points[1].distance_to(Vector2(tip.x, tip.y) / rig._ps) < 0.15
		rig._process(1.0)
	check(aligned and spread < 15.0, "방향 전환: %s 여덟 걸음에서 정면을 거쳐 같은 궤도 유지 (각도 차이 %.1f도)" % [cls, spread])


func _check_late_turn(cls: String, rig: HeroRig) -> void:
	rig.face_dir(Vector2.LEFT)
	rig.set_base_anim(&"run")
	rig.attack(1.0, Vector2.RIGHT)
	var body := rig._body
	body.set_frame_and_progress(body.sprite_frames.get_frame_count(body.animation) - 1, 0.93)
	rig._process(rig._once_t - 0.005)
	var before := _weapon_points(rig)
	var previous_body := rig._turn_body.texture
	var previous_angle := rig._arm[1].rotation.z
	rig.face_dir(Vector2.RIGHT)
	rig.set_base_anim(&"run")
	rig._update_layers()
	var now := _weapon_points(rig)
	check(rig._turn_body.visible and previous_body == rig._turn_body.texture
			and absf(angle_difference(previous_angle, rig._arm[1].rotation.z)) < 0.001,
			"방향 전환: %s 회수 중 새 입력 첫 순간에는 몸과 팔뚝의 자세 유지" % cls)
	rig._process(rig._once_t * 0.5)
	var middle := _weapon_points(rig)
	rig._process(rig._once_t + 0.001)
	var after := _weapon_points(rig)
	check(before[0].distance_to(now[0]) < 0.15 and before[1].distance_to(now[1]) < 0.15
			and middle[0].distance_to((before[0] + after[0]) * 0.5) < 0.15 and body.animation == &"run_right",
			"공격: %s 복귀 직전 입력 반전 시 보이는 손에서 출발해 새 걸음에 연결" % cls)


func _check_cast_tempo(rig: HeroRig, aim: Vector2) -> void:
	rig.face_dir(aim)
	rig.set_base_anim(&"idle")
	rig.attack(1.0, aim)
	var body := rig._body
	var frames := body.sprite_frames
	var previous := _weapon_points(rig)
	var max_turn := 0.0
	var max_move := 0.0
	var elapsed := 0.0
	var sample := 0.0
	for i: int in frames.get_frame_count(body.animation):
		var length := frames.get_frame_duration(body.animation, i) / frames.get_animation_speed(body.animation)
		while sample < elapsed + length:
			body.set_frame_and_progress(i, (sample - elapsed) / length)
			rig._update_layers()
			var points := _weapon_points(rig)
			max_move = maxf(max_move, previous[0].distance_to(points[0]))
			var turn := (previous[1] - previous[0]).angle_to(points[1] - points[0])
			max_turn = maxf(max_turn, absf(rad_to_deg(turn)))
			previous = points
			sample += 1.0 / 60.0
		elapsed += length
	check(max_turn < 26.0 and max_move < 25.0, "화염술사 %s 60fps 한 장당 최대 회전 %.2f도, 손 이동 %.2f픽셀" % [aim, max_turn, max_move])
	rig._process(1.0)


## 그림에 들어 있는 고유 기울기와 좌우 반전을 포함한 손→끝 방향을 실제 타격 시각 기준으로 읽는다.
func _slash_axis(rig: HeroRig, offset_sec: float) -> Vector2:
	var body := rig._body
	var frames := body.sprite_frames
	var remaining := offset_sec * frames.get_animation_speed(body.animation) * body.speed_scale
	var frame := rig._hit_index
	while remaining < 0.0 and frame > 0:
		frame -= 1
		remaining += frames.get_frame_duration(body.animation, frame)
	while frame >= 0 and frame < frames.get_frame_count(body.animation):
		var duration := frames.get_frame_duration(body.animation, frame)
		if remaining < duration:
			if remaining < 0.0:
				return Vector2.ZERO
			body.set_frame_and_progress(frame, remaining / duration)
			rig._update_layers()
			var points := _weapon_points(rig)
			return points[1] - points[0]
		remaining -= duration
		frame += 1
	return Vector2.ZERO


func _check_slash_path(cls: String, rig: HeroRig, aim: Vector2) -> void:
	rig.face_dir(aim)
	rig.set_base_anim(&"idle")
	rig.attack(1.0, aim)
	var body := rig._body
	var before := _slash_axis(rig, -0.045)
	var contact := _slash_axis(rig, 0.0)
	var after := _slash_axis(rig, 0.045)
	var side := 1.0 if aim.x < 0.0 else -1.0
	var approach := side * rad_to_deg(before.angle_to(contact))
	var follow := side * rad_to_deg(contact.angle_to(after))
	check(approach > 0.0 and follow >= 8.0 and approach + follow >= 42.0,
			"베기: %s %s 타격 전후 45ms씩 같은 방향으로 %.2f도 + %.2f도 진행" % [cls, aim, approach, follow])
	var highest := 0.0
	var lowest_tip := rig._frame_size.y
	var layered := true
	for i: int in body.sprite_frames.get_frame_count(body.animation):
		for sample: int in 8:
			body.set_frame_and_progress(i, float(sample) / 8.0)
			rig._update_layers()
			var points := _weapon_points(rig)
			highest = maxf(highest, points[0].y)
			lowest_tip = minf(lowest_tip, points[1].y)
			layered = layered and rig._arm[0].render_priority < body.render_priority and rig._arm[1].render_priority > body.render_priority
	check(layered and lowest_tip >= 0.0, "베기: %s %s 윗팔은 갑옷 뒤, 장갑은 앞, 무기 끝은 지면 위 (최저 %.1f픽셀)" % [cls, aim, lowest_tip])
	if cls not in ["knight", "berserker"]:
		check(highest <= rig._frame_size.y * 0.55,
				"베기: %s %s 손의 최고점이 얼굴 아래에 유지됨 (발에서 %.1f픽셀)" % [cls, aim, highest])
	rig._process(1.0)
	rig.face_dir(-aim)
	rig.set_base_anim(&"run")
	rig.attack(1.0, aim)
	before = _slash_axis(rig, -0.025)
	contact = _slash_axis(rig, 0.0)
	after = _slash_axis(rig, 0.025)
	check(side * before.angle_to(contact) > 0.0 and side * contact.angle_to(after) > 0.0,
			"베기: %s %s 역방향으로 달릴 때도 날이 타격점을 그대로 통과" % [cls, aim])
	rig._process(1.0)


## 실제 표시된 팔꿈치와 주먹, 날을 같은 좌표계에서 잰다. 위로 든 순간부터
## 적중 뒤까지 손이 내려와야 하며, 손목만 꺾어 만든 가짜 베기는 통과할 수 없다.
func _check_elbow_swing(cls: String, rig: HeroRig, aim: Vector2, moving: bool) -> void:
	rig.face_dir(-aim if moving else aim)
	rig.set_base_anim(&"run" if moving else &"idle")
	rig.attack(1.0, aim)
	var body := rig._body
	var joint := EquipPose.vec(rig.look["rig"]["arm"]["glove"]["start"], Vector2.ZERO)
	var label := "%s %s %s" % [cls, body.animation, "역방향" if moving else "정지"]
	var pivot := Vector2.ZERO
	var grip_angle := 0.0
	var first := PackedVector2Array()
	var prev := Vector2.ZERO
	var min_clearance := rig._frame_size.y
	var stable := true
	for i: int in 25:
		var phase := 1.0 + i / 12.0
		body.set_frame_and_progress(floori(phase), phase - floorf(phase))
		rig._update_layers()
		var points := _weapon_points(rig)
		var elbow := _held_point(rig._arm[1], joint) / rig._ps
		var wrist := points[0] - elbow
		var blade := points[1] - points[0]
		var angle := wrist.angle_to(blade)
		if i == 0:
			first = points
			pivot = elbow
			grip_angle = angle
			check(wrist.y > wrist.length() * 0.90 and blade.y > 0.0 and absf(points[0].x) > rig._frame_size.x * 0.18,
					"내려치기: %s 얼굴 옆으로 주먹과 날을 함께 들어 올림" % label)
		else:
			stable = stable and points[0].y < prev.y and elbow.distance_to(pivot) < 0.1 and absf(angle_difference(grip_angle, angle)) < 0.001
		if i == 12 or i == 24:
			var drop := wrist.length() * (0.32 if i == 12 else 1.25)
			check(first[0].y - points[0].y > drop and first[1].y - points[1].y > drop,
					"내려치기: %s %s까지 손과 날이 함께 내려옴" % [label, "적중" if i == 12 else "마무리"])
		prev = points[0]
		min_clearance = minf(min_clearance, points[1].rotated(rig._stance.rotation.z).y)
	check(stable and min_clearance > 0.0, "내려치기: %s 팔꿈치 축, 손과 날의 각도 유지, 지면 위 마무리" % label)
	rig._process(1.0)


## 모든 직업에 해당 방향 전용 그림과 손 좌표가 있어야 한다.
func _matches_view(body: AnimatedSprite3D, motion: StringName, direction: Vector2) -> bool:
	return body.animation == HeroRig.dir_anims(motion, direction)["anim"] and not body.flip_h


func _held_point(sprite: Sprite3D, pixel: Vector2) -> Vector2:
	var center := sprite.region_rect.get_center() if sprite.region_enabled else sprite.texture.get_size() * 0.5
	var offset := pixel - center
	var p := sprite.transform * (Vector3(-offset.x if sprite.flip_h else offset.x, offset.y if sprite.flip_v else -offset.y, 0.0) * sprite.pixel_size)
	return Vector2(p.x, p.y)


## 실제 표시된 그림의 좌표를 발 기준 픽셀로 환산한다. 기본 용사는 손잡이와 끝이 별도 영역에 있다.
func _weapon_points(rig: HeroRig) -> PackedVector2Array:
	var held: Dictionary = rig.look["held"]
	var grip := EquipPose.vec(held["grip"], Vector2.ZERO)
	var whole := held.has("portrait_weapon")
	var handle: Sprite3D = rig._pieces["whole" if whole else "grip"]
	var blade: Sprite3D = rig._pieces["whole" if whole else "head"]
	var tip := EquipPose.vec(held["tip"], grip) if whole else Vector2(grip.x, float(held["tip_y"]))
	return PackedVector2Array([_held_point(handle, grip) / rig._ps, _held_point(blade, tip) / rig._ps])


func _arm_joined(rig: HeroRig, grip: Vector2) -> bool:
	if rig._arm.size() != 2 or not rig._arm[0].visible or not rig._arm[1].visible:
		return false
	if rig._pieces.has("whole"):
		if not rig._pieces["whole"].visible:
			return false
	elif not rig._pieces["grip"].visible or not rig._pieces["head"].visible:
		return false
	var arm: Dictionary = rig.look["rig"]["arm"]
	var elbow := _held_point(rig._arm[0], EquipPose.vec(arm["sleeve"]["end"], Vector2.ZERO))
	var joint := _held_point(rig._arm[1], EquipPose.vec(arm["glove"]["start"], Vector2.ZERO))
	var fist := _held_point(rig._arm[1], EquipPose.vec(arm["glove"]["end"], Vector2.ZERO))
	return elbow.distance_to(joint) < rig._ps * 0.15 and (fist / rig._ps).distance_to(grip) < 0.15


## 원화 키 사이도 60Hz로 확인한다. 팔 길이의 변화나 팔꿈치의 반전은 손잡이 오차만으로 잡히지 않는다.
func _check_arm_motion(rig: HeroRig, label: String) -> void:
	var body := rig._body
	var frames := body.sprite_frames
	var arm: Dictionary = rig.look["rig"]["arm"]
	var length := HeroArm.link_length(arm["sleeve"]) + HeroArm.link_length(arm["glove"])
	var previous := Vector2.ZERO
	var wrist := Vector2.ZERO
	var max_step := 0.0
	var max_turn := 0.0
	var stretch := 0.0
	var elapsed := 0.0
	var sample := 0.0
	for i: int in frames.get_frame_count(body.animation):
		var duration := frames.get_frame_duration(body.animation, i) / frames.get_animation_speed(body.animation)
		while sample < elapsed + duration:
			body.set_frame_and_progress(i, (sample - elapsed) / duration)
			rig._update_layers()
			for link: Sprite3D in rig._arm:
				stretch = maxf(stretch, absf(link.scale.x - 1.0))
			var forearm := Vector2.RIGHT.rotated(rig._stance.rotation.z + rig._arm[1].rotation.z)
			var hand := _weapon_points(rig)[0].rotated(rig._stance.rotation.z)
			if not previous.is_zero_approx():
				max_turn = maxf(max_turn, absf(rad_to_deg(previous.angle_to(forearm))))
				max_step = maxf(max_step, wrist.distance_to(hand) / length)
			wrist = hand
			previous = forearm
			sample += 1.0 / 60.0
		elapsed += duration
	check(stretch < 0.001 and max_turn < 60.0, "관절: %s 길이 변화 %.4f, 60Hz 최대 회전 %.1f도" % [label, stretch, max_turn])
	check(max_step < 0.70, "관절: %s 60Hz 한 장에 손이 이동한 최대 거리 / 팔 길이 %.3f" % [label, max_step])


## 팔을 자르지 않고 그린 그대로 쓰는 용사: 장마다 무기가 그려진 주먹에 붙고, 준비에서는 뒤로 · 타격에서는 겨눈 쪽으로 기울며, 한 번 때리고 제자리로 돌아온다.
func _check_drawn_attack(cls: String, rig: HeroRig, aim: Vector2, moving: bool) -> void:
	var body := rig._body
	var base := &"run" if moving else &"idle"
	rig.face_dir(-aim if moving else aim)
	rig.set_base_anim(base)
	rig.attack(1.0, aim)
	var label := "%s %s %s" % [cls, body.animation, aim]
	var side := -1.0 if aim.x < 0.0 or aim == Vector2.UP else 1.0
	var held := rig._pieces["whole"] as Sprite3D
	var gripped := true
	var eased := true
	var layered := true
	var hits: Array[int] = []
	var tilt: Array[float] = []
	var previous := {}
	for i: int in body.sprite_frames.get_frame_count(body.animation):
		for fraction: float in [0.0, 0.5, 0.99999]:
			body.set_frame_and_progress(i, fraction)
			rig._update_layers()
			var points := _weapon_points(rig)
			var hand := rig._local(EquipPose.vec(rig._rig_frame(rig._frame_number())["main"], Vector2.ZERO), 0.0)
			gripped = gripped and points[0].distance_to(Vector2(hand.x, hand.y) / rig._ps) < 0.15
			layered = layered and (held.render_priority < body.render_priority) == (aim.y < 0.0)
			var axis := (points[1] - points[0]).normalized()
			if fraction == 0.0:
				if not previous.is_empty() and (previous["hand"] as Vector2).distance_to(points[0]) < 0.15:
					eased = eased and absf(rad_to_deg((previous["axis"] as Vector2).angle_to(axis))) < 1.0
				tilt.append(axis.x * side)
			previous = { "hand": points[0], "axis": axis }
			if rig.take_hit():
				hits.append(i)
	check(gripped and layered, "그린 팔 공격: %s 모든 장에서 무기가 그려진 주먹에 붙고 뒷모습에서만 몸 뒤로" % label)
	check(eased and tilt[1] < 0.0 and tilt[3] > 0.3, "그린 팔 공격: %s 뒤로 젖혔다가 겨눈 쪽으로 휘두름 (%.2f → %.2f)" % [label, tilt[1], tilt[3]])
	check(hits == [rig._hit_index] and rig._arm.is_empty(), "그린 팔 공격: %s 타격 한 번, 잘라 낸 팔 없음" % label)
	rig._process(1.0)
	check(_matches_view(body, base, -aim if moving else aim) and is_zero_approx(rig._stance.rotation.z), "그린 팔 공격: %s 끝나면 원래 동작으로" % label)


## 키 경계 양쪽에서 그려진 손과 끝을 비교한다. 보간 중에도 팔꿈치와 주먹이 이어지고 타격 장의 원래 좌표에 도달해야 한다.
func _check_attack_path(cls: String, rig: HeroRig, aim: Vector2, moving: bool) -> void:
	var body := rig._body
	var base := &"run" if moving else &"idle"
	rig.face_dir(-aim if moving else aim)
	rig.set_base_anim(base)
	body.set_frame_and_progress(2 if moving else 0, 0.375)
	rig._update_layers()
	var label := "%s %s %s" % [cls, body.animation, aim]
	var previous := _weapon_points(rig)
	rig.attack(1.0, aim)
	_check_arm_motion(rig, label)
	var worst := 0.0
	var joined := true
	var landed := false
	var hits: Array[int] = []
	for i: int in body.sprite_frames.get_frame_count(body.animation):
		for fraction: float in [0.0, 0.25, 0.5, 0.75, 0.99999]:
			body.set_frame_and_progress(i, fraction)
			rig._update_layers()
			var points := _weapon_points(rig)
			if fraction == 0.0:
				for j: int in points.size():
					worst = maxf(worst, previous[j].distance_to(points[j]))
				if i == rig._hit_index:
					var key := rig._rig_frame(rig._frame_number())
					var hand := rig._local(EquipPose.vec(key["main"], Vector2.ZERO), 0.0)
					landed = points[0].distance_to(Vector2(hand.x, hand.y) / rig._ps) < 0.15 and is_zero_approx(rig._stance.rotation.z) and body.visible
			if rig.take_hit():
				hits.append(i)
			joined = joined and _arm_joined(rig, points[0])
			previous = points
	check(landed and hits == [rig._hit_index], "공격: %s 지정된 손 위치에서 타격 한 번" % label)
	rig._process(1.0)
	var resumed := _weapon_points(rig)
	for j: int in resumed.size():
		worst = maxf(worst, previous[j].distance_to(resumed[j]))
	check(joined and rig._arm.size() == 2 and not rig._arm[0].visible and not rig._arm[1].visible, "공격: %s 소매·장갑·손잡이 연결과 복귀" % label)
	check(worst < 0.15 and _matches_view(body, base, -aim if moving else aim),
			"공격: %s 진입·키 경계·복귀의 손과 끝 최대 오차 %.4f픽셀" % [label, worst])


func _check_hero_track(label: String, rig: HeroRig, min_poses: int, aim: Vector2) -> void:
	var body := rig._body
	var frames := body.sprite_frames
	var poses := {}
	var torsos := {}
	var angles := {}
	rig._t = rig._breath_sec * 0.5
	rig._update_breath(1.0)
	for i: int in frames.get_frame_count(body.animation):
		body.set_frame_and_progress(i, 0.375)
		rig._update_layers()
		var tex := frames.get_frame_texture(body.animation, i)
		var key := rig._frame_number()
		var frame := rig._current_frame if rig._attacking() else rig._rig_frame(key)
		var hand := EquipPose.vec(frame.get("main"), Vector2(-1, -1))
		if tex == null or rig.pose().is_empty() or hand.x < 0.0:
			check(false, "%s %s %d번 장에 몸 또는 손 좌표 누락" % [label, body.animation, i])
			return
		var assembled := key == 0
		check((tex is AtlasTexture) != assembled and rig._head.visible == assembled
				and is_equal_approx(body.offset.y * 2.0, float(tex.get_height()))
				and (tex.get_size() * body.pixel_size).is_equal_approx(rig._frame_size * rig._ps)
				and body.position.is_zero_approx() and is_zero_approx(body.rotation.z) and not body.flip_h,
				"%s %s %d번 장의 원화 비율과 발밑 고정" % [label, body.animation, i])
		var held := rig._pieces["whole"] as Sprite3D
		var grip := EquipPose.vec(rig.look["held"]["grip"], Vector2.ZERO)
		var actual := _held_point(held, grip)
		var expected := rig._local(hand, 0.0)
		var tip := _held_point(held, EquipPose.vec(rig.look["held"]["tip"], Vector2.ZERO))
		var end := rig._weapon_local(rig.pose()["tip"], 0.0)
		# 회전 도중에는 실제로 표시한 방향의 원화를 기준으로 검사한다. 적중 때는 반드시 조준 방향이다.
		var view := String(body.animation)
		if rig._turn_body.visible:
			view = frame["turn_anim"]
			check(i != rig._hit_index and rig._turn_body.texture == frames.get_frame_texture(view, 0),
					"%s %s %d번 회전용 준비 그림과 타격 방향 분리" % [label, body.animation, i])
		var left := view.ends_with("_left") or view.ends_with("_up")
		if rig._attacking() and i == rig._hit_index:
			check(left == (aim.x < 0.0 or aim == Vector2.UP) and _matches_view(body, &"attack", aim),
					"%s 타격 장비와 몸의 좌우가 조준 방향에 일치" % label)
		check(held.flip_h == left and (rig.pose()["grip"] as Vector2).is_equal_approx(hand)
				and actual.distance_to(Vector2(expected.x, expected.y)) < rig._ps * 0.15
				and tip.distance_to(Vector2(end.x, end.y)) < rig._ps * 0.15,
				"%s %s %d번 실제 그림의 좌우, 손잡이와 끝점 일치" % [label, body.animation, i])
		if rig._pieces.has("tail"):
			var tail := rig._pieces["tail"] as Sprite3D
			var split := rig._attacking() and not view.contains("_up")
			check(tail.visible == split and held.region_enabled == split and (not split or (
					tail.render_priority < body.render_priority and held.render_priority > body.render_priority
					and _held_point(tail, grip).distance_to(actual) < rig._ps * 0.15)),
					"%s %s %d번 긴 자루 가림과 손 위치 일치" % [label, body.animation, i])
		torsos[tex] = true
		poses[[tex, hand]] = true
		angles[roundi(float(rig.pose()["deg"]) * 10.0)] = true
	var required_torsos := 2 if rig._attacking() else min_poses
	check(torsos.size() >= required_torsos and poses.size() >= min_poses and (min_poses == 1 or angles.size() >= 2),
			"%s %s 몸 그림 %d개, 손을 포함한 자세 %d개, 무기 각도 %d개" % [label, body.animation, torsos.size(), poses.size(), angles.size()])


## 이동과 반대 방향으로 공격한다. 이동 입력이 계속 들어와도 타격 전후로 공격 방향이 바뀌면 안 된다.
func _check_hero_motion(cls: String, rig: HeroRig, aim: Vector2) -> void:
	var body := rig._body
	var frames := body.sprite_frames
	var label := "%s %s" % [cls, aim]
	rig.face_dir(aim)
	rig.set_base_anim(&"idle")
	rig._t = rig._breath_sec * 0.5
	rig._update_breath(1.0)
	check(_matches_view(body, &"idle", aim) and frames.get_animation_loop(body.animation)
			and rig._top > 0.0 and rig.breath() > 1.0
			and is_equal_approx(body.scale.y, rig.breath()), "대기: %s 방향 그림과 발밑 기준 호흡" % label)
	_check_hero_track(label, rig, 1, aim)
	rig.set_base_anim(&"run")
	var running := (_matches_view(body, &"run", aim) and frames.get_animation_loop(body.animation)
			and frames.get_frame_count(body.animation) >= 4 and rig.anim_length(body.animation) > 0.0)
	check(running, "달리기: %s 방향 반복 재생" % label)
	if not running:
		return
	_check_hero_track(label, rig, 8, aim)
	rig.face_dir(-aim)
	rig.set_base_anim(&"run")
	body.set_frame_and_progress(2, 0.375)
	rig.attack(0.2, aim)
	var attack := body.animation
	var count := frames.get_frame_count(attack)
	var hit := int((rig._events.get(String(attack), {}) as Dictionary).get("hit", -1))
	check(_matches_view(body, &"attack", aim) and rig._attacking() and rig.has_hit_event()
			and not frames.get_animation_loop(attack) and hit > 0 and hit < count - 1,
			"공격: %s 준비와 마무리 사이에 타격" % label)
	_check_hero_track(label, rig, 3, aim)
	var hits: Array[int] = []
	var locked := true
	for i: int in count:
		body.frame = i
		rig.face_dir(-aim)
		rig.set_base_anim(&"run")
		locked = locked and _matches_view(body, &"attack", aim)
		for poll: int in 2:
			if rig.take_hit():
				hits.append(i)
	check(locked and hits == [hit], "공격: %s 반대 방향 이동 중에도 타격은 %d번 장에서 한 번만 (%s)" % [label, hit, str(hits)])
	rig._process(0.2)
	check(not rig._attacking() and _matches_view(body, &"run", -aim) and is_equal_approx(body.speed_scale, 1.0)
			and body.frame == 2 and is_equal_approx(body.frame_progress, 0.375), "공격 복귀: %s 반대 방향 달리기와 걸음 진행률 복원" % label)


## 그림의 원본 PNG 픽셀 (아틀라스 조각이면 그 영역만). 게임은 몸 시트를 VRAM 압축으로 쓰므로(docs/PERFORMANCE.md),
## 조립 검사는 압축 전 원본으로 한다 — 그림 제작물(rig_heroes.py 결과)이 원화와 픽셀까지 맞는지를 보는 검사라서
func _source_pixels(tex: Texture2D) -> Image:
	var atlas := tex as AtlasTexture
	var base := atlas.atlas if atlas != null else tex
	var image := Image.load_from_file(ProjectSettings.globalize_path(base.resource_path))
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	return image.get_region(Rect2i(atlas.region)) if atlas != null else image


## 상세 화면의 전시 자세에서 세 PNG를 다시 겹치면 전신 원화의 모든 불투명 픽셀과 윤곽이 남는다.
func _check_portrait_pixels(cls: String, rig: HeroRig) -> void:
	rig.set_base_anim(&"pose")
	rig._update_layers()
	var held := rig._pieces.get("whole") as Sprite3D
	var portrait := HeroLook.portrait(cls).get_image()
	if held == null or held.region_enabled or rig.pose()["pieces"].size() != 1 or rig._head == null or not rig._head.visible:
		check(false, "원화: %s 머리와 온전한 무기 한 장이 필요" % cls)
		return
	var body := _source_pixels(rig._body.sprite_frames.get_frame_texture(&"pose", 0))
	var head := _source_pixels(rig._head.texture)
	var weapon := _source_pixels(held.texture)
	var canvas := Image.create_empty(portrait.get_width(), portrait.get_height(), false, Image.FORMAT_RGBA8)
	var weapon_at := Vector2i(((rig.pose()["center"] as Vector2) - Vector2(weapon.get_size()) * 0.5).round())
	var head_at := Vector2i(((rig.head_pose()["center"] as Vector2) - Vector2(head.get_size()) * 0.5).round())
	if held.render_priority < rig._body.render_priority:
		canvas.blit_rect_mask(weapon, weapon, Rect2i(Vector2i.ZERO, weapon.get_size()), weapon_at)
	canvas.blit_rect_mask(body, body, Rect2i(Vector2i.ZERO, body.get_size()), Vector2i.ZERO)
	if held.render_priority > rig._body.render_priority:
		canvas.blit_rect_mask(weapon, weapon, Rect2i(Vector2i.ZERO, weapon.get_size()), weapon_at)
	canvas.blit_rect_mask(head, head, Rect2i(Vector2i.ZERO, head.get_size()), head_at)
	var differences := 0
	for y: int in portrait.get_height():
		for x: int in portrait.get_width():
			var src := portrait.get_pixel(x, y)
			var restored := canvas.get_pixel(x, y)
			if src.a8 != restored.a8 or (src.a8 == 255 and src != restored):
				differences += 1
	check(differences == 0, "원화: %s 세 겹 전시 자세와 전신 PNG 차이 %d픽셀" % [cls, differences])


func test_other_hero_directions() -> void:
	var directions := [Vector2.RIGHT, Vector2(1, 1), Vector2.DOWN, Vector2(-1, 1),
			Vector2.LEFT, Vector2(-1, -1), Vector2.UP, Vector2(1, -1)]
	for cls: String in ["knight", "berserker", "lancer", "paladin", "assassin", "priest", "warlock", "frost_witch", "druid", "pyromancer"]:
		var look := HeroLook.resolve(cls, "")
		var rig := HeroRig.create(cls, "", Player.height())
		var linked: bool = (GameDB.classes.has(cls) and str(look.get("body", "")) == "portrait_motion/" + cls and rig != null
				and rig.look.get("body") == look["body"] and rig._body.sprite_frames != null)
		check(linked, "겉모습: %s 전투에 직업별 동작 그림 연결" % cls)
		if not linked:
			if rig != null:
				rig.free()
			continue
		_check_portrait_pixels(cls, rig)
		var stances := {}
		for direction: Vector2 in directions:
			_check_hero_motion(cls, rig, direction)
			var facing: StringName = HeroRig.dir_anims(&"idle", direction)["anim"]
			var stance := rig._body.sprite_frames.get_frame_texture(facing, 0) as AtlasTexture
			if stance != null:
				stances[stance.region] = true
		check(stances.size() == 8, "대기: %s 전시 원화와 별개인 여덟 방향 전용 그림" % cls)
		var preview := HeroPreview.new()
		preview.size = Vector2(300, 320)
		add_child(preview)
		preview.show_hero(cls, "")
		var body := preview._body
		check(not preview._portrait.visible and body.sprite_frames == rig._body.sprite_frames
				and body.animation == &"idle" and body.is_playing(), "로비: %s 전투와 같은 동작 세트로 대기" % cls)
		preview.set_facing_left(true)
		preview.play_attack()
		check(not body.flip_h and body.animation == &"attack_down_left" and body.is_playing() and preview._once_t > 0.0,
				"로비: %s 좌향 공격을 한 번 재생" % cls)
		rig.face_dir(Vector2(-1, 1))
		rig.set_base_anim(&"idle")
		rig.attack(1.0, Vector2(-1, 1))
		var synced := true
		for i: int in body.sprite_frames.get_frame_count(&"attack_down_left"):
			body.frame = i
			rig._body.frame = i
			synced = (synced and is_equal_approx(body.rotation, -rig._body.rotation.z)
					and preview._pieces["whole"].flip_h and preview._glow.flip_h and preview._burst.flip_h
					and preview.pose() == rig.pose() and preview.head_pose() == rig.head_pose())
		check(synced, "로비: %s 프레임 전환 즉시 전투와 몸 기울기 · 머리 · 무기 일치" % cls)
		preview._process(preview._once_t + 0.01)
		check(body.animation == &"idle_down_left" and not body.flip_h and body.is_playing(), "로비: %s 공격 후 방향을 유지한 채 대기" % cls)
		rig._process(1.1)
		preview.travel(Vector2.ONE)
		body.set_frame_and_progress(5, 0.625)
		for direction: Vector2 in directions:
			preview.travel(direction)
			rig.face_dir(direction)
			rig.set_base_anim(&"run")
			rig._body.set_frame_and_progress(5, 0.625)
			rig._update_layers()
			check(body.animation == rig._body.animation and not body.flip_h and body.frame == 5
					and is_equal_approx(body.frame_progress, 0.625) and preview.pose() == rig.pose()
					and (body.scale * body.sprite_frames.get_frame_texture(body.animation, 5).get_size()).is_equal_approx(rig._frame_size),
					"지도: %s %s 전투와 걸음·손·크기 일치" % [cls, direction])
		preview.travel(Vector2.ZERO)
		check(body.animation == &"idle_up_right" and not body.flip_h, "지도: %s 멈추면 마지막 이동 방향으로 대기" % cls)
		preview.detail_view = true
		preview.show_hero(cls, "")
		preview.play_attack()
		preview._process(preview._once_t + 0.01)
		check(body.animation == &"pose" and preview._head.visible, "캐릭터 상세: %s 공격 후 전신 원화로 복귀" % cls)
		preview.free()
		rig.free()


## 전투: 용사 그림이 HeroRig, 무기를 바꾸면 손에 든 그림이 바뀌고 지팡이는 끝에서 쏜다
## 앞뒤 가림 한 가지 규칙: 나무 · 바위 · 풀도 용사 · 몬스터 · 타워와 같은 billboard_pull 만큼 카메라 쪽으로 당겨져 밑동 자리대로 가려지고,
## 숲 소품(나무 · 바위 · 덤불)만 용사 투시(hero_reveal.gdshaderinc)를 한다. 증거 도구: tools/verify/depth_shots
func test_depth_rule() -> void:
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await get_tree().process_frame
	var pull := float(GameDB.bal("visual.billboard_pull", 0.0))
	var props := 0
	var same_pull := 0
	var reveal := 0
	for node: Node in battle._world.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh := (node as MultiMeshInstance3D).multimesh.mesh
		var mat := mesh.surface_get_material(0) as ShaderMaterial if mesh != null else null
		if mat == null or mat.shader == null or mat.shader.resource_path != MapView.PROP_SHADER:
			continue
		props += 1
		if is_equal_approx(float(mat.get_shader_parameter("pull")), pull):
			same_pull += 1
		if bool(mat.get_shader_parameter("can_reveal")):
			var under := mat.next_pass as ShaderMaterial
			var veil := under.next_pass as ShaderMaterial if under != null else null
			if (under != null and under.shader.resource_path == MapView.PROP_UNDER_SHADER and under.render_priority == Visuals.HERO_UNDER_PRIORITY
					and veil != null and veil.shader.resource_path == MapView.PROP_VEIL_SHADER and veil.render_priority == Visuals.HERO_VEIL_PRIORITY):
				reveal += 1
	check(pull > 0.0 and props > 0 and same_pull == props, "앞뒤 가림: 소품 %d 종류 모두 용사 · 몬스터 · 타워와 같은 만큼 당김 (%.2f)" % [props, pull])
	check(reveal > 0 and reveal < props,
			"앞뒤 가림: 숲 소품만 용사 투시 — 아래 그리기(용사 겹보다 먼저) → 덮개(용사 겹 다음) 사슬 (%d / %d)" % [reveal, props])
	check(battle._reveal_radius > 0.0 and battle._reveal_lift > 0.0, "앞뒤 가림: 용사 투시 반지름 · 몸 가운데 높이를 balance 에서 읽음")
	var foot := battle._circle.global_position
	foot.y = battle._layout.ground_height_at(Vector2.ZERO)
	var rear := battle._circle.canopy_in_front(foot + Vector3.FORWARD * 5.0, battle._cam)
	check(rear.w > 0.0 and Visuals.REAR_TOWER_PRIORITY < Visuals.GROVE_BACK_PRIORITY,
			"수호나무: 뒤쪽 탑은 가장 먼 잎보다 먼저 그림")
	check(battle._circle.canopy_in_front(foot + Vector3.BACK * 5.0, battle._cam) == Vector4.ZERO
			and battle._circle.canopy_in_front(foot + Vector3.FORWARD * 15.0, battle._cam) == Vector4.ZERO,
			"수호나무: 앞쪽과 수관 밖의 탑은 원래 그리기 순서를 유지")
	battle.queue_free()
	await get_tree().process_frame


func test_hero_rig_in_battle() -> void:
	for cls: String in ["swordsman", "mage"]:
		for wid: String in GameDB.weapons:
			if str(GameDB.weapons[wid]["class"]) != cls:
				continue
			Profile.equip_weapon(cls, wid)
			var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
			battle.enter({ "class_id": cls })
			add_child(battle)
			await get_tree().process_frame
			await get_tree().process_frame
			var hero: Player = battle._players[0]
			var rig := hero._sprite
			check(rig != null, "전투 용사 그림: %s · %s → HeroRig" % [cls, wid])
			if rig != null:
				check(rig.has_head() and not rig.head_pose().is_empty(), "전투 용사 그림: %s 얼굴 겹이 목 자리에" % cls)
			if rig != null and rig.has_weapon():
				check(str(rig.look["weapon_id"]) == wid and not rig.pose().is_empty(), "전투 용사 그림: %s 손에 '%s'" % [cls, wid])
				var staff := str(GameDB.weapons[wid]["type"]) == "staff"
				check(rig.has_muzzle() == staff, "전투 용사 그림: 지팡이만 끝에서 쏨 (%s)" % wid)
				if staff:
					var tip := rig.muzzle_global()
					check(tip.y > hero.global_position.y + 0.5, "전투 용사 그림: 지팡이 끝이 발보다 위 (%.2f)" % (tip.y - hero.global_position.y))
				rig._body.play(&"idle")
				rig._t = rig._breath_sec * 0.5
				rig._update_breath(1.0)
				rig._update_layers()
				var lifted := rig._head.position.y
				check(rig.breath() > 1.0 and is_equal_approx(rig._body.scale.y, rig.breath()), "대기 숨쉬기: 대기 한 장의 몸이 발밑 기준으로 늘어남 (%s, ×%.3f)" % [cls, rig.breath()])
				rig._t = 0.0
				rig._update_breath(1.0)
				rig._update_layers()
				check(is_equal_approx(rig.breath(), 1.0) and rig._head.position.y < lifted, "대기 숨쉬기: 내쉬면 머리도 같이 내려옴 (%s)" % cls)
				rig.play_once(&"attack", 0.25)
				rig._process(0.05)
				check(not rig.pose().is_empty(), "전투 용사 그림: 휘두르는 중에도 무기가 손에 (%s)" % wid)
				rig._t = rig._breath_sec * 0.5
				rig._update_breath(1.0)
				check(is_equal_approx(rig.breath(), 1.0), "대기 숨쉬기: 공격 중에는 숨쉬기 멈춤 (%s)" % cls)
				var nums: Array = rig._indices.get("attack", [])
				if nums.size() > 1:
					rig._body.frame = 1
					var want := EquipPose.vec(rig._rig_frame(int(nums[1])).get("main"), Vector2.ZERO)
					check((rig.pose()["grip"] as Vector2).is_equal_approx(want), "전투 용사 그림: 몸 프레임이 넘어가는 그 순간 무기도 그 프레임 손 자리로 (%s, 한 화면 늦으면 칼이 손에서 떨어져 보임)" % wid)
				battle._cam.position += Vector3(6.0, 0.0, 0.0)
				rig._process(0.0)
				check(not rig._head.no_depth_test and not rig._body.no_depth_test and rig._body.render_priority > 0
						and rig._head.render_priority > rig._body.render_priority
						and rig._over.render_priority > rig._head.render_priority,
						"전투 용사 그림: 화면 가장자리에서도 몸 · 얼굴 · 덮개 순서, 깊이 검사로 앞의 나무 · 타워 · 몬스터에 가려짐 (%s)" % wid)
			get_tree().paused = false
			battle.queue_free()
			await get_tree().process_frame
	Profile.equip_weapon("swordsman", "")
	Profile.equip_weapon("mage", "")


## 로비 [무기] 탭: 카드를 누르면 큰 무기 그림이 그 무기로, 기본 무기 카드는 [기본 무기](못 누름), 장착 대상은 출전 용사
func test_weapon_try_on() -> void:
	Profile.equip_weapon("swordsman", "")
	Profile.select_class("swordsman")
	var page := WeaponPage.new()
	page.size = Vector2(720, 1000)
	add_child(page)
	await get_tree().process_frame
	var starter := GameDB.starter_weapon("swordsman")
	page.view(starter)
	check(page.equip_button.text == "기본 무기" and page.equip_button.disabled, "무기 탭: 들고 있는 기본 무기는 [기본 무기] (못 누름)")
	page.view("obsidian_greatsword")
	check(page.art_view.texture() == WeaponPage.art("obsidian_greatsword") and page.art_view.texture() != null and WeaponPage.target() == "swordsman",
			"무기 탭: 카드를 누르면 큰 그림이 그 무기로, 장착 대상은 출전 용사")
	page.equip_button.pressed.emit()
	check(Profile.worn_weapon("swordsman") == "obsidian_greatsword", "무기 탭: [장착] → 출전 용사의 무기가 바뀜")
	page.equip_button.pressed.emit()
	check(Profile.worn_weapon("swordsman") == starter and page.equip_button.text == "장착", "무기 탭: [해제] → 기본 무기로")
	page.queue_free()
	await get_tree().process_frame


## 한 번에 쏜 탄 여러 발은 한 적을 한 번만 맞힌다 (붙어 있어도 3발 = 3배 피해가 아니다). 남는 탄은 다른 적을 겨눈다
func _check_volley_hits(pool: ObjectPool) -> void:
	var hero := Player.new()
	add_child(hero)
	hero.setup("mage", GameDB.get_class_def("mage"), pool, Rect2(-50, -50, 100, 100), 0.4)
	hero.stats["projectile_count"] = 3.0
	hero.stats["pierce"] = 0.0
	hero.stats["crit_chance"] = 0.0
	hero.global_position = Vector3.ZERO
	var damage := float(hero.stats["damage"])
	var fly := func() -> void:
		for tick: int in 40:
			for p: Projectile in pool._active.values():
				p._physics_process(1.0 / 30.0)
		pool.release_all()
	var shoot := func() -> void:
		hero._attack_cd = 0.0
		hero._auto_attack(0.0)
		hero._fire_pending()
		fly.call()
	var a := _dummy_monster(Vector3(1, 0, 0))
	shoot.call()
	check(is_equal_approx(a.max_hp - a.hp, damage), "여러 발: 바로 앞의 한 적에게 3발을 쏴도 피해는 한 발만큼 (%.0f / %.0f)" % [a.max_hp - a.hp, damage])
	shoot.call()
	check(is_equal_approx(a.max_hp - a.hp, damage * 2.0), "여러 발: 다음 공격은 같은 적을 다시 맞힌다")
	hero.fire_ring(12)
	fly.call()
	check(is_equal_approx(a.max_hp - a.hp, damage * 3.0), "둘레 사격: 12발이 겹쳐도 한 적은 한 번만 맞는다")
	a.hp = a.max_hp
	var foes: Array[Monster] = [a, _dummy_monster(Vector3(-3, 0, 0)), _dummy_monster(Vector3(0, 0, 4))]
	shoot.call()
	check(foes.all(func(m: Monster) -> bool: return is_equal_approx(m.max_hp - m.hp, damage)), "여러 발: 흩어진 세 적에게 한 발씩 나눠 맞힌다")
	for m: Monster in foes:
		m.free()
	hero.free()


## 전투: 여러 장 공격은 타격 프레임에 쏘고(그 전엔 대기), 공속이 빨라지면 애니메이션도 빨라져 공격 간격 안에 끝난다
func test_ground_hits() -> void:
	var pool := ObjectPool.new()
	add_child(pool)
	pool.setup("flat_shot", func() -> Node: return Projectile.new(), 16)
	var layout := GameDB.layout_for_stage("pass_5")
	var deck: Vector2 = layout.bridges()[0].center
	var water := deck + Vector2(2.85, 0)
	var start := Vector3(water.x, layout.height_at(water), water.y)
	var end := Vector3(deck.x, layout.height_at(deck), deck.y)
	check(end.y - start.y > 0.65, "얼음다리: 탄과 슬라임의 반경 합을 넘는 고저 차에서 검사")
	var foe := Monster.new()
	add_child(foe)
	foe.spawn("slime", GameDB.get_monster("slime"), end, 1000.0)
	var runner := SkillRunner.new()
	add_child(runner)
	check(runner._nearest(start, 2.9) == foe and runner._monsters_in(start, 2.9) == [foe]
			and runner._monsters_in(start, 2.7).is_empty(), "기술: 물가에서 다리 위 표적을 바닥 거리로 선택하고 범위 바깥은 제외")
	runner.free()
	for id: String in GameDB.classes:
		var hero := Player.new()
		add_child(hero)
		hero.setup(id, GameDB.get_class_def(id), pool, layout.move_bounds(), 0.4, "", layout)
		hero.stats = HeroLoadout.stats(id, "")
		hero.global_position = start
		var hp := foe.hp
		hero._auto_attack(0.0)
		hero._fire_pending()
		for tick: int in 20:
			for p: Projectile in pool._active.values():
				p._physics_process(1.0 / 30.0)
		check(foe.hp < hp, "다리: %s 물가에서 상판으로 실제 피해" % id)
		pool.release_all()
		if id == "mage":
			foe.position = start + Vector3.RIGHT * 7.5
			hp = foe.hp
			hero._attack_cd = 0.0
			hero._auto_attack(0.0)
			hero._fire_pending()
			for tick: int in 30:
				for p: Projectile in pool._active.values():
					p._physics_process(1.0 / 30.0)
			check(foe.hp < hp and int(hero.stats.projectile_count) == 2, "갈래 사격: 두 발로 멀리 있는 작은 표적을 사이에 두지 않음")
			pool.release_all()
			foe.position = end
			var lost := _dummy_monster(start + Vector3.RIGHT)
			hero._pending_target = lost
			hero._pending_dir = Vector3.RIGHT
			hero._pending_shots.append(0.0)
			var totals: Array = []
			lost.damage_applied.connect(func(_who: Node, _type: String, applied: float, raw: float) -> void: totals.append([applied, raw]))
			lost.hp = 2.0
			lost.take_damage(30.0)
			check(totals == [[2.0, 30.0]], "유효 피해: 마지막 일격에서 남은 체력만 집계")
			lost.free()
			hp = foe.hp
			hero._fire_pending()
			for tick: int in 15:
				for p: Projectile in pool._active.values():
					p._physics_process(1.0 / 30.0)
			check(hp > foe.hp and hero._pending_shots.is_empty(), "발사 준비 중 표적이 사라지면 반대편 생존 표적을 같은 프레임에 타격")
			pool.release_all()
			hero.stats.attack_interval = 0.38
			hero._attack_cd = 0.0
			var swings := [0]
			hero.attacked.connect(func() -> void: swings[0] += 1)
			for tick: int in 600:
				hero._auto_attack(1.0 / 30.0)
				pool.release_all()
			check(swings[0] == ceili(20.0 / 0.38), "용사: 2배속에서 소수 공격 간격을 누적해 20초간 공격 횟수 보존")
		hero.free()
	foe.free()
	_check_volley_hits(pool)
	var far := _dummy_monster(Vector3(5, 0, 0))
	var mid := _dummy_monster(Vector3(3, 0, 0))
	var near := _dummy_monster(Vector3(1, 0, 0))
	for m: Monster in [far, mid, near]:
		m.hit_radius = 0.25
	var shot := pool.acquire() as Projectile
	shot.launch(Vector3.ZERO, Vector3.RIGHT, 60.0, 10.0, 6.0, 1)
	shot._physics_process(0.12)
	check(near.hp == near.max_hp - 10 and mid.hp == mid.max_hp - 10 and far.hp == far.max_hp and pool.active_count() == 0,
			"고속 관통: 마지막 틱도 앞에서부터 두 표적에만 피해")
	shot = pool.acquire() as Projectile
	shot.launch(Vector3.ZERO, Vector3.RIGHT, 60.0, 10.0, 2.4, 2)
	shot._physics_process(0.01)
	shot._physics_process(0.05)
	check(near.hp == near.max_hp - 20 and mid.hp == mid.max_hp - 10 and pool.active_count() == 0,
			"탄 재사용: 같은 적 중복 타격과 사거리 끝을 넘어간 타격 방지")
	for node: Node in [near, mid, far, pool]:
		node.free()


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


## 시즌 픽업: 화면에 적는 배수(boost)만큼 정확히 오르고, 등급별 확률 합은 시즌이 없을 때와 같다. 캐릭터 하나가 확률을 독차지하지 않는다
func _check_pickup_share() -> void:
	var today := Gacha.date_override
	for season: Dictionary in GameDB.gacha_seasons:
		for pool: String in Gacha.POOLS:
			Gacha.date_override = "2030-06-01"
			var tiers := Gacha.rarity_rates(pool)
			var before := {}
			for row: Dictionary in Gacha.rates(pool):
				before[row["item"]] = row["percent"]
			Gacha.date_override = str(season["start"])
			var ok := true
			var up := 0.0
			var most := 0.0
			for row: Dictionary in Gacha.rates(pool):
				most = maxf(most, float(row["percent"]))
				if row["pickup"]:
					up = float(row["percent"]) / float(before[row["item"]])
			var now := Gacha.rarity_rates(pool)
			for rarity: String in tiers:
				ok = ok and absf(float(tiers[rarity]) - float(now[rarity])) < 0.001
			check(ok and absf(up - float(season["boost"])) < 0.001 and (pool != "character" or most < 30.0),
					"뽑기 픽업 %s · %s: 확률이 정확히 %.1f배, 등급별 합은 그대로, 가장 높은 확률 %.1f%%" % [season["id"], pool, up, most])
	Gacha.date_override = today


## 뽑기 규칙: 확률표가 실제 물건 · 등급과 맞고 합이 100%, 천장 안에 최고 등급이 반드시 나오고, 값 · 무료 · 보유 기록이 맞다
func test_gacha_rules() -> void:
	var wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	Gacha.date_override = "2026-12-15"
	var frost := Gacha.season()
	var plain := 0.0
	var boosted := 0.0
	for row: Dictionary in Gacha.rates("character"):
		if str(row["item"]) == "mage":
			boosted = float(row["percent"])
	Gacha.date_override = "2030-06-01"
	for row: Dictionary in Gacha.rates("character"):
		if str(row["item"]) == "mage":
			plain = float(row["percent"])
	check(Gacha.season().is_empty() and Gacha.pickup("character") == "" and Gacha.next_season().is_empty(), "뽑기 시즌: 기간 밖의 날은 시즌 없음 (표 그대로, 픽업 없음)")
	Gacha.date_override = "2026-12-15"
	check(str(frost.get("id", "")) == "frost" and Gacha.pickup("character") == "mage" and str(Gacha.season_at("2026-11-01").get("id", "")) == "harvest"
			and str(Gacha.next_season().get("id", "")) == "ember" and Gacha.days_until(str(frost["end"])) == 27 and Gacha.days_until("2026-12-15") == 0,
			"뽑기 시즌: 12월 15일 = 서리 축제(끝까지 %d일), 다음은 %s, 11월 1일은 수확의 달" % [Gacha.days_until(str(frost["end"])), str(Gacha.next_season().get("id", ""))])
	var first_epic: Dictionary = Gacha.rates("character").filter(func(row: Dictionary) -> bool: return str(row["rarity"]) == "epic")[0]
	check(boosted > plain * 1.8 and bool(first_epic["pickup"]) and str(first_epic["item"]) == "mage",
			"뽑기 픽업: 시즌 픽업의 확률이 오름 (마법사 %.1f%% → %.1f%%), 같은 등급의 맨 위에" % [plain, boosted])
	_check_pickup_share()
	var seasons_ok := GameDB.gacha_seasons.size() >= 2
	for i: int in GameDB.gacha_seasons.size() - 1:
		seasons_ok = seasons_ok and str(GameDB.gacha_seasons[i]["end"]) < str(GameDB.gacha_seasons[i + 1]["start"])
	check(seasons_ok, "뽑기 시즌 표: 날짜 순이고 기간이 겹치지 않음 (%d개)" % GameDB.gacha_seasons.size())
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	var table_ok := GameDB.gacha.size() > 0
	for row: Dictionary in GameDB.gacha:
		var item := str(row["item"])
		var own: Dictionary = GameDB.weapons.get(item, {}) if str(row["pool"]) == "weapon" else GameDB.tower_parts.get(item, {}) if str(row["pool"]) == "part" else {}
		table_ok = table_ok and Gacha.item_exists(str(row["pool"]), item) and (own.is_empty() or str(own.get("rarity", "")) == str(row["rarity"]))
	check(table_ok, "뽑기 표: 모든 줄의 물건이 있고 등급이 무기 · 부품 표와 같음 (%d줄)" % GameDB.gacha.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261213
	for pool: String in Gacha.POOLS:
		var total := 0.0
		for row: Dictionary in Gacha.rates(pool):
			total += float(row["percent"])
		var limit := Gacha.pity_limit(pool)
		var top := Gacha.top_rarity(pool)
		var ids := Gacha.rows(pool).map(func(row: Dictionary) -> String: return str(row["item"]))
		var rolled := Gacha.roll(pool, 2000, rng, 0)
		var dry := 0
		var worst := 0
		var inside := true
		var seen := {}
		for got: Dictionary in rolled["items"]:
			inside = inside and str(got["item"]) in ids
			seen[got["item"]] = true
			dry = 0 if str(got["rarity"]) == top else dry + 1
			worst = maxi(worst, dry)
		check(absf(total - 100.0) < 0.001 and Gacha.cost(pool, 1) > 0 and Gacha.cost(pool, Gacha.ten_count()) <= Gacha.cost(pool, 1) * Gacha.ten_count() and limit > 0,
				"뽑기 %s: 확률 합 %.2f%%, 값이 있고 묶음이 낱개보다 비싸지 않음, 천장 %d회" % [pool, total, limit])
		check(inside and seen.size() == ids.size() and worst < limit and int(rolled["pity"]) == dry,
				"뽑기 %s: 2000번 — 표의 물건만, 전부 한 번은 나옴, 최고 등급 없이 가장 길게 %d번 (천장 %d 미만)" % [pool, worst, limit])
	var forced := Gacha.roll("part", 1, rng, Gacha.pity_limit("part") - 1)
	check(str((forced["items"] as Array)[0]["rarity"]) == Gacha.top_rarity("part") and int(forced["pity"]) == 0, "뽑기 천장: 마지막 한 번은 최고 등급 확정 → 횟수 0 으로")
	Profile.data["wallet"] = { "coins": Gacha.cost("part", 1) * 2, "gems": 0 }
	check(Gacha.free_ready("part") and Gacha.any_free(), "뽑기 무료: 오늘 아직 안 썼으면 남아 있음")
	var free_pull := Gacha.pull("part", 1, rng)
	check(str(free_pull["error"]) == Gacha.OK and bool(free_pull["free"]) and Profile.currency("coins") == Gacha.cost("part", 1) * 2 and not Gacha.free_ready("part"),
			"뽑기 무료: 한 번은 값 없이, 쓰고 나면 오늘은 끝")
	var first: Dictionary = (free_pull["items"] as Array)[0]
	check(bool(first["new"]) and int(first["count"]) == 1 and Profile.owned("part", str(first["item"])) == 1, "뽑기 기록: 처음 얻은 물건은 new, 보유 1")
	var paid := Gacha.pull("part", 1, rng)
	check(str(paid["error"]) == Gacha.OK and not bool(paid["free"]) and Profile.currency("coins") == Gacha.cost("part", 1), "뽑기 값: 무료를 쓴 뒤에는 코인이 1회 값만큼 줄어듦")
	var before := Profile.currency("coins")
	var short := Gacha.pull("part", Gacha.ten_count(), rng)
	check(str(short["error"]) == Gacha.ERR_SHORT and (short["items"] as Array).is_empty() and Profile.currency("coins") == before, "뽑기 값: 모자라면 뽑히지 않고 코인도 그대로")
	check(str(Gacha.pull("nothing", 1, rng)["error"]) == Gacha.ERR_POOL and not Profile.spend("coins", before + 1) and Profile.spend("coins", 0), "뽑기 예외: 없는 묶음 거부, 모자란 값은 치르지 않음")
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	Profile.unlock_all = false
	var own_all: Variant = (GameDB.balance["gacha"] as Dictionary).get("own_everything", false)
	(GameDB.balance["gacha"] as Dictionary)["own_everything"] = false
	var worn_before := Profile.weapon_of("swordsman")
	check(Profile.has("character", "swordsman") and not Profile.has("character", "mage") and Profile.has("weapon", "training_sword") and not Profile.has("weapon", "obsidian_greatsword")
			and Profile.has("part", "base_oak") and not Profile.has("part", "base_crystal"), "보유: 첫 용사 · 기본 무기 · 히어로 타워의 처음 부품은 처음부터, 나머지는 뽑아야")
	check(not Profile.equip_weapon("swordsman", "obsidian_greatsword") and not Profile.equip_part("guardian", "base", "base_crystal") and Profile.weapon_of("swordsman") == ""
			and str(Profile.hero_parts("guardian")["base"]) == "base_oak", "보유: 얻지 못한 무기 · 부품은 장착되지 않음 (저장돼 있던 것도 기본으로)")
	Profile.gain("weapon", "obsidian_greatsword")
	Profile.gain("character", "mage")
	check(Profile.has("weapon", "obsidian_greatsword") and Profile.equip_weapon("swordsman", "obsidian_greatsword") and Profile.has("character", "mage"), "보유: 뽑아서 얻으면 장착 · 출전할 수 있음")
	Profile.equip_weapon("swordsman", "")
	Profile.unlock_all = true
	(GameDB.balance["gacha"] as Dictionary)["own_everything"] = own_all
	Profile.equip_weapon("swordsman", worn_before)
	Gacha.date_override = ""
	Profile.data["wallet"] = wallet
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }


## 초상 규격이나 여백이 바뀌면 눈꺼풀과 손끝 효과가 그림에서 벗어날 수 있다. 원본 픽셀로 확인한다.
func _summon_pose_matches(id: String, rig: Dictionary) -> bool:
	var art := Gacha.item_texture("character", id)
	if art == null or rig.is_empty():
		return false
	var image := Image.new()
	var extent: Array = rig.get("size", [])
	if extent.size() != 2 or image.load_png_from_buffer(FileAccess.get_file_as_bytes(art.resource_path)) != OK:
		return false
	if image.get_size() != Vector2i(int(extent[0]), int(extent[1])):
		return false
	for key: String in ["eye_l", "eye_r", "focus", "hand"]:
		var v: Array = rig.get(key, [])
		if v.size() < 2 or not Rect2i(Vector2i.ZERO, image.get_size()).has_point(Vector2i(roundi(v[0]), roundi(v[1]))):
			return false
		var pixel := image.get_pixel(roundi(v[0]), roundi(v[1]))
		if pixel.a < 0.5 or (key.begins_with("eye") and (v.size() != 4 or pixel.get_luminance() > 0.42)):
			return false
	return rig["eye_l"][0] < rig["eye_r"][0]


## 뽑기 탭: 종류 칸 셋 · 무대 · 확률 표 · 뽑으면 연출이 돌고 스스로 끝남 · 건너뛰기 · 무료 점 · 값이 모자라면 안내
func test_gacha_page() -> void:
	var wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	Gacha.date_override = "2026-12-15"
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	Profile.data["wallet"] = { "coins": 100000, "gems": 0 }
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "tab": "gacha" })
	add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	var page := lobby._gacha_page
	page.animate_switch = false
	var home := page.home
	check(page.is_visible_in_tree() and page.is_home() and home.carousel.slide_count() == Gacha.POOLS.size() + 2 and home.rows.size() == Gacha.POOLS.size()
			and home.carousel.current_id() == GachaHome.SEASON_SLIDE and lobby.tab_badge("gacha"), "뽑기 첫 화면: 배너 %d장(시즌 + 이벤트 + 뽑기마다, 처음은 시즌) · 목록 %d줄, 무료가 남아 [뽑기] 칸에 알림 점" % [home.carousel.slide_count(), home.rows.size()])
	check(GachaHome.free_left() == Gacha.POOLS.size() and not home.free_button.disabled and GachaHome.clock_text(3723) == "01:02:03"
			and GachaHome.seconds_to_reset() > 0 and GachaHome.seconds_to_reset() <= GachaHome.DAY_SEC, "뽑기 이벤트: 매일 무료 %d번 남음, 초기화까지 %s" % [GachaHome.free_left(), GachaHome.clock_text(GachaHome.seconds_to_reset())])
	var before_slide := home.carousel.index()
	home.carousel.go(1)
	var slide_started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - slide_started < 700:
		await get_tree().process_frame
	check(home.carousel.index() == (before_slide + 1) % home.carousel.slide_count() and not home.carousel.is_moving(), "뽑기 캐러셀: 다음 배너로 넘어가 멈춤 (%d → %d)" % [before_slide, home.carousel.index()])
	home.carousel.tap()
	check(not page.is_home() and page.pool() == Gacha.POOLS[0] and page.stage.motif() == "snow" and page.stage.featured_rarity() == Gacha.top_rarity(Gacha.POOLS[0]),
			"뽑기 캐러셀: 배너를 누르면 무대로 — 시즌 분위기(%s), 대표는 가장 높은 등급(%s)" % [page.stage.motif(), page.stage.featured()])
	var preview_wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	var preview_book: Dictionary = (Profile.data["gacha"] as Dictionary).duplicate(true)
	var stage := page.stage
	var poses: Dictionary = JsonIO.read(GachaStage.Portrait.POSES).get("data", {})
	var misaligned: Array[String] = []
	for row: Dictionary in Gacha.rates("character"):
		var hero := str(row["item"])
		if not _summon_pose_matches(hero, poses.get(hero, {})):
			misaligned.append(hero)
	check(misaligned.is_empty(), "뽑기 미리보기: 초상 크기·두 눈·손·빛 위치가 어긋난 용사 %s" % [misaligned])
	for pool: String in Gacha.POOLS:
		page.select_pool(pool)
		var rates := Gacha.rates(pool)
		check(not stage.is_reacting() and stage.feature_index() == 0, "뽑기 미리보기 %s: 종류를 바꾸면 반응 종료·첫 칸으로 초기화" % pool)
		var ordered := not rates.is_empty() and stage.feature_count() == rates.size()
		for row: Dictionary in rates:
			ordered = ordered and stage.featured() == str(row["item"]) and stage.featured_pickup() == bool(row["pickup"])
			stage.step(1)
		check(ordered and stage.featured() == str(rates[0]["item"]), "뽑기 미리보기 %s: 확률표 순서대로 마지막에서 처음까지 순환" % pool)
		stage.step(-1)
		stage.react()
		check(stage.is_reacting() and not rates.is_empty() and stage.featured() == str(rates.back()["item"]), "뽑기 미리보기 %s: 처음에서 이전으로 가면 마지막 물건이 반응" % pool)
	page.select_pool(Gacha.POOLS[0])
	check(not page.reveal.is_playing() and Profile.data["wallet"] == preview_wallet and Profile.data["gacha"] == preview_book,
			"뽑기 미리보기: 이동·반응 중 추첨 없이 재화와 보유·무료·천장 기록 유지")
	page.back_button.pressed.emit()
	check(page.is_home(), "뽑기 무대: [목록] 칸으로 첫 화면에 돌아옴")
	home.free_button.pressed.emit()
	check(not page.is_home() and page.pool() == Gacha.POOLS[0], "뽑기 이벤트: [받기] → 무료가 남은 첫 뽑기로")
	page.show_home(false)
	(home.rows["weapon"] as Button).pressed.emit()
	check(not page.is_home() and page.pool() == "weapon" and page.banner_buttons.size() == Gacha.POOLS.size(), "뽑기 목록: 줄을 누르면 그 무대로, 무대 위에는 종류 칸 %d개" % page.banner_buttons.size())
	(page.banner_buttons["part"] as Button).pressed.emit()
	check(page.pool() == "part" and page.stage.pool() == "part" and page.stage.feature_count() == Gacha.rows("part").size()
			and page.stage.featured_rarity() == Gacha.top_rarity("part"), "뽑기 탭: 칸을 누르면 무대가 그 종류로 (대표는 가장 높은 등급부터)")
	page.rates_button.pressed.emit()
	check(page.is_rates_open() and page.rate_row_count() == Gacha.rows("part").size() + Gacha.rarity_rates("part").size(), "뽑기 확률 표: 모든 물건 + 등급별 합계 %d줄" % page.rate_row_count())
	check(not page.pull(1) and not page.reveal.is_playing(), "확률표를 보는 동안에는 뒤에 있는 뽑기가 실행되지 않음")
	page.close_rates()
	var notices: Array[String] = []
	page.notice_requested.connect(func(text: String) -> void: notices.append(text))
	page.one_button.pressed.emit()
	check(page.reveal.is_playing() and page.reveal.is_waiting() and not page.reveal.is_done() and page.reveal.item_count() == 1 and Profile.currency("coins") == 100000,
			"뽑기 1회: 마법진이 기다림(눌러서 소환), 오늘 첫 번은 무료")
	check(not page.pull(1), "뽑기: 연출이 도는 동안에는 또 뽑히지 않음")
	page.reveal.open()
	check(not page.reveal.is_waiting() and not page.reveal.is_done(), "뽑기 연출: 누르면 차오르기 시작")
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < int(page.reveal.length() * 1000.0) + 400:
		await get_tree().process_frame
	check(page.reveal.is_done() and page.reveal.flipped_count() == 1 and page.reveal.ok_button.is_visible_in_tree(), "뽑기 연출: %.1f초 뒤 스스로 끝나고 단추가 나옴" % page.reveal.length())
	page.reveal.again_button.pressed.emit()
	check(page.reveal.is_playing() and page.reveal.is_waiting() and Profile.currency("coins") == 100000 - Gacha.cost("part", 1), "뽑기 한 번 더: 값을 치르고 연출을 다시")
	var high: Array[Dictionary] = [{ "item": "rune_crit", "rarity": "epic", "pickup": false, "new": true, "count": 1 }]
	page.reveal.play("part", high)
	page.reveal.open()
	var cut_seen := false
	var cut_started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - cut_started < int(page.reveal.length() * 1000.0) + 400:
		cut_seen = cut_seen or page.reveal.cutin_index() == 0
		await get_tree().process_frame
	check(cut_seen and page.reveal.is_done() and page.reveal.cutin_index() == -1, "뽑기 컷인: 높은 등급은 뒤집힐 때 컷인이 돌고, 끝나면 사라짐")
	page.reveal.ok_button.pressed.emit()
	check(not page.reveal.is_playing() and not page.reveal.visible, "뽑기 연출: [확인] 으로 닫힘")
	page.ten_button.pressed.emit()
	await get_tree().process_frame
	page.reveal.skip()
	check(page.reveal.is_done() and page.reveal.item_count() == Gacha.ten_count() and page.reveal.flipped_count() == Gacha.ten_count()
			and Profile.currency("coins") == 100000 - Gacha.cost("part", 1) - Gacha.cost("part", Gacha.ten_count()), "뽑기 %d회: 건너뛰면 모두 뒤집힌 끝 장면" % Gacha.ten_count())
	page.reveal.close()
	check(not (page._dots["part"] as Panel).visible and (page._dots["weapon"] as Panel).visible, "뽑기 무료 점: 쓴 종류는 꺼지고 남은 종류는 켜져 있음")
	(page.banner_buttons["weapon"] as Button).pressed.emit()
	page.ten_button.pressed.emit()
	check(not page.reveal.is_playing() and notices.size() == 1 and notices[0] == T.t("gacha.short.gems"), "뽑기: 보석이 모자라면 연출 없이 안내")
	lobby.queue_free()
	await get_tree().process_frame
	Gacha.date_override = ""
	Profile.data["wallet"] = wallet
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }


## 정해진 결과를 재생해 공개 순서와 경계를 확인한다. 실제 시간이나 추첨 결과에 의존하지 않는다.
func test_gacha_reveal() -> void:
	var saved_book: Dictionary = Profile.data["gacha"]
	Profile.data["gacha"] = { "owned": {}, "pity": { "weapon": 4 }, "free": {} }
	var book: Dictionary = (Profile.data["gacha"] as Dictionary).duplicate(true)
	var wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	check(Profile.tickets("weapon") == 0 and Profile.gacha_pity("weapon") == 4 and Profile.data["gacha"] == book,
			"뽑기권 항목이 없던 저장 파일은 조회만으로 바뀌지 않음")
	var reveal := GachaReveal.new()
	add_child(reveal)
	var common := { "item": "oak_staff", "rarity": "common" }
	var rare := { "item": "royal_blade", "rarity": "rare" }
	var epic := { "item": "starlight_staff", "rarity": "epic" }
	var legend := { "item": "dawn_saber", "rarity": "legend" }
	var ten: Array[Dictionary] = [common, rare, epic, legend, common, rare, common, rare, common, epic]
	reveal.play("weapon", [epic])
	var epic_sec := reveal.length()
	reveal.play("weapon", [legend])
	check(reveal.length() > epic_sec, "뽑기 연출: 전설 한 장은 영웅 한 장보다 길게 공개")
	reveal.play("weapon", ten)
	reveal._process(float(GameDB.bal("gacha.reveal.ready_auto_sec", 5.0)))
	check(not reveal.is_waiting() and reveal.best_rarity() == "legend", "뽑기 연출: 입력이 없어도 자동 시작, 최고 등급은 전설")
	var seals: Array[int] = []
	var cuts: Array[int] = []
	var order_ok := true
	var flipped := 0
	var first_seal_sec := 0.0
	for frame: int in ceili(reveal.length() * 60.0) + 1:
		reveal._process(1.0 / 60.0)
		var seal := reveal.seal_index()
		var cut := reveal.cutin_index()
		var count := reveal.flipped_count()
		order_ok = order_ok and count >= flipped and count <= flipped + 1
		if seal >= 0:
			order_ok = order_ok and cut == -1 and count == seal
			if seals.is_empty():
				first_seal_sec = (frame + 1) / 60.0
			if seals.is_empty() or seals.back() != seal:
				seals.append(seal)
		if cut >= 0:
			order_ok = order_ok and count == cut + 1 and cut in seals
			if cuts.is_empty() or cuts.back() != cut:
				order_ok = order_ok and flipped == cut
				cuts.append(cut)
		flipped = count
	check(order_ok and seals == [2, 3, 9] and cuts == seals, "뽑기 연출: 영웅·전설만 순서대로 봉인 후 공개와 동시에 컷인 (봉인 %s, 컷인 %s)" % [seals, cuts])
	check(reveal.is_done() and flipped == ten.size() and reveal.cutin_index() == -1, "뽑기 연출: 마지막 고등급의 컷인이 끝난 뒤 열 장 모두 공개")
	reveal.play("weapon", ten)
	reveal.open()
	reveal._process(first_seal_sec + 0.01)
	check(reveal.seal_index() == 2, "뽑기 연출: 첫 고등급의 봉인 중 건너뛰기 준비")
	reveal.skip()
	check(reveal.is_done() and reveal.flipped_count() == ten.size() and reveal.seal_index() == -1 and reveal.cutin_index() == -1,
			"뽑기 연출: 봉인 중 건너뛰면 곧바로 결과만 표시")
	var settled := Profile.data.duplicate(true)
	reveal.inspect_card(ten.size())
	check(reveal._inspect < 0 and reveal.ok_button.is_visible_in_tree(), "뽑기 연출: 범위 밖의 카드는 다시 보기를 열지 않음")
	reveal.inspect_card(3)
	reveal._process(0.78)
	check(reveal._inspect == 3 and reveal.is_done() and reveal.flipped_count() == ten.size()
			and not reveal.again_button.is_visible_in_tree() and Profile.data == settled,
			"뽑기 연출: 건너뛴 전설 무기 다시 보기는 재화·지급·뒤집은 수를 바꾸지 않음")
	reveal.play("weapon", [rare])
	check(reveal.is_waiting() and reveal.flipped_count() == 0 and reveal.best_rarity() == "rare" and not reveal.ok_button.is_visible_in_tree(),
			"뽑기 연출: 다시 시작하면 이전 등급·뒤집은 수·결과 단추 초기화")
	reveal.open()
	reveal._process(reveal.length() + 1.0)
	check(reveal.is_done() and reveal.flipped_count() == 1 and reveal.ok_button.is_visible_in_tree(), "뽑기 연출: 한 프레임에 끝까지 지나도 결과와 단추 표시")
	reveal.close()
	reveal.queue_free()
	check(Profile.data["gacha"] == book and Profile.data["wallet"] == wallet, "뽑기 연출: 재생과 건너뛰기로 보유·천장·무료 기록과 재화가 바뀌지 않음")
	Profile.add_tickets("weapon", 2)
	check(Profile.tickets("weapon") == 2 and Profile.gacha_pity("weapon") == 4,
			"뽑기권을 받을 때는 예전 기록을 유지하고 수량을 반영")
	Profile.data["gacha"] = saved_book


## 무기 · 용사 스킬 표 · 강화: 모든 용사 · 무기의 스킬이 표에 있고, 패시브는 강화할수록 세지고, 강화는 코인 · 중복을 정확히 쓴다
func test_hero_skills() -> void:
	var refs_ok := true
	for table: Dictionary in [GameDB.classes, GameDB.weapons]:
		for id: String in table:
			for slot: String in HeroSkills.SLOTS:
				var sid := str((table[id] as Dictionary).get(slot, ""))
				refs_ok = refs_ok and (sid == "" or GameDB.skills.has(sid))
	var hero_full := GameDB.classes.keys().all(func(id: String) -> bool: return HeroSkills.of(GameDB.classes[id], 0).size() == 3)
	check(refs_ok and hero_full and GameDB.skills.size() >= 20, "스킬 표: 용사 · 무기의 스킬이 모두 표에 있고, 용사는 모두 패시브 1 + 자동 2 (%d종)" % GameDB.skills.size())
	var no_art: Array[String] = []
	for sid: String in GameDB.skills:
		if SkillArt.icon(sid) == null:
			no_art.append(sid)
	var fire := SkillArt.icon("fireball")
	check(no_art.is_empty() and fire != null and SkillArt.icon("fireball") == fire and SkillArt.icon("no_such_skill") == null,
			"스킬 아이콘: %d종 모두 그림이 있고 한 번 읽은 그림을 다시 씀, 없는 스킬은 그림 없이 (빠짐 %s)" % [GameDB.skills.size(), no_art])
	var keen: Dictionary = GameDB.skills["sharp_edge"]
	var low := float(HeroSkills.passive_mods(keen, 0)[0]["value"])
	var high := float(HeroSkills.passive_mods(keen, 10)[0]["value"])
	var opened := HeroSkills.of(GameDB.classes["swordsman"], 0).filter(func(s: Dictionary) -> bool: return bool(s["open"])).size()
	var opened_max := HeroSkills.of(GameDB.classes["swordsman"], 10).filter(func(s: Dictionary) -> bool: return bool(s["open"])).size()
	check(is_equal_approx(low, 1.08) and high > low + 0.05 and opened == 2 and opened_max == 3,
			"스킬 강화: 패시브 ×%.2f → +10 에서 ×%.2f, 자동 스킬은 처음 1개 · 강화하면 2개 열림" % [low, high])
	var wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	var gacha_book: Variant = Profile.data.get("gacha", {}).duplicate(true)
	var enhance_book: Variant = Profile.data.get("enhance", {}).duplicate(true)
	Profile.data["enhance"] = { "levels": {}, "spent": {} }
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	var w := "obsidian_greatsword"
	check(Enhance.check("weapon", w) == Enhance.ERR_COINS and Enhance.run("weapon", w) == Enhance.ERR_COINS and Enhance.level("weapon", w) == 0, "강화: 코인이 없으면 실패하고 아무것도 안 바뀜")
	Profile.data["wallet"] = { "coins": 1000000, "gems": 0 }
	var first_cost := Enhance.cost("weapon", w)
	var ran := 0
	while Enhance.run("weapon", w) == Enhance.OK:
		ran += 1
	check(ran == 2 and Enhance.check("weapon", w) == Enhance.ERR_DUPES and Profile.currency("coins") < 1000000 - first_cost,
			"강화: +3 으로 가려면 중복이 필요 (코인만으로 +%d 에서 멈춤)" % ran)
	for i: int in 7:
		Profile.gain("weapon", w)
	while Enhance.run("weapon", w) == Enhance.OK:
		ran += 1
	check(Enhance.level("weapon", w) == Enhance.max_level() and Enhance.check("weapon", w) == Enhance.ERR_MAX and Profile.spent_dupes("weapon", w) == 6
			and Enhance.dupes_have("weapon", w) == 0, "강화: 중복 6개(+3 · +6 · +10)로 +%d 까지, 더는 안 올라감" % Enhance.level("weapon", w))
	check(Enhance.cost("character", "pyromancer") > Enhance.cost("character", "knight"), "강화: 높은 등급일수록 비쌈")
	var before := float(HeroLoadout.stats("swordsman", w)["damage"])
	Profile.data["enhance"] = { "levels": {}, "spent": {} }
	check(before > float(HeroLoadout.stats("swordsman", w)["damage"]) * 1.4, "강화: +10 무기는 공격력이 크게 오름 (%.1f)" % before)
	Profile.data["wallet"] = wallet
	Profile.data["gacha"] = gacha_book
	Profile.data["enhance"] = enhance_book


## 전투: 자동 스킬이 조건대로 터진다 — 공격 N번마다 · 쿨타임마다 · 체력이 낮을 때, 효과(주변 피해 · 회복 · 광폭)가 실제로 들어간다
func test_skill_runner() -> void:
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var hero: Player = battle._players[0]
	var runner: SkillRunner = battle._skills
	check(runner != null and runner.skill_count() >= 1, "스킬: 전투 용사에게 열린 자동 스킬이 붙음 (%d개)" % runner.skill_count())
	var fired: Array[String] = []
	var heard := func(id: String, _at: Vector3, _r: float) -> void: fired.append(id)
	Events.hero_skill_fired.connect(heard)
	var whirl := { "id": "whirl", "def": GameDB.skills["whirl"], "level": 0, "count": 0, "clock": 0.0, "lock": 0.0 }
	runner._runs = [whirl]
	var period := float(GameDB.skills["whirl"]["every"]) * float(hero.stats["attack_interval"])
	hero.attacked.emit()
	runner.advance(period * 0.5)
	var half_left := float(runner.timers()[0][1])
	hero.attacked.emit()
	var early := fired.size()
	runner.advance(period)
	var waiting := float(runner.timers()[0][1])
	var idle := fired.size()
	hero.attacked.emit()
	check(early == 0 and idle == 0 and half_left > 0.0 and is_zero_approx(waiting) and fired == ["whirl"],
			"스킬: 공격 횟수 스킬은 시간으로 충전 — 공격이 없어도 타이머가 흘러 0 에서 준비로 기다리고, 준비 전 공격엔 조용, 준비 뒤 다음 공격에 터짐 (반쯤 %.1f초 남음)" % half_left)
	var meteor := { "id": "earth_slam", "def": GameDB.skills["earth_slam"], "level": 0, "count": 0, "clock": 0.0, "lock": 0.0 }
	runner._runs = [meteor]
	runner._process(float(GameDB.skills["earth_slam"]["every"]) + 0.01)
	check(fired.size() == 2 and fired[1] == "earth_slam", "스킬: 쿨타임 스킬은 그 초가 지나면 터짐")
	var cure := { "id": "second_wind", "def": GameDB.skills["second_wind"], "level": 0, "count": 0, "clock": 0.0, "lock": 0.0 }
	runner._runs = [cure]
	hero.hp = float(hero.stats["max_hp"]) * 0.2
	var low_hp := hero.hp
	runner._process(0.016)
	var healed := hero.hp
	runner._process(0.016)
	check(healed > low_hp and fired.size() == 3, "스킬: 체력이 낮으면 '재기'로 회복 (%.0f → %.0f), 잠금 시간 동안은 다시 안 터짐" % [low_hp, healed])
	var speed := hero.attack_interval()
	var cry := { "id": "battle_cry", "def": GameDB.skills["battle_cry"], "level": 0, "count": 0, "clock": 0.0, "lock": 0.0 }
	runner.fire(cry)
	var fast := hero.attack_interval()
	runner._runs = []
	runner._process(float(GameDB.skills["battle_cry"]["duration"]) + 0.1)
	check(fast < speed and is_equal_approx(hero.attack_interval(), speed), "스킬: '함성' 동안 공격이 빨라졌다가 끝나면 원래대로 (%.2f → %.2f → %.2f)" % [speed, fast, hero.attack_interval()])
	var own_interval := float(hero.stats["attack_interval"])
	hero.stats["attack_interval"] = 0.1
	runner.fire(cry)
	var capped := hero.attack_interval()
	runner._process(float(GameDB.skills["battle_cry"]["duration"]) + 0.1)
	var after_cap := hero.attack_interval()
	hero.stats["attack_interval"] = own_interval
	check(is_equal_approx(capped, 0.08) and is_equal_approx(after_cap, 0.1),
			"스킬: 광폭이 공격 간격 하한(0.08초)에 걸려도 끝나면 정확히 원래 빠르기로 (%.2f → %.2f → %.2f)" % [0.1, capped, after_cap])
	var twins := SkillRunner.new()
	battle.add_child(twins)
	var void_def: Dictionary = GameDB.skills["void_burst"]
	var loadout: Array[Dictionary] = [
		{ "id": "void_burst", "def": void_def, "level": 0, "open": true },
		{ "id": "star_rain", "def": GameDB.skills["star_rain"], "level": 0, "open": true },
		{ "id": "void_burst", "def": void_def, "level": 2, "open": true, "from": "weapon", "weapon": "void_scepter" },
		{ "id": "ring_shot", "def": GameDB.skills["ring_shot"], "level": 0, "open": true, "from": "weapon", "weapon": "starlight_staff" }]
	twins.setup(hero, loadout)
	var rows := twins.timers()
	var before := fired.size()
	var radii: Array[float] = []
	var measured := func(id: String, _at: Vector3, r: float) -> void: radii.append(r)
	var chord_before := int(Sfx.played.get("resonance", 0))
	Sfx._last_ms.erase("resonance")
	Events.hero_skill_fired.connect(measured)
	twins.fire(twins._runs[0])
	Events.hero_skill_fired.disconnect(measured)
	var chord_after := int(Sfx.played.get("resonance", 0))
	var reach := float(void_def.get("radius", 0.0)) * float(GameDB.bal("hero_skills.resonance.reach", 1.0))
	check(twins.skill_count() == 3 and twins.is_resonant("void_burst") and not twins.is_resonant("star_rain") and int(twins._runs[0]["level"]) == 2
			and rows.size() == 3 and bool(rows[0][4]) and str(rows[2][3]) == "weapon" and str(rows[2][5]) == "starlight_staff"
			and fired.size() == before + 1 and radii.size() == 1 and is_equal_approx(radii[0], reach),
			"공명 필살기: 용사 · 무기가 같은 스킬이면 하나로 합쳐 한 번만 터지고 (강화는 높은 쪽) 범위가 넓어짐, 다른 무기 스킬은 그대로 (%d칸)" % twins.skill_count())
	Sfx._last_ms.erase("resonance")
	Events.hero_skill_fired.emit("star_rain", hero.global_position, 1.0)
	check(chord_after == chord_before + 1 and int(Sfx.played.get("resonance", 0)) == chord_after,
			"공명 필살기: 터질 때 스킬 소리 위에 공명음이 한 번 겹치고, 공명이 아닌 스킬엔 안 난다")
	var dock: HudHeroDock = battle._hud.hero
	dock._bind_auto_skills(rows)
	await get_tree().process_frame
	var slots := dock.skill_buttons
	var spread := slots[0].size.x > slots[1].size.x and slots[3].is_empty() and not slots[3].visible
	for i: int in 3:
		for j: int in range(i + 1, 3):
			spread = spread and not slots[i].get_global_rect().intersects(slots[j].get_global_rect())
	check(slots[0].resonance and slots[0].badge == null and not slots[1].resonance and slots[1].badge == null and slots[2].badge != null and spread,
			"전투 기술 칸: 공명 필살기가 모서리 큰 칸, 용사 스킬 다음 무기 스킬(무기 그림 표시), 빈 칸은 숨기고 서로 안 겹침")
	var calm_at_bind := not slots[0].is_popping() and not slots[1].is_popping()
	Events.hero_skill_fired.emit("void_burst", hero.global_position, 1.0)
	check(calm_at_bind and slots[0].is_popping() and not slots[1].is_popping(),
			"전투 기술 칸: 칸을 끼울 때는 튀지 않고, 그 스킬이 실제로 터질 때만 그 칸이 톡 튐")
	twins.queue_free()
	var cure_rows: Array[Array] = [["second_wind", 0.0, 20.0, "character", false, "", "low_hp"]]
	dock._bind_auto_skills(cure_rows)
	dock.skill_buttons[0].set_cooldown(0.0, 20.0)
	var heart_waiting := dock.skill_buttons[0].is_waiting_condition()
	dock.skill_buttons[0].set_cooldown(12.0, 20.0)
	check(heart_waiting and dock.skill_buttons[0].condition == "low_hp" and not dock.skill_buttons[0].is_waiting_condition(),
			"전투 기술 칸: 체력 조건 스킬은 기다리는 동안 준비 빛 대신 하트, 쓴 뒤 잠금 시간엔 남은 초")
	var same := SkillRunner.new()
	battle.add_child(same)
	same.setup(hero, [{ "id": "whirl", "def": GameDB.skills["whirl"], "level": 0, "open": true },
		{ "id": "whirl", "def": GameDB.skills["whirl"], "level": 0, "open": true }])
	check(same.skill_count() == 1 and not same.is_resonant("whirl"), "공명 필살기: 용사와 무기 사이에서만 — 같은 쪽에 같은 스킬이 두 번 있으면 하나만 (공명 아님)")
	same.queue_free()
	var charging := { "id": "whirl", "def": GameDB.skills["whirl"], "level": 0, "charge": 0.0, "clock": 0.0, "lock": 0.0 }
	runner._runs = [charging]
	var whirl_period := float(GameDB.skills["whirl"]["every"]) * float(hero.stats["attack_interval"])
	runner.advance(whirl_period * 0.6)
	var row_before: Array = runner.timers()[0]
	hero.apply_modifier("attack_interval", "mul", 0.5)
	runner.advance(0.0)
	var row_fast: Array = runner.timers()[0]
	hero.apply_modifier("attack_interval", "mul", 2.0)
	var row_after: Array = runner.timers()[0]
	check(is_equal_approx(float(row_before[1]) / float(row_before[2]), float(row_after[1]) / float(row_after[2]))
			and is_equal_approx(float(row_before[1]) / float(row_before[2]), float(row_fast[1]) / float(row_fast[2])) and float(row_fast[1]) < float(row_before[1]),
			"스킬: 공격 횟수 스킬의 충전은 비율이라 광폭(공격 간격 변화)이 시작 · 끝나도 진행도가 줄지 않음")
	for m: Node in get_tree().get_nodes_in_group("monsters"):
		m.remove_from_group("monsters")
	var bolt := { "id": "lightning", "def": GameDB.skills["lightning"], "level": 0, "charge": 0.0, "clock": 0.0, "lock": 0.0 }
	runner._runs = [bolt]
	var shots := fired.size()
	runner.advance(float(GameDB.skills["lightning"]["every"]) + 0.5)
	runner.advance(1.0)
	check(fired.size() == shots and is_zero_approx(float(runner.timers()[0][1])) and is_equal_approx(float(bolt["clock"]), float(GameDB.skills["lightning"]["every"])),
			"스킬: 쿨타임 일격 스킬은 표적이 없으면 헛치지 않고 준비된 채 기다림 (쿨타임이 날아가지 않음)")
	Events.hero_skill_fired.disconnect(heard)
	_check_skill_fx(battle._fx, hero)
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


func _check_skill_fx(fx: BattleFx, hero: Player) -> void:
	var layer := fx.skill_fx
	var modes := {}
	var missing: Array[String] = []
	layer.clear()
	for id: String in GameDB.skills:
		var def: Dictionary = GameDB.skills[id]
		if def.get("kind") != "auto":
			continue
		if not layer.CAST.has(id) or not Sfx._streams.has("skill_" + id):
			missing.append(id)
			continue
		modes[layer.CAST[id][0]] = true
		layer.cast(id, hero.global_position, float(def["radius"]), hero)
	check(missing.is_empty() and modes.size() == layer.CAST.size(), "전투 연출: 자동 스킬별 고유 문양과 음원, 누락 %s" % str(missing))
	for i: int in 72:
		layer.critical(hero.global_position)
		layer.contact("slime", hero.global_position + Vector3.RIGHT * i, hero.global_position)
	layer.tick(0.23)
	layer.tick(0.0)
	check(layer._floor.visible_instance_count == layer.CAP and layer._air.visible_instance_count > layer.CAP
			and layer._air.visible_instance_count <= layer._air.instance_count, "전투 연출: 스킬 중첩과 72개 동시 적중 시에도 표시량 상한 유지")
	var front := layer._stacks.front
	var rear := layer._stacks.back
	check(front.visible_instance_count > 0 and rear.visible_instance_count > 0 and
			front.visible_instance_count + rear.visible_instance_count <= layer.CAP * layer._stacks.MAX_COLUMNS,
			"스킬 단면: 앞뒤 겹 분리와 최대 조각 수 유지")
	layer.tick(1.5)
	layer.tick(0.0)
	check(layer._air.visible_instance_count == 0 and layer._floor.visible_instance_count == 0
			and front.visible_instance_count == 0 and rear.visible_instance_count == 0,
			"전투 연출: 종료 뒤 지면·공중의 잔상 제거")
	var enemy := Monster.new()
	add_child(enemy)
	var pos := hero.global_position + Vector3.RIGHT * 1.7
	enemy.spawn("slime", GameDB.get_monster("slime"), pos, 10.0, PackedVector2Array(), 0.0, hero._layout)
	enemy._swing(Vector3.LEFT, 0.06)
	var poised := enemy._sprite.offset.x > 0.0 and enemy._sprite.scale.y < 1.0
	enemy._swing_age = 0.0
	enemy._swing(Vector3.LEFT, 1.0)
	var lunged := enemy._sprite.offset.x < 0.0 and enemy.global_position == pos
	enemy._swing_age = 0.3
	enemy._swing(Vector3.LEFT, 0.7)
	check(poised and lunged and enemy._sprite.scale.is_equal_approx(Vector3.ONE), "적 공격 예비 동작과 내딛기: 제자리에서 그림만 움직이고 복귀")
	enemy.take_damage(1.0, hero, true, Color.SKY_BLUE, pos)
	enemy._update_flash(0.055)
	var moved := enemy._sprite != null and enemy._sprite.offset.x > 0.0 and enemy.global_position == pos
	enemy._update_flash(0.30)
	check(moved and enemy._sprite.offset.x == 0.0 and enemy._sprite.scale.is_equal_approx(Vector3.ONE),
			"스킬 피격: 시전자 반대쪽으로 그림만 밀리고 충돌 좌표를 유지하며 복귀")
	enemy.free()
	if hero._attack_fx != null:
		hero._attack_fx.hit(hero.global_position, Vector3.RIGHT, Color.WHITE)
		var flashed := hero._attack_fx.visible_instance_count > 0
		hero._attack_fx.tick(1.0)
		check(flashed and hero._attack_fx.visible_instance_count == 0, "전투 연출: 용사 공격 적중광이 사라지면 그리기를 멈춤")


## 타격감: 여러 번 나눠 때리는 스킬 · 늦게 떨어지는 첫 타격 · 3타 콤보 · 쓰러질 때 튕겨 나감 · 화면 흔들림 · 불길 묶음의 상한
func test_combat_feel() -> void:
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var hero: Player = battle._players[0]
	var runner: SkillRunner = battle._skills
	runner._runs = []
	var slime := GameDB.get_monster("slime")
	var foe := Monster.new()
	add_child(foe)
	foe.spawn("slime", slime, hero.global_position + Vector3.RIGHT * 1.5, 1000.0, PackedVector2Array(), 0.0, hero._layout)
	var full := foe.hp
	var pulses: Array[bool] = []
	var heard := func(_id: String, _at: Vector3, _r: float, main: bool) -> void: pulses.append(main)
	Events.hero_skill_pulsed.connect(heard)
	var whirl: Dictionary = GameDB.skills["whirl"]
	runner.fire({ "id": "whirl", "def": whirl, "level": 0 })
	var first := full - foe.hp
	runner.advance(1.0)
	var total := full - foe.hp
	var whole := float(hero.stats["damage"]) * float(whirl["value"]) * HeroSkills.scale(whirl, 0)
	check(first > 0.0 and first < total and absf(total - whole) < 0.001 and pulses.size() == SkillRunner.plan("whirl").size() - 1 and pulses.count(true) == 1,
			"스킬 다단 히트: '회전 베기'가 %d번에 나눠 때리고 총 피해는 그대로 (%.1f → %.1f / %.1f), 결정타는 한 번" % [SkillRunner.plan("whirl").size(), first, total, whole])
	var before := foe.hp
	runner.fire({ "id": "fireball", "def": GameDB.skills["fireball"], "level": 0 })
	var waiting := foe.hp == before and SkillRunner.lead("fireball") > 0.0
	runner.advance(SkillRunner.lead("fireball") + 0.01)
	check(waiting and foe.hp < before, "스킬 다단 히트: '화염구'는 불덩이가 날아가는 %.2f초 뒤에 첫 피해" % SkillRunner.lead("fireball"))
	Events.hero_skill_pulsed.disconnect(heard)
	var share_ok := true
	for id: String in (GameDB.bal("hero_skills.pulses", {}) as Dictionary):
		var sum := 0.0
		for step: Array in SkillRunner.plan(id):
			sum += float(step[1])
		share_ok = share_ok and GameDB.skills.has(id) and (str(GameDB.skills[id]["effect"]) == "frost" or absf(sum - 1.0) < 0.0001)
	check(share_ok, "스킬 다단 히트: 시간표의 피해 몫 합이 1 (둔화 스킬 제외), 모두 있는 스킬")
	var finishers: Array[bool] = []
	var fired := func(_from: Vector3, _to: Vector3, _sec: float, _hue: Color, melee: bool) -> void: finishers.append(melee)
	Events.hero_finisher_fired.connect(fired)
	hero._combo = 0
	hero._combo_idle = 0.0
	for i: int in 4:
		hero._attack_cd = 0.0
		hero._auto_attack(float(hero.stats["attack_interval"]) + 0.01)
	Events.hero_finisher_fired.disconnect(fired)
	check(hero.combo_steps() == 3 and hero.is_finisher(2) and not hero.is_finisher(1) and finishers == [true],
			"기본 공격 콤보: 세 번째 타가 마무리 일격 (세 번 쏘면 한 번, 검은 근접 연출) %s" % str(finishers))
	var victim := Monster.new()
	add_child(victim)
	var spot := hero.global_position + Vector3.RIGHT * 2.2
	victim.spawn("slime", slime, spot, 1.0, PackedVector2Array(), 0.0, hero._layout)
	victim.take_damage(1.0e9, hero, true, Color.SKY_BLUE, hero.global_position, 1.6)
	var left := not victim.is_alive() and not victim.is_in_group("monsters") and victim._dying > 0.0
	victim._physics_process(Monster.DEATH_SEC * 0.6)
	var flying := victim._sprite != null and victim._sprite.offset.x > 0.0 and victim._sprite.modulate.a < 1.0 and victim.global_position == spot
	victim._physics_process(Monster.DEATH_SEC)
	await get_tree().process_frame
	check(left and flying and not is_instance_valid(victim), "처치 연출: 쓰러진 순간 표적에서 빠지고, 그림만 맞은 반대쪽으로 튕겨 나가며 사라진 뒤 정리")
	var cam: Camera3D = battle._cam
	var kick: RefCounted = battle._fx.kick
	kick.add(1.0, Vector2.RIGHT)
	kick.tick(0.016, cam)
	var shaken := absf(cam.h_offset) + absf(cam.v_offset) > 0.0
	for i: int in 120:
		kick.tick(0.016, cam)
	check(shaken and cam.h_offset == 0.0 and cam.v_offset == 0.0 and kick.strength() == 0.0, "화면 흔들림: 큰 타격에 흔들렸다가 잦아들면 카메라가 제자리")
	var marks: RefCounted = battle._fx.skill_fx
	marks.clear()
	var fx: BattleFx = battle._fx
	var first_id := fx._next_text % fx._texts.size()
	var second_id := (first_id + 1) % fx._texts.size()
	for shot: int in 2:
		fx._show_text("14", foe.impact_point(), BattleFx.HIT_TEXT_COLOR, 40, 1.3)
	var readable := true
	for frame: int in 15:
		var a: Rect2 = fx._text_runs[first_id].bounds
		var b: Rect2 = fx._text_runs[second_id].bounds
		readable = readable and not a.intersects(b)
		fx._process(0.016)
	check(readable, "일반 전장: 마법사의 두 발이 같은 자리에 맞아도 두 숫자의 상승 경로가 분리됨")
	var origin := hero.global_position
	var hp_before := hero.hp
	hero.take_damage(2.0, foe)
	hero.take_damage(2.0, foe)
	var hurt_once: bool = hero.hp == hp_before - 2.0 and marks._hits.size() == 2 and kick._punch.x < 0.0
	hero.heal(1.0)
	check(hurt_once and marks._hits.size() == 2, "용사 피격: 무적 중 재타격과 회복은 피해 반응을 중복하지 않음")
	var rig := hero._sprite
	if rig != null:
		rig._process(0.06)
		var compressed := rig.scale.y < 0.95
		rig._process(0.26)
		rig._process(0.02)
		check(compressed and rig.scale.is_equal_approx(Vector3.ONE) and hero.global_position == origin,
				"용사 피격: 카메라 정렬 뒤에도 눌림이 남고, 위치와 크기가 복구됨")
	kick.release(cam)
	marks.clear()
	var contact := foe.impact_point()
	battle._fx._on_blow(contact, Vector3.FORWARD, Color.SKY_BLUE, 2.0)
	var punch: Vector2 = kick._punch
	battle._fx._on_blow(contact, Vector3.RIGHT, Color.GOLD, 1.0)
	check(marks._hits[0].at == contact and marks._hits[1].at == contact and punch.y > 0.0 and kick._punch == punch,
			"마무리 일격: 접촉점에 섬광과 파동이 일치하고 다음 약타가 반동 방향을 덮지 않음")
	marks.clear()
	for n: int in 40:
		marks.shock(contact, Color.GOLD, Vector2.RIGHT, 0.6, 0.2, true)
	var reserve: bool = marks._hits.size() <= marks.HIT_CAP - 6
	marks.tick(0.5)
	marks.tick(0.0)
	check(reserve and marks._hits.is_empty(), "타워 연타에도 용사의 타격과 피격 자리를 남기고 종료 후 정리")
	kick.release(cam)
	marks.charge("frost_nova", hero, 4.0, 0.2)
	marks.charge("frost_nova", hero, 4.0, 0.2)
	marks.charge("meteor", hero, 1.5, 0.2)
	marks.tick(0.1)
	var written: int = marks._seals.size()
	var drawn_seals: int = marks._floor.visible_instance_count
	marks.cast("frost_nova", hero.global_position, 4.0, hero)
	marks.cast("meteor", hero.global_position + Vector3.RIGHT * 3.0, 3.0, hero)
	var handed: bool = marks._seals.size() == 1 and float(marks._seals[0]["let_go"]) >= 0.0
	marks.tick(marks.SEAL_FADE + 0.05)
	marks.charge("lightning", hero, 1.5, 0.2)
	marks.tick(0.6)
	marks.tick(marks.SEAL_FADE + 0.05)
	check(written == 2 and drawn_seals == 2 and handed and marks._seals.is_empty(),
			"시전 마법진: 준비하면 용사 발밑에 하나씩 써지고, 제자리 기술은 이어서 타고 · 멀리 떨어지는 기술과 터지지 않은 준비는 사그라듦")
	marks.clear()
	var plasma: RefCounted = battle._fx.plasma
	plasma.clear()
	for id: String in battle._fx.SKILL_FX.CAST:
		var spec: Array = battle._fx.SKILL_FX.CAST[id]
		plasma.cast(int(spec[0]), hero.global_position, 3.0, spec[1], hero, hero.cast_origin(), 0.1)
		plasma.pulse(int(spec[0]), hero.global_position, 3.0, spec[1], true)
		plasma.halo(hero.global_position, 3.0, spec[1], 0.5, hero)
	plasma.volley(hero.global_position, 12, 0.02, 11.0, 8.0, Color.WHITE)
	for i: int in 40:
		plasma.hit(hero.global_position, Vector3.RIGHT, Color.WHITE, 2.0)
		plasma.puff(hero.global_position, Color.WHITE, 1.0)
	plasma.tick(0.08, cam, hero)
	var drawn: int = plasma._mesh.visible_instance_count
	var capped: bool = plasma.active() <= plasma.RUN_CAP and drawn > 0 and drawn <= plasma.CAP
	plasma.tick(3.0, cam, hero)
	check(capped and plasma.active() == 0 and plasma._mesh.visible_instance_count == 0,
			"불길 묶음: 모든 기술 · 적중 · 처치가 겹쳐도 상한(효과 %d · 판 %d) 안, 끝나면 그리기를 멈춤 (%d장)" % [plasma.RUN_CAP, plasma.CAP, drawn])
	foe.free()
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


func test_shop() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["shop"] = { "bought": {}, "perks": [] }
	check(GameDB.shop_ids().slice(0, 3) == ["vip", "starter", "all_in_one"] and GameDB.shop_ids().size() == 18, "상점: 패키지 3 + 재화 9 + 스페셜 6 을 표 순서대로 (%s)" % str(GameDB.shop_ids()))
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	lobby.select_tab("gacha", false)
	var shop: ShopPage = lobby._shop_page
	check(lobby._pages["gacha"] == shop and shop.section() == "gacha" and lobby._gacha_page == shop.gacha and shop.gacha.is_visible_in_tree(),
			"상점: [상점] 탭은 처음에 뽑기를 보여 줌 (뽑기 화면 그대로)")
	check(T.t("nav.gacha") == "상점", "상점: 하단 탭 이름이 상점")
	shop.show_section("packages")
	check(not shop.gacha.is_visible_in_tree() and shop.buy_buttons.keys().filter(func(k: String) -> bool: return (shop.buy_buttons[k] as Button).is_visible_in_tree()).size() == 3 and (shop.buy_buttons["vip"] as Button).text == "19,000원",
			"상점: [패키지] 칩 → 상품 카드 3장, 가격 단추 (%s)" % (shop.buy_buttons["vip"] as Button).text)
	check(not Profile.has_perk("no_ads") and not lobby._vip_tag.visible and Battle.speed_scale() == 1.0, "상점: 사기 전에는 혜택 · VIP 표시 · 2배속 없음")
	var gems := Profile.currency("gems")
	(shop.buy_buttons["vip"] as Button).pressed.emit()
	check(shop.confirm_open() and Profile.bought("vip") == 0, "상점: 구매 단추는 먼저 확인 창 (아직 지급 안 함)")
	check(shop.confirm_purchase() and Profile.bought("vip") == 1 and Profile.has_perk("no_ads") and Profile.has_perk("speed_x2"),
			"상점: 확인하면 테스트 결제로 지급 — VIP 평생 혜택 2개")
	check(lobby._vip_tag.visible and (shop.buy_buttons["vip"] as Button).disabled and (shop.buy_buttons["vip"] as Button).text == T.t("shop.bought"),
			"상점: 산 뒤 프로필 칩에 VIP, 단추는 구매 완료로 잠김")
	check(not Profile.grant_purchase("vip") and Profile.bought("vip") == 1, "상점: 한 번만 사는 상품은 다시 지급하지 않음")
	var vip_settings := lobby._settings
	check(vip_settings._vip != null and vip_settings._vip.visible and vip_settings._speed_row.visible, "VIP 구매 직후 재접속 없이 프로필 특전과 게임 속도 설정이 표시된다")
	if vip_settings._vip != null:
		vip_settings._vip.speed.set_on(false)
		check(not vip_settings._speed.on and Battle.speed_scale() == 1.0, "VIP 특전에서 끈 배속이 게임 설정과 전투에 반영된다")
		vip_settings._speed.set_on(true)
		check(vip_settings._vip.speed.on and Battle.speed_scale() > 1.0, "게임 설정에서 켠 배속이 VIP 특전에 반영된다")
	shop.ask_purchase("all_in_one")
	check(shop.confirm_open() and shop._confirm_body.text.count(T.t("shop.owned")) == 2 and shop._difference.visible
			and not shop._accept.disabled, "상점: VIP 이후 올인원에는 기존 두 혜택을 표시하고 새 구성품을 받을 수 있음")
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(lobby.current_tab() == "gacha" and shop.section() == "packages" and not shop.confirm_open(), "상점: 뒤로 가면 구매 확인만 닫고 선택한 탭 유지")
	check(not shop.confirm_purchase() and Profile.bought("all_in_one") == 0, "상점: 확인 취소 뒤 늦게 온 탭은 지급 없이 무시")
	Profile.set_setting("battle_speed_x2", true)
	check(Battle.speed_scale() == float(GameDB.bal("shop.battle_speed", 2.0)), "상점: 2배속 혜택 + 설정 켬 → 전투 2배속")
	Profile.set_setting("battle_speed_x2", false)
	check(Battle.speed_scale() == 1.0, "상점: 설정에서 끄면 보통 속도")
	var swords := Profile.owned("weapon", "obsidian_greatsword")
	check(Profile.grant_purchase("starter") and Profile.currency("gems") == gems + 300 and Profile.owned("weapon", "obsidian_greatsword") == swords + 1,
			"상점: 스타터 = 보석 300 + 흑요석 대검 지급 (보석 %d → %d)" % [gems, Profile.currency("gems")])
	check(not ShopPage.contents("all_in_one").is_empty() and ShopPage.contents("all_in_one").size() == 7, "상점: 올인원 구성 줄 7개 (혜택 2 · 보석 · 코인 · 물건 3) %s" % str(ShopPage.contents("all_in_one")))
	check(ShopPage.price_text(1234567) == "1,234,567원", "상점: 가격 쉼표")
	shop.show_section("special")
	check((shop.buy_buttons["hero_tickets"] as Button).is_visible_in_tree() and not (shop.buy_buttons["vip"] as Button).is_visible_in_tree()
			and not (shop.buy_buttons["gems_60"] as Button).is_visible_in_tree(), "상점: [스페셜] 칩 → 스페셜 카드만")
	var t0 := Profile.tickets("character")
	shop.ask_purchase("hero_tickets")
	check(shop.confirm_purchase() and Profile.tickets("character") == t0 + 10, "상점: 용사 소환권 10장 지급")
	var gem_before := Profile.currency("gems")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pulled := Gacha.pull("character", 10, rng)
	check(pulled.get("error", "") == "" and (pulled["items"] as Array).size() == 10 and Profile.tickets("character") == t0 and Profile.currency("gems") == gem_before,
			"뽑기권: 10회 뽑기에 보석 대신 뽑기권 10장을 씀")
	shop.ask_purchase("hero_bundle")
	check(shop.confirm_purchase() and Profile.owned("character", "druid") >= 1, "상점: 용사 묶음 → 네 명 지급")
	var coins_before := Profile.currency("coins")
	shop.ask_purchase("gold_chest")
	check(shop.confirm_purchase() and Profile.currency("coins") == coins_before + 200000, "상점: 골드 상자 → 코인 200,000")
	shop.show_section("gacha")
	lobby.select_tab("battle", false)
	lobby.open_currency_shop()
	check(lobby.current_tab() == "gacha" and shop.section() == "currency", "상점: 위 재화 칩 [+] → 상점의 [재화] 칸")
	check(shop.section() == "currency" and (shop.buy_buttons["gems_650"] as Button).is_visible_in_tree() and not (shop.buy_buttons["vip"] as Button).is_visible_in_tree(),
			"상점: [재화] 칩 → 보석 · 코인 칸만")
	check((shop.buy_buttons["coins_55k"] as Button).text == "보석 250" and (shop.buy_buttons["gems_650"] as Button).text == "11,900원", "상점: 코인은 보석 값, 보석은 원 값으로 표시")
	var g0 := Profile.currency("gems")
	shop.ask_purchase("gems_650")
	check(shop._confirm_title.text == "보석 750" and shop._confirm_body.text == T.t("shop.gem_base", ["650", "100"])
			and shop._confirm_price.text == "11,900원" and shop._confirm_note.visible, "상점: 보너스 포함한 합계, 기본량과 보너스, 테스트 결제 안내")
	check(shop.confirm_purchase() and Profile.currency("gems") == g0 + 750, "상점: 보석 650 + 보너스 100 = 750 지급 (%d → %d)" % [g0, Profile.currency("gems")])
	shop.ask_purchase("gems_650")
	check(shop.confirm_purchase() and Profile.bought("gems_650") == 2, "상점: 재화 상품은 여러 번 살 수 있음")
	var c0 := Profile.currency("coins")
	var g1 := Profile.currency("gems")
	shop.ask_purchase("coins_55k")
	check(shop._accept.text == T.t("shop.exchange") and not shop._confirm_note.visible and not shop.confirm_refund.visible
			and shop._difference.text == T.t("shop.gem_after", [ShopPage.grouped(g1 - 250)]), "상점: 교환에 원화 결제 안내 없이 잔액을 미리 표시")
	check(shop.confirm_purchase() and Profile.currency("gems") == g1 - 250 and Profile.currency("coins") == c0 + 55000, "상점: 코인 55,000 = 보석 250 빠지고 코인 지급")
	Profile.data["wallet"]["gems"] = 10
	var c1 := Profile.currency("coins")
	shop.ask_purchase("coins_120k")
	check(shop.confirm_open() and shop._accept.disabled and shop._difference.text == T.t("shop.gem_short", ["490"]),
			"상점: 잔액 부족 시 모자란 금액과 비활성 교환 단추")
	check(not shop.confirm_purchase() and Profile.currency("gems") == 10 and Profile.currency("coins") == c1, "상점: 보석이 모자라면 아무것도 바뀌지 않음")
	Profile.data["shop"] = { "bought": {}, "perks": [] }
	shop.show_section("packages")
	shop.ask_purchase("vip")
	check(shop.confirm_open() and Profile.grant_purchase("all_in_one"), "상점: VIP 확인 도중 다른 경로로 올인원 획득")
	shop.refresh()
	shop.ask_purchase("vip")
	check(not shop.confirm_open() and not shop.confirm_purchase() and Profile.bought("vip") == 0
			and (shop.buy_buttons["vip"] as Button).disabled and (shop.buy_buttons["vip"] as Button).text == T.t("shop.owned"),
			"상점: 올인원 보유자는 추가 혜택이 없는 VIP를 따로 살 수 없음")
	lobby.queue_free()
	await get_tree().process_frame
	check(Engine.time_scale == 1.0, "상점: 전투 밖에서는 시간 배율 1")
	Profile.data = saved
	Profile._apply_settings()


func test_backend() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	check(Backend.mode() == Backend.MODE_LOCAL and not Backend.busy(), "Backend: 기본은 local (balance backend.mode)")
	var delay_was: Variant = GameDB.balance["backend"]["local_delay_sec"]
	GameDB.balance["backend"]["local_delay_sec"] = 0.25
	Profile.data["wallet"]["gems"] = 10000
	var page := GachaPage.new()
	page.size = Vector2(720, 1100)
	add_child(page)
	await get_tree().process_frame
	page.select_pool("character")
	var busy_seen := []
	Backend.busy_changed.connect(func(on: bool) -> void: busy_seen.append(on))
	var before := Profile.currency("gems") + (0 if Gacha.free_ready("character") else 0)
	check(page.pull(1) and page.waiting() and Backend.busy() and not page.pull(1), "Backend: 늦게 오는 응답 — 뽑기는 기다리는 중이고 또 누르면 무시")
	page.select_pool("weapon")
	check(page.pool() == "character" and page.one_button.disabled and page.ten_button.disabled and page.back_button.disabled, "소환 대기 중에는 종류와 뽑기 버튼을 잠금")
	check(not page.reveal.is_playing() and Profile.currency("gems") == before, "Backend: 응답 전에는 연출도 재화 변화도 없음")
	await get_tree().create_timer(0.4).timeout
	check(not page.waiting() and not Backend.busy() and page.reveal.is_playing() and busy_seen == [true, false], "Backend: 응답이 오면 연출 시작 · 처리 중 신호 켜짐 → 꺼짐 %s" % str(busy_seen))
	check(not page.one_button.disabled and not page.ten_button.disabled and not page.back_button.disabled, "소환 응답 후 버튼 잠금 해제")
	page.queue_free()
	var shop := ShopPage.new()
	shop.size = Vector2(720, 1100)
	add_child(shop)
	await get_tree().process_frame
	shop.show_section("currency")
	shop.ask_purchase("gems_60")
	var gems_before := Profile.currency("gems")
	check(shop.confirm_purchase() and shop.buying() and (shop.buy_buttons["gems_300"] as Button).disabled, "Backend: 구매 요청 중에는 모든 구매 단추 잠김")
	await get_tree().create_timer(0.4).timeout
	check(not shop.buying() and Profile.currency("gems") == gems_before + 60 and not (shop.buy_buttons["gems_300"] as Button).disabled, "Backend: 응답 뒤 지급 · 단추 풀림")
	shop.queue_free()
	GameDB.balance["backend"]["local_delay_sec"] = 1.0
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	Backend.buy("gems_60", func(_r: Dictionary) -> void: pass)
	await get_tree().create_timer(0.3).timeout
	var early := lobby.busy_hint_visible()
	await get_tree().create_timer(0.5).timeout
	var shown := lobby.busy_hint_visible()
	await get_tree().create_timer(0.4).timeout
	check(not early and shown and not lobby.busy_hint_visible(), "Backend: 요청이 busy_hint_sec 넘게 걸리면 로비에 '연결 중', 끝나면 사라짐")
	lobby.queue_free()
	await get_tree().process_frame
	GameDB.balance["backend"]["local_delay_sec"] = delay_was
	Profile.apply_server_state({ "wallet": { "coins": 12.0, "gems": 3.0 }, "gacha": { "owned": { "weapon": { "dawn_saber": 2.0 } }, "pity": { "weapon": 4.0 }, "free": { "weapon": "2026-12-14" }, "tickets": {} },
			"enhance": { "levels": { "weapon": { "dawn_saber": 1.0 } }, "spent": {} }, "story": { "stars": { "forest_1": 3.0 }, "chests": { "forest": [0.0] } },
			"shop": { "bought": { "vip": 1.0 }, "perks": ["no_ads"] }, "stats": { "plays": 2.0, "wins": 1.0, "best_sec": 300.0, "total_kills": 9.0, "total_gold": 40.0 },
			"nickname": "서버용사", "day": "2026-12-14" })
	check(Profile.currency("coins") == 12 and Profile.owned("weapon", "dawn_saber") == 2 and typeof(Profile.data["gacha"]["owned"]["weapon"]["dawn_saber"]) == TYPE_INT
			and Profile.enhance_level("weapon", "dawn_saber") == 1 and Profile.stage_stars("forest_1") == 3 and Profile.chest_claimed("forest", 0)
			and Profile.has_perk("no_ads") and Profile.nickname() == "서버용사" and Gacha.server_day == "2026-12-14" and Gacha.today() >= Gacha.server_day,
			"Backend: 서버 상태를 받아 적음 (JSON 실수 → 정수, 상자 번호 · 혜택 · 닉네임 · 서버 날짜)")
	Gacha.server_day = ""
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func test_dev_mode() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["story"] = { "stars": {}, "stage": "" }
	var last := GameDB.stage_ids().back() as String
	check(not Profile.dev_mode() and not Profile.stage_open(last) and not Profile.chapter_open("castle"), "개발자 모드: 테스트 · 증거 도구(dev_run 아님)에서는 꺼짐 — 잠금 그대로")
	DevReload.enabled = true
	check(Profile.dev_mode() and Profile.stage_open(last) and Profile.chapter_open("pass") and Profile.chapter_open("castle"),
			"개발자 모드: dev_run 실행 + 설정 켬 → 모든 스테이지 · 챕터 열림")
	var page := BattlePage.new()
	page.size = Vector2(720, 1100)
	add_child(page)
	await get_tree().process_frame
	page.show_chapter("castle")
	check(page.stage_map.chapter_open and page._track.modulate.a == 0.0, "개발자 모드: 스테이지가 없는 챕터도 열린 그림, 별 막대는 숨김")
	page.show_chapter(str(GameDB.stages[last]["chapter"]))
	page.select_stage(last)
	check(Profile.current_stage() == last, "개발자 모드: 아직 못 깬 마지막 스테이지도 고를 수 있음")
	page.queue_free()
	Profile.set_setting("dev_mode", false)
	check(not Profile.dev_mode() and not Profile.stage_open(last), "개발자 모드: 설정에서 끄면 다시 잠김")
	Profile.set_setting("dev_mode", true)
	DevReload.enabled = false
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	lobby._settings.nickname_edit.text = "가나다라마바사아자차"
	lobby._settings.save_nickname()
	check(lobby._settings.nickname_edit.text.length() == Profile.NICKNAME_MAX and Profile.nickname() == "가나다라마바사아" and lobby._progress_label.text == "가나다라마바사아", "닉네임: 설정 칸은 8글자까지만 들어가고, 저장하면 칩에 반영")
	var sheet := lobby._settings
	sheet.open_nickname()
	sheet.nickname_edit.text = "새 이름"
	sheet.nickname_edit.text_changed.emit(sheet.nickname_edit.text)
	sheet.refresh_nickname()
	check(sheet.nickname_edit.text == "새 이름" and not sheet._save.disabled and sheet._danger.disabled, "설정: 갱신 때 편집 중인 이름을 유지하고 초기화를 잠금")
	sheet.close_sheet()
	check(sheet._confirm.visible, "설정: 저장하지 않은 이름을 버리기 전에 확인")
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(sheet.visible and not sheet._confirm.visible and sheet.nickname_edit.text == "새 이름", "설정: 뒤로 가면 편집을 계속함")
	sheet._undo.pressed.emit()
	check(sheet.nickname_edit.text == Profile.nickname() and sheet._save.disabled, "설정: 되돌리기 후 중복 저장 방지")
	sheet._danger.pressed.emit()
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(sheet.visible and not sheet._confirm.visible and not sheet._confirmed.is_valid(), "설정: 초기화 확인 취소")
	Profile.apply_server_state({ "nickname": "" })
	check(Profile.nickname() == T.t("profile.default_name") and sheet.nickname_edit.text.is_empty(), "설정: 서버에서 이름을 지우면 기본 이름 반영")
	lobby.queue_free()
	await get_tree().process_frame
	Profile.data["wallet"]["gems"] = 99
	Profile.set_setting("volume", 0.3)
	Profile.wipe()
	check(Profile.currency("gems") == 0 and is_equal_approx(float(Profile.setting("volume")), 0.3), "계정 삭제 뒤 세이브는 처음으로 · 설정은 남김")
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func test_attendance() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var days := GameDB.attendance.size()
	check(days == 7 and bool((GameDB.attendance[days - 1] as Dictionary)["big"]), "출석: 표 7일, 마지막 날은 큰 보상")
	Profile.data["attendance"] = { "count": 0, "last_day": "" }
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["gacha"]["tickets"] = {}
	Gacha.date_override = "2026-12-14"
	check(Profile.attendance_ready() and Profile.attendance_next() == 0, "출석: 처음에는 오늘 받을 수 있고 1일 칸부터")
	var box := {}
	Backend.claim_attendance(func(r: Dictionary) -> void: box["r"] = r)
	var first: Dictionary = box["r"]
	check(bool(first["ok"]) and int(first["day"]) == 1 and Profile.currency("coins") == int(GameDB.attendance[0]["coins"]) and not Profile.attendance_ready(),
			"출석: 받으면 1일 보상 지급 · 오늘은 닫힘")
	Backend.claim_attendance(func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_ALREADY and Profile.attendance_count() == 1, "출석: 같은 날 또 받으면 already, 아무것도 안 바뀜")
	var day := 15
	for i: int in days:
		Gacha.date_override = "2026-12-%02d" % day
		day += 2 if i == 1 else 1
		Backend.claim_attendance(func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.attendance_count() == days + 1 and Profile.attendance_next() == 1 and int((box["r"] as Dictionary)["day"]) == 1,
			"출석: 빠진 날이 있어도 이어서, 표를 다 돌면 다시 1일 (누적 %d)" % Profile.attendance_count())
	check(Profile.tickets("part") == 3 and Profile.tickets("character") == 1, "출석: 뽑기권 보상(5일 재료 3장 · 7일 용사 1장)")
	Profile.data["attendance"] = { "count": 2, "last_day": "2026-12-01" }
	Gacha.date_override = "2026-12-14"
	var sheet := AttendanceSheet.new()
	sheet.size = Vector2(720, 1280)
	add_child(sheet)
	await get_tree().process_frame
	sheet.open()
	check(sheet.cell_state(0) == "claimed" and sheet.cell_state(1) == "claimed" and sheet.cell_state(2) == "today" and sheet.cell_state(3) == "later"
			and not sheet.claim_button.disabled and sheet.claim_button.text == T.t("attendance.claim"), "출석 창: 받은 칸 · 오늘 칸 · 남은 칸, [오늘 보상 받기]")
	var claimed := []
	sheet.claimed.connect(func(d: int) -> void: claimed.append(d))
	sheet.claim_button.pressed.emit()
	check(claimed == [3] and sheet.cell_state(2) == "claimed" and sheet.cell_state(3) == "next" and sheet.claim_button.disabled
			and sheet.claim_button.text.begins_with(T.t("attendance.next", [""]).strip_edges()), "출석 창: 받으면 체크 · 내일 칸 · 단추는 다음 보상까지 시간")
	Profile.data["attendance"] = { "count": days - 1, "last_day": "" }
	sheet.refresh()
	(sheet._cells.back() as Button).pressed.emit()
	sheet.claim()
	check(claimed == [3, days] and sheet.cell_state(days - 1) == "claimed" and sheet.cell_state(0) == "claimed"
			and sheet._hint.text == T.t("attendance.restart"), "출석 창: 마지막 칸을 눌러 받으면 오늘은 모두 완료, 연타해도 한 번만 지급")
	Gacha.date_override = "2026-12-15"
	sheet._process(1.1)
	check(sheet.cell_state(0) == "today" and sheet.cell_state(days - 1) == "later" and not sheet.claim_button.disabled,
			"출석 창: 열린 채 다음 날이 되면 첫 칸부터 다시 시작")
	sheet.queue_free()
	Profile.data["attendance"] = { "count": 0, "last_day": "" }
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	check(lobby._battle_page.side_dot("attendance") and not lobby.attendance_open(), "출석: 받을 수 있으면 지도 옆 배지에 빨간 점, 테스트에서는 저절로 안 열림")
	(lobby._battle_page.side_buttons["attendance"] as Button).pressed.emit()
	check(lobby.attendance_open(), "출석: 배지를 누르면 출석 창")
	lobby._attendance.claim()
	check(not lobby._battle_page.side_dot("attendance"), "출석: 받으면 빨간 점이 꺼짐")
	lobby.queue_free()
	await get_tree().process_frame
	Profile.data["attendance"] = { "count": 0, "last_day": "" }
	DevReload.enabled = true
	Lobby._attendance_auto_day = ""
	Profile.set_setting("terms_agreed", "")
	var auto: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	auto.enter({})
	add_child(auto)
	await get_tree().process_frame
	check(auto.consent.visible and not auto.attendance_open(), "약관: 실제 실행에서 아직 동의 전이면 동의 창이 먼저, 출석 창은 미룸")
	auto.consent.agree_button.pressed.emit()
	check(auto.consent.visible and not Legal.agreed() and auto.consent.agree_button.disabled, "약관: 필수 줄을 고르기 전에는 시작 단추가 잠기고 동의가 남지 않음")
	(auto.consent.ticks["terms"] as Button).button_pressed = true
	(auto.consent.ticks["terms"] as Button).pressed.emit()
	check(auto.consent.agree_button.disabled and not auto.consent.all_tick.button_pressed, "약관: 하나만 고르면 아직 잠김")
	(auto.consent.ticks["privacy"] as Button).button_pressed = true
	(auto.consent.ticks["privacy"] as Button).pressed.emit()
	check(not auto.consent.agree_button.disabled and auto.consent.all_tick.button_pressed, "약관: 둘 다 고르면 [모두 동의하기]도 켜지고 시작할 수 있음")
	auto.consent.tick_all(false)
	check(auto.consent.agree_button.disabled, "약관: [모두 동의하기]를 끄면 다시 잠김")
	auto.consent.tick_all(true)
	auto.consent.agree_button.pressed.emit()
	var opened := auto.attendance_open()
	auto.queue_free()
	await get_tree().process_frame
	var again: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	again.enter({})
	add_child(again)
	await get_tree().process_frame
	check(opened and not again.attendance_open() and not again.consent.visible, "출석: 실제 실행에서는 그날 처음 로비에 오면 (동의한 뒤) 저절로 한 번만 열림, 동의 창은 다시 안 뜸")
	again.queue_free()
	await get_tree().process_frame
	DevReload.enabled = false
	Gacha.date_override = ""
	Gacha.server_day = "2000-01-01"
	var follows := Gacha.today() > "2000-01-01"
	Gacha.server_day = "2999-01-01"
	check(follows and Gacha.today() == "2999-01-01", "서버 날짜: 켜 둔 채 자정이 지나면 시계를 따라가고, 서버가 알려 준 날보다 앞으로는 안 감")
	Gacha.server_day = ""
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func test_daily() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Gacha.date_override = "2026-12-20"
	Profile.data["daily"] = {}
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["attendance"] = { "count": 0, "last_day": "" }
	check(GameDB.mission_ids().size() == 7 and Profile.daily_progress("battle") == 0 and not Profile.daily_claimable(), "일일 미션: 7개, 처음에는 진행 0 · 받을 것 없음")
	var box := {}
	Backend.pull("part", 1, func(r: Dictionary) -> void: box["r"] = r)
	Backend.pull("part", 1, func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.daily_progress("pull") == 1 and str((box["r"] as Dictionary)["error"]) == Backend.ERR_SHORT, "일일 미션: 성공한 뽑기만 센다 (무료 1회 O, 코인 모자람 X)")
	Backend.claim_attendance(func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.daily_done("attend") and Profile.daily_claimable(), "일일 미션: 출석을 받으면 '출석 체크 하기' 끝 → 받을 것 있음")
	Backend.report_battle("", true, { "survived_sec": 300.0, "kills": 320, "gold_earned": 600, "circle_ratio": 1.0 }, func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.daily_progress("battle") == 1 and Profile.daily_progress("win") == 1 and Profile.daily_progress("kills") == 320 and Profile.daily_progress("gold") == 600,
			"일일 미션: 전투 결과로 판 · 승리 · 처치 · 골드를 센다")
	Backend.claim_daily("battles", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_NOT_DONE, "일일 미션: 덜 한 미션은 not_done")
	var coins := Profile.currency("coins")
	Backend.claim_daily("kills", func(r: Dictionary) -> void: box["r"] = r)
	check(bool((box["r"] as Dictionary)["ok"]) and Profile.currency("coins") == coins + int(GameDB.missions["kills"]["coins"]) and Profile.daily_claimed("kills"),
			"일일 미션: 받기 → 보상 · 점수")
	Backend.claim_daily("kills", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_ALREADY, "일일 미션: 두 번은 already")
	Backend.claim_daily_chest(0, func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_LOCKED and Profile.daily_points() == 20, "일일 미션: 점수(20)가 모자라면 상자는 locked")
	for id: String in ["attend", "win", "gold"]:
		Backend.claim_daily(id, func(r: Dictionary) -> void: box["r"] = r)
	Backend.claim_daily_chest(0, func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.daily_points() == 60 and bool((box["r"] as Dictionary)["ok"]) and Profile.daily_chest_claimed(0), "일일 미션: 점수 60 → 40점 상자 열림")
	Profile.daily_bump("pull", 2)
	var sheet := DailySheet.new()
	sheet.size = Vector2(720, 1280)
	add_child(sheet)
	await get_tree().process_frame
	sheet.open()
	var order := DailySheet.ordered()
	check(DailySheet.mission_state("pulls") == "ready" and order[0] == "pulls" and order.back() in ["kills", "attend", "win", "gold"]
			and (sheet.buttons["pulls"] as Button).text == T.t("daily.claim") and (sheet.buttons["battles"] as Button).text == T.t("daily.go")
			and (sheet.buttons["kills"] as Button).disabled, "일일 미션 창: 받을 줄이 위 · 받은 줄은 아래, [받기] / [이동] / [완료]")
	var gone := []
	sheet.go_requested.connect(func(e: String) -> void: gone.append(e))
	(sheet.buttons["battles"] as Button).pressed.emit()
	check(gone == ["battle"] and not sheet.visible, "일일 미션 창: [이동] 은 창을 닫고 그 미션을 하러 감")
	sheet.open()
	(sheet.buttons["pulls"] as Button).pressed.emit()
	check(Profile.daily_claimed("pulls") and (sheet.buttons["pulls"] as Button).disabled, "일일 미션 창: [받기] 누르면 받고 줄이 완료로")
	sheet.queue_free()
	Gacha.date_override = "2026-12-21"
	check(Profile.daily_progress("battle") == 0 and Profile.daily_points() == 0 and not Profile.daily_claimed("kills"), "일일 미션: 다음 날이 되면 처음으로")
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	Profile.daily_bump("enhance", 2)
	lobby._refresh_attendance_dot()
	check(lobby._battle_page.side_dot("daily"), "일일 미션: 받을 것이 있으면 [일일 미션] 배지에 빨간 점")
	(lobby._battle_page.side_buttons["daily"] as Button).pressed.emit()
	check(lobby.daily_open(), "일일 미션: 배지를 누르면 창")
	lobby.show_notice("창 위 안내")
	var low := lobby.notice_anchor()
	lobby._daily.visible = false
	lobby.show_notice("평소 안내")
	check(low > 0.5 and lobby.notice_anchor() < 0.5, "로비 안내: 창이 열려 있으면 아래쪽(창 제목을 가리지 않게), 평소에는 위쪽")
	lobby.open_daily()
	(lobby._daily.buttons["attend"] as Button).pressed.emit()
	check(lobby.attendance_open() and not lobby.daily_open(), "일일 미션: 출석 이동 시 출석 창만 열림")
	lobby._attendance.claim()
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not lobby.attendance_open() and lobby.daily_open() and (lobby._daily.buttons["attend"] as Button).text == T.t("daily.claim"),
			"일일 미션: 출석 후 뒤로 가면 갱신된 미션으로 돌아옴")
	Profile.daily_bump("win", 1)
	lobby._daily.refresh()
	lobby._refresh_attendance_dot()
	var badge: Button = lobby._battle_page.side_buttons["daily"]
	check(badge.accessibility_description == T.t("side.ready", [3]), "일일 미션: 바로 받을 수 있는 세 건만 표시")
	lobby._daily.claim_all_button.pressed.emit()
	var wallet := Profile.currency("gems")
	lobby._daily.claim_all()
	check(Profile.daily_points() == 45 and Profile.daily_chest_claimed(0) and not Profile.daily_claimable()
			and not lobby._battle_page.side_dot("daily") and Profile.currency("gems") == wallet and lobby._daily.claim_all_button.disabled,
			"일일 미션: 모두 받기는 새로 열린 40점 상자까지 한 번만 지급하고 배지 해제")
	var daily_frame: Control = lobby._daily.get_meta("side_frame")
	check(daily_frame.receipt.visible and not daily_frame.caption.visible and daily_frame.receipt.text.contains(T.t("daily.collected", [4])),
			"일일 미션: 일괄 수령 내역은 목록과 버튼을 가리지 않도록 제목 자리에 표시")
	(lobby._daily.get_meta("side_close") as Button).pressed.emit()
	lobby.open_daily()
	check(daily_frame.caption.visible and not daily_frame.receipt.visible, "일일 미션: 다시 열면 수령 내역 대신 원래 제목으로 복귀")
	lobby._daily.go_requested.emit("enhance")
	check(lobby.current_tab() == "character", "일일 미션: 강화 [이동] → 캐릭터 탭")
	lobby.queue_free()
	await get_tree().process_frame
	Gacha.date_override = ""
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func test_events() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Gacha.date_override = "2026-12-14"
	Profile.data["events"] = {}
	Profile.data["daily"] = {}
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["gacha"]["tickets"] = {}
	check(Profile.events_open() == ["frost_trial", "winter_login"] and Profile.events_soon() == ["newyear_trial"], "이벤트: 12/14 진행 중 2개 · 곧 시작 1개 (%s / %s)" % [str(Profile.events_open()), str(Profile.events_soon())])
	check(EventSheet.cards() == ["frost_trial", "winter_login", "season:frost", "newyear_trial"], "이벤트 창 카드: 진행 중 → 뽑기 시즌 → 곧 시작 %s" % str(EventSheet.cards()))
	var box := {}
	Backend.pull("part", 1, func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.event_progress("frost_trial", "pull") == 1 and Profile.event_progress("newyear_trial", "pull") == 0, "이벤트: 행동은 열린 미션 이벤트에만 센다 (곧 시작은 X)")
	Gacha.date_override = "2026-12-15"
	check(Profile.event_progress("frost_trial", "pull") == 1 and Profile.daily_progress("pull") == 0, "이벤트: 다음 날에도 이벤트 진행은 남고 일일 미션은 처음으로")
	Backend.claim_event_mission("frost_trial", "pulls", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_NOT_DONE, "이벤트: 덜 한 미션은 not_done")
	Profile.daily_bump("pull", 19)
	Backend.claim_event_mission("frost_trial", "pulls", func(r: Dictionary) -> void: box["r"] = r)
	check(bool((box["r"] as Dictionary)["ok"]) and Profile.tickets("character") == 1 and Profile.event_mission_claimed("frost_trial", "pulls"), "이벤트: 뽑기 20번 → 용사 뽑기권 1장")
	Backend.claim_event_mission("frost_trial", "pulls", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_ALREADY, "이벤트: 같은 미션 두 번은 already")
	Backend.claim_event_mission("newyear_trial", "battles", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_CLOSED, "이벤트: 시작 전 이벤트는 closed")
	var days := (GameDB.event_login["winter_login"] as Array).size()
	for i: int in days:
		Gacha.date_override = "2026-12-%02d" % (16 + i)
		Backend.claim_event_login("winter_login", func(r: Dictionary) -> void: box["r"] = r)
		Backend.claim_event_login("winter_login", func(r: Dictionary) -> void: box["r"] = r)
	Gacha.date_override = "2026-12-30"
	check(Profile.event_login_count("winter_login") == days and not Profile.event_login_ready("winter_login") and Profile.tickets("character") == 4,
			"출석 이벤트: 하루 한 번씩 7일 (같은 날 두 번은 안 됨) · 끝까지 받으면 더 없음 · 7일째 용사 뽑기권 3장")
	Gacha.date_override = "2027-01-20"
	check(Profile.events_open().is_empty() and not Profile.events_claimable(), "이벤트: 기간이 끝나면 목록에서 빠짐")
	Gacha.date_override = "2026-12-14"
	Profile.data["events"] = {}
	Profile.daily_bump("win", 5)
	var sheet := EventSheet.new()
	sheet.size = Vector2(720, 1280)
	add_child(sheet)
	await get_tree().process_frame
	sheet.open()
	check(sheet.selected == "frost_trial" and sheet.chip_dot("frost_trial") and sheet.chip_dot("winter_login") and not sheet.chip_dot("newyear_trial"),
			"이벤트 창: 받을 것이 있는 첫 카드로 열림 · 칩의 빨간 점")
	check((sheet.buttons["win"] as Button).text == T.t("daily.claim") and (sheet.buttons["battles"] as Button).text == T.t("daily.go"), "이벤트 창: 미션 이벤트 = 미션 줄 [받기] / [이동]")
	(sheet.buttons["win"] as Button).pressed.emit()
	check(Profile.event_mission_claimed("frost_trial", "win") and not sheet.chip_dot("frost_trial"), "이벤트 창: [받기] → 받고 칩 점이 꺼짐")
	sheet.select("winter_login")
	check(sheet.login_button != null and not sheet.login_button.disabled and sheet._cells.size() == days, "이벤트 창: 출석 이벤트 = 날짜 칸 + [오늘 보상 받기]")
	sheet.login_button.pressed.emit()
	check(Profile.event_login_count("winter_login") == 1 and sheet.login_button.disabled, "이벤트 창: 출석 받으면 단추는 내일까지 잠김")
	sheet.select("season:frost")
	var gone := []
	sheet.go_requested.connect(func(a: String) -> void: gone.append(a))
	check(sheet._banner.title_text() == Gacha.season_name(Gacha.season()) and sheet.buttons.has("go_gacha"), "이벤트 창: 뽑기 시즌 카드 = 픽업 + [뽑으러 가기]")
	(sheet.buttons["go_gacha"] as Button).pressed.emit()
	check(gone == ["pull"] and not sheet.visible, "이벤트 창: [뽑으러 가기] → 상점 뽑기로")
	sheet.open("newyear_trial")
	check(sheet._banner.period_text().contains(T.t("event.starts", ["12/28"])) and (sheet.buttons["battles"] as Button).disabled, "이벤트 창: 곧 시작 카드는 D-n · 시작 날 · 잠긴 미리 보기")
	Gacha.date_override = "2027-01-11"
	sheet.open("winter_login")
	sheet.claim_login()
	sheet._process(1.1)
	check(sheet.login_button.disabled and sheet.login_button.text.contains(T.t("event.last")) and not sheet.chip_dot("winter_login"),
			"출석 이벤트: 종료일에 받으면 다음 날까지의 시간을 표시하지 않음")
	Gacha.date_override = "2026-12-14"
	Profile.data["events"]["winter_login"]["login"] = { "count": 1, "last_day": Gacha.today() }
	sheet.queue_free()
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	var quiet := lobby._battle_page.side_dot("event")
	Profile.daily_bump("battle", 10)
	lobby._refresh_attendance_dot()
	check(not quiet and lobby._battle_page.side_dot("event"), "이벤트: 받을 것이 없으면 점 없음, 생기면 [이벤트] 배지에 빨간 점")
	(lobby._battle_page.side_buttons["event"] as Button).pressed.emit()
	check(lobby.events_open(), "이벤트: 배지를 누르면 이벤트 창")
	lobby.queue_free()
	await get_tree().process_frame
	Gacha.date_override = ""
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


## PC 테스터 빌드(내보내기 기능 tester)만 첫 실행 때 지원 우편 한 통 — 붉은 보석 (balance tester.mail), 한 번만. 다른 빌드에는 없다
func test_tester_gift() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var was_tester := TesterGift.enabled
	var gift := int((GameDB.bal("tester.mail", {}) as Dictionary).get("gems", 0))
	Profile.data["mail"] = { "items": [], "next_id": 1, "welcomed": false }
	TesterGift.enabled = false
	Profile.ensure_welcome_mail()
	TesterGift.ensure(Profile.data["mail"])
	check(Profile.local_mails().size() == 1 and not Profile.local_mails().any(func(m: Dictionary) -> bool: return str(m["kind"]) == "tester"),
			"테스터 선물: 일반 빌드에는 테스터 우편이 없음 (환영 선물만)")
	Profile.data["mail"] = { "items": [], "next_id": 1, "welcomed": false }
	TesterGift.enabled = true
	Profile.ensure_welcome_mail()
	TesterGift.ensure(Profile.data["mail"])
	Profile.ensure_welcome_mail()
	TesterGift.ensure(Profile.data["mail"])
	var tester := Profile.local_mails().filter(func(m: Dictionary) -> bool: return str(m["kind"]) == "tester")
	check(gift == 3000 and tester.size() == 1 and int((tester[0] as Dictionary)["gems"]) == gift and Profile.local_mails().size() == 2,
			"테스터 선물: 테스터 빌드는 환영 선물 + 붉은 보석 %d개 우편 한 통 (두 번 불러도 한 통)" % gift)
	if tester.size() == 1:
		var before := Profile.currency("gems")
		Profile.claim_local_mail(int((tester[0] as Dictionary)["id"]))
		check(Profile.currency("gems") == before + gift, "테스터 선물: 받으면 붉은 보석 %d → %d" % [before, Profile.currency("gems")])
	TesterGift.enabled = was_tester
	Profile.data = saved
	Profile.save_now()


## 서버 모드: 약관에 동의하기 전에는 아무 요청도 나가지 않고(계정을 만들지 않고), 동의한 뒤에 로그인한다. 서버가 모르는 동의는 한 번 보낸다
func test_consent_gate() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var session := "user://test_consent_session.json"
	var sent := func() -> int:
		return Backend.impl().get_children().filter(func(n: Node) -> bool: return n is HTTPRequest).size()
	DevReload.enabled = true
	Profile.set_setting("terms_agreed", "")
	Backend.use_mode(Backend.MODE_HTTP, "http://127.0.0.1:9", session)
	var box := {}
	Backend.sync(func(r: Dictionary) -> void: box["r"] = r)
	check(str((box.get("r", {}) as Dictionary).get("error", "")) == Backend.ERR_OFFLINE and int(sent.call()) == 0 and not Backend.busy(),
			"약관 http: 동의 전에는 서버에 아무것도 보내지 않음 (계정을 만들지 않음)")
	DevReload.enabled = false
	check(not Legal.pending(), "약관 http: 동의 창이 뜨지 않는 실행(테스트 · 증거 도구)은 막지 않음")
	DevReload.enabled = true
	Legal.agree()
	Backend.sync()
	check(int(sent.call()) == 1, "약관 http: 동의하면 게스트 로그인을 보냄")
	Backend.use_mode(Backend.MODE_HTTP, "http://127.0.0.1:9", session)
	var http: HttpBackend = Backend.impl()
	http._player_id = "p1"
	http._token = "t1"
	http._push_consent({ "terms": Legal.version() })
	http._push_consent({})
	check(int(sent.call()) == 0, "약관 http: 서버가 이미 알거나 옛 서버면 동의를 보내지 않음")
	http._push_consent({ "terms": "" })
	http._push_consent({ "terms": "2000-01-01" })
	check(int(sent.call()) == 1, "약관 http: 서버가 모르는 동의는 한 번만 보냄")
	http._player_id = "p2"
	http._push_consent({ "terms": "" })
	check(int(sent.call()) == 2, "약관 http: 다른 계정으로 바뀌면 그 계정에도 남김")
	Backend.use_mode(Backend.MODE_LOCAL)
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session))
	DevReload.enabled = false
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


## 네이티브 리뷰 플러그인(FiveReview) 흉내: 청한 수를 세고 신호만 낸다
class FakeReview extends Object:
	signal review_done(ok: bool)
	var asked := 0

	func request() -> void:
		asked += 1


## 첫 클리어 축하 선물(balance story.clear_gifts)은 깬 사람 모두에게 한 번, 스토어 리뷰 창(ReviewPrompt)은 그 기기에 있을 때만 따로 — 서로 조건이 아니다 (Play 정책)
func test_clear_gift_review() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["mail"] = { "items": [], "next_id": 1, "welcomed": true }
	Profile.data["story"] = { "stars": {}, "stage": "" }
	Profile.data["paid"] = []
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["gacha"]["tickets"] = {}
	Profile.set_setting(ReviewPrompt.ASKED, false)
	var box := {}
	var win := func(id: String) -> void:
		Backend.report_battle(id, true, { "circle_ratio": 1.0, "survived_sec": 300.0 }, func(r: Dictionary) -> void: box["r"] = r)
	var gifts := func() -> Array:
		return Profile.local_mails().filter(func(m: Dictionary) -> bool: return str(m["kind"]) == "clear")
	win.call("forest_1")
	check((gifts.call() as Array).is_empty(), "첫 클리어 선물: 1-1 에는 없음")
	win.call("forest_2")
	var got: Array = gifts.call()
	check(bool((box["r"] as Dictionary)["first_clear"]) and got.size() == 1 and MailSheet.render((got[0] as Dictionary)["title"]) == T.t("mail.clear.title", ["1-2"]),
			"첫 클리어 선물: 1-2 를 처음 깨면 우편 한 통")
	win.call("forest_2")
	Profile.reset_story()
	win.call("forest_1")
	win.call("forest_2")
	check((gifts.call() as Array).size() == 1, "첫 클리어 선물: 다시 깨도 · 이야기를 처음부터 해도 한 번만")
	var before := [Profile.currency("coins"), Profile.currency("gems"), Profile.tickets("character")]
	Backend.claim_mail(int((got[0] as Dictionary)["id"]), func(r: Dictionary) -> void: box["r"] = r)
	check([Profile.currency("coins"), Profile.currency("gems"), Profile.tickets("character")] == [int(before[0]) + 1000, int(before[1]) + 500, int(before[2]) + 1],
			"첫 클리어 선물: 코인 1000 · 붉은 보석 500 · 용사 소환권 1장")
	check(not ReviewPrompt.due("forest_2"), "리뷰 창: 플러그인이 없는 기기(PC · iOS)에는 없음 (선물은 간다)")
	var fake := FakeReview.new()
	Engine.register_singleton(ReviewPrompt.NATIVE, fake)
	check(ReviewPrompt.due("forest_2") and not ReviewPrompt.due(""), "리뷰 창: 1-2 를 깬 뒤 이기고 돌아왔을 때만")
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "cleared": "forest_2", "notice": "x" })
	add_child(lobby)
	await get_tree().process_frame
	var prompts := lobby.get_children().filter(func(n: Node) -> bool: return n is ReviewPrompt)
	check(prompts.size() == 1, "리뷰 창: 차례가 되면 로비에 붙음")
	var prompt: ReviewPrompt = prompts[0]
	prompt._process(9.0)
	check(fake.asked == 0, "리뷰 창: 지도 연출 · 알림 중에는 기다림")
	lobby._battle_page.stage_map.finish_celebration()
	lobby._notice_t = 0.0
	lobby.open_mail()
	prompt._process(9.0)
	check(fake.asked == 0, "리뷰 창: 우편함이 열려 있으면 기다림")
	lobby._mail.hide()
	prompt._process(9.0)
	await get_tree().process_frame
	check(fake.asked == 1 and not is_instance_valid(prompt), "리뷰 창: 다 끝나면 한 번 청하고 사라짐")
	fake.review_done.emit(false)
	check(ReviewPrompt.due("forest_2"), "리뷰 창: 오류였으면 다음에 다시")
	ReviewPrompt.request()
	fake.review_done.emit(true)
	check(fake.asked == 2 and not ReviewPrompt.due("forest_2"), "리뷰 창: 끝났으면 다시 묻지 않음")
	lobby.queue_free()
	await get_tree().process_frame
	Engine.unregister_singleton(ReviewPrompt.NATIVE)
	fake.free()
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func test_mail_invite() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["mail"] = { "items": [], "next_id": 1, "welcomed": false }
	Profile.data["mail_unclaimed"] = 0
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["gacha"]["tickets"] = {}
	var box := {}
	Backend.sync(func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.mail_unclaimed() == 1 and Profile.local_mails().size() == 1, "우편함: 새 세이브에는 환영 선물 우편 한 통 (local)")
	Backend.sync(func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.local_mails().size() == 1, "우편함: 환영 선물은 한 번만")
	Profile.add_local_mail("admin", { "ko": "점검 보상", "en": "Maintenance" }, { "ko": "고마워요" }, { "gems": 100, "items": "character:paladin" })
	Backend.mail_list(func(r: Dictionary) -> void: box["r"] = r)
	var list: Array = (box["r"] as Dictionary)["mails"]
	check(list.size() == 2 and int((list[0] as Dictionary)["id"]) == 2 and MailSheet.render((list[0] as Dictionary)["title"]) == "점검 보상"
			and MailSheet.render((list[1] as Dictionary)["title"]) == T.t("mail.welcome.title"), "우편함: 새것 먼저, 글은 언어별 글 · 글자 표 키 둘 다")
	var welcome_id := int((list[1] as Dictionary)["id"])
	Backend.claim_mail(welcome_id, func(r: Dictionary) -> void: box["r"] = r)
	var welcome: Dictionary = GameDB.bal("mail.welcome", {})
	check(bool((box["r"] as Dictionary)["ok"]) and Profile.currency("coins") == int(welcome["coins"]) and Profile.tickets("character") == 1 and Profile.mail_unclaimed() == 1,
			"우편함: 받기 → 보상 · 남은 수 하나 줄어듦")
	Backend.claim_mail(welcome_id, func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_ALREADY, "우편함: 두 번은 already")
	var paladins := Profile.owned("character", "paladin")
	Backend.claim_all_mail(func(r: Dictionary) -> void: box["r"] = r)
	check(int((box["r"] as Dictionary)["count"]) == 1 and Profile.owned("character", "paladin") == paladins + 1 and Profile.mail_unclaimed() == 0, "우편함: 모두 받기 · 물건(용사)도 지급")
	var sheet := MailSheet.new()
	sheet.size = Vector2(720, 1280)
	add_child(sheet)
	await get_tree().process_frame
	Profile.add_local_mail("admin", { "ko": "새 우편" }, { "ko": "내용" }, { "coins": 10 })
	sheet.open()
	check(sheet.mails().size() == 3 and not (sheet.buttons[3] as Button).disabled and (sheet.buttons[1] as Button).disabled and not sheet.claim_all_button.disabled,
			"우편함 창: 받지 않은 것 [받기] · 받은 것 잠김 · [모두 받기]")
	(sheet.buttons[3] as Button).pressed.emit()
	check(Profile.mail_unclaimed() == 0 and sheet.claim_all_button.disabled, "우편함 창: [받기] 누르면 받고 목록이 다시 그려짐")
	var before := Profile.currency("coins")
	for i: int in MailSheet.PAGE_SIZE + 1:
		Profile.add_local_mail("admin", { "ko": "선물 %d" % i }, { "ko": "내용" }, { "coins": 10 })
	sheet.open()
	check(sheet.buttons.size() == MailSheet.PAGE_SIZE and sheet._prev.disabled and not sheet._next.disabled, "우편함: 첫 쪽의 편지만 생성")
	sheet._next.pressed.emit()
	check(not sheet._prev.disabled and sheet._next.disabled and sheet.buttons.has(4), "우편함: 마지막 쪽에 남은 미수령 편지를 표시")
	sheet.claim_all_button.pressed.emit()
	sheet.claim_all()
	check(Profile.mail_unclaimed() == 0 and Profile.currency("coins") == before + 10 * (MailSheet.PAGE_SIZE + 1)
			and sheet.claim_all_button.disabled, "우편함: 둘째 쪽에서도 전체 편지를 한 번만 지급")
	sheet.queue_free()
	var invite := InviteSheet.new()
	invite.size = Vector2(720, 1280)
	add_child(invite)
	await get_tree().process_frame
	invite.open()
	check(invite.info.is_empty() and invite._status.text == T.t("invite.offline") and invite._steps.get_child_count() == (GameDB.bal("invite.milestones", []) as Array).size(),
			"친구 초대 창: 서버 없이는 안내 한 줄 + 보상 안내만")
	invite._fill({ "code": "ABCD2345", "friends": 3, "list": [{ "nickname": "새친구" }], "redeemed": false, "can_redeem": true, "max_friends": 50,
			"milestones": [{ "friends": 1, "coins": 10000, "sent": true }, { "friends": 3, "gems": 300, "sent": true }, { "friends": 5, "tickets": "character:3", "sent": false }],
			"invitee": { "gems": 300 }, "inviter": { "gems": 200 } })
	var copied := []
	invite.notice_requested.connect(func(t: String) -> void: copied.append(t))
	invite.copy_code()
	check(copied == [T.t("invite.copied")] and InviteSheet.share_text("ABCD2345").contains("ABCD2345") and invite._redeem_row.visible,
			"친구 초대 창: [코드 복사] → 코드가 든 초대 글 · 안내 (창 없는 테스트에는 클립보드가 없다) · 등록 칸 보임")
	invite.code_edit.text = "abcd"
	invite.code_edit.text_changed.emit("abcd")
	check(invite.code_edit.text == "ABCD", "친구 초대 창: 코드는 대문자로")
	invite._accept_paste(InviteSheet.share_text("Ｋ７Ｍ２－ＱＨ９Ｘ"))
	check(invite.code_edit.text == "K7M2QH9X" and not invite.redeem_button.disabled, "친구 초대: 전체 초대 글의 전각 문자와 구분 기호를 정리")
	invite._accept_paste("abcd")
	check(invite.code_edit.text.is_empty() and invite.redeem_button.disabled, "친구 초대: 붙여넣기 실패 뒤 이전 코드 등록 차단")
	invite.queue_free()
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	Profile.add_local_mail("admin", { "ko": "알림" }, { "ko": "x" }, {})
	lobby._refresh_attendance_dot()
	check(lobby._battle_page.side_dot("mail"), "우편함: 받지 않은 우편이 있으면 [우편함] 배지에 빨간 점")
	(lobby._battle_page.side_buttons["mail"] as Button).pressed.emit()
	(lobby._battle_page.side_buttons["invite"] as Button).pressed.emit()
	check(lobby.mail_open() and lobby.invite_open(), "우편함 · 친구 초대: 배지를 누르면 창")
	lobby.queue_free()
	await get_tree().process_frame
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


## 계정 잇기 (docs/SERVER.md "계정"): local 은 서버가 필요하다는 안내 · 로그인 창 다리(SignIn) · 서버 응답 읽기 · 계정 창의 상태 · 인계 코드 · 고르기 화면 · 설정 창 / 동의 창 입구.
## 서버와 끝까지는 python tools/verify/server_e2e.py (연결 · 불러오기 · 합치기 · 인계)
func test_account() -> void:
	var box := {}
	Backend.account_info(func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_OFFLINE, "계정: local 에서는 서버가 있어야 한다 (offline)")
	Backend.use_transfer_code("ABCD-EFGH-JKLM-NPQR", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_OFFLINE, "계정: local 인계 코드도 offline")
	check(Backend.server_arg(PackedStringArray(["--dev-reload", "--server=https://api.example.com"])) == "https://api.example.com" and Backend.server_arg(PackedStringArray(["--dev-reload"])) == "",
			"개발 실행: --server=<주소> 면 서버 모드, 없으면 balance 대로")
	var usable := SignIn.usable(["apple", "google", "test"])
	check(usable == [SignIn.GOOGLE, SignIn.TEST] and not SignIn.supported(SignIn.APPLE) and SignIn.web(SignIn.GOOGLE) and not SignIn.web(SignIn.TEST),
			"로그인 창: Google 은 웹 로그인이라 어디서나, Apple 은 플러그인 전에는 없음, 디버그 실행은 test 도 (서버가 받는 것과 겹치는 것)")
	check(SignIn.usable(["test"]) == [SignIn.TEST], "로그인 창: 서버가 Google 을 안 받으면 그 줄이 없다")
	var kit := { "selected_class": "mage", "heroes": { "h1": { "base": "b2" } }, "presets": { "h1": { "index": 1, "sets": [{}, { "base": "b2" }] } },
			"hero_deck": ["h1"], "weapons": { "mage": "w3" }, "story": { "stars": {}, "stage": "1-4" }, "wallet": { "coins": 99 } }
	var sent := LoadoutSync.pack(kit)
	var back: Variant = JSON.parse_string(JSON.stringify(sent))
	var fresh := { "selected_class": "", "heroes": {}, "presets": {}, "hero_deck": [], "weapons": {}, "story": { "stars": {}, "stage": "" }, "wallet": { "coins": 0 } }
	LoadoutSync.unpack(fresh, back)
	check(not sent.has("wallet") and fresh["selected_class"] == "mage" and fresh["hero_deck"] == ["h1"] and fresh["weapons"] == { "mage": "w3" }
			and (fresh["story"] as Dictionary)["stage"] == "1-4" and typeof((fresh["presets"]["h1"] as Dictionary)["index"]) == TYPE_INT and int(fresh["wallet"]["coins"]) == 0,
			"장착 저장: 고른 것 · 부품 · 세트 · 덱 · 무기 · 스테이지만 묶고, 서버를 거쳐도 그대로 (세트 번호는 정수, 지갑은 안 건드림)")
	LoadoutSync.unpack(fresh, { "hero_deck": "망가진 값", "weapons": null })
	check(fresh["hero_deck"] == ["h1"] and fresh["weapons"] == { "mage": "w3" }, "장착 저장: 모양이 틀린 서버 값은 무시")
	check(LoadoutSync.digest({ "a": 1, "b": 2 }) == LoadoutSync.digest({ "b": 2, "a": 1 }), "장착 저장: 순서만 다른 묶음은 같은 것으로")
	check(SignIn.supported(SignIn.GOOGLE) and SignIn.supported(SignIn.GOOGLE) == (SignIn.web(SignIn.GOOGLE) or SignIn.native(SignIn.GOOGLE)),
			"로그인 창: Google 은 게임 안 창이든 브라우저든 늘 된다 (둘 중 하나)")
	check(not SignIn.native(SignIn.GOOGLE) and SignIn.web(SignIn.GOOGLE) and not Engine.has_singleton(SignIn.NATIVE),
			"로그인 창: 네이티브 플러그인이 없는 PC 는 Google 을 브라우저로 (Android 는 FiveSignIn 의 게임 안 창)")
	check(SignIn.usable(["apple"]).is_empty(), "로그인 창: 서버가 test 를 안 받으면 보일 로그인이 없다")
	SignIn.test_subject = "tester"
	SignIn.request(SignIn.TEST, "nonce-123", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["token"]) == "test.tester.nonce-123", "로그인 창: test 토큰 = test.<계정>.<서버의 일회용 값>")
	SignIn.request(SignIn.APPLE, "n", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == SignIn.ERR_UNAVAILABLE, "로그인 창: 안 되는 로그인은 login_unavailable")
	SignIn.test_subject = ""
	var blank := HttpBackend.account_of(null)
	var read := HttpBackend.summary_of({ "nickname": "용사", "stars": 12.0, "heroes": 3.0, "gems": 50.0, "paid": true, "last_seen": "2026-12-16T03:00:00.000Z" })
	check(bool(blank["guest"]) and (blank["providers"] as Array).is_empty() and int(read["stars"]) == 12 and str(read["last_seen"]) == "2026-12-16" and bool(read["paid"]),
			"계정: 서버 응답 읽기 (빠진 칸은 게스트 · 숫자는 정수 · 마지막 접속은 날짜만)")
	check(not HttpBackend.transient(HTTPRequest.RESULT_SUCCESS, 501) and HttpBackend.transient(HTTPRequest.RESULT_SUCCESS, 503) and HttpBackend.transient(HTTPRequest.RESULT_CANT_CONNECT, 0),
			"Backend: 501(서버에 아직 없는 기능)은 다시 보내지 않고 바로 오류, 503 · 끊김은 다시")
	check(AccountSheet.format_code("abcd efgh2345jklm") == "ABCD-EFGH-2345-JKLM" and AccountSheet.format_code("ab0O1Icd") == "ABCD",
			"인계 코드: 대문자 · 네 글자씩 · 헷갈리는 0 O 1 I 는 뺀다")

	var sheet := AccountSheet.new()
	sheet.size = Vector2(720, 1280)
	add_child(sheet)
	await get_tree().process_frame
	sheet.open()
	check(sheet.account.is_empty() and sheet.status_text() == T.t("account.offline") and not sheet.load_button.is_visible_in_tree(), "계정 창: 서버 없이는 안내 한 줄만")
	sheet._fill({ "guest": true, "providers": [], "transfer_code": false, "available": ["apple", "test"], "merge_ready_at": "" })
	check(sheet.status_text() == T.t("account.guest") and sheet.provider_buttons.keys() == ["test"] and (sheet.provider_buttons["test"] as Button).text == T.t("account.link")
			and sheet.make_code_button.text == T.t("account.make_code") and not sheet._code_plate.visible and sheet.load_button.is_visible_in_tree(),
			"계정 창: 게스트 경고 · 이 기기에서 되는 로그인만 [연결] · [인계 코드 만들기] · 불러오기 칸")
	sheet.shown_code = "ABCD-EFGH-JKLM-NPQR"
	sheet._fill({ "guest": false, "providers": ["test"], "transfer_code": true, "available": ["test"], "merge_ready_at": "" })
	check(sheet.status_text() == T.t("account.linked", [T.t("account.provider.test") + " · " + T.t("account.provider.transfer")])
			and (sheet.provider_buttons["test"] as Button).text == T.t("account.unlink") and sheet._code_plate.visible and sheet._code_label.text == "ABCD-EFGH-JKLM-NPQR"
			and sheet.make_code_button.text == T.t("account.remake_code") and sheet._code_note.text == T.t("account.code_warn"),
			"계정 창: 연결된 수단 목록 · [해제] · 방금 만든 코드 판 + 경고 · [새 코드로 바꾸기]")
	var notices: Array[String] = []
	sheet.notice_requested.connect(func(t: String) -> void: notices.append(t))
	sheet.copy_code()
	check(notices.back() == T.t("account.copied"), "계정 창: [복사] → 안내 (창 없는 테스트에는 클립보드가 없다)")
	sheet.shown_code = ""
	sheet._fill({ "guest": false, "providers": ["test"], "transfer_code": false, "available": ["test"], "merge_ready_at": "" })
	(sheet.provider_buttons["test"] as Button).pressed.emit()
	check((sheet.provider_buttons["test"] as Button).text == T.t("account.unlink_confirm") and notices.back() == T.t("account.unlink_last"),
			"계정 창: 마지막 로그인 [해제] 는 한 번 더 눌러야 (게스트가 된다는 안내)")
	(sheet.provider_buttons["test"] as Button).pressed.emit()
	check(notices.back() == NetText.error(Backend.ERR_OFFLINE), "계정 창: 두 번째 누름 → 서버로 (local = offline 안내)")
	sheet.code_edit.text = "abcdefgh"
	sheet.code_edit.text_changed.emit("abcdefgh")
	check(sheet.code_edit.text == "ABCD-EFGH", "계정 창: 코드 칸은 치는 대로 대문자 · 네 글자씩")
	sheet.load_code()
	check(notices.back() == T.t("account.err.short"), "계정 창: 짧은 코드는 보내지 않고 안내")

	var mine := { "nickname": "", "stars": 5, "heroes": 2, "gems": 20, "last_seen": "2026-12-16", "paid": true }
	var other := { "nickname": "본계정", "stars": 30, "heroes": 9, "gems": 500, "last_seen": "2026-12-01", "paid": false }
	sheet.show_conflict({ "ticket": "t", "via": "test", "guest": true, "can_merge": true, "must_merge": true, "merge_ready_at": "", "mine": mine, "other": other })
	check(sheet.choose_view.visible and not sheet.main_view.visible and sheet.merge_button.visible and not sheet.switch_button.visible
			and sheet._choose_note.text == T.t("account.conflict.must_merge") and sheet._cards.get_child_count() == 2 and not sheet.close_button.visible,
			"고르기: 결제한 게스트는 [합치기]만 (두 계정 카드 · [닫기] 대신 [취소] 하나)")
	sheet.show_conflict({ "ticket": "t", "via": "test", "guest": true, "can_merge": true, "must_merge": false, "merge_ready_at": "", "mine": mine, "other": other })
	check(sheet.merge_button.visible and sheet.switch_button.visible and sheet.switch_button.text == T.t("account.switch_guest")
			and sheet._choose_note.text == T.t("account.conflict.merge_note", [int(GameDB.bal("account.merge_cooldown_days", 30))]), "고르기: 게스트는 [합치기] · [불러오기만]")
	sheet.switch_button.pressed.emit()
	check(sheet.switch_button.text == T.t("account.switch_confirm"), "고르기: 게스트 진행을 버리는 [불러오기만] 은 한 번 더 눌러야")
	sheet.show_conflict({ "ticket": "t", "via": "test", "guest": true, "can_merge": false, "must_merge": false, "merge_ready_at": "2027-01-15T03:00:00.000Z", "mine": mine, "other": other })
	check(not sheet.merge_button.visible and sheet.switch_button.visible and sheet._choose_note.text == T.t("account.conflict.locked", ["2027-01-15"]),
			"고르기: 30일 제한이면 합치기 없이 언제 다시 되는지")
	sheet.show_conflict({ "ticket": "t", "via": "test", "guest": false, "can_merge": false, "must_merge": false, "merge_ready_at": "", "mine": mine, "other": other })
	check(sheet.switch_button.text == T.t("account.switch_main") and sheet._choose_note.text == T.t("account.conflict.not_guest"), "고르기: 본 계정끼리는 바꾸기만 (지금 계정은 남는다)")
	sheet.cancel_button.pressed.emit()
	check(sheet.main_view.visible and not sheet.choose_view.visible and sheet.conflict.is_empty() and sheet.close_button.visible, "고르기: [취소] → 처음 화면 ([닫기] 다시 보임)")
	var changed: Array[String] = []
	sheet.changed.connect(func(t: String) -> void: changed.append(t))
	sheet._on_outcome({ "ok": true, "error": "", "result": "merged", "account": {}, "conflict": {} }, "test")
	check(changed == [T.t("account.done.merged")] and not sheet.visible, "계정 창: 합쳐지면 창을 닫고 로비에 '합쳤어요'")
	sheet._on_outcome({ "ok": false, "error": "not_found" }, "transfer")
	check(notices.back() == T.t("account.err.not_found") and AccountSheet.error_text("weird") == NetText.error("weird"), "계정 창: 아는 오류는 글자 표, 모르는 것은 공통 안내")
	sheet.queue_free()

	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	var manage_shown := false
	for node: Node in lobby._settings.find_children("*", "Button", true, false):
		if (node as Button).text == T.t("settings.account_manage"):
			manage_shown = (node as Button).is_visible_in_tree() or (node.get_parent() as Control).visible
	check(not manage_shown and not lobby.consent.load_button.visible, "계정: local 에서는 설정 창 [계정 연결] · 동의 창 [이전 계정 불러오기] 가 없다")
	lobby.open_account()
	check(lobby.account_open() and lobby.overlay_open(), "계정: 로비가 계정 창을 연다 (창이 열린 것으로 셈)")
	lobby._account.code_edit.text = "ABCD"
	lobby._account.shown_code = "TEST"
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not lobby.account_open() and lobby._account.code_edit.text.is_empty() and lobby._account.shown_code.is_empty(), "계정: 뒤로 가면 인계 코드와 입력 내용을 비움")
	lobby.queue_free()
	await get_tree().process_frame

## 약관 · 정책: 처음 동의 창 · 설정 창 링크 · 사업자 한 줄 · 상점 청약철회 안내 (web/landing 과 같은 주소)
func test_legal() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	check(Legal.url("terms") == "https://5defense.com/terms/" and Legal.url("refund") == "https://5defense.com/refund/" and Legal.url("support") == "https://5defense.com/support/",
			"약관: 링크는 웹사이트의 /terms/ · /refund/ · /support/ (%s)" % Legal.url("terms"))
	for page: String in Legal.PAGES:
		check(FileAccess.file_exists("res://web/landing" + str(Legal.PAGES[page]) + "index.html"),
				"약관: 게임이 여는 '%s' 페이지가 웹사이트에 있음" % page)
	Profile.set_setting("terms_agreed", "")
	check(not Legal.agreed(), "약관: 처음에는 동의 전")
	Legal.agree()
	check(Legal.agreed() and str(Profile.setting("terms_agreed")) == str(GameDB.bal("legal.terms_version", "")), "약관: 동의하면 지금 버전이 남음")
	Profile.set_setting("terms_agreed", "2000-01-01")
	check(not Legal.agreed(), "약관: 버전이 오르면 다시 동의 전 (동의 창이 다시 뜬다)")
	check(Legal.business_line().contains(str(GameDB.bal("legal.business_reg", "x"))) and Legal.business_line().contains(str(GameDB.bal("legal.mail_order", "x"))),
			"약관: 사업자 한 줄에 사업자등록번호 · 통신판매업 신고번호 (%s)" % Legal.business_line())
	check(FileAccess.get_file_as_string(WebRates.PATH) == WebRates.html(),
			"약관: 웹사이트 확률 정보 페이지가 게임 확률표와 같음 (다르면 <godot> --headless --path . res://tools/web_rates.tscn 으로 다시 만든다)")
	for locale: String in WebRates.LOCALE_PAGES:
		check(FileAccess.get_file_as_string(str(WebRates.LOCALE_PAGES[locale])) == WebRates.page(locale),
				"약관: 웹사이트 %s 확률 페이지(일본 · 중화권)가 게임 확률표와 같음 (res://tools/web_rates.tscn 으로 다시 만든다)" % locale)
	var pick_season: Dictionary = GameDB.gacha_seasons[0]
	Gacha.date_override = str(pick_season["start"])
	var boosted := 0.0
	for row: Dictionary in Gacha.rates("character"):
		if bool(row["pickup"]):
			boosted = float(row["percent"])
	Gacha.date_override = ""
	check(boosted > 0.0 and FileAccess.get_file_as_string(WebRates.PATH).contains("%.2f%%" % boosted), "약관: 확률 페이지에 시즌 픽업의 오른 확률 (%.2f%%)" % boosted)
	var web := FileAccess.get_file_as_string("res://web/landing/index.html")
	check(web.contains(str(GameDB.bal("legal.business_reg", "x"))) and web.contains(str(GameDB.bal("legal.mail_order", "x"))),
			"약관: 웹사이트 맨 아래 사업자 정보와 게임 설정(balance legal)이 같음")
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	check(lobby.consent != null and not lobby.consent.visible, "약관: 테스트 실행에서는 동의 창이 저절로 뜨지 않음 (저절로 뜨는 창 규칙)")
	lobby.consent.visible = true
	lobby.consent.tick_all(true)
	lobby.consent.agree_button.pressed.emit()
	check(not lobby.consent.visible and Legal.agreed() and not lobby._attendance.visible, "약관: [동의하고 시작하기] → 창이 닫히고 동의가 남음")
	var labels: Array[String] = []
	for node: Node in lobby._settings.find_children("*", "Button", true, false):
		labels.append((node as Button).text)
	check(labels.has(T.t("legal.terms")) and labels.has(T.t("legal.privacy")) and labels.has(T.t("legal.refund")) and labels.has(T.t("legal.support")),
			"약관: 설정 창에 이용약관 · 개인정보 · 환불 · 고객 지원 링크")
	lobby.select_tab("gacha", false)
	var shop: ShopPage = lobby._shop_page
	Profile.data["shop"] = { "bought": {}, "perks": [] }
	shop.ask_purchase("gems_60")
	check(shop.confirm_open() and shop.confirm_refund.visible and shop.confirm_refund.text == T.t("shop.refund_note"), "약관: 현금 상품 구매 창에 청약철회 제한 안내")
	shop._cancel()
	var gem_item := ""
	for id: String in GameDB.shop_ids():
		if str(GameDB.shop[id]["pay"]) == "gems":
			gem_item = id
			break
	shop.ask_purchase(gem_item)
	check(shop.confirm_open() and not shop.confirm_refund.visible, "약관: 보석으로 사는 상품에는 안내 없음 (%s)" % gem_item)
	shop._cancel()
	lobby.queue_free()
	await get_tree().process_frame
	Profile.data = saved
	Profile.save_now()


func test_raid() -> void:
	var suite := preload("res://tests/raid_checks.gd").new()
	suite.run(check)
	_check_raid_guardian()
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["story"] = { "stars": {}, "stage": "forest_1" }
	Profile.data["raid"] = {}
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "boss_ready": true })
	add_child(lobby)
	await get_tree().process_frame
	check(lobby._boss.visible and lobby._boss.launch_button.disabled, "레이드: 잠긴 계정은 전장도만 확인")
	var selected := lobby._battle_page.stage_id
	Profile.data["story"]["stars"][str(GameDB.bal("boss.unlock_stage", ""))] = 1
	lobby._boss.refresh()
	check(not lobby._boss.launch_button.disabled and lobby._battle_page.stage_id == selected, "레이드: 개방 후 이야기 위치를 유지한 채 출전 가능")
	lobby.queue_free()
	await get_tree().process_frame
	var before: Dictionary = Profile.data.duplicate(true)
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "swordsman", "mode": "boss", "stage_id": "forest_3" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var started := battle.state == Battle.State.RUNNING and battle.raid != null and battle.raid.timeline != null
	check(started and battle.stage_id.is_empty() and battle._layout.map_id == GameDB.bal("boss.map_id", "")
			and not battle.raid.battle_id.is_empty(), "레이드: 별도 맵과 승인된 판 ID로 전투 시작")
	if started:
		var raid := battle.raid
		var minimap := battle._hud.header.minimap
		check(minimap != null and minimap.raid == raid.timeline, "레이드: 전장과 미니맵이 같은 종판 판정 사용")
		var floor_y := battle._layout.height_at(Vector2.ZERO)
		var flat := true
		for p: Vector2 in [raid.timeline.pads[0], raid.timeline.pads[1], raid._body, raid._body + Vector2.LEFT * 2.6,
				raid._body + Vector2.RIGHT * 2.6, raid._body * 0.5]:
			flat = flat and is_equal_approx(battle._layout.height_at(p), floor_y)
		check(flat, "레이드: 보스 발밑과 두 종판, 수호석이 한 높이의 바닥을 공유")
		var approaches := battle._layout.bridges().size() == 2
		for side: String in ["west", "east"]:
			var gate := battle._layout.gate_position("north" + side)
			var ridge: Vector2 = battle._layout.nodes[side + "_ridge"]
			approaches = approaches and absf(gate.distance_to(ridge) - 8.55) < 0.001
		check(approaches, "레이드: 두 관문에서 첫 갈림길까지 진입 거리와 양쪽 다리 유지")
		check(battle._wallet.gold == int(raid.cfg.start_gold) and battle._supplies.on_kill({ "is_boss": true }) == 0,
				"레이드: 시작 골드와 보스 처치 보급 제외")
		var shrines := MapLayout.points(battle._layout.terrain.landmarks)
		check(battle._builder.can_place(shrines[0]) != TowerBuilder.Result.OK and battle._builder.can_place(shrines[1]) != TowerBuilder.Result.OK,
				"레이드: 두 비석이 실제로 보이는 지점에 타워 중복 설치 금지")
		var sites := MapLayout.points(raid.cfg.sites)
		var can_build := sites.size() == 5
		for site: Vector2 in sites:
			can_build = can_build and battle._builder.can_place(site) == TowerBuilder.Result.OK
		check(can_build and raid.placement(raid.timeline.pads[0]) == MapLayout.Block.BELL
				and raid.placement(raid.timeline.pads[1]) == MapLayout.Block.BELL and raid.placement(raid._body) == MapLayout.Block.BELL,
				"레이드: 추천 다섯 곳 설치 가능, 보스와 종판 설치 금지")
		_check_raid_supply(battle)
		var results := []
		var collect := func(_won: bool, _reason: String, body: Dictionary) -> void: results.append(body)
		Events.battle_ended.connect(collect)
		battle.pause()
		var paused_at := raid.timeline.elapsed
		await get_tree().process_frame
		check(battle.state == Battle.State.PAUSED and raid.timeline.elapsed == paused_at, "레이드: 일시정지 중 울림 시계 고정")
		raid.quit()
		raid.quit()
		Events.battle_ended.disconnect(collect)
		check(battle.state == Battle.State.ENDED and results.size() == 1 and results[0].outcome == "quit" and results[0].gold_earned == 0
				and results[0].raid_battle_id == raid.battle_id, "레이드: PAUSED에서 포기하면 결과 한 번, 전투 골드 전환 없음")
		var isolated := int(Profile.RaidRules.record(Profile.data.raid).get("plays", 0)) == 1
		for key: String in ["stats", "wallet", "story", "endless", "daily", "events"]:
			isolated = isolated and before[key] == Profile.data[key]
		check(isolated, "레이드: 전용 판수만 증가, 지갑·일반 기록·이야기·무한·공통 미션 유지")
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func _check_raid_guardian() -> void:
	var circle := MagicCircle.new()
	var blocked := Events.is_blocking_signals()
	Events.set_block_signals(true)
	circle.setup(100.0, 1.6, 0.3, GameDB.layout_for_raid())
	var core := circle._raid_core
	circle.take_damage(75.0)
	circle._process(0.1)
	var hit: Variant = core.get_shader_parameter("state") if core != null else null
	circle.heal(50.0)
	circle._process(0.1)
	Events.set_block_signals(blocked)
	var healed: Variant = core.get_shader_parameter("state") if core != null else null
	var tree := core.get_shader_parameter("tree") as Texture2D if core != null else null
	check(circle._grove == null and tree != null and tree.resource_path == "res://art/terrain/landmarks/volcanic_guardian.png",
			"레이드: 전용 수호 나무 원화를 연결하고 숲의 잎은 겹쳐 그리지 않음")
	check(hit is Vector3 and is_equal_approx(hit.x, 0.1) and is_equal_approx(hit.y, 0.25) and hit.z > 0.0,
			"레이드: 수호 나무에 남은 체력 25%와 피격 신호 반영")
	check(healed is Vector3 and is_equal_approx(healed.x, 0.2) and is_equal_approx(healed.y, 0.75) and healed.z < 0.0,
			"레이드: 수호 나무에 회복한 체력 75%와 치유 신호 반영")
	circle.free()


## 전투 시계와 생성기를 60초까지 함께 진행한다. 2회차 마지막 틱의 타격이 보급에 막히지 않아야 한다.
func _check_raid_supply(battle: Battle) -> void:
	var raid := battle.raid
	var clock := raid.timeline
	var spawned := []
	var on_spawn := func(gate: String) -> void: spawned.append(gate)
	Events.gate_spawned.connect(on_spawn)
	var step := 1.0 / 30.0
	for i: int in 1802:
		if battle.state != Battle.State.RUNNING:
			break
		var at := clock.pads[clock.first] if clock.time < 5.0 else Vector2.ZERO
		battle._players[0].global_position = Vector3(at.x, 0.0, at.y)
		battle._physics_process(step)
		if clock.complete():
			raid.keeper.take_damage(99999.0)
		raid._physics_process(step)
	Events.gate_spawned.disconnect(on_spawn)
	check(spawned.count("northwest") == 4 and spawned.count("northeast") == 6 and battle._spawner.alive_count() == 10,
			"레이드: Ⅰ·Ⅱ 실제 마물 생성 수와 관문, 이전 회차 마물 유지")
	var upgrade := battle._hud.upgrade
	check(battle.elapsed == 60.0 and clock.broken and clock.hp == 4200 and battle.state == Battle.State.CHOOSING_UPGRADE
			and get_tree().paused and battle._supplies.pending == 0 and not upgrade.pending_cards.is_empty(),
			"레이드: 60초 껍질 파괴를 먼저 반영하고 보급 한 번")
	if not upgrade.pending_cards.is_empty():
		upgrade.pick(upgrade.pending_cards[0])
	battle._physics_process(step)
	raid._physics_process(step)
	check(battle.state == Battle.State.RUNNING and not get_tree().paused and battle._supplies.pending == 0
			and clock.phase == 3 and clock.index == 3 and clock.time < 0.1 and battle._wallet.gold == 60,
			"레이드: 보급을 고른 뒤에만 다음 회차 시작, 예고 시간과 골드 유지")


func test_endless() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	check(EndlessPlan.ring_at(0.0) == 1 and EndlessPlan.ring_at(59.9) == 1 and EndlessPlan.ring_at(60.0) == 2 and is_equal_approx(EndlessPlan.ring_left(45.0), 15.0),
			"긴 밤: 60초 = 고리 하나 (0초 = 고리 1)")
	check(is_equal_approx(EndlessPlan.hp_mul(1), 1.0) and is_equal_approx(EndlessPlan.hp_mul(3), pow(float(GameDB.bal("endless.hp_growth", 1.12)), 2))
			and EndlessPlan.rate_mul(500) == float(GameDB.bal("endless.rate_cap", 3.0)), "긴 밤: 체력은 고리마다 복리, 등장 빠르기는 상한까지")
	var r1 := EndlessPlan.entries(1)
	var r5 := EndlessPlan.entries(5)
	var r10 := EndlessPlan.entries(10)
	var bosses := func(list: Array[Dictionary]) -> int: return list.filter(func(e: Dictionary) -> bool: return str(e["monster"]) == "golem_boss").size()
	check(not r1.is_empty() and r1.all(func(e: Dictionary) -> bool: return float(e["start"]) >= 0.0 and float(e["end"]) <= 60.0) and bosses.call(r1) == 0,
			"긴 밤: 고리 1 시간표는 0~60초, 보스 없음 (%d줄)" % r1.size())
	check(bosses.call(r5) == 1 and bosses.call(r10) == 2 and r5.all(func(e: Dictionary) -> bool: return float(e["start"]) >= 240.0 and is_equal_approx(float(e["hp"]), EndlessPlan.hp_mul(5))),
			"긴 밤: 5고리마다 보스 · 10고리는 재앙(보스 2), 고리 5 시간표는 240초부터 체력 배수와 함께")
	check(EndlessPlan.clock(694.0) == "11:34" and EndlessPlan.clock(3725.0) == "1:02:05", "긴 밤: 시간 표기")
	Profile.data["story"] = { "stars": {}, "stage": "" }
	check(not EndlessPlan.unlocked(), "긴 밤: 1-10 을 깨기 전에는 닫힘")
	Profile.data["story"]["stars"][str(GameDB.bal("endless.unlock_stage", ""))] = 1
	check(EndlessPlan.unlocked(), "긴 밤: 1-10 을 깨면 열림")
	Profile.data["endless"] = { "best_sec": 100.0, "best_ring": 2, "plays": 0 }
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "swordsman", "mode": EndlessPlan.MODE, "stage_id": "forest_3" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	check(battle.endless() and battle.stage_id == "" and battle.state == Battle.State.RUNNING and battle._hud.endless, "긴 밤: 전투가 무한 모드로 (스테이지 없음, HUD 도)")
	var rings := []
	Events.ring_started.connect(func(r: int) -> void: rings.append(r))
	var pending := battle._spawner.pending_entries()
	battle._supplies.pending = 0
	battle.elapsed = 59.95
	battle._process(0.1)
	check(rings == [2] and battle.ring == 2 and battle._spawner.pending_entries() > pending and battle._supplies.pending + (1 if battle.state == Battle.State.CHOOSING_UPGRADE else 0) >= 1,
			"긴 밤: 60초에 고리 2 · 그다음 고리 시간표가 붙고 · 보급 카드 1장")
	get_tree().paused = false
	battle._change_state(Battle.State.RUNNING)
	battle.elapsed = 305.0
	battle._process(0.1)
	check(battle.state != Battle.State.ENDED and battle.ring == 6 and battle._hud.header.time_label.text == "05:05" and battle._hud.header.wave_label.text.contains("6"),
			"긴 밤: 5분이 지나도 끝나지 않음 · 시간은 위로(05:05) · 위 알림 줄에 고리 6 (%s)" % battle._hud.header.wave_label.text)
	check(battle._circle._charge < 1.0 and not battle._circle.passage_open(), "긴 밤: 마법진 빛은 끝까지 차지 않아 귀환문이 안 열림")
	battle._hud._on_ring(7)
	Events.wave_started.emit("고블린 무리")
	check(battle._hud.notices.banner.text == "%s  ·  고블린 무리" % T.t("endless.ring", [7]), "긴 밤: 고리 띠와 같은 때 온 웨이브 띠는 한 줄로 (%s)" % battle._hud.notices.banner.text)
	var ended := []
	Events.battle_ended.connect(func(v: bool, _r: String, sm: Dictionary) -> void: ended.append([v, sm]), CONNECT_ONE_SHOT)
	battle._end(false, T.t("battle.stone_lost"))
	var summary: Dictionary = (ended[0] as Array)[1] if not ended.is_empty() else {}
	check(not ended.is_empty() and str(summary["mode"]) == EndlessPlan.MODE and int(summary["ring"]) == 6 and bool(summary["new_record"]) and float(summary["survived_sec"]) > 300.0,
			"긴 밤: 끝 = 무한 모드 · 고리 6 · 신기록 · 5분 넘게 적힘")
	check(is_equal_approx(Profile.endless_best_sec(), float(summary["survived_sec"])) and Profile.endless_best_ring() == 6 and float(Profile.stat("best_sec")) < 300.0 + 0.001,
			"긴 밤: 기록은 따로 (이야기 '가장 오래 버틴 시간'과 섞지 않음)")
	check(battle._hud.modal.title_label.text == T.t("endless.result_title", [6]), "긴 밤: 결과 화면 제목 '긴 밤 · 고리 6'")
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame
	Profile.data["story"] = { "stars": {}, "stage": "" }
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	var notes := []
	lobby._battle_page.notice_requested.connect(func(t: String) -> void: notes.append(t))
	var said := lobby._notice.text
	(lobby._battle_page.side_buttons["endless"] as Button).pressed.emit()
	check(lobby._notice.text != said and lobby._notice.text == T.t("endless.locked", [GameDB.stage_code(str(GameDB.bal("endless.unlock_stage", "")))]),
			"긴 밤: 닫혀 있으면 [무한 모드] 배지는 무엇을 깨야 하는지 안내")
	lobby.queue_free()
	await get_tree().process_frame
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()

