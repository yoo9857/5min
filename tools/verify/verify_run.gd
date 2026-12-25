## 실행 검증: 실제 게임을 자동 조종으로 끝까지 돌리고 증거(스크린샷 + summary.json)를 남긴다.
## 사람은 코드 대신 이 증거를 본다. 화면 렌더링이 필요하므로 --headless 없이 실행:
##   godot --path . res://tools/verify/verify_run.tscn -- --class=mage --speed=8 [--stage=forest_3] [--immortal=1] [--fresh=1]
## --stage 를 주면 그 이야기 스테이지의 난이도(체력 · 등장 빠르기 배수)로 돈다 → summary.json 의 stage · stars · circle_ratio.
## 스테이지 전부를 차례로: python tools/verify/stage_sweep.py (난이도 곡선 표)
## 결과: evidence/<날짜_시각>/  (shot_000s.png ... , summary.json)
extends Node

const SHOT_TIMES := [3.0, 60.0, 120.0, 180.0, 240.0, 295.0]
## 자동 조종이 돌며 지을 땅: 마법진에서 가까운 길가 빈 땅 몇 곳
const VERIFY_BUILD_SPOTS := 6
const VERIFY_SPOT_GAP := 4.0
const VERIFY_ROAD_REACH := 3.5

var _battle: Node
var _dir := ""
var _next_shot := 0
var _ended := false
var _result := {}
var _errors_before := 0
var _pilots: Array[Autopilot] = []
var _build_cd := 0.0
var _build_turn := 0
## --immortal: 용사가 맞지 않는다 → 서툰 자동 조종이 일찍 죽어 판이 끝나는 것을 막고, 타워 · 마법진만으로 난이도를 잰다
## --fresh: 막 시작한 사람 (첫 용사와 기본 타워뿐, 뽑은 것 · 강화 없음) — 개발 설정 gacha.own_everything 을 끈 출시판의 첫 판과 같다
var _immortal := false
var _speed := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := _args()
	Profile.unlock_all = not args.has("fresh")
	_immortal = args.has("immortal")
	_dir = "res://evidence/%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_errors_before = GameLog.error_count
	Profile.open("user://verify_profile.json")
	if args.has("fresh"):
		(GameDB.balance["gacha"] as Dictionary)["own_everything"] = false
		Profile.data = Profile.DEFAULTS.duplicate(true)
	Events.battle_ended.connect(_on_battle_ended)
	_battle = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	if args.has("stage"):
		_battle.enter({ "stage_id": str(args["stage"]) })
	add_child(_battle)
	await get_tree().process_frame
	_battle._start_battle(args.get("class", "mage"))
	# 전투가 시작하면서 속도를 스스로 정하므로 (Battle.apply_speed) 그 뒤에 건다
	_speed = float(args.get("speed", "8"))
	Engine.time_scale = _speed
	for p: Node in get_tree().get_nodes_in_group("players"):
		var stops: Array[Vector2] = _battle._layout.build_spots(Vector2.ZERO, VERIFY_BUILD_SPOTS, VERIFY_SPOT_GAP, VERIFY_ROAD_REACH)
		stops.assign(stops.filter(func(at: Vector2) -> bool: return _battle._builder.can_place(at) == TowerBuilder.Result.OK))
		var pilot := Autopilot.new(p as Node3D, stops)
		_pilots.append(pilot)
		(p as Player).set_move_driver(pilot.move)


func _process(delta: float) -> void:
	if _battle == null or _ended:
		return
	if _immortal:
		for p: Node in get_tree().get_nodes_in_group("players"):
			(p as Player)._invuln = 1.0
	_build_cd -= delta
	if _build_cd <= 0.0 and _battle.state == _battle.State.RUNNING:
		_build_cd = 1.0
		var ids: Array = GameDB.towers.keys()
		if not ids.is_empty() and _battle._ghost.valid and _battle.request_build(ids[_build_turn % ids.size()]):
			_build_turn += 1
	if _next_shot < SHOT_TIMES.size() and _battle.elapsed >= SHOT_TIMES[_next_shot]:
		_shot("%03ds" % int(SHOT_TIMES[_next_shot]))
		_next_shot += 1


func _on_battle_ended(victory: bool, reason: String, summary: Dictionary) -> void:
	_ended = true
	if not is_equal_approx(Engine.time_scale, _speed):
		GameLog.error("Verify", "빨리 감기 ×%s 가 풀려 ×%s 로 돌았다" % [_speed, Engine.time_scale])
	await RenderingServer.frame_post_draw
	_shot("end")
	_result = summary.duplicate()
	_result["circle_ratio"] = snappedf(_battle._circle.hp / maxf(1.0, _battle._circle.max_hp), 0.01)
	_result["victory"] = victory
	_result["reason"] = reason
	_result["errors_logged"] = GameLog.error_count - _errors_before
	_result["warnings_logged"] = GameLog.warn_count
	_result["time_scale"] = Engine.time_scale
	_result["shots"] = DirAccess.get_files_at(_dir)
	JsonIO.write(_dir + "summary.json", _result, false)
	GameLog.info("Verify", "증거 저장: %s  %s" % [ProjectSettings.globalize_path(_dir), str(_result)])
	Engine.time_scale = 1.0
	get_tree().quit(0 if _result["errors_logged"] == 0 else 1)


func _shot(label: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img == null:
		GameLog.error("Verify", "스크린샷 실패 (--headless 로 실행했나요?)")
		return
	img.save_png(_dir + "shot_%s.png" % label)


func _args() -> Dictionary:
	var out := {}
	for a: String in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			out[kv[0]] = kv[1]
	return out
