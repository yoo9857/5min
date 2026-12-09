## 꼬마 용사. 이동은 PlayerInput, 공격은 자동.
## 능력치는 stats 딕셔너리 하나에 모아 두고 성장 카드가 이걸 고친다.
class_name Player
extends Node3D

const TAG := "Player"
const SPRITE_HEIGHT := 2.8
const ATTACK_POSE_SEC := 0.25
const DOWNED_TINT := Color(0.35, 0.35, 0.35)

var class_id: String = ""
var stats: Dictionary = {}
var hp: float = 1.0
var hit_radius: float = 0.5
var downed := false
var _arena_radius := 10.0
var _invuln_sec := 0.4
var _invuln := 0.0
var _attack_cd := 0.0
var _projectile_pool: ObjectPool
var _input: PlayerInput
var _mesh: MeshInstance3D
var _sprite: SpriteVisual
var _color := Color.WHITE


func setup(p_class_id: String, def: Dictionary, projectile_pool: ObjectPool, arena_radius: float, invuln_sec: float) -> void:
	class_id = p_class_id
	var atk: Dictionary = def.get("attack", {})
	stats = {
		"max_hp": float(def.get("max_hp", 100)),
		"move_speed": float(def.get("move_speed", 5)),
		"damage": float(atk.get("damage", 10)),
		"attack_interval": float(atk.get("interval", 1)),
		"attack_range": float(atk.get("range", 5)),
		"projectile_speed": float(atk.get("projectile_speed", 10)),
		"projectile_count": float(atk.get("projectile_count", 1)),
		"pierce": float(atk.get("pierce", 0)),
	}
	hp = stats["max_hp"]
	_projectile_pool = projectile_pool
	_arena_radius = arena_radius
	_invuln_sec = invuln_sec
	_color = Visuals.parse_color(def.get("color"), Color.CORNFLOWER_BLUE)
	_sprite = SpriteVisual.create(p_class_id, SPRITE_HEIGHT)
	if _sprite != null:
		add_child(_sprite)
	else:
		_mesh = Visuals.capsule(hit_radius, 1.4, _color)
		add_child(_mesh)
	_input = PlayerInput.new()
	add_child(_input)
	add_to_group("players")
	Events.player_hp_changed.emit(hp, stats["max_hp"])


## 이동 입력을 외부 함수로 대체 (Phase 2 네트워크 입력, 자동 검증용 자동 조종). 빈 Callable 이면 원래 입력.
func set_move_driver(driver: Callable) -> void:
	_input.driver = driver


func is_targetable() -> bool:
	return not downed


## 성장 카드 적용. 지원하지 않는 능력치·연산이면 false.
func apply_modifier(stat: String, op: String, value: float) -> bool:
	if not stats.has(stat):
		GameLog.error(TAG, "알 수 없는 능력치 '%s'" % stat)
		return false
	var before: float = stats[stat]
	match op:
		"add": stats[stat] = before + value
		"mul": stats[stat] = before * value
		_:
			GameLog.error(TAG, "알 수 없는 연산 '%s'" % op)
			return false
	stats["attack_interval"] = maxf(0.08, stats["attack_interval"])
	stats["projectile_count"] = clampf(stats["projectile_count"], 1, 8)
	stats["move_speed"] = clampf(stats["move_speed"], 1, 15)
	if stat == "max_hp" and stats[stat] > before:
		hp += stats[stat] - before
	hp = minf(hp, stats["max_hp"])
	Events.player_hp_changed.emit(hp, stats["max_hp"])
	return true


func take_damage(amount: float, _source: Node = null) -> void:
	if downed or _invuln > 0.0 or amount <= 0.0 or is_nan(amount):
		return
	hp = maxf(0.0, hp - amount)
	_invuln = _invuln_sec
	Events.player_hp_changed.emit(hp, stats["max_hp"])
	if hp <= 0.0:
		downed = true
		_tint(DOWNED_TINT)
		Events.player_downed.emit(self)


func _physics_process(delta: float) -> void:
	if downed:
		return
	_invuln = maxf(0.0, _invuln - delta)
	_move(delta)
	_auto_attack(delta)
	if _sprite != null:
		_sprite.modulate.a = 0.45 if _invuln > 0.0 and fmod(_invuln, 0.12) < 0.06 else 1.0
	else:
		Visuals.set_color(_mesh, _color.lerp(Color.WHITE, 0.6) if _invuln > 0.0 else _color)


func _move(delta: float) -> void:
	var v := _input.get_move_vector()
	if _sprite != null:
		_sprite.set_base_anim(&"run" if v != Vector2.ZERO else &"idle")
		_sprite.face(v.x)
	if v == Vector2.ZERO:
		return
	var speed: float = stats["move_speed"]
	var pos: Vector3 = global_position + Vector3(v.x, 0.0, v.y) * speed * delta
	var flat := Vector2(pos.x, pos.z).limit_length(_arena_radius)
	global_position = Vector3(flat.x, 0.0, flat.y)


func _auto_attack(delta: float) -> void:
	_attack_cd -= delta
	if _attack_cd > 0.0:
		return
	var target := _nearest_monster(stats["attack_range"])
	if target == null:
		return
	_attack_cd = stats["attack_interval"]
	var base_dir := target.global_position - global_position
	if _sprite != null:
		_sprite.face(base_dir.x)
		_sprite.play_once(&"attack", ATTACK_POSE_SEC)
	var count := int(stats["projectile_count"])
	for i: int in count:
		var spread := (i - (count - 1) * 0.5) * 0.25
		_fire(base_dir.rotated(Vector3.UP, spread))


func _fire(dir: Vector3) -> void:
	if _projectile_pool == null:
		return
	var p := _projectile_pool.acquire() as Projectile
	if p == null:
		return
	p.launch(global_position, dir, stats["projectile_speed"], stats["damage"],
			stats["attack_range"] * 1.2, int(stats["pierce"]))


func _nearest_monster(max_range: float) -> Monster:
	var best: Monster = null
	var best_d := max_range * max_range
	for m: Node3D in get_tree().get_nodes_in_group("monsters"):
		var d: float = global_position.distance_squared_to(m.global_position)
		if d <= best_d:
			best_d = d
			best = m
	return best


func _tint(color: Color) -> void:
	if _sprite != null:
		_sprite.modulate = color
	else:
		Visuals.set_color(_mesh, color)
