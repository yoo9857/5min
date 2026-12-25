## 가림(앞뒤 순서) 확인: 용사를 나무 바로 뒤 · 타워 바로 뒤에, 고블린을 다른 나무 바로 뒤에 세워 찍는다.
## 뒤에 선 쪽이 앞의 나무 · 타워에 가려져야 맞다 (용사는 가려진 자리가 비쳐 보이면 맞다). 화면이 필요하므로 --headless 없이:
##   godot --path . --resolution 792x1408 res://tools/verify/depth_shots.tscn -- --tag=before
## 결과: evidence/depth_<tag>_<날짜_시각>/ (tree.png · tower.png · tree_zoom.png · tower_zoom.png, summary.json)
extends Node

## 나무 · 타워 밑동에서 북쪽(카메라 반대쪽)으로 떨어진 거리 — 뒤에 서 있지만 그림은 겹친다
const BEHIND_TREE := 0.45
const BEHIND_TOWER := 0.7
## 시작 자리에서 이 안의 나무만 고른다 (화면 안)
const TREE_REACH := 9.0
const CAMERA_SETTLE_SEC := 1.6
const ZOOM_HALF := Vector2i(180, 240)

var _dir := ""
var _shots: Array[String] = []
var _notes: Dictionary = {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tag := "check"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			tag = arg.trim_prefix("--tag=")
	_dir = "res://evidence/depth_%s_%s/" % [tag, Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.unlock_all = true
	Profile.open("user://verify_depth.json")
	Profile.set_setting("language", "ko")
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await _wait(0.6)
	var hero: Player = battle._players[0]
	var trees := _trees(battle, Vector2(hero.global_position.x, hero.global_position.z))
	_notes["trees_found"] = trees.size()
	if trees.size() >= 2:
		var a: Vector3 = trees[0]
		var b: Vector3 = trees[1]
		_place(hero, battle._layout, Vector2(a.x, a.z - BEHIND_TREE))
		battle._spawner.call_one({ "monster": "goblin" }, 0.0, str(GameDB.map_layout.common_gate_ids()[0]))
		var goblin := get_tree().get_nodes_in_group("monsters").back() as Monster
		goblin.set_physics_process(false)
		goblin.global_position = Vector3(b.x, battle._layout.height_at(Vector2(b.x, b.z - BEHIND_TREE)), b.z - BEHIND_TREE)
		_notes["tree_hero"] = a
		_notes["tree_goblin"] = b
		await _wait(CAMERA_SETTLE_SEC)
		await _shot("tree", battle, hero.global_position)
		goblin.queue_free()
	battle._wallet.add(500)
	var spot: Vector2 = GameDB.map_layout.build_spots(Vector2.ZERO, 1, 3.5, 3.5)[0]
	_place(hero, battle._layout, spot)
	await _wait(0.2)
	battle.request_build("cannon")
	await _wait(0.4)
	_place(hero, battle._layout, Vector2(spot.x, spot.y - BEHIND_TOWER))
	_notes["tower"] = spot
	await _wait(CAMERA_SETTLE_SEC)
	_notes["depth"] = _depths(battle, hero)
	await _shot("tower", battle, hero.global_position)
	JsonIO.write(_dir + "summary.json", { "shots": _shots, "notes": _notes }, false)
	GameLog.info("Verify", "가림 확인 저장: %s  %s" % [ProjectSettings.globalize_path(_dir), JSON.stringify(_notes)])
	get_tree().quit(0)


## 시작 자리에서 가까운 나무(밑동 자리) 순서
func _trees(battle: Battle, near: Vector2) -> Array[Vector3]:
	var view: MapView = null
	for child: Node in battle._world.get_children():
		if child is MapView:
			view = child
	var out: Array[Vector3] = []
	if view == null:
		return out
	for key: Vector2i in view._instances:
		if key.x != MapView.FOREST_SET or not (key.y in MapView.TREES):
			continue
		for t: Transform3D in view._instances[key]:
			if Vector2(t.origin.x, t.origin.z).distance_to(near) <= TREE_REACH:
				out.append(t.origin)
	out.sort_custom(func(p: Vector3, q: Vector3) -> bool:
		return Vector2(p.x, p.z).distance_squared_to(near) < Vector2(q.x, q.z).distance_squared_to(near))
	return out


## 카메라 앞쪽 거리(뷰 공간 -z): 용사 그림 · 타워 그림 노드 (당긴 뒤). 작을수록 앞
func _depths(battle: Battle, hero: Player) -> Dictionary:
	var view := battle._cam.global_transform.affine_inverse()
	var out := { "hero_feet": -(view * hero.global_position).z }
	for node: Node in hero.find_children("*", "HeroRig", true, false):
		out["hero_rig"] = -(view * (node as Node3D).global_position).z
	for node: Node in get_tree().get_nodes_in_group("towers"):
		var tower := node as Tower
		out["tower_root"] = -(view * tower.global_position).z
		if tower._sprite != null:
			out["tower_sprite"] = -(view * tower._sprite.global_position).z
	return out


func _place(hero: Player, layout: MapLayout, p: Vector2) -> void:
	hero.global_position = Vector3(p.x, layout.height_at(p), p.y)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


## 전체 화면 + 용사 둘레를 잘라 크게 (가림이 잘 보이게)
func _shot(label: String, battle: Battle, at: Vector3) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		GameLog.error("Verify", "스크린샷 실패 (--headless 로 실행했나요?)")
		return
	img.save_png(_dir + "%s.png" % label)
	var screen := Vector2i(battle._cam.unproject_position(at))
	var rect := Rect2i(screen - ZOOM_HALF, ZOOM_HALF * 2).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rect.has_area():
		var zoom := img.get_region(rect)
		zoom.resize(rect.size.x * 2, rect.size.y * 2, Image.INTERPOLATE_LANCZOS)
		zoom.save_png(_dir + "%s_zoom.png" % label)
	_shots.append(label)
