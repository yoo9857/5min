## 이야기 1-1~1-10 또는 2-1~2-10(실행 인자 -- pass)의 전투 장면 비교.
##   godot --path . res://tools/verify/stage_map_shots.tscn
## evidence/stage_maps_<시각>/ 에 입장 직후 HUD, 중앙 마법진, 대표 장식물, 1-5 다리와 비교표를 저장한다.
extends Node

const COLUMNS := 5
const THUMB_WIDTH := 240
const STAGE_COUNT := 10

var _dir := ""
var _shots: Array[String] = []
var _sheets: Dictionary = {}
var _records: Array[Dictionary] = []
var _problems: Array[String] = []


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		GameLog.error("Verify", "전장 촬영에는 화면이 필요합니다. --headless 없이 실행하세요.")
		get_tree().quit(1)
		return
	var errors_before := GameLog.error_count
	var chapter := "pass" if "pass" in OS.get_cmdline_user_args() else "forest"
	_dir = "res://evidence/stage_maps_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	if chapter == "pass":
		_dir = "res://evidence/chapter2/battle/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.unlock_all = true
	Profile.open("user://verify_stage_maps.json")
	Profile.set_setting("language", "ko")
	var scene: PackedScene = load(Routes.BATTLE)
	for i: int in STAGE_COUNT:
		var id := "%s_%d" % [chapter, i + 1]
		var battle := scene.instantiate() as Battle
		battle.enter({ "stage_id": id, "class_id": "swordsman" })
		add_child(battle)
		await get_tree().process_frame
		await get_tree().create_timer(0.45, true, false, true).timeout
		await _capture(battle, id, i)
		battle.queue_free()
		await get_tree().process_frame
	for kind: String in _sheets:
		_save(_sheets[kind], "compare_" + kind)
	var result := { "shots": _shots, "stages": _records, "problems": _problems, "errors_logged": GameLog.error_count - errors_before }
	var message := JsonIO.write(_dir + "summary.json", result, false)
	if message != "":
		GameLog.error("Verify", message)
	GameLog.info("Verify", "이야기 전장 증거 저장: %s (PNG %d장) %s" % [ProjectSettings.globalize_path(_dir), _shots.size(), str(_problems)])
	get_tree().quit(0 if message == "" and result["errors_logged"] == 0 and _problems.is_empty() else 1)


func _capture(battle: Battle, id: String, index: int) -> void:
	var m := battle._layout
	if battle.state != Battle.State.RUNNING or battle.stage_id != id or m == null or m.map_id != id or not m.is_valid():
		_problems.append(id + ": 전용 전장 진입 실패")
		return
	if not battle._hud.visible or battle._hud.is_modal_open() or battle._hud.header.minimap == null or battle._hud.header.minimap._layout != m or battle._spawner._layout != m:
		_problems.append(id + ": 전투 HUD · 미니맵 · 웨이브 전장 연결 실패")
	var marks := MapLayout.points(m.terrain.get("landmarks", []))
	var bridges := m.bridges()
	var core: Vector2 = m.nodes[m.core_node]
	var circle := battle._circle.global_position
	if not Vector2(circle.x, circle.z).is_equal_approx(core):
		_problems.append(id + ": 실제 마법진과 도로 종점이 일치하지 않음")
	var record := { "stage": id, "map": m.map_id, "name": m.map_name, "terrain": m.terrain.get("set", ""),
			"gates": m.gates.size(), "bridges": bridges.size(), "landmarks": marks.size() }
	if m.snowbound():
		record["routes"] = _sample_paths(m)
		var scenery := battle.find_child("PassLandmarks",true,false) as MeshInstance3D
		if scenery == null or scenery.mesh == null or scenery.mesh.get_surface_count() != 2:
			_problems.append(id + ": 설원 구조물이나 접지 그림자가 없음")
		else:
			record["scenery_vertices"] = scenery.mesh.surface_get_array_len(0)
	_records.append(record)
	var prefix := "%02d_%s_" % [index + 1, id]
	## 첫 장은 카메라나 HUD를 바꾸지 않은 실제 출전 화면이다.
	await _shot(prefix, "hud", index)
	battle.set_process(false)
	battle._hud.visible = false
	var spots := { "core": core }
	if m.terrain.has("winter"):
		var vista: Array = m.terrain.winter.vista
		spots["vista"] = Vector2(vista[0],vista[1])
	if marks.is_empty():
		_problems.append(id + ": 장식물 위치 없음")
	else:
		spots["landmark"] = marks[0]
	if id == "forest_5" or (m.snowbound() and not bridges.is_empty()):
		if bridges.is_empty():
			_problems.append(id + ": 다리 없음")
		else:
			var nearest: Vector2 = bridges[0]["center"]
			for bridge: Dictionary in bridges:
				var point: Vector2 = bridge["center"]
				if point.distance_to(core) < nearest.distance_to(core):
					nearest = point
			spots["bridge"] = nearest
	for kind: String in spots:
		var target: Vector2 = spots[kind]
		var focus := target.clamp(m.camera_range.position, m.camera_range.end)
		record[kind] = [target.x, target.y]
		battle._cam.position = Vector3(focus.x, 0.0, focus.y) + battle._cam_offset
		await _shot(prefix, kind, index)
	if id.begins_with("pass_"):
		## 입장과 똑같은 첫 웨이브의 관문. 얼음길 위 실제 마물의 깊이와 색을 확인한다.
		var gate := str(GameDB.stage_waves(id)[0].gate)
		var at := m.gate_position(gate).clamp(m.camera_range.position, m.camera_range.end)
		battle._cam.position = Vector3(at.x,0.0,at.y) + battle._cam_offset
		await get_tree().create_timer(0.84, true, false, true).timeout
		await _shot(prefix, "gate", index)


## 실제 몬스터와 같은 분기 규칙으로 검수 지도용 경로를 모은다.
func _sample_paths(m: MapLayout) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12489
	var paths := {}
	for gate: String in m.gates:
		var unique: Array = []
		for i: int in 32:
			var line: Array = []
			for p: Vector2 in m.route(gate, rng):
				line.append([snappedf(p.x,0.01),snappedf(p.y,0.01)])
			if line.is_empty() or line.back() != [0.0,0.0]:
				_problems.append(m.map_id + " " + gate + " 경로 단절")
			elif line not in unique:
				unique.append(line)
		paths[gate] = unique
	return paths


func _shot(prefix: String, kind: String, index: int) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		_problems.append(prefix + kind + ": 화면 캡처 실패")
		return
	_save(img, prefix + kind)
	if kind == "bridge":
		return
	var height := roundi(float(img.get_height()) * THUMB_WIDTH / img.get_width())
	img.resize(THUMB_WIDTH, height, Image.INTERPOLATE_LANCZOS)
	if not _sheets.has(kind):
		_sheets[kind] = Image.create_empty(THUMB_WIDTH * COLUMNS, height * ceili(float(STAGE_COUNT) / COLUMNS), false, img.get_format())
	var sheet: Image = _sheets[kind]
	var offset := Vector2i((index % COLUMNS) * THUMB_WIDTH, floori(float(index) / COLUMNS) * height)
	sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), offset)


func _save(img: Image, label: String) -> void:
	var err := img.save_png(_dir + label + ".png")
	if err == OK:
		_shots.append(label)
	else:
		_problems.append(label + ": " + error_string(err))
