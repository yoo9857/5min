## 투사체 (풀링 대상). 물리 엔진 대신 거리 계산으로 충돌 → 몬스터가 많아도 가볍다.
class_name Projectile
extends Node3D

var damage: float = 0.0
var speed: float = 10.0
var pierce: int = 0
var hit_radius: float = 0.25
var _dir := Vector3.FORWARD
var _life := 0.0
var _hit_ids: Dictionary = {}


func _init() -> void:
	var mi := Visuals.sphere(hit_radius, Color(1.0, 0.95, 0.5))
	mi.position.y = 0.8
	add_child(mi)


func launch(from: Vector3, direction: Vector3, p_speed: float, p_damage: float, p_range: float, p_pierce: int) -> void:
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


func on_despawn() -> void:
	_hit_ids.clear()


func _physics_process(delta: float) -> void:
	global_position += _dir * speed * delta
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
