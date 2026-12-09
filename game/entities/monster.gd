## 몬스터 (풀링 대상). 수치는 전부 data/monsters.json 에서 온다.
class_name Monster
extends Node3D

const HIT_FLASH_SEC := 0.08
const SPRITE_HEIGHT_PER_RADIUS := 4.5
const ATTACK_POSE_SEC := 0.35
const HIT_TINT := Color(1.0, 0.55, 0.55)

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
var _sprite: SpriteVisual
var _visual_id := ""
var _slow_ratio := 0.0
var _slow_t := 0.0


## hp_mult: 시간이 지날수록 강해지는 보정
func spawn(id: String, def: Dictionary, pos: Vector3, hp_mult: float) -> void:
	monster_id = id
	_def = def
	max_hp = float(def.get("max_hp", 1.0)) * maxf(0.1, hp_mult)
	hp = max_hp
	hit_radius = float(def.get("radius", 0.5))
	_base_color = Visuals.parse_color(def.get("color"), Color.WHITE)
	_attack_cd = 0.0
	_slow_ratio = 0.0
	_slow_t = 0.0
	_target = null
	_alive = true
	_build_visual()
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


## 여러 감속이 겹치면 가장 강한 것만 적용
func apply_slow(ratio: float, sec: float) -> void:
	if not _alive or sec <= 0.0:
		return
	_slow_ratio = maxf(_slow_ratio if _slow_t > 0.0 else 0.0, clampf(ratio, 0.0, 0.9))
	_slow_t = maxf(_slow_t, sec)


func current_speed() -> float:
	var base := float(_def.get("move_speed", 1.0))
	return base * (1.0 - _slow_ratio) if _slow_t > 0.0 else base


func take_damage(amount: float, _source: Node = null) -> void:
	if not _alive or amount <= 0.0 or is_nan(amount):
		return
	hp -= amount
	_flash = HIT_FLASH_SEC
	if hp <= 0.0:
		_die()


func _die() -> void:
	_alive = false
	Events.monster_killed.emit(monster_id, global_position, int(_def.get("xp", 0)), int(_def.get("gold", 0)))
	ObjectPool.release_self(self)


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	_update_flash(delta)
	_slow_t = maxf(0.0, _slow_t - delta)
	_retarget_cd -= delta
	if _retarget_cd <= 0.0 or not _is_valid_target(_target):
		_target = _pick_target()
		_retarget_cd = 0.5
	if _target == null:
		return
	var to_target := _target.global_position - global_position
	to_target.y = 0.0
	var reach := float(_def.get("attack_range", 0.5)) + hit_radius + float(_target.get("hit_radius"))
	if _sprite != null:
		_sprite.face(to_target.x)
	if to_target.length() > reach:
		global_position += to_target.normalized() * current_speed() * delta
		return
	_attack_cd -= delta
	if _attack_cd <= 0.0:
		_attack_cd = float(_def.get("attack_interval", 1.0))
		_target.take_damage(float(_def.get("damage", 0.0)), self)
		if _sprite != null:
			_sprite.play_once(&"attack", ATTACK_POSE_SEC)


## target 이 "player" 면 가장 가까운 살아있는 용사, 없으면 마법진으로.
func _pick_target() -> Node3D:
	if _def.get("target") == "player":
		var best: Node3D = null
		var best_d := INF
		for p: Node3D in get_tree().get_nodes_in_group("players"):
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
		if _sprite != null:
			_sprite.modulate = HIT_TINT if _flash > 0.0 else Color.WHITE
		else:
			Visuals.set_color(_mesh, Color.WHITE if _flash > 0.0 else _base_color)


func _build_visual() -> void:
	if _visual_id != monster_id:
		_visual_id = monster_id
		_sprite = SpriteVisual.create(monster_id, hit_radius * SPRITE_HEIGHT_PER_RADIUS)
		if _sprite != null:
			add_child(_sprite)
	if _sprite != null:
		_sprite.modulate = Color.WHITE
		_sprite.set_base_anim(&"idle")
		return
	if _mesh == null:
		_mesh = Visuals.sphere(hit_radius, _base_color)
		add_child(_mesh)
	Visuals.resize_sphere(_mesh, hit_radius)
	Visuals.set_color(_mesh, _base_color)
