## 터치 조이스틱 보이기: 손가락을 댄 곳에 반투명 원, 끄는 방향으로 손잡이. 이동 자체는 PlayerInput 이 한다 (같은 반경을 쓴다).
## 버튼 위 터치는 GUI 가 먼저 가져가므로 PlayerInput 과 똑같이 _unhandled_input 만 본다.
class_name JoystickView
extends Control

const RING_COLOR := Color(1, 1, 1, 0.18)
const RING_EDGE := Color(1, 1, 1, 0.45)
const KNOB_COLOR := Color(1, 1, 1, 0.55)
const KNOB_RATIO := 0.42

var _index := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _index == -1:
			_index = event.index
			_origin = event.position
			_knob = Vector2.ZERO
		elif not event.pressed and event.index == _index:
			_index = -1
		queue_redraw()
	elif event is InputEventScreenDrag and event.index == _index:
		_knob = ((event.position - _origin) / get_global_transform().get_scale()).limit_length(PlayerInput.JOYSTICK_RADIUS_PX)
		queue_redraw()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		release()


func release() -> void:
	_index = -1
	queue_redraw()


## 손가락 자리 (화면 좌표) → 이 노드 안의 자리. 가로 화면에서는 HUD 가 커져 있어 원도 같은 배율로 크다 (PlayerInput 도 같은 반경)
func _draw() -> void:
	if _index == -1:
		return
	var r := PlayerInput.JOYSTICK_RADIUS_PX
	var at := get_global_transform().affine_inverse() * _origin
	draw_circle(at, r, RING_COLOR)
	draw_arc(at, r, 0.0, TAU, 48, RING_EDGE, 3.0, true)
	draw_circle(at + _knob, r * KNOB_RATIO, KNOB_COLOR)
