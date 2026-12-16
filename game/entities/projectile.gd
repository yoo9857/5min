## 투사체 (풀링 대상). 물리 엔진 대신 거리 계산으로 충돌 → 몬스터가 많아도 가볍다.
class_name Projectile
extends Node3D

## 무기 끝 오프셋의 기준 높이. 실제 충돌은 지면, 효과는 화면상 용사의 가슴 높이에 맞춘다.
const BALL_Y := 0.8
const BALL_COLOR := Color(1.0, 0.95, 0.5)
const ATTACK_FX := preload("res://game/entities/hero_attack.gd")
const TAIL_SEC := 0.085
const CHEST_HEIGHT := 0.97

var damage: float = 0.0
var speed: float = 10.0
var pierce: int = 0
var hit_radius: float = 0.25
var _dir := Vector3.FORWARD
var _life := 0.0
var _hit_ids: Dictionary = {}
var _ball: MeshInstance3D
var _drop_sec := 0.18
var _drop_t := 0.0
var _offset := Vector3.ZERO
var _center := Vector3.UP * BALL_Y
var _impacts: ATTACK_FX
var _light := Color.WHITE


func _init() -> void:
	_ball = MeshInstance3D.new()
	_ball.mesh = ATTACK_FX.flight_mesh()
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.extra_cull_margin = 1.1
	_ball.position.y = BALL_Y
	add_child(_ball)


## visual_offset은 from + UP * BALL_Y 에서 무기 끝까지의 거리다.
## 처음 한 번만 무기 끝을 읽고, 그 뒤에는 용사가 움직여도 원래 정한 경로를 따라간다.
func launch(from: Vector3, direction: Vector3, p_speed: float, p_damage: float, p_range: float, p_pierce: int,
		visual_offset: Vector3 = Vector3.ZERO, color: Color = BALL_COLOR, shape := 0, impacts: ATTACK_FX = null) -> void:
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		direction = Vector3.FORWARD
	global_position = from
	_dir = direction.normalized()
	speed = maxf(0.1, p_speed)
	damage = maxf(0.0, p_damage)
	pierce = maxi(0, p_pierce)
	_life = maxf(0.05, p_range / speed)
	_hit_ids.clear()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_center = cam.global_basis.y * CHEST_HEIGHT if cam != null else Vector3.UP * BALL_Y
	_offset = visual_offset + Vector3.UP * BALL_Y - _center if not visual_offset.is_zero_approx() else Vector3.ZERO
	_drop_sec = maxf(0.01, float(GameDB.bal("equip.muzzle_drop_sec", 0.18)))
	_drop_t = 0.0
	_ball.position = _center + _offset
	_impacts = impacts
	_light = color
	var linear := color.srgb_to_linear()
	_ball.set_instance_shader_parameter("palette", Vector4(linear.r, linear.g, linear.b, shape))
	_orient(_dir)


func on_despawn() -> void:
	_hit_ids.clear()
	_impacts = null


func _orient(motion: Vector3) -> void:
	_ball.set_instance_shader_parameter("flight", Vector4(motion.x, motion.y, motion.z, _drop_t))


## 꼬리는 실제 그림이 지난 곡선을 따라간다. 무기 끝에서 발사한 탄도 판정 위치는 그대로다.
func _offset_at(age: float) -> Vector3:
	return _offset * (1.0 - EquipPose.ease_t("out", minf(1.0, age / _drop_sec)))


func _physics_process(delta: float) -> void:
	global_position += _dir * speed * delta
	_drop_t += delta
	if not _offset.is_zero_approx() and _drop_t - delta < _drop_sec + TAIL_SEC:
		var offset := _offset_at(_drop_t)
		_ball.position = _center + offset
		var span := minf(TAIL_SEC, _drop_t)
		_orient(_dir * speed * span + offset - _offset_at(_drop_t - span))
	else:
		_orient(_dir * speed * minf(TAIL_SEC, _drop_t))
	_life -= delta
	if _life <= 0.0:
		ObjectPool.release_self(self)
		return
	for m: Node in get_tree().get_nodes_in_group("monsters"):
		var monster := m as Monster
		if monster == null or _hit_ids.has(monster.get_instance_id()):
			continue
		var r := hit_radius + monster.hit_radius
		if global_position.distance_squared_to(monster.global_position) <= r * r:
			_hit_ids[monster.get_instance_id()] = true
			if is_instance_valid(_impacts) and damage > 0.0:
				var cam := get_viewport().get_camera_3d()
				var up := cam.global_basis.y if cam != null else Vector3.UP
				var target := monster.global_position + up * (monster.visual_height * 0.44)
				_impacts.hit(_ball.global_position.lerp(target, 0.64), _dir, _light)
			monster.take_damage(damage, self)
			if pierce <= 0:
				ObjectPool.release_self(self)
				return
			pierce -= 1
