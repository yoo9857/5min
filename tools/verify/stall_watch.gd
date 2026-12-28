## 멈춤 찾기: 켜기 → 로비 → 탭 다섯 · 창 여섯 → 출전 → 복귀 → 보스 → 복귀 → 긴 밤 → 복귀를 실제로 돌며, 화면에 그림이 새로 나온 간격이
## 긴 순간을 어느 단계였는지 이름과 함께 적는다. 들를 때마다 그래픽 · 일반 메모리도 적어, 되돌아온 로비가 처음 로비보다 불어나지 않았는지 본다.
## <godot> --path . res://tools/verify/stall_watch.tscn -- [wide] [loads] [hero=용사] [stage=판] [only=battle,tour,boss,night] [times=번]
## only = 이것만 (켜기 · 로비는 늘 한다), times = 되풀이 (가끔만 나오는 멈춤을 잡을 때)
## loads = 화면을 조립하는 동안 그 자리에서 읽은 그림 · 셰이더 (미리 읽기 목록 arrival_cache.gd 에서 빠진 것 → 로딩 화면이 멈춘다)
## 종료 코드 = LIMIT_MS 를 넘긴 순간의 수. 다른 일을 끄고 잰다 (docs/PERFORMANCE.md 2장)
extends Node

const Arrival := preload("res://game/app/arrival.gd")
## 이보다 길면 표에 적는다 (60프레임에서 두 번 놓침)
const NOTE_MS := 34.0
## 이보다 길면 눈에 띄는 멈춤이라 실패로 센다
const LIMIT_MS := 60.0
const GIVE_UP_SEC := 14.0
## 그 자리에서 읽으면 멈추는 것들
const HEAVY: Array[String] = ["png", "webp", "jpg", "svg", "gdshader", "tres", "wav", "ogg"]

var _stage := Node.new()
var _last := 0
var _where := ""
var _stalls: Array = []
var _stations: Array = []
var _legs: Array = []
var _hero := "priest"
var _stage_id := "pass_3"
var _times := 1
var _plan: PackedStringArray = ["battle", "tour", "boss", "night", "again"]
var _files: Array[String] = []
var _before := {}
var _late := {}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("stall_watch 는 창이 필요하다")
		get_tree().quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var wide := "wide" in args
	get_window().size = Vector2i(1280, 720) if wide else Vector2i(720, 1280)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://stall_%d.json" % Time.get_ticks_usec())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = true
	Profile.set_setting("language", "ko")
	Profile.set_setting("landscape", wide)
	for arg: String in args:
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"hero": _hero = value
			"stage": _stage_id = value
			"times": _times = maxi(1, value.to_int())
			"only": _plan = value.split(",")
	Profile.select_class(_hero)
	if "loads" in args:
		_walk("res://art")
		_walk("res://game")
	var stars := {}
	for id: String in GameDB.stage_ids():
		stars[id] = 3
	Profile.data["story"] = { "stage": _stage_id, "stars": stars }
	Router.stage = _stage
	add_child(_stage)
	await _rest(4)
	_last = Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(_drawn)
	_where = "boot"
	_stage.add_child((load(Routes.BOOT) as PackedScene).instantiate())
	await get_tree().process_frame
	await _travel("켜기", Routes.LOBBY)
	await _lobby(true)
	for i: int in _times:
		var mark := "" if i == 0 else " %d" % (i + 1)
		for leg: String in _plan:
			match leg:
				"battle":
					await _fight("전투" + mark, { "stage_id": _stage_id, "class_id": _hero })
				"tour":
					await _tour()
				"boss":
					await _fight("보스" + mark, { "mode": "boss", "class_id": _hero })
				"night":
					await _fight("긴 밤" + mark, { "mode": "endless", "class_id": _hero })
				"again":
					await _fight("다시 전투" + mark, { "stage_id": _stage_id, "class_id": _hero })
	RenderingServer.frame_post_draw.disconnect(_drawn)
	_tell(wide)


func _fight(leg: String, params: Dictionary) -> void:
	_mark(leg + " 누름")
	Router.goto(Routes.BATTLE, params)
	await _travel(leg, Routes.BATTLE)
	_mark(leg + " 시작 직후")
	await _seconds(2.5)
	_station(leg)
	Router.goto(Routes.LOBBY)
	await _travel(leg + " → 로비", Routes.LOBBY)
	await _lobby(false)


func _lobby(first: bool) -> void:
	var home := _shown() as Lobby
	home.consent.hide()
	home._attendance.hide()
	_mark("로비 도착 직후")
	await _seconds(2.0 if first else 1.0)
	_station("로비")


func _tour() -> void:
	var home := _shown() as Lobby
	for tab: String in ["character", "tower", "weapon", "gacha", "battle"]:
		_mark("탭 " + tab)
		home.select_tab(tab)
		await _seconds(0.7)
	var windows: Dictionary[String, Callable] = {
		"설정": home._settings.show, "출석": home.open_attendance, "미션": home.open_daily, "이벤트": home.open_events, "우편": home.open_mail,
		"랭킹": home._ranking.open, "보스 준비": home._boss.open, "가이드북": home.entry.guide.open_book }
	for title: String in windows:
		_mark("창 " + title)
		windows[title].call()
		await _seconds(0.5)
		_mark("창 닫기 " + title)
		home.go_back()
		await _seconds(0.25)
	_station("로비 다 열어 봄")


## 지금 단계의 이름. 프로파일러가 붙어 있으면(script_profile.py --sum) 거기에도 알려 단계마다 어느 함수가 오래 걸렸는지 나눠 본다
func _mark(where: String) -> void:
	if where != _where and EngineDebugger.is_active():
		EngineDebugger.send_message("perf:phase", [where])
	_where = where


func _travel(leg: String, to: String) -> void:
	var began := Time.get_ticks_msec()
	var building := false
	var built := began
	var cache: RefCounted = (Router._view as Arrival)._cache if Router._view is Arrival else null
	var fetched := 0
	while Router.busy and Time.get_ticks_msec() - began < GIVE_UP_SEC * 1000.0:
		_mark(leg + " · " + _step(to))
		if not building and "조립" in _where:
			building = true
			built = Time.get_ticks_msec()
			_before = _cached()
		if fetched == 0 and cache != null and Time.get_ticks_msec() - began > 200 and bool(cache.call("idle")):
			fetched = Time.get_ticks_msec()
		await get_tree().process_frame
	if Router.busy or Router.current_path != to:
		push_error("%s: %s 에 가지 못했다" % [leg, to])
		get_tree().quit(1)
	if not _files.is_empty():
		_late[leg] = _cached().keys().filter(func(path: String) -> bool: return not _before.has(path))
	_legs.append([leg, (Time.get_ticks_msec() - began) / 1000.0, (built - began) / 1000.0, maxi(0, fetched - began) / 1000.0])


func _walk(folder: String) -> void:
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in HEAVY:
			_files.append(folder + "/" + file)
	for inner: String in DirAccess.get_directories_at(folder):
		if inner != "raw":
			_walk(folder + "/" + inner)


func _cached() -> Dictionary:
	var out := {}
	for path: String in _files:
		if ResourceLoader.has_cached(path):
			out[path] = true
	return out


func _step(to: String) -> String:
	var view := Router._view as Arrival
	if view == null:
		return "로딩 화면 없음"
	if view.mounted:
		return "밝아지는 중"
	var scene := _shown()
	if scene is Battle and to == Routes.BATTLE and (scene as Battle).entry != null:
		var entry: Object = (scene as Battle).entry
		var label := "조립 " + str(entry.get("Step").keys()[int(entry.get("_step"))])
		var dressing: Object = entry.get("_dressing")
		return label + (" " + str(dressing.get("Step").keys()[int(dressing.get("step"))]) if label.ends_with("SCENERY") else "")
	if scene is Lobby and to == Routes.LOBBY and (scene as Lobby).entry != null:
		return "로비 조립 %d" % int((scene as Lobby).entry.get("_cursor"))
	return "읽는 중"


func _drawn() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	if ms >= NOTE_MS:
		_stalls.append([_where, snappedf(ms, 0.1)])


func _station(where: String) -> void:
	_stations.append([where, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, int(Performance.get_monitor(Performance.OBJECT_COUNT))])


func _shown() -> Node:
	return _stage.get_child(-1)


func _seconds(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _rest(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


func _tell(wide: bool) -> void:
	var over := 0
	print("== 멈춘 순간 (%d ms 넘음, %s)" % [int(NOTE_MS), "가로" if wide else "세로"])
	for line: Array in _stalls:
		var bad := float(line[1]) > LIMIT_MS
		over += int(bad)
		print("%s %7.1f ms  %s" % ["✗" if bad else "·", line[1], line[0]])
	print("== 걸린 시간")
	for line: Array in _legs:
		print("  %5.2f초  %s (조립 시작 %.2f · 미리 읽기 끝 %.2f)" % [line[1], line[0], line[2], line[3]])
	print("== 메모리 (그래픽 MB · 일반 MB · 객체)")
	for line: Array in _stations:
		print("  %6.1f  %6.1f  %6d  %s" % [line[1], line[2], line[3], line[0]])
	for leg: String in _late:
		print("== %s: 조립하며 그 자리에서 읽은 파일 %d개" % [leg, (_late[leg] as Array).size()])
		for path: String in _late[leg]:
			print("  ", path.trim_prefix("res://"))
	print("stall_watch: %d ms 를 넘긴 멈춤 %d · 기록된 오류 %d" % [int(LIMIT_MS), over, GameLog._ear._told.size()])
	Router.stage = null
	get_tree().quit(mini(over + GameLog._ear._told.size(), 100))
