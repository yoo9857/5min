## 헤드리스 테스트: godot --headless --path . res://tests/test_runner.tscn
## 실패 수를 종료 코드로 돌려준다 (0 = 전부 통과).
extends Node

var _fails := 0
var _passes := 0


func _ready() -> void:
	test_data_loaded()
	test_bad_json_is_handled()
	test_bal_fallback()
	test_csv_validation()
	await test_object_pool()
	test_level_system()
	test_upgrade_roll_and_cap()
	await test_battle_scene_boots()
	test_state_transitions()
	test_balance_sanity()
	test_tower_rules()
	await test_monster_slow()
	prop_wallet_never_negative()
	test_towers_affordable_in_time()
	await prop_object_pool_invariants()
	prop_level_system_invariants()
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


func test_level_system() -> void:
	var lv := LevelSystem.new(5, 1.0)
	check(lv.add_xp(4) == 0 and lv.level == 1, "경험치 부족 → 레벨 그대로")
	check(lv.add_xp(6) == 2 and lv.level == 3, "한 번에 여러 레벨업")
	check(lv.pending_level_ups == 2, "선택 대기 레벨업 누적")
	check(lv.add_xp(-5) == 0, "음수 경험치 무시")


func test_upgrade_roll_and_cap() -> void:
	var up := UpgradeSystem.new(GameDB.upgrades, 1)
	var cards := up.roll(3)
	var ids := cards.map(func(c: Dictionary) -> String: return c["id"])
	check(cards.size() == 3, "카드 3장")
	check(ids.size() == {}.merged(_to_set(ids)).size(), "카드 중복 없음")
	var p := Player.new()
	add_child(p)
	p.setup("mage", GameDB.get_class_def("mage"), null, 10, 0.1)
	var card: Dictionary = GameDB.upgrades.filter(func(c: Dictionary) -> bool: return c["id"] == "multishot")[0]
	for i: int in 5:
		up.apply(card, p)
	check(up.stack_of("multishot") == 3, "max_stack 초과 적용 거부")
	check(not p.apply_modifier("nope", "add", 1), "모르는 능력치 거부")
	p.queue_free()


func test_battle_scene_boots() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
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
	var sites: Array[Vector2] = [Vector2(0, -4.5), Vector2(4.5, 0)]
	var b := TowerBuilder.new(sites, 1.6)
	var fire: Dictionary = GameDB.towers["fire"]
	var cost := int(fire["cost"])
	check(b.check({}, Vector2(0, -4.5), 999) == TowerBuilder.Result.UNKNOWN_TOWER, "타워: 모르는 타워 거부")
	check(b.check(fire, Vector2.ZERO, 999) == TowerBuilder.Result.NOT_NEAR_SITE, "타워: 자리에서 멀면 거부")
	check(b.check(fire, Vector2(0, -4.0), cost - 1) == TowerBuilder.Result.NOT_ENOUGH_GOLD, "타워: 골드 부족 거부")
	check(b.check(fire, Vector2(0, -4.0), cost) == TowerBuilder.Result.OK, "타워: 조건 충족 시 허용")
	check(b.occupy_near(Vector2(0, -4.0)) == 0, "타워: 가까운 자리 차지")
	check(b.check(fire, Vector2(0, -4.0), cost) == TowerBuilder.Result.NOT_NEAR_SITE, "타워: 이미 지은 자리에는 거부")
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


func prop_wallet_never_negative() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var w := Wallet.new(0)
	var expected := 0
	var ok := true
	for i: int in PROP_RUNS:
		var n := rng.randi_range(-20, 40)
		if rng.randf() < 0.5:
			w.add(n)
			expected += maxi(0, n)
		elif w.try_spend(n):
			expected -= n
		if w.gold < 0 or w.gold != expected:
			ok = false
	check(ok, "속성: 지갑 — 골드는 음수가 되지 않고 장부와 일치")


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


func prop_level_system_invariants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var ok := true
	for i in PROP_RUNS:
		var lv := LevelSystem.new(rng.randf_range(1, 20), rng.randf_range(1.0, 2.0))
		var total := 0
		for j in 20:
			var amount := rng.randi_range(-5, 50)
			var before := lv.level
			var ups := lv.add_xp(amount)
			total += maxi(0, amount)
			if lv.level != before + ups or lv.xp < 0 or lv.xp >= lv.needed_for(lv.level):
				ok = false
		var spent := 0
		for l in range(1, lv.level):
			spent += lv.needed_for(l)
		if spent + lv.xp != total:
			ok = false
	check(ok, "속성: 레벨 — 경험치 보존(쓴 양+남은 양=얻은 양), 남은 경험치 < 다음 필요량")


func prop_upgrade_roll_invariants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ok := true
	for i in 50:
		var up := UpgradeSystem.new(GameDB.upgrades, i)
		var p := Player.new()
		p.setup("mage", GameDB.get_class_def("mage"), null, 10, 0.1)
		for j in 40:
			var cards := up.roll(rng.randi_range(0, 5))
			var ids := {}
			for c: Dictionary in cards:
				if ids.has(c["id"]) or up.stack_of(c["id"]) >= int(c["max_stack"]):
					ok = false
				ids[c["id"]] = true
			if not cards.is_empty():
				up.apply(cards[rng.randi_range(0, cards.size() - 1)], p)
			if p.stats["attack_interval"] < 0.08 or p.hp > p.stats["max_hp"] or p.stats["projectile_count"] > 8:
				ok = false
		p.free()
	check(ok, "속성: 성장카드 — 중복·최대치 카드 제시 없음, 능력치가 안전 범위 안")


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
