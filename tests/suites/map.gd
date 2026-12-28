## 맵: 배치 · 지형 · 바닥 · 스테이지마다의 길
extends "res://tests/suite.gd"


func test_map_layout() -> void:
	var m: MapLayout = GameDB.map_layout
	check(m.is_valid(), "맵: 관문 있음 (%d개)" % m.gates.size())
	for e: Dictionary in GameDB.waves:
		check(m.knows_gate_key(str(e.get("gate", ""))), "맵: 웨이브 관문 '%s' 해석 가능" % e.get("gate", ""))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for id: String in m.gates:
		var route := m.route(id, rng)
		check(route.size() >= 2 and route[route.size() - 1].length() <= 5.0, "맵: '%s' 경로가 마법진 근처(5 이내)에서 끝남" % id)
		var gate := m.gate_position(id)
		check(absf(gate.x) >= m.half_size.x or absf(gate.y) >= m.half_size.y, "맵: '%s' 관문이 이동 범위 가장자리 밖" % id)
		var shapes := {}
		for k: int in 60:
			shapes[snappedf(_route_length(m.route(id, rng)), 0.1)] = true
		check(m.gates[id]["common"] == false or shapes.size() >= 2, "맵: '%s' 관문에서 갈림길로 경로가 갈림 (%d가지)" % [id, shapes.size()])
	var strayed := 0
	var widest := 0.0
	for id: String in m.gates:
		for n: int in 30:
			for p: Vector2 in m.march(id, rng, -1.0 if n % 2 == 0 else 1.0):
				var on_road := false
				for e: Dictionary in m.edges:
					var pts: PackedVector2Array = e["points"]
					var painted := m.road_width * (m.main_scale if bool(e["main"]) else m.side_scale) * 0.5 * 0.8
					for i: int in pts.size() - 1:
						var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1]))
						if d <= painted + 0.01:
							on_road = true
							widest = maxf(widest, d)
							break
					if on_road:
						break
				if not on_road:
					strayed += 1
	check(strayed == 0 and widest > 0.5, "맵: 몬스터가 걷는 줄은 길 가장자리로 걸어도 그려진 흙길 안 (샛길에서도 풀밭으로 벗어나지 않음, 벗어난 점 %d, 가장 먼 줄 %.2f)" % [strayed, widest])
	check(m.edges.any(func(e: Dictionary) -> bool: return bool(e["main"])) and m.edges.any(func(e: Dictionary) -> bool: return not bool(e["main"]))
			and m.walk_half(m.edges.filter(func(e: Dictionary) -> bool: return not bool(e["main"]))[0]) < m.walk_half(m.edges.filter(func(e: Dictionary) -> bool: return bool(e["main"]))[0]),
			"맵: 큰길 · 샛길이 나뉘고 샛길의 걷는 줄이 더 좁음 (큰길 번호 %s)" % str(range(m.edges.size()).filter(func(i: int) -> bool: return bool(m.edges[i]["main"]))))
	var spans: Array[Dictionary] = m.bridges()
	var bridges_ok := not spans.is_empty()
	var nearest_pair := INF
	for i: int in spans.size():
		var at: Vector2 = spans[i]["center"]
		bridges_ok = bridges_ok and m.height_at(at) >= 0.0 and m.ground_height_at(at) < MapLayout.WATER_LEVEL
		for j: int in range(i + 1, spans.size()):
			nearest_pair = minf(nearest_pair, at.distance_to(spans[j]["center"]))
	check(bridges_ok, "맵: 다리 위는 걸을 수 있는 높이, 다리 밑 강바닥은 물 아래 (강물이 다리에서 끊기지 않음, 다리 %d개)" % spans.size())
	check(nearest_pair >= 20.0, "맵: 다리끼리 한 화면에 몰려 있지 않음 (가장 가까운 두 다리 %.1f)" % nearest_pair)
	check(m.resolve("all", rng) == m.common_gate_ids(), "맵: all → 일반 관문 전부")
	var picked := m.resolve("random", rng)
	check(picked.size() == 1 and picked[0] in m.common_gate_ids(), "맵: random → 일반 관문 하나")
	check(m.resolve("nope", rng).is_empty(), "맵: 모르는 관문 → 빈 배열")
	var lane := MapLayout.lane_offset(PackedVector2Array([Vector2(0, -10), Vector2(0, 0)]), 0.8)
	check(is_equal_approx(absf(lane[0].x), 0.8) and is_equal_approx(absf(lane[1].x), 0.8), "맵: 줄(lane)은 길에서 옆으로 정확히 lane 만큼")
	var tiny := { "core": "c", "nodes": { "c": [0, 0], "a": [0, -10], "lost": [5, 5] }, "roads": [{ "from": "a", "to": "c" }],
		"gates": { "ok": { "node": "a" }, "cut": { "node": "lost" } } }
	var small := MapLayout.from_dict(tiny)
	check(small.gates.has("ok") and not small.gates.has("cut"), "맵: 마법진까지 길이 안 이어진 관문은 버림")
	check(not MapLayout.from_dict({ "core": "x" }).is_valid(), "맵: 도로망이 없으면 무효")
	var roads := m.road_polylines()
	m.configure_placement(GameDB.bal("placement", {}))
	for site: Vector2 in m.build_spots(Vector2.ZERO, 6, 4.0, 4.0):
		var nearest := INF
		for path: PackedVector2Array in roads:
			for i: int in path.size() - 1:
				nearest = minf(nearest, site.distance_to(Geometry2D.get_closest_point_to_segment(site, path[i], path[i + 1])))
		check(nearest > m.road_width * 0.5 and nearest <= 4.5 and m.placement_block(site) == MapLayout.Block.OK,
				"맵: 추천 설치 땅 %s 는 길 옆(길 위 아님, 4.5 이내) — %.1f" % [site, nearest])


func _route_length(route: PackedVector2Array) -> float:
	var total := 0.0
	for i: int in route.size() - 1:
		total += route[i].distance_to(route[i + 1])
	return total


func test_map_terrain() -> void:
	var view := MapView.new()
	view._layout = GameDB.map_layout
	var mat := view._terrain_material()
	check(mat != null and mat.get_shader_parameter("has_splat") == true, "바닥: 스플랫 + 지형 세트로 재질 섞기")
	if mat != null:
		var missing := []
		for i: int in MapView.LAYER_SLOTS:
			if mat.get_shader_parameter("layer_%d" % i) == null:
				missing.append(i)
		check(missing.is_empty(), "바닥: 재질 8칸 모두 텍스처 있음 %s" % str(missing))
		var spots := 1 + GameDB.map_layout.circles("fords").size() + 1
		check(mat.get_shader_parameter("stamp_count") == spots, "바닥: 광장·여울·동굴 스탬프 %d개 (%s)" % [spots, mat.get_shader_parameter("stamp_count")])
		check(mat.get_shader_parameter("has_decals") == true, "바닥: 바닥 무늬 아틀라스 연결")
	var lost := MapLayout.from_dict({ "core": "c", "nodes": { "c": [0, 0], "a": [0, -10] }, "roads": [{ "from": "a", "to": "c" }],
		"gates": { "a": { "node": "a" } } }, "no_such_map")
	view._layout = lost
	check(view._terrain_material() == null, "바닥: 스플랫 없는 맵은 null → 도형 바닥으로 대신")
	view.free()


## 이야기 전장마다 실제 행군 경로와 마법진 주변 건설 가능 여부를 확인한다.
func test_stage_maps() -> void:
	var base := GameDB.map_layout
	check(base.map_id == "forest_edge" and GameDB.layout_for_stage("") == base and GameDB.layout_for_stage("missing_stage") == base,
			"이야기 전장: 자유 전투와 없는 스테이지는 기본 맵으로")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4382
	var shapes := {}
	var view := MapView.new()
	var story_ids := GameDB.stage_ids()
	for id: String in story_ids:
		var m := GameDB.layout_for_stage(id)
		var linked := GameDB.stages.has(id) and m != null and m.is_valid() and m.map_id == id
		check(linked, "이야기 전장 %s: 전용 맵 연결" % id)
		if not linked:
			continue
		var core: Vector2 = m.nodes[m.core_node]
		var paths_ok := m.gates.keys().filter(m.outer).size() == 5 and core.is_zero_approx() and m.height_at(core) > MapLayout.WATER_LEVEL
		for wave: Dictionary in GameDB.stage_waves(id):
			paths_ok = paths_ok and m.knows_gate_key(str(wave["gate"]))
		for gate: String in m.gates:
			var path := m.route(gate, rng)
			paths_ok = paths_ok and path.size() >= 2 and path[0].is_equal_approx(m.gate_position(gate)) and path[-1].is_equal_approx(core)
		check(paths_ok, "이야기 전장 %s: 웨이브 관문 해석·관문 5개에서 중앙 마법진까지 연결" % id)
		m.configure_placement(GameDB.bal("placement", {}))
		var sites := 0
		var heal_sites := 0
		for z: int in range(-8, 9):
			for x: int in range(-8, 9):
				if m.placement_block(core + Vector2(x, z)) == MapLayout.Block.OK:
					sites += 1
					if Vector2(x, z).length() <= float(GameDB.towers.heal.range):
						heal_sites += 1
		check(m.placement_block(core) != MapLayout.Block.OK and sites > 0, "이야기 전장 %s: 마법진은 건설 금지·주변은 건설 가능" % id)
		check(heal_sites > 0, "이야기 전장 %s: 회복 타워가 마법진에 닿는 설치 지점" % id)
		var marks := MapLayout.points(m.terrain.get("landmarks", []))
		for at: Vector2 in marks:
			check(m.placement_block(at) != MapLayout.Block.OK, "이야기 전장 %s: 장식물 자리 %s에는 건설 금지" % [id, at])
		_check_stage_crossings(m, core)
		if id.begins_with("pass_"):
			_check_winter_map(m,sites)
			var schedule := GameDB.stage_waves(id)
			check(m.snowbound() and schedule[0].label == "wave.frost_gate"
					and GameDB.waves[0].label == "wave.slimes", "2장 %s: 설원 연출과 관문 배치가 기본 웨이브를 바꾸지 않음" % id)
			if id in ["pass_5", "pass_7", "pass_8", "pass_10"]:
				check(m.bridges().size() == (1 if id in ["pass_5", "pass_7"] else 2), "2장 %s: 설계한 다리 수" % id)
		view._layout = m
		var mat := view._terrain_material()
		check(not marks.is_empty() and mat != null and mat.get_shader_parameter("has_splat") == true,
				"이야기 전장 %s: 장식물 위치·전장 바닥 재질 연결" % id)
		shapes[JSON.stringify([m.road_polylines(), m.river_path(), m.circles("ponds"), m.circles("hills"), m.circles("forests")])] = true
	view.free()
	check(shapes.size() == story_ids.size(), "이야기 전장: 이름과 장식물을 빼고 비교해도 서로 다른 도로·지형 배치 %d개" % shapes.size())
	check(GameDB.map_layout == base, "이야기 전장: 모든 전장 조회 후에도 자유 전투 기본 맵 유지")


func _check_winter_map(m: MapLayout, sites: int) -> void:
	var id := m.map_id
	var surface := MapLayout.PASS_TERRAIN.material_index(m.terrain)
	check(surface == int(id.trim_prefix("pass_"))-1, "2장 %s: 구간별 포장 재질 연결" % id)
	var blocked := MapLayout.PASS_TERRAIN.footprints(m.terrain)
	var free: Array[Vector2] = []
	for area: Vector3 in blocked:
		var p := Vector2(area.x,area.y)
		if m.placement_block(p) == MapLayout.Block.OK:
			free.append(p)
	for ridge: Array in m.terrain.winter.ridges:
		var p := Vector2(ridge[0],ridge[1]).lerp(Vector2(ridge[2],ridge[3]),0.5)
		if m.placement_block(p) == MapLayout.Block.OK or m.ground_height_at(p) < 0.7*float(ridge[5]):
			free.append(p)
	check(not blocked.is_empty() and free.is_empty() and sites>=12,
			"2장 %s: 시설·절벽과 겹치는 건설 자리 %s, 중앙 후보 %d칸" % [id,free,sites])
	if id not in ["pass_2","pass_6"]:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 582
	var branch: Vector2 = m.nodes["shelf" if id == "pass_2" else "ledge"]
	var merge: Vector2 = m.nodes["wall" if id == "pass_2" else "meet"]
	for gate: String in ["north","west"]:
		var split := {}
		var connected := true
		for i: int in 32:
			var path := m.route(gate,rng)
			connected = connected and merge in path and path[-1].is_zero_approx()
			split[branch in path] = true
		check(connected and split.size() == 2, "2장 %s: %s에서 두 길 모두 통과해 재합류" % [id,gate])


func _check_stage_crossings(m: MapLayout, core: Vector2) -> void:
	var nearest := Vector2.INF
	for bridge: Dictionary in m.bridges():
		var at: Vector2 = bridge["center"]
		var dir: Vector2 = bridge["dir"]
		var deck := float(bridge["deck"])
		var clear := m.ground_height_at(at) < MapLayout.WATER_LEVEL and deck > MapLayout.WATER_LEVEL
		for distance: float in [-0.5 * float(bridge["back"]), 0.0, 0.5 * float(bridge["front"])]:
			var p := at + dir * distance
			var rise := m.height_at(p) - deck
			clear = clear and rise > -0.01 and rise < float(bridge.get("arch", 0.0)) + 0.01 and m.placement_block(p) != MapLayout.Block.OK
		check(clear, "이야기 전장 %s: 다리 %s 아래로 물이 흐르고 상판은 보행 가능·건설 금지" % [m.map_id, at])
		if at.distance_to(core) < nearest.length():
			nearest = at - core
	if m.map_id in ["forest_5", "forest_6"]:
		var north := m.map_id == "forest_5"
		check(nearest.is_finite() and absf(nearest.x) <= m.road_width * 0.5 and (nearest.y < 0 if north else nearest.y > 0),
				"이야기 전장 %s: 마법진과 가장 가까운 다리가 %s쪽 길에 있음 (%s)" % [m.map_id, "북" if north else "남", nearest])
	## 교차점만 보면 굽은 길에서 다리 바깥으로 벗어나는 줄을 놓친다. 양 끝 줄도 지형 격자 간격으로 확인한다.
	var wet := PackedVector2Array()
	var spread := float(GameDB.bal("march.lane_spread", 1.0))
	for edge: Dictionary in m.edges:
		var half := m.walk_half(edge) * spread
		for side: float in [-half, 0.0, half]:
			var road := MapLayout.lane_offset(edge["points"], side)
			for i: int in road.size() - 1:
				var steps := maxi(1, ceili(road[i].distance_to(road[i + 1]) / MapLayout.HEIGHT_CELL))
				for j: int in steps:
					var p := road[i].lerp(road[i + 1], float(j) / steps)
					if m.height_at(p) < MapLayout.WATER_LEVEL:
						wet.append(p)
	check(wet.is_empty(), "이야기 전장 %s: 도로 중앙과 양쪽 행군 줄에 잠긴 구간 없음 %s" % [m.map_id, wet])


func test_story_battle_field() -> void:
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "swordsman", "stage_id": "forest_5" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var m := battle._layout
	var running := battle.state == Battle.State.RUNNING and not battle._players.is_empty() and m.map_id == "forest_5"
	check(running, "이야기 전투: 1-5로 출전하면 다리 전장에서 시작")
	if running:
		var hud := battle._hud
		var axis := hud._safe_frame.get_global_rect().get_center().x
		check(not hud.header.circle_row.amount.text.is_empty() and is_equal_approx(hud.header.circle_bar.max_value, battle._circle.max_hp),
				"이야기 전투: 피해를 받기 전부터 마법진의 실제 체력을 표시")
		check(hud.notices.banner.text.begins_with("1-5") and hud.notices.subtitle.text.contains(T.t("wave.slimes"))
				and hud.notices.subtitle.text.contains(T.t("gate.north.name")) and hud.header.minimap._marked.has("north")
				and absf(hud.notices.banner.get_global_rect().get_center().x - axis) < 1.0
				and absf(hud.notices.subtitle.get_global_rect().get_center().x - axis) < 1.0
				and hud.notices.band.get_global_rect().encloses(hud.notices.subtitle.get_global_rect()),
				"이야기 전투: 제목과 첫 관문·웨이브 부제를 가운데 한 띠에 표시")
		var fx := battle._fx
		var hero := battle._players[0]
		var blocked := fx._player_bounds(battle._cam)
		var idx := fx._next_text % fx._texts.size()
		fx._on_monster_hit(hero.global_position, 42.0, true)
		var avoids := fx._text_runs[idx].has("bounds") and not blocked.intersects(fx._text_runs[idx]["bounds"])
		fx._process(0.25)
		check(avoids and not blocked.intersects(fx._text_runs[idx]["bounds"]), "전투 연출: 용사 자리에 뜬 치명타가 커졌다가 올라갈 때도 얼굴과 체력을 피함")
		var monsters := get_tree().get_nodes_in_group("monsters")
		check(battle._players[0]._layout == m and battle._spawner._layout == m and battle._hud.header.minimap._layout == m
				and not monsters.is_empty() and (monsters[0] as Monster)._layout == m,
				"이야기 전투: 용사·첫 웨이브 적·미니맵에 같은 전장 적용")
		var marks := MapLayout.points(m.terrain.get("landmarks", []))
		check(not marks.is_empty() and battle._builder.can_place(marks[0]) == TowerBuilder.Result.BLOCKED,
				"이야기 전투: 타워 건설 판정도 1-5 장식물 위치를 따름")
		var circle := battle._circle
		check(circle._raid_core == null and circle._stone != null and circle._ward != null and not circle.passage_open()
				and Vector2(hero.position.x, hero.position.z).is_equal_approx(Battle.PLAYER_SPAWN_OFFSET),
				"수호석: 광장 중앙에 생명나무와 결계가 보이고 용사는 그 옆에서 시작")
		var tree_mesh := (circle.get_node("GuardianStone") as MeshInstance3D).mesh
		var back := tree_mesh.surface_get_material(1) as ShaderMaterial
		var front := tree_mesh.surface_get_material(2) as ShaderMaterial
		check(tree_mesh.get_surface_count() == 3 and tree_mesh.surface_get_material(0) == circle._stone
				and back.render_priority < circle._stone.render_priority and front.render_priority > circle._stone.render_priority
				and front.render_priority < circle._ward.render_priority, "세계수: 뒷잎·줄기·앞가지·결계가 순서대로 겹침")
		var gem := fx._stone_bounds(battle._cam)
		var gem_text := fx._next_text % fx._texts.size()
		fx._on_monster_hit(circle.global_position, 33.0, true)
		check(gem.has_area() and not gem.intersects(blocked) and fx._text_runs[gem_text].has("bounds")
				and not gem.intersects(fx._text_runs[gem_text]["bounds"]), "수호석: 시작 위치에서 용사와 치명타 숫자가 수정을 가리지 않음")
		battle.set_process(false)
		circle.set_charge(59.99 / 300.0)
		check(circle._lit_rings == 0, "수호석: 1분 전에는 첫 고리가 켜지지 않음")
		for minute: int in range(1, 5):
			circle.set_charge(minute / 5.0)
			check(circle._lit_rings == minute and not circle.passage_open(), "수호석: %d분에 고리 %d개, 귀환길은 닫힘" % [minute, minute])
		check(circle._seal != null, "이야기 전투: 마법진에 전장용 문양 적용")
		if circle._seal != null:
			var safe: Color = circle._seal.get_shader_parameter("magic")
			circle.take_damage(circle.max_hp * 0.85)
			await get_tree().process_frame
			var low: Color = circle._seal.get_shader_parameter("magic")
			var leaf_state: Vector3 = front.get_shader_parameter("life")
			check(leaf_state == back.get_shader_parameter("life") and is_equal_approx(leaf_state.x, 0.15)
					and is_equal_approx(leaf_state.y, 0.8) and leaf_state.z > 0.0, "세계수: 피격 시 앞뒤 잎과 수호석의 체력·충전 동기화")
			check(is_equal_approx(circle._seal.get_shader_parameter("health"), 0.15) and low.r > low.b and low != safe,
					"이야기 전투: 마법진 체력 15%일 때 테두리도 15%로 줄고 붉게 빛남")
			circle.heal(circle.max_hp)
			await get_tree().process_frame
			check(is_equal_approx(circle._seal.get_shader_parameter("health"), 1.0) and circle._seal.get_shader_parameter("magic") == safe,
					"이야기 전투: 마법진을 전부 회복하면 빛과 테두리도 복원")
			leaf_state = front.get_shader_parameter("life")
			check(leaf_state == back.get_shader_parameter("life") and is_equal_approx(leaf_state.x, 1.0)
					and leaf_state.z < 0.0, "세계수: 회복 시 앞뒤 잎의 생기 복원")
		check(circle._lit_rings == 4 and is_equal_approx(circle._stone.get_shader_parameter("health"), 1.0),
				"수호석: 피격·회복은 고리 진행에 영향을 주지 않음")
		circle.set_charge(1.0)
		check(circle._lit_rings == 5 and circle.passage_open(), "수호석: 5분에 귀환길 열림")
		Events.circle_destroyed.disconnect(battle._on_circle_destroyed)
		circle.set_charge(0.8)
		circle.take_damage(circle.max_hp)
		circle.heal(circle.max_hp)
		circle.set_charge(1.0)
		check(not circle.passage_open() and is_zero_approx(circle.hp) and not circle.is_targetable(),
				"수호석: 파괴 후에는 결계 완성과 회복 모두 불가")
	battle.queue_free()
	await get_tree().process_frame


## 성능 예산 (docs/PERFORMANCE.md): 필살기처럼 한 프레임에 수십 마리가 맞거나 쓰러져도 글자 · 파편 · 설치 칸 갱신은 한도 안에서만,
## 몬스터 그림은 전투 시작 때 미리 읽혀 처음 나올 때 멈칫하지 않는다. 시간 대신 일의 개수로 본다 (CI 의 시간은 흔들린다).
## 바닥 조각 (GroundMesh): 이웃 조각의 경계 꼭짓점 법선이 같고(빛이 끊기지 않음), 한 판으로 만들던 법선과 거의 같으며,
## 언덕 · 스탬프가 없는 조각만 그 부분을 뺀 셰이더를 쓴다 (언덕이 있는 맵 forest_7 의 높은 곳 · 낮은 곳)
## 스테이지마다의 장면: 모든 판에 이야기가 적혀 있고, 적힌 이름이 다 있으며, 숲과 풀의 자리는 하나도 옮기지 않고 빈터에만 놓인다
func test_stage_stories() -> void:
	const SCENES := preload("res://game/battle/stage_scenes.gd")
	var book := SCENES.book()
	var scenes: Dictionary = book["scenes"]
	for id: String in scenes:
		var strange := (scenes[id] as Array).filter(func(item: Array) -> bool: return str(item[0]) != "fire" and not SCENES.PIECES.has(str(item[0])))
		check(strange.is_empty(), "장면 '%s': 물건 이름이 모두 있다 %s" % [id, strange])
	for id: String in GameDB.stages:
		var tell: Array = SCENES.story(id).get("tell", [])
		check(not tell.is_empty() and tell.all(func(name_: String) -> bool: return scenes.has(name_)), "이야기 '%s': 놓을 장면이 적혀 있다 %s" % [id, tell])
		check(GameDB.layout_for_stage(id).snowbound() == id.begins_with("pass_"), "이야기 '%s': 설원에만 눈이 덮인다" % id)
	for id: String in ["forest_6", "pass_7"]:
		var layout := GameDB.layout_for_stage(id)
		var plain := MapView.new()
		SCENES._book = { "stages": {} }
		plain.build(layout)
		SCENES._book = book
		var told := MapView.new()
		told.build(layout)
		var moved := 0
		for key: Vector2i in plain._instances:
			moved += int(plain._instances[key] != told._instances.get(key))
		var things := 0
		var astray := 0
		for key: Vector2i in told._instances:
			if key.x >= SCENES.BIG:
				for spot: Transform3D in told._instances[key]:
					var at := Vector2(spot.origin.x, spot.origin.z)
					things += 1
					astray += int(told._is_blocked(at) or at.length() < 5.0)
		check(moved == 0, "이야기 '%s': 숲과 풀의 자리는 그대로다 (달라진 묶음 %d)" % [id, moved])
		check(things >= 40 and astray == 0, "이야기 '%s': 물건 %d개가 모두 빈터에 선다 (길 · 물 위 %d)" % [id, things, astray])
		plain.free()
		told.free()


## 골렘의 발자국: 길을 따라 좌우로 번갈아 이어지고 수호석 앞에서 끊긴다
func test_giant_steps() -> void:
	const STEPS := preload("res://game/battle/giant_steps.gd")
	var path := PackedVector2Array([Vector2(0.0, -60.0), Vector2(0.0, -30.0), Vector2(0.0, 0.0)])
	var spots := STEPS.tracks(path)
	var sides := {}
	for i: int in spots.size():
		sides[signf(spots[i].x) * (1.0 if i % 2 == 0 else -1.0)] = true
	check(spots.size() == 15 and sides.size() == 1, "발자국: %d걸음이 좌우로 번갈아 이어진다" % spots.size())
	check(Vector2(spots.back().x, spots.back().y).length() >= STEPS.STOP, "발자국: 수호석 앞에서 끊긴다")


func test_ground_chunks() -> void:
	var layout := GameDB.layout_for_stage("forest_7")
	var holder := Node3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = load(GroundMesh.SHADER_PATH) as Shader
	mat.set_shader_parameter("stamps", PackedVector4Array([Vector4(3.0, 2.0, 3.0, 0.0)]))
	mat.set_shader_parameter("stamp_count", 1)
	var rect := Rect2(-30.0, -30.0, 60.0, 60.0)
	var ground := GroundMesh.new(layout)
	ground.add(rect, mat, 0.5)
	ground.finish(holder)
	var normals := {}
	var seam_gap := 0.0
	var defines := {}
	for mi: MeshInstance3D in holder.get_children():
		var arrays := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i: int in verts.size():
			var key := Vector2i(roundi(verts[i].x * 4.0), roundi(verts[i].z * 4.0))
			if normals.has(key):
				seam_gap = maxf(seam_gap, rad_to_deg((normals[key] as Vector3).angle_to(ns[i])))
			normals[key] = ns[i]
		defines[(mi.material_override as ShaderMaterial).shader.code.substr(0, 80)] = true
	check(seam_gap < 0.01, "바닥 조각: 이웃 조각 경계의 법선이 같음 (최대 %.3f도)" % seam_gap)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 120
	for iz: int in n + 1:
		for ix: int in n + 1:
			var p := rect.position + rect.size * Vector2(float(ix) / n, float(iz) / n)
			st.add_vertex(Vector3(p.x, layout.ground_height_at(p) - GroundMesh.SINK, p.y))
	for iz: int in n:
		for ix: int in n:
			var a := iz * (n + 1) + ix
			for k: int in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(k)
	st.generate_normals()
	var old := st.commit_to_arrays()
	var worst := 0.0
	var old_v: PackedVector3Array = old[Mesh.ARRAY_VERTEX]
	var old_n: PackedVector3Array = old[Mesh.ARRAY_NORMAL]
	for i: int in old_v.size():
		var key := Vector2i(roundi(old_v[i].x * 4.0), roundi(old_v[i].z * 4.0))
		if normals.has(key) and absf(old_v[i].x) < 29.0 and absf(old_v[i].z) < 29.0:
			worst = maxf(worst, rad_to_deg((normals[key] as Vector3).angle_to(old_n[i])))
	check(worst < 3.0, "바닥 조각: 한 판으로 만들던 법선과 거의 같음 (최대 %.2f도)" % worst)
	check(defines.size() >= 2 and holder.get_child_count() == defines.size(), "바닥 조각: 조각마다 필요한 부분만 넣은 셰이더 사본을 쓰고, 사본마다 메시 하나 (%d가지 · 노드 %d)" % [defines.size(), holder.get_child_count()])
	holder.free()


## 바닥 셰이더는 폰에서 전투 그래픽 칩 시간의 대부분이다 (docs/PERFORMANCE.md §4, S20+ 에서 한 가지씩 재 봄).
## 재서 이득이 확인된 것(셰이더 안 조명 · 노이즈 격자 텍스처)이 빠지지 않게 하고, 셰이더 안 조명이 받는 장면 값이 있는지 본다.
func test_ground_gpu_rules() -> void:
	var code := ""
	for line: String in FileAccess.get_file_as_string("res://game/battle/ground.gdshader").split("\n"):
		code += line.get_slice("//", 0) + "\n"
	var body := code.substr(code.find("void fragment()"))
	check(code.contains("unshaded") and body.contains("scene_light("), "바닥 셰이더: Godot 조명 대신 셰이더 안 조명 (폰에서 약 3ms)")
	check(code.contains("noise_lattice") and not code.contains("corner(i + vec2(1.0, 0.0))"), "바닥 셰이더: 노이즈는 격자 텍스처 한 번 읽기 (해시 네 번 섞기 아님)")
	for g: String in ["scene_sun_dir", "scene_sun_light", "scene_ambient"]:
		check(ProjectSettings.has_setting("shader_globals/" + g), "전역 셰이더 값 %s 이 project.godot 에 있음" % g)
	var tex := NoiseLattice.texture()
	check(tex.get_width() == NoiseLattice.SIZE and tex.get_format() == Image.FORMAT_RH, "노이즈 격자: %d칸 · 반정밀" % NoiseLattice.SIZE)


## 가림 연출 규칙 중 숫자로 지킬 수 있는 것 (화면으로 재는 것은 tools/verify/occlusion_sweep: 깜빡임 · 사라짐 · 뒤 느낌)
func test_occlusion_rules() -> void:
	var reveal := FileAccess.get_file_as_string("res://game/entities/hero_reveal.gdshaderinc")
	var open := float(reveal.get_slice("#define HERO_VEIL_OPEN ", 1).get_slice("\n", 0))
	var margin := float((GameDB.bal("visual.hero_reveal", {}) as Dictionary).get("margin", 1.0))
	check(reveal.contains("#define HERO_VEIL_OPEN ") and margin + open <= 0.0,
			"가림: 투시 창이 용사가 물체 깊이를 넘기 전에 다 열림 (margin %.2f + 여는 거리 %.2f ≤ 0) — 늦으면 나무를 지날 때마다 용사가 깜빡 사라졌다" % [margin, open])
	var hero_lo := HeroRig.BODY_PRIORITY + roundi(EquipPose.LAYER_GLOW * HeroRig.LAYER_STEPS) - 1
	var hero_hi := HeroRig.BODY_PRIORITY + roundi(EquipPose.LAYER_FRONT * HeroRig.LAYER_STEPS)
	check(Visuals.HERO_UNDER_PRIORITY < hero_lo and Visuals.HERO_VEIL_PRIORITY > hero_hi,
			"가림: 그리기 순서 아래 그리기 %d < 용사 겹 %d~%d < 덮개 %d" % [Visuals.HERO_UNDER_PRIORITY, hero_lo, hero_hi, Visuals.HERO_VEIL_PRIORITY])
	var modes := {}
	for path: String in ["res://game/battle/guardian_stone.gdshader", "res://game/battle/guardian_stone_veil.gdshader", "res://game/battle/prop_billboard_under.gdshader",
			"res://game/entities/tower_body_under.gdshader"]:
		modes[path.get_file()] = FileAccess.get_file_as_string(path).get_slice("render_mode", 1).get_slice(";", 0).strip_edges()
	check(modes["guardian_stone.gdshader"] == modes["guardian_stone_veil.gdshader"] and str(modes["guardian_stone.gdshader"]).contains("blend_mix"),
			"가림: 수호 나무 두 번 그리기가 같은 섞기 (방식이 다르면 용사가 오갈 때 잎 모양이 번갈아 바뀌었다)")
	check(str(modes["prop_billboard_under.gdshader"]).contains("depth_draw_always") and str(modes["tower_body_under.gdshader"]).contains("depth_draw_always"),
			"가림: 숲 소품 · 타워 아래 그리기가 깊이를 씀 (겹친 두 그루 · 타워가 섞이지 않게)")


## 타워가 어디서 보아도 사라지지 않게 (화면으로 재는 것은 tools/verify/tower_sweep):
## 특별 타워의 부품도 깊이를 쓰는 타워 재질 사슬로 그리고, 본 그리기가 비우는 창은 아래 그리기 · 덮개가 켜지는 창과 같아야 한다
func test_tower_layers_keep_depth() -> void:
	var tree := Vector4(0.0, 0.0, 0.0, 1.0)
	for canopy: Vector4 in [Vector4.ZERO, tree]:
		var art := TowerArt.new()
		add_child(art)
		var built := art.build(GameDB.hero_towers["guardian"], 3.8, canopy)
		var good := built and art._layers.size() == TowerArt.LAYERS.size()
		var veils: Array[int] = []
		for slot: String in TowerArt.LAYERS:
			var part := (art._layers[slot] as Sprite3D).material_override as ShaderMaterial
			var under := part.next_pass as ShaderMaterial if part != null else null
			var veil := under.next_pass as ShaderMaterial if under != null else null
			if veil == null:
				good = false
				continue
			for mat: ShaderMaterial in [part, under, veil]:
				var mode := mat.shader.code.get_slice("render_mode", 1).get_slice(";", 0)
				good = good and mode.contains("depth_draw_always") and mat.get_shader_parameter("sprite_tex") == (art._layers[slot] as Sprite3D).texture
			good = good and (part.render_priority < Visuals.GROVE_BACK_PRIORITY) == (canopy != Vector4.ZERO) and veil.render_priority > HeroRig.BODY_PRIORITY
			veils.append(veil.render_priority)
		var front_first := veils.duplicate()
		front_first.sort()
		front_first.reverse()
		check(good, "특별 타워(%s): 부품 다섯 장이 깊이를 쓰는 재질 사슬 — 안 쓰면 앞에 세워도 나무 · 바위가 덮는다" % ("나무 뒤" if canopy != Vector4.ZERO else "보통"))
		check(veils == front_first and veils.size() == TowerArt.LAYERS.size(), "특별 타워: 덮개는 앞 부품부터 (뒤에 선 용사 위에 한 겹만)")
		var frame := (art._layers["weapon"] as Sprite3D).texture
		art.aim(Vector3.FORWARD)
		var weapon := art._layers["weapon"] as Sprite3D
		check(weapon.texture != frame and (weapon.material_override as ShaderMaterial).get_shader_parameter("sprite_tex") == weapon.texture,
				"특별 타워: 무기 방향이 바뀌면 재질의 그림도 바뀜")
		art.queue_free()
	var body := FileAccess.get_file_as_string("res://game/entities/tower_body.gdshaderinc")
	var gate := body.get_slice("#if defined(VEIL) || defined(UNDER)", 1).get_slice("#endif", 0)
	check(gate.contains("if (veil_near < 0.5)") and body.contains("float veil = veil_near > 0.5 ? hero_veil_d(drawn, veil_hero) : 2.0;") and not body.contains("veil = min("),
			"타워 투시: 본 그리기가 비우는 창 = 아래 그리기 · 덮개가 채우는 창 (용 창은 비우지 않고 옅게만 — 비우면 용사가 멀 때 용 앞의 타워가 사라졌다)")


## 타워를 지으면 앞을 가리던 숲이 비키고(뒤의 나무는 그대로), 큰 명소에 묻히는 자리에는 짓지 못한다 (docs/DESIGN_TOWER_CRAFT.md 「숲과 타워」)
func test_minimap_pictures() -> void:
	var baked: Dictionary = JsonIO.read(Minimap.BAKED)["data"]
	for id: String in Minimap.painted_maps():
		check(ResourceLoader.exists(Minimap.PICTURES % id), "미니맵 %s: 손그림 바탕이 있다 (3장 = tools/art/court_minimap.py)" % id)
		check(str(baked.get(id, "")) == Minimap.fingerprint(id), "미니맵 %s: 전장을 고친 뒤 다시 그렸다" % id)


func test_tower_behind_house() -> void:
	for id: String in ["isle_5", "isle_10"]:
		var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate()
		battle.enter({ "stage_id": id, "class_id": GameDB.classes.keys()[0] })
		add_child(battle)
		await get_tree().process_frame
		await get_tree().process_frame
		var spots := battle._layout.build_spots(Vector2.ZERO, 200, 1.4, 60.0)
		var open := spots.filter(func(p: Vector2) -> bool: return battle._clearing.block(p) == MapLayout.Block.OK)
		var shut := spots.filter(func(p: Vector2) -> bool: return battle._clearing.block(p) == MapLayout.Block.HOUSE)
		check(not shut.is_empty() and shut.size() + open.size() == spots.size(), "집과 타워 %s: 집 뒤에 묻히는 자리 %d곳은 짓지 못한다" % [id, shut.size()])
		check(open.size() >= 60, "집과 타워 %s: 그래도 지을 자리가 넉넉하다 (%d곳)" % [id, open.size()])
		battle.queue_free()
		await get_tree().process_frame


func test_tower_clearing() -> void:
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "stage_id": "forest_8", "class_id": GameDB.classes.keys()[0] })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	battle._wallet.add(100000)
	var clearing := battle._clearing
	clearing._gather()
	var before := clearing._woods.map(func(wood: Dictionary) -> Array: return (wood.at as Array).duplicate())
	var shades := clearing._shade_spots.duplicate()
	check(before.size() >= 4 and shades.size() > 50, "숲과 타워: 심은 소품과 그림자의 자리를 안다 (%d묶음 · 그림자 %d)" % [before.size(), shades.size()])
	var towers: Array[Tower] = []
	for site: Vector2 in battle._layout.build_spots(Vector2(-6.0, 4.0), 60, 2.6, 60.0):
		if battle._builder.can_place(site) != TowerBuilder.Result.OK:
			continue
		battle._players[0].global_position = Vector3(site.x, battle._layout.height_at(site), site.y)
		if battle.request_build("guardian"):
			towers.append(battle._towers.back())
	var covering := 0
	var changed := 0
	var needless := 0
	for w: int in clearing._woods.size():
		var wood: Dictionary = clearing._woods[w]
		for i: int in (wood.at as Array).size():
			var now: Transform3D = wood.at[i]
			var was: Transform3D = before[w][i]
			var hid := towers.any(func(tower: Tower) -> bool: return clearing._share_left(was, wood.size, tower.global_position, tower._top) < 1.0)
			covering += int(towers.any(func(tower: Tower) -> bool: return clearing._share_left(now, wood.size, tower.global_position, tower._top) < 0.999))
			changed += int(now != was)
			needless += int(now != was and not hid)
	check(towers.size() > 20 and changed > 10, "숲과 타워: 타워 %d채가 가리던 소품 %d개를 비켜 세움" % [towers.size(), changed])
	check(covering == 0 and needless == 0, "숲과 타워: 다 지은 뒤 앞을 가리는 소품 %d개 · 까닭 없이 줄어든 소품 %d개" % [covering, needless])
	var dimmed := 0
	for i: int in shades.size():
		dimmed += int(clearing._shade_spots[i] != shades[i])
	check(dimmed >= changed * 0.9, "숲과 타워: 작아진 소품의 그림자도 같이 작아짐 (%d / %d)" % [dimmed, changed])
	clearing.hides(Vector2.ZERO)
	var mark: Dictionary = clearing._marks[0]
	var foot: Vector3 = mark.foot
	var behind := Vector2(foot.x, foot.z - 2.2)
	check(clearing.hides(behind) and clearing.block(behind) != MapLayout.Block.OK, "숲과 타워: 고목 바로 뒤에는 짓지 못한다")
	check(not clearing.hides(Vector2(foot.x, foot.z + 2.2)), "숲과 타워: 고목 앞에는 지을 수 있다")
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


## 3장의 석축: 같은 높이로 겹친 윗면은 걸을 때 번갈아 비쳐 반짝거리고, 벽이 길에 들어서거나 앞면 위에 윗돌이 없으면 길이 막히고 빈틈이 보인다
func test_masonry() -> void:
	for id: String in GameDB.stage_ids():
		var layout := GameDB.layout_for_stage(id)
		if layout.court == null:
			continue
		var holder := Node3D.new()
		(load("res://game/battle/stonework.gd") as GDScript).new().build(holder, layout)
		var mesh := (holder.find_child("Stonework", true, false) as MeshInstance3D).mesh
		var twins := _twin_faces(mesh)
		check(twins.is_empty(), "석축 %s: 같은 높이로 겹쳐 반짝이는 윗면 없음 (%d곳 %s)" % [id, twins.size(), twins.slice(0, 4)])
		var spans := layout.bridges()
		var doubled := 0
		for i: int in spans.size():
			for j: int in range(i + 1, spans.size()):
				doubled += int((spans[i]["center"] as Vector2).distance_to(spans[j]["center"]) < float(spans[i]["front"]) + float(spans[j]["front"]))
		check(doubled == 0, "석축 %s: 다리 하나가 두 토막으로 겹치지 않음 (겹친 쌍 %d)" % [id, doubled])
		var stuck := 0
		for span: Dictionary in spans:
			var dir: Vector2 = span["dir"]
			var far := float(span["front"]) + 1.0
			var at: Vector2 = span["center"] - dir * far
			for step: int in ceili(far * 2.0 / 0.2):
				at = layout.court.walk(at, at + dir * 0.2)
			stuck += int(at.distance_to(span["center"] + dir * far) > 1.0)
		check(stuck == 0, "석축 %s: 다리마다 끝에서 끝까지 걸어서 건넌다 (막힌 다리 %d / %d)" % [id, stuck, spans.size()])
		var roads := layout.road_polylines()
		var half := layout.road_width * layout.side_scale * 0.5
		var tight := PackedVector2Array()
		for wall: Dictionary in layout.court.walls:
			var line := layout.court._dense(wall["path"], 0.5)
			for p: Vector2 in line:
				for road: PackedVector2Array in roads:
					for i: int in road.size() - 1:
						if p.distance_to(Geometry2D.get_closest_point_to_segment(p, road[i], road[i + 1])) < half + float(wall["wide"]) * 0.5 + 0.3 and p.length() > float(layout.terrain["plaza"][2]):
							tight.append(p)
		check(tight.is_empty(), "석축 %s: 벽이 길에 들어서지 않음 (%d곳 %s)" % [id, tight.size(), tight.slice(0, 4)])
		var bare := PackedVector2Array()
		for mass: Dictionary in layout.court.list("masses"):
			for raw: Array in mass["rings"]:
				var ring := MapLayout.points(raw)
				ring.append(ring[0])
				for p: Vector2 in layout.court._dense(ring, 1.0):
					var topped := layout.court.walls.any(func(wall: Dictionary) -> bool: return _reach_of(p, wall["path"]) < float(wall["wide"]) * 0.5 + 0.12)
					if not topped and not layout.court.list("posts").any(func(post: Array) -> bool: return maxf(absf(p.x - float(post[0])), absf(p.y - float(post[1]))) < float(post[2]) * 0.5 + 0.1):
						bare.append(p)
		check(bare.is_empty(), "석축 %s: 벽의 앞면마다 윗돌이 덮여 빈틈 없음 (%d곳 %s)" % [id, bare.size(), bare.slice(0, 4)])
		holder.free()


func _reach_of(p: Vector2, path: PackedVector2Array) -> float:
	var near := INF
	for i: int in path.size() - 1:
		near = minf(near, p.distance_to(Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1])))
	return near


## 눕힌 네모끼리 높이가 같은데 넓이가 겹치는 곳
func _twin_faces(mesh: ArrayMesh) -> PackedVector2Array:
	var cells := {}
	var out := PackedVector2Array()
	for s: int in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i: int in range(0, order.size(), 3):
			var a := at[order[i]]
			var b := at[order[i + 1]]
			var c := at[order[i + 2]]
			if maxf(a.y, maxf(b.y, c.y)) - minf(a.y, minf(b.y, c.y)) > 0.002:
				continue
			var tri := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
			var middle := (tri[0] + tri[1] + tri[2]) / 3.0
			var box := Rect2(tri[0], Vector2.ZERO).expand(tri[1]).expand(tri[2])
			if box.size.x > 24.0 or box.size.y > 24.0:
				continue
			var met := {}
			for x: int in range(floori(box.position.x / 4.0), floori(box.end.x / 4.0) + 1):
				for z: int in range(floori(box.position.y / 4.0), floori(box.end.y / 4.0) + 1):
					var key := Vector3i(x, roundi(a.y * 250.0), z)
					for other: PackedVector2Array in cells.get(key, []):
						if met.has(other[0] + other[1] * 3.0 + other[2] * 7.0):
							continue
						met[other[0] + other[1] * 3.0 + other[2] * 7.0] = true
						for piece: PackedVector2Array in Geometry2D.intersect_polygons(tri, other):
							if absf(_area_of(piece)) > 0.03:
								out.append(middle)
					cells.get_or_add(key, []).append(tri)
	return out


func _area_of(ring: PackedVector2Array) -> float:
	var sum := 0.0
	for i: int in ring.size():
		sum += ring[i].cross(ring[(i + 1) % ring.size()])
	return sum * 0.5


## 이야기 지도는 어떤 모양의 화면에서도 액자를 꽉 채우고, 깃발과 용사는 액자 안에 있다 (긴 폰에서 아래에 검은 띠가 남았다)
func test_story_map_fills_frame() -> void:
	var screen := SubViewport.new()
	screen.size = Vector2i(720, 1280)
	add_child(screen)
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": "battle" })
	screen.add_child(lobby)
	var wrong := PackedStringArray()
	for shape: Vector2i in [Vector2i(720, 960), Vector2i(720, 1280), Vector2i(720, 1600), Vector2i(720, 1680), Vector2i(2276, 1280)]:
		screen.size = shape
		for i: int in 8:
			await get_tree().process_frame
		var map := lobby._battle_page.stage_map
		var frame := map.scroll.size
		if map._map_rect.size.y < frame.y - 1.0 or map._map_rect.size.x < frame.x - 1.0:
			wrong.append("%s 지도 %s < 액자 %s" % [shape, map._map_rect.size, frame])
		var stand := map._hero.position.x + map._hero.size.x * 0.5
		var body := map._hero.size.x * StageMap.HERO_BODY - 0.5
		if stand < body or stand > map.size.x - body:
			wrong.append("%s 용사가 액자에 잘림 %.0f" % [shape, stand])
		for id: String in map._buttons:
			var flag: Button = map._buttons[id]
			if flag.position.x < 0.0 or flag.position.x + flag.size.x > map.size.x:
				wrong.append("%s 깃발 %s 가 액자 밖" % [shape, id])
	check(wrong.is_empty(), "이야기 지도: 어떤 화면에서도 액자를 꽉 채운다 %s" % [wrong])
	screen.queue_free()
	await get_tree().process_frame
