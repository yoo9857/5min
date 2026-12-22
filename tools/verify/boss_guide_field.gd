## 공략판 배경만 실제 전투 장면에서 굽는다. 발판과 용은 런타임에서 그린다.
extends Node


func _ready() -> void:
	var screen := SubViewport.new()
	screen.size = Vector2i(1216,896)
	screen.own_world_3d = true
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.unlock_all = true
	Profile.open("user://guide_field_preview.json")
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.data.story = {"stars":{str(GameDB.bal("boss.unlock_stage","")):1},"stage":"forest_1"}
	Profile.select_class("swordsman")
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({"class_id":"swordsman","mode":"boss"})
	battle.raid.intro = false
	screen.add_child(battle)
	await get_tree().process_frame
	battle.process_mode = Node.PROCESS_MODE_DISABLED
	battle._hud.hide()
	battle._players[0].hide()
	var raid := battle.raid
	raid.stage.hide()
	raid.keeper.hide()
	raid.keeper.dragon.hide()
	for item in battle._world.get_children():
		if item is MeshInstance3D and item.mesh != null and item.mesh.get_surface_count()>0 and item.mesh.surface_get_material(0) in raid.stage._mats:
			item.hide()
	battle._cam.position = Vector3(0,0,-4.8)+battle._cam_offset*1.29
	for j: int in 10:
		await RenderingServer.frame_post_draw
	var points := [raid.keeper.position,raid.stage._at[0],raid.stage._at[1],battle._players[0].position]
	var anchors := []
	for p: Vector3 in points:
		var uv := battle._cam.unproject_position(p)/Vector2(screen.size)
		anchors.append([uv.x,uv.y])
	var dir := "res://art/raid/"
	var result := screen.get_texture().get_image().save_png(dir+"guide_field.png")
	if result==OK:
		JsonIO.write(dir+"guide_field.json",{"anchors":anchors},false)
	screen.queue_free()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit(0 if result==OK else 1)
