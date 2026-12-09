## 몬스터 (풀링 대상). 수치는 전부 data/monsters.json 에서 온다.
class_name Monster
extends Node3D

const HIT_FLASH_SEC := 0.08

var monster_id: String = ""
var hit_radius: float = 0.5
var max_hp: float = 1.0
var hp: float = 1.0
var _def: Dictionary = {}
var _alive := false
var _attack_cd := 0.0
var _flash := 0.0
var _base_color := Color.WHITE
var _target: Node3D
var _retarget_cd := 0.0
var _mesh: MeshInstance3D


## hp_mult: 시간이 지날수록 강해지는 보정
func spawn(id: String, def: Dictionary, pos: Vector3, hp_mult: float) -> void:
	monster_id = id
	_def = def
	max_hp = float(def.get("max_hp", 1.0)) * maxf(0.1, hp_mult)
	hp = max_hp
	hit_radius = float(def.get("radius", 0.5))
	_base_color = Visuals.parse_color(def.get("color"), Color.WHITE)
	_attack_cd = 0.0
	_target = null
	_alive = true
	_rebuild_mesh()
	global_position = pos
	add_to_group("monsters")
	if def.get("is_boss", false):
		Events.boss_spawned.emit(id)


func on_despawn() -> void:
	_alive = false
	_target = null
	if is_in_group("monsters"):
		remove_from_group("monsters")


func is_alive() -> bool:
	return _alive


func take_damage(amount: float, _source: Node = null) -> void:
	if not _alive or amount <= 0.0 or is_nan(amount):
		return
	hp -= amount
	_flash = HIT_FLASH_SEC
	if hp <= 0.0:
		_die()


func _die() -> void:
	_alive = false
	Events.monster_killed.emit(monster_id, global_position, int(_def.get("xp", 0)))
	ObjectPool.release_self(self)


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	_update_flash(delta)
	_retarget_cd -= delta
	if _retarget_cd <= 0.0 or not _is_valid_target(_target):
		_target = _pick_target()
		_retarget_cd = 0.5
	if _target == null:
		return
	var to_target := _target.global_position - global_position
	to_target.y = 0.0
	var reach := float(_def.get("attack_range", 0.5)) + hit_radius + float(_target.get("hit_radius"))
	if to_target.length() > reach:
		global_position += to_target.normalized() * float(_def.get("move_speed", 1.0)) * delta
		return
	_attack_cd -= delta
	if _attack_cd <= 0.0:
		_attack_cd = float(_def.get("attack_interval", 1.0))
		_target.take_damage(float(_def.get("damage", 0.0)), self)


## target 이 "player" 면 가장 가까운 살아있는 용사, 없으면 마법진으로.
func _pick_target() -> Node3D:
	if _def.get("target") == "player":
		var best: Node3D = null
		var best_d := INF
		for p in get_tree().get_nodes_in_group("players"):
			if _is_valid_target(p):
				var d: float = global_position.distance_squared_to(p.global_position)
				if d < best_d:
					best_d = d
					best = p
		if best != null:
			return best
	var circle := get_tree().get_first_node_in_group("circle") as Node3D
	return circle if _is_valid_target(circle) else null


func _is_valid_target(t: Node) -> bool:
	return t != null and is_instance_valid(t) and t.has_method("take_damage") \
		and (not t.has_method("is_targetable") or t.is_targetable())


func _update_flash(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		Visuals.set_color(_mesh, Color.WHITE if _flash > 0.0 else _base_color)


func _rebuild_mesh() -> void:
	if _mesh != null and is_instance_valid(_mesh):
		if is_equal_approx(_mesh.position.y, hit_radius):   # 같은 종류 재사용: 색만 되돌림
			Visuals.set_color(_mesh, _base_color)
			return
		_mesh.queue_free()
	_mesh = Visuals.sphere(hit_radius, _base_color)
	add_child(_mesh)
