## 전투 장면 실행 검증: 마법진 둘레에 타워를 짓고 몬스터 무리를 길 위에 풀어 실제로 싸우는 순간을 찍는다 (창이 안 떠 있는 화면).
## 피해 숫자 · 파편 · 그림자 · 카메라 거리 · 소리 재생 횟수를 사람이 사진과 summary.json 으로 확인한다. 화면이 필요하므로 --headless 없이:
##   godot --path . res://tools/verify/combat_shots.tscn
## 결과: evidence/combat_<날짜_시각>/ (fight_0 … fight_3 .png, summary.json)
extends Node

const TOWER_SPOTS := 5
const SPOT_GAP := 3.5
const ROAD_REACH := 3.5
const MONSTERS_PER_GATE := 7
const STEPS_FROM_CORE := 4
const SHOTS := 4
const SHOT_GAP_SEC := 1.2

var _dir := ""
var _errors_before := 0
var _shots: Array[String] = []


func _ready() -> void:
	Profile.unlock_all = true
	_dir = "res://evidence/combat_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_errors_before = GameLog.error_count
	Profile.open("user://verify_profile.json")
	var battle: Node = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await _wait(0.5)
	battle._wallet.add(2000)
	var hero: Player = battle._players[0]
	var spawn := hero.global_position
	var ids: Array = GameDB.towers.keys()
	var spots: Array[Vector2] = GameDB.map_layout.build_spots(Vector2.ZERO, TOWER_SPOTS, SPOT_GAP, ROAD_REACH)
	for i: int in spots.size():
		hero.global_position = Vector3(spots[i].x, GameDB.map_layout.height_at(spots[i]), spots[i].y)
		battle.request_build(ids[i % ids.size()])
	hero.global_position = spawn
	var kinds: Array = GameDB.monsters.keys().filter(func(id: String) -> bool: return not bool(GameDB.monsters[id].get("is_boss", false)))
	for gate: String in GameDB.map_layout.common_gate_ids():
		for n: int in MONSTERS_PER_GATE:
			battle._spawner._spawn_one(kinds[n % kinds.size()], 0.0, gate)
	var row := 0
	for node: Node in get_tree().get_nodes_in_group("monsters"):
		var m: Monster = node
		var at := maxi(1, m._path.size() - STEPS_FROM_CORE - (row % MONSTERS_PER_GATE))
		row += 1
		m._path_i = at
		m.global_position = Vector3(m._path[at - 1].x, 0.0, m._path[at - 1].y)
	for i: int in SHOTS:
		await _wait(SHOT_GAP_SEC)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_dir + "fight_%d.png" % i)
		_shots.append("fight_%d" % i)
	var result := { "shots": _shots, "errors_logged": GameLog.error_count - _errors_before, "kills": battle.kills, "towers": battle._towers.size(),
			"texts_shown": battle._fx.shown_texts(), "sounds_played": Sfx.played }
	JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "전투 장면 증거 저장: %s  %s" % [ProjectSettings.globalize_path(_dir), JSON.stringify(result)])
	## 마지막 프레임의 효과음까지 오디오 스레드에서 정리한 뒤 종료한다.
	battle.queue_free()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit(0 if result["errors_logged"] == 0 else 1)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
