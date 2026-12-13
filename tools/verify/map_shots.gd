## 전투 맵 실행 검증: HUD 를 끄고 맵의 주요 자리(마법진 · 갈림목 · 다리 · 관문 · 강 · 연못 · 언덕 · 숲)를 카메라로 돌며 한 장씩 찍는다. 화면이 필요하므로 --headless 없이:
##   godot --path . res://tools/verify/map_shots.tscn
## 결과: evidence/map_<날짜_시각>/ (<자리>.png, summary.json). 자리는 맵 json 의 노드 · 다리 · 지형에서 고른다.
extends Node

const SPOT_LIMIT := 4

var _dir := ""
var _errors_before := 0
var _shots: Array[String] = []


func _ready() -> void:
	Profile.unlock_all = true
	_dir = "res://evidence/map_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_errors_before = GameLog.error_count
	Profile.open("user://verify_profile.json")
	var battle: Node = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await _wait(0.5)
	battle.set_process(false)
	(battle._hud as CanvasLayer).visible = false
	var layout: MapLayout = battle._layout
	var spots: Dictionary = { "core": layout.nodes[layout.core_node] }
	var degree: Dictionary = {}
	for edge: Dictionary in layout.edges:
		for key: String in ["from", "to"]:
			degree[edge[key]] = int(degree.get(edge[key], 0)) + 1
	for id: String in layout.nodes:
		if int(degree.get(id, 0)) >= 3 and id != layout.core_node:
			spots["fork_" + id] = layout.nodes[id]
	for id: String in layout.gates:
		spots["gate_" + id] = layout.gate_position(id)
	var bridges: Array = layout.bridges()
	for i: int in mini(SPOT_LIMIT, bridges.size()):
		spots["bridge_%d" % i] = bridges[i]["center"]
	for kind: String in ["ponds", "hills", "forests", "fords"]:
		var circles: Array = layout.circles(kind)
		for i: int in mini(2, circles.size()):
			spots["%s_%d" % [kind, i]] = Vector2(circles[i].x, circles[i].y)
	var range_rect: Rect2 = layout.camera_range
	for label: String in spots:
		var at: Vector2 = spots[label]
		var focus := Vector2(clampf(at.x, range_rect.position.x, range_rect.end.x), clampf(at.y, range_rect.position.y, range_rect.end.y))
		(battle._cam as Camera3D).position = Vector3(focus.x, 0.0, focus.y) + battle._cam_offset
		await _shot(label)
	var result := { "shots": _shots, "errors_logged": GameLog.error_count - _errors_before }
	JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "맵 증거 저장: %s  %s" % [ProjectSettings.globalize_path(_dir), JSON.stringify(result)])
	get_tree().quit(0 if result["errors_logged"] == 0 else 1)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(label: String) -> void:
	await _wait(0.2)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		GameLog.error("Verify", "스크린샷 실패 (--headless 로 실행했나요?)")
		return
	img.save_png(_dir + "%s.png" % label)
	_shots.append(label)
