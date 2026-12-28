## 무한 모드 「긴 밤」의 규칙 (docs/DESIGN_ENDLESS.md): 세 장의 서른다섯 종이 모두 나오는지 · 고리마다 단단해지는지 · 전용 전장 · 시공의 틈 · 적응 · 변이.
## 판 돌리기 · 기록 · 결과 화면은 modes.gd test_endless 가 본다.
extends "res://tests/suite.gd"

const WEEKS := 60


func test_everyone_appears() -> void:
	var known := {}
	for id: String in GameDB.monsters:
		known[id] = true
	for kin: String in GameDB.frost_foes:
		known[GameDB.FROST.KIN + kin] = true
	var seen := {}
	for ring: int in range(1, EndlessPlan.FACE_RINGS + 1):
		for e: Dictionary in EndlessPlan.entries(ring):
			seen[str(e["monster"])] = ring if not seen.has(str(e["monster"])) else seen[str(e["monster"])]
	var missing := known.keys().filter(func(id: String) -> bool: return not seen.has(id))
	check(known.size() == 35 and missing.is_empty(), "긴 밤: 세 장의 서른다섯 종이 틈이 없어도 모두 나온다 (빠진 종 %s)" % str(missing))
	var early := seen.values().filter(func(ring: int) -> bool: return ring <= 10).size()
	check(early >= 24, "긴 밤: 열 고리 안에 스물네 종 이상을 만난다 (%d종)" % early)
	var court := seen.keys().filter(func(id: String) -> bool: return id.trim_prefix(GameDB.FROST.KIN) in GameDB.FROST.COURT and int(seen[id]) <= 9)
	check(court.size() >= 9, "긴 밤: 보통 사람의 밤이 끝나는 고리(7 ~ 11) 전에 성의 군대를 만난다 (고리 9 까지 %d종 %s)" % [court.size(), court])
	var strange := known.keys().filter(func(id: String) -> bool:
		var def := GameDB.foe_def("", id)
		return SpriteVisual.frames_of(GameDB.FROST.sprite("", id)).is_empty() or def.is_empty() or str(def["element"]) == "" or T.foe("", id) == id)
	check(strange.is_empty(), "긴 밤: 종마다 그림 · 수치 · 속성 · 이름이 전장 없이도 나온다 %s" % str(strange))
	check(GameDB.foe_def("", "frost/yeti") == GameDB.foe_def("pass_7", "orc_elite") and T.foe("", "frost/yeti") == T.foe("pass_7", "orc_elite")
			and GameDB.FROST.look("", "frost/slime") == GameDB.FROST.look("pass_1", "slime"), "긴 밤: 이름으로 부른 설원의 종은 이야기의 그 마물과 같다")


func test_harder_every_ring() -> void:
	var worse := []
	var before := 0.0
	for ring: int in range(1, 41):
		var body := EndlessPlan.hp_mul(ring) / NightWard.soak(EndlessPlan.armor(ring))
		if body <= before or EndlessPlan.damage_mul(ring) < EndlessPlan.damage_mul(maxi(1, ring - 1)) or EndlessPlan.rate_mul(ring) < EndlessPlan.rate_mul(maxi(1, ring - 1)):
			worse.append(ring)
		before = body
	check(worse.is_empty() and EndlessPlan.armor(1) == 0.0 and EndlessPlan.armor(10) > EndlessPlan.armor(5), "긴 밤: 고리가 켜질 때마다 체력 · 방어력이 오르고 공격 · 빠르기는 줄지 않는다 %s" % str(worse))
	check(is_equal_approx(NightWard.soak(0.0), 1.0) and is_equal_approx(NightWard.soak(100.0), 0.5) and is_equal_approx(NightWard.soak(300.0), 0.25), "긴 밤: 방어력 100 이면 피해가 반, 300 이면 1/4")
	check(NightWard.armor_of(10, "plate") > NightWard.armor_of(10, "soft") and NightWard.armor_of(10, "air") > 0.0, "긴 밤: 단단한 몸일수록 방어력이 더 오른다")


func test_rift_plan() -> void:
	var first := int(GameDB.bal("endless.rift.first_ring", 0))
	var every := int(GameDB.bal("endless.rift.every", 1))
	var twin := int(GameDB.bal("endless.rift.twin_ring", 0))
	var orders := {}
	var bad := []
	for week: int in WEEKS:
		var met := {}
		var order := ""
		for k: int in GameDB.endless_rifts.size():
			var plan := EndlessPlan.rifts(first + every * k, week, EndlessPlan.SLOTS)
			if plan.is_empty():
				bad.append("%d주 %d번째 없음" % [week, k])
				continue
			met[plan[0]["world"]["id"]] = true
			order += str(plan[0]["world"]["id"]) + str(plan[0]["slot"])
		if met.size() != GameDB.endless_rifts.size():
			bad.append("%d주 시대가 겹침" % week)
		if EndlessPlan.rifts(first, week, EndlessPlan.SLOTS) != EndlessPlan.rifts(first, week, EndlessPlan.SLOTS):
			bad.append("%d주 순서가 흔들림" % week)
		for ring: int in range(twin, twin + 12):
			var pair := EndlessPlan.rifts(ring, week, EndlessPlan.SLOTS)
			if pair.size() == 2 and (pair[0]["world"] == pair[1]["world"] or pair[0]["slot"] == pair[1]["slot"]):
				bad.append("%d주 고리 %d 의 두 틈이 같음" % [week, ring])
		orders[order] = true
	check(bad.is_empty() and orders.size() > WEEKS / 3, "시공의 틈: 다섯 번 안에 다섯 시대를 모두 만나고, 한 주에는 늘 같은 순서, 주마다 다름 (%d가지) %s" % [orders.size(), str(bad.slice(0, 3))])
	check(EndlessPlan.rifts(first - 1, 3, 5).is_empty() and EndlessPlan.rifts(first + 1, 3, 5).size() == (1 if every == 1 else 0)
			and EndlessPlan.rifts(first, 3, 0).is_empty(), "시공의 틈: 정한 고리에만, 봉인 자리가 없는 맵에서는 열리지 않는다")
	check(EndlessPlan.week_of(0.0) == 0 and EndlessPlan.week_of(4.0 * 86400.0 - 1.0) == 0 and EndlessPlan.week_of(4.0 * 86400.0) == 1, "긴 밤: 한 주는 월요일에 바뀐다")


func test_night_map() -> void:
	var m := GameDB.layout_for_endless()
	check(m.map_id == str(GameDB.bal("endless.map", "")) and m != GameDB.map_layout and m.common_gate_ids().size() == 5 and m.rift_ids().size() == EndlessPlan.SLOTS,
			"긴 밤 전장: 이야기와 다른 전용 맵, 관문 다섯과 봉인 자리 다섯")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var broken := []
	var core: Vector2 = m.nodes[m.core_node]
	for gate: String in m.gates:
		for n: int in 12:
			var path := m.march(gate, rng, rng.randf_range(-0.9, 0.9))
			if path.size() < 2 or path[-1].distance_to(core) > 5.0:
				broken.append(gate)
				break
		if not T.has("gate.%s.name" % m.gate_text(gate)):
			broken.append(gate + " 이름")
	check(broken.is_empty(), "긴 밤 전장: 관문과 틈마다 수호석까지 길이 이어지고 이름이 있다 %s" % str(broken))
	for row: Dictionary in GameDB.endless_waves:
		if not m.knows_gate_key(str(row["gate"])) or bool((m.gates.get(str(row["gate"]), {}) as Dictionary).get("rift", false)):
			broken.append(row["gate"])
	check(broken.is_empty(), "긴 밤 전장: 시간표의 관문이 모두 있고 보통 무리는 틈에서 나오지 않는다 %s" % str(broken))
	m.configure_placement(GameDB.bal("placement", {}))
	var near := []
	for id: String in m.rift_ids():
		var at := m.gate_position(id)
		var sites := 0
		for z: int in range(-7, 8):
			for x: int in range(-7, 8):
				sites += int(m.placement_block(at + Vector2(x, z)) == MapLayout.Block.OK)
		near.append(sites)
	check(near.min() >= 20, "긴 밤 전장: 틈마다 둘레에 타워를 지을 자리가 있다 (가장 적은 곳 %d칸)" % near.min())
	var view := MapView.new()
	view._layout = m
	check(view._terrain_material() != null and m.dial_radius.x > 5.0, "긴 밤 전장: 바닥이 구워져 있고 시계판의 반지름이 있다")
	view.free()


## 한밤의 전쟁터: 그림이 모두 있고, 구덩이 · 불은 길 밖에만 있다 (보이는 것이 길을 가리지 않는다)
func test_battlefield() -> void:
	var m := GameDB.layout_for_endless()
	var ground := str(m.terrain.get("set", ""))
	var lost := MapView.SET.pictures(ground).filter(func(path: String) -> bool: return not ResourceLoader.exists(path))
	check(ground != MapView.DEFAULT_TERRAIN_SET and lost.is_empty() and not MapView.SET.scenery(ground).is_empty(), "전쟁터: 숲과 다른 지형 세트이고 그림이 모두 있다 %s" % [lost])
	var field := MapView.new()
	field._layout = m
	field._build_blocked_grid(MapView.extent_of(m) + Vector2(4, 4))
	field._scenery = MapView.SET.scenery(ground)
	field._props.read(MapView.SET.props(ground))
	var camp := preload("res://game/battle/war_camp.gd").new()
	camp.plant(field, m)
	var astray := []
	var spots: Array[Vector2] = []
	for c: Vector4 in m.circles("craters") + m.circles("scorches"):
		spots.append(Vector2(c.x, c.y))
	for fire: Dictionary in camp.fires:
		if not fire.has("level") and bool(fire.get("flame", true)):
			spots.append(fire["at"])
	const LINES := preload("res://game/battle/war_lines.gd")
	for run: Dictionary in camp.lines._runs.get(LINES.Kind.TRENCH, []):
		spots.append_array(Array(run["points"] as PackedVector2Array))
	for at: Vector2 in spots:
		for road: PackedVector2Array in m.road_polylines():
			for i: int in road.size() - 1:
				if at.distance_to(Geometry2D.get_closest_point_to_segment(at, road[i], road[i + 1])) < m.road_width * 0.5:
					astray.append(at)
	check(camp.fires.size() >= 12 and field._instances.size() >= 12 and astray.is_empty(), "전쟁터: 불 %d곳과 소품 %d종이 놓이고, 불과 구덩이는 길 밖에만 %s" % [camp.fires.size(), field._instances.size(), astray])
	check(camp.lines.count(LINES.Kind.TRENCH) >= 9 and camp.lines.count(LINES.Kind.RUTS) >= 20 and camp.lines.count(LINES.Kind.BURN) >= 4, "전쟁터: 참호 %d · 바퀴 자국 %d · 불씨 금 %d" % [camp.lines.count(LINES.Kind.TRENCH), camp.lines.count(LINES.Kind.RUTS), camp.lines.count(LINES.Kind.BURN)])
	field._plant_props(MapView.extent_of(m))
	camp.settle()
	_check_spacing(field, camp)
	var most := 0
	for key: Vector2i in field._instances:
		most = maxi(most, key.y + 1 if key.x == MapView.FOREST_SET else 0)
	check(most <= field._props.frames(MapView.FOREST_SET) and (MapView.SET.scenery(ground)["shadows"] as Array).size() == field._props.frames(MapView.FOREST_SET), "전쟁터: 심은 칸 번호(%d까지)와 그림자 폭의 수가 소품 그림 %d칸과 맞는다" % [most, field._props.frames(MapView.FOREST_SET)])
	field.free()


## 전쟁터에 물건이 놓인 모양 (war_spacing.gd): 관문 뒤는 비고, 비탈에는 구를 것만 있고, 같은 것이 붙어 서지 않고, 장작 없는 불이 없다
func _check_spacing(field: MapView, camp: RefCounted) -> void:
	const RULES := preload("res://game/battle/war_spacing.gd")
	const CAMP := preload("res://game/battle/war_camp.gd")
	var hiding := 0
	var tilted := 0
	var fuel: Array[Vector2] = []
	for key: Vector2i in field._instances:
		if key.x != MapView.FOREST_SET:
			continue
		for seat: Transform3D in field._instances[key]:
			var at := Vector2(seat.origin.x, seat.origin.z)
			hiding += int(field._spacing._gates.any(func(gate: Vector2) -> bool: return field._spacing.behind(at, gate)))
			if key.y not in MapView.TREES and key.y not in RULES.LOOSE:
				tilted += int(not field._spacing.level(at, seat.basis.y.length() * field._spacing.span(key.y)))
			if key.y in [CAMP.Wood.EMBERS, CAMP.Wood.POT]:
				fuel.append(at)
	check(field._spacing._gates.size() == field._layout.gates.size() and hiding == 0, "전쟁터: 관문 뒤에는 앞으로 튀어나올 물건이 없다 (%d개)" % hiding)
	check(tilted == 0, "전쟁터: 비탈에는 돌과 그루터기만 구른다 (기울어 선 물건 %d개)" % tilted)
	var bare := (camp.get("fires") as Array).filter(func(f: Dictionary) -> bool: return float(f.get("broad", 0.0)) >= 1.0 and not fuel.any(func(at: Vector2) -> bool: return at.distance_to(f["at"]) < 0.6))
	check(fuel.size() >= 4 and bare.is_empty(), "전쟁터: 불은 모두 장작이나 솥 밑에서 탄다 (장작 %d곳, 빈 불 %d곳)" % [fuel.size(), bare.size()])
	var twins := field._spacing._twins
	var close := 0
	for key: Vector3i in twins:
		for p: Vector2 in twins[key]:
			for other: Vector3i in twins:
				if other.z == key.z and key.z not in RULES.LOOSE:
					close += (twins[other] as Array).filter(func(q: Vector2) -> bool: return q != p and q.distance_to(p) < RULES.TWIN_GAP).size()
	check(twins.size() > 12 and close == 0, "전쟁터: 흩어진 같은 물건이 %.1f칸 안에 다시 서지 않는다 (칸 %d곳, 가까운 짝 %d)" % [RULES.TWIN_GAP, twins.size(), close])
	var falls: PackedVector2Array = camp.get("falls")
	var astray := Array(falls).filter(func(at: Vector2) -> bool: return field._is_blocked(at) or at.length() < CAMP.NO_FALL)
	check(falls.size() >= 12 and astray.is_empty(), "전쟁터: 하늘에서 떨어지는 돌은 길과 시계판 밖에만 진다 (%d곳, 어긋난 곳 %d)" % [falls.size(), astray.size()])


## 떨어지는 돌: 던지면 날아와 박혔다가 스스로 사라지고, 쉬는 돌은 그리지 않는다
func test_falling_stone() -> void:
	const SHOTS := preload("res://game/battle/war_shots.gd")
	var sky := SHOTS.new()
	add_child(sky)
	sky.build(GameDB.layout_for_endless(), PackedVector2Array(), {})
	sky.set_process(false)
	var stone: Dictionary = sky._stones[0]
	var shown := func() -> Array: return ["stone", "burst", "floor", "trail"].filter(func(key: String) -> bool: return (stone[key] as Node3D).visible)
	var idle: Array = shown.call()
	var quiet := int(Sfx.played.get("war_far", 0)) + int(Sfx.played.get("war_near", 0))
	var rushes := int(Sfx.played.get("war_fly", 0))
	sky.throw(stone, Vector2(20.0, 0.0))
	var high := (stone["stone"] as Node3D).position.y
	sky._step(stone, SHOTS.FLIGHT * 0.5)
	var top := (stone["stone"] as Node3D).position.y
	sky._step(stone, SHOTS.FLIGHT * 0.5 + 0.1)
	var landed: Array = shown.call()
	var heard := int(Sfx.played.get("war_far", 0)) + int(Sfx.played.get("war_near", 0))
	var down := (stone["stone"] as Node3D).position
	sky._step(stone, SHOTS.REST)
	check(idle.is_empty() and top > high + 4.0 and Vector2(down.x, down.z).distance_to(Vector2(20.0, 0.0)) < 0.01, "떨어지는 돌: 솟았다가 정한 자리에 박힌다 (높이 %.1f → %.1f → %.1f)" % [high, top, down.y])
	check(landed == ["stone", "burst", "floor", "trail"] and (shown.call() as Array).is_empty() and float(stone["t"]) < 0.0, "떨어지는 돌: 흙먼지와 자국을 남기고, 식으면 모두 사라진다 %s" % [landed])
	check(int(Sfx.played.get("war_fly", 0)) == rushes + 1 and heard == quiet + 1, "떨어지는 돌: 날아오는 소리 한 번, 박히는 소리 한 번")
	sky.free()


## 전장의 배경 소리: 불 곁에서 커지고, 왼쪽 불은 왼쪽에서 더 크게 들린다. 두 소리 모두 끝없이 이어진다
func test_battlefield_air() -> void:
	const AIR := preload("res://game/audio/war_air.gd")
	var air := AIR.new()
	air._cfg = GameDB.bal("endless.war", {})
	air._fires.assign([{ "at": Vector2(-6.0, 0.0), "size": 1.0 }])
	var near := air.levels(Vector2(-6.0, 0.0))
	var beside := air.levels(Vector2.ZERO)
	var far := air.levels(Vector2(40.0, 0.0))
	check(near[0] > beside[0] and beside[0] > far[0] + 12.0, "전장 소리: 불에서 멀어질수록 작아진다 (%.0f → %.0f → %.0f dB)" % [near[0], beside[0], far[0]])
	check(beside[0] > beside[1] + 3.0, "전장 소리: 왼쪽 불은 왼쪽에서 더 크다 (%.0f · %.0f dB)" % [beside[0], beside[1]])
	check(AIR.FIRE.loop and AIR.WIND.loop, "전장 소리: 불과 바람이 끊기지 않고 되풀이된다")
	check(AIR.GUSTS.all(func(gust: AudioStreamOggVorbis) -> bool: return not gust.loop and gust.get_length() > 3.0), "전장 소리: 돌풍은 한 번 지나가고 끝난다")
	air.free()


## 돌풍: 왼쪽 땅부터 차례로 눕히고 지나가면 잦아든다. 바람 소리는 그때 부풀지만 줄이기 전의 크기를 넘지 않는다
func test_gust() -> void:
	const WIND := preload("res://game/battle/war_wind.gd")
	const AIR := preload("res://game/audio/war_air.gd")
	var wind := WIND.new()
	wind._cfg = GameDB.bal("endless.war", {})
	var rises: Array[float] = []
	wind.rose.connect(func(power: float) -> void: rises.append(power))
	wind.blow(1.0, Vector2.ZERO)
	wind.blow(0.6, Vector2.ZERO)
	var first := { -8.0: -1.0, 0.0: -1.0, 8.0: -1.0 }
	var peak := 0.0
	var top := 0.0
	var spent := 0.0
	while wind._power > 0.0 and spent < 12.0:
		wind.step(0.05, Vector2.ZERO)
		spent += 0.05
		if wind.here > peak:
			top = spent
		peak = maxf(peak, wind.here)
		for x: float in first:
			if float(first[x]) < 0.0 and wind.felt(Vector2(x, 0.0)) > 0.5:
				first[x] = spent
	check(float(first[-8.0]) > 0.0 and float(first[-8.0]) < float(first[0.0]) and float(first[0.0]) < float(first[8.0]), "돌풍: 왼쪽부터 차례로 눕는다 %s" % [first])
	check(peak > 0.95 and is_zero_approx(wind.felt(Vector2.ZERO)) and spent < 6.0, "돌풍: 한껏 불고 %.1f초 안에 지나간다" % spent)
	check(rises.size() == 1 and absf(top - 1.85) < 0.45, "돌풍: 소리는 한 번만 나고, 가장 센 순간(1.85초)이 화면 한가운데를 지나는 때(%.2f초)와 맞는다" % top)
	var waited := 0.0
	while wind._power <= 0.0 and waited < 40.0:
		wind.step(0.1, Vector2.ZERO)
		waited += 0.1
	check(waited > 4.0 and waited < 20.0, "돌풍: %.0f초 뒤 저절로 다시 분다" % waited)
	wind.free()
	var air := AIR.new()
	air._cfg = GameDB.bal("endless.war", {})
	var calm := air.gale()
	air.gust = 1.0
	var both := linear_to_db(sqrt(db_to_linear(air.gale()) ** 2 + db_to_linear(air.sweep_db(1.0)) ** 2))
	check(both > calm + 1.5 and both <= -11.0 and air.sweep_db(0.5) < air.sweep_db(1.0), "돌풍: 바람 소리가 부푼다 (%.1f → %.1f dB)" % [calm, both])
	air.free()


## 땅의 울림: 화면 가까이 박힌 돌만 화면을 흔들고, 「흔들림 줄이기」를 켜면 흔들지 않는다
func test_ground_shake() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.global_position = Vector3(0.0, 10.0, 9.0)
	var fx := BattleFx.new()
	add_child(fx)
	var calm_before: Variant = Profile.setting("calm_fx")
	Profile.set_setting("calm_fx", false)
	Events.ground_shook.emit(Vector3(30.0, 0.0, 0.0), 0.5)
	var far := fx.kick.strength()
	Events.ground_shook.emit(Vector3(4.0, 0.0, 0.0), 0.5)
	var near := fx.kick.strength()
	check(is_zero_approx(far) and near > 0.3, "땅의 울림: 가까운 돌만 화면을 흔든다 (멀리 %.2f · 가까이 %.2f)" % [far, near])
	Profile.set_setting("calm_fx", calm_before)
	fx.free()
	cam.free()


## 낮은 안개: 웅덩이와 강에 고이고 땅의 높이를 따라 눕는다
func test_mist() -> void:
	const MIST := preload("res://game/battle/war_mist.gd")
	var layout := GameDB.layout_for_endless()
	var mist := MIST.new()
	add_child(mist)
	mist.build(layout)
	var points: PackedVector3Array = (mist.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var off := 0
	for p: Vector3 in points:
		off += int(absf(p.y - layout.ground_height_at(Vector2(p.x, p.z)) - MIST.LIFT) > 0.02)
	check(MIST.beds(layout).size() >= layout.circles("ponds").size() + 4 and off == 0, "안개: %d곳에 고여 땅을 따라 눕는다 (뜬 점 %d)" % [MIST.beds(layout).size(), off])
	mist.free()


## 돌시계의 바늘: 한 초에 한 칸, 조금 지나쳤다가 그 초가 끝나기 전에 멎는다 (다음 칸이 튀지 않게)
func test_dial_tick() -> void:
	const DIAL := preload("res://game/battle/night_dial.gd")
	var top := 0.0
	for i: int in 100:
		top = maxf(top, DIAL.tick(i / 100.0))
	check(is_zero_approx(DIAL.tick(0.0)) and absf(DIAL.tick(1.0) - 1.0) < 0.002, "돌시계: 바늘이 한 초에 한 칸 간다")
	check(top > 1.05 and top < 1.4, "돌시계: 조금 지나쳤다가 돌아온다 (%.2f칸)" % top)


## 설원의 종은 이야기(설원 전장)와 무한 모드가 다른 이름으로 부른다 — 어느 쪽에서 불러도 걷고 휘두르는 몸이어야 한다
func test_everyone_walks() -> void:
	var still := []
	var called: Array[String] = EndlessPlan.faces(EndlessPlan.week_of(0.0), EndlessPlan.SLOTS)
	for world: Dictionary in GameDB.endless_rifts:
		for slot: String in ["first", "second", "keeper"]:
			called.append(str(world[slot]))
	for id: String in called:
		var m := Monster.new()
		m.monster_id = id
		m.hit_radius = 0.5
		m._build_visual()
		if m._motion == null:
			still.append(id)
		else:
			var poses := {}
			m._motion.start(m._sprite, Vector3.ZERO)
			m._motion.face(Vector2.RIGHT, true)
			for i: int in 60:
				m._motion.advance(m._sprite, 1.0 / 30.0, 1.6, INF)
				poses["%s %d" % [m._sprite.animation, m._sprite.frame]] = true
			if poses.size() < 4:
				still.append("%s %s" % [id, poses.keys()])
		m.free()
	check(called.size() >= 20 and still.is_empty(), "긴 밤: 나오는 모든 종이 걷는 몸으로 움직인다 (%d종, 선 채로 미끄러지는 종 없음) %s" % [called.size(), still])


func test_keeper_grows() -> void:
	var from := int(GameDB.bal("endless.rift.keeper_from", 0))
	check(from >= 7 and EndlessPlan.keeper_mul(1) == 1.0 and EndlessPlan.keeper_mul(from) == 1.0, "시공의 틈: 처음 틈들의 문지기는 무리와 같은 만큼만 단단하다 (고리 %d까지)" % from)
	var twin := int(GameDB.bal("endless.rift.twin_ring", 13))
	check(EndlessPlan.keeper_mul(twin) > 1.2 and EndlessPlan.keeper_mul(twin + 6) > EndlessPlan.keeper_mul(twin) * 1.3, "시공의 틈: 두 곳이 함께 열릴 때부터는 둘 다 닫기 어려울 만큼 문지기가 앞서 단단해진다 (%.2f → %.2f배)" % [EndlessPlan.keeper_mul(twin), EndlessPlan.keeper_mul(twin + 6)])


func test_adaptation() -> void:
	var ward := NightWard.new()
	var step := float(GameDB.bal("endless.adapt.step", 0.0))
	var most := int(GameDB.bal("endless.adapt.most", 0))
	check(ward.learn({ "pierce": 90.0, "crush": 10.0 }) == "pierce" and is_equal_approx(ward.yield_to("pierce"), 1.0 - step) and ward.yield_to("magic") == 1.0,
			"밤의 적응: 가장 많이 맞은 방식의 피해가 한 단계 준다")
	ward.learn({ "pierce": 90.0, "crush": 10.0 })
	check(ward.hard["pierce"] == 2 and ward.learn({ "crush": 40.0, "pierce": 35.0, "magic": 25.0 }) == "" and ward.hard["pierce"] == 1,
			"밤의 적응: 고르게 섞어 때리면 새로 익숙해지지 않고, 익숙하던 것도 한 단계 풀린다")
	for i: int in most + 4:
		ward.learn({ "magic": 1.0 })
	check(ward.hard == { "magic": most } and ward.yield_to("magic") >= 0.5 and ward.learn({ "magic": 1.0 }) == "", "밤의 적응: 정한 단계에서 멈추고(피해 절반은 남는다) 더 알리지 않는다")
	check(ward.learn({}) == "" and ward.hard["magic"] == most - 1, "밤의 적응: 때리지 않아도 풀린다")


func _night() -> Battle:
	(GameDB.bal("endless.rift", {}) as Dictionary)["cards"] = 1
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "swordsman", "mode": EndlessPlan.MODE })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	battle.set_process(false)
	return battle


## 틈 하나를 바로 연다. 문지기까지 세우고 그 틈을 돌려준다
func _open_rift(battle: Battle, world: int, slot: int) -> Dictionary:
	battle.night._stir({ "at": battle.elapsed, "world": GameDB.endless_rifts[world], "slot": slot })
	battle.night.tick(0.01)
	battle.night.tick(float(GameDB.bal("endless.rift.keeper_sec", 1.0)))
	battle.night.tick(0.01)
	return battle.night.rifts.back()


## 문지기가 쓰러진 뒤 조각이 맞물리고(충격파) 보상이 오기까지
func _shut_rift(night: NightWatch) -> void:
	night.tick(0.01)
	night.tick(NightWatch.LOOK.SLAM_SEC)
	night.tick(NightWatch.REWARD_LAG)


func test_rift_sealed() -> void:
	var battle := await _night()
	var night := battle.night
	var closed := []
	Events.rift_closed.connect(func(world: Dictionary, _gate: String, sealed: bool) -> void: closed.append([world["id"], sealed]))
	var rift := _open_rift(battle, 0, 2)
	var keeper := rift["keeper"] as Monster
	check(keeper != null and keeper.guarding() and keeper.elite and not keeper.is_boss() and keeper.bulk > 1.0 and keeper.armor >= 0.0,
			"시공의 틈: 열리면 큰 문지기가 나와 틈 앞을 지킨다")
	var post := keeper.global_position
	battle._players[0].global_position = Vector3.ZERO
	for i: int in 90:
		keeper._physics_process(1.0 / 30.0)
	check(keeper.global_position.distance_to(post) < 4.0 and keeper.is_marching(), "시공의 틈: 문지기는 용사가 없으면 자리를 떠나지 않는다 (%.1f)" % keeper.global_position.distance_to(post))
	battle._players[0].global_position = post + Vector3(3.0, 0.0, 0.0)
	keeper._retarget_cd = 0.0
	keeper._advance_combat(0.02)
	check(keeper._target == battle._players[0], "시공의 틈: 가까이 온 용사와는 싸운다")
	var by := battle._spawner.call_one({ "monster": "goblin", "hp": 50.0 }, battle.elapsed, rift["gate"])
	by.global_position = post
	var full := by.hp
	var gold := battle._wallet.gold
	var pending := battle._supplies.pending
	battle._circle.take_damage(battle._circle.max_hp * 0.5)
	var stone := battle._circle.hp
	var look: NightWatch.LOOK = rift["look"]
	var before := look._burst + look._pulse + look._swell
	keeper.take_damage(keeper.max_hp * 0.5)
	night.tick(0.01)
	check(look._burst + look._pulse + look._swell == before, "시공의 틈: 문지기를 때려도 뒤의 틈은 흔들리지도 부서지지도 않는다")
	keeper.take_damage(1e9)
	night.tick(0.01)
	var last: Array = Monster.FATE.drawn(0.97, 1.5, Vector2(-2.0, 4.0), Color.CYAN)
	var size: Vector2 = last[0]
	var middle := Vector2((last[1] as Vector2).x * size.x, ((last[1] as Vector2).y + 1.5) * size.y)
	check(keeper._dying > 0.5 and keeper._dying < NightWatch.LOOK.SLAM_SEC and size.x < 0.25 and middle.distance_to(Vector2(-2.0, 4.0)) < 0.6,
			"시공의 틈: 쓰러진 문지기는 조각들과 함께 틈의 한가운데로 빨려 든다 (%.2f초, 남은 거리 %.2f)" % [keeper._dying, middle.distance_to(Vector2(-2.0, 4.0))])
	check(closed.is_empty() and night.sealed == 1 and rift["phase"] == NightWatch.Phase.SHUT and battle._supplies.pending == pending, "시공의 틈: 쓰러뜨린 순간에는 조각이 날아와 맞물리는 중이고, 보급 카드 창은 그 장면을 가리지 않는다")
	_shut_rift(night)
	check(closed == [[GameDB.endless_rifts[0]["id"], true]] and night.rifts.is_empty() and night.sealed == 1, "시공의 틈: 문지기를 쓰러뜨리면 닫힌다")
	check(battle._wallet.gold == gold + NightWatch.seal_gold(battle.ring) and battle._supplies.pending == pending + 1 and battle._circle.hp > stone,
			"시공의 틈: 닫으면 골드 · 보급 카드 · 수호석 회복")
	check(is_equal_approx(by.hp / full, 1.0 - float(GameDB.bal("endless.rift.blast_share", 0.0))), "시공의 틈: 닫히는 충격파가 둘레의 적을 방어력과 상관없이 정한 몫만큼 깎는다")
	battle.queue_free()
	get_tree().paused = false
	await get_tree().process_frame


## 갈라지는 동안 한순간도 멈추지 않는다 (2026-12-28: 빛줄기가 내려온 다음 0.9초 동안 가만히 있었다)
func test_rift_never_stands_still() -> void:
	var battle := await _night()
	var heard := {}
	for sound: String in ["rift_strike", "rift_crack", "gacha_charge", "rift_shatter"]:
		heard[sound] = int(Sfx.played.get(sound, 0))
		Sfx._last_ms.erase(sound)
	battle.night._stir({ "at": battle.elapsed + 5.0, "world": GameDB.endless_rifts[0], "slot": 0 })
	check(int(Sfx.played.get("rift_strike", 0)) == int(heard["rift_strike"]) + 1, "시공의 틈의 소리: 땅이 갈라지는 순간 벼락이 친다")
	var look: NightWatch.LOOK = battle.night.rifts.back()["look"]
	var reach := func() -> float: return look._web.get_shader_parameter("reach")
	look._process(0.2)
	var before: float = reach.call()
	check(before >= NightWatch.LOOK.STRIKE, "시공의 틈: 첫 벼락은 단숨에 하늘까지 닿는다 (%.2f)" % before)
	var slowest := INF
	for i: int in 40:
		look._process(0.1)
		slowest = minf(slowest, float(reach.call()) - before)
		before = reach.call()
	check(slowest > 0.002, "시공의 틈: 갈라지는 동안 금이 멈추지 않는다 (0.1초에 적어도 %.4f)" % slowest)
	check(int(Sfx.played.get("rift_crack", 0)) > int(heard["rift_crack"]) and int(Sfx.played.get("gacha_charge", 0)) == int(heard["gacha_charge"]) + 1,
			"시공의 틈의 소리: 금이 뻗을 때마다 소리가 나고, 터지기 직전에 한 번 차오른다")
	Events.rift_opened.emit(GameDB.endless_rifts[0], "", 1.0)
	check(int(Sfx.played.get("rift_shatter", 0)) == int(heard["rift_shatter"]) + 1, "시공의 틈의 소리: 열리는 순간 유리가 터진다")
	look.open()
	look._process(0.05)
	check(look._sheet_piece.visible and float(look._sheet.get_shader_parameter("flown")) > 0.0, "시공의 틈: 찢어지는 첫 순간부터 유리 조각이 터져 나온다")
	look._process(NightWatch.LOOK.SHATTER_SEC)
	check(look._sheet_piece.visible and look._sheet.shader == NightWatch.LOOK.PANE_CLEAR and not look._web_piece.visible,
			"시공의 틈: 열린 다음에는 창틀에 붙은 맑은 유리만 남는다")
	battle.queue_free()


## 틈 속의 그림자와 진짜 문지기가 한 몸으로 이어진다 (2026-12-28: 사라졌다 다른 자리에서 다시 나타나고, 무리와 포개졌다)
func test_rift_keeper_steps_out() -> void:
	var battle := await _night()
	var night := battle.night
	var bad := []
	for i: int in GameDB.endless_rifts.size():
		var world: Dictionary = GameDB.endless_rifts[i]
		night._stir({ "at": battle.elapsed, "world": world, "slot": i % night._slots.size() })
		night.tick(0.01)
		var rift: Dictionary = night.rifts.back()
		var look: NightWatch.LOOK = rift["look"]
		var sec := float(GameDB.bal("endless.rift.keeper_sec", 1.0))
		look._process(sec * 0.9)
		look._walk = 0.9
		look._step_walker()
		var box: Vector4 = look._guest.get_shader_parameter("walker_box")
		var tone: Color = look._guest.get_shader_parameter("walker_tone")
		var own := look._guest_piece.visible
		for row: Dictionary in battle._spawner._entries:
			if row.get("born", {}) == world and float(row["start"]) < battle.elapsed + sec:
				bad.append("%s 무리가 문지기보다 먼저 나옴" % world["id"])
		night.tick(sec)
		night.tick(0.01)
		var keeper := rift["keeper"] as Monster
		var sprite := keeper._sprite
		var cut := SpriteVisual.cut_of(sprite.sprite_frames.get_frame_texture(&"walk_down", look.pace))
		var tall := float((cut["cell"] as Vector4).w) * (cut["sheet"] as Texture2D).get_height() * sprite.pixel_size * keeper.bulk
		if absf(tall - box.w) > 0.02:
			bad.append("%s 키 %.2f ≠ %.2f" % [world["id"], box.w, tall])
		if sprite.render_priority <= maxi(look._guest.render_priority, look._air.render_priority):
			bad.append("%s 흐려질 때 틈에 묻힘" % world["id"])
		if not tone.is_equal_approx(sprite.grade):
			bad.append("%s 색" % world["id"])
		if not own or look._guest_piece.visible or keeper._arrival > 0.0 or sprite.modulate.a < 1.0 or sprite.animation != &"walk_down" or sprite.frame != look.pace:
			bad.append("%s 몸으로 이어지지 않음" % world["id"])
		if Vector2(keeper.global_position.x, keeper.global_position.z).distance_to(Vector2(look.global_position.x, look.global_position.z)) > 0.01:
			bad.append("%s 자리" % world["id"])
	check(bad.is_empty(), "시공의 틈: 걸어 나온 그림자가 키 · 자리 · 색 · 걸음 그대로 문지기가 되고, 무리는 그 뒤에 나온다 %s" % str(bad))
	battle.queue_free()


func test_rift_missed() -> void:
	var battle := await _night()
	var night := battle.night
	var worlds := GameDB.endless_rifts
	var plain := battle._spawner.call_one({ "monster": "slime" }, 0.0, "north")
	var speed := plain.current_speed()
	for i: int in worlds.size():
		var rift := _open_rift(battle, i, i % night._slots.size())
		rift["left"] = 0.005
		night.tick(0.01)
		var keeper := rift["keeper"] as Monster
		keeper._post_left = minf(keeper._post_left, 0.01)
		keeper._physics_process(0.05)
		if keeper.guarding() or not keeper.is_alive():
			check(false, "시공의 틈: 놓친 문지기가 길을 나서지 않음 (%s)" % worlds[i]["id"])
	check(night.missed == worlds.size() and night.ward.scars.size() == worlds.size(), "시공의 틈: 놓치면 시대마다 다른 변이가 새겨진다 (%s)" % str(night.ward.scars))
	check(plain.current_speed() > speed, "변이 빠름: 이미 나와 있던 마물도 빨라진다")
	var tough := battle._spawner.call_one({ "monster": "slime" }, 0.0, "north")
	check(tough.armor > plain.armor, "변이 단단함: 새로 태어나는 마물의 방어력이 오른다")
	plain.take_damage(plain.max_hp * 0.5)
	plain.wound_age = 1.3
	var hurt := plain.hp
	night.ward.tend(plain, 1.0)
	check(plain.hp > hurt and plain.hp <= plain.max_hp, "변이 재생: 맞지 않는 동안 아문다")
	var rushes := 0
	for i: int in 60:
		night.ward.clock = i * 0.2
		rushes += int(night.ward.rushing(plain))
	check(rushes > 0 and rushes < 30, "변이 돌진: 때때로만 내달린다 (60번 가운데 %d번)" % rushes)
	var before := battle._spawner.alive_count()
	var gold := battle._wallet.gold
	(night.ward._cfg["split"] as Dictionary)["chance"] = 1.0
	tough.take_damage(1e9)
	night.tick(0.01)
	var shards := Foes.all(get_tree()).filter(func(m: Monster) -> bool: return is_equal_approx(m.bulk, night.ward.trait_value("split", "size")))
	check(shards.size() == int(night.ward.trait_value("split", "count")) and battle._wallet.gold == gold + int(GameDB.get_monster("slime")["gold"]), "변이 분열: 쓰러지면 작은 조각으로 갈라진다 (%d → %d)" % [before, battle._spawner.alive_count()])
	for m: Monster in shards:
		m.take_damage(1e9)
	night.tick(0.01)
	check(Foes.all(get_tree()).filter(func(m: Monster) -> bool: return is_equal_approx(m.bulk, night.ward.trait_value("split", "size"))).is_empty() and battle._wallet.gold == gold + int(GameDB.get_monster("slime")["gold"]),
			"변이 분열: 조각은 다시 갈라지지 않고 골드도 없다")
	var again := _open_rift(battle, 1, 1)
	(again["keeper"] as Monster).take_damage(1e9)
	_shut_rift(night)
	check(not night.ward.scars.has(str(worlds[1]["trait"])), "시공의 틈: 같은 시대의 틈을 닫으면 상처가 아문다")
	GameDB.reload()
	battle.queue_free()
	get_tree().paused = false
	await get_tree().process_frame


## 남은 시간은 땅으로 보인다: 틈이 오래 열려 있을수록 그 시대의 땅이 넓어지고, 닫으면 도로 빨려 들어간다
func test_rift_land() -> void:
	var battle := await _night()
	var night := battle.night
	var rift := _open_rift(battle, 0, 0)
	var look: NightWatch.LOOK = rift["look"]
	var land := func() -> float: return look._land.get_shader_parameter("grow")
	look._process(1.5)
	var early: float = land.call()
	look.burn(0.3)
	look._process(0.01)
	var late: float = land.call()
	(rift["keeper"] as Monster).take_damage(1e9)
	night.tick(0.01)
	look._process(0.05)
	var closing: float = land.call()
	for i: int in 20:
		look._process(NightWatch.LOOK.SLAM_SEC * 0.07)
	check(early > 0.3 and late > early + 0.1 and closing < late and land.call() == 0.0,
			"시공의 틈: 땅이 시간만큼 넓어지고(%.2f → %.2f) 닫으면 남김없이 돌아간다 (%.2f → %.2f)" % [early, late, closing, land.call()])
	battle.queue_free()
	get_tree().paused = false
	await get_tree().process_frame


## 큰 순간에만 화면이 다가가고 둘레가 어두워졌다가, 끝나면 말끔히 돌아온다
func test_rift_gaze() -> void:
	var shade := ShaderMaterial.new()
	shade.shader = load("res://game/battle/vignette.gdshader")
	var gaze := NightWatch.GAZE.new(shade)
	var cam := Camera3D.new()
	add_child(cam)
	gaze.watch(Vector3(0.0, 0.0, -5.0), 1.0, 0.2, 0.6)
	for i: int in 20:
		gaze.tick(0.05, cam)
	var near := gaze.distance()
	var dark: float = shade.get_shader_parameter("hush")
	for i: int in 120:
		gaze.tick(0.05, cam)
	check(near < 0.9 and near > 0.7 and dark > 0.4 and gaze.distance() == 1.0 and shade.get_shader_parameter("hush") == 0.0,
			"시공의 틈: 열리는 순간 화면이 다가가고(%.2f배) 어두워졌다가(%.2f) 제자리로 돌아온다" % [near, dark])
	gaze.watch(Vector3(0.0, 0.0, -5.0), 0.4, 0.1, 0.7, true)
	gaze.tick(0.001, cam)
	check(float(shade.get_shader_parameter("hush")) > 0.6, "시공의 틈: 마지막 일격에는 그 순간에 어두워진다")
	cam.queue_free()


## 보스 역할의 문지기(종탑 · 기사단장)를 쓰러뜨려도 보급은 닫은 틈의 보상 한 장뿐이고, 그것도 닫히는 장면이 끝난 뒤에 온다
func test_boss_keeper_pays_once() -> void:
	var battle := await _night()
	for i: int in GameDB.endless_rifts.size():
		var world: Dictionary = GameDB.endless_rifts[i]
		if not bool(GameDB.get_monster(GameDB.FROST.role_id(str(world["keeper"]))).get("is_boss", false)):
			continue
		var rift := _open_rift(battle, i, i % battle.night._slots.size())
		var before := battle._supplies.pending
		(rift["keeper"] as Monster).take_damage(1e9)
		var at_once := battle._supplies.pending - before
		_shut_rift(battle.night)
		check(at_once == 0 and battle._supplies.pending == before + 1, "시공의 틈: 보스 문지기도 보급 카드는 닫힌 뒤 한 장 (%s: 바로 %d, 닫힌 뒤 %d)" % [world["id"], at_once, battle._supplies.pending - before])
	battle.queue_free()
	get_tree().paused = false
	await get_tree().process_frame


## 옷을 벗지 않은 몸이 풀에서 다시 나오면 이야기의 마물이 단단해진다
func test_clean_rebirth() -> void:
	var m := Monster.new()
	add_child(m)
	m.spawn("orc_elite", GameDB.get_monster("orc_elite"), Vector3.ZERO, 1.0)
	var plain := [m.visual_height, m.hit_radius, m.scale]
	m.ward = NightWard.new()
	m.armor = 80.0
	m.grow(1.4)
	m.steep(Color.RED, 0.5)
	m.stand_guard(Vector3.ZERO, 9.0)
	m.spawn("orc_elite", GameDB.get_monster("orc_elite"), Vector3.ZERO, 1.0)
	check(is_equal_approx(m.visual_height, plain[0]) and is_equal_approx(m.hit_radius, plain[1]) and m.scale.is_equal_approx(plain[2]) and m.ward == null and m.armor == 0.0
			and not m.guarding() and m._sprite.grade.is_equal_approx(SpriteVisual.world_grade()), "긴 밤: 다시 태어난 몸에는 지난 밤의 방어력 · 몸집 · 빛깔이 남지 않는다")
	m.free()
