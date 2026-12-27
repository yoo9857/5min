## 렌더링 대기 시간은 빼고 같은 부위에서 걸러 보기 · 정렬 · 부위를 바꿀 때 걸리는 동기 처리 시간을 잰다.
extends Node


func _ready() -> void:
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://tower_bench.json")
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = true
	await _bench()
	preload("res://tools/verify/tower_shots.gd").add_fakes(400)
	await _bench()
	get_tree().quit()


func _bench() -> void:
	var holder := Control.new()
	holder.size = Vector2(720, 1038)
	add_child(holder)
	var page := TowerPage.new()
	holder.add_child(page)
	for i: int in 5:
		await get_tree().process_frame
	var us: Array[int] = []
	var counts: Array[int] = []
	for i: int in 55:
		var start := Time.get_ticks_usec()
		match i % 5:
			0: page.show_owned(true)
			1: page.show_owned(false)
			2: page.select_slot("weapon" if page._slot == "body" else "body")
			3: page.set_sort("rarity")
			4: page.set_sort("recommend")
		var elapsed := Time.get_ticks_usec() - start
		if i >= 5:
			us.append(elapsed)
		else:
			counts.append(page._grid.item_count())
		await get_tree().process_frame
	us.sort()
	print("tower_bench ", JSON.stringify({"catalog":GameDB.tower_parts.size(), "counts":counts, "samples":us.size(), "median_us":(us[24]+us[25])*0.5, "p95_us":us[47], "live_cells":page._grid.live_cells()}))
	holder.queue_free()
	await get_tree().process_frame
