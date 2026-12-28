## 공용 계층: 데이터 읽기 · 세이브 · 프로필 · CSV · 풀
extends "res://tests/suite.gd"


const PROP_RUNS := 300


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


## 깨진 본 파일은 살려 준 백업을 덮지 않고, 바꿔 끼우다 꺼졌으면 다 쓴 임시 파일이 이어받는다
func test_save_survives() -> void:
	_clear_save(TEST_SAVE)
	var st := SaveStore.new(TEST_SAVE, 1, { "a": 0 })
	st.save_data({ "a": 1 })
	st.save_data({ "a": 2 })
	_write(TEST_SAVE, "")
	check(int(st.load_data()["a"]) == 1, "세이브: 빈 파일이 되면 백업에서")
	st.save_data({ "a": 3 })
	_write(TEST_SAVE, "{")
	check(int(st.load_data()["a"]) == 1 and FileAccess.file_exists(TEST_SAVE + SaveStore.KEPT_SUFFIX), "세이브: 깨진 파일은 따로 치워 두고 백업은 그대로 둔다 (또 깨져도 살아난다)")
	st.save_data({ "a": 4 })
	st.save_data({ "a": 5 })
	DirAccess.rename_absolute(ProjectSettings.globalize_path(TEST_SAVE), ProjectSettings.globalize_path(TEST_SAVE + SaveStore.TEMP_SUFFIX))
	var swapped := st.load_data()
	check(int(swapped["a"]) == 5 and st.last_source == SaveStore.SOURCE_TEMP and st.last_error == "", "세이브: 바꿔 끼우는 사이에 꺼졌으면 다 쓴 임시 파일이 이어받는다")
	_clear_save(TEST_SAVE)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## 플레이어 기기에서 난 스크립트 오류도 기록에 남고, 되풀이되는 것은 한 번만, 우리가 남긴 오류는 두 번 적히지 않는다
func test_engine_errors_are_kept() -> void:
	var ear := GameLog.EngineEar.new()
	var lines: Array[String] = []
	ear.heard = func(line: String) -> void: lines.append(line)
	for i: int in 3:
		ear._log_error("_draw", "res://game/a.gd", 7, "", "Invalid access", false, Logger.ERROR_TYPE_SCRIPT, [])
	ear._log_error("push_error", "core.cpp", 1, "[ERROR][Save] 저장 실패", "", false, Logger.ERROR_TYPE_ERROR, [])
	ear._log_error("_ready", "res://game/b.gd", 1, "", "느림", false, Logger.ERROR_TYPE_WARNING, [])
	await get_tree().process_frame
	check(lines == ["Invalid access (res://game/a.gd:7 _draw)"], "기록: 엔진 오류는 같은 말이면 한 번만 %s" % str(lines))
	GameLog._on_engine_error("Failed %s/logs/x (a.gd:1 f)" % OS.get_user_data_dir())
	var told := GameLog.troubles(1)
	check(told.size() == 1 and told[0].contains("[ERROR][Engine] Failed user://logs/x"), "문의: 마지막 오류를 붙이고, 사용자 이름이 든 폴더 길은 가린다 %s" % str(told))


## 저장이 막히면 다시 해 보고, 그래도 안 되면 한 번 알리고, 풀리면 스스로 저장한다
func test_blocked_save() -> void:
	open_fresh_profile()
	var store := Profile.store
	var warned: Array[bool] = []
	var heard := func() -> void: warned.append(true)
	Profile.keeper.stuck.connect(heard)
	Profile.keeper.set_process(false)
	_write(TEST_SAVE, "파일이 폴더 자리를 막고 있다")
	Profile.store = SaveStore.new(TEST_SAVE + "/x.json", Profile.VERSION, Profile.DEFAULTS)
	check(not Profile.save_now() and Profile.unsaved, "저장: 못 쓰면 못 쓴 것으로 남는다")
	for i: int in 40:
		Profile.keeper._process(5.0)
	check(warned.size() == 1 and Profile.keeper.blocked, "저장: 계속 막히면 한 번만 알린다 (%d번)" % warned.size())
	Profile.store = store
	for i: int in 13:
		Profile.keeper._process(5.0)
	check(not Profile.unsaved and not Profile.keeper.blocked, "저장: 풀리면 스스로 저장한다")
	_clear_save(TEST_SAVE)
	Profile.keeper.stuck.disconnect(heard)
	Profile.keeper.set_process(true)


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


## 스팀 클라우드가 옮기는 기록(profile.json)에는 이 기기의 화면 설정이 없고, 예전 기록에 있던 값은 이어받는다
func test_device_settings_stay_here() -> void:
	Profile.set_setting("graphics", FrameRate.PLAIN)
	Profile.set_setting("landscape", true)
	Profile.set_setting("volume", 0.4)
	var record: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(TEST_PROFILE)) as Dictionary)["data"]["settings"]
	check(DeviceSettings.KEYS.all(func(key: String) -> bool: return not record.has(key)) and is_equal_approx(float(record["volume"]), 0.4),
			"기기 설정: 기록 파일에는 화면 설정이 없고 소리는 있다")
	Profile.open(TEST_PROFILE)
	check(Profile.setting("graphics") == FrameRate.PLAIN and bool(Profile.setting("landscape")), "기기 설정: 다시 열어도 유지")
	for suffix: String in ["", SaveStore.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DeviceSettings.path_for(TEST_PROFILE) + suffix))
	Profile.open(TEST_PROFILE)
	check(Profile.setting("graphics") == "auto" and not bool(Profile.setting("landscape")) and is_equal_approx(float(Profile.setting("volume")), 0.4),
			"기기 설정: 다른 PC 에서 기록만 받으면 화면은 처음 값, 소리는 그대로")
	_clear_save(TEST_PROFILE)
	var old := Profile.DEFAULTS.duplicate(true)
	old["settings"]["graphics"] = FrameRate.SHARP
	old["settings"]["landscape"] = true
	SaveStore.new(TEST_PROFILE, Profile.VERSION, {}).save_data(old)
	Profile.open(TEST_PROFILE)
	Profile.save_now()
	Profile.open(TEST_PROFILE)
	check(Profile.setting("graphics") == FrameRate.SHARP and bool(Profile.setting("landscape")), "기기 설정: 예전 기록 하나에 들어 있던 값을 이어받는다")
	open_fresh_profile()


func test_boot_checks() -> void:
	check(Boot.fatal_problems().is_empty(), "부팅: 필수 데이터·장면 문제 없음 %s" % str(Boot.fatal_problems()))
	for path: String in Routes.ALL:
		check(ResourceLoader.exists(path), "부팅: 장면 파일 있음 %s" % path)


## 이야기 순서는 읽을 때 한 번만 줄 세운다 (지도가 한 프레임에 18번 묻는다). 돌려받은 쪽이 고치면 모두가 잘못 보므로 못 고치는 목록이다
func test_story_order_is_shared() -> void:
	var all := GameDB.stage_ids()
	var joined: Array[String] = []
	for chapter: String in GameDB.chapter_ids():
		joined.append_array(GameDB.stage_ids(chapter))
	check(all.is_read_only() and GameDB.chapter_ids().is_read_only() and is_same(all, GameDB.stage_ids()) and all == joined,
			"이야기 순서: 한 번 만든 목록을 다시 쓰고, 챕터를 이어 붙인 것과 같다")


## 읽다 실패한 파일은 거둬야 다시 읽을 수 있다 (두고 가면 [다시 시도] 가 옛 실패만 받는다)
func test_read_again() -> void:
	const Background := preload("res://core/background.gd")
	var path := "user://test_read_again.tres"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[gd_resource type=\"Gradient\" format=3]\n\n[resource]\n")
	file.close()
	var asked := Background.read(path)
	var first := Background.take(path)
	check(asked == OK and first is Gradient and Background.take(path) == null, "뒤에서 읽기: 한 번 받은 것은 비어 있고, 맡기지 않은 것을 받아도 멈추지 않는다")
	var again := Background.read(path)
	check(again == OK and Background.take(path) is Gradient, "뒤에서 읽기: 거둔 뒤에는 다시 읽는다")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
