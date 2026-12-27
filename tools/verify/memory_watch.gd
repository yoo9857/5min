## 화면을 닫은 뒤 메모리가 정말 돌아오는지 용량으로 잰다 (leak_hunt 는 물체의 수, 이것은 MB). 창이 필요하다 (--headless 는 그래픽 메모리가 0)
## 사용: godot --path . res://tools/verify/memory_watch.tscn -- [wide] [left] [rounds=8] [이름 …]     left = 닫은 뒤에도 남은 큰 그림의 이름
## 한 줄 = 이름 · 처음 · 열었을 때 가장 큼 · 닫은 뒤 · 다시 되풀이할 때마다 늘어난 양 (그래픽 / 일반, MB). 되풀이마다 1 MB 넘게 늘면 종료 코드에 센다
extends Node

const ROUNDS := 4
## 닫은 뒤에도 남은 그림은 이 크기(MB)부터 이름을 적는다
const NAMED := 1.0
const SLACK := 1.0

var _bad := 0
var _peak := Vector2.ZERO


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://memory_watch_%d.json" % OS.get_process_id())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = true
	Profile.set_setting("language", "ko")
	Profile.set_setting("landscape", "wide" in args)
	Profile.data["wallet"] = { "coins": 9000000, "gems": 900000, "claws": 50, "scales": 50 }
	var stars := {}
	for id: String in GameDB.stage_ids():
		stars[id] = 3
	Profile.data["story"] = { "stars": stars, "stage": "forest_3" }
	args.erase("wide")
	var naming := "left" in args
	args.erase("left")
	var rounds := ROUNDS
	for arg: String in args.duplicate():
		if arg.begins_with("rounds="):
			rounds = arg.to_int()
			args.erase(arg)
	var cases: Dictionary[String, Callable] = { "guide": _guide, "tabs": _tabs, "bless": _bless, "enhance": _enhance, "pull": _pull, "battle": _battle }
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": "battle" })
	add_child(lobby)
	await _wait(2.0)
	lobby._attendance.hide()
	lobby.consent.hide()
	print("memory: 로비 %s" % _text(_now()))
	var seen := 0
	for id: String in cases:
		if not args.is_empty() and id not in args:
			continue
		seen += 1
		var before := _now()
		var shelf := _pictures() if naming else {}
		var after: Array[Vector2] = []
		for i: int in rounds:
			_peak = Vector2.ZERO
			await cases[id].call(lobby)
			await _wait(0.6)
			after.append(_now())
		var step := (after[-1] - after[0]) / (rounds - 1.0)
		var bad := maxf(step.x, step.y) > SLACK
		_bad += int(bad)
		print("%s %-8s 처음 %s · 열면 %s · 닫으면 %s · 되풀이마다 %+.2f / %+.2f" % ["✗" if bad else "✓", id, _text(before), _text(_peak), _text(after[0]), step.x, step.y])
		var held := _pictures() if naming else {}
		for path: String in held:
			if float(held[path]) - float(shelf.get(path, 0.0)) >= NAMED:
				print("    남음 %5.1f MB  %s" % [float(held[path]) - float(shelf.get(path, 0.0)), path])
	get_tree().quit(_bad if seen > 0 else 1)


## { 그림 경로: MB } 지금 읽혀 있는 그림 파일들
static func _pictures() -> Dictionary:
	var out := {}
	var folders: Array[String] = ["res://art", "res://game"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub: String in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(sub))
		for file: String in DirAccess.get_files_at(folder):
			var path := folder.path_join(file.trim_suffix(".import"))
			if file.ends_with(".import") and ResourceLoader.has_cached(path):
				var texture := load(path) as Texture2D
				if texture != null:
					out[path] = texture.get_image().get_data_size() / 1048576.0
	return out


static func _now() -> Vector2:
	return Vector2(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED), Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0


static func _text(use: Vector2) -> String:
	return "%.0f / %.0f" % [use.x, use.y]


func _mark() -> void:
	_peak = _peak.max(_now())


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _guide(lobby: Lobby) -> void:
	var guide := lobby.entry.guide
	for id: String in GameDB.bal("guide.chapters", {}):
		Guide.open_chapter(id)
	guide.open_book()
	for chapter: String in GuideBook.CHAPTERS:
		guide.book.turn_to(chapter)
		await _wait(0.12)
		_mark()
	guide.book.shut()


func _tabs(lobby: Lobby) -> void:
	for tab: String in ["character", "tower", "weapon", "gacha", "battle"]:
		lobby.select_tab(tab, false)
		await _wait(0.2)
		_mark()


func _bless(lobby: Lobby) -> void:
	lobby.select_tab("character", false)
	lobby._character_page.shelf.aura.pressed.emit()
	await _wait(1.0)
	_mark()
	lobby.go_back()
	lobby.select_tab("battle", false)


func _enhance(lobby: Lobby) -> void:
	Profile.data["enhance"] = { "levels": {}, "spent": {}, "aura": {} }
	Profile.set_enhance_level("character", Profile.selected_class(), 7)
	lobby.select_tab("character", false)
	await _wait(0.2)
	lobby._character_page.loadout.enhance_button.pressed.emit()
	for i: int in 70:
		await _wait(0.1)
		_mark()
		if LobbyGuide.EnhanceRite.on_stage == 0:
			break
	lobby.select_tab("battle", false)


func _pull(lobby: Lobby) -> void:
	lobby.select_tab("gacha", false)
	lobby._shop_page.show_section("gacha")
	await _wait(0.2)
	lobby._gacha_page.pull(10)
	await _wait(1.0)
	_mark()
	lobby._gacha_page.reveal.skip()
	await _wait(0.3)
	lobby._gacha_page.reveal.close()
	lobby.select_tab("battle", false)


func _battle(lobby: Lobby) -> void:
	lobby.hide()
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "bellkeeper", "stage_id": "forest_3" })
	add_child(battle)
	await _wait(1.5)
	_mark()
	battle.queue_free()
	await _wait(0.2)
	lobby.show()
