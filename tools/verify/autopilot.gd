## 자동 검증용 조종: 설치할 땅(MapLayout.build_spots)들을 마법진을 거쳐 차례로 돈다 (자리 → 마법진 옆 → 다음 자리). Player.set_move_driver(autopilot.move) 로 연결.
class_name Autopilot
extends RefCounted

const REACH := 0.4
const HUB := Vector2(0, 2.5)

var body: Node3D
var _route: Array[Vector2] = []
var _i := 0


func _init(p_body: Node3D, stops: Array[Vector2]) -> void:
	body = p_body
	for s: Vector2 in stops:
		_route.append(s)
		_route.append(HUB)
	if _route.is_empty():
		_route.append(HUB)


func move() -> Vector2:
	if not is_instance_valid(body):
		return Vector2.ZERO
	var to_goal := _route[_i] - Vector2(body.global_position.x, body.global_position.z)
	if to_goal.length() <= REACH:
		_i = (_i + 1) % _route.size()
		return Vector2.ZERO
	return to_goal.limit_length(1.0)
