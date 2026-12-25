## 타워가 어디서 봐도 제자리에 그려지는지: 타워를 여러 개 지어 놓고 용사(와 따라오는 카메라)를 한 칸씩 옮기며,
## 타워를 그린 장면과 숨긴 장면의 차이로 타워마다 "그림이 몇 점이나 보이나" 를 센다. 자기 그림 크기의 KEEP 보다 적게 보이면 어긋난 것.
## 2026-12-23 제보: 보스 모드에서 용사가 멀어지면 용 앞의 타워가 통째로 사라졌다 (용 투시 창이 본 그림만 비우고, 채우는 두 그리기는
## 용사가 가까울 때만 켜졌다 — tower_body.gdshaderinc).
##   godot --path . res://tools/verify/tower_sweep.tscn [-- [--stage=forest_6] [--wide] [--craft]]   (--craft = 특별 타워만 수호 나무 뒤쪽에. --stage 가 없으면 보스 모드)
## --props = 특별 타워와 화살 타워를 가까운 숲 소품(나무 · 덤불 · 바위) 바로 앞 · 바로 뒤에 세우고 용사를 옆 · 뒤에 두어,
##   소품 앞에 선 타워가 소품에 덮이지 않는지 · 타워 뒤에 선 용사가 비쳐 보이되 앞에 나오지 않는지 본다
## --peek = 훑지 않고 용사 자리 몇 곳만 원래 크기로 찍는다 (눈으로 볼 때). --at=8,5 를 여러 번 주면 그 자리들만
## 용사를 타워마다 바로 앞에도 세워, 타워가 앞에 선 용사를 덮지 않는지도 본다 (front).
## 결과: evidence/tower_sweep/<이름>/ (어긋난 자리 그림 · 띠 그림 · summary.json). 종료 코드 = 어긋난 횟수 (100 까지)
extends Node

const STEP := 1.0
const MIN_POINTS := 60
## 용사가 타워 앞에 섰을 때 몸 상자가 이만큼은 보여야 한다 (덮개가 앞에 선 용사를 덮으면 거의 0)
const FRONT_KEEP := 0.4
## 타워를 숨겼을 때 이만큼(0~255) 넘게 달라지는 점 = 타워가 그려진 점
const DIFF := 10
const KEEP := 0.5
const SHRINK := 2
const TOWERS := 12
const GAP := 2.1
## 소품 밑동에서 타워까지 (앞 · 뒤)
const FRONT := 0.9

var _battle: Battle
var _view := SubViewport.new()
var _dir := ""
var _bad := 0
var _rows: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var stage := ""
	var wide := false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			stage = arg.trim_prefix("--stage=")
		wide = wide or arg == "--wide"
	_dir = "res://evidence/tower_sweep/%s%s/" % [stage if stage != "" else "raid", "_wide" if wide else ""]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.unlock_all = true
	Profile.open("user://verify_towers.json")
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.data.story = { "stars": { str(GameDB.bal("boss.unlock_stage", "")): 1 }, "stage": "forest_1" }
	Profile.data.hero_deck = GameDB.hero_towers.keys()
	_view.size = Vector2i(1600, 900) if wide else Vector2i(720, 1280)
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter({ "stage_id": stage, "class_id": "mage" } if stage != "" else { "mode": "boss", "class_id": "mage" })
	_battle.process_mode = Node.PROCESS_MODE_PAUSABLE
	_view.add_child(_battle)
	for i: int in 20:
		await get_tree().process_frame
	if _battle.raid != null:
		_battle.raid.cut_entrance()
	for i: int in 30:
		await get_tree().process_frame
	if "--props" not in OS.get_cmdline_user_args():
		_build()
	for i: int in 90:
		await get_tree().process_frame
	get_tree().paused = true
	_battle._hud.visible = false
	if "--props" in OS.get_cmdline_user_args():
		await _props()
	elif "--peek" in OS.get_cmdline_user_args():
		await _peek()
	else:
		await _fronts()
		await _sweep()
	_save()


## 용(또는 수호 나무) 둘레부터 빈자리에 종류를 돌려 가며 짓는다
func _build() -> void:
	_battle._wallet.add(90000)
	var hero: Player = _battle._players[0]
	var home := hero.global_position
	var center := _center()
	var spots: Array[Vector2] = []
	for z: int in range(-24, 25):
		for x: int in range(-24, 25):
			spots.append(center + Vector2(x, z) * 0.4 + Vector2(0.01, 0.01))
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(center) < b.distance_squared_to(center))
	if "--craft" in OS.get_cmdline_user_args():
		spots.assign(spots.filter(func(p: Vector2) -> bool: return p.y < -2.0 and absf(p.x) < 5.0))
	var kinds := GameDB.basic_deck().map(func(d: Dictionary) -> String: return d.id)
	if "--craft" in OS.get_cmdline_user_args():
		kinds.clear()
	kinds.append_array(_battle._hero_defs.keys())
	var taken: Array[Vector2] = []
	for at: Vector2 in spots:
		if taken.size() == TOWERS:
			break
		if taken.any(func(p: Vector2) -> bool: return p.distance_to(at) < GAP) or _battle._builder.can_place(at) != 0:
			continue
		hero.global_position = _on_ground(at)
		if _battle.request_build(kinds[taken.size() % kinds.size()]):
			taken.append(at)
	hero.global_position = home
	print("BUILT ", taken.size(), " ", kinds)


func _center() -> Vector2:
	if _battle.raid == null:
		return Vector2.ZERO
	var at := _battle.raid.keeper.dragon.global_position
	return Vector2(at.x, at.z)


func _on_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _battle._layout.height_at(at), at.y)


func _shot() -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := _view.get_texture().get_image()
	img.resize(img.get_width() / SHRINK, img.get_height() / SHRINK, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_RGB8)
	return img


func _sweep() -> void:
	var bounds := _battle._layout.move_bounds()
	var center := _center()
	var reach := Rect2(center - Vector2(8, 5), Vector2(16, 17)).intersection(bounds)
	var y := reach.position.y
	while y <= reach.end.y:
		var x := reach.position.x
		while x <= reach.end.x:
			var at := Vector2(x, y)
			_stand(at)
			await _look(at)
			x += STEP
		y += STEP


func _stand(at: Vector2) -> void:
	_battle._players[0].global_position = _on_ground(at)
	_battle._cam.position = _battle._camera_goal(at) if _battle.raid == null else _battle.raid.camera_goal(at)
	_battle._update_hero_reveal()


func _fronts() -> void:
	var hero: Player = _battle._players[0]
	for tower: Tower in _battle._towers:
		if _behind_dragon(tower):
			continue
		var foot := tower.global_position
		var at := Vector2(foot.x, foot.z + 0.7)
		_stand(at)
		var drawn := await _shot()
		hero.visible = false
		var empty := await _shot()
		hero.visible = true
		var share := _changed(drawn, empty, _box_at(hero.global_position, tower._pull, 2.2))
		_rows.append({ "front": tower.tower_id, "seen": {}, "share": snappedf(share, 0.001) })
		if share >= 0.0 and share < FRONT_KEEP:
			_bad += 1
			_rows[-1]["hero"] = [at.x, at.y]
			_rows[-1]["lost"] = ["hero in front of %s %.2f" % [tower.tower_id, share]]
			drawn.save_png(_dir + "front_%s.png" % tower.tower_id)


## 소품 번호(props_forest 프레임, terrain_set.gd)마다 수호 나무에서 가까운 것 셋. 바로 앞에 타워를 지을 수 있고, 그 타워를 가릴 다른 소품이 더 앞에 없는 것만
func _near_props() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all: Array[Vector3] = []
	var kinds := {}
	for node: Node in _battle.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (node as MultiMeshInstance3D).multimesh
		var mat := (mm.mesh as QuadMesh).material as ShaderMaterial if mm != null and mm.mesh is QuadMesh else null
		if mat == null or mat.next_pass == null or not bool(mat.get_shader_parameter("can_reveal")):
			continue
		var spots: Array[Vector3] = []
		for i: int in mm.instance_count:
			spots.append(mm.get_instance_transform(i).origin)
		all.append_array(spots)
		kinds[(mat.get_shader_parameter("albedo_tex") as Texture2D).resource_path.get_file().get_basename()] = spots
	for kind: String in kinds:
		var open: Array = (kinds[kind] as Array).filter(func(p: Vector3) -> bool:
			var foot := Vector2(p.x + 0.3, p.z + FRONT)
			return _battle._layout.placement_block(foot) == MapLayout.Block.OK and not all.any(func(q: Vector3) -> bool:
				return q.z > foot.y - 0.2 and q.z < foot.y + 4.5 and absf(q.x - foot.x) < 2.6))
		open.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.length_squared() < b.length_squared())
		for at: Vector3 in open.slice(0, 3):
			out.append({ "name": kind, "at": at })
	return out


func _props() -> void:
	var defs := { "arrow": GameDB.towers["arrow"], "guardian": _battle._hero_defs["guardian"] }
	var n := 0
	for prop: Dictionary in _near_props():
		var base: Vector3 = prop.at
		for id: String in defs:
			for side: float in [FRONT, -FRONT]:
				var foot := Vector2(base.x + 0.3, base.z + side)
				_stand(foot + Vector2(1.6, 0.0))
				var tower := Tower.new()
				_battle._world.add_child(tower)
				tower.position = _on_ground(foot)
				tower.setup(defs[id], _battle._tower_stats(id), _battle._layout, _battle._circle.canopy_in_front(tower.global_position, _battle._cam))
				tower.process_mode = Node.PROCESS_MODE_ALWAYS
				_battle._towers.assign([tower])
				for wait: int in 45:
					await get_tree().process_frame
				tower.process_mode = Node.PROCESS_MODE_DISABLED
				for spot: Vector2 in [Vector2(1.6, 0.0), Vector2(0.1, -0.8)]:
					_stand(foot + spot)
					_battle._cam.position = _battle._camera_goal(foot)
					_battle._update_hero_reveal()
					var label := "%02d_%s_%s_%s_%s" % [n, prop.name, id, "front" if side > 0.0 else "back", "beside" if spot.y == 0.0 else "behind"]
					var whole := await _shot()
					whole.save_png(_dir + "prop_" + label + ".png")
					_battle._players[0].visible = false
					var drawn := await _shot()
					tower.visible = false
					var empty := await _shot()
					tower.visible = true
					_battle._players[0].visible = true
					var share := _changed(drawn, empty, _box_at(tower.global_position, tower._pull, tower._top))
					var seen := _changed(whole, drawn, _box_at(_battle._players[0].global_position, tower._pull, 2.2))
					_rows.append({ "prop": label, "seen": {}, "share": snappedf(share, 0.001), "hero_seen": snappedf(seen, 0.001), "rear": _battle._circle.canopy_in_front(tower.global_position, _battle._cam) != Vector4.ZERO })
					if side > 0.0 and share >= 0.0 and share < KEEP:
						_bad += 1
						_rows[-1]["hero"] = [foot.x, foot.y]
						_rows[-1]["lost"] = ["%s %.2f" % [label, share]]
				tower.free()
		n += 1
	_battle._towers.clear()


## 상자 안에서 두 장이 달라진 점의 몫 (화면 밖이면 -1)
func _changed(one: Image, two: Image, box: Rect2) -> float:
	if not Rect2(Vector2.ZERO, one.get_size()).encloses(box) or box.get_area() < MIN_POINTS:
		return -1.0
	var a := one.get_data()
	var b := two.get_data()
	var w := one.get_width()
	var points := 0
	for py: int in range(int(box.position.y), int(box.end.y)):
		for px: int in range(int(box.position.x), int(box.end.x)):
			var k := (py * w + px) * 3
			if absi(a[k] - b[k]) + absi(a[k + 1] - b[k + 1]) + absi(a[k + 2] - b[k + 2]) > DIFF * 3:
				points += 1
	return points / box.get_area()


## 첫 타워 몇 개의 앞 · 뒤 · 멀리
func _peek() -> void:
	var spots: Array[Vector2] = [Vector2(0, 5)]
	for i: int in mini(5, _battle._towers.size()):
		var foot := _battle._towers[i].global_position
		spots.append(Vector2(foot.x, foot.z + 0.7))
		spots.append(Vector2(foot.x, foot.z - 0.7))
	var asked: Array[Vector2] = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--at="):
			var at := arg.trim_prefix("--at=").split_floats(",")
			asked.append(Vector2(at[0], at[1]))
	if not asked.is_empty():
		spots = asked
	for i: int in spots.size():
		_stand(spots[i])
		for wait: int in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_view.get_texture().get_image().save_png(_dir + "peek_%02d.png" % i)


## 용 뒤에 지은 타워는 용에 가리는 것이 맞으므로 재지 않는다
func _behind_dragon(tower: Tower) -> bool:
	return _battle.raid != null and tower.global_position.z < _center().y + 0.5


## 용사 몸이 타워를 가린 몫이 섞이지 않게 용사 그림만 숨기고 잰다 (투시 창은 용사 자리에 열린 채)
func _look(at: Vector2) -> void:
	_battle._players[0].visible = false
	var drawn := await _shot()
	for tower: Tower in _battle._towers:
		tower.visible = false
	var empty := await _shot()
	for tower: Tower in _battle._towers:
		tower.visible = true
	_battle._players[0].visible = true
	var row := { "hero": [at.x, at.y], "seen": {} }
	var lost := []
	for i: int in _battle._towers.size():
		var tower: Tower = _battle._towers[i]
		if _behind_dragon(tower):
			continue
		var share := _changed(drawn, empty, _box_at(tower.global_position, tower._pull, tower._top))
		if share < 0.0:
			continue
		row.seen["%d %s" % [i, tower.tower_id]] = snappedf(share, 0.001)
		if share < KEEP:
			lost.append("%d %s %.2f" % [i, tower.tower_id, share])
	_rows.append(row)
	if not lost.is_empty():
		_bad += lost.size()
		row["lost"] = lost
	if not lost.is_empty() or _rows.size() % 40 == 1:
		drawn.save_png(_dir + "%s_%+03d_%+03d.png" % ["lost" if not lost.is_empty() else "ok", roundi(at.x), roundi(at.y)])


## 몸통 가운데 기둥이 놓이는 화면 상자 (줄인 그림의 점)
func _box_at(feet: Vector3, pull: float, height: float) -> Rect2:
	var cam := _battle._cam
	var foot := feet + (cam.global_position - feet).normalized() * pull
	var up := cam.global_basis.y
	var side := cam.global_basis.x
	var low := cam.unproject_position(foot + up * height * 0.12 - side * height * 0.16) / SHRINK
	var high := cam.unproject_position(foot + up * height * 0.66 + side * height * 0.16) / SHRINK
	return Rect2(low, Vector2.ZERO).expand(high)


func _save() -> void:
	var file := FileAccess.open(_dir + "summary.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({ "bad": _bad, "rows": _rows }, "\t"))
	file.close()
	for row: Dictionary in _rows:
		if row.has("lost"):
			print("LOST hero ", row.hero, " → ", row.lost)
	print("END spots=", _rows.size(), " lost=", _bad)
	get_tree().paused = false
	get_tree().quit(mini(_bad, 100))
