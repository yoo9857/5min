## 이동 입력: 키보드(WASD/방향키) + 터치 가상 조이스틱(화면 아무 곳이나 드래그) + 게임패드 왼쪽 스틱(Pad).
## 온라인(Phase 2)에서는 이 노드를 네트워크 입력으로 바꿔 끼우면 된다.
class_name PlayerInput
extends Node

const JOYSTICK_RADIUS_PX := 90.0
const FRAME := preload("res://game/ui/hud/hud_frame.gd")
const DEADZONE := 0.15

var _touch_index := -1
var _touch_origin := Vector2.ZERO
var _touch_vec := Vector2.ZERO


## 설정되면 키보드·터치 대신 이 함수의 결과를 쓴다 (() -> Vector2)
var driver: Callable


func get_move_vector() -> Vector2:
	if driver.is_valid():
		return (driver.call() as Vector2).limit_length(1.0)
	var kb := Vector2(
		_axis(KEY_D, KEY_RIGHT) - _axis(KEY_A, KEY_LEFT),
		_axis(KEY_S, KEY_DOWN) - _axis(KEY_W, KEY_UP))
	var v := kb if kb != Vector2.ZERO else _touch_vec if _touch_vec != Vector2.ZERO else Pad.stick()
	if v.length() < DEADZONE:
		return Vector2.ZERO
	return v.limit_length(1.0)


func _axis(a: Key, b: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_touch_origin = event.position
			_touch_vec = Vector2.ZERO
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_touch_vec = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_touch_vec = ((event.position - _touch_origin) / (JOYSTICK_RADIUS_PX * FRAME.zoom_of(self))).limit_length(1.0)


## 손가락을 뗀 것을 듣지 못하게 되는 때(다른 앱 · 카드 창 · 일시정지)에는 놓은 것으로 본다: 안 놓으면 돌아왔을 때 용사가 혼자 걷는다
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_PAUSED]:
		_touch_index = -1
		_touch_vec = Vector2.ZERO
