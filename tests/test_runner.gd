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
	print("\n결과: 통과 %d / 실패 %d" % [_passes, _fails])
	get_tree().quit(_fails)


func check(cond: bool, name: String) -> void:
	if cond:
		_passes += 1
		print("  PASS  ", name)
	else:
		_fails += 1
		printerr("  FAIL  ", name)


func test_data_loaded() -> void:
	check(GameDB.load_errors.is_empty(), "데이터 파일 오류 없음 %s" % str(GameDB.load_errors))
	check(GameDB.classes.has("swordsman") and GameDB.classes.has("mage"), "검사·마법사 존재")
	check(GameDB.waves.size() > 0, "웨이브 존재")
	for e in GameDB.waves:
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
	pool.setup("t", func(): return Node3D.new(), 2, 1)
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
	bad.setup("bad", func(): return 123, 1)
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
	var ids := cards.map(func(c): return c["id"])
	check(cards.size() == 3, "카드 3장")
	check(ids.size() == {}.merged(_to_set(ids)).size(), "카드 중복 없음")
	var p := Player.new()
	add_child(p)
	p.setup("mage", GameDB.get_class_def("mage"), null, 10, 0.1)
	var card: Dictionary = GameDB.upgrades.filter(func(c): return c["id"] == "multishot")[0]
	for i in 5:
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
	for i in 30:
		battle._process(1.0)   # 30초 빨리 감기
		await get_tree().physics_frame
	check(battle.state != battle.State.CLASS_SELECT, "전투 시작됨")
	check(battle._spawner.alive_count() > 0, "몬스터 생성됨")
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


func _to_set(arr: Array) -> Dictionary:
	var d := {}
	for x in arr:
		d[x] = true
	return d
