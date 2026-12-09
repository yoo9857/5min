## 웨이브 스포너: data/waves.json 의 시간표대로 마법진 바깥 원 위에서 몬스터를 만든다.
class_name WaveSpawner
extends Node

const TAG := "Spawner"

var _entries: Array = []          # [{def..., "_next": float, "_done": bool}]
var _pools: Dictionary = {}       # monster id -> ObjectPool
var _spawn_radius := 13.0
var _max_monsters := 200
var _hp_scale := 1.0              # 300초 동안 체력이 (1 + _hp_scale)배까지
var _duration := 300.0
var _rng := RandomNumberGenerator.new()


func setup(entries: Array, pools: Dictionary, spawn_radius: float, max_monsters: int, hp_scale: float, duration: float) -> void:
	_pools = pools
	_spawn_radius = spawn_radius
	_max_monsters = max_monsters
	_hp_scale = hp_scale
	_duration = maxf(1.0, duration)
	_rng.randomize()
	for e in entries:
		var copy: Dictionary = e.duplicate()
		copy["_next"] = float(e["start"])
		copy["_done"] = false
		_entries.append(copy)


func update(elapsed: float) -> void:
	for e in _entries:
		if e["_done"] or elapsed < e["_next"]:
			continue
		if elapsed >= float(e["end"]):
			e["_done"] = true
			continue
		if e.has("label") and is_equal_approx(e["_next"], float(e["start"])):
			Events.wave_started.emit(e["label"])
		for i in int(e["count"]):
			_spawn_one(e["monster"], elapsed)
		if e.get("once", false):
			e["_done"] = true
		else:
			e["_next"] += float(e["interval"])


func alive_count() -> int:
	var n := 0
	for pool in _pools.values():
		n += pool.active_count()
	return n


func _spawn_one(monster_id: String, elapsed: float) -> void:
	if alive_count() >= _max_monsters:
		GameLog.warn_once("cap", TAG, "동시 몬스터 상한(%d) 도달 — 일부 생성 생략" % _max_monsters)
		return
	var pool: ObjectPool = _pools.get(monster_id)
	if pool == null:
		GameLog.warn_once("nopool:" + monster_id, TAG, "'%s' 풀 없음" % monster_id)
		return
	var m := pool.acquire() as Monster
	if m == null:
		return
	var angle := _rng.randf() * TAU
	var pos := Vector3(cos(angle), 0.0, sin(angle)) * _spawn_radius
	m.spawn(monster_id, GameDB.get_monster(monster_id), pos, 1.0 + _hp_scale * elapsed / _duration)
