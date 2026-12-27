## 헤드리스 시험 실행기. 시험은 tests/suites/<영역>.gd 에 있고, test_ · prop_ 로 시작하는 함수를 스스로 찾아 부른다 (목록을 적지 않는다).
##   godot --headless --path . res://tests/test_runner.tscn                         전부 (CI)
##   godot --headless --path . res://tests/test_runner.tscn -- story gacha          고른 영역만
##   godot --headless --path . res://tests/test_runner.tscn -- story.test_tales     시험 하나만
##   뒤에 --verbose 를 붙이면 통과한 확인도 모두 적고, --list 는 돌리지 않고 이름만 적는다
## 평소에는 python tools/test.py 를 쓴다: 고친 것과 이어진 영역만 골라 나란히 돌린다.
## 종료 코드 0 = 전부 통과. 스크립트 오류 · 끝나지 않는 시험 · 확인이 하나도 없는 시험도 실패다.
extends Node

const Suite := preload("res://tests/suite.gd")
const ErrorWatch := preload("res://tests/error_watch.gd")
const SUITE_DIR := "res://tests/suites/"
const LIMIT_MS := 180_000
## 스크립트 오류가 난 시험은 끝났다는 신호가 오지 않을 수 있다 → 이만큼만 더 기다린다
const BROKEN_MS := 2_000
const MAX_EXIT_CODE := 125

var _fails := 0
var _passes := 0
var _verbose := false
var _watch := ErrorWatch.new()


## 시험에는 장터가 없다: 출시 설정(진짜 결제)이어도 상점 시험은 테스트 결제로 산다. 진짜 결제의 길은 net_checks 의 _store 가 본다
func _ready() -> void:
	(GameDB.balance["shop"] as Dictionary)["test_purchase"] = true
	(GameDB.balance["backend"] as Dictionary)["store"] = "test"
	var picks: Array[String] = []
	var listing := false
	for arg: String in OS.get_cmdline_user_args():
		match arg:
			"--verbose": _verbose = true
			"--list": listing = true
			_: picks.append(arg)
	OS.add_logger(_watch)
	var plan := _plan(picks)
	for area: String in plan:
		if listing:
			for title: String in plan[area]:
				print("%s.%s" % [area, title])
		else:
			await _play_area(area, plan[area])
	if not listing:
		await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
		print("\n결과: 통과 %d / 실패 %d" % [_passes, _fails])
	OS.remove_logger(_watch)
	get_tree().quit(mini(_fails, MAX_EXIT_CODE))


## 영역 이름 → 부를 시험 이름들. 고른 이름이 없는 것이면 실패로 적는다 (오타가 '전부 통과'로 보이지 않게)
func _plan(picks: Array[String]) -> Dictionary:
	var plan := {}
	var unknown := picks.duplicate()
	for file: String in DirAccess.get_files_at(SUITE_DIR):
		if file.get_extension() != "gd":
			continue
		var area := file.get_basename()
		if not picks.is_empty() and not picks.any(func(pick: String) -> bool: return pick.get_slice(".", 0) == area):
			continue
		var titles := _titles(SUITE_DIR + file)
		var chosen := titles.filter(func(title: String) -> bool:
			return picks.is_empty() or area in picks or "%s.%s" % [area, title] in picks)
		if not chosen.is_empty():
			plan[area] = chosen
		unknown = unknown.filter(func(pick: String) -> bool:
			return pick != area and not (pick.begins_with(area + ".") and pick.trim_prefix(area + ".") in titles))
	for pick: String in unknown:
		_note(false, "'%s' 라는 영역 · 시험이 없다 (--list 로 이름을 본다)" % pick)
	return plan


func _titles(path: String) -> Array[String]:
	var out: Array[String] = []
	var script := load(path) as GDScript
	if script == null or not script.can_instantiate():
		_note(false, "%s 를 읽지 못함" % path)
		return out
	for method: Dictionary in script.get_script_method_list():
		var title := str(method["name"])
		if (title.begins_with("test_") or title.begins_with("prop_")) and title not in out:
			out.append(title)
	return out


func _play_area(area: String, titles: Array) -> void:
	var suite := (load(SUITE_DIR + area + ".gd") as GDScript).new() as Suite
	suite.name = area
	suite.report = _note
	add_child(suite)
	suite.open_fresh_profile()
	var fails := _fails
	var passes := _passes
	var began := Time.get_ticks_msec()
	for title: String in titles:
		await _play(suite, title)
	print("영역 %s: 통과 %d / 실패 %d (%.1f초)" % [area, _passes - passes, _fails - fails, (Time.get_ticks_msec() - began) / 1000.0])
	suite.queue_free()
	await get_tree().process_frame


func _play(suite: Suite, title: String) -> void:
	var label := "%s.%s" % [suite.name, title]
	var before := _passes + _fails
	var began := Time.get_ticks_msec()
	var deadline := began + LIMIT_MS
	var state := { "done": false }
	if _verbose:
		print("▶ ", label)
	_call_test(suite, title, state)
	while true:
		for hit: String in _watch.take():
			_note(false, "%s: 스크립트 오류 %s" % [label, hit])
			deadline = mini(deadline, Time.get_ticks_msec() + BROKEN_MS)
		if state["done"]:
			break
		if Time.get_ticks_msec() > deadline:
			_note(false, "%s: 끝나지 않음 (%.0f초)" % [label, (Time.get_ticks_msec() - began) / 1000.0])
			break
		await get_tree().process_frame
	if _passes + _fails == before:
		_note(false, "%s: 확인한 것이 하나도 없음" % label)
	if _verbose:
		print("  %.1f초" % ((Time.get_ticks_msec() - began) / 1000.0))


func _call_test(suite: Suite, title: String, state: Dictionary) -> void:
	await suite.call(title)
	state["done"] = true


func _note(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
		if _verbose:
			print("  PASS  ", label)
	else:
		_fails += 1
		printerr("  FAIL  ", label)
