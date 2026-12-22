## --fixed-fps 60 --script res://tools/verify/guardian_towers.gd -- <캡처 경로>
## 실제 설치 가능한 수호수 뒤·앞 자리에서 탑과 나무를 한쪽씩 감추고 같은 픽셀을 비교한다.
extends SceneTree

var dest: String
var battle: Variant
var failed := 0
var stage: String


func _initialize() -> void:
	dest = OS.get_cmdline_user_args()[0] + "/"
	DirAccess.make_dir_recursive_absolute(dest)
	call_deferred("_run")


func _run() -> void:
	var profile: Variant = root.get_node("Profile")
	profile.unlock_all = true
	profile.open("user://tower_tree_qa.json")
	for key: String in ["forest_1","pass_1","forest_4","forest_8"]:
		stage = key
		var scene: Variant = load("res://scenes/battle.tscn").instantiate()
		battle = scene
		scene.enter({"stage_id":key, "class_id":"mage"})
		root.add_child(scene)
		for i: int in 15:
			await process_frame
		var p: Variant = scene._players[0]
		scene._wallet.add(2000)
		var spot := _choose(-1.0)
		var front := _choose(1.0)
		var kind := "guardian" if key == "forest_4" else "laser" if key == "pass_1" else "arrow"
		if key == "forest_4" and not scene._hero_defs.has(kind):
			print("DECK ",scene._hero_defs.keys())
		print("BUILD ",key," ",spot," ",front," ",kind," center ",scene._builder.can_place(Vector2.ZERO))
		p.global_position = _pos(spot)
		if scene._builder.can_place(Vector2.ZERO) == 0 or not scene.request_build(kind):
			failed += 1
			scene.queue_free()
			await process_frame
			continue
		p.global_position = _pos(Vector2(4.0,1.0))
		for i: int in 60:
			await process_frame
		paused = true
		var cam: Camera3D = scene._cam
		cam.position = scene._cam_offset
		var tower: Variant = scene._towers[0]
		if tower._aura != null:
			tower._aura.hide()
		var stone := scene.find_child("GuardianStone", true, false) as Node3D
		for node: Node in scene.find_children("*","MultiMeshInstance3D",true,false):
			if node.get_script() == load("res://game/battle/field_air.gd"):
				(node as Node3D).hide()
		scene._ghost.hide()
		scene._update_hero_reveal()
		await _sample("back",tower,stone)
		p.global_position = _pos(spot + Vector2(0.0,-0.6))
		scene._update_hero_reveal()
		await _shot("hero")
		p.global_position = _pos(front)
		if not scene.request_build("cannon"):
			failed += 1
		else:
			p.global_position = _pos(Vector2(4.0,1.0))
			scene._update_hero_reveal()
			var near: Variant = scene._towers[1]
			if near._aura != null:
				near._aura.hide()
			if near._fire_fx._body_mat.render_priority != 0:
				failed += 1
			await _shot("front")
		paused = false
		scene.queue_free()
		await process_frame
		await process_frame
	print("END issues=",failed)
	quit(1 if failed else 0)


func _choose(side: float) -> Vector2:
	var best := Vector2(0,side*100)
	for y: int in range(35,85):
		for x: int in range(-33,34):
			var at := Vector2(float(x)*0.1+0.01,side*(float(y)*0.1+0.01))
			if battle._builder.can_place(at) != 0:
				continue
			if at.distance_squared_to(Vector2(0.7,side*3.3)) < best.distance_squared_to(Vector2(0.7,side*3.3)):
				best = at
	return best


func _pos(at: Vector2) -> Vector3:
	return Vector3(at.x,battle._layout.height_at(at),at.y)


func _shot(tag: String) -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.save_png(dest+stage+"_"+tag+".png") != OK:
		failed += 1
	return img


func _sample(label: String, tower: Node3D, tree: Node3D) -> void:
	var cam: Camera3D = battle._cam
	var base := Vector2i(cam.unproject_position(tower.global_position))
	print("FEET ",stage," ",base, " tree ",cam.unproject_position(tree.global_position))
	var both := await _shot(label)
	tower.hide()
	var canopy := await _shot(label+"_tree")
	tree.hide()
	var empty := await _shot(label+"_empty")
	tower.show()
	var only := await _shot(label+"_tower")
	tree.show()
	var covered := 0
	var blocked := 0
	var exposed := 0
	var seen := 0
	for y: int in range(base.y-135,base.y-3):
		for x: int in range(base.x-28,base.x+28):
			var bg := empty.get_pixel(x,y)
			var body := only.get_pixel(x,y)
			if _diff(bg,body) < 0.22:
				continue
			var leaf := canopy.get_pixel(x,y)
			var actual := both.get_pixel(x,y)
			if _diff(bg,leaf) > 0.23 and _diff(body,leaf) > 0.23:
				covered += 1
				if _diff(actual,leaf) < _diff(actual,body):
					blocked += 1
			elif _diff(bg,leaf) < 0.04:
				exposed += 1
				if _diff(actual,body) < _diff(actual,bg):
					seen += 1
	print("OVERLAP ",stage," occluded ",blocked,"/",covered," visible ",seen,"/",exposed)
	if covered < 80 or blocked < covered * 0.70 or exposed < 80 or seen < exposed * 0.85:
		failed += 1


func _diff(a: Color, b: Color) -> float:
	return maxf(absf(a.r-b.r),maxf(absf(a.b-b.b),absf(a.g-b.g)))
