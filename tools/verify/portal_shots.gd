## 관문별 실제 소환과 첫 1초의 이동을 같은 카메라로 비교한다. 로컬 모드 전용.
## godot --path . --fixed-fps 60 --resolution 720x1280 res://tools/verify/portal_shots.tscn
extends Node

const FPS := 60
const SIZE := Vector2i(720, 1280)
const LEAD_FRAMES := 48
const STAGES := {
	"forest_1": { "north": "slime", "south": "golem_boss", "east": "goblin", "west": "bat", "southwest": "slime" },
	"forest_7": { "north": "bat", "south": "golem_boss" }
}

var _dir := ""
var _shots: Array[String] = []
var _records: Array[Dictionary] = []
var _problems: Array[String] = []
var _spawn_gate := ""


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or Backend.mode() != Backend.MODE_LOCAL:
		GameLog.error("Verify", "관문 촬영은 로컬 모드에서 화면이 필요합니다.")
		get_tree().quit(1)
		return
	var errors_before := GameLog.error_count
	_dir = "res://evidence/portal_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	GameLog.info("Verify", ProjectSettings.globalize_path(_dir))
	Profile.open("user://verify_portal.json")
	Events.gate_spawned.connect(_on_spawn)
	var scene: PackedScene = load(Routes.BATTLE)
	for stage: String in STAGES:
		var battle := scene.instantiate() as Battle
		battle.enter({ "class_id": "swordsman", "stage_id": stage })
		add_child(battle)
		## 시간표와 따라가기만 멈춘다. 관문 효과와 몬스터의 물리 이동은 그대로 진행한다.
		battle.set_process(false)
		battle._hud.visible = false
		await RenderingServer.frame_post_draw
		if battle.state != Battle.State.RUNNING or battle._layout.map_id != stage:
			_problems.append(stage + ": 전장 진입 실패")
		else:
			for gate: String in STAGES[stage]:
				await _capture(battle, gate, STAGES[stage][gate])
		battle.queue_free()
		await get_tree().process_frame
	var result := { "shots": _shots, "records": _records, "fps": FPS, "resolution": [SIZE.x, SIZE.y],
			"errors_logged": GameLog.error_count - errors_before, "problems": _problems }
	var message := JsonIO.write(_dir + "summary.json", result, false)
	if message != "":
		GameLog.error("Verify", message)
	GameLog.info("Verify", "관문 촬영 %d장 %s" % [_shots.size(), str(_problems)])
	get_tree().quit(0 if _problems.is_empty() and message == "" and result["errors_logged"] == 0 else 1)


func _on_spawn(gate: String) -> void:
	_spawn_gate = gate


func _capture(battle: Battle, gate: String, monster: String) -> void:
	var prefix := battle.stage_id + "_" + gate
	var layout := battle._layout
	if not layout.gates.has(gate) or not battle._monster_pools.has(monster):
		_problems.append(prefix + ": 관문 또는 몬스터 없음")
		return
	var focus := layout.gate_position(gate).clamp(layout.camera_range.position, layout.camera_range.end)
	battle._cam.position = Vector3(focus.x, 0, focus.y) + battle._cam_offset
	var spawner := battle._spawner
	spawner._rng.seed = 1729
	var record := { "stage": battle.stage_id, "gate": gate, "monster": monster, "focus": [focus.x, focus.y], "frames": [] }
	_records.append(record)
	for i: int in 3:
		await RenderingServer.frame_post_draw
	_shot(record, prefix + "_idle", -LEAD_FRAMES - 1)
	await get_tree().process_frame
	spawner._warn({ "gate": gate, "start": float(LEAD_FRAMES) / FPS }, 0.0)
	for i: int in LEAD_FRAMES:
		await RenderingServer.frame_post_draw
		if i == LEAD_FRAMES - 9:
			_shot(record, prefix + "_warning", -9)
	await get_tree().process_frame
	var alive := spawner.alive_count()
	_spawn_gate = ""
	spawner.call_one({ "monster": monster }, 0.0, gate)
	if _spawn_gate != gate or spawner.alive_count() != alive + 1:
		_problems.append(prefix + ": 소환 실패")
		return
	var unit := get_tree().get_nodes_in_group("monsters").back() as Monster
	var initial := unit.global_position
	var facing := unit._sprite.flip_h if unit._sprite != null else false
	var flipped := false
	var full := gate in ["north", "south"]
	for frame: int in FPS + 1:
		await RenderingServer.frame_post_draw
		if unit._sprite != null and unit._arrival > 0.0 and unit._sprite.flip_h != facing:
			flipped = true
		if frame == 12 or (full and frame in [0, 33, FPS]):
			_shot(record, prefix + "_%04dms" % roundi(1000.0 * frame / FPS), frame, unit)
	if flipped:
		_problems.append(prefix + ": 관문 안에서 좌우 방향이 뒤집힘")
	if unit.global_position.is_equal_approx(initial):
		_problems.append(prefix + ": 소환 후 정지")
	if unit._sprite == null or not unit._sprite.scale.is_equal_approx(Vector3.ONE) or not is_equal_approx(unit._sprite.offset.y, unit._rest_offset) or not is_equal_approx(unit._sprite.modulate.a, 1.0):
		_problems.append(prefix + ": 등장 종료 후 크기·발 위치·투명도 복원 실패")


func _shot(record: Dictionary, label: String, frame: int, unit: Monster = null) -> void:
	var image := get_viewport().get_texture().get_image()
	var file := label + ".png"
	if image == null or image.get_size() != SIZE or image.save_png(_dir + file) != OK:
		_problems.append(file + ": 화면 크기 또는 저장 오류")
		return
	var sample := { "file": file, "frame": frame, "seconds": float(frame) / FPS }
	if unit != null:
		var pixel := get_viewport().get_camera_3d().unproject_position(unit.global_position)
		sample["feet_px"] = [pixel.x, pixel.y]
		if unit._sprite != null:
			sample["facing_left"] = unit._sprite.flip_h
			sample["waypoint"] = unit._path_i
			sample["scale"] = unit._sprite.scale.x
	record["frames"].append(sample)
	_shots.append(file)
