## 투사체 (풀링 대상). 물리 엔진 대신 거리 계산으로 충돌 → 몬스터가 많아도 가볍다.
class_name Projectile
extends Node3D

## 공 그림 높이 (노드는 땅 높이에서 거리로 충돌을 재고, 공만 위에 그린다)
const BALL_Y := 0.8
const BALL_COLOR := Color(1.0, 0.95, 0.5)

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


func _init() -> void:
	_ball = Visuals.sphere(hit_radius, BALL_COLOR)
	_ball.position.y = BALL_Y
	add_child(_ball)


## visual_offset: 공 그림이 처음 보이는 자리(지팡이 끝 등)가 판정 위치(from + BALL_Y)에서 떨어진 만큼. equip.muzzle_drop_sec 동안 0 으로 줄어
## 공이 판정 경로에 합류한다 — 판정(거리 계산)은 언제나 from 에서 시작하는 땅 높이 경로라 조준이 어긋나지 않는다. color: 공 색 (무기 빛 색)
func launch(from: Vector3, direction: Vector3, p_speed: float, p_damage: float, p_range: float, p_pierce: int,
		visual_offset: Vector3 = Vector3.ZERO, color: Color = BALL_COLOR) -> void:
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
	_offset = visual_offset
	_drop_sec = maxf(0.01, float(GameDB.bal("equip.muzzle_drop_sec", 0.18)))
	_drop_t = 0.0
	_ball.position = Vector3(0.0, BALL_Y, 0.0) + visual_offset
	Visuals.set_color(_ball, color)


func on_despawn() -> void:
	_hit_ids.clear()


func _physics_process(delta: float) -> void:
	global_position += _dir * speed * delta
	if _drop_t < _drop_sec:
		_drop_t += delta
		_ball.position = Vector3(0.0, BALL_Y, 0.0) + _offset * (1.0 - EquipPose.ease_t("out", minf(1.0, _drop_t / _drop_sec)))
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
			monster.take_damage(damage, self)
			if pierce <= 0:
				ObjectPool.release_self(self)
				return
			pierce -= 1
