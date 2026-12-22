## 몬스터 (풀링 대상). 수치는 전부 data/monsters.json 에서 온다.
class_name Monster
extends Node3D

## 대상별 유효 피해 측정용. 표시 피해와 분리해 처치 시 초과 피해를 제외한다.
signal damage_applied(source: Node, monster_id: String, applied: float, rolled: float)

const HIT_FLASH_SEC := 0.16
const RECOIL_SEC := 0.30
## 쓰러질 때 맞은 방향으로 튕겨 오르며 사라지는 시간. 그동안 판정 · 표적에서는 이미 빠져 있다
const DEATH_SEC := 0.2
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
var raid_priority := false
var _def: Dictionary = {}
var _alive := false
var _attack_cd := 0.0
var _windup_sec := 0.0
var _windup_approach := 0.0
var _swing_age := 1.0
var _swing_pose := Vector3.ZERO
var _flash := 0.0
var _flash_color := HIT_TINT
var _recoil_left := 0.0
var _recoil_force := 0.0
var _recoil_sec := RECOIL_SEC
var _dying := 0.0
var _fallen := false
var _push := Vector2.ZERO
var _frost_left := 0.0
var _frost_color := Color.WHITE
var _base_color := Color.WHITE
var _target: Node3D
var _retarget_cd := 0.0
var _mesh: MeshInstance3D
var _sprite: SpriteVisual
var _shadow: MeshInstance3D
var _visual_id := ""
const WINTER_MOTION := preload("res://game/entities/frost_motion.gd")
const FOREST_MOTION := preload("res://game/entities/forest_motion.gd")
const MOTION := preload("res://game/entities/monster_motion.gd")
var _motion: MOTION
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
	_recoil_left = 0.0
	_dying = 0.0
	_frost_left = 0.0
	wound_age = WOUND_SEC
	previous_ratio = 1.0
	critical_hit = false
	elite = bool(def.get("is_elite", false))
	_attack_cd = 0.0
	_windup_sec = 0.0
	_windup_approach = 0.0
	_swing_age = 1.0
	_swing_pose = Vector3.ZERO
	_slow_ratio = 0.0
	_slow_t = 0.0
	_target = null
	_path = path
	_path_i = 1 if path.size() > 1 else path.size()
	_aggro_radius = aggro_radius
	_alive = true
	_build_visual()
	global_position = pos
	if _motion != null:
		_motion.start(_sprite,pos)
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
	if _sprite != null and (_recoil_left > 0.0 or _frost_left > 0.0 or _fallen or not _swing_pose.is_zero_approx()):
		_sprite.scale = Vector3.ONE
		_sprite.offset = Vector2(0.0, _rest_offset)
		_sprite.set_tint(Color.WHITE)
		_sprite.set_alpha(1.0)
	if _fallen:
		_shadow.visible = true
		_fallen = false
	_recoil_left = 0.0
	_dying = 0.0
	_frost_left = 0.0
	_flash = 0.0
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


## impact: 기술 타격의 무게 (1 = 보통). 클수록 그림이 더 멀리 · 오래 밀린다 (판정 위치는 그대로)
func take_damage(amount: float, source: Node = null, crit := false,
		hue := Color.TRANSPARENT, center := Vector3.INF, impact := 1.0) -> void:
	if not _alive or amount <= 0.0 or is_nan(amount):
		return
	if wound_age >= HIT_FLASH_SEC:
		previous_ratio = hp / maxf(0.01, max_hp)
	var applied := minf(hp, amount)
	hp -= amount
	if damage_applied.has_connections():
		damage_applied.emit(source, monster_id, applied, amount)
	Events.monster_hit.emit(global_position, amount, crit)
	critical_hit = crit
	_react_to_hit(source, crit, hue, center, impact)
	if _def.get("is_boss", false):
		Events.boss_hp_changed.emit(maxf(0.0, hp), max_hp)
	elif hp > 0.0:
		wound_age = 0.0
		if not is_in_group(WOUNDED_GROUP):
			add_to_group(WOUNDED_GROUP)
	if hp <= 0.0:
		_die()


func impact_point() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	var up := cam.global_basis.y if cam != null else Vector3.UP
	return global_position + up * (visual_height * 0.44)


## 기술 중심에서 바깥으로, 중심을 직접 맞았을 때는 시전자에게서 멀어지는 방향으로 움찔한다.
## 이 타격으로 쓰러지면 같은 방향 · 세기로 튕겨 나간다 (_die).
func _react_to_hit(source: Node, crit: bool, hue: Color, center: Vector3, impact: float) -> void:
	var push := Vector3.ZERO
	var force := 0.46 if crit else 0.0
	if source is Projectile:
		var shot := source as Projectile
		push = shot._dir
		hue = shot._light
		force = 0.79 * shot.power
		shot.land(impact_point(), raid_priority)
	elif source is Tower:
		var tower := source as Tower
		push = global_position - tower.global_position
		force = maxf(force, 0.30 if tower.tower_id != "cannon" else 0.52)
	elif source is Node3D and (crit or center.is_finite()):
		push = global_position - (source as Node3D).global_position
		if center.is_finite():
			var radial := global_position - center
			if radial.x * radial.x + radial.z * radial.z >= 0.04:
				push = radial
			force = impact
	if not source is Projectile and (force > 0.0 or crit):
		Events.monster_impact.emit(impact_point(), push, hue, crit, force)
	var tint := CRIT_TINT if crit else HIT_TINT
	if hue.a > 0.0:
		tint = Color.WHITE.lerp(hue, 0.69) * 1.34
	if hp > 0.0:
		_react(push, force, tint)
		return
	if push.is_zero_approx() and source is Node3D:
		push = global_position - (source as Node3D).global_position
	_flash_color = tint
	_recoil_force = maxf(force, 0.6)
	if push.x * push.x + push.z * push.z > 0.0001:
		_push = Vector2(push.x, -push.z).normalized()
	elif _sprite != null:
		_push = Vector2(1.0 if _sprite.flip_h else -1.0, 0.0)


## 냉기는 피해 신호를 내지 않고 처음 얼었을 때의 짧은 움찔과 서리 빛만 남긴다.
func react_frost(center: Vector3, hue: Color) -> void:
	if not _alive or _slow_t <= 0.0 or _sprite == null:
		return
	_frost_left = minf(_slow_t, 1.25)
	_frost_color = Color.WHITE.lerp(hue, 0.51)
	_react(global_position - center, 0.48, hue * 1.36)


## 같은 순간의 여러 타격 중 강한 반응 하나만 남긴다.
func _react(push: Vector3, force: float, tint: Color) -> void:
	if _recoil_left > _recoil_sec - 0.08 and force <= _recoil_force:
		_flash = maxf(_flash, HIT_FLASH_SEC * 0.55)
		return
	_flash = HIT_FLASH_SEC
	_flash_color = tint
	if _sprite == null:
		return
	if force > 0.0 and _arrival <= 0.0 and _sprite.pixel_size > 0.0:
		_recoil_force = force
		_recoil_sec = RECOIL_SEC * (1.0 + 0.4 * clampf(force - 1.0, 0.0, 1.2))
		_recoil_left = _recoil_sec
		_push = Vector2(push.x, -push.z).normalized()
		_recoil_pose()
	_paint_flash()


## 그림만 접촉 시 눌리고, 바깥으로 밀렸다가 작은 반동과 함께 제자리로 돌아온다.
## 발밑 원점과 그림자, 경로 및 충돌 반경은 고정한다. 덩치가 클수록 덜 움직인다.
func _recoil_pose() -> void:
	var t := 1.0 - _recoil_left / _recoil_sec
	var weight := _recoil_force * clampf(0.43 / maxf(0.2, hit_radius), 0.22, 1.08)
	var hop := maxf(0.0, _recoil_force - 1.0) * clampf(0.43 / maxf(0.2, hit_radius), 0.22, 1.08) * sin(PI * smoothstep(0.0, 0.7, t))
	var travel := smoothstep(0.0, 0.23, t) - smoothstep(0.23, 0.65, t)
	var spring := smoothstep(0.48, 0.69, t) - smoothstep(0.69, 1.0, t)
	var squash := weight * (0.14 * (1.0 - smoothstep(0.0, 0.25, t)) - 0.073 * travel + 0.028 * spring)
	var slide := weight * (travel - 0.19 * spring)
	var shift := Vector2(_push.x * 0.255 * slide, (0.08 + 0.115 * _push.y) * slide + 0.3 * hop)
	if not _swing_pose.is_zero_approx():
		var swing := _swing_pose * (1.0 - 0.8 * smoothstep(0.0, 0.12, _recoil_left))
		squash += swing.z
		shift += Vector2(swing.x, swing.y)
	_sprite.scale = Vector3(1.0 + squash * 0.68, 1.0 - squash, 1.0)
	_sprite.offset = Vector2(0.0, _rest_offset) + shift / _sprite.pixel_size


## 닿기 전 몸을 낮추고 판정 순간에만 앞으로 내민다. 피격이 겹치면 맞는 동작을 우선한다.
func _swing(to: Vector3, eta: float, delta := 0.0, moving := false) -> void:
	if _motion != null:
		if _swing_age==0.0 or _motion.follows_target(_swing_age,moving):
			_motion.face(Vector2(to.x,to.z),moving,eta)
		_update_motion(delta)
		return
	if _sprite == null or _sprite.pixel_size <= 0.0 or _arrival > 0.0:
		return
	var old := _swing_pose
	_swing_pose = Vector3.ZERO
	if eta < 0.18 or _swing_age < 0.23:
		var load_up := smoothstep(0.0, 0.06, eta) * (1.0 - smoothstep(0.06, 0.18, eta))
		var thrust := 1.0 - smoothstep(0.025, 0.23, _swing_age)
		var step := Vector2(to.x, -to.z).normalized() * (0.19 * thrust - 0.092 * load_up)
		_swing_pose = Vector3(step.x, step.y * 0.65 + 0.06 * thrust, 0.084 * load_up - 0.046 * thrust)
	if _swing_pose != old:
		_recoil_pose()


## 처치 신호 · 표적에서 빠지는 것은 바로, 그림만 DEATH_SEC 동안 튕겨 나가며 사라진 뒤 풀로 돌아간다.
## 보스 · 레이드 표적 · 관문에서 나오는 중 · 그림이 없는 몬스터는 예전처럼 바로 사라진다.
func _die() -> void:
	_alive = false
	Events.monster_killed.emit(monster_id, global_position, int(_def.get("gold", 0)))
	if _sprite == null or _sprite.pixel_size <= 0.0 or _arrival > 0.0 or raid_priority or bool(_def.get("is_boss", false)):
		ObjectPool.release_self(self)
		return
	if is_in_group(WOUNDED_GROUP):
		remove_from_group(WOUNDED_GROUP)
	remove_from_group("monsters")
	_recoil_left = 0.0
	_dying = DEATH_SEC
	_fallen = true
	_shadow.visible = false
	_death_pose()


func _death_pose() -> void:
	var t := 1.0 - _dying / DEATH_SEC
	var weight := clampf(_recoil_force, 0.6, 2.2) * clampf(0.43 / maxf(0.2, hit_radius), 0.3, 1.08)
	var fly := 1.0 - pow(1.0 - t, 2.4)
	var arc := sin(PI * minf(1.0, t * 1.12))
	var shift := Vector2(_push.x * 0.86 * fly, 0.4 * _push.y * fly + 0.42 * arc) * weight
	var squash := 0.2 * (1.0 - smoothstep(0.0, 0.2, t)) - 0.14 * smoothstep(0.1, 0.5, t)
	var shrink := 1.0 - 0.3 * smoothstep(0.45, 1.0, t)
	_sprite.scale = Vector3((1.0 + squash * 0.7) * shrink, (1.0 - squash) * shrink, 1.0)
	_sprite.offset = Vector2(0.0, _rest_offset) + shift / _sprite.pixel_size
	_sprite.set_tint(Color(1.7, 1.66, 1.58).lerp(_flash_color, smoothstep(0.0, 0.6, t)))
	_sprite.set_alpha(1.0 - smoothstep(0.38, 1.0, t))


func _physics_process(delta: float) -> void:
	if not _alive:
		if _dying > 0.0:
			_dying -= delta
			if _dying > 0.0:
				_death_pose()
			else:
				ObjectPool.release_self(self)
		return
	if _arrival > 0.0:
		_arrival = maxf(0.0, _arrival - delta / (0.54 if visual_height > 3.0 else 0.32))
		_show_arrival()
	_update_flash(delta)
	_swing_age += delta
	_advance_combat(delta)


func _update_motion(delta: float) -> void:
	if _motion != null:
		var pose := _motion.advance(_sprite,delta,current_speed(),_swing_age)
		if _arrival<=0.0 and pose!=_swing_pose:
			_swing_pose = pose
			_recoil_pose()


## 추격자는 달리면서 재공격을 준비한다. 마지막 걸음에서만 선행 동작을 시작하며,
## 용사가 빠져나가면 사거리 밖에서 타격하지 않고 다시 준비한다.
func _advance_combat(delta: float) -> void:
	_slow_t = maxf(0.0, _slow_t - delta)
	_retarget_cd -= delta
	if _retarget_cd <= 0.0 or not _is_valid_target(_target):
		var next := _pick_target()
		if next != _target:
			_target = next
			_windup_sec = float(GameDB.bal("march.hunter_windup", {}).get(monster_id, 0.0)) if next is Player else 0.0
			if _windup_sec > 0.0:
				_windup_approach = _windup_sec * clampf(float(GameDB.bal("march.windup_approach_share", 0.0)), 0.0, 1.0)
			_attack_cd = maxf(_attack_cd, _windup_sec)
		_retarget_cd = 0.5
	if is_marching():
		if _sees_player():
			_path_i = _path.size()
		else:
			_march(delta)
			_update_motion(delta)
			return
	if _target == null:
		_swing(Vector3.ZERO, INF, delta)
		return
	var to_target := _target.global_position - global_position
	to_target.y = 0.0
	var reach := float(_def.get("attack_range", 0.5)) + hit_radius + float(_target.get("hit_radius"))
	if _sprite != null and _motion == null:
		_sprite.face(to_target.x)
	var gap := to_target.length() - reach
	var speed := current_speed()
	var approach := maxf(0.0, gap) / maxf(speed, 0.01)
	if _windup_sec > 0.0 and gap > 0.0:
		var floor_sec := _windup_sec if approach >= _windup_approach else 0.0
		_attack_cd = maxf(floor_sec, _attack_cd - delta)
	var eta := maxf(_attack_cd, approach) if _windup_sec > 0.0 else _attack_cd + approach
	if gap > 0.0:
		_swing(to_target, eta, delta, true)
		global_position += to_target.normalized() * speed * delta
		_snap_to_ground()
		return
	_attack_cd -= delta
	if _attack_cd <= 0.0:
		_attack_cd = float(_def.get("attack_interval", 1.0))
		_swing_age = 0.0
		Events.monster_attacked.emit(monster_id, global_position, _target.global_position)
		_target.take_damage(float(_def.get("damage", 0.0)), self)
		if _sprite != null and _motion == null:
			_sprite.play_once(&"attack", ATTACK_POSE_SEC)
	_swing(to_target, _attack_cd, delta)


## 관문 직후의 짧은 차선 보정점에서 좌우로 뒤집히지 않도록 출구 너머 첫 걸음을 본다.
func _face_exit() -> void:
	var distance := maxf(1.9, current_speed() * 0.65 + WAYPOINT_REACH)
	_exit_index = 1
	while _exit_index + 1 < _path.size() and _path[0].distance_to(_path[_exit_index]) < distance:
		_exit_index += 1
	var dx := _path[_exit_index].x - _path[0].x
	if _motion != null:
		_motion.face(_path[_exit_index]-_path[0],true)
		_motion.advance(_sprite,0.0,current_speed(),_swing_age)
		return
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
		if _motion != null:
			_motion.face(to_goal,true)
		else:
			_sprite.face(to_goal.x)
	var step := to_goal.normalized() * minf(current_speed() * delta, to_goal.length())
	global_position += Vector3(step.x, 0.0, step.y)
	_snap_to_ground()


func _snap_to_ground() -> void:
	global_position.y = _layout.height_at(Vector2(global_position.x, global_position.z))


func _sees_player() -> bool:
	if _aggro_radius <= 0.0 or _target == null or not _target.is_in_group("players"):
		return false
	return MapLayout.ground_distance_squared(global_position, _target.global_position) <= _aggro_radius * _aggro_radius


## target 이 "player" 면 가장 가까운 살아있는 용사, 없으면 마법진으로.
func _pick_target() -> Node3D:
	if _def.get("target") == "player":
		var best: Node3D = null
		var best_d := INF
		for p: Node3D in get_tree().get_nodes_in_group("players"):
			if _is_valid_target(p):
				var d := MapLayout.ground_distance_squared(global_position, p.global_position)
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
	if _recoil_left > 0.0:
		_recoil_left = maxf(0.0, _recoil_left - delta)
		_recoil_pose()
	if _flash > 0.0 or _frost_left > 0.0:
		_flash = maxf(0.0, _flash - delta)
		_frost_left = maxf(0.0, _frost_left - delta)
		_paint_flash()


func _paint_flash() -> void:
	var strength := smoothstep(0.0, 0.74, _flash / HIT_FLASH_SEC)
	if _sprite != null:
		var base := Color.WHITE.lerp(_frost_color, smoothstep(0.0, 0.42, _frost_left))
		var glare := 0.78 * smoothstep(0.087, 0.15, _flash) if _recoil_left > 0.0 else 0.0
		var lit := _flash_color.lerp(Color(1.58, 1.53, 1.47), glare)
		_sprite.set_tint(base.lerp(lit, strength))
	else:
		Visuals.set_color(_mesh, _base_color.lerp(Color.WHITE, strength))


func _build_visual() -> void:
	var stage := _layout.map_id if _layout != null and _layout.snowbound() else ""
	var art := GameDB.FROST.sprite(stage,monster_id)
	if _visual_id != art:
		_motion = null
		_visual_id = art
		visual_height = hit_radius * SPRITE_HEIGHT_PER_RADIUS * float(GameDB.bal("visual.monster_scale", 1.0))
		if _sprite == null:
			_sprite = SpriteVisual.create(art, visual_height)
			if _sprite != null:
				add_child(_sprite)
		else:
			var set_data := SpriteVisual.frames_of(art)
			_sprite.sprite_frames = set_data.frames
			_sprite.pixel_size = visual_height / float(set_data.content_h)
			_sprite.offset = Vector2(0,float(set_data.frame_h)*0.5)
			_sprite.reset_pose(&"idle")
		if _sprite != null:
			_rest_offset = _sprite.offset.y
			if art != monster_id:
				_rest_offset -= 8.0
				_motion = WINTER_MOTION.new(art.get_file(),visual_height)
			elif _sprite.sprite_frames.has_animation(&"walk_side") and FOREST_MOTION.PROFILES.has(art):
				_rest_offset -= 8.0
				_motion = FOREST_MOTION.new(art,visual_height)
		if _shadow == null:
			_shadow = Visuals.blob_shadow(1.0, 0.5)
			add_child(_shadow)
		_shadow.scale = Vector3.ONE * hit_radius * 2.4
	if _sprite != null:
		_sprite.scale = Vector3.ONE
		_sprite.offset = Vector2(0.0,_rest_offset)
		_sprite.set_tint(Color.WHITE)
		_sprite.set_alpha(1.0)
		_sprite.set_base_anim(&"idle")
		return
	if _mesh == null:
		_mesh = Visuals.sphere(hit_radius, _base_color)
		add_child(_mesh)
	Visuals.resize_sphere(_mesh, hit_radius)
	Visuals.set_color(_mesh, _base_color)
