## 그래픽 칩 시간 나눠 재기 (PC): 몬스터를 채운 전투에 PerfLab(game/battle/perf_lab.gd)을 붙여, 무리 · 바닥 셰이더 부분 ·
## 환경 효과 · 화면 겹 · 3D 해상도마다 켬 → 끔 → 켬 으로 줄어든 그래픽 칩 ms 를 잰다. 폰에서는 같은 PerfLab 을
## 디버그 빌드의 `--perf-lab` 인자로 켠다 (docs/PERFORMANCE.md).
##   godot --path . --resolution 720x1600 res://tools/verify/gpu_breakdown.tscn [-- --monsters=80 --class=mage --frames=90 --scale=2]
## --scale: 3D 를 이 배수 해상도로 그린다 (2 = 점 4배). PC 그래픽 카드는 너무 빨라 흔들림에 묻히므로 일부러 무겁게 한다.
## 결과: evidence/gpu_breakdown_<시각>/summary.json (+ scene.png). 창이 필요하다 (--headless 는 그리지 않는다).
extends Node

const IMMORTAL_HP := 1.0e6

var _battle: Battle
var _rng := RandomNumberGenerator.new()
var _dir := ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_dir = "res://evidence/gpu_breakdown_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_rng.seed = 7
	Profile.unlock_all = true
	Profile.open("user://verify_gpu.json")
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_viewport().scaling_3d_scale = float(_arg("scale", "2"))
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter({ "class_id": _arg("class", "mage") })
	add_child(_battle)
	await get_tree().process_frame
	_battle._spawner._entries.clear()
	_battle._supplies = SupplySchedule.new([], false)
	var ids: Array[String] = []
	for id: String in _battle._monster_pools:
		ids.append(id)
	var want := int(_arg("monsters", "80"))
	var tries := 0
	while _battle._spawner.alive_count() < want and tries < want * 2:
		_spawn(ids[tries % ids.size()])
		tries += 1
	for i: int in 60:
		await get_tree().process_frame
	var lab := PerfLab.new()
	lab.battle = _battle
	lab.frames = int(_arg("frames", "90"))
	lab.settle = 20
	lab.start_after_sec = 0.0
	lab.finished.connect(_done)
	_battle.add_child(lab)


func _done(report: Dictionary) -> void:
	get_viewport().get_texture().get_image().save_png(_dir + "scene.png")
	JsonIO.write(_dir + "summary.json", report, false)
	print("gpu_breakdown: ", ProjectSettings.globalize_path(_dir))
	for r: Dictionary in report["rows"]:
		print("%7.3f ms  %5.1f%%  x%-4d %s" % [float(r["saved_ms"]), float(r["share"]), int(r["count"]), str(r["key"])])
	get_tree().quit()


func _spawn(id: String) -> void:
	var m := (_battle._monster_pools[id] as ObjectPool).acquire() as Monster
	if m == null:
		return
	var c := _battle._circle.global_position
	var a := _rng.randf() * TAU
	var r := _rng.randf_range(3.0, 11.0)
	var at := Vector2(c.x + cos(a) * r, c.z + sin(a) * r)
	m.spawn(id, GameDB.get_monster(id), Vector3(at.x, _battle._layout.height_at(at), at.y), IMMORTAL_HP, PackedVector2Array(), 4.0, _battle._layout)


func _arg(key: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return fallback
