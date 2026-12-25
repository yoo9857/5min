## 적의 이동 경로와 실제 타격 시점에 맞춰 방향별 동작을 재생한다.
@abstract
extends RefCounted

const IDLE := [&"idle_side",&"idle_down",&"idle_up"]
const WALK := [&"walk_side",&"walk_down",&"walk_up"]
const HIT := [&"attack_side",&"attack_down",&"attack_up"]
var _gait: float
var _age := 0.0
var _step := 0.0
var _side := -1
var _heading := Vector2.DOWN
var _left := false
var _walking := false
var _eta := INF
var _recover := 0.0


func start(sprite: SpriteVisual,position: Vector3) -> void:
	_age = 0.0
	_step = 0.0
	_gait = fposmod(position.x*0.17+position.z*0.23+float(sprite.get_instance_id()%97)/97.0,1.0)
	_side = -1
	_left = false
	_heading = Vector2.DOWN
	_eta = INF
	_walking = false
	sprite.reset_pose(IDLE[1])
	sprite.pause()


func face(vector: Vector2, moving: bool, eta := INF) -> void:
	_walking = moving
	_eta = eta
	if vector.length_squared()<0.0001:
		return
	_heading = vector.normalized()
	var horizontal := absf(_heading.x)
	var threshold := 0.605 if _side == 0 else (0.777 if _side>0 else 0.707)
	if horizontal >= threshold:
		_side = 0
		_left = _heading.x<0.0
	else:
		_side = 1 if _heading.y>0.0 else 2
		_left = false


## 닿기 몇 초 전부터 팔을 드는가
func lead() -> float:
	return 0.0


## 지금 왼쪽을 보고 있는가 (그림을 뒤집었는지와 상관없이)
func faces_left() -> bool:
	return _left


## 공격 중에 목표를 다시 따라볼 수 있는지 지정한다.
func follows_target(since: float, _moving := false) -> bool:
	return since>=_recover


@abstract
func advance(sprite: SpriteVisual,delta: float,speed: float,since: float) -> Vector3
