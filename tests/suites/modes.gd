## 보스 모드 · 무한 모드
extends "res://tests/suite.gd"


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
	check(battle.elapsed == 60.0 and clock.broken and clock.hp == int(GameDB.bal("boss.shell_hp", [])[2]) and battle.state == Battle.State.CHOOSING_UPGRADE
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
	var bosses := func(list: Array[Dictionary]) -> int: return list.filter(func(e: Dictionary) -> bool: return bool(GameDB.get_monster(GameDB.FROST.role_id(str(e["monster"])))["is_boss"])).size()
	check(not r1.is_empty() and r1.all(func(e: Dictionary) -> bool: return float(e["start"]) >= 0.0 and float(e["end"]) <= 60.0) and bosses.call(r1) == 0,
			"긴 밤: 고리 1 시간표는 0~60초, 보스 없음 (%d줄)" % r1.size())
	check(bosses.call(r5) == 1 and bosses.call(r10) == 1 and bosses.call(EndlessPlan.entries(15)) == 1 and bosses.call(EndlessPlan.entries(7)) == 0 and r5.all(func(e: Dictionary) -> bool: return float(e["start"]) >= 240.0 and is_equal_approx(float(e["hp"]), EndlessPlan.hp_mul(5))),
			"긴 밤: 5고리마다 보스 하나, 고리 5 시간표는 240초부터 체력 배수와 함께")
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
	check(battle.state != Battle.State.ENDED and battle.ring == 6 and battle._hud.header.time_label.text == "05:05" and battle._hud.header.next_wave_text().contains("6"),
			"긴 밤: 5분이 지나도 끝나지 않음 · 시간은 위로(05:05) · 위 알림 줄에 고리 6 (%s)" % battle._hud.header.next_wave_text())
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


func test_raid_entrance() -> void:
	await preload("res://tests/raid_entrance_checks.gd").new().run(check, self)


## 마지막 결전: 5:00 에 보스가 살아 있으면 판이 이어지고(작은 마물은 빛에 쓸린다), 보스를 쓰러뜨려야 이긴다 (game/battle/showdown.gd)
func test_showdown() -> void:
	for id: String in GameDB.stages:
		var last: bool = int(GameDB.stages[id].order) >= 8
		check(GameDB.must_beat_boss(id) == last, "이기는 법 %s: %s" % [id, "보스까지" if last else "5분 버티기"])
	var battle := await _at_the_end("forest_8")
	var before := battle.kills
	battle._process(0.1)
	check(battle.state == Battle.State.RUNNING and battle.showdown.step == Showdown.Step.FIGHT and not battle._circle.passage_open(),
			"결전: 5분이 지나도 보스가 살아 있으면 끝나지 않고 귀환문도 닫혀 있다")
	check(battle._hud.header.time_label.text.begins_with("+") and battle._hud.header.next_wave_text() == T.t("battle.showdown_goal"), "결전: 시계는 위로, 다음 적 자리에는 할 일")
	for i: int in 30:
		battle._process(0.1)
	var left := Foes.all(get_tree()).map(func(foe: Monster) -> String: return foe.monster_id)
	left.sort()
	check(left == ["orc_elite", "rose_hydra"] and battle.kills == before + 12, "결전: 작은 마물만 빛에 쓸리고 처치로 센다 (남은 적 %s, 처치 %d)" % [left, battle.kills - before])
	var boss: Monster = Foes.all(get_tree()).filter(func(foe: Monster) -> bool: return foe.is_boss())[0]
	check(boss.fury > 1.0, "결전: 끌수록 보스의 타격이 세진다 (%.2f배)" % boss.fury)
	var cards := battle._supplies.pending
	boss.take_damage(1.0e9)
	battle._process(0.1)
	battle._end(false, "")
	check(battle.showdown.step == Showdown.Step.WON and battle.state == Battle.State.RUNNING and battle._supplies.pending == cards, "결전: 보스가 쓰러지면 지지 않고, 보급 창도 막아서지 않는다")
	var ended := []
	var listen := func(victory: bool, reason: String, summary: Dictionary) -> void: ended.append([victory, reason, summary])
	Events.battle_ended.connect(listen)
	for i: int in 20:
		battle._process(0.1)
	check(battle.state == Battle.State.ENDED and battle._circle.passage_open() and Foes.all(get_tree()).is_empty(), "결전: 빛이 정예까지 쓸어 간 뒤 귀환문이 열리며 이긴다")
	await pass_time(1.6)
	check(ended.size() == 1 and ended[0][0] and ended[0][1] == T.t("battle.boss_down") and ended[0][2].survived_sec == 300.0 and ended[0][2].finish_sec > 302.0, "결전: 이긴 까닭과 걸린 시간이 결과에 남는다")
	Events.battle_ended.disconnect(listen)
	get_tree().paused = false
	battle.free()
	var other := await _at_the_end("forest_7")
	other._process(0.1)
	check(other.state == Battle.State.ENDED, "결전: 버티기만 하면 되는 판은 보스가 남아도 5:00 에 이긴다")
	get_tree().paused = false
	other.free()
	await get_tree().process_frame


## 끝나기 직전의 전투: 보스 하나 · 정예 하나 · 졸병 열둘이 서 있다
func _at_the_end(stage: String) -> Battle:
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "swordsman", "stage_id": stage })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	battle.process_mode = Node.PROCESS_MODE_DISABLED
	for e: Dictionary in battle._spawner._entries:
		e["_done"] = true
		e["_warned"] = true
	for foe: Monster in Foes.all(get_tree()).duplicate():
		ObjectPool.release_self(foe)
	for id: String in ["rose_hydra" if stage == "forest_8" else "golem_boss", "orc_elite"]:
		battle._spawner.call_one({ "monster": id, "main_road": true }, 290.0, "south")
	var small := str(battle._monster_pools.keys().filter(func(id: String) -> bool: return not GameDB.monsters[id].get("is_elite", false) and not GameDB.monsters[id].get("is_boss", false))[0])
	for i: int in 12:
		battle._spawner.call_one({ "monster": small }, 290.0, "south")
	battle.elapsed = battle.duration - 0.05
	battle._supplies._next = battle._supplies._times.size()
	return battle
