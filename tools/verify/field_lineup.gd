## 실제 전투 카메라로 전 직업의 체력바·발 위치·공격 자세를 비교한다.
## godot --path . --resolution 720x1280 res://tools/verify/field_lineup.tscn
extends Node

const COLUMNS := 4
const TILE := Vector2i(256, 240)
var _dir := ""
var _sheets: Dictionary = {}
var _issues: Array[String] = []
var _shots: Array[String] = []


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	var before := GameLog.error_count
	_dir = "res://evidence/lineup_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.unlock_all = true
	Profile.open("user://verify_lineup.json")
	var scene := load(Routes.BATTLE) as PackedScene
	var codes := GameDB.locales()
	var classes := GameDB.classes.keys()
	for i: int in classes.size():
		var id := str(classes[i])
		Profile.set_setting("language", codes[i % codes.size()])
		var battle := scene.instantiate() as Battle
		battle.enter({ "stage_id": "forest_5", "class_id": id })
		add_child(battle)
		await get_tree().create_timer(0.65).timeout
		battle.set_process(false)
		var hero := battle._players[0]
		if hero._sprite == null or hero._mesh != null:
			_issues.append(id + ": 전투 그림 누락")
		if i < codes.size():
			await _shot("intro_" + codes[i])
		await _cell(battle, i, "idle")
		var count := [0]
		hero.attacked.connect(func() -> void: count[0] += 1)
		battle._spawner._spawn_one("orc_elite", 90.0, "north")
		var enemy := get_tree().get_nodes_in_group("monsters").back() as Monster
		enemy.set_physics_process(false)
		enemy.global_position = hero.global_position + Vector3.RIGHT * 2.7
		await get_tree().create_timer(0.14).timeout
		await _cell(battle, i, "attack")
		if count[0] == 0:
			_issues.append(id + ": 근처의 적을 공격하지 않음")
		if id in ["swordsman", "mage"]:
			battle._cam.position.x += 6.0
			await _shot("edge_" + id)
		battle.queue_free()
		await get_tree().process_frame
	for kind: String in _sheets:
		_save(_sheets[kind], kind)
	var result := { "classes": classes, "shots": _shots, "issues": _issues, "errors_logged": GameLog.error_count - before }
	var err := JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "%s %s" % [ProjectSettings.globalize_path(_dir), JSON.stringify(result)])
	get_tree().quit(0 if err == "" and _issues.is_empty() and result["errors_logged"] == 0 else 1)


func _cell(battle: Battle, i: int, kind: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var scale := float(img.get_width()) / get_viewport().get_visible_rect().size.x
	var feet := battle._cam.unproject_position(battle._players[0].global_position)
	var corner := Vector2i(((feet - Vector2(TILE.x * 0.5, TILE.y * 0.75)) * scale).round())
	var tile := img.get_region(Rect2i(corner, Vector2i((Vector2(TILE) * scale).round())))
	tile.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	if not _sheets.has(kind):
		var rows := ceili(float(GameDB.classes.size()) / COLUMNS)
		_sheets[kind] = Image.create_empty(COLUMNS * TILE.x, rows * TILE.y, false, img.get_format())
	var sheet: Image = _sheets[kind]
	sheet.blit_rect(tile, Rect2i(Vector2i.ZERO, TILE), Vector2i(i % COLUMNS, floori(float(i) / COLUMNS)) * TILE)


func _shot(label: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_save(get_viewport().get_texture().get_image(), label)


func _save(img: Image, label: String) -> void:
	if img.save_png(_dir + label + ".png") == OK:
		_shots.append(label)
	else:
		_issues.append(label + ": 캡처 저장 실패")
