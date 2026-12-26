## godot --headless --path . res://tools/verify/boss_march.tscn
## 이야기 보스가 5분이 끝나기 전에 수호석을 치는지 (stage_waves.csv 의 보스 줄). 감속과 타워가 없는 조건에서 각 행군 줄의 실제 첫 공격 시각을 확인한다.
extends Node


func _ready() -> void:
	var problems := []
	var reports := {}
	var duration := float(GameDB.bal("battle_duration_sec",300))
	var spread := float(GameDB.bal("march.lane_spread",0.9))
	var rng := RandomNumberGenerator.new()
	rng.seed = 70421
	var circle := MagicCircle.new()
	add_child(circle)
	circle.setup(2000.0,1.6,0.3)
	var boss := Monster.new()
	add_child(boss)
	var step := 1.0 / Engine.physics_ticks_per_second
	var ids := (GameDB.stage_ids("forest") + GameDB.stage_ids("pass") + GameDB.stage_ids("isle")).filter(func(id: String) -> bool:
		return GameDB.stage_waves(id).any(func(e: Dictionary) -> bool: return GameDB.monsters[e.monster].get("is_boss", false)))
	for id: String in ids:
		var layout := GameDB.layout_for_stage(id)
		var schedule := GameDB.stage_waves(id)
		var entries := schedule.filter(func(e: Dictionary) -> bool: return GameDB.monsters[e.monster].get("is_boss", false))
		if entries.size() != 1:
			problems.append(id)
			continue
		var row: Dictionary = entries.front()
		var earliest := INF
		var latest := 0.0
		for trial: int in 9:
			var path := layout.march(row.gate,rng,spread*((trial % 3)-1),bool(row.get("main_road",false)))
			var at := path[0]
			circle.hp = circle.max_hp
			boss.spawn(row.monster,GameDB.foe_def(id,row.monster),Vector3(at.x,layout.height_at(at),at.y),1.0,path,0.0,layout)
			var now := float(row.start)
			while now < duration and circle.hp == circle.max_hp:
				boss._physics_process(step)
				now += step
			earliest = minf(earliest,now)
			latest = maxf(latest,now)
			if circle.hp == circle.max_hp or now > duration-10.0:
				problems.append([id,trial,now])
		reports[id] = [row.start,snappedf(earliest,0.01),snappedf(latest,0.01)]
		print(id," ",reports[id])
	var folder := "res://evidence/boss_march/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	JsonIO.write(folder+"march.json",{"first_attacks":reports,"problems":problems},false)
	print("MARCH ",reports.size()," ",problems)
	boss.queue_free()
	circle.queue_free()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit(0 if reports.size() == ids.size() and problems.is_empty() and GameLog.error_count == 0 else 1)
