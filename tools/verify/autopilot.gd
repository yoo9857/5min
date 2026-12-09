## 자동 검증용 조종: 마법진 둘레(반지름 4.5, 타워 자리를 지나감)를 따라 돈다. Player.set_move_driver(autopilot.move) 로 연결.
class_name Autopilot
extends RefCounted

const ORBIT_RADIUS := 4.5
const ANGULAR_SPEED := 0.5

var body: Node3D
var _start_ms := Time.get_ticks_msec()


func _init(p_body: Node3D) -> void:
	body = p_body


func move() -> Vector2:
	if not is_instance_valid(body):
		return Vector2.ZERO
	var t := (Time.get_ticks_msec() - _start_ms) / 1000.0 * Engine.time_scale
	var goal := Vector2(cos(t * ANGULAR_SPEED), sin(t * ANGULAR_SPEED)) * ORBIT_RADIUS
	var to_goal := goal - Vector2(body.global_position.x, body.global_position.z)
	return to_goal.limit_length(1.0) if to_goal.length() > 0.3 else Vector2.ZERO
