## 헤드리스 테스트: godot --headless --path . res://tests/test_runner.tscn
## 실패 수를 종료 코드로 돌려준다 (0 = 전부 통과).
extends Node

var _fails := 0
var _passes := 0


const TEST_PROFILE := "user://test_profile.json"
const TEST_SAVE := "user://test_save.json"


func _ready() -> void:
	_clear_save(TEST_PROFILE)
	Profile.open(TEST_PROFILE)
	test_data_loaded()
	test_save_store()
	test_profile()
	test_boot_checks()
	await test_router()
	await test_lobby()
	await test_character_page_many()
	await test_battle_entry()
	test_bad_json_is_handled()
	test_bal_fallback()
	test_csv_validation()
	await test_object_pool()
	test_supply_schedule()
	test_upgrade_roll_and_cap()
	await test_battle_scene_boots()
	await test_pause_and_hud()
	test_state_transitions()
	test_balance_sanity()
	test_tower_rules()
	await test_monster_slow()
	await test_tower_runes()
	await test_tower_attacks()
	test_tower_craft()
	await test_tower_page()
	await test_hero_tower_in_battle()
	await test_weapons()
	prop_equip_pose()
	test_hero_look()
	test_idle_directions()
	test_fist_span()
	await test_hero_rig_in_battle()
	await test_attack_timing()
	await test_weapon_try_on()
	test_map_layout()
	test_map_terrain()
	await test_monster_marches_and_breaks_off()
	test_spawner_warns_before_wave()
	prop_wallet_never_negative()
	test_towers_affordable_in_time()
	await prop_object_pool_invariants()
	prop_supply_schedule_invariants()
	prop_upgrade_roll_invariants()
	prop_csv_never_crashes()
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
	var joined := "
".join(conv.errors)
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


func test_pause_and_hud() -> void:
	var battle: Node = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	add_child(battle)
	await get_tree().process_frame
	battle._start_battle("swordsman")
	var hud: Hud = battle._hud
	battle.pause()
	check(battle.state == battle.State.PAUSED and get_tree().paused and hud.is_modal_open(), "일시정지: 상태 PAUSED + 멈춤 + 메뉴")
	battle.pause()
	check(battle.state == battle.State.PAUSED, "일시정지: 두 번 눌러도 그대로")
	battle.resume()
	check(battle.state == battle.State.RUNNING and not get_tree().paused and not hud.is_modal_open(), "계속하기: RUNNING + 다시 움직임 + 메뉴 닫힘")
	battle.elapsed = 59.5
	battle._process(1.0)
	check(battle.state == battle.State.CHOOSING_UPGRADE and hud.is_modal_open(), "보급: 전투 60초에 카드 창이 열림")
	hud._pick(hud._pending_cards[0])
	check(battle.state == battle.State.RUNNING and not get_tree().paused, "보급: 카드를 고르면 전투 재개")
	Events.gold_changed.emit(9999)
	hud.set_build_available(true)
	var all_on := hud.is_build_ready() and hud._build_bar.visible
	for btn: Button in hud._build_buttons.values():
		all_on = all_on and not btn.disabled
	check(all_on, "HUD: 지을 수 있는 땅이면 타워 설치 칸이 모두 켜짐")
	hud.set_build_available(false)
	var all_dim := not hud.is_build_ready() and hud._build_bar.visible
	for btn: Button in hud._build_buttons.values():
		all_dim = all_dim and btn.disabled
	check(all_dim, "HUD: 지을 수 없는 땅이어도 타워 설치 판은 그대로 보이고 칸만 꺼짐")
	hud.set_build_available(true)
	Events.gold_changed.emit(0)
	var all_off := true
	for id: String in hud._build_buttons:
		all_off = all_off and (hud._build_buttons[id] as Button).disabled and hud.is_short(id)
	check(all_off, "HUD: 골드가 모자라면 타워 설치 칸이 꺼짐 (값이 빨갛게)")
	hud.set_build_available(false)
	var heroes := Profile.hero_deck().size()
	var empty_slots := hud._hero_row.get_children().filter(func(c: Node) -> bool: return (c as Button).disabled and (c as Button).text == Hud.EMPTY_SLOT_TEXT)
	check(hud._hero_row.get_child_count() == 3 and empty_slots.size() == 3 - heroes and hud._basic_row.get_child_count() == 5
			and hud._build_buttons.size() == 5 + heroes, "설치 판: 일반 5칸 + 특별 3칸(만든 특별 타워 %d + 빈 칸)" % heroes)
	check(not hud.is_special_deck() and hud._basic_row.visible and not hud._hero_row.visible, "설치 판: 처음에는 일반 타워 묶음")
	(hud._build_buttons["arrow"] as Button).pressed.emit()
	hud._swap_button.pressed.emit()
	check(hud.is_special_deck() and hud._hero_row.visible and not hud._basic_row.visible and hud.selected_tower() == ""
			and hud._swap_button.text == Hud.SWAP_TEXT[true], "설치 판: 교체 버튼 → 특별 타워 묶음으로 (고르던 타워는 풀림, 버튼은 돌아갈 쪽 이름)")
	hud.swap_deck()
	check(not hud.is_special_deck() and hud._basic_row.visible and not hud._hero_row.visible, "설치 판: 한 번 더 → 일반 타워 묶음으로")
	Events.gold_changed.emit(9999)
	hud.set_build_available(true)
	var asked_build: Array[String] = []
	hud.build_requested.connect(func(id: String) -> void: asked_build.append(id))
	(hud._build_buttons["arrow"] as Button).pressed.emit()
	check(hud.selected_tower() == "arrow" and asked_build.is_empty() and battle._ghost.range_shown > 0.0
			and hud._build_hint.text.contains("화살") and (hud._build_buttons["arrow"] as Button).text.ends_with("설치!"),
			"설치 판: 칸을 한 번 누르면 고르기만 — 사거리 원 + 한 줄 설명, 아직 짓지 않음")
	(hud._build_buttons["cannon"] as Button).pressed.emit()
	check(hud.selected_tower() == "cannon" and asked_build.is_empty(), "설치 판: 다른 칸을 누르면 그 타워로 바꿔 고름")
	(hud._build_buttons["cannon"] as Button).pressed.emit()
	check(asked_build == ["cannon"] and hud.selected_tower() == "" and is_zero_approx(battle._ghost.range_shown), "설치 판: 고른 칸을 한 번 더 누르면 설치 요청 + 고르기 해제")
	hud.set_build_reason("길 위에는 지을 수 없어요")
	hud.set_build_available(false)
	check(hud._build_hint.text == "길 위에는 지을 수 없어요", "설치 판: 못 짓는 땅이면 판 위에 이유 한 줄")
	hud.set_build_reason("")
	Events.time_changed.emit(280.0, 300.0)
	check(hud.next_wave_text().begins_with("다음 적 0:10"), "HUD: 다음 적 예고 — 20초 시점에 30초 웨이브까지 0:10 (%s)" % hud.next_wave_text())
	Events.gold_changed.emit(0)
	check(not hud.is_boss_bar_shown(), "HUD: 보스가 없으면 가운데 위 보스 막대 숨김")
	Events.boss_spawned.emit("golem_boss")
	Events.boss_hp_changed.emit(500.0, 1000.0)
	check(hud.is_boss_bar_shown() and is_equal_approx(hud._boss_bar.value, 500.0), "HUD: 보스가 나오면 이름 + 체력 막대")
	Events.boss_hp_changed.emit(0.0, 1000.0)
	hud._process(Hud.BOSS_HIDE_DELAY + 0.1)
	check(not hud.is_boss_bar_shown(), "HUD: 보스가 쓰러지면 잠깐 뒤 보스 막대 숨김")
	var view := hud._warn_layer.get_rect()
	var s0 := hud.skill_rect(0)
	var s1 := hud.skill_rect(1)
	check(hud._skill_buttons.size() == int(GameDB.bal("ui.skill_slots", 2)) and s0.end.x <= view.end.x and s0.end.y <= view.end.y
			and s0.get_center().x > view.get_center().x and s0.get_center().y > view.get_center().y and not s0.intersects(s1)
			and is_equal_approx(s1.get_center().x, s0.get_center().x) and s1.end.y <= s0.position.y and is_equal_approx(s0.size.x, s1.size.x),
			"HUD: 기술 버튼 2개가 오른쪽에 같은 크기로 세로로 놓임 (둘째가 첫째 위)")
	var tray := hud._build_bar.get_global_rect()
	check(tray.end.y <= view.end.y and tray.size.x > view.size.x * 0.9 and not s0.intersects(tray) and not s1.intersects(tray)
			and not s0.intersects(hud._build_hint.get_global_rect()),
			"HUD: 타워 설치 판은 화면 아래에 늘 있고 기술 버튼은 그 위")
	var asked: Array[int] = []
	hud.skill_requested.connect(func(slot: int) -> void: asked.append(slot))
	hud._skill_buttons[1].pressed_slot.emit(1)
	check(asked == [1], "HUD: 기술 버튼을 누르면 그 칸 번호로 알림")
	hud.set_skill(0, "돌진")
	hud.set_skill_cooldown(0, 3.0, 8.0)
	check(not hud._skill_buttons[0].is_empty() and not hud._skill_buttons[0].is_ready() and hud._skill_buttons[1].is_empty(), "HUD: 기술을 끼우면 채워지고 쿨타임 중에는 준비 안 됨")
	hud.set_skill(0, "")
	hud.set_skill_cooldown(0, 0.0, 0.0)
	var fired: Array[int] = []
	hud.skill_fired.connect(func(slot: int) -> void: fired.append(slot))
	check(hud.start_skill(0, "돌진", 0.5, 2.0) and hud._skill_buttons[0].is_casting() and fired.is_empty(), "기술 시전: 누르면 버튼 둘레 고리가 차기 시작 (아직 발동 전)")
	check(not hud.start_skill(0, "돌진", 0.5, 2.0), "기술 시전: 시전 중에는 다시 못 씀")
	hud._update_skill_runs(0.3)
	check(hud._skill_buttons[0].is_casting() and is_equal_approx(hud._cast_bar.value, 0.3) and hud._cast_name.text == "돌진" and fired.is_empty(),
			"기술 시전: 시전 막대가 흐른 시간만큼 참 + 기술 이름")
	hud._update_skill_runs(0.3)
	check(fired.has(0) and not hud._skill_buttons[0].is_casting() and hud.is_skill_busy(0) and not hud.is_casting(), "기술 시전: 다 차면 발동 → 고리 · 막대가 사라지고 쿨타임")
	hud._update_skill_runs(2.5)
	hud._update_skill_runs(0.1)
	check(not hud.is_skill_busy(0), "기술 시전: 쿨타임이 끝나면 다시 쓸 수 있음")
	check(hud._minimap.get_global_rect().position.y < hud._circle_bar.get_global_rect().position.y
			and hud._minimap.get_global_rect().end.x > view.end.x - 40.0 and not hud._minimap.get_global_rect().intersects(hud._circle_pct.get_global_rect()),
			"HUD: 미니맵은 오른쪽 위 모서리 (마법진 막대와 겹치지 않음)")
	var small := hud._minimap.size.x
	hud.toggle_minimap()
	check(hud.is_minimap_big() and hud._minimap.size.x > small * 2.0, "HUD: 미니맵을 누르면 크게")
	hud.toggle_minimap()
	Events.gold_changed.emit(37)
	check(hud._gold_label.text == "37", "HUD: 골드 칩은 숫자만 (동전 아이콘 옆)")
	var area := hud.warning_area()
	check(area.position.y >= hud._header_bottom and area.end.y < hud._warn_layer.get_rect().end.y - Hud.BUILD_BAR_HEIGHT,
			"HUD: 관문 경고는 위 HUD·아래 버튼 자리를 피함")
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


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
		var dps := float(atk["damage"]) * float(atk["projectile_count"]) / float(atk["interval"])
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
	var off_road := 0.0
	for i: int in 200:
		m._physics_process(0.05)
		if m.is_marching() and m.global_position.z < -6.0:
			off_road = maxf(off_road, absf(m.global_position.x - (-3.0 * (m.global_position.z + 10.0) / 4.0)))
	check(not m.is_marching(), "행군: 길 끝까지 걸어감")
	check(off_road <= Monster.WAYPOINT_REACH + 0.05, "행군: 모서리를 도는 만큼(%.1f)만 길을 벗어남 (최대 %.2f)" % [Monster.WAYPOINT_REACH, off_road])
	m.on_despawn()
	m.queue_free()
	var hero := Player.new()
	add_child(hero)
	hero.setup("mage", GameDB.get_class_def("mage"), null, Rect2(-20, -20, 40, 40), 0.1)
	hero.position = Vector3(0, 0, -8)
	var g := Monster.new()
	add_child(g)
	g.spawn("goblin", GameDB.get_monster("goblin"), Vector3(0, 0, -10), 1.0, path, 4.0)
	g._physics_process(0.05)
	check(not g.is_marching(), "행군: 용사를 노리는 몬스터는 용사가 가까우면 길을 버리고 쫓음")
	g.on_despawn()
	g.queue_free()
	hero.queue_free()
	await get_tree().process_frame


func test_spawner_warns_before_wave() -> void:
	var got: Array = []
	var listener := func(warnings: Array[Dictionary], lead: float) -> void: got.append([warnings, lead])
	Events.gate_warning.connect(listener)
	var s := WaveSpawner.new()
	var entry := { "start": 10.0, "end": 20.0, "monster": "slime", "interval": 5.0, "count": 1, "gate": "east" }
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
	s.free()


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
	var alphabet := "ab,c\"
#xy01-.가 "
	var ok := true
	for i in 200:
		var text := "a,b,c
"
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
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(lobby.current_tab() == Lobby.HOME_TAB, "로비: 뒤로 가기 → 전투 탭")
	check(lobby._notice.text == "안내 테스트", "로비: 전환 params 의 안내를 보여 줌")
	lobby._settings.visible = true
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not lobby.is_settings_open() and lobby.current_tab() == Lobby.HOME_TAB, "로비: 뒤로 가기로 설정 창 먼저 닫기")
	var coins := Profile.currency("coins")
	Profile.record_battle(false, { "survived_sec": 10.0, "kills": 1, "gold_earned": 12 })
	check(Profile.currency("coins") == coins + 12 and lobby._coin_label.text == str(coins + 12), "로비: 판에서 번 골드가 코인으로 쌓이고 상단 바에 바로 반영")
	check(Lobby._short_number(12345) == "12.3K" and Lobby._short_number(999) == "999", "로비: 큰 재화는 줄여서 표시")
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
	cannon.queue_free()
	var laser := _tower("laser")
	var hp_before := a.hp
	laser._physics_process(10.0)
	var first := hp_before - a.hp
	for i: int in 4:
		laser._cd = 0.0
		laser._physics_process(0.01)
	var ramped := a.hp
	laser._cd = 0.0
	laser._physics_process(0.01)
	var fifth := ramped - a.hp
	check(laser.beam_hits() == 5 and fifth > first * 1.5, "레이저: 같은 적을 계속 쏘면 피해가 커짐 (%.1f → %.1f)" % [first, fifth])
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
	for n: Node in [healer, circle, player]:
		n.queue_free()
	await get_tree().process_frame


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
	check(not Profile.equip_part(page.hero_id, "base", "body_frost"), "조합 화면: 부위가 다른 부품은 거부")
	page.queue_free()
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
	var page := WeaponPage.new()
	page.size = Vector2(720, 1000)
	add_child(page)
	await get_tree().process_frame
	check(page.card_count() == GameDB.weapons.size(), "무기 탭: 무기가 모두 목록에")
	var sword := "obsidian_greatsword"
	Profile.equip_weapon("swordsman", "")
	(page.weapon_buttons[sword] as Button).pressed.emit()
	check(page.viewing() == sword and Profile.weapon_of("swordsman") == "", "무기 탭: 카드는 보기만 바꿈")
	check(WeaponPage.change_text("swordsman", GameDB.weapons[sword]).contains("공격력"), "무기 탭: 능력치 변화 표시 (%s)" % WeaponPage.change_text("swordsman", GameDB.weapons[sword]).replace("\n", " / "))
	page.equip_button.pressed.emit()
	check(Profile.weapon_of("swordsman") == sword and page.equip_button.text == "해제", "무기 탭: [장착] → 저장되고 버튼이 '해제'")
	check(not Profile.equip_weapon("mage", sword), "무기: 다른 용사 전용 무기는 거부")
	page.queue_free()
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var base_dmg := float(GameDB.classes["swordsman"]["attack"]["damage"])
	var hero: Player = battle._players[0]
	check(is_equal_approx(hero.stats["damage"], base_dmg * 1.35), "무기: 전투에서 검사에게 흑요석 대검 공격력이 붙음 (%.1f)" % hero.stats["damage"])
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
	var other: String = ""
	for id: String in GameDB.weapons:
		if str(GameDB.weapons[id]["class"]) == "mage" and not bool(GameDB.weapons[id]["starter"]):
			other = id
	check(HeroLook.worn("swordsman", other) == GameDB.starter_weapon("swordsman"), "겉모습: 다른 용사 전용 무기는 들지 않음")
	Profile.equip_weapon("swordsman", "obsidian_greatsword")
	check(Profile.equip_weapon("swordsman", GameDB.starter_weapon("swordsman")) and Profile.weapon_of("swordsman") == ""
			and Profile.worn_weapon("swordsman") == GameDB.starter_weapon("swordsman"), "프로필: 기본 무기 장착 = 해제 (저장은 빈 값, 손에는 기본 무기)")
	for cls: String in GameDB.classes:
		var look := HeroLook.resolve(cls, "")
		check(str(look.get("body", "")) == cls + "_body" and not (look["held"] as Dictionary).is_empty() and not (look["type"] as Dictionary).is_empty(),
				"겉모습: '%s' 몸 · 얼굴 · 무기 세 겹 (%s)" % [cls, look.get("weapon_id", "")])
		if look.is_empty():
			continue
		var frames := SpriteVisual.frames_of(cls + "_body")
		var rig_frames: Dictionary = (look["rig"] as Dictionary).get("frames", {})
		var heads: Dictionary = (look["rig"] as Dictionary).get("heads", {})
		var body_meta: Variant = JsonIO.read("res://art/sprites/%s_body/%s_body.json" % [cls, cls])["data"]
		var keep_head: Array = (body_meta as Dictionary).get("keep_head", []) if body_meta is Dictionary else []
		var missing := PackedStringArray()
		for anim: String in frames["indices"]:
			for n: int in frames["indices"][anim]:
				var f: Dictionary = rig_frames.get(str(n), {})
				var head_ok := keep_head.has(float(n)) or keep_head.has(n) or heads.has(str((f.get("head", {}) as Dictionary).get("variant", "")))
				if not f.has("main") or not head_ok:
					missing.append("%s:%d" % [anim, n])
		check(missing.is_empty() and not heads.is_empty(), "겉모습: '%s' 몸 프레임마다 손 자리 + 얼굴 자리 (한 장짜리 방향 대기 keep_head 는 얼굴이 몸에 붙은 채) %s" % [cls, str(missing)])
		check(HeroLook.portrait(cls) != null, "겉모습: '%s' 카드 초상 (몸 · 머리 · 기본 무기)" % cls)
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


## 방향 그림: 그 방향을 직접 그린 그림이 먼저, 없으면 반대쪽을 뒤집어 (뒤집으면 무기 든 손이 바뀐다). 대기 · 달리기 같은 규칙
func test_idle_directions() -> void:
	var cases := [[Vector2(1, 0), "right", "right", false], [Vector2(1, 1), "", "", false], [Vector2(0, 1), "down", "down", false],
			[Vector2(-1, 1), "down_left", "", true], [Vector2(-1, 0), "left", "right", true],
			[Vector2(-1, -1), "up_left", "up_right", true], [Vector2(0, -1), "up", "up", false],
			[Vector2(1, -1), "up_right", "up_right", false], [Vector2(0.95, 0.3), "right", "right", false]]
	for base: String in ["idle", "run"]:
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


## 전투: 용사 그림이 HeroRig, 무기를 바꾸면 손에 든 그림이 바뀌고 지팡이는 끝에서 쏜다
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
				var eye: Vector3 = battle._cam.global_position
				var body_d := eye.distance_to(rig._body.global_position) - rig._body.sorting_offset
				var head_d := eye.distance_to(rig._head.global_position) - rig._head.sorting_offset
				check(head_d < body_d, "전투 용사 그림: 화면 가장자리에서도 얼굴이 몸보다 나중에 그려짐 (%s, 아니면 목 · 옷깃이 입을 덮음)" % wid)
			get_tree().paused = false
			battle.queue_free()
			await get_tree().process_frame
	Profile.equip_weapon("swordsman", "")
	Profile.equip_weapon("mage", "")


## 로비 [무기] 탭: 카드를 누르면 미리보기가 그 무기를 든 모습, 기본 무기 카드는 [기본 무기](못 누름), 장착하면 착용 샷
func test_weapon_try_on() -> void:
	Profile.equip_weapon("swordsman", "")
	var page := WeaponPage.new()
	page.size = Vector2(720, 1000)
	add_child(page)
	await get_tree().process_frame
	var starter := GameDB.starter_weapon("swordsman")
	page.view(starter)
	check(page.equip_button.text == "기본 무기" and page.equip_button.disabled, "무기 탭: 들고 있는 기본 무기는 [기본 무기] (못 누름)")
	page.view("obsidian_greatsword")
	check(page.preview.class_id == "swordsman" and str(page.preview.look.get("weapon_id", "")) == "obsidian_greatsword" and page.preview.has_weapon(),
			"무기 탭: 카드를 누르면 그 무기를 든 모습으로 미리보기 (%s)" % str(page.preview.look.get("weapon_id", "")))
	page.equip_button.pressed.emit()
	check(Profile.worn_weapon("swordsman") == "obsidian_greatsword", "무기 탭: [장착] → 손에 든 무기가 바뀜")
	page.equip_button.pressed.emit()
	check(Profile.worn_weapon("swordsman") == starter and page.equip_button.text == "장착", "무기 탭: [해제] → 기본 무기로")
	page.queue_free()
	await get_tree().process_frame


## 전투: 여러 장 공격은 타격 프레임에 쏘고(그 전엔 대기), 공속이 빨라지면 애니메이션도 빨라져 공격 간격 안에 끝난다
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
		hero._attack_cd = 0.0
		hero._auto_attack(0.0)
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
		check(rig._body.animation == &"attack", "맞음: %s 공격 중에 맞아도 공격 동작은 끊기지 않음" % cls)
		rig.play_once(&"idle", 0.0)
		rig._process(0.5)
		hero._invuln = 0.0
		hero.take_damage(1.0)
		var has_hit := rig._body.sprite_frames.has_animation(&"hit")
		check(rig._body.animation == (&"hit" if has_hit else rig._base_anim), "맞음: %s 맞으면 움찔 (그림에 hit 가 %s)" % [cls, "있음" if has_hit else "없어 그대로"])
		get_tree().paused = false
		battle.queue_free()
		await get_tree().process_frame
