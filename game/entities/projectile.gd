## 투사체 (풀링 대상). 물리 엔진 대신 거리 계산으로 충돌 → 몬스터가 많아도 가볍다.
class_name Projectile
extends Node3D

## 무기 끝 오프셋의 기준 높이. 실제 충돌은 지면, 효과는 화면상 용사의 가슴 높이에 맞춘다.
const BALL_Y := 0.8
const BALL_COLOR := Color(1.0, 0.95, 0.5)
const ATTACK_FX := preload("res://game/entities/hero_attack.gd")
const TAIL_SEC := 0.125
const CHEST_HEIGHT := 0.97

var damage: float = 0.0
## 용사 치명타 확률 (패시브 공명 보너스 crit_chance, launch 뒤 쏜 쪽이 넣는다). 치명타 = 피해 × balance hero_crit.mult
var crit_chance := 0.0
## 상성 (Affinity): 쏜 쪽의 속성 · 때리는 방식. launch 뒤 쏜 쪽이 넣는다
var element := ""
var strike := ""
var speed: float = 10.0
var pierce: int = 0
var hit_radius: float = 0.25
## 맞은 적이 밀리는 정도 (1 = 보통, 기본 공격 마무리 일격은 더 크다 — Monster._react_to_hit)
var power := 1.0
var _dir := Vector3.FORWARD
var _rise := 0.0
var _aim_span := 0.0
var _life := 0.0
## 이미 맞힌 적. 한 번에 여러 발을 쏘면 그 탄들이 같은 목록을 함께 쓴다 (share_hits) → 한 적은 한 번만 맞는다
var _hit_ids: Dictionary = {}
var _contacts: Array[Monster] = []
var _entry: Array[float] = []
var _ball: MeshInstance3D
var _drop_sec := 0.18
var _drop_t := 0.0
var _offset := Vector3.ZERO
var _center := Vector3.UP * BALL_Y
var _impacts: ATTACK_FX
var _light := Color.WHITE
var _shape := 0
var _scale := 1.0


func _init() -> void:
	_ball = MeshInstance3D.new()
	_ball.mesh = ATTACK_FX.flight_mesh()
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.extra_cull_margin = 3.4
	_ball.position.y = BALL_Y
	add_child(_ball)


## visual_offset은 from + UP * BALL_Y 에서 무기 끝까지의 거리다.
## 처음 한 번만 무기 끝을 읽고, 그 뒤에는 용사가 움직여도 원래 정한 경로를 따라간다.
## form = 그림의 (크기 배율, 베는 쪽 +1 · −1) — 판정은 그대로다. p_power = 맞은 적이 밀리는 정도
func launch(from: Vector3, direction: Vector3, p_speed: float, p_damage: float, p_range: float, p_pierce: int,
		visual_offset: Vector3 = Vector3.ZERO, color: Color = BALL_COLOR, shape := 0, impacts: ATTACK_FX = null,
		form := Vector2.ONE, p_power := 1.0) -> void:
	_rise = direction.y
	direction.y = 0.0
	_aim_span = direction.length()
	if direction.length_squared() < 0.0001:
		direction = Vector3.FORWARD
	global_position = from
	_dir = direction.normalized()
	speed = maxf(0.1, p_speed)
	damage = maxf(0.0, p_damage)
	crit_chance = 0.0
	pierce = maxi(0, p_pierce)
	_life = maxf(0.0, p_range) / speed
	_hit_ids = {}
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_center = cam.global_basis.y * CHEST_HEIGHT if cam != null else Vector3.UP * BALL_Y
	_offset = visual_offset + Vector3.UP * BALL_Y - _center if not visual_offset.is_zero_approx() else Vector3.ZERO
	_drop_sec = maxf(0.01, float(GameDB.bal("equip.muzzle_drop_sec", 0.18)))
	_drop_t = 0.0
	_ball.position = _center + _offset
	_impacts = impacts
	_light = color
	_shape = shape
	_scale = form.x
	power = p_power
	_ball.set_instance_shader_parameter("form", form)
	var linear := color.srgb_to_linear()
	_ball.set_instance_shader_parameter("palette", Vector4(linear.r, linear.g, linear.b, shape))
	_ball.set_instance_shader_parameter("aim", Vector4(_dir.x, _dir.y, _dir.z, _life))
	_orient(Vector3.ZERO)


## 같은 발사의 탄끼리 맞힌 적 목록을 함께 쓴다 (launch 뒤에 부른다). 이미 맞은 적은 관통 수를 쓰지 않고 지나간다
func share_hits(volley: Dictionary) -> void:
	_hit_ids = volley


func on_despawn() -> void:
	_hit_ids = {}
	_contacts.clear()
	_entry.clear()
	_impacts = null


func _orient(motion: Vector3) -> void:
	_ball.set_instance_shader_parameter("flight", Vector4(motion.x, motion.y, motion.z, _drop_t))


## 꼬리는 실제 그림이 지난 곡선을 따라간다. 무기 끝에서 발사한 탄도 판정 위치는 그대로다.
func _offset_at(age: float) -> Vector3:
	return _offset * (1.0 - EquipPose.ease_t("out", minf(1.0, age / _drop_sec)))


## 피해가 수락되면 무기 섬광, 파편, 불티가 같은 지점에서 터진다. 용은 움직이는 역린을 직접 조준한다.
func land(target: Vector3, pinpoint: bool) -> void:
	if not is_instance_valid(_impacts):
		return
	var contact := target if pinpoint else _ball.global_position.lerp(target, 0.76)
	_impacts.strike(contact, _dir, _light, _shape, _scale)
	Events.hero_blow_landed.emit(contact, _dir, _light, power if _hit_ids.size() == 1 else 1.0, _ball.global_position)


## 다리와 강둑 사이에서 탄 그림은 발사할 때 조준한 높이까지 이동한다.
func _rise_at(age: float) -> float:
	return _rise * minf(1.0, age * speed / _aim_span) if _aim_span > 0.01 else 0.0


func _physics_process(delta: float) -> void:
	var dt := minf(delta, _life)
	var from := global_position
	var travel := speed * dt
	var start_y := _rise_at(_drop_t)
	_drop_t += dt
	var span := minf(TAIL_SEC, _drop_t)
	var rise := _rise_at(_drop_t)
	var motion := _dir * speed * span + Vector3.UP * (rise - _rise_at(_drop_t - span))
	if not _offset.is_zero_approx() and _drop_t - dt < _drop_sec + TAIL_SEC:
		var offset := _offset_at(_drop_t)
		_ball.position = _center + offset
		motion += offset - _offset_at(_drop_t - span)
	_orient(motion)
	_life -= dt
	_collect_hits(from, travel)
	for i: int in _contacts.size():
		var target := _contacts[i]
		if not is_instance_valid(target) or not target.is_alive():
			continue
		var distance := _entry[i]
		global_position = from + _dir * distance + Vector3.UP * (_rise_at(_drop_t - dt + distance / speed) - start_y)
		_hit_ids[target.get_instance_id()] = true
		var hit := roll_hit()
		target.take_damage(hit.x, self, hit.y > 0.0, Color.TRANSPARENT, Vector3.INF, 1.0, &"", target.match_up(element, strike))
		if pierce <= 0:
			ObjectPool.release_self(self)
			return
		pierce -= 1
	global_position = from + _dir * travel + Vector3.UP * (rise - start_y)
	if _life <= 0.0:
		ObjectPool.release_self(self)


## 이번 틱에 지나간 선분과 발밑 원의 첫 접점을 구한다. 관통 가능한 수만큼만 가까운 순으로 유지한다.
func _collect_hits(from: Vector3, travel: float) -> void:
	_contacts.clear()
	_entry.clear()
	for monster: Monster in Foes.all(get_tree()):
		var r := hit_radius + monster.hit_radius
		var rel := monster.global_position - from
		if absf(rel.x) > travel + r or absf(rel.z) > travel + r or not monster.is_alive() or _hit_ids.has(monster.get_instance_id()):
			continue
		var along := rel.x * _dir.x + rel.z * _dir.z
		var side := rel.x * _dir.z - rel.z * _dir.x
		if along < -r or along > travel + r or absf(side) > r:
			continue
		var half_chord := sqrt(maxf(0.0, r * r - side * side))
		var contact := maxf(0.0, along - half_chord)
		if along + half_chord < 0.0 or contact > travel:
			continue
		var at := _entry.bsearch(contact, false)
		if at > pierce:
			continue
		if _contacts.size() > pierce:
			_contacts.pop_back()
			_entry.pop_back()
		_contacts.insert(at, monster)
		_entry.insert(at, contact)


## 한 번 맞힐 때의 (피해, 치명타면 1): 치명타 확률(crit_chance)에 걸리면 피해 × balance hero_crit.mult
func roll_hit() -> Vector2:
	if crit_chance > 0.0 and randf() < crit_chance:
		return Vector2(damage * float(GameDB.bal("hero_crit.mult", 1.8)), 1.0)
	return Vector2(damage, 0.0)

