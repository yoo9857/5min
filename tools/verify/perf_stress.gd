## 성능 측정: 실제 전투를 띄우고 시나리오별로 프레임 시간 · 그리기 호출 · 노드 · 텍스처 메모리를 잰다 → evidence/perf_stress_<시각>/summary.json
## 창이 필요하다 (--headless 는 그리기를 하지 않아 그리기 호출이 0으로 나온다). 기준과 시나리오 크기는 data/config/perf_budget.json.
##   godot --path . res://tools/verify/perf_stress.tscn                       # 기본 세 시나리오 (약 30초)
##   godot --path . res://tools/verify/perf_stress.tscn -- --sustained 300    # + 폭풍을 300초 이어서 (폰 발열 · 지속 성능)
## 웨이브 시간표와 보급 카드는 끈다 (보스가 쓰러져 카드 창이 열리면 전투가 멈춰 그 뒤가 가볍게 잘못 잰다).
## 로비 — 탭을 하나씩 열며 텍스처 메모리 (lobby.texture_mb)
## 전투 1 (용사 · 기술 · 타워를 멈춰 저절로 일어나는 일이 없게) — "처음" 만 잰다:
##   first_spawn(몬스터 종류가 처음 나올 때) · first_build(타워 종류를 처음 지을 때)
##   · first_use(타워 종류마다 첫 발포 · 첫 피해 숫자 · 첫 치명타 · 첫 처치 · 용사 첫 사격 · 첫 피격 · 첫 기술 · 보스 · 관문 경고 · 안내 띠)
##   · first_window(전투를 멈추고 여는 창: 보급 카드 · 일시정지 · 전투 정보 — 열 때마다 드는 again_ms 도 본다)
##   · pan(카메라를 맵 가장자리 여덟 곳으로 옮길 때 새로 준비한 셰이더 수 — 처음 보는 구역의 바닥 사본 · 물 · 소품, RehearsalStage.survey)
##     → 처음 한 번 + 세 번 더 해서 extra_ms = 처음 − 가장 빠른 반복 (보통 프레임 비용과 PC 흔들림이 빠진다)
## 전투 2 — 계속 걸리는 부하: crowd(몬스터 수별, 죽지 않게) · mass_kill(한 프레임에 수십 마리 처치 = 필살기)
##   · storm(상한까지 계속 채우고 죽이며 타워 · 원형 사격 · 이펙트를 몰아서). 멈칫(20ms 넘는 프레임)마다 그 프레임의 처치 · 셰이더 준비 · 새 투사체 수를 남긴다.
## 종료 코드 = 기준(gate)을 넘은 항목 수. ms 기준은 이 PC 기준이라 들쭉날쭉하다 → 개수(그리기 호출 · 노드)와 멈칫(spike)을 먼저 본다.
extends Node

const BUDGET_PATH := "res://data/config/perf_budget.json"
const IMMORTAL_HP := 1.0e6

var _dir := ""
var _battle: Battle
var _cfg: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _ids: Array[String] = []
var _kills := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_dir = "res://evidence/perf_stress_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var budget: Variant = JsonIO.read(BUDGET_PATH)["data"]
	_cfg = budget if budget is Dictionary else {}
	var scen: Dictionary = _cfg.get("scenarios", {})
	_rng.seed = 7
	Profile.unlock_all = true
	Profile.open("user://verify_perf.json")
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Events.monster_killed.connect(func(_id: String, _at: Vector3, _gold: int) -> void: _kills += 1)
	_phase("lobby")
	var lobby := await _lobby()
	_phase("first")
	await _open_battle(scen)
	var result := { "class_id": _battle._class_id, "monster_cap": int(GameDB.bal("max_monsters", 200)),
			"renderer": RenderingServer.get_current_rendering_method(), "gpu": RenderingServer.get_video_adapter_name(),
			"cpu": OS.get_processor_name(), "os": OS.get_name(), "lobby": lobby }
	for p: Player in _battle._players:
		p.process_mode = Node.PROCESS_MODE_DISABLED
	_battle._skills.process_mode = Node.PROCESS_MODE_DISABLED
	result["first_spawn"] = await _first_spawn()
	for m: Node in get_tree().get_nodes_in_group("monsters"):
		m.set_physics_process(false)
	var deck := _deck_towers()
	result["first_build"] = deck["first"]
	var firsts := await _first_use(deck["towers"])
	result["first_use"] = firsts["battle"]
	result["first_window"] = firsts["window"]
	result["pan"] = await _pan()
	await _close_battle()
	await _open_battle(scen)
	_phase("crowd")
	result["crowd"] = await _crowd(scen.get("crowd_levels", [100, 150, 220]) as Array)
	result["mass_kill"] = await _mass_kill(int(scen.get("mass_kill", 72)), 3)
	_release_all()
	_phase("storm")
	_build_towers(int(scen.get("storm_towers", 12)))
	result["storm"] = await _storm(float(scen.get("storm_sec", 4.0)), int(scen.get("storm_ring", 24)), float(scen.get("storm_ring_every", 0.3)))
	_phase("end")
	get_viewport().get_texture().get_image().save_png(_dir + "storm.png")
	var sustained := _arg_float("--sustained")
	if sustained > 0.0:
		result["sustained"] = await _sustained(sustained, int(scen.get("storm_ring", 24)), float(scen.get("storm_ring_every", 0.3)))
	result["memory_mb"] = _memory()
	result["texture_top"] = _texture_top(40)
	result["over_budget"] = _gate(result, _cfg.get("gate", {}) as Dictionary)
	JsonIO.write(_dir + "summary.json", result, false)
	print("perf_stress: ", ProjectSettings.globalize_path(_dir), "\n", JSON.stringify(result, "  "))
	await _close_battle()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit((result["over_budget"] as Array).size())


## 로비: 탭을 하나씩 열며 텍스처 메모리를 잰다 (가장 큰 값 = texture_mb). 전투보다 먼저 — 실제로도 로비를 거쳐 전투에 들어간다
func _lobby() -> Dictionary:
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	add_child(lobby)
	for i: int in 30:
		await get_tree().process_frame
	var tabs := { "start": _texture_mb() }
	var worst := float(tabs["start"])
	for tab: Dictionary in Lobby.TABS:
		var id := str(tab["id"])
		lobby.select_tab(id, false)
		for i: int in 60:
			if i == 20:
				_phase("lobby idle · " + id)
			await get_tree().process_frame
		_phase("lobby")
		tabs[id] = _texture_mb()
		worst = maxf(worst, float(tabs[id]))
	lobby.queue_free()
	for i: int in 3:
		await get_tree().process_frame
	return { "texture_mb": worst, "tabs": tabs }


## 지금 재는 구간을 tools/verify/script_profile.py 에 알린다 (디버거가 붙어 있을 때만)
func _phase(id: String) -> void:
	if EngineDebugger.is_active():
		EngineDebugger.send_message("perf:phase", [id])


func _texture_mb() -> float:
	return snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1)


func _open_battle(scen: Dictionary) -> void:
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter({ "class_id": _arg_text("--class", str(scen.get("class_id", "mage"))), "stage_id": _arg_text("--stage", "") })
	add_child(_battle)
	await get_tree().process_frame
	_uncap(_battle)
	_battle._spawner._entries.clear()
	_battle._supplies = SupplySchedule.new([], false)
	_ids.clear()
	for id: String in _battle._monster_pools:
		_ids.append(id)
	for i: int in 5:
		await get_tree().process_frame


## 전투의 RenderScale 은 시작할 때 프레임 상한(60)을 다시 걸고 3D 배율도 바꾼다 → 멈추고 상한을 풀어야 한 프레임에 실제로 드는 시간이 보인다
## (2026-12-17 ~ 23 의 기록은 이것이 없어 모두 16.6ms 로 나왔다)
func _uncap(root: Node) -> void:
	for node: Node in root.find_children("*", "RenderScale", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	Engine.max_fps = 0


func _close_battle() -> void:
	get_tree().paused = false
	_battle.queue_free()
	for i: int in 3:
		await get_tree().process_frame


## 종류마다 처음 한 마리를 낼 때: 부르는 데 걸린 시간(그림 읽기) + 그다음 두 프레임 중 긴 것(그림을 그래픽 카드로 올리기 · 셰이더)
func _first_spawn() -> Dictionary:
	var out := {}
	for id: String in _ids:
		var t0 := Time.get_ticks_usec()
		_spawn(id, IMMORTAL_HP)
		var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
		var worst := 0.0
		for i: int in 2:
			var f0 := Time.get_ticks_usec()
			await get_tree().process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - f0) / 1000.0)
		out[id] = { "call_ms": snappedf(call_ms, 0.01), "next_frame_ms": snappedf(worst, 0.01) }
	return out


func _crowd(levels: Array) -> Array:
	var rows: Array = []
	for level: Variant in levels:
		var n := int(level)
		_fill(n, IMMORTAL_HP)
		await _hold(0.75, n, IMMORTAL_HP)
		var row := await _measure(2.0, n, IMMORTAL_HP, 0, 0.0)
		row["target"] = n
		rows.append(row)
	return rows


## 살아 있는 몬스터 중 count 마리를 한 번에 쓰러뜨린다 (쓰러짐 신호를 듣는 모든 곳 + 풀 반납). 부르는 시간과 다음 프레임 중 나쁜 쪽을 남긴다
func _mass_kill(count: int, rounds: int) -> Dictionary:
	var call_ms := 0.0
	var next_ms := 0.0
	for r: int in rounds:
		# 쓰러진 몬스터는 사라지는 연출 동안(Monster.DEATH_SEC) 아직 풀에 잡혀 있다 → 다시 채울 수는 처치 전에 센다
		var level := _battle._spawner.alive_count()
		var victims: Array[Monster] = []
		for node: Node in get_tree().get_nodes_in_group("monsters"):
			if victims.size() < count:
				victims.append(node as Monster)
		var t0 := Time.get_ticks_usec()
		for m: Monster in victims:
			m.take_damage(1.0e12)
		call_ms = maxf(call_ms, (Time.get_ticks_usec() - t0) / 1000.0)
		var f0 := Time.get_ticks_usec()
		await get_tree().process_frame
		next_ms = maxf(next_ms, (Time.get_ticks_usec() - f0) / 1000.0)
		await _hold(0.3, level, IMMORTAL_HP)
	return { "count": count, "call_ms": snappedf(call_ms, 0.01), "next_frame_ms": snappedf(next_ms, 0.01) }


## 앞으로 올 규모의 대역: 상한까지 계속 채우고(죽으면 바로 다시) · 타워 여러 대 · 원형 사격(필살기 대역)으로 투사체를 몰고 · 처치 이펙트가 쏟아진다
func _storm(sec: float, ring: int, every: float) -> Dictionary:
	var cap := int(GameDB.bal("max_monsters", 200))
	_fill(cap, 1.0)
	await _hold(0.75, cap, 1.0)
	_kills = 0
	var row := await _measure(sec, cap, 1.0, ring, every)
	row["kills_per_sec"] = snappedf(_kills / sec, 0.1)
	return row


## 폭풍을 오래 이어서 10초마다 p95 를 남긴다 (폰에서는 발열로 뒤로 갈수록 느려지는지 본다)
func _sustained(sec: float, ring: int, every: float) -> Array:
	var cap := int(GameDB.bal("max_monsters", 200))
	var rows: Array = []
	var done := 0.0
	while done < sec:
		var span := minf(10.0, sec - done)
		var row := await _measure(span, cap, 1.0, ring, every)
		row["at_sec"] = snappedf(done + span, 0.1)
		rows.append({ "at_sec": row["at_sec"], "avg_ms": row["avg_ms"], "p95_ms": row["p95_ms"], "max_ms": row["max_ms"] })
		done += span
	return rows


func _measure(sec: float, n: int, hp_mult: float, ring: int, every: float) -> Dictionary:
	var frames: Array[float] = []
	var draws := 0.0
	var objects := 0.0
	var projectiles := 0.0
	var parts := { "process": 0.0, "physics": 0.0, "draw_cpu": 0.0, "gpu": 0.0 }
	var screen := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	var t := 0.0
	var ring_t := 0.0
	var compiles := 0
	var spike_log: Array = []
	var seen_compiles := _pipeline_compiles()
	var seen_steps := Engine.get_physics_frames()
	var seen_made := _battle._projectile_pool._total_created
	var seen_kills := _kills
	var last := Time.get_ticks_usec()
	while t < sec:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		frames.append(ms)
		var dt := get_process_delta_time()
		t += dt
		var total_compiles := _pipeline_compiles()
		var compiled := total_compiles - seen_compiles
		seen_compiles = total_compiles
		compiles += compiled
		var made := _battle._projectile_pool._total_created
		if ms > 20.0 and spike_log.size() < 12:
			spike_log.append({ "at": snappedf(t, 0.01), "ms": snappedf(ms, 0.1), "pipeline_compiles": compiled,
					"physics_steps": Engine.get_physics_frames() - seen_steps, "projectiles_made": made - seen_made,
					"kills": _kills - seen_kills, "monsters": _battle._spawner.alive_count(), "projectiles": _battle._projectile_pool.active_count() })
		seen_steps = Engine.get_physics_frames()
		seen_made = made
		seen_kills = _kills
		_keep_alive()
		_fill(n, hp_mult)
		if ring > 0:
			ring_t -= dt
			if ring_t <= 0.0:
				ring_t = every
				for p: Player in _battle._players:
					p.fire_ring(ring)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		objects += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		projectiles += _battle._projectile_pool.active_count()
		parts["process"] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		parts["physics"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		parts["draw_cpu"] += RenderingServer.viewport_get_measured_render_time_cpu(screen) + RenderingServer.get_frame_setup_time_cpu()
		parts["gpu"] += RenderingServer.viewport_get_measured_render_time_gpu(screen)
		last = Time.get_ticks_usec()
	var c := float(frames.size())
	var sorted := frames.duplicate()
	sorted.sort()
	var total := 0.0
	for f: float in frames:
		total += f
	var median: float = sorted[int(c * 0.5)]
	var spikes := frames.filter(func(f: float) -> bool: return f > maxf(median * 3.0, 8.0)).size()
	for part: String in parts:
		parts[part] = snappedf(float(parts[part]) / c, 0.01)
	return { "monsters": _battle._spawner.alive_count(), "frames": int(c), "parts_ms": parts, "avg_ms": snappedf(total / c, 0.01),
			"p95_ms": snappedf(sorted[int(c * 0.95)], 0.01), "p99_ms": snappedf(sorted[int(c * 0.99)], 0.01),
			"max_ms": snappedf(sorted[-1], 0.01), "spikes": spikes, "draw_calls": roundi(draws / c),
			"objects": roundi(objects / c), "projectiles": snappedf(projectiles / c, 0.1),
			"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - _warm_nodes(), "warm_nodes": _warm_nodes(), "pipeline_compiles": compiles, "spike_log": spike_log }


## 덱의 타워를 숨겨 미리 지어 둔 노드 수: 덱 크기만큼 늘 있으므로, 몬스터 · 이펙트를 따라 늘어나는 노드(nodes)와 따로 센다
func _warm_nodes() -> int:
	var root := _battle.find_child("WarmTowers", true, false)
	return root.find_children("*", "", true, false).size() + 1 if root != null else 0


## 카메라를 맵 가장자리 여덟 곳으로 옮기며 새로 준비한 셰이더 수 (2026-12-17 S20+ 첫 판 50초쯤 사건 없이 두 번 47 · 61ms 멈춤:
## 자동 전투에서 카메라가 처음 보는 구역 — 리허설이 맵 전체를 한 번 비추게 해 0)
func _pan() -> Dictionary:
	var half := MapView.extent_of(_battle._layout)
	var home := _battle._cam.position
	_battle.set_process(false)
	var before := _pipeline_compiles()
	for p: Vector2 in [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(0.8, 0.8), Vector2(-0.8, 0.8),
			Vector2(0.0, -0.9), Vector2(0.0, 0.9), Vector2(-0.9, 0.0), Vector2(0.9, 0.0)]:
		_battle._cam.position = Vector3(p.x * half.x, 0.0, p.y * half.y) + _battle._cam_offset
		for i: int in 3:
			await RenderingServer.frame_post_draw
	var added := _pipeline_compiles() - before
	_battle._cam.position = home
	_battle.set_process(true)
	return { "pipelines": added }


## 지금까지 만든 그리기 파이프라인 수 (늘어난 만큼이 셰이더 준비 = 처음 보이는 그림 · 이펙트의 멈칫)
func _pipeline_compiles() -> int:
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)
			+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
			+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))


func _hold(sec: float, n: int, hp_mult: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()
		_keep_alive()
		_fill(n, hp_mult)


func _keep_alive() -> void:
	_battle._circle.hp = _battle._circle.max_hp
	for p: Player in _battle._players:
		p.hp = float(p.stats["max_hp"])
		p.downed = false


func _fill(n: int, hp_mult: float) -> void:
	var tries := 0
	while _battle._spawner.alive_count() < n and tries < n:
		_spawn(_ids[tries % _ids.size()], hp_mult)
		tries += 1


## 마법진 둘레 2.5~9 거리에 바로 세운다 (행군 없이 곧장 싸움)
func _spawn(id: String, hp_mult: float) -> Monster:
	var m := (_battle._monster_pools[id] as ObjectPool).acquire() as Monster
	if m == null:
		return null
	var c := _battle._circle.global_position
	var a := _rng.randf() * TAU
	var r := _rng.randf_range(2.5, 9.0)
	var at := Vector2(c.x + cos(a) * r, c.z + sin(a) * r)
	var layout := _battle._layout
	m.spawn(id, GameDB.get_monster(id), Vector3(at.x, layout.height_at(at), at.y), hp_mult, PackedVector2Array(), 4.0, layout)
	return m


func _release_all() -> void:
	for pool: ObjectPool in _battle._monster_pools.values():
		pool.release_all()


## 마법진 둘레 두 겹에 기본 타워를 돌려 가며 세운다 (설치 규칙 · 돈은 건너뛴다)
func _build_towers(count: int) -> void:
	var defs := Battle.deck_basic()
	var c := _battle._circle.global_position
	for i: int in count:
		var def: Dictionary = defs[i % defs.size()]
		var a := TAU * i / count
		var r := 4.5 if i % 2 == 0 else 7.0
		var at := Vector2(c.x + cos(a) * r, c.z + sin(a) * r)
		var tower := Tower.new()
		_battle._world.add_child(tower)
		tower.position = Vector3(at.x, _battle._layout.height_at(at), at.y)
		tower.setup(def, _battle._tower_stats(str(def["id"])), _battle._layout)
		_battle._towers.append(tower)


## 출전 덱의 타워(기본 + 특별)를 종류마다 하나씩 처음 지으며 걸린 시간을 잰다 (first_build: 그림 · 셰이더 · 불꽃 파편을 처음 준비하는 멈칫 —
## Battle.warm_tower_art 가 전투 시작으로 옮긴다). 지은 타워는 멈춰 두고(저절로 쏘지 않게) first_use 에 넘긴다 → { first, towers }
func _deck_towers() -> Dictionary:
	var defs: Array = Battle.deck_basic()
	defs.append_array(_battle._hero_defs.values())
	var c := _battle._circle.global_position
	var first := {}
	var towers := {}
	for i: int in defs.size():
		var def: Dictionary = defs[i]
		var id := str(def["id"])
		var a := TAU * i / defs.size()
		var at := Vector2(c.x + cos(a) * 6.0, c.z + sin(a) * 6.0)
		var t0 := Time.get_ticks_usec()
		var tower := Tower.new()
		_battle._world.add_child(tower)
		tower.position = Vector3(at.x, _battle._layout.height_at(at), at.y)
		tower.setup(def, _battle._tower_stats(id), _battle._layout)
		first[id] = { "call_ms": snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.01) }
		tower.process_mode = Node.PROCESS_MODE_DISABLED
		towers[id] = tower
	return { "first": first, "towers": towers }


## 전투 중에 처음 일어나는 일마다: 처음 한 번 + 세 번 더. extra_ms = 처음(부르기 + 다음 프레임) − 가장 빠른 반복.
## → { battle: 전투가 도는 중에 일어나는 일, window: 전투를 멈추고 여는 창 (보급 카드 · 일시정지 · 전투 정보 — again_ms 가 열 때마다 드는 값) }
func _first_use(towers: Dictionary) -> Dictionary:
	var out := {}
	var window := {}
	var hud := _battle._hud
	var player := _battle._players[0]
	var dummy := get_tree().get_nodes_in_group("monsters")[0] as Monster
	for id: String in towers:
		var tower: Tower = towers[id]
		out["tower_fire:" + id] = await _repeat(func() -> void:
			dummy.global_position = tower.global_position + Vector3(1.2, 0.0, 0.0)
			tower._cd = 0.0, func() -> void: tower._physics_process(0.016))
	out["hit_text"] = await _repeat(Callable(), func() -> void: dummy.take_damage(1.0))
	out["crit_text"] = await _repeat(Callable(), func() -> void: dummy.take_damage(1.0, null, true))
	var victim: Array[Monster] = []
	out["kill"] = await _repeat(func() -> void:
		victim.assign([_spawn(_ids[0], 1.0)]), func() -> void: victim[0].take_damage(1.0e12))
	out["hero_shot"] = await _repeat(Callable(), func() -> void: player.fire_ring(1))
	out["hero_hurt"] = await _repeat(func() -> void: player._invuln = 0.0, func() -> void: player.take_damage(1.0))
	if not _battle._skills._runs.is_empty():
		out["hero_skill"] = await _repeat(func() -> void: dummy.global_position = player.global_position + Vector3(1.0, 0.0, 0.0),
				func() -> void: _battle._skills.fire(_battle._skills._runs[0]))
	_phase("windows")
	window["supply_modal"] = await _repeat(Callable(), func() -> void: hud.show_upgrade(_battle._upgrades.roll(3), 10.0),
			func() -> void:
				hud.upgrade.cancel()
				hud.close_modal())
	window["pause_modal"] = await _repeat(Callable(), func() -> void: hud.show_pause(), func() -> void: hud.close_modal())
	window["details_modal"] = await _repeat(Callable(), func() -> void: _battle.show_details(), func() -> void: _battle.resume())
	_phase("first")
	out["boss_banner"] = await _repeat(Callable(), func() -> void: Events.boss_spawned.emit("golem_boss"))
	out["gate_warning"] = await _repeat(Callable(), func() -> void: _battle._spawner._warn({ "gate": "north", "start": 4.0 }, 0.0),
			func() -> void: hud.notices.update_warnings(INF))
	out["wave_banner"] = await _repeat(Callable(), func() -> void: Events.wave_started.emit(T.t("wave.boss")))
	return { "battle": out, "window": window }


## prepare (시간 밖) → act (부르는 시간) → 다음 프레임 → after (시간 밖, 창 닫기 등). 처음 1번 + REPEATS 번
const REPEATS := 3


func _repeat(prepare: Callable, act: Callable, after: Callable = Callable()) -> Dictionary:
	var totals: Array[float] = []
	var first := {}
	for k: int in 1 + REPEATS:
		await get_tree().process_frame
		if prepare.is_valid():
			prepare.call()
		var compiles := _pipeline_compiles()
		var t0 := Time.get_ticks_usec()
		act.call()
		var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
		var f0 := Time.get_ticks_usec()
		await get_tree().process_frame
		var frame_ms := (Time.get_ticks_usec() - f0) / 1000.0
		await get_tree().process_frame
		compiles = _pipeline_compiles() - compiles
		if after.is_valid():
			after.call()
		totals.append(call_ms + frame_ms)
		if k == 0:
			first = { "call_ms": snappedf(call_ms, 0.01), "frame_ms": snappedf(frame_ms, 0.01), "pipelines": compiles }
	var best := totals.slice(1).min() as float
	first["again_ms"] = snappedf(best, 0.01)
	first["extra_ms"] = snappedf(maxf(0.0, totals[0] - best), 0.01)
	return first

func _memory() -> Dictionary:
	return { "texture": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
			"video": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
			"static": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1) }


## 지금 메모리에 올라와 있는 그림을 큰 것부터 [경로, MB, 가로×세로] — 예산을 넘으면 여기서 무엇이 남았는지 본다. 첫 줄은 모두 더한 값
func _texture_top(count: int) -> Array:
	var rows: Array = []
	var total := 0.0
	var folders: Array[String] = ["res://art", "res://game"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub: String in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(sub))
		for file: String in DirAccess.get_files_at(folder):
			var path := folder.path_join(file.trim_suffix(".import"))
			if not file.ends_with(".import") or not ResourceLoader.has_cached(path):
				continue
			var texture := load(path) as Texture2D
			if texture == null:
				continue
			var mb := texture.get_image().get_data_size() / 1048576.0
			total += mb
			rows.append([path.trim_prefix("res://"), snappedf(mb, 0.01), "%d×%d" % [texture.get_width(), texture.get_height()]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return [["모두 %d장" % rows.size(), snappedf(total, 0.1), ""]] + rows.slice(0, count)


## gate 의 키 "<시나리오>.<값>" 마다 이 값 이하여야 한다. crowd 는 마지막(가장 많은) 줄, first_spawn 은 종류 중 가장 나쁜 것
func _gate(result: Dictionary, gate: Dictionary) -> Array:
	var crowd: Array = result["crowd"]
	var flat := { "crowd": crowd.back() if not crowd.is_empty() else {}, "storm": result["storm"], "memory": result["memory_mb"],
			"mass_kill": result["mass_kill"], "lobby": result["lobby"], "pan": result["pan"] }
	for scenario: String in ["first_spawn", "first_build", "first_use", "first_window"]:
		var worst := {}
		for id: String in result[scenario]:
			for k: String in result[scenario][id]:
				worst[k] = maxf(float(worst.get(k, 0.0)), float(result[scenario][id][k]))
		flat[scenario] = worst
	var over: Array = []
	for key: String in gate:
		if key.begins_with("_"):
			continue
		var parts := key.split(".")
		var value: Variant = (flat.get(parts[0], {}) as Dictionary).get(parts[1])
		if value == null:
			over.append("%s: 측정값 없음" % key)
		elif float(value) > float(gate[key]):
			over.append("%s = %s > %s" % [key, str(value), str(gate[key])])
	return over


func _arg_float(flag: String) -> float:
	var args := OS.get_cmdline_user_args()
	var i := args.find(flag)
	return float(args[i + 1]) if i >= 0 and i + 1 < args.size() else 0.0


## 사용자 인자 "--이름=값" 의 값 (없으면 fallback)
func _arg_text(flag: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(flag + "="):
			return a.get_slice("=", 1)
	return fallback
