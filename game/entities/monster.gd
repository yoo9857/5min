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
const HIT_TINT := Color(1.2, 0.56, 0.48)
const CRIT_TINT := Color(1.4, 0.93, 0.48)
const WAYPOINT_REACH := 0.6
## 몸짓이 이만큼(월드 단위, 화면의 반 점 아래)도 안 바뀌면 그림판을 다시 짜지 않는다 — 제자리에서 숨 쉬는 무리가 매번 판을 새로 올리지 않게
const POSE_STEP := 0.0015
## 문지기가 자리를 벗어나 쫓는 거리
const POST_REACH := 6.5

var monster_id: String = ""
var hit_radius: float = 0.5
var max_hp: float = 1.0
var hp: float = 1.0
var wound_age := WOUND_SEC
var previous_ratio := 1.0
var visual_height := 0.0
## 종마다 다른 그림의 키 배수 (frost_foes.csv size). 맞는 자리는 역할 그대로다
var _size := 1.0
var elite := false
var raid_priority := false
var _def: Dictionary = {}
var _alive := false
var _attack_cd := 0.0
var _windup_sec := 0.0
## 정예 · 보스가 이번 타격의 준비를 이미 알렸는가
var _grand := false
var _winding := false
var _windup_approach := 0.0
var _swing_age := 1.0
var _swing_pose := Vector3.ZERO
var _flash := 0.0
var _flash_color := HIT_TINT
var _recoil_left := 0.0
var _recoil_force := 0.0
var _recoil_sec := RECOIL_SEC
var _dying := 0.0
var _death_sec := DEATH_SEC
## 타격이 세지는 배수. 끝나지 않는 결전에서 보스만 오른다 (Showdown)
var fury := 1.0
## 마지막 타격의 속성 (쓰러지는 모습), 물들인 속성과 남은 시간 (monster_fate.gd)
var _fate := &""
var _stain := &""
var _stain_left := 0.0
## 쓰러뜨린 기술의 중심까지 거리 (공허는 그리로 빨려 든다)
var _pulled := 0.0
var _fallen := false
## 쓰러지면 빨려 들 틈의 밑동과 한가운데의 높이 (문지기만)
var _grave := Vector3.INF
var _grave_lift := 0.0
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
const CASTLE_MOTION := preload("res://game/entities/castle_motion.gd")
const FOREST_MOTION := preload("res://game/entities/forest_motion.gd")
const MOTION := preload("res://game/entities/monster_motion.gd")
const FATE := preload("res://game/entities/monster_fate.gd")
var _motion: MOTION
## 화면 밖에 있어 몸짓에 아직 넣지 않은 시간
var _unseen := 0.0
var _slow_ratio := 0.0
var _slow_t := 0.0
var _path := PackedVector2Array()
var _path_i := 0
var _aggro_radius := 0.0
var _layout: MapLayout
## 긴 밤이 입힌 것 (NightWard · NightWatch): 방어력 · 적응 · 변이. 이야기와 보스 모드에서는 null · 0
var ward: NightWard
var armor := 0.0
## 틈에서 태어난 몸의 빛깔 (WHITE = 이 숲의 마물)
var aura := Color.WHITE
## 풀에서 몇 번째 다시 태어난 몸인가 (지켜보던 몸이 다른 마물로 되살아난 것을 가려낸다)
var lives := 0
## 몸집 배수 (문지기는 크게, 갈라진 조각은 작게)
var bulk := 1.0
var _post := Vector3.INF
var _post_left := 0.0
var _arrival := 0.0
var _exit_index := 0
var _rest_offset := 0.0


## hp_mult: 시간이 지날수록 강해지는 보정
## path: 관문에서 마법진까지 걸어갈 길 (비어 있으면 바로 목표로). 용사를 노리는 몬스터는 aggro_radius 안에 용사가 오면 길을 버리고 쫓는다.
func spawn(id: String, def: Dictionary, pos: Vector3, hp_mult: float, path := PackedVector2Array(), aggro_radius := 0.0, layout: MapLayout = null) -> void:
	_layout = layout if layout != null else GameDB.map_layout
	monster_id = id
	lives += 1
	_def = def
	max_hp = float(def.get("max_hp", 1.0)) * maxf(0.1, hp_mult)
	hp = max_hp
	hit_radius = float(def.get("radius", 0.5))
	_base_color = Visuals.parse_color(def.get("color"), Color.WHITE)
	_flash = 0.0
	_recoil_left = 0.0
	_dying = 0.0
	_fate = &""
	_stain_left = 0.0
	_frost_left = 0.0
	wound_age = WOUND_SEC
	previous_ratio = 1.0
	elite = bool(def.get("is_elite", false))
	_attack_cd = 0.0
	_windup_sec = 0.0
	_windup_approach = 0.0
	_winding = false
	_grand = elite or is_boss()
	fury = 1.0
	_undress()
	_swing_age = 1.0
	_swing_pose = Vector3.ZERO
	_unseen = 0.0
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
		_arrival = 0.0 if _on_post(pos) else 1.0
		_show_arrival()
	add_to_group(Foes.GROUP)
	Foes.changed()
	if def.get("is_boss", false):
		Events.boss_spawned.emit(id)
		Events.boss_hp_changed.emit(hp, max_hp)


## 처음부터 그 자리에 서 있던 보스인가 (court_sleeper.gd): 문에서 걸어 나오지 않고 그대로 눈을 뜬다
func _on_post(pos: Vector3) -> bool:
	var post := _layout.post_gate() if _layout != null else ""
	return post != "" and _layout.gate_position(post).distance_to(Vector2(pos.x, pos.z)) < 0.5


## 지난번에 입은 밤의 옷을 벗는다 (풀에서 다시 나올 때)
func _undress() -> void:
	ward = null
	armor = 0.0
	_post_left = 0.0
	_grave = Vector3.INF
	if bulk != 1.0:
		visual_height /= bulk
		bulk = 1.0
		scale = Vector3.ONE
	if aura != Color.WHITE:
		aura = Color.WHITE
		if _sprite != null:
			_sprite.grade = SpriteVisual.world_grade()


## 몸집을 바꾼다. 그림 · 그림자 · 맞는 자리가 함께 커진다
func grow(k: float) -> void:
	bulk = k
	scale = Vector3.ONE * k
	hit_radius *= k
	visual_height *= k


## 틈의 그림자가 이미 여기까지 걸어 나왔다: 땅에서 솟는 등장 없이 그 자리에서 걷던 걸음(pace 번째 그림) 그대로 이어 간다 (grow 앞에)
func carry_on(at: Vector3, pace: int) -> void:
	global_position = at
	_arrival = 0.0
	if _sprite == null:
		return
	_show_arrival()
	if _motion != null:
		_motion.start(_sprite, at)
		_motion.face(Vector2.DOWN, true)
	if _sprite.sprite_frames.has_animation(&"walk_down"):
		_sprite.animation = &"walk_down"
		_sprite.frame = pace % _sprite.sprite_frames.get_frame_count(&"walk_down")
	_sprite.settle()


## 흐려지는 동안(나타남 · 쓰러짐)에도 뒤에 선 빛의 판에 묻히지 않게, 그보다 나중에 그린다
func draw_after(order: int) -> void:
	if _sprite != null:
		_sprite.render_priority = order


## 쓰러지면 그 틈으로 빨려 든다 (Vector3.INF = 거둔다)
func sink_into(spot: Vector3, lift := 0.0) -> void:
	_grave = spot
	_grave_lift = lift


## 틈 너머의 빛에 물든다
func steep(hue: Color, share: float) -> void:
	aura = hue
	if _sprite != null:
		_sprite.grade = SpriteVisual.world_grade().lerp(hue * 1.12, share)
		_sprite.set_tint(Color.WHITE)


## 문지기: sec 초 동안 그 자리를 지키며 가까이 온 용사만 상대한다. 시간이 다하면 남은 길을 걷는다
func stand_guard(at: Vector3, sec: float) -> void:
	_post = at
	_post_left = sec
	_target = null
	_retarget_cd = 0.0


func guarding() -> bool:
	return _post_left > 0.0


## 남은 길 (갈라진 조각이 이어 걷는다)
func way_left() -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(global_position.x, global_position.z)])
	out.append_array(_path.slice(_path_i))
	return out


func on_despawn() -> void:
	if _arrival > 0.0:
		_arrival = 0.0
		_show_arrival()
	if _sprite != null and (_recoil_left > 0.0 or _frost_left > 0.0 or _stain_left > 0.0 or _fallen or not _swing_pose.is_zero_approx()):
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
	_stain_left = 0.0
	_flash = 0.0
	_alive = false
	_target = null
	if is_in_group(WOUNDED_GROUP):
		remove_from_group(WOUNDED_GROUP)
	_leave_field()


func _leave_field() -> void:
	if is_in_group(Foes.GROUP):
		remove_from_group(Foes.GROUP)
		Foes.changed()


func is_boss() -> bool:
	return bool(_def.get("is_boss", false))


## 수호석의 빛에 쓸려 사라진다 (Showdown). 골드 · 처치 수는 쓰러뜨린 것과 같다
func banish(center: Vector3) -> void:
	if not _alive:
		return
	var away := global_position - center
	_push = Vector2(away.x, -away.z).normalized()
	_fate = &"holy"
	_die()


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
	if ward != null:
		base *= ward.pace(self)
	return base * (1.0 - _slow_ratio) if _slow_t > 0.0 else base


## 때리는 쪽의 속성 · 방식이 이 몸에 얼마나 통하는가 (Affinity)
func match_up(element: String, strike: String) -> float:
	var edge := Affinity.edge(element, strike, _def)
	return edge * ward.yield_to(strike) if ward != null else edge


## impact: 기술 타격의 무게 (1 = 보통). 클수록 그림이 더 멀리 · 오래 밀린다 (판정 위치는 그대로). 음수면 중심으로 끌려간다 (공허)
## fate: 기술의 속성 — 물드는 색과 쓰러지는 모습이 달라진다 (monster_fate.gd)
## edge: 상성 배수 (match_up) — 피해에 곱한다
func take_damage(amount: float, source: Node = null, crit := false,
		hue := Color.TRANSPARENT, center := Vector3.INF, impact := 1.0, fate := &"", edge := 1.0) -> void:
	if not _alive or amount <= 0.0 or is_nan(amount):
		return
	amount *= edge
	if armor > 0.0:
		amount *= NightWard.soak(armor)
	if wound_age >= HIT_FLASH_SEC:
		previous_ratio = hp / maxf(0.01, max_hp)
	var applied := minf(hp, amount)
	hp -= amount
	if damage_applied.has_connections():
		damage_applied.emit(source, monster_id, applied, amount)
	Events.monster_hit.emit(global_position, amount, crit, edge)
	_fate = fate
	_react_to_hit(source, crit, hue, center, impact)
	if is_boss():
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
	_pulled = 0.0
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
				_pulled = Vector2(radial.x, radial.z).length()
			if impact < 0.0:
				push = -push
			force = absf(impact)
	if not source is Projectile and (force > 0.0 or crit):
		Events.monster_impact.emit(impact_point(), push, hue, crit, force)
	var tint := CRIT_TINT if crit else HIT_TINT
	if hue.a > 0.0:
		tint = Color.WHITE.lerp(hue, 0.69) * 1.34
	if hp > 0.0:
		if _fate != &"":
			_stain = _fate
			_stain_left = FATE.stain_sec(_fate)
		_react(push, force, tint)
		return
	if push.is_zero_approx() and source is Node3D:
		push = global_position - (source as Node3D).global_position
	_flash_color = tint
	_recoil_force = maxf(force, 0.6)
	if push.x * push.x + push.z * push.z > 0.0001:
		_push = Vector2(push.x, -push.z).normalized()
	elif _sprite != null:
		_push = Vector2(1.0 if _motion != null and _motion.faces_left() else -1.0, 0.0)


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
	var shift := Vector2(_push.x * 0.255 * slide, (0.08 + 0.115 * _push.y) * slide + 0.44 * hop)
	if not _swing_pose.is_zero_approx():
		var swing := _swing_pose * (1.0 - 0.8 * smoothstep(0.0, 0.12, _recoil_left))
		squash += swing.z
		shift += Vector2(swing.x, swing.y)
	_sprite.scale = Vector3(1.0 + squash * 0.68, 1.0 - squash, 1.0)
	_sprite.offset = Vector2(0.0, _rest_offset) + shift / _sprite.pixel_size


## 닿기 전 몸을 낮추고 판정 순간에만 앞으로 내민다. 피격이 겹치면 맞는 동작을 우선한다.
func _swing(to: Vector3, eta: float, delta := 0.0, moving := false) -> void:
	if _motion == null:
		return
	if _swing_age==0.0 or _motion.follows_target(_swing_age,moving):
		_motion.face(Vector2(to.x,to.z),moving,eta)
	_update_motion(delta)


## 처치 신호 · 표적에서 빠지는 것은 바로, 그림만 DEATH_SEC 동안 튕겨 나가며 사라진 뒤 풀로 돌아간다.
## 보스 · 레이드 표적 · 관문에서 나오는 중 · 그림이 없는 몬스터는 예전처럼 바로 사라진다.
func _die() -> void:
	_alive = false
	if _fate == &"" and _frost_left > 0.0:
		_fate = FATE.FROZEN_FATE
	if ward != null:
		ward.felled(self)
	if _fate != &"" and not raid_priority and not is_boss():
		Events.monster_fell.emit(_fate, global_position, visual_height, Vector3(_push.x, 0.0, -_push.y))
	Events.monster_killed.emit(monster_id, global_position, int(_def.get("gold", 0)))
	if _sprite == null or _sprite.pixel_size <= 0.0 or _arrival > 0.0 or raid_priority or is_boss():
		ObjectPool.release_self(self)
		return
	if is_in_group(WOUNDED_GROUP):
		remove_from_group(WOUNDED_GROUP)
	_leave_field()
	_recoil_left = 0.0
	_death_sec = FATE.death_sec(_fate, DEATH_SEC) if _grave == Vector3.INF else FATE.DRAWN_SEC
	_dying = _death_sec
	_fallen = true
	_shadow.visible = false
	_death_pose()


func _sinking(t: float) -> Array:
	var cam := get_viewport().get_camera_3d()
	var goal := Vector2(0.0, _grave_lift)
	if cam != null:
		var away := _grave - global_position
		goal += Vector2(away.dot(cam.global_basis.x), away.dot(cam.global_basis.y))
	return FATE.drawn(t, _rest_offset * _sprite.pixel_size, goal / bulk, aura)


func _death_pose() -> void:
	var t := 1.0 - _dying / _death_sec
	var look := FATE.death(_fate, t, _push if _pulled > 0.0 else Vector2.ZERO, _pulled) if _grave == Vector3.INF else _sinking(t)
	if not look.is_empty():
		var size: Vector2 = look[0]
		_sprite.scale = Vector3(size.x, size.y, 1.0)
		_sprite.offset = Vector2(0.0, _rest_offset) + (look[1] as Vector2) / _sprite.pixel_size
		_sprite.set_tint(look[2])
		_sprite.set_alpha(float(look[3]))
		return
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
		_unseen += delta
		if not Foes.in_view(self):
			return
		var pose := _motion.advance(_sprite,_unseen,current_speed(),_swing_age)
		_unseen = 0.0
		if _arrival<=0.0 and pose!=_swing_pose and (pose.is_zero_approx() or pose.distance_squared_to(_swing_pose)>=POSE_STEP*POSE_STEP):
			_swing_pose = pose
			_recoil_pose()


## 추격자는 달리면서 재공격을 준비한다. 마지막 걸음에서만 선행 동작을 시작하며,
## 용사가 빠져나가면 사거리 밖에서 타격하지 않고 다시 준비한다.
func _advance_combat(delta: float) -> void:
	_slow_t = maxf(0.0, _slow_t - delta)
	_retarget_cd -= delta
	if ward != null:
		ward.tend(self, delta)
	if _post_left > 0.0:
		_post_left -= delta
		if _post_left <= 0.0:
			_retarget_cd = 0.0
	if _retarget_cd <= 0.0 or not _is_valid_target(_target):
		var next := _pick_target()
		if next != _target:
			_target = next
			_windup_sec = float(GameDB.bal("march.hunter_windup", {}).get(GameDB.FROST.role_id(monster_id), 0.0)) if next is Player else 0.0
			if _windup_sec > 0.0:
				_windup_approach = _windup_sec * clampf(float(GameDB.bal("march.windup_approach_share", 0.0)), 0.0, 1.0)
			_attack_cd = maxf(_attack_cd, _windup_sec)
		_retarget_cd = 0.5
	if _post_left > 0.0:
		if _target == null:
			_return_to_post(delta)
			return
	elif is_marching():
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
	var gap := to_target.length() - reach
	var speed := current_speed()
	var approach := maxf(0.0, gap) / maxf(speed, 0.01)
	if _windup_sec > 0.0 and gap > 0.0:
		var floor_sec := _windup_sec if approach >= _windup_approach else 0.0
		_attack_cd = maxf(floor_sec, _attack_cd - delta)
	var eta := maxf(_attack_cd, approach) if _windup_sec > 0.0 else _attack_cd + approach
	if _grand and _motion != null:
		var near := eta <= _motion.lead()
		if near and not _winding:
			Events.monster_winding.emit(monster_id, self, to_target, eta)
		_winding = near
	if gap > 0.0:
		_swing(to_target, eta, delta, true)
		_stand_at(global_position + to_target.normalized() * speed * delta)
		return
	_attack_cd -= delta
	if _attack_cd <= 0.0:
		_attack_cd = float(_def.get("attack_interval", 1.0))
		_swing_age = 0.0
		Events.monster_attacked.emit(monster_id, global_position, _target.global_position)
		_target.take_damage(float(_def.get("damage", 0.0)) * fury, self)
	_swing(to_target, _attack_cd, delta)


## 지키던 자리에서 끌려 나왔으면 돌아가고, 제자리면 숨을 고른다
func _return_to_post(delta: float) -> void:
	var back := _post - global_position
	back.y = 0.0
	if back.length() < 0.4:
		_swing(Vector3.ZERO, INF, delta)
		return
	_swing(back, INF, delta, true)
	_stand_at(global_position + back.normalized() * minf(current_speed() * delta, back.length()))


## 관문 직후의 짧은 차선 보정점에서 좌우로 뒤집히지 않도록 출구 너머 첫 걸음을 본다.
func _face_exit() -> void:
	var distance := maxf(1.9, current_speed() * 0.65 + WAYPOINT_REACH)
	_exit_index = 1
	while _exit_index + 1 < _path.size() and _path[0].distance_to(_path[_exit_index]) < distance:
		_exit_index += 1
	if _motion != null:
		_motion.face(_path[_exit_index]-_path[0],true)
		_motion.advance(_sprite,0.0,current_speed(),_swing_age)


## 관문 중심에서 걸어 나오며 발이 길에 닿는다. 경로와 판정은 처음부터 실제 위치를 쓴다.
func _show_arrival() -> void:
	var emerge := smoothstep(0.0, 1.0, 1.0 - _arrival)
	var initial := minf(0.54, 1.32 / visual_height)
	var factor := lerpf(initial, 1.0, emerge)
	var lift := (1.42 - 0.5 * initial * visual_height) * (1.0 - emerge)
	_sprite.scale = Vector3.ONE * factor
	_sprite.offset.y = _rest_offset + lift / (_sprite.pixel_size * factor)
	_sprite.set_alpha(smoothstep(0.0, 0.47, 1.0 - _arrival) * 0.85 + 0.15)
	_shadow.scale = Vector3.ONE * hit_radius * 2.4 * _size * factor


func _march(delta: float) -> void:
	var goal := _path[_path_i]
	var to_goal := Vector2(goal.x - global_position.x, goal.y - global_position.z)
	if to_goal.length() <= WAYPOINT_REACH:
		_path_i += 1
		return
	if _motion != null and _path_i > _exit_index:
		_motion.face(to_goal,true)
	var step := to_goal.normalized() * minf(current_speed() * delta, to_goal.length())
	_stand_at(global_position + Vector3(step.x, 0.0, step.y))


## 땅 위 그 자리로. 자리는 한 번에 넣는다 (가로 · 높이를 따로 넣으면 몸에 딸린 것이 두 번씩 움직인다)
func _stand_at(at: Vector3) -> void:
	at.y = _layout.height_at(Vector2(at.x, at.z))
	global_position = at


func _sees_player() -> bool:
	if _aggro_radius <= 0.0 or _target == null or not _target.is_in_group("players"):
		return false
	return MapLayout.ground_distance_squared(global_position, _target.global_position) <= _aggro_radius * _aggro_radius


## target 이 "player" 면 가장 가까운 살아있는 용사, 없으면 마법진으로.
func _pick_target() -> Node3D:
	if _post_left > 0.0:
		for p: Node3D in get_tree().get_nodes_in_group("players"):
			if _is_valid_target(p) and MapLayout.ground_distance_squared(_post, p.global_position) <= POST_REACH * POST_REACH:
				return p
		return null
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


## 이미 지워진 대상도 들어온다. 매개변수를 Node 로 적으면 그때 검사하기 전에 오류가 나고 마물이 멈춘다
func _is_valid_target(t: Variant) -> bool:
	return is_instance_valid(t) and t.has_method("take_damage") \
		and (not t.has_method("is_targetable") or t.is_targetable())


func _update_flash(delta: float) -> void:
	if wound_age < WOUND_SEC:
		wound_age += delta
		if wound_age >= WOUND_SEC:
			remove_from_group(WOUNDED_GROUP)
	if _recoil_left > 0.0:
		_recoil_left = maxf(0.0, _recoil_left - delta)
		_recoil_pose()
	if _flash > 0.0 or _frost_left > 0.0 or _stain_left > 0.0:
		_flash = maxf(0.0, _flash - delta)
		_stain_left = maxf(0.0, _stain_left - delta)
		_frost_left = maxf(0.0, _frost_left - delta)
		_paint_flash()


func _paint_flash() -> void:
	var strength := smoothstep(0.0, 0.74, _flash / HIT_FLASH_SEC)
	if _sprite != null:
		var base := Color.WHITE.lerp(_frost_color, smoothstep(0.0, 0.42, _frost_left)) * FATE.stain(_stain, _stain_left)
		var glare := 0.78 * smoothstep(0.087, 0.15, _flash) if _recoil_left > 0.0 else 0.0
		var lit := _flash_color.lerp(Color(1.58, 1.53, 1.47), glare)
		_sprite.set_tint(base.lerp(lit, strength))
	else:
		Visuals.set_color(_mesh, _base_color.lerp(Color.WHITE, strength))


## 그 종의 걸음과 공격. 선 그림으로 미끄러지는 몬스터는 없다: 새 종은 그림과 함께 걸음(FOREST_MOTION · WINTER_MOTION · CASTLE_MOTION)을 가져야 한다
func _gait(art: String) -> MOTION:
	if art.begins_with(GameDB.FROST.KIN) and WINTER_MOTION.STRIDE.has(art.get_file()):
		return WINTER_MOTION.new(art.get_file(), visual_height)
	if art.begins_with(GameDB.FROST.CASTLE) and CASTLE_MOTION.STRIDE.has(art.get_file()):
		return CASTLE_MOTION.new(art.get_file(), visual_height)
	if FOREST_MOTION.PROFILES.has(art):
		return FOREST_MOTION.new(art, visual_height)
	GameLog.error("Monster", "'%s' 의 걸음이 없음 → forest_motion.gd PROFILES · frost_motion.gd STRIDE · castle_motion.gd STRIDE 가운데 하나에 넣는다" % art)
	return null


## 화면에 서는 키
static func stature(radius: float, size: float) -> float:
	return radius * SPRITE_HEIGHT_PER_RADIUS * size * float(GameDB.bal("visual.monster_scale", 1.0))


func _build_visual() -> void:
	var stage := _layout.map_id if _layout != null and GameDB.FROST.SETS.has(_layout.map_id) else ""
	var art := GameDB.FROST.sprite(stage,monster_id)
	if _visual_id != art:
		_motion = null
		_visual_id = art
		_size = float(GameDB.foe_def(stage, monster_id).get("size", 1.0))
		visual_height = stature(hit_radius, _size)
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
			_rest_offset -= float(SpriteVisual.frames_of(art)["foot"]) * float(SpriteVisual.frames_of(art)["scale"])
			_motion = _gait(art)
		if _shadow == null:
			_shadow = Visuals.blob_shadow(1.0, 0.5)
			add_child(_shadow)
		_shadow.scale = Vector3.ONE * hit_radius * 2.4 * _size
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
