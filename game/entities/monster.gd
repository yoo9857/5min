## 몬스터 (풀링 대상). 수치는 전부 data/monsters.json 에서 온다.
class_name Monster
extends Node3D

const HIT_FLASH_SEC := 0.13
const WOUND_SEC := 1.35
const WOUNDED_GROUP := &"wounded_monsters"
const SPRITE_HEIGHT_PER_RADIUS := 4.5
const ATTACK_POSE_SEC := 0.35
const HIT_TINT := Color(1.2, 0.56, 0.48)
const CRIT_TINT := Color(1.4, 0.93, 0.48)
const WAYPOINT_REACH := 0.6

var monster_id: String = ""
var hit_radius: float = 0.5
var max_hp: float = 1.0
var hp: float = 1.0
var wound_age := WOUND_SEC
var previous_ratio := 1.0
var critical_hit := false
var visual_height := 0.0
var elite := false
var _def: Dictionary = {}
var _alive := false
var _attack_cd := 0.0
var _flash := 0.0
var _base_color := Color.WHITE
var _target: Node3D
var _retarget_cd := 0.0
var _mesh: MeshInstance3D
var _sprite: SpriteVisual
var _shadow: MeshInstance3D
var _visual_id := ""
var _slow_ratio := 0.0
var _slow_t := 0.0
var _path := PackedVector2Array()
var _path_i := 0
var _aggro_radius := 0.0
var _layout: MapLayout
var _arrival := 0.0
var _exit_index := 0
var _rest_offset := 0.0


## hp_mult: 시간이 지날수록 강해지는 보정
## path: 관문에서 마법진까지 걸어갈 길 (비어 있으면 바로 목표로). 용사를 노리는 몬스터는 aggro_radius 안에 용사가 오면 길을 버리고 쫓는다.
func spawn(id: String, def: Dictionary, pos: Vector3, hp_mult: float, path := PackedVector2Array(), aggro_radius := 0.0, layout: MapLayout = null) -> void:
	_layout = layout if layout != null else GameDB.map_layout
	monster_id = id
	_def = def
	max_hp = float(def.get("max_hp", 1.0)) * maxf(0.1, hp_mult)
	hp = max_hp
	hit_radius = float(def.get("radius", 0.5))
	_base_color = Visuals.parse_color(def.get("color"), Color.WHITE)
	_flash = 0.0
	wound_age = WOUND_SEC
	previous_ratio = 1.0
	critical_hit = false
	elite = bool(def.get("is_elite", false))
	_attack_cd = 0.0
	_slow_ratio = 0.0
	_slow_t = 0.0
	_target = null
	_path = path
	_path_i = 1 if path.size() > 1 else path.size()
	_aggro_radius = aggro_radius
	_alive = true
	_build_visual()
	global_position = pos
	_exit_index = 0
	if _sprite != null and visual_height > 0.0 and is_marching():
		_face_exit()
		_arrival = 1.0
		_show_arrival()
	add_to_group("monsters")
	if def.get("is_boss", false):
		Events.boss_spawned.emit(id)
		Events.boss_hp_changed.emit(hp, max_hp)


func on_despawn() -> void:
	if _arrival > 0.0:
		_arrival = 0.0
		_show_arrival()
	_alive = false
	_target = null
	if is_in_group(WOUNDED_GROUP):
		remove_from_group(WOUNDED_GROUP)
	if is_in_group("monsters"):
		remove_from_group("monsters")


func is_alive() -> bool:
	return _alive


func is_marching() -> bool:
	return _path_i < _path.size()


## 여러 감속이 겹치면 가장 강한 것만 적용
func apply_slow(ratio: float, sec: float) -> void:
	if not _alive or sec <= 0.0:
		return
	_slow_ratio = maxf(_slow_ratio if _slow_t > 0.0 else 0.0, clampf(ratio, 0.0, 0.9))
	_slow_t = maxf(_slow_t, sec)


func current_speed() -> float:
	var base := float(_def.get("move_speed", 1.0))
	return base * (1.0 - _slow_ratio) if _slow_t > 0.0 else base


func take_damage(amount: float, _source: Node = null, crit := false) -> void:
	if not _alive or amount <= 0.0 or is_nan(amount):
		return
	if wound_age >= HIT_FLASH_SEC:
		previous_ratio = hp / maxf(0.01, max_hp)
	hp -= amount
	Events.monster_hit.emit(global_position, amount, crit)
	critical_hit = crit
	_flash = HIT_FLASH_SEC
	if _def.get("is_boss", false):
		Events.boss_hp_changed.emit(maxf(0.0, hp), max_hp)
	elif hp > 0.0:
		wound_age = 0.0
		if not is_in_group(WOUNDED_GROUP):
			add_to_group(WOUNDED_GROUP)
	if hp <= 0.0:
		_die()


func _die() -> void:
	_alive = false
	Events.monster_killed.emit(monster_id, global_position, int(_def.get("gold", 0)))
	ObjectPool.release_self(self)


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	if _arrival > 0.0:
		_arrival = maxf(0.0, _arrival - delta / (0.54 if visual_height > 3.0 else 0.32))
		_show_arrival()
	_update_flash(delta)
	_slow_t = maxf(0.0, _slow_t - delta)
	_retarget_cd -= delta
	if _retarget_cd <= 0.0 or not _is_valid_target(_target):
		_target = _pick_target()
		_retarget_cd = 0.5
	if is_marching():
		if _sees_player():
			_path_i = _path.size()
		else:
			_march(delta)
			return
	if _target == null:
		return
	var to_target := _target.global_position - global_position
	to_target.y = 0.0
	var reach := float(_def.get("attack_range", 0.5)) + hit_radius + float(_target.get("hit_radius"))
	if _sprite != null:
		_sprite.face(to_target.x)
	if to_target.length() > reach:
		global_position += to_target.normalized() * current_speed() * delta
		_snap_to_ground()
		return
	_attack_cd -= delta
	if _attack_cd <= 0.0:
		_attack_cd = float(_def.get("attack_interval", 1.0))
		Events.monster_attacked.emit(monster_id, global_position, _target.global_position)
		_target.take_damage(float(_def.get("damage", 0.0)), self)
		if _sprite != null:
			_sprite.play_once(&"attack", ATTACK_POSE_SEC)


## 관문 직후의 짧은 차선 보정점에서 좌우로 뒤집히지 않도록 출구 너머 첫 걸음을 본다.
func _face_exit() -> void:
	var distance := maxf(1.9, current_speed() * 0.65 + WAYPOINT_REACH)
	_exit_index = 1
	while _exit_index + 1 < _path.size() and _path[0].distance_to(_path[_exit_index]) < distance:
		_exit_index += 1
	var dx := _path[_exit_index].x - _path[0].x
	_sprite.flip_h = dx < 0.0 if absf(dx) > 0.05 else _path[0].x > _path[-1].x


## 관문 중심에서 걸어 나오며 발이 길에 닿는다. 경로와 판정은 처음부터 실제 위치를 쓴다.
func _show_arrival() -> void:
	var emerge := smoothstep(0.0, 1.0, 1.0 - _arrival)
	var initial := minf(0.54, 1.32 / visual_height)
	var factor := lerpf(initial, 1.0, emerge)
	var lift := (1.42 - 0.5 * initial * visual_height) * (1.0 - emerge)
	_sprite.scale = Vector3.ONE * factor
	_sprite.offset.y = _rest_offset + lift / (_sprite.pixel_size * factor)
	_sprite.set_alpha(smoothstep(0.0, 0.47, 1.0 - _arrival) * 0.85 + 0.15)
	_shadow.scale = Vector3.ONE * hit_radius * 2.4 * factor


func _march(delta: float) -> void:
	var goal := _path[_path_i]
	var to_goal := Vector2(goal.x - global_position.x, goal.y - global_position.z)
	if to_goal.length() <= WAYPOINT_REACH:
		_path_i += 1
		return
	if _sprite != null and _path_i > _exit_index:
		_sprite.face(to_goal.x)
	var step := to_goal.normalized() * minf(current_speed() * delta, to_goal.length())
	global_position += Vector3(step.x, 0.0, step.y)
	_snap_to_ground()


func _snap_to_ground() -> void:
	global_position.y = _layout.height_at(Vector2(global_position.x, global_position.z))


func _sees_player() -> bool:
	if _aggro_radius <= 0.0 or _target == null or not _target.is_in_group("players"):
		return false
	return global_position.distance_to(_target.global_position) <= _aggro_radius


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
	if wound_age < WOUND_SEC:
		wound_age += delta
		if wound_age >= WOUND_SEC:
			remove_from_group(WOUNDED_GROUP)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		var strength := smoothstep(0.0, 0.74, _flash / HIT_FLASH_SEC)
		if _sprite != null:
			_sprite.set_tint(Color.WHITE.lerp(CRIT_TINT if critical_hit else HIT_TINT, strength))
		else:
			Visuals.set_color(_mesh, _base_color.lerp(Color.WHITE, strength))


func _build_visual() -> void:
	if _visual_id != monster_id:
		_visual_id = monster_id
		visual_height = hit_radius * SPRITE_HEIGHT_PER_RADIUS * float(GameDB.bal("visual.monster_scale", 1.0))
		_sprite = SpriteVisual.create(monster_id, visual_height)
		if _sprite != null:
			_rest_offset = _sprite.offset.y
			add_child(_sprite)
		if _shadow == null:
			_shadow = Visuals.blob_shadow(1.0, 0.5)
			add_child(_shadow)
		_shadow.scale = Vector3.ONE * hit_radius * 2.4
	if _sprite != null:
		_sprite.set_tint(Color.WHITE)
		_sprite.set_alpha(1.0)
		_sprite.set_base_anim(&"idle")
		return
	if _mesh == null:
		_mesh = Visuals.sphere(hit_radius, _base_color)
		add_child(_mesh)
	Visuals.resize_sphere(_mesh, hit_radius)
	Visuals.set_color(_mesh, _base_color)
