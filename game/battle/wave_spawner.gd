## 웨이브 스포너: data/waves.json 의 시간표대로 맵의 관문에서 몬스터를 만들고, 몬스터는 관문의 길을 따라 행군한다.
## 웨이브가 시작되기 warn_sec 초 전에 어느 관문에서 오는지 예고한다 (Events.gate_warning).
class_name WaveSpawner
extends Node

const TAG := "Spawner"

var _entries: Array = []
var _pools: Dictionary = {}
var _layout: MapLayout
var _max_monsters := 200
var _hp_scale := 1.0
## 스테이지 난이도: 몬스터 체력 배수 · 등장 빠르기 배수 (set_stage)
var _hp_mul := 1.0
var _rate_mul := 1.0
var _duration := 300.0
var _warn_sec := 4.0
var _lane_spread := 0.9
var _aggro_radius := 4.0
var _rng := RandomNumberGenerator.new()


func setup(entries: Array, pools: Dictionary, layout: MapLayout, max_monsters: int, hp_scale: float, duration: float,
		march: Dictionary) -> void:
	_pools = pools
	_layout = layout
	_max_monsters = max_monsters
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
func set_stage(hp_mul: float, rate_mul: float) -> void:
	_hp_mul = maxf(0.1, hp_mul)
	_rate_mul = maxf(0.2, rate_mul)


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
			e["_next"] += float(e["interval"]) / (_rate_mul * float(e.get("rate", 1.0)))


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
	var warnings: Array[Dictionary] = []
	for id: String in ids:
		var p := _layout.gate_position(id)
		warnings.append({ "id": id, "name": _layout.gate_name(id), "position": Vector3(p.x, _layout.height_at(p), p.y) })
	Events.gate_warning.emit(warnings, maxf(0.0, float(e["start"]) - elapsed))


func _spawn_one(monster_id: String, elapsed: float, gate_id: String, entry_hp: float = 1.0) -> void:
	if alive_count() >= _max_monsters:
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
	var start := path[0]
	m.spawn(monster_id, GameDB.get_monster(monster_id), Vector3(start.x, _layout.height_at(start), start.y), (1.0 + _hp_scale * elapsed / _duration) * _hp_mul * entry_hp,
			path, _aggro_radius, _layout)
	Events.gate_spawned.emit(gate_id)
