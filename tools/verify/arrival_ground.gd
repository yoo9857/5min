## 일반 초기화와 로딩 중 미리 계산한 높이, 교량과 최종 지형 메시를 같은 전장에서 대조한다.
extends Node

var failures := 0


func _ready() -> void:
	for id: String in ["forest_1","pass_3","pass_10"]:
		await _compare(id)
	get_tree().quit(0 if failures == 0 else 1)


func _compare(id: String) -> void:
	var normal := GameDB.layout_for_stage(id)
	var staged := GameDB.layout_for_stage(id,true)
	var ground := GroundMesh.new(staged)
	var job := WorkerThreadPool.add_task(ground.sample_field)
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	var a := _floor(normal)
	ground.deferred = true
	var b := _floor(staged,ground)
	var ok := normal.map_id == id and normal._height_grid == staged._height_grid
	ok = ok and normal._bed_grid == staged._bed_grid and normal._bridge_cache == staged._bridge_cache
	ok = ok and not a.is_empty() and a == b and ground._samples.is_empty()
	if not ok:
		failures += 1
	print("GROUND ",id," equal=",ok," surfaces=",a.size()," heights=",normal._height_grid.size())


func _floor(layout: MapLayout, ground: GroundMesh = null) -> Array:
	var view := MapView.new()
	view.build_floor(layout,ground)
	if ground!=null and ground.deferred:
		ground.finish(view)
	var arrays := []
	for node: Node in view.get_children():
		if node is MeshInstance3D:
			var mesh := (node as MeshInstance3D).mesh
			for i: int in mesh.get_surface_count():
				arrays.append(mesh.surface_get_arrays(i))
	view.free()
	return arrays
