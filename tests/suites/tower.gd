## 타워: 규칙 · 룬 · 공격 · 조립 · 타워 탭
extends "res://tests/suite_monster.gd"

const TOWER_FX := preload("res://game/battle/tower_fx.gd")


func test_tower_rules() -> void:
	var m: MapLayout = GameDB.map_layout
	m.configure_placement(GameDB.bal("placement", {}))
	var b := TowerBuilder.new(m.placement_block, float(GameDB.bal("placement.min_gap", 2.2)))
	var arrow: Dictionary = GameDB.towers["arrow"]
	var cost := int(arrow["cost"])
	var road := Vector2.INF
	for path: PackedVector2Array in m.road_polylines():
		for q: Vector2 in path:
			if road == Vector2.INF and q.length() > 6.0 and q.length() < 12.0:
				road = q
	check(b.can_place(road) == TowerBuilder.Result.BLOCKED and b.message(TowerBuilder.Result.BLOCKED, road).contains("길"), "자유 배치: 길 위는 거부 + '길' 안내")
	var water := Vector2.INF
	for q: Vector2 in m.river_path():
		if water == Vector2.INF and absf(q.x) < m.half_size.x - 3.0 and absf(q.y) < m.half_size.y - 3.0:
			water = q
	check(b.can_place(water) == TowerBuilder.Result.BLOCKED and b.message(TowerBuilder.Result.BLOCKED, water).contains("물"), "자유 배치: 강 위는 거부 + '물가' 안내")
	check(b.can_place(Vector2.ZERO) == TowerBuilder.Result.BLOCKED, "자유 배치: 마법진 광장은 거부")
	check(b.can_place(Vector2(m.half_size.x - 0.2, 0)) == TowerBuilder.Result.BLOCKED, "자유 배치: 맵 가장자리는 거부")
	var spots := m.build_spots(Vector2.ZERO, 3, 3.0, 4.0)
	check(spots.size() == 3, "자유 배치: 마법진 근처 들판에서 지을 땅을 찾음 (%d)" % spots.size())
	var field: Vector2 = spots[0] if not spots.is_empty() else Vector2(8, 8)
	check(b.check({}, field, 999) == TowerBuilder.Result.UNKNOWN_TOWER, "타워: 모르는 타워 거부")
	check(b.check(arrow, field, cost - 1) == TowerBuilder.Result.NOT_ENOUGH_GOLD, "타워: 골드 부족 거부")
	check(b.check(arrow, field, cost) == TowerBuilder.Result.OK, "타워: 빈 들판 + 골드 충분 → 허용")
	b.occupy(field)
	check(b.can_place(field + Vector2(1.0, 0)) == TowerBuilder.Result.TOO_CLOSE, "타워: 지은 타워 바로 옆은 너무 가까움")
	for r: int in TowerBuilder.Result.values():
		if r != TowerBuilder.Result.OK:
			check(TowerBuilder.MESSAGES.has(r), "타워: 실패 사유 %d 에 안내 문구 있음" % r)


func test_tower_runes() -> void:
	var base: Dictionary = GameDB.towers["arrow"]
	var mods := [
		{ "target": "all", "stat": "extra_targets", "op": "add", "value": 1.0, "rune": true },
		{ "target": "all", "stat": "splash", "op": "add", "value": 1.0, "rune": true },
	]
	var st := UpgradeSystem.compute(base, mods, { "splash_ratio": 0.5, "crit_mult": 3.0 })
	st["crit_chance"] = 0.0
	var tower := Tower.new()
	add_child(tower)
	tower.setup(base, st)
	var spots := [Vector3(2, 0, 0), Vector3(2.8, 0, 0), Vector3(-2.2, 0, 0), Vector3(30, 0, 0)]
	var ms: Array[Monster] = []
	for at: Vector3 in spots:
		ms.append(_dummy_monster(at))
	tower._physics_process(10.0)
	var lost := ms.map(func(m: Monster) -> float: return m.max_hp - m.hp)
	var d := float(base["damage"])
	check(is_equal_approx(lost[0], d) and is_equal_approx(lost[1], d * 0.5), "룬: 폭발 — 맞은 적 주변(1칸 안)에 절반 피해")
	check(is_equal_approx(lost[2], d), "룬: 연쇄 — 다음 가까운 적도 맞음")
	check(is_equal_approx(lost[3], 0.0), "룬: 사거리 밖 적은 안 맞음")
	st["crit_chance"] = 1.0
	st["extra_targets"] = 0
	st["splash"] = 0.0
	tower.apply_stats(st)
	var before := ms[0].hp
	tower._cd = 0.0
	tower._physics_process(0.01)
	check(is_equal_approx(before - ms[0].hp, d * 3.0), "룬: 치명 — crit_mult 배 피해")
	var spike := UpgradeSystem.compute(GameDB.towers["ice"], [{ "target": "ice", "stat": "damage", "op": "add", "value": 6.0, "rune": true }], {})
	check(spike["damage"] == 6.0 and spike["slow_ratio"] > 0.0, "룬: 얼음 가시 — 얼음 타워가 둔화 + 피해")
	var wild := UpgradeSystem.compute(base, [{ "target": "all", "stat": "interval", "op": "mul", "value": 0.0, "rune": false },
		{ "target": "all", "stat": "crit_chance", "op": "add", "value": 9.0, "rune": true }], {})
	check(wild["interval"] >= UpgradeSystem.MIN_INTERVAL and wild["crit_chance"] <= 1.0, "보급 카드: 능력치는 안전 범위로 잘림")
	for m: Monster in ms:
		m.on_despawn()
		m.queue_free()
	tower.queue_free()
	await get_tree().process_frame


func test_tower_attacks() -> void:
	var deck := Battle.deck_basic()
	var ids := deck.map(func(d: Dictionary) -> String: return d["id"])
	check(ids == ["arrow", "cannon", "laser", "ice", "heal"], "덱: 기본 타워 5개를 순서대로 %s" % str(ids))
	var cannon := _tower("cannon")
	var a := _dummy_monster(Vector3(2, 0, 0))
	var b := _dummy_monster(Vector3(2.8, 0, 0))
	cannon._physics_process(10.0)
	var dmg := float(GameDB.towers["cannon"]["damage"])
	check(is_equal_approx(a.max_hp - a.hp, dmg) and is_equal_approx(b.max_hp - b.hp, dmg * 0.5), "캐논: 맞은 적 주변에 범위 피해")
	check(cannon._sprite != null and cannon._sprite.animation == &"attack" and not cannon._sprite.flip_h, "캐논: 오른쪽 적 발포 시 attack 재생")
	check(cannon._fire_fx != null and cannon._fire_fx.is_recoiling() and cannon._fire_fx.active_shots() == 1, "캐논: 발포 시 반동 및 포탄·폭발 연출 시작")
	var base := cannon._sprite.transform
	cannon._fire_fx._process(0.045)
	check(cannon._sprite.transform.is_equal_approx(base) and cannon._fire_fx._body_mat.get_shader_parameter("recoil") > 0.8, "캐논: 포신이 밀릴 때 기단과 건물 크기는 고정")
	cannon._sprite._process(cannon._sprite.anim_length(&"attack") + 0.05)
	for step_i: int in 10:
		cannon._fire_fx._process(0.1)
	check(cannon._sprite.animation == &"idle" and not cannon._fire_fx.is_recoiling() and cannon._fire_fx.active_shots() == 0, "캐논: 발포 동작과 폭발 연출 종료 후 원복")
	check(cannon._sprite.scale.is_equal_approx(Vector3.ONE), "캐논: 반동 종료 후 스프라이트 스케일 원복")
	var left_m := _dummy_monster(Vector3(-2, 0, 0))
	a.global_position = Vector3(20, 0, 0)
	b.global_position = Vector3(20, 0, 0)
	cannon._cd = 0.0
	cannon._physics_process(0.01)
	check(cannon._sprite.animation == &"attack" and cannon._sprite.flip_h, "캐논: 왼쪽 적 발포 시 좌우 반전 후 attack 재생")
	left_m.on_despawn()
	left_m.queue_free()
	a.global_position = Vector3(2, 0, 0)
	b.global_position = Vector3(2.8, 0, 0)
	cannon.queue_free()
	var laser := _tower("laser")
	var scenes := _scenes()
	var hp_before := a.hp
	laser._physics_process(10.0)
	var first := hp_before - a.hp
	a.global_position.x += 0.1
	laser._physics_process(0.01)
	scenes.tick(0.01, null, null)
	var ray: Dictionary = scenes._rays.values()[0]
	check(scenes._rays.size() == 1 and (ray["at"] as Vector3).is_equal_approx(a.global_position) and is_equal_approx(hp_before - a.hp, first), "레이저: 피해가 없는 틱에도 움직이는 표적 추적")
	for i: int in 4:
		laser._cd = 0.0
		laser._physics_process(0.01)
	var ramped := a.hp
	laser._cd = 0.0
	laser._physics_process(0.01)
	var fifth := ramped - a.hp
	check(laser.beam_hits() == 5 and fifth > first * 1.5, "레이저: 같은 적을 계속 쏘면 피해가 커짐 (%.1f → %.1f)" % [first, fifth])
	b.global_position = Vector3(2, 0, 0)
	laser._cd = 0.0
	laser._physics_process(0.01)
	check(laser.beam_hits() == 6 and laser._beam_target == a, "레이저: 근소한 거리 역전은 기존 광선 증폭 유지")
	b.raid_priority = true
	check(laser._monsters_in_range()[0] == b, "레이저: 고정 중에도 레이드 우선 표적을 먼저 선택")
	b.raid_priority = false
	b.global_position = Vector3(1, 0, 0)
	laser._cd = 0.0
	laser._physics_process(0.01)
	check(laser.beam_hits() == 0, "레이저: 대상이 바뀌면 처음부터")
	check(scenes._rays.size() == 1 and is_zero_approx(float(ray["warm"])), "레이저: 한 줄기를 이어 쓰고, 대상이 바뀌면 그림도 식음")
	for i: int in 8:
		scenes.tick(0.05, null, null)
	check(scenes._rays.is_empty() and scenes.active() == 0, "레이저: 더 때리지 않으면 광선이 저절로 꺼짐")
	_drop_scenes(scenes)
	laser.queue_free()
	for m: Monster in [a, b]:
		m.on_despawn()
		m.queue_free()
	var circle := MagicCircle.new()
	add_child(circle)
	circle.setup(100.0, 1.0, 0.3)
	circle.take_damage(50.0)
	var player := Player.new()
	add_child(player)
	player.setup("swordsman", GameDB.get_class_def("swordsman"), null, Rect2(-10, -10, 20, 20), 0.0)
	player.global_position = Vector3(1, 0, 0)
	player.take_damage(30.0)
	var hurt := player.hp
	var healer := _tower("heal")
	healer._physics_process(10.0)
	var amount := float(GameDB.towers["heal"]["heal"])
	check(is_equal_approx(circle.hp, 50.0 + amount) and is_equal_approx(player.hp, hurt + amount), "회복 타워: 범위 안 마법진·용사 회복")
	check(healer._fire_fx != null and healer._fire_fx._marked.has(player) and healer._fire_fx._marked.has(circle), "회복 타워: 물빛이 체력이 찬 용사와 마법진에게 흘러감")
	player.heal(9999.0)
	healer._physics_process(10.0)
	check(not healer._fire_fx._marked.has(player), "회복 타워: 체력이 가득 찬 용사에게는 물빛을 보내지 않음")
	var arrow := _tower("arrow")
	var target_a := _dummy_monster(Vector3(2.2, 0, 0))
	arrow._physics_process(10.0)
	check(arrow._fire_fx != null and arrow._fire_fx.is_recoiling() and arrow._fire_fx.active_shots() == 1, "화살 타워: 발포 시 활과 화살 연출")
	arrow._fire_fx._process(0.4)
	var before := target_a.hp
	arrow._cd = 0.07
	arrow._physics_process(0.01)
	arrow._fire_fx._process(0.03)
	check(arrow._fire_fx.approaching(0) and is_equal_approx(target_a.hp, before), "화살 타워: 사전 비행으로 피해가 앞당겨지지 않음")
	arrow._physics_process(0.07)
	check(arrow._fire_fx._slots[0]["detonated"] and is_equal_approx(before - target_a.hp, float(arrow.stats["damage"])), "화살 타워: 피해를 한 번 주는 틱에 적중 효과")
	arrow._fire_fx._process(0.4)
	arrow._cd = 0.16
	arrow._physics_process(0.01)
	arrow._fire_fx._process(0.01)
	target_a.position.x = 100.0
	arrow._physics_process(0.01)
	arrow._fire_fx._process(0.01)
	check(is_zero_approx(arrow._fire_fx._body_mat.get_shader_parameter("charge")), "화살 타워: 장전 중 적이 사라지면 대기 자세로 복귀")
	target_a.position.x = 2.2
	arrow._physics_process(0.09)
	target_a.position.x = 100.0
	arrow._physics_process(0.06)
	check(arrow._fire_fx.active_shots() == 0 and is_equal_approx(before - target_a.hp, float(arrow.stats["damage"])), "화살 타워: 비행 중 적 이탈 시 헛된 피격 연출과 피해 없음")
	target_a.position.x = 2.2
	var ice := _tower("ice")
	ice._physics_process(10.0)
	check(ice._fire_fx != null and ice._fire_fx._marked.has(target_a), "얼음 타워: 숨결이 닿은 마물의 발이 얾")
	ice._fire_fx.reveal(Vector2(0.05, 0.48))
	ice._fire_fx._process(0.055)
	var opened := ice._fire_fx._reveal_alpha
	ice._fire_fx._process(0.45)
	check(opened > 0.9 and is_zero_approx(ice._fire_fx._reveal_alpha), "타워 뒤 레이저 표적: 조준 지점만 비쳤다가 원상 복구")
	target_a.on_despawn()
	for n: Node in [healer, arrow, ice, target_a, circle, player]:
		n.queue_free()
	await get_tree().process_frame


## 타워 공격의 장면 (Battle 에서는 BattleFx 가 만들고 잇는다)
func _scenes() -> TOWER_FX:
	var root := Node3D.new()
	add_child(root)
	var fx := TOWER_FX.new()
	fx.setup(root)
	Events.tower_fired.connect(fx.fired)
	Events.tower_struck.connect(fx.struck)
	Events.tower_shone.connect(fx.shine)
	Events.tower_breathed.connect(fx.breathe)
	Events.tower_touched.connect(fx.touch)
	return fx


func _drop_scenes(fx: TOWER_FX) -> void:
	for link: Array in [[Events.tower_fired, fx.fired], [Events.tower_struck, fx.struck], [Events.tower_shone, fx.shine], [Events.tower_breathed, fx.breathe], [Events.tower_touched, fx.touch]]:
		(link[0] as Signal).disconnect(link[1])
	fx.clear()
	fx._root.free()


## 장면 설정(data/config/tower_fx.json): 타워 · 속성 · 무기마다 빠짐없이 있고, 조각이 부르는 물질도 모두 있다
func test_tower_looks() -> void:
	var fx := _scenes()
	var lost: Array[String] = []
	for id: String in GameDB.towers:
		if fx.look_of(id).is_empty():
			lost.append(id)
	for id: String in GameDB.tower_parts:
		var part: Dictionary = GameDB.tower_parts[id]
		if str(part["slot"]) == "body" and (fx.look_of(str(part["look"])).get("struck", []).is_empty() or not Sfx._streams.has("tower_" + str(part["look"])) or not Sfx._streams.has("burst_" + str(part["look"]))):
			lost.append(id)
		if str(part["slot"]) == "weapon" and (fx.form_of(id).is_empty() or (str(part["attack"]) == "beam") != (str(fx.form_of(id)["form"]) == "ray") or (fx.form_of(id).has("hum") and not Sfx._sounds.has(str(fx.form_of(id)["hum"])))):
			lost.append(id)
	check(lost.is_empty(), "타워 장면: 기본 타워 · 몸체의 속성 · 무기마다 모습과 소리가 있고 광선 무기만 광선으로 그림, 누락 %s" % str(lost))
	var unmade: Array[String] = []
	var shafts: Array[String] = []
	for id: String in fx._looks:
		for moment: String in ["fired", "struck", "splash", "breath", "touched"]:
			for part: Dictionary in fx.look_of(id).get(moment, []):
				if part.has("set") and not (fx.matter.ROWS.has(str(part["set"])) and fx.beds.KINDS.has(str(part["set"]))):
					unmade.append(id)
				if str(part["kind"]) in ["beam", "sky"]:
					shafts.append(id)
	var falls: Dictionary = JsonIO.read("res://data/config/skill_fx.json")["data"]["fates"]
	for look: String in Tower.FATES:
		var fall := str(Tower.FATES[look])
		if not falls.has(fall) or not Monster.FATE.DEATH.has(fall) or falls[fall]["parts"].any(func(part: Dictionary) -> bool: return str(part["kind"]) in ["beam", "sky"]):
			shafts.append(look + " (쓰러질 때)")
	check(shafts.is_empty(), "타워 장면: 빛은 타워에서만 온다 (맞을 때도 쓰러질 때도 하늘에서 내려오는 줄기 없음), 어긋난 것 %s" % str(shafts))
	check(unmade.is_empty(), "타워 장면: 솟는 물체마다 그림과 바뀌는 땅이 있음, 없는 것 %s" % str(unmade))
	var foe := _dummy_monster(Vector3(2, 0, 0))
	for i: int in 40:
		for id: String in fx._looks:
			fx.fired(id, "", Vector3.UP * 2.0, foe.global_position, foe, 0.7, 0.1)
			fx.struck(id, "", Vector3.UP * 2.0, Vector3(i * 2.0, 0, 0), 0.7, 1.8, true)
		fx.shine(7, "laser", "", Vector3.UP * 2.0, foe.global_position, foe, 0.7, 1.0)
	fx.tick(0.02, null, null)
	var most: int = fx.active()
	check(most <= fx.RUNS and fx._rays.has(7) and fx._runs.has(fx._rays[7]) and fx.matter.shown() <= fx.matter.CAP and fx.beds.shown() <= fx.beds.CAP,
			"타워 장면: 아무리 겹쳐도 상한 안 (%d개)이고 켜져 있는 광선은 밀려나지 않음" % most)
	for i: int in fx.RUNS * 2:
		fx.shine(100 + i, "laser", "", Vector3.UP * 2.0, foe.global_position, foe, 0.7, 1.0)
	var lit: Array = fx._rays.values()
	check(lit.size() < fx._run_cap and lit.all(func(one: Dictionary) -> bool: return fx._runs.has(one)), "타워 장면: 광선이 아무리 많아도 켜진 것은 모두 그려지고 다른 공격의 자리가 남음 (%d줄기)" % lit.size())
	for i: int in 50:
		fx.tick(0.1, null, null)
	check(fx.active() == 0 and fx._rays.is_empty() and fx.matter.shown() == 0 and fx.beds.shown() == 0, "타워 장면: 끝나면 하나도 남지 않고 땅도 돌아옴")
	fx.breathe(1, "ice", Vector3.UP * 2.0, Vector3.ZERO, 4.7)
	fx.touch("ice", Vector3.UP * 2.0, foe)
	for i: int in 6:
		fx.tick(0.25, null, null)
		fx.breathe(1, "ice", Vector3.UP * 2.0, Vector3.ZERO, 4.7)
		fx.touch("ice", Vector3.UP * 2.0, foe)
	var held: bool = fx.beds.shown() == 1 and fx.matter.shown() == 1
	foe.global_position.x += 0.6
	fx.tick(0.01, null, null)
	var ice: Dictionary = fx._frozen[foe.get_instance_id()]
	check(held and is_equal_approx((ice["piece"]["at"] as Vector3).x, foe.global_position.x + (ice["off"] as Vector3).x), "얼음 타워: 숨결이 이어지는 동안 서리밭 하나와 발의 얼음 하나를 이어 쓰고, 얼음은 마물을 따라감")
	foe.on_despawn()
	foe.free()
	_drop_scenes(fx)
	await get_tree().process_frame


## 조립 타워: 탄은 피해보다 먼저 떠나 피해와 함께 닿고, 몸체의 속성으로 쓰러뜨린다
func test_tower_craft_flight() -> void:
	var parts := { "base": "base_stone", "body": "body_frost", "weapon": "weapon_cannon", "rune": "rune_chain" }
	var def := TowerCraft.tower_def("guardian", GameDB.hero_towers["guardian"], parts, GameDB.tower_parts, GameDB.part_sets)
	var tower := Tower.new()
	add_child(tower)
	tower.setup(def, UpgradeSystem.compute(def, [], GameDB.bal("towers", {})))
	var foe := _dummy_monster(Vector3(2, 0, 0))
	var seen: Array = []
	var on_fired := func(look: String, weapon: String, _tip: Vector3, _goal: Vector3, target: Node3D, _lift: float, sec: float) -> void: seen.append(["fired", look, weapon, target, sec, foe.hp])
	var on_struck := func(look: String, weapon: String, _tip: Vector3, _at: Vector3, _lift: float, _splash: float, _crit: bool) -> void: seen.append(["struck", look, weapon])
	Events.tower_fired.connect(on_fired)
	Events.tower_struck.connect(on_struck)
	var full := foe.hp
	tower._cd = 0.3
	for i: int in 30:
		tower._physics_process(1.0 / 60.0)
		if foe.hp < full:
			break
	var flight := float(GameDB.bal("fx.tower_flight_sec", 0.0))
	check(seen.size() == 2 and seen[0].slice(0, 4) == ["fired", "frost", "weapon_cannon", foe] and seen[1] == ["struck", "frost", "weapon_cannon"],
			"조립 타워: 몸체의 속성과 무기의 꼴로 한 번 쏘고 한 번 맞힘 %s" % str(seen.size()))
	check(float(seen[0][4]) <= flight and float(seen[0][4]) > flight * 0.6 and is_equal_approx(float(seen[0][5]), full) and foe.hp < full, "조립 타워: 탄이 떠날 때는 피해가 없고 닿을 때 들어감")
	check(tower._fate == &"freeze", "조립 타워: 서리 몸체에 쓰러진 마물은 얼어붙음")
	Events.tower_fired.disconnect(on_fired)
	Events.tower_struck.disconnect(on_struck)
	foe.on_despawn()
	foe.free()
	tower.free()
	await get_tree().process_frame


func test_tower_cadence() -> void:
	var beam := UpgradeSystem.compute(GameDB.towers.laser, [], GameDB.bal("towers", {}))
	beam.damage = 3.5
	check(Battle.build_info(GameDB.towers.laser, beam).contains("3.5") and Battle.tower_row(beam, beam)[0].text == "3.5",
			"레이저: 설치 안내와 타워 표는 소수점 위력을 보존")
	for id: String in ["arrow", "cannon", "laser"]:
		for speed: int in [1, 2]:
			var tower := _tower(id)
			var step := float(speed) / 60.0
			tower._physics_process(step)
			var target := _dummy_monster(Vector3(float(tower.stats.range) - 0.01, 1.5, 0.0))
			for tick: int in ceili(0.1 / step):
				tower._physics_process(step)
				if target.hp < target.max_hp:
					break
			check(target.hp < target.max_hp, "%s ×%d: 빈 사거리 대기 후 비탈에 들어온 적을 0.1초 안에 타격" % [id, speed])
			var shots := 1
			for tick: int in range(1, roundi(12.0 / step)):
				var hp := target.hp
				tower._physics_process(step)
				if target.hp < hp:
					shots += 1
			check(shots == ceili(12.0 / float(tower.stats.interval)), "%s ×%d: 첫 타격부터 12초간 간격에 맞춰 %d발" % [id, speed, shots])
			if id == "laser":
				target.position.x = 40.0
				tower._physics_process(1.0)
				check(tower.beam_hits() == 0, "광선: 사거리에서 벗어난 표적은 증폭 해제")
			target.free()
			tower.free()


func test_tower_volley() -> void:
	var tower := _tower("laser")
	var stats := tower.stats.duplicate()
	stats.extra_targets = 1
	stats.splash = 1.0
	tower.apply_stats(stats)
	var a := _dummy_monster(Vector3(2.0, 0, 0))
	var b := _dummy_monster(Vector3(2.4, 0, 0))
	var c := _dummy_monster(Vector3(2.8, 1.6, 0))
	tower._physics_process(0.01)
	var hp := c.hp
	tower._physics_process(float(stats.interval))
	check(tower.beam_hits() == 1 and is_equal_approx(hp - c.hp, float(stats.damage) * float(stats.splash_ratio)),
			"광선: 연쇄 폭발이 겹쳐도 언덕의 주변 적은 증폭 없이 한 번만 맞음")
	b.hp = 0.1
	hp = c.hp
	tower._physics_process(float(stats.interval))
	check(not b.is_alive() and hp - c.hp >= float(stats.damage), "연쇄: 앞선 폭발로 쓰러진 적 다음에 있는 생존자에게 남은 직격 배분")
	for node: Node in [a, b, c, tower]:
		if is_instance_valid(node):
			node.free()


## 전투: 여러 장 공격은 타격 프레임에 쏘고(그 전엔 대기), 공속이 빨라지면 애니메이션도 빨라져 공격 간격 안에 끝난다
func test_ground_hits() -> void:
	var pool := ObjectPool.new()
	add_child(pool)
	pool.setup("flat_shot", func() -> Node: return Projectile.new(), 16)
	var layout := GameDB.layout_for_stage("pass_5")
	var deck: Vector2 = layout.bridges()[0].center
	var water := deck + Vector2(2.85, 0)
	var start := Vector3(water.x, layout.height_at(water), water.y)
	var end := Vector3(deck.x, layout.height_at(deck), deck.y)
	check(end.y - start.y > 0.65, "얼음다리: 탄과 슬라임의 반경 합을 넘는 고저 차에서 검사")
	var foe := Monster.new()
	add_child(foe)
	foe.spawn("slime", GameDB.get_monster("slime"), end, 1000.0)
	var runner := SkillRunner.new()
	add_child(runner)
	check(runner._nearest(start, 2.9) == foe and runner._monsters_in(start, 2.9) == [foe]
			and runner._monsters_in(start, 2.7).is_empty(), "기술: 물가에서 다리 위 표적을 바닥 거리로 선택하고 범위 바깥은 제외")
	runner.free()
	for id: String in GameDB.classes:
		var hero := Player.new()
		add_child(hero)
		hero.setup(id, GameDB.get_class_def(id), pool, layout.move_bounds(), 0.4, "", layout)
		hero.stats = HeroLoadout.stats(id, "")
		hero.global_position = start
		var hp := foe.hp
		hero._auto_attack(0.0)
		hero._fire_pending()
		for tick: int in 20:
			for p: Projectile in pool._active.values():
				p._physics_process(1.0 / 30.0)
		check(foe.hp < hp, "다리: %s 물가에서 상판으로 실제 피해" % id)
		pool.release_all()
		if id == "mage":
			foe.position = start + Vector3.RIGHT * 7.5
			hp = foe.hp
			hero._attack_cd = 0.0
			hero._auto_attack(0.0)
			hero._fire_pending()
			for tick: int in 30:
				for p: Projectile in pool._active.values():
					p._physics_process(1.0 / 30.0)
			check(foe.hp < hp and int(hero.stats.projectile_count) == 2, "갈래 사격: 두 발로 멀리 있는 작은 표적을 사이에 두지 않음")
			pool.release_all()
			foe.position = end
			var lost := _dummy_monster(start + Vector3.RIGHT)
			hero._pending_target = lost
			hero._pending_dir = Vector3.RIGHT
			hero._pending_shots.append(0.0)
			var totals: Array = []
			lost.damage_applied.connect(func(_who: Node, _type: String, applied: float, raw: float) -> void: totals.append([applied, raw]))
			lost.hp = 2.0
			lost.take_damage(30.0)
			check(totals == [[2.0, 30.0]], "유효 피해: 마지막 일격에서 남은 체력만 집계")
			lost.free()
			hp = foe.hp
			hero._fire_pending()
			for tick: int in 15:
				for p: Projectile in pool._active.values():
					p._physics_process(1.0 / 30.0)
			check(hp > foe.hp and hero._pending_shots.is_empty(), "발사 준비 중 표적이 사라지면 반대편 생존 표적을 같은 프레임에 타격")
			pool.release_all()
			hero.stats.attack_interval = 0.38
			hero._attack_cd = 0.0
			var swings := [0]
			hero.attacked.connect(func() -> void: swings[0] += 1)
			for tick: int in 600:
				hero._auto_attack(1.0 / 30.0)
				pool.release_all()
			check(swings[0] == ceili(20.0 / 0.38), "용사: 2배속에서 소수 공격 간격을 누적해 20초간 공격 횟수 보존")
		hero.free()
	foe.free()
	_check_volley_hits(pool)
	var far := _dummy_monster(Vector3(5, 0, 0))
	var mid := _dummy_monster(Vector3(3, 0, 0))
	var near := _dummy_monster(Vector3(1, 0, 0))
	for m: Monster in [far, mid, near]:
		m.hit_radius = 0.25
	var shot := pool.acquire() as Projectile
	shot.launch(Vector3.ZERO, Vector3.RIGHT, 60.0, 10.0, 6.0, 1)
	shot._physics_process(0.12)
	check(near.hp == near.max_hp - 10 and mid.hp == mid.max_hp - 10 and far.hp == far.max_hp and pool.active_count() == 0,
			"고속 관통: 마지막 틱도 앞에서부터 두 표적에만 피해")
	shot = pool.acquire() as Projectile
	shot.launch(Vector3.ZERO, Vector3.RIGHT, 60.0, 10.0, 2.4, 2)
	shot._physics_process(0.01)
	shot._physics_process(0.05)
	check(near.hp == near.max_hp - 20 and mid.hp == mid.max_hp - 10 and pool.active_count() == 0,
			"탄 재사용: 같은 적 중복 타격과 사거리 끝을 넘어간 타격 방지")
	for node: Node in [near, mid, far, pool]:
		node.free()


## 한 번에 쏜 탄 여러 발은 한 적을 한 번만 맞힌다 (붙어 있어도 3발 = 3배 피해가 아니다). 남는 탄은 다른 적을 겨눈다
func _check_volley_hits(pool: ObjectPool) -> void:
	var hero := Player.new()
	add_child(hero)
	hero.setup("mage", GameDB.get_class_def("mage"), pool, Rect2(-50, -50, 100, 100), 0.4)
	hero.stats["projectile_count"] = 3.0
	hero.stats["pierce"] = 0.0
	hero.stats["crit_chance"] = 0.0
	hero.global_position = Vector3.ZERO
	var damage := float(hero.stats["damage"])
	var fly := func() -> void:
		for tick: int in 40:
			for p: Projectile in pool._active.values():
				p._physics_process(1.0 / 30.0)
		pool.release_all()
	var shoot := func() -> void:
		hero._attack_cd = 0.0
		hero._auto_attack(0.0)
		hero._fire_pending()
		fly.call()
	var a := _dummy_monster(Vector3(1, 0, 0))
	shoot.call()
	check(is_equal_approx(a.max_hp - a.hp, damage), "여러 발: 바로 앞의 한 적에게 3발을 쏴도 피해는 한 발만큼 (%.0f / %.0f)" % [a.max_hp - a.hp, damage])
	shoot.call()
	check(is_equal_approx(a.max_hp - a.hp, damage * 2.0), "여러 발: 다음 공격은 같은 적을 다시 맞힌다")
	hero.fire_ring(12)
	fly.call()
	check(is_equal_approx(a.max_hp - a.hp, damage * 3.0), "둘레 사격: 12발이 겹쳐도 한 적은 한 번만 맞는다")
	a.hp = a.max_hp
	var foes: Array[Monster] = [a, _dummy_monster(Vector3(-3, 0, 0)), _dummy_monster(Vector3(0, 0, 4))]
	shoot.call()
	check(foes.all(func(m: Monster) -> bool: return is_equal_approx(m.max_hp - m.hp, damage)), "여러 발: 흩어진 세 적에게 한 발씩 나눠 맞힌다")
	for m: Monster in foes:
		m.free()
	hero.free()


func test_tower_craft() -> void:
	var errs := PackedStringArray()
	var mods := TowerCraft.parse_mods("damage*1.5;splash+2;nope*3;range", errs)
	check(mods.size() == 2 and errs.size() == 2, "조립: 보정 표기 해석 + 틀린 조각은 오류로 (%d, %d)" % [mods.size(), errs.size()])
	var hero: Dictionary = GameDB.hero_towers["guardian"]
	var eq := { "base": "base_stone", "body": "body_fire", "weapon": "weapon_cannon", "rune": "rune_blast" }
	var st := TowerCraft.compute(hero, eq, GameDB.tower_parts, GameDB.part_sets)
	var dmg := float(hero["damage"]) * 1.3 * 1.8 * 1.15
	check(is_equal_approx(st["damage"], dmg) and st["attack"] == "splash" and st["element"] == "fire", "조립: 몸체·무기 보정이 곱해지고 공격 방식·속성이 바뀜")
	check(st["set_id"] == "dragon_breath" and is_equal_approx(st["splash"], (1.6 + 1.0) * 1.4), "조립: 화염 몸체 + 대포 = 용의 숨결 조합 보너스")
	check(is_equal_approx(st["range"], float(hero["range"]) + 0.8), "조립: 받침 보정 (사거리 +0.8)")
	eq["weapon"] = "weapon_crossbow"
	check(TowerCraft.compute(hero, eq, GameDB.tower_parts, GameDB.part_sets)["set_id"] == "", "조립: 레시피가 안 맞으면 조합 보너스 없음")
	var want := { 0: [2, false], 1: [1, false], 2: [0, false], 3: [1, true], 4: [2, true], 5: [3, true], 6: [4, false], 7: [3, false] }
	var dirs := [Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, 0), Vector3(-1, 0, -1), Vector3(0, 0, -1), Vector3(1, 0, -1)]
	var ok := true
	for i: int in dirs.size():
		var d := TowerArt.dir_index(dirs[i])
		ok = ok and d == i and TowerArt.DIR_FRAMES[d] == want[i]
	check(ok, "조립 그림: 8방향 — 동·남동·남·남서·서·북서·북·북동 (왼쪽 3방향은 좌우 반전)")
	var lay := TowerArt.layout(Profile.hero_parts("guardian"))
	check(not lay.is_empty() and lay["body"] > 0.0 and lay["weapon"] > lay["body"] and lay["rune"] > lay["body"], "조립 그림: 받침 → 몸체 → 무기 순으로 쌓임 %s" % str(lay))
	for slot: String in TowerCraft.SLOTS:
		for id: String in GameDB.tower_parts:
			if str(GameDB.tower_parts[id]["slot"]) == slot:
				check(TowerArt.texture(id) != null, "조립 그림: 부품 '%s' 그림 있음" % id)
	check(TowerArt.front_texture("body_fire") != null, "조립 그림: 몸체 앞 난간 그림 (무기가 성벽 안에 앉음)")


## 타워 책의 작은 그림 한 장이 부품 목록과 맞는가 (부품 그림을 더하면 tools/art/gen_album.py 를 다시 돌린다)
func test_small_pictures() -> void:
	const Print := preload("res://game/app/pages/tower_print.gd")
	var sheet := Print.BookArt.tex(Print.BookArt.PARTS).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	var ids: Array = TowerArt.meta().keys()
	var rows := ceili(float(ids.size()) / Print.PART_COLUMNS)
	check(sheet.get_size() == Vector2i(Print.PART_COLUMNS * Print.PART, rows * Print.PART * 2), "타워 책: 작은 부품 그림 시트의 크기 = 부품 %d개" % ids.size())
	var wrong := PackedStringArray()
	for id: String in ids:
		var files: Array = TowerArt.meta()[id].files
		var source := TowerArt.texture(id, mini(1, files.size() - 1)).get_image()
		if source.is_compressed():
			source.decompress()
		var shape := Vector2(source.get_used_rect().size)
		for plan: bool in [false, true]:
			var seen := Vector2(sheet.get_region(Rect2i(Print.part_picture(id, plan).region)).get_used_rect().size)
			if seen.x < 40.0 or absf(seen.aspect() / shape.aspect() - 1.0) > 0.06:
				wrong.append("%s%s %.2f / %.2f" % [id, " 잉크" if plan else "", seen.aspect(), shape.aspect()])
	check(wrong.is_empty(), "타워 책: 부품마다 제 채색 · 잉크 그림이 제자리에 있다 %s" % wrong)


func test_tower_page() -> void:
	var page := TowerPage.new()
	page.size = Vector2(720, 1040)
	add_child(page)
	await get_tree().process_frame
	await get_tree().process_frame
	page.select_slot("weapon")
	var before: float = page.current_stats()["damage"]
	var target := "weapon_cannon" if Profile.hero_parts(page.hero_id)["weapon"] != "weapon_cannon" else "weapon_crossbow"
	check(page.equip(target) and Profile.hero_parts(page.hero_id)["weapon"] == target, "조합 화면: 부품을 고르면 장착·저장")
	check(not page.equip(target), "조합 화면: 같은 부품을 또 고르면 아무 일 없음")
	await _until_assembled(page)
	check(not page._assembly.is_busy() and not is_equal_approx(page.current_stats()["damage"], before), "조합 화면: 끼워진 뒤 능력치가 바뀜")
	Profile.equip_part(page.hero_id, "body", "body_fire")
	page.select_slot("weapon")
	page.equip("weapon_cannon")
	await _until_assembled(page)
	check(page.combo_text().contains("용의 숨결"), "조합 화면: 레시피가 맞으면 조합 배지 (%s)" % page.combo_text())
	var fx := page._combo_fx
	check(fx._effect.id=="dragon_breath" and fx._flow.visible and fx._dim.visible, "조합 연출: 장착 결과의 조합 ID로 용의 숨결이 켜짐")
	check(fx._ingredients.size()==2 and fx._ingredients[0]==TowerArt.texture("body_fire") and fx._ingredients[1]==TowerArt.texture("weapon_cannon",1),
			"조합 연출: 완성된 조합의 몸체와 무기를 좌우에 표시")
	check(fx.is_playing() and fx._name.contains("용의 숨결") and fx.length() > 1.5 and fx._sparks.size() >= 20,
			"조합 연출: 조합이 완성되면 띠 · 불꽃 연출이 시작됨 (%.1f초, 불꽃 %d개)" % [fx.length(), fx._sparks.size()])
	fx._process(fx._n("wipe_sec") + 0.01)
	var big := fx.name_scale()
	fx._process(fx._n("slam_sec"))
	check(big > 1.5 and is_equal_approx(fx.name_scale(), 1.0), "조합 연출: 조합 이름이 크게 나타나 제자리로 찍힘 (×%.1f → ×1)" % big)
	fx._process(fx.length())
	check(not fx.is_playing(), "조합 연출: 끝나면 스스로 사라짐")
	check(fx._ingredients.is_empty() and fx._sparks.is_empty() and not fx.is_processing() and fx.mouse_filter==Control.MOUSE_FILTER_IGNORE,
			"조합 연출: 끝나면 그림과 효과를 놓고 입력 영역도 제거")
	_check_tower_effects(page)
	check(not Profile.equip_part(page.hero_id, "base", "body_frost"), "조합 화면: 부위가 다른 부품은 거부")
	page.queue_free()
	await get_tree().process_frame
	await _check_tower_inventory()
	await preload("res://tests/tower_journal.gd").run(self,check,TEST_PROFILE)


func _check_tower_effects(page: TowerPage) -> void:
	var fx := page._combo_fx
	var marks := {}
	var origin := Vector2(121.,-25.)
	var target := Vector2(165.,173.)
	var bolt := fx._effect._discharge(origin,target,4.,25.,60)
	check(bolt[0]==origin and bolt[-1]==target and bolt==fx._effect._discharge(origin,target,4.,25.,60),"천둥 연사: 매 프레임 같은 시각의 경로와 접점 유지")
	var brush := fx._effect._paint
	brush.reset(1.)
	brush.strike(bolt,13.,1.)
	var valid := brush._points.size()==122 and brush._indices.size()==360 and brush._colors.size()==brush._uv.size()
	for i: int in bolt.size():
		var mid := (brush._points[2*i]+brush._points[2*i+1])*0.5
		valid = valid and mid.is_equal_approx(bolt[i]) and brush._points[2*i].is_finite()
	check(valid and brush._colors[-1].a==0.,"천둥 연사: 양쪽 외곽선은 줄기를 따라 가늘어지고 끝이 사라짐")
	brush.reset(0.)
	for recipe: Dictionary in GameDB.part_sets:
		fx.play(T.t("tower.combo_title"),"?",Vector2(170,145),recipe,recipe.id)
		var effect := fx._effect
		var index := effect._crest
		check(index>=0 and index<ComboFx.MOTIFS.size() and not marks.has(index) and effect.id==recipe.id,"조합마다 전용 문장 한 칸: "+recipe.id)
		check(fx._sigil.visible and fx._runes.get_shader_parameter("glyph")==index and fx._sigil.mouse_filter==Control.MOUSE_FILTER_IGNORE,"기술 문장과 조합 일치, 입력 통과 "+recipe.id)
		marks[index] = true
		if recipe.id=="thunder_volley":
			check(effect.pulse(0.18)>0.99 and effect.pulse(0.41)>0.99 and effect.pulse(0.30)<0.15,"천둥 연사: 좌우 방전 후 문장에 마지막 낙뢰")
		elif recipe.id=="frost_beam":
			check(effect.pulse(0.35)==0. and effect.pulse(0.57)>0.99,"빙결 광선: 결정 성장 뒤 파쇄")
		var style: int = fx._mist.get_shader_parameter("style")
		check(style==index+1 and (style==1)==(recipe.id=="dragon_breath"),"조합마다 배경 안개를 구분하고 용의 숨결에만 화염이 나옴 "+recipe.id)
		fx._process(fx._slam+0.01)
		fx._process(0.65)
		check(effect._sounds.size()==2,"조합 타격음: 큰 프레임 간격에도 한 번에 하나씩 "+recipe.id)
		check(page.go_back() and not fx.is_processing() and effect.id.is_empty() and effect._sounds.is_empty() and not fx._flow.visible and not fx._dim.visible and not fx._sigil.visible,"뒤로 가기: 조합 연출 중단 "+recipe.id)
	fx.play(T.t("tower.combo_title"),"?",Vector2(170,145))
	check(fx._mist.get_shader_parameter("style")==0 and brush._points.is_empty() and brush._indices.is_empty() and not fx._sigil.visible,"조합 초기화: 이전 입자와 속성 잔상 정리")
	fx._process(fx.length()+1.)
	check(not fx.is_playing() and fx._effect._sounds.is_empty(),"조합 건너뛰기: 지난 타격음이 한꺼번에 나오지 않음")


## 보관함: 부품이 수백 개여도 칸은 화면만큼만, 걸러 보기 · 정렬 · 조합 표시, 누르면 비교 판 → 장착
func _check_tower_inventory() -> void:
	var saved_parts: Dictionary = GameDB.tower_parts.duplicate()
	var saved_heroes: Dictionary = (Profile.data["heroes"] as Dictionary).duplicate(true)
	var originals: Array = GameDB.tower_parts.keys()
	var rarities: Array[String] = ["common", "rare", "epic", "legend"]
	for i: int in 400:
		var source := str(originals[i % originals.size()])
		var part: Dictionary = (GameDB.tower_parts[source] as Dictionary).duplicate()
		part["id"] = "%s_t%03d" % [source, i]
		part["art"] = source
		part["rarity"] = rarities[i % rarities.size()]
		GameDB.tower_parts[part["id"]] = part
	var started := Time.get_ticks_msec()
	var page := TowerPage.new()
	page.size = Vector2(720, 1040)
	add_child(page)
	await get_tree().process_frame
	await get_tree().process_frame
	Profile.equip_part(page.hero_id, "body", "body_fire")
	Profile.equip_part(page.hero_id, "weapon", "weapon_crossbow")
	page.select_slot("weapon")
	await get_tree().process_frame
	var opened_ms := Time.get_ticks_msec() - started
	var grid := page._grid
	check(grid.item_count() > 100 and grid.live_cells() <= 60 and grid.live_cells() < grid.item_count() and opened_ms < 3000,
			"보관함: 부품 %d개 중 만든 칸은 %d개뿐, 여는 데 %dms" % [grid.item_count(), grid.live_cells(), opened_ms])
	var total := grid.item_count()
	var first := grid.item_ids()[0]
	var second := grid.item_ids()[1]
	check(first == "weapon_crossbow" and page.combo_with(second) != "", "보관함 정렬(추천): 장착 중인 것 → 조합이 되는 것 순 (%s, %s)" % [first, second])
	var held := grid._cells[0]
	held.button_down.emit()
	grid.scroll.scroll_vertical = int(grid.custom_minimum_size.y)
	grid.on_scrolled()
	await get_tree().process_frame
	held.pressed.emit()
	check(not page.is_sheet_open() and held.get_meta("part_id")!=first, "보관함: 스크롤 도중 재사용된 칸은 다른 부품을 열지 않음")
	var last_shown := 0
	for cell: Button in grid._cells:
		if cell.visible:
			last_shown = maxi(last_shown, int(cell.get_meta("index", -1)))
	check(last_shown == total - 1, "보관함: 끝까지 넘기면 마지막 부품이 칸에 들어옴 (%d / %d)" % [last_shown, total - 1])
	page.set_filter("legend", false)
	var only_legend := true
	for item: Dictionary in page.shown_items("weapon"):
		only_legend = only_legend and str(item["rarity"]) == "legend"
	check(only_legend and grid.item_count() < total and grid.item_count() > 0, "보관함 걸러 보기: 전설만 (%d개)" % grid.item_count())
	page.set_filter("", true)
	var only_combo := true
	for id: String in grid.item_ids():
		only_combo = only_combo and page.combo_with(id) != ""
	check(only_combo and grid.item_count() > 0, "보관함 걸러 보기: 지금 몸체와 조합이 되는 무기만 (%d개)" % grid.item_count())
	page.set_filter("", false)
	page.set_sort("rarity")
	check(str(page.shown_items("weapon")[0]["rarity"]) == "legend", "보관함 정렬(등급): 전설부터")
	page.set_sort("recommend")
	grid.picked.emit("weapon_cannon")
	check(page.is_sheet_open() and page.picked_part() == "weapon_cannon" and Profile.hero_parts(page.hero_id)["weapon"] == "weapon_crossbow"
			and page._sheet.combo_label.visible and not page._sheet.equip_button.disabled, "보관함: 칸을 누르면 바로 끼우지 않고 비교 판이 뜸 (완성되는 조합 표시)")
	page._sheet.next_button.pressed.emit()
	check(page.picked_part() != "weapon_cannon" and Profile.hero_parts(page.hero_id).weapon == "weapon_crossbow", "비교창: 다음 부품을 봐도 장착 상태 유지")
	page._sheet.previous.pressed.emit()
	check(page.picked_part() == "weapon_cannon", "비교창: 정렬 순서대로 이전 부품으로 복귀")
	page._sheet.equip_button.pressed.emit()
	check(Profile.hero_parts(page.hero_id)["weapon"] == "weapon_cannon" and not page.is_sheet_open(), "보관함: 비교 판에서 [장착]을 눌러야 끼워짐")
	await _until_assembled(page)
	var keys_ok := true
	for table: Dictionary in [TowerPage.RARITY_KEYS, TowerPage.SLOT_KEYS, TowerPage.ATTACK_KEYS, TowerPage.SORT_KEYS]:
		for key: Variant in table.values():
			keys_ok = keys_ok and T.has(str(key))
	for row: Array in TowerPage.STAT_ROWS:
		keys_ok = keys_ok and T.has(str(row[1]))
	check(keys_ok and TowerPage.part_name("weapon_cannon") != "", "보관함 글자: 등급 · 부위 · 공격 방식 · 속성 · 정렬 · 능력치 이름이 모두 글자 표에 있음")
	var value_label: Label = page._stat_labels["damage"]
	var plate_rect: Rect2 = (page._stat_labels["dps"] as Label).get_parent().get_parent().get_parent().get_global_rect()
	var inside := true
	for key: String in page._stat_labels:
		var text_rect: Rect2 = (page._stat_labels[key] as Label).get_global_rect()
		inside = inside and plate_rect.grow(-TowerPage.PLATE_PAD_Y * 0.6).encloses(text_rect)
	check(inside and value_label.get_theme_font_size("font_size") >= 24 and TowerPage.CAPTION_FONT >= 18 and TowerPage.TAG_FONT >= 18 and TowerPage.CHIP_FONT >= 18,
			"보관함 가독성: 능력치 글자가 판의 테두리 안쪽에 있고, 작은 글자도 18 이상")
	page.set_filter("epic", false)
	var chip_look: StyleBox = (page._chips["epic"] as Button).get_theme_stylebox("normal")
	check(chip_look is StyleBoxTexture, "보관함: 고른 걸러 보기 알약도 테두리 그림 (단색 상자가 아님)")
	page.set_filter("", false)
	var tower_one := page.hero_id
	var kept_heroes: Dictionary = (Profile.data["heroes"] as Dictionary).duplicate(true)
	(Profile.data["heroes"] as Dictionary).erase("guardian_2")
	(Profile.data["heroes"] as Dictionary).erase("guardian_3")
	var set_one := Profile.hero_parts(tower_one)
	check(page.preset_index() == 0 and Profile.hero_deck() == ["guardian"], "특별 타워: 조립하지 않은 2 · 3 은 전투에 나오지 않음")
	check(page.select_preset(1) and page.preset_index() == 1 and Profile.hero_parts(page.hero_id) == set_one and Profile.hero_deck() == ["guardian", "guardian_2"],
			"특별 타워: 처음 고른 타워는 지금 조립으로 시작하고, 그때부터 전투에 나옴")
	Profile.equip_part(page.hero_id, "rune", "rune_crit" if set_one["rune"] != "rune_crit" else "rune_blast")
	var set_two := Profile.hero_parts(page.hero_id)
	page.select_preset(0)
	check(Profile.hero_parts(tower_one) == set_one and Profile.hero_parts("guardian_2") == set_two and set_one != set_two and not page.select_preset(0),
			"특별 타워: 셋의 조립이 따로 저장되고, 바꾸면 그 타워로 돌아옴")
	var defs := Battle.deck_heroes()
	check(defs["guardian"]["parts"] == set_one and defs["guardian_2"]["parts"] == set_two, "특별 타워: 전투의 특별 1 · 2 가 저마다의 조립으로 섬")
	var old := { "heroes": { "guardian": set_two }, "tower_discoveries": {} }
	Profile.TowerRecord.split_sets(old, { "guardian": { "active": 1, "sets": [set_one, {}, {}] } })
	check(old["heroes"] == { "guardian": set_one, "guardian_2": set_two }, "옛 저장: 조립 세트 1 · 2 가 특별 타워 1 · 2 로 옮겨짐 (비어 있던 3 은 없음)")
	Profile.equip_part(page.hero_id, "weapon", "weapon_crystal")
	var weak := float(page.stats_with(Profile.hero_parts(page.hero_id))["dps"])
	var changed := page.auto_equip()
	var strong := float(page.stats_with(Profile.hero_parts(page.hero_id))["dps"])
	check(changed > 0 and strong > weak and page.auto_equip() == 0, "추천 장착: 초당 피해가 오르는 쪽으로만 바꾸고(%.1f → %.1f), 더 나아질 게 없으면 그대로" % [weak, strong])
	Profile.data["heroes"] = kept_heroes
	var copy := ""
	for id: String in GameDB.tower_parts:
		if id.begins_with("weapon_cannon_t"):
			copy = id
	var borrowed := TowerArt.total_height({ "base": "base_oak", "body": "body_fire", "weapon": copy, "rune": "rune_chain" })
	check(copy != "" and borrowed > 0.0 and TowerArt.texture(copy, 0) != null, "부품 그림: art 로 다른 부품의 그림 · 이음점을 빌려 쓴다 (없는 그림 때문에 탑이 사라지지 않음)")
	page.queue_free()
	GameDB.tower_parts = saved_parts
	Profile.data["heroes"] = saved_heroes
	Profile.save_now()
	await get_tree().process_frame


## 조립 연출이 끝날 때까지 (프레임 수가 아니라 실제 시간 — 헤드리스는 프레임이 아주 빠르다)
func _until_assembled(page: TowerPage) -> void:
	var start := Time.get_ticks_msec()
	while page._assembly.is_busy() and Time.get_ticks_msec() - start < 5000:
		await get_tree().process_frame
	await get_tree().process_frame


func test_hero_tower_in_battle() -> void:
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": GameDB.classes.keys()[0] })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	check(battle._hero_defs.has("guardian") and battle._hero_defs["guardian"].get("parts") is Dictionary, "전투: 덱의 히어로 타워가 조립 부품과 함께 들어옴")
	battle._wallet.add(500)
	var spot: Vector2 = GameDB.map_layout.build_spots(Vector2.ZERO, 1, 3.0, 4.0)[0]
	battle._players[0].global_position = Vector3(spot.x, GameDB.map_layout.height_at(spot), spot.y)
	check(battle.request_build("guardian"), "전투: 히어로 타워 설치 (비용 %d)" % int(battle._hero_defs["guardian"]["cost"]))
	var tower: Tower = battle._towers[battle._towers.size() - 1]
	check(tower._craft != null, "전투: 히어로 타워는 조립 그림(TowerArt)으로 섬")
	var m := _dummy_monster(tower.global_position + Vector3(-2.0, 0, 0))
	tower._cd = 0.0
	tower._physics_process(0.01)
	check(tower._craft.facing() == 4, "전투: 무기가 몬스터 쪽(서쪽)을 봄 (%d)" % tower._craft.facing())
	m.on_despawn()
	m.queue_free()
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame
