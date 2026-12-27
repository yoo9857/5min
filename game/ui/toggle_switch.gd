## 켜고 끄는 스위치 (설정 줄): 알약 모양 길 위를 구슬이 미끄러진다. 켜지면 길이 금색, 꺼지면 어두운 돌색.
## 누르면 toggled(on). 손가락으로 한 번 눌러도 엔진은 터치와 마우스를 둘 다 보내므로 (emulate_mouse_from_touch) 마우스만 듣는다: 둘 다 들으면 두 번 뒤집혀 제자리다. 구슬은 _process 에서 목표 쪽으로 부드럽게 따라간다 (멈춘 화면에서도 움직이게 늘 처리).
class_name ToggleSwitch
extends Control

signal toggled(on: bool)

const SIZE := Vector2(96, 48)
const TRACK_ON := Color(1.0, 0.82, 0.32)
const TRACK_OFF := Color(0.16, 0.17, 0.26)
const EDGE := Color(0.05, 0.04, 0.1, 0.95)
const KNOB := Color(0.96, 0.95, 1.0)
const BORDER := 3.0
const KNOB_INSET := 6.0
const SLIDE_SPEED := 9.0

var on := false:
	set(value):
		if on != value:
			on = value
			set_process(true)
var ornament: Callable
var _at := 0.0
## 이 스위치를 누르고 있다 (떼는 순간 뒤집힌다)
var _held := false


static func create(start_on: bool) -> ToggleSwitch:
	var t := ToggleSwitch.new()
	t.on = start_on
	t._at = 1.0 if start_on else 0.0
	t.custom_minimum_size = SIZE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.set_process(false)
	return t


func set_on(value: bool) -> void:
	if value == on:
		return
	on = value
	toggled.emit(on)


func _gui_input(event: InputEvent) -> void:
	if has_focus() and event.is_action_pressed("ui_accept"):
		accept_event()
		set_on(not on)
		return
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_held = true
	elif _held:
		_held = false
		if Rect2(Vector2.ZERO, size).has_point(click.position):
			set_on(not on)


## 누른 채 목록을 밀기 시작했다 → 뒤집지 않는다
func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN:
		_held = false


func _process(delta: float) -> void:
	var goal := 1.0 if on else 0.0
	if is_equal_approx(_at, goal):
		set_process(false)
		return
	_at = move_toward(_at, goal, SLIDE_SPEED * delta)
	queue_redraw()


func _draw() -> void:
	var track := Rect2((size - SIZE) * 0.5, SIZE)
	var from := track.position + Vector2(SIZE.y * 0.5, SIZE.y * 0.5)
	var center := from + Vector2((SIZE.x - SIZE.y) * _at, 0.0)
	if ornament.is_valid():
		ornament.call(self, center, _at)
		return
	var edge := StyleBoxFlat.new()
	edge.bg_color = EDGE
	edge.set_corner_radius_all(int(SIZE.y * 0.5))
	edge.anti_aliasing = true
	draw_style_box(edge, track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = TRACK_OFF.lerp(TRACK_ON, _at)
	fill.set_corner_radius_all(int(SIZE.y * 0.5))
	fill.anti_aliasing = true
	draw_style_box(fill, track.grow(-BORDER))
	var r := SIZE.y * 0.5 - KNOB_INSET
	draw_circle(center, r + 2.0, EDGE)
	draw_circle(center, r, KNOB)
