## 지금 화면이 그래픽 메모리에 올려 둔 그림을 큰 것부터 적는다 (무엇이 쓸데없이 올라와 있는지 찾는 도구).
## 사용: godot --path . res://tools/verify/texture_list.tscn -- [lobby|battle] [wide] [최소 MB]   창이 필요하다 (--headless 는 0)
## 로비는 전투 탭으로 막 들어온 상태 → 탭을 모두 연 뒤, 전투는 그 로비를 거쳐 들어간 상태
extends Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://texture_list_%d.json" % OS.get_process_id())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = true
	Profile.set_setting("language", "ko")
	Profile.select_class("bellkeeper")
	get_tree().root.size = Vector2i(2276, 1280) if "wide" in args else Vector2i(720, 1280)
	var least := 1.0
	for arg: String in args:
		if arg.is_valid_float():
			least = arg.to_float()
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": "battle" })
	add_child(lobby)
	await _wait(1.0)
	_list("로비 (전투 탭)", least)
	for tab: String in ["character", "tower", "weapon", "gacha", "battle"]:
		lobby.select_tab(tab, false)
		await _wait(0.4)
	_list("로비 (탭 모두)", least if "lobby" in args else 1000.0)
	if "battle" in args:
		lobby.queue_free()
		await _wait(0.3)
		var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
		battle.enter({ "class_id": "bellkeeper", "stage_id": "forest_3" })
		add_child(battle)
		await _wait(2.0)
		_list("전투", least)
		battle.queue_free()
		await _wait(0.3)
	get_tree().quit()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _list(title: String, least: float) -> void:
	var rows: Array[Array] = []
	var total := 0.0
	var folders: Array[String] = ["res://art", "res://game"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub: String in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(sub))
		for file: String in DirAccess.get_files_at(folder):
			var path := folder.path_join(file.trim_suffix(".import"))
			if not file.ends_with(".import") or not ResourceLoader.has_cached(path):
				continue
			var texture := load(path) as Texture2D
			if texture != null:
				var mb := texture.get_image().get_data_size() / 1048576.0
				total += mb
				rows.append([mb, texture.get_width(), texture.get_height(), path])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("== %s: 그래픽 메모리 %.1f MB, 그림 파일 %d장 %.1f MB" % [title, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, rows.size(), total])
	for row: Array in rows:
		if row[0] >= least:
			print("  %6.2f  %d×%d  %s" % row)
