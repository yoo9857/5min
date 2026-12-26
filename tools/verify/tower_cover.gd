## 지을 수 있는 자리마다 타워가 숲에 얼마나 가리는지: 특별 타워를 한 채씩 세우고 화면의 점을 센다 (tower_sweep 은 보스 모드와 용사 투시, 이것은 숲 소품).
##   wrong  = 타워보다 뒤에 있는 소품(밑동이 화면에서 더 위)이 덮은 몫. 언제나 0 이어야 한다
##   behind house = 집 · 명소 뒤라 타워가 보통 자리의 HOUSE_KEEP 도 안 드러나는 자리 (TowerClearing.hides 가 막아야 한다)
##   seen   = 타워 그림 가운데 실제로 보이는 몫. 앞에 있는 소품이 가리는 것까지 합쳐 KEEP 보다 커야 알아볼 수 있다
##   godot --path . res://tools/verify/tower_cover.tscn -- [--stage=forest_6] [--wide] [--count=60] [--kind=guardian] [--parts=받침,몸체,무기,룬] [--bare]
##   --bare = 숲을 다듬지 않은 모습 (game/battle/tower_clearing.gd 가 없었다면)
## 결과: evidence/tower_cover/<스테이지>/ (어긋난 자리 그림 · summary.json). 종료 코드 = 어긋난 자리 수 (100 까지)
extends Node

const KEEP := 0.7
## 잎과 색이 비슷해 다르게 안 세어지는 점이 5% 안팎 섞인다
const WRONG := 0.08
## 줄일 수 없는 큰 그림(집 · 명소)은 끌 수 없어 늘 덮인 채로 세어진다: 드러난 점이 그 전장의 보통 자리보다 이만큼 적으면 그 뒤에 묻힌 것이다
const HOUSE_KEEP := 0.6
const DIFF := 12
const GRID := 0.7
const REACH := Vector2(13.0, 11.0)
const HERO_AT := Vector2(1.7, 0.6)

var _battle: Battle
var _view := SubViewport.new()
var _dir := ""
var _rows: Array[Dictionary] = []
var _woods: Array[MultiMeshInstance3D] = []
var _kept := {}
var _shades: Array[Transform3D] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


func _run() -> void:
	var stage := _arg("stage", "forest_6")
	var wide := "--wide" in OS.get_cmdline_user_args()
	_dir = "res://evidence/tower_cover/%s%s/" % [stage, "_wide" if wide else ""]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	for old: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir + old)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.unlock_all = true
	Profile.open("user://verify_cover.json")
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.data.hero_deck = GameDB.hero_towers.keys()
	_view.size = Vector2i(1280, 720) if wide else Vector2i(540, 960)
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter({ "stage_id": stage, "class_id": "berserker" })
	_battle.process_mode = Node.PROCESS_MODE_PAUSABLE
	_view.add_child(_battle)
	for i: int in 60:
		await get_tree().process_frame
	get_tree().paused = true
	_battle._hud.visible = false
	Engine.time_scale = 0.0
	_find_woods()
	_battle._clearing._gather()
	_shades = _battle._clearing._shade_spots.duplicate()
	var sites := _sites()
	for at: Vector2 in sites:
		await _measure(at)
	Engine.time_scale = 1.0
	_save()


func _arg(key: String, usual: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % key):
			return arg.trim_prefix("--%s=" % key)
	return usual


## 숲 소품(나무 · 덤불 · 바위) 묶음과 원래 자리
func _find_woods() -> void:
	for node: Node in _battle.find_children("*", "MultiMeshInstance3D", true, false):
		var wood := node as MultiMeshInstance3D
		var mat := (wood.multimesh.mesh as QuadMesh).material as ShaderMaterial if wood.multimesh != null and wood.multimesh.mesh is QuadMesh else null
		if mat == null or mat.get_shader_parameter("can_reveal") != true:
			continue
		_woods.append(wood)
	_kept = _standing()


## 다음 자리를 재기 전에 숲과 그림자를 처음 심은 모습으로 되돌린다
func _replant(planted: Dictionary) -> void:
	var clearing := _battle._clearing
	for wood: MultiMeshInstance3D in planted:
		wood.multimesh.set_meta(TowerClearing.WOODS, (planted[wood] as Array).duplicate())
	if clearing._shades != null:
		clearing._shades.set_meta(TowerClearing.SHADES, _shades.duplicate())
		for i: int in _shades.size():
			clearing._shades.set_instance_transform(i, _shades[i])
	clearing._woods.clear()
	clearing._shade_at.clear()


## 지금 심겨 있는 모습 { 묶음: [Transform3D] }
func _standing() -> Dictionary:
	var out := {}
	for wood: MultiMeshInstance3D in _woods:
		var at: Array[Transform3D] = []
		for i: int in wood.multimesh.instance_count:
			at.append(wood.multimesh.get_instance_transform(i))
		out[wood] = at
	return out


## 지을 수 있는 자리 가운데 소품에 가까운 것부터, 고르게 count 곳
func _sites() -> Array[Vector2]:
	var trunks := PackedVector2Array()
	for at: Array in _kept.values():
		for t: Transform3D in at:
			trunks.append(Vector2(t.origin.x, t.origin.z))
	var near := {}
	var y := -REACH.y
	while y <= REACH.y:
		var x := -REACH.x
		while x <= REACH.x:
			var p := Vector2(x, y)
			if _battle._builder.can_place(p) == TowerBuilder.Result.OK:
				var close := INF
				for t: Vector2 in trunks:
					close = minf(close, t.distance_squared_to(p))
				near[p] = close
			x += GRID
		y += GRID
	var order := near.keys()
	order.sort_custom(func(a: Vector2, b: Vector2) -> bool: return near[a] < near[b])
	var want := int(_arg("count", "60"))
	order = order.slice(0, want * 2)
	var out: Array[Vector2] = []
	for i: int in mini(want, order.size()):
		out.append(order[i * order.size() / mini(want, order.size())])
	return out


func _shot() -> PackedByteArray:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := _view.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img.get_data()


## 두 장이 다른 점의 자리들 (box 안)
func _differ(a: PackedByteArray, b: PackedByteArray, box: Rect2i) -> Dictionary:
	var out := {}
	for py: int in range(box.position.y, box.end.y):
		for px: int in range(box.position.x, box.end.x):
			var k := (py * _view.size.x + px) * 3
			if absi(a[k] - b[k]) + absi(a[k + 1] - b[k + 1]) + absi(a[k + 2] - b[k + 2]) > DIFF * 3:
				out[py * _view.size.x + px] = true
	return out


## 어느 소품을 남기나: 0 = 전부, 1 = 하나도, 2 = 타워보다 앞(밑동이 화면에서 더 아래)인 것만
func _show_woods(mode: int, foot_y := 0.0) -> void:
	for wood: MultiMeshInstance3D in _woods:
		var at: Array[Transform3D] = _kept[wood]
		for i: int in at.size():
			var stay := mode == 0 or (mode == 2 and _battle._cam.unproject_position(at[i].origin).y > foot_y)
			wood.multimesh.set_instance_transform(i, at[i] if stay else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), at[i].origin - Vector3.UP * 50.0))


func _measure(at: Vector2) -> void:
	var foot := Vector3(at.x, _battle._layout.height_at(at), at.y)
	_battle._cam.position = _battle._camera_goal(at)
	var hero := at + HERO_AT
	_battle._players[0].global_position = Vector3(hero.x, _battle._layout.height_at(hero), hero.y)
	_battle._players[0].visible = false
	_battle._update_hero_reveal()
	var id := _arg("kind", "guardian")
	var def: Dictionary = (_battle._hero_defs[id] if _battle._hero_defs.has(id) else GameDB.towers[id]).duplicate(true)
	var parts := _arg("parts", "").split(",", false)
	if parts.size() == 4:
		def["parts"] = { "base": parts[0], "body": parts[1], "weapon": parts[2], "rune": parts[3] }
	var tower := Tower.new()
	_battle._world.add_child(tower)
	tower.position = foot
	tower.setup(def, _battle._tower_stats(id), _battle._layout, _battle._circle.canopy_in_front(foot, _battle._cam))
	if "--bare" not in OS.get_cmdline_user_args():
		_battle._clearing.open(tower)
	await _settle(tower)
	var planted := _kept
	_kept = _standing()
	var ground := _battle._cam.unproject_position(foot)
	var up := _battle._cam.global_basis.y * tower._top * 1.1
	var tall := absf(ground.y - _battle._cam.unproject_position(foot + up).y)
	var box := Rect2i(Rect2(ground.x - tall * 0.42, ground.y - tall * 1.12, tall * 0.84, tall * 1.2)).intersection(Rect2i(Vector2i.ZERO, _view.size))
	var shots := {}
	for mode: int in [1, 0, 2]:
		_show_woods(mode, ground.y)
		await get_tree().process_frame
		tower.visible = true
		var drawn := await _shot()
		if mode == 0:
			shots.picture = _view.get_texture().get_image()
		tower.visible = false
		shots[mode] = _differ(drawn, await _shot(), box)
	_kept = planted
	_show_woods(0)
	_replant(planted)
	var full: Dictionary = shots[1]
	var count := maxf(1.0, full.size())
	var seen := 0
	var wrong := 0
	for key: int in full:
		seen += int((shots[0] as Dictionary).has(key))
		wrong += int((shots[2] as Dictionary).has(key) and not (shots[0] as Dictionary).has(key))
	var row := { "at": [at.x, at.y], "seen": snappedf(seen / count, 0.001), "wrong": snappedf(wrong / count, 0.001), "points": full.size(), "cam_ok": box.size.x > 40 }
	_rows.append(row)
	if row.wrong > WRONG or row.seen < KEEP:
		(shots.picture as Image).get_region(box.grow(70).intersection(Rect2i(Vector2i.ZERO, _view.size))).save_png(
				_dir + "%s_%03d_%+.1f_%+.1f.png" % ["wrong" if row.wrong > WRONG else "buried", roundi((row.wrong if row.wrong > WRONG else row.seen) * 100.0), at.x, at.y])
	tower.free()


## 떨어지며 쌓이는 연출을 건너뛰고 다 지은 모습으로. 카메라 쪽으로 당기는 일은 타워가 매 프레임 스스로 하므로 몇 프레임 돌린 뒤 멈춘다
func _settle(tower: Tower) -> void:
	tower.process_mode = Node.PROCESS_MODE_ALWAYS
	for tw: Tween in get_tree().get_processed_tweens():
		tw.custom_step(5.0)
	for wait: int in 3:
		await get_tree().process_frame
	tower.process_mode = Node.PROCESS_MODE_DISABLED


func _save() -> void:
	JsonIO.write(_dir + "summary.json", { "rows": _rows }, false)
	var bad := _rows.filter(func(r: Dictionary) -> bool: return r.wrong > WRONG)
	var buried := _rows.filter(func(r: Dictionary) -> bool: return r.wrong <= WRONG and r.seen < KEEP)
	var points := _rows.filter(func(r: Dictionary) -> bool: return r.cam_ok).map(func(r: Dictionary) -> int: return r.points)
	points.sort()
	var usual: float = points[points.size() / 2.0] if not points.is_empty() else 1.0
	var housed := _rows.filter(func(r: Dictionary) -> bool: return r.cam_ok and r.points < usual * HOUSE_KEEP)
	var shares := _rows.map(func(r: Dictionary) -> float: return r.seen)
	shares.sort()
	print("COVER ", _dir.get_file(), _dir, " sites=", _rows.size(), " wrong=", bad.size(), " buried=", buried.size(), " behind house=", housed.map(func(r: Dictionary) -> Array: return r.at), " worst seen=", shares.slice(0, 5), " worst wrong=", _rows.map(func(r: Dictionary) -> float: return r.wrong).max())
	get_tree().paused = false
	get_tree().quit(mini(bad.size() + buried.size() + housed.size(), 100))
