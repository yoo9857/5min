## 실제 타워로 단일·밀집 표적, 배속, 빈 사거리에서의 첫 반응, 전장별 회복 도달을 비교한다.
## godot --headless --path . res://tools/verify/tower_balance.tscn
## 치명타는 표본 오차를 없애기 위해 기대 피해로 환산한다. 표적은 죽지 않으며 유효 딜·클리어율은 별도 전투에서 확인한다.
extends Node

const SECONDS := 12
const HZ := 60


func _ready() -> void:
	var hero: Dictionary = GameDB.hero_towers.guardian
	var defs := GameDB.towers.duplicate(true)
	for recipe: Dictionary in GameDB.part_sets:
		var parts := { "base": hero.base, "body": recipe.body, "weapon": recipe.weapon, "rune": hero.rune }
		defs[recipe.id] = TowerCraft.tower_def("guardian", hero, parts, GameDB.tower_parts, GameDB.part_sets)
	for id: String in defs:
		var def: Dictionary = defs[id]
		if def.damage <= 0.0:
			continue
		var one := _fire(def, 1, 1)
		var fast := _fire(def, 1, 2)
		var pack := _fire(def, 5, 1)
		print("DPS ", JSON.stringify({ "id": id, "cost": def.cost, "single": one.dps, "double_speed": fast.dps,
				"pack": pack.dps, "first_ms": one.delay, "per_gold": snappedf(one.dps / float(def.cost), 0.01) }))
	for stage: String in GameDB.stage_ids():
		_reach(stage)
	get_tree().quit()


func _fire(def: Dictionary, count: int, speed: int) -> Dictionary:
	var stats := UpgradeSystem.compute(def, [], GameDB.bal("towers", {}))
	stats.damage *= 1.0 + float(stats.crit_chance) * (float(stats.crit_mult) - 1.0)
	stats.crit_chance = 0.0
	var tower := Tower.new()
	add_child(tower)
	tower.setup(def, stats)
	var step := float(speed) / HZ
	tower._physics_process(step)
	var targets: Array[Monster] = []
	for i: int in count:
		var m := Monster.new()
		add_child(m)
		var at := Vector3(2, 0, 0)
		if i > 0:
			at = Vector3(2.65, 0, (float(i) - 2.5) * 0.8)
		m.spawn("slime", GameDB.get_monster("slime"), at, 1000.0)
		targets.append(m)
	var delay := 0
	while targets[0].hp == targets[0].max_hp and delay < HZ * 3:
		tower._physics_process(step)
		delay += 1
	for tick: int in range(1, roundi(SECONDS / step)):
		tower._physics_process(step)
	var damage := 0.0
	for m: Monster in targets:
		damage += m.max_hp - m.hp
		m.free()
	tower.free()
	return { "dps": snappedf(damage / SECONDS, 0.1), "delay": roundi(delay * step * 1000.0) }


func _reach(stage: String) -> void:
	var layout := GameDB.layout_for_stage(stage, true)
	var cfg: Dictionary = GameDB.bal("placement", {})
	layout.configure_placement(cfg)
	var spots := layout.build_spots(Vector2.ZERO, 16, float(cfg.min_gap), 3.6)
	var reach := float(GameDB.towers.heal.range)
	var valid := spots.filter(func(p: Vector2) -> bool: return p.length() <= reach)
	print("REACH ", JSON.stringify({ "stage": stage, "near": snappedf(spots[0].length(), 0.01) if not spots.is_empty() else -1.0,
			"heal_sites": valid.size() }))
