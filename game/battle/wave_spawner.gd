## 웨이브 스포너: data/waves.json 의 시간표대로 맵의 관문에서 몬스터를 만들고, 몬스터는 관문의 길을 따라 행군한다.
## 웨이브가 시작되기 warn_sec 초 전에 어느 관문에서 오는지 예고한다 (Events.gate_warning).
class_name WaveSpawner
extends Node

const TAG := "Spawner"

var _entries: Array = []
var _pools: Dictionary = {}
var _layout: MapLayout
var _max_monsters := 200
var _reserved_boss := ""
var _stage_id := ""
## 동시 등장 상한으로 생략된 개체 수. 한 판 단위의 부하·밸런스 검증에 쓴다.
var skipped_at_cap := 0
var _hp_scale := 1.0
## 스테이지 난이도: 몬스터 체력 배수 · 등장 빠르기 배수 (set_stage)
var _hp_mul := 1.0
var _rate_mul := 1.0
var _opening_share := 1.0
var _ramp_start := 0.0
var _ramp_end := 0.0
var _duration := 300.0
var _warn_sec := 4.0
var _lane_spread := 0.9
var _aggro_radius := 4.0
var _rng := RandomNumberGenerator.new()
## 태어난 몸에 덧입힐 것 (무한 모드: NightWatch). func(몬스터, 시간표 줄)
var dresser := Callable()


func setup(entries: Array, pools: Dictionary, layout: MapLayout, max_monsters: int, hp_scale: float, duration: float,
		march: Dictionary) -> void:
	_pools = pools
	_layout = layout
	_reserved_boss = ""
	for entry: Dictionary in entries:
		if GameDB.monsters.get(GameDB.FROST.role_id(str(entry.monster)),{}).get("is_boss",false):
			_reserved_boss = str(entry.monster)
			break
	_max_monsters = max_monsters
	skipped_at_cap = 0
	_hp_scale = hp_scale
	_duration = maxf(1.0, duration)
	_warn_sec = maxf(0.0, float(march.get("warn_sec", _warn_sec)))
	_lane_spread = clampf(float(march.get("lane_spread", _lane_spread)), 0.0, 1.0)
	_aggro_radius = maxf(0.0, float(march.get("aggro_radius", _aggro_radius)))
	_rng.randomize()
	append(entries)


## 시간표를 더한다 (무한 모드가 고리마다 다음 고리를). 줄에 hp · rate 가 있으면 그 줄만 체력 · 빠르기 배수
func append(entries: Array) -> void:
	_entries = _entries.filter(func(e: Dictionary) -> bool: return not e["_done"])
	for e: Dictionary in entries:
		var copy: Dictionary = e.duplicate()
		copy["_next"] = float(e["start"])
		copy["_done"] = false
		copy["_warned"] = false
		copy["_gates"] = []
		_entries.append(copy)


## 아직 끝나지 않은 줄 수 (테스트)
func pending_entries() -> int:
	return _entries.filter(func(e: Dictionary) -> bool: return not e["_done"]).size()


## 스테이지 난이도 (stages.csv hp_mul · rate_mul)
func set_stage(hp_mul: float, rate_mul: float, pressure: Dictionary = {}, stage_id := "") -> void:
	_stage_id = stage_id
	_hp_mul = maxf(0.1, hp_mul)
	_rate_mul = maxf(0.2, rate_mul)
	_opening_share = clampf(float(pressure.get("opening_share", 1.0)), 0.0, 1.0)
	_ramp_start = float(pressure.get("ramp_start", 0.0))
	_ramp_end = float(pressure.get("ramp_end", 0.0))


## 일반병의 스테이지 추가 체력만 완만하게 적용한다. 정예·보스와 무한 모드의 배수는 유지.
func spawn_health(monster_id: String, elapsed: float) -> float:
	var mult := _hp_mul
	if _hp_mul > 1.0 and elapsed < _ramp_end and _ramp_end > _ramp_start and monster_id in ["slime", "goblin", "thorn_snail", "axe_mantis"]:
		var share := lerpf(_opening_share, 1.0, smoothstep(_ramp_start, _ramp_end, elapsed))
		mult = lerpf(1.0, _hp_mul, share)
	return (1.0 + _hp_scale * elapsed / _duration) * mult


func update(elapsed: float) -> void:
	for e: Dictionary in _entries:
		if not e["_warned"] and elapsed >= float(e["start"]) - _warn_sec:
			_warn(e, elapsed)
		if e["_done"] or elapsed < e["_next"]:
			continue
		if elapsed >= float(e["end"]):
			e["_done"] = true
			continue
		var label := str(e.get("label", "")).strip_edges()
		if not label.is_empty() and is_equal_approx(e["_next"], float(e["start"])):
			Events.wave_started.emit(T.t(label) if T.has(label) else label)
		var gates: Array = e["_gates"]
		for i: int in int(e["count"]):
			if not gates.is_empty():
				call_one(e, elapsed, gates[_rng.randi_range(0, gates.size() - 1)])
		if e.get("once", false):
			e["_done"] = true
		else:
			e["_next"] += interval_at(e, float(e["_next"]))


## ramp 가 1보다 작은 줄은 그 비율의 빠르기로 시작해 끝날 때 적힌 간격이 된다 (점점 몰려온다).
func interval_at(entry: Dictionary, at: float) -> float:
	var rate := _rate_mul * float(entry.get("rate", 1.0))
	var ramp := float(entry.get("ramp", 1.0))
	if ramp < 1.0:
		rate *= lerpf(ramp, 1.0, smoothstep(float(entry.start), float(entry.end), at))
	return float(entry.interval) / maxf(0.01, rate)


func alive_count() -> int:
	var n := 0
	for pool: ObjectPool in _pools.values():
		n += pool.active_count()
	return n


## 관문은 예고 시점에 한 번 정한다 ("random" 이면 이 웨이브 내내 같은 관문). 예고한 관문과 실제 관문이 항상 같다.
func _warn(e: Dictionary, elapsed: float) -> void:
	e["_warned"] = true
	var gate_key := str(e.get("gate", MapLayout.GATE_ALL))
	var ids := _layout.resolve(gate_key, _rng) if _layout != null else ([] as Array[String])
	if ids.is_empty():
		GameLog.warn_once("gate:" + gate_key, TAG, "관문 '%s' 을 찾을 수 없어 웨이브를 건너뜀" % gate_key)
		e["_done"] = true
		return
	e["_gates"] = ids
	if e.get("silent", false):
		return
	var warnings: Array[Dictionary] = []
	for id: String in ids:
		var p := _layout.gate_position(id)
		warnings.append({ "id": id, "name": _layout.gate_name(id), "text_id": _layout.gate_text(id),
				"position": Vector3(p.x, _layout.height_at(p), p.y) })
	Events.gate_warning.emit(warnings, maxf(0.0, float(e["start"]) - elapsed))


## 관문에서 한 마리를 세운다 (시간표 · 틈의 문지기). entry = 시간표 한 줄 { monster, hp, main_road … }. 상한 · 길이 없으면 null
func call_one(entry: Dictionary, elapsed: float, gate_id: String) -> Monster:
	var monster_id := str(entry["monster"])
	var leave_slot := not _reserved_boss.is_empty() and monster_id != _reserved_boss
	if alive_count() >= _max_monsters - int(leave_slot):
		skipped_at_cap += 1
		GameLog.warn_once("cap", TAG, "동시 몬스터 상한(%d) 도달 — 일부 생성 생략" % _max_monsters)
		return null
	var pool: ObjectPool = _pools.get(monster_id)
	if pool == null:
		GameLog.warn_once("nopool:" + monster_id, TAG, "'%s' 풀 없음" % monster_id)
		return null
	var path := _layout.march(gate_id, _rng, _rng.randf_range(-1.0, 1.0) * _lane_spread * float(_layout.outer(gate_id)), bool(entry.get("main_road", false)))
	if path.is_empty():
		return null
	var m := pool.acquire() as Monster
	if m == null:
		return null
	if monster_id == _reserved_boss:
		_reserved_boss = ""
	var start := path[0]
	m.spawn(monster_id, GameDB.keeper_def(monster_id) if entry.get("keeper", false) else GameDB.foe_def(_stage_id, monster_id),
			Vector3(start.x, _layout.height_at(start), start.y), spawn_health(monster_id, elapsed) * float(entry.get("hp", 1.0)),
			path, _aggro_radius, _layout)
	if dresser.is_valid():
		dresser.call(m, entry)
	Events.gate_spawned.emit(gate_id)
	return m


## 쓰러진 자리에서 작은 조각을 세운다 (분열). 골드 없이 남은 길을 이어 걷는다
func spawn_shard(from: Dictionary) -> Monster:
	var id := str(from["id"])
	var pool: ObjectPool = _pools.get(id)
	var path: PackedVector2Array = from["path"]
	if pool == null or path.is_empty() or alive_count() >= _max_monsters:
		return null
	var m := pool.acquire() as Monster
	if m == null:
		return null
	var def := GameDB.shard_def(_stage_id, id)
	m.spawn(id, def, Vector3(path[0].x, _layout.height_at(path[0]), path[0].y), float(from["hp"]) / maxf(1.0, float(def["max_hp"])), path, _aggro_radius, _layout)
	return m
