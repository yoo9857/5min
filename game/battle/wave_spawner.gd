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


func setup(entries: Array, pools: Dictionary, layout: MapLayout, max_monsters: int, hp_scale: float, duration: float,
		march: Dictionary) -> void:
	_pools = pools
	_layout = layout
	_reserved_boss = ""
	for entry: Dictionary in entries:
		if GameDB.monsters.get(entry.monster,{}).get("is_boss",false):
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
func set_stage(hp_mul: float, rate_mul: float, pressure: Dictionary = {}) -> void:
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
				_spawn_one(e["monster"], elapsed, gates[_rng.randi_range(0, gates.size() - 1)], float(e.get("hp", 1.0)))
		if e.get("once", false):
			e["_done"] = true
		else:
			e["_next"] += interval_at(e, float(e["_next"]))


## 첫 추격대가 정예와 겹치는 전장만 초반 간격을 벌리고 시간표의 정상 간격으로 복귀한다.
func interval_at(entry: Dictionary, at: float) -> float:
	var rate := _rate_mul * float(entry.get("rate", 1.0))
	var intro := float(entry.get("intro_seconds", 0.0))
	if intro > 0.0:
		var t := smoothstep(0.0, intro, at - float(entry.start))
		rate *= lerpf(float(entry.intro_rate), 1.0, t)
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
		warnings.append({ "id": id, "name": _layout.gate_name(id), "text_id": "pass_" + id if _layout.snowbound() else id,
				"position": Vector3(p.x, _layout.height_at(p), p.y) })
	Events.gate_warning.emit(warnings, maxf(0.0, float(e["start"]) - elapsed))


func _spawn_one(monster_id: String, elapsed: float, gate_id: String, entry_hp: float = 1.0) -> void:
	var leave_slot := not _reserved_boss.is_empty() and monster_id != _reserved_boss
	if alive_count() >= _max_monsters - int(leave_slot):
		skipped_at_cap += 1
		GameLog.warn_once("cap", TAG, "동시 몬스터 상한(%d) 도달 — 일부 생성 생략" % _max_monsters)
		return
	var pool: ObjectPool = _pools.get(monster_id)
	if pool == null:
		GameLog.warn_once("nopool:" + monster_id, TAG, "'%s' 풀 없음" % monster_id)
		return
	var path := _layout.march(gate_id, _rng, _rng.randf_range(-1.0, 1.0) * _lane_spread)
	if path.is_empty():
		return
	var m := pool.acquire() as Monster
	if m == null:
		return
	if monster_id == _reserved_boss:
		_reserved_boss = ""
	var start := path[0]
	m.spawn(monster_id, GameDB.get_monster(monster_id), Vector3(start.x, _layout.height_at(start), start.y), spawn_health(monster_id, elapsed) * entry_hp,
			path, _aggro_radius, _layout)
	Events.gate_spawned.emit(gate_id)
