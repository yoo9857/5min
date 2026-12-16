## 꼬마 용사. 이동은 PlayerInput, 공격은 자동. HeroRig는 몸·얼굴·무기 세트가 없으면 전신 초상을 쓴다.
## 능력치는 stats 딕셔너리 하나에 모아 두고 성장 카드가 이걸 고친다.
class_name Player
extends Node3D

const TAG := "Player"
const ATTACK_FX := preload("res://game/entities/hero_attack.gd")
const SPRITE_HEIGHT := 2.8
const DOWNED_TINT := Color(0.35, 0.35, 0.35)
## 피격 중에도 뒤의 적이 비치지 않게 색만 바꾼다.
const HIT_TINT := Color(1.55, 0.84, 0.76)

## 공격을 한 번 시작할 때마다 (자동 스킬의 "공격 N번마다" — SkillRunner)
signal attacked

var class_id: String = ""
var stats: Dictionary = {}
## 손에 든(보이는) 무기의 종류 (weapon_types.csv id) — 공격 소리 atk_<종류>
var weapon_type: String = ""
var hp: float = 1.0
var hit_radius: float = 0.5
var downed := false
var _bounds := Rect2(-10, -10, 20, 20)
var _invuln_sec := 0.4
var _invuln := 0.0
var _attack_cd := 0.0
## 타격 프레임을 기다리는 공격: 퍼짐 각(라디안)들 + 노린 몬스터 + 노린 방향(몬스터가 사라졌을 때)
var _pending_shots: Array[float] = []
var _pending_target: Monster
var _pending_dir := Vector3.FORWARD
var _pending_age := 0.0
var _projectile_pool: ObjectPool
var _attack_fx: ATTACK_FX
var _shape := 0
var _light := Color.WHITE
var _input: PlayerInput
var _mesh: MeshInstance3D
var _sprite: HeroRig
var _color := Color.WHITE
var _layout: MapLayout


## bounds: 이동 가능 범위 (x, z). weapon_id: 손에 든 무기 ("" = 그 직업의 기본 무기) — 겉모습만, 능력치는 HeroWeapons.apply
func setup(p_class_id: String, def: Dictionary, projectile_pool: ObjectPool, bounds: Rect2, invuln_sec: float, weapon_id: String = "", layout: MapLayout = null) -> void:
	_layout = layout if layout != null else GameDB.map_layout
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
	_bounds = bounds
	_invuln_sec = invuln_sec
	_color = Visuals.parse_color(def.get("color"), Color.CORNFLOWER_BLUE)
	_sprite = HeroRig.create(p_class_id, weapon_id, height())
	var shown: Dictionary = _sprite.look.get("weapon", {}) if _sprite != null else GameDB.weapons.get(GameDB.starter_weapon(p_class_id), {})
	weapon_type = str(shown.get("type", ""))
	_shape = ATTACK_FX.shape_for(weapon_type, class_id)
	_light = ATTACK_FX.tint(_shape, _sprite.muzzle_color() if _sprite != null else Color.WHITE, class_id)
	if _projectile_pool != null:
		_attack_fx = ATTACK_FX.new()
		_attack_fx.setup(self)
	if _sprite != null:
		add_child(_sprite)
	else:
		_mesh = Visuals.capsule(hit_radius, 1.4, _color)
		add_child(_mesh)
	add_child(Visuals.blob_shadow(1.1, 0.55))
	_input = PlayerInput.new()
	add_child(_input)
	add_to_group("players")
	Events.hero_spawned.emit(class_id)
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


## 회복 (회복 타워 등). 쓰러진 용사는 회복하지 않는다.
func heal(amount: float) -> void:
	if downed or amount <= 0.0 or is_nan(amount):
		return
	hp = minf(stats["max_hp"], hp + amount)
	Events.player_hp_changed.emit(hp, stats["max_hp"])


func take_damage(amount: float, _source: Node = null) -> void:
	if downed or _invuln > 0.0 or amount <= 0.0 or is_nan(amount):
		return
	hp = maxf(0.0, hp - amount)
	_invuln = _invuln_sec
	if _sprite != null and hp > 0.0:
		_sprite.flinch()
	Events.player_hp_changed.emit(hp, stats["max_hp"])
	if hp <= 0.0:
		downed = true
		_pending_shots.clear()
		if _sprite != null:
			_sprite.set_base_anim(&"idle")
		_tint(DOWNED_TINT)
		Events.player_downed.emit(self)


func _process(delta: float) -> void:
	if _attack_fx != null and _attack_fx.visible_instance_count > 0:
		_attack_fx.tick(delta)


func _physics_process(delta: float) -> void:
	if downed:
		return
	_invuln = maxf(0.0, _invuln - delta)
	_move(delta)
	_auto_attack(delta)
	if _sprite != null:
		_sprite.set_tint(HIT_TINT if _invuln > 0.0 and fmod(_invuln, 0.12) < 0.06 else Color.WHITE)
	else:
		Visuals.set_color(_mesh, _color.lerp(Color.WHITE, 0.6) if _invuln > 0.0 else _color)


func _move(delta: float) -> void:
	var v := _input.get_move_vector()
	if v == Vector2.ZERO:
		if _sprite != null:
			_sprite.set_base_anim(&"idle")
		return
	var speed: float = stats["move_speed"]
	var pos: Vector3 = global_position + Vector3(v.x, 0.0, v.y) * speed * delta
	var end := _bounds.end
	var flat := Vector2(clampf(pos.x, _bounds.position.x, end.x), clampf(pos.z, _bounds.position.y, end.y))
	if _sprite != null:
		var moved := flat - Vector2(global_position.x, global_position.z)
		_sprite.face_dir(moved.normalized())
		_sprite.set_base_anim(&"idle" if moved.is_zero_approx() else &"run", moved.length() / maxf(delta, 0.00001))
	global_position = Vector3(flat.x, _layout.height_at(flat), flat.y)


## 자동 공격: 공격이 시작되면 쏠 방향을 정해 두고, 그림에 타격 프레임이 있으면 그 순간(HeroRig.take_hit)에 쏜다.
## 타격 전에 다음 공격이 오거나 공격 간격만큼 지나도 못 쐈으면 바로 쏜다 (공격이 사라지지 않게).
func _auto_attack(delta: float) -> void:
	_attack_cd -= delta
	if not _pending_shots.is_empty():
		_pending_age += delta
		if (_sprite != null and _sprite.take_hit()) or _pending_age >= float(stats["attack_interval"]):
			_fire_pending()
	if _attack_cd > 0.0:
		return
	var target := _nearest_monster(stats["attack_range"])
	if target == null:
		return
	_fire_pending()
	_attack_cd = stats["attack_interval"]
	attacked.emit()
	var base_dir := target.global_position - global_position
	var count := int(stats["projectile_count"])
	for i: int in count:
		_pending_shots.append((i - (count - 1) * 0.5) * 0.25)
	_pending_target = target
	_pending_dir = base_dir
	_pending_age = 0.0
	if _sprite != null:
		_sprite.attack(stats["attack_interval"], Vector2(base_dir.x, base_dir.z))
		if _sprite.has_hit_event() and not _sprite.take_hit():
			return
	_fire_pending()


## 쏠 때 노린 몬스터가 아직 살아 있으면 지금 위치로 다시 겨눈다 (예비 동작 동안 움직였을 수 있다)
func _fire_pending() -> void:
	if _pending_shots.is_empty():
		return
	var base_dir := _pending_dir
	if is_instance_valid(_pending_target) and _pending_target.is_alive():
		base_dir = _pending_target.global_position - global_position
	var spreads := _pending_shots.duplicate()
	_pending_shots.clear()
	Events.hero_attacked.emit(weapon_type, global_position)
	_pending_target = null
	for spread: float in spreads:
		_fire(base_dir.rotated(Vector3.UP, spread), true)


func _fire(dir: Vector3, at_hit := false, skill_id := "") -> void:
	if _projectile_pool == null:
		return
	var p := _projectile_pool.acquire() as Projectile
	if p == null:
		return
	var offset := Vector3.ZERO
	var shape := _shape
	var color := _light
	if not skill_id.is_empty():
		shape = ATTACK_FX.Shape.STAR if skill_id == "star_rain" else ATTACK_FX.Shape.RING
		color = ATTACK_FX.LIGHT[shape]
	if _sprite != null and _sprite.has_muzzle():
		offset = _sprite.muzzle_global(at_hit) - (global_position + Vector3(0.0, Projectile.BALL_Y, 0.0))
	p.launch(global_position, dir, stats["projectile_speed"], stats["damage"],
			stats["attack_range"] * 1.2, int(stats["pierce"]), offset, color, shape, _attack_fx)


## 둘레로 고르게 count 발 (스킬 volley)
func fire_ring(count: int, skill_id := "") -> void:
	for i: int in maxi(1, count):
		_fire(Vector3.FORWARD.rotated(Vector3.UP, TAU * i / maxi(1, count)), false, skill_id)


func _nearest_monster(max_range: float) -> Monster:
	var best: Monster = null
	var best_d := max_range * max_range
	for m: Node3D in get_tree().get_nodes_in_group("monsters"):
		var d: float = global_position.distance_squared_to(m.global_position)
		if d <= best_d:
			best_d = d
			best = m
	return best


## 용사 그림 높이 (월드 단위). balance visual.hero_height — 머리 위 체력 막대도 이걸 따른다.
static func height() -> float:
	return float(GameDB.bal("visual.hero_height", SPRITE_HEIGHT))


## 머리 위 체력 막대 자리 (월드). 그림이 있으면 화면을 향한 그림의 꼭대기 위, 없으면(도형) 키만큼 위
func head_bar_point(gap: float) -> Vector3:
	if _sprite != null:
		return _sprite.top_global(gap)
	return global_position + Vector3.UP * (height() + gap)


func _tint(color: Color) -> void:
	if _sprite != null:
		_sprite.set_tint(color)
	else:
		Visuals.set_color(_mesh, color)
