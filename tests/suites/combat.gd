## 전투 규칙: 상태 · 보급 · 카드 · 재화 · 마물 · 웨이브
extends "res://tests/suite_monster.gd"


const PROP_RUNS := 300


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


func test_supply_schedule() -> void:
	var s := SupplySchedule.new([120, 60, -5, "x"], true)
	check(s.update(30.0) == 0 and s.pending == 0, "보급: 첫 시각 전에는 없음")
	check(s.update(61.0) == 1, "보급: 60초가 지나면 1회")
	check(s.update(500.0) == 1 and s.pending == 2, "보급: 한 번에 여러 시각을 지나도 하나씩 쌓임 (음수·글자 시각은 무시)")
	check(s.on_kill({ "is_boss": true }) == 1 and s.on_kill({}) == 0 and s.pending == 3, "보급: 보스 처치만 보급")
	check(s.take() and s.take() and s.take() and not s.take(), "보급: 쌓인 만큼만 꺼냄")
	check(SupplySchedule.new([], false).on_kill({ "is_boss": true }) == 0, "보급: on_boss_kill=false 면 보스도 보급 없음")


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


func _to_set(arr: Array) -> Dictionary:
	var d := {}
	for x: Variant in arr:
		d[x] = true
	return d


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
	for stage: String in GameDB.stage_ids().filter(func(id: String) -> bool: return GameDB.must_beat_boss(id)):
		_check_boss_slot(stage)


func _card(id: String) -> Dictionary:
	return GameDB.upgrades.filter(func(c: Dictionary) -> bool: return c["id"] == id)[0]


## 타워 · 용사 · 기술 · 투사체가 같이 쓰는 찾기(Foes)가 하나씩 다 재 본 답과 같은가. 나오고 쓰러지는 대로 목록이 따라가는가
func prop_foes_search() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var field: Array[Monster] = []
	var wrong := 0
	for round_no: int in 60:
		for i: int in 4:
			field.append(_dummy_monster(Vector3(rng.randf_range(-9.0, 9.0), rng.randf_range(0.0, 2.0), rng.randf_range(-9.0, 9.0))))
		if round_no % 3 == 0:
			field[rng.randi() % field.size()].take_damage(1.0e9)
		var at := Vector3(rng.randf_range(-6.0, 6.0), 0.0, rng.randf_range(-6.0, 6.0))
		var reach := rng.randf_range(1.0, 8.0)
		var expect: Array[Monster] = field.filter(func(m: Monster) -> bool:
			return m.is_alive() and MapLayout.ground_distance_squared(at, m.global_position) <= reach * reach)
		expect.sort_custom(func(a: Monster, b: Monster) -> bool:
			return MapLayout.ground_distance_squared(at, a.global_position) < MapLayout.ground_distance_squared(at, b.global_position))
		var near := Foes.nearest(get_tree(), at, reach)
		if Foes.ranked(get_tree(), at, reach) != expect or Foes.within(get_tree(), at, reach).size() != expect.size() \
				or near != (null if expect.is_empty() else expect[0]):
			wrong += 1
	check(wrong == 0 and field.size() == 240, "마물 찾기: 무작위 60판에서 사거리 안 · 가까운 순 · 가장 가까운 하나가 모두 하나씩 잰 답과 같음 (어긋남 %d)" % wrong)
	var before := Foes.all(get_tree())
	check(Foes.all(get_tree()) == before and is_same(Foes.all(get_tree()), before), "마물 찾기: 나오거나 쓰러진 마물이 없으면 같은 목록을 다시 쓴다")
	var raid := field.back() as Monster
	raid.raid_priority = true
	check(Foes.nearest(get_tree(), Vector3.ZERO, 99.0) == raid and Foes.ranked(get_tree(), Vector3.ZERO, 99.0)[0] == raid, "마물 찾기: 레이드 표적은 멀어도 맨 앞")
	for m: Monster in field:
		m.free()
	check(Foes.all(get_tree()).is_empty(), "마물 찾기: 지워진 마물은 목록에 남지 않는다")


## 화면 밖 마물은 몸짓 계산만 쉬고(걸음 · 공격은 그대로), 화면에 들어오면 쉰 시간까지 이어 간다
func test_unseen_monsters_rest() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 15.0, 13.5), Vector3.ZERO)
	cam.make_current()
	var here := _dummy_monster(Vector3.ZERO)
	var far := _dummy_monster(Vector3(80.0, 0.0, 0.0))
	await get_tree().physics_frame
	for i: int in 3:
		here._update_motion(0.1)
		far._update_motion(0.1)
	check(here._unseen == 0.0 and is_equal_approx(far._unseen, 0.3), "화면 밖 마물: 몸짓은 쉬고 쉰 시간을 모아 둔다 (%.2f초)" % far._unseen)
	far.global_position = Vector3(2.0, 0.0, 0.0)
	far._update_motion(0.1)
	check(far._unseen == 0.0, "화면 밖 마물: 화면에 들어오면 바로 이어 간다")
	for node: Node in [here, far, cam]:
		node.free()


## 마물이 상한까지 차 있어도 그 판의 보스는 나온다 (안 나오면 싸우지도 않고 이긴다)
func _check_boss_slot(stage: String) -> void:
	var waves: Array = GameDB.stage_waves(stage)
	var bosses := waves.filter(func(row: Dictionary) -> bool: return bool(GameDB.monsters[row.monster].get("is_boss", false)))
	check(bosses.size() == 1, "보스 자리: %s 의 보스 줄은 하나" % stage)
	if bosses.is_empty():
		return
	var boss := str(bosses[0].monster)
	var capped := WaveSpawner.new()
	add_child(capped)
	var pools := {}
	for id: String in ["slime", boss]:
		var pool := ObjectPool.new()
		capped.add_child(pool)
		pool.setup(id, func() -> Node: return Monster.new(), 2)
		pools[id] = pool
	capped.setup(waves, pools, GameDB.layout_for_stage(stage), 2, 0.0, 300.0, {})
	var gate := str(bosses[0].gate)
	for at: float in [238.0, 239.0]:
		capped.call_one({ "monster": "slime" }, at, gate)
	capped.call_one({ "monster": boss }, 240.0, gate)
	check(capped.alive_count() == 2 and pools[boss].active_count() == 1, "보스 자리: %s 에서 상한 직전에도 %s 가 나온다" % [stage, boss])
	capped.free()
