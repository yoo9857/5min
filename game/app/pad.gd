## 게임패드 (autoload Pad, 마지막). 메뉴 = 왼쪽 스틱 · 방향 단추로 커서를 움직이고 A 로 누른다, 오른쪽 스틱으로 굴린다, B = 뒤로 (Esc 와 같다)
## → 모든 창 · 단추가 마우스로 누른 것과 똑같이 움직여서, 새 화면을 만들 때 패드를 따로 생각하지 않아도 된다.
## 전투 중에는 스틱이 용사를 움직이고 (PlayerInput 이 Pad.stick 을 읽는다) 단추는 pressed 신호로 전투(BattleKeys)에 간다. 전투가 drive 로 "지금은 용사 차례"라고 알려 준다.
## 패드 신호는 여기서 모두 삼킨다: Godot 의 기본 포커스 이동(ui_* 에 스틱 · A 가 묶여 있다)까지 겹쳐 두 번 눌리지 않게.
extends CanvasLayer

## 용사 차례에 단추를 눌렀다
signal pressed(button: JoyButton)

## 우리가 만든 신호의 표시 (사람이 마우스 · 키를 만졌는지 가려낸다): 마우스는 장치 번호로, 키는 메타로 — ui_cancel 은 장치 번호가 다른 키를 받지 않는다
const DEVICE := 77
const OURS := "pad"
const DEAD := 0.22
const NUDGE := 0.35
const SCROLL_GAP := 0.05
const LAYER := 120
const CURSOR := 17.0

## 패드로 하고 있나 (마우스 · 키 · 손가락을 쓰면 꺼진다)
var active := false
## () -> bool: 지금 스틱이 용사를 움직이는가 (전투가 정한다, 비면 늘 커서)
var drive: Callable
var cursor := Vector2.ZERO
var _face := Control.new()
var _joy := 0
var _held := false
var _scroll_wait := 0.0
var _pulse := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = LAYER
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.draw.connect(_draw_cursor)
	_face.hide()
	add_child(_face)
	set_process(false)


func driving() -> bool:
	return drive.is_valid() and bool(drive.call())


## 왼쪽 스틱 (안 쓰면 0). 가운데의 떨림은 버린다
func stick() -> Vector2:
	if not active:
		return Vector2.ZERO
	return _axis(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)


func _axis(x: JoyAxis, y: JoyAxis) -> Vector2:
	var raw := Vector2(Input.get_joy_axis(_joy, x), Input.get_joy_axis(_joy, y))
	var pull := raw.length()
	return Vector2.ZERO if pull < DEAD else raw / pull * minf(1.0, (pull - DEAD) / (1.0 - DEAD))


func _input(event: InputEvent) -> void:
	var button := event as InputEventJoypadButton
	var motion := event as InputEventJoypadMotion
	if button == null and motion == null:
		if active and event.device != DEVICE and not event.has_meta(OURS) and _by_hand(event):
			_wake(false)
		return
	get_viewport().set_input_as_handled()
	if motion != null and absf(motion.axis_value) < NUDGE:
		return
	_joy = event.device
	_wake(true)
	if button != null:
		_on_button(button.button_index, button.pressed)


## 사람이 다른 조작으로 옮겨 갔나 (엔진이 마우스에서 흉내 낸 터치는 빼고)
static func _by_hand(event: InputEvent) -> bool:
	var mouse := event as InputEventMouseMotion
	if mouse != null:
		return mouse.relative.length() > 2.0
	return event is InputEventKey or event is InputEventMouseButton or (event is InputEventScreenTouch and event.device >= 0)


func _wake(on: bool) -> void:
	if active == on:
		return
	active = on
	set_process(on)
	if on and cursor == Vector2.ZERO:
		cursor = get_viewport().get_visible_rect().get_center()
	if not on:
		_release()
		_face.hide()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_button(index: JoyButton, down: bool) -> void:
	if driving():
		if down:
			pressed.emit(index)
		return
	match index:
		JOY_BUTTON_A:
			if down:
				_held = true
				_click(MOUSE_BUTTON_LEFT, true)
			else:
				_release()
		JOY_BUTTON_B, JOY_BUTTON_START:
			if down:
				_escape()


func _release() -> void:
	if _held:
		_held = false
		_click(MOUSE_BUTTON_LEFT, false)


func _process(delta: float) -> void:
	var menu := not driving()
	if menu != _face.visible:
		_face.visible = menu
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		if menu:
			cursor = get_viewport().get_visible_rect().get_center()
		else:
			_release()
	if not menu:
		return
	_pulse += delta
	var way := stick()
	for pair: Array in [[JOY_BUTTON_DPAD_LEFT, Vector2.LEFT], [JOY_BUTTON_DPAD_RIGHT, Vector2.RIGHT], [JOY_BUTTON_DPAD_UP, Vector2.UP], [JOY_BUTTON_DPAD_DOWN, Vector2.DOWN]]:
		if Input.is_joy_button_pressed(_joy, pair[0]):
			way += (pair[1] as Vector2) * 0.5
	move(way * way.length() * delta * float(GameDB.bal("pad.cursor_speed", 1100.0)))
	_scroll_wait -= delta
	var roll := _axis(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y).y
	if roll != 0.0 and _scroll_wait <= 0.0:
		_scroll_wait = SCROLL_GAP
		var wheel := MOUSE_BUTTON_WHEEL_DOWN if roll > 0.0 else MOUSE_BUTTON_WHEEL_UP
		_click(wheel, true, absf(roll))
		_click(wheel, false, absf(roll))
	_face.queue_redraw()


## 커서를 옮긴다 (화면 좌표). 마우스가 움직인 것과 같은 신호를 보낸다
func move(by: Vector2) -> void:
	if by == Vector2.ZERO:
		return
	var view := get_viewport().get_visible_rect()
	var before := cursor
	cursor = (cursor + by).clamp(view.position, view.end)
	var e := InputEventMouseMotion.new()
	e.relative = _to_window(cursor) - _to_window(before)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if _held else 0 as MouseButtonMask
	_send(e)


func _click(index: MouseButton, down: bool, factor := 1.0) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = down
	e.factor = factor
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if index == MOUSE_BUTTON_LEFT and down else 0 as MouseButtonMask
	_send(e)


func _send(e: InputEventMouse) -> void:
	e.device = DEVICE
	e.position = _to_window(cursor)
	e.global_position = e.position
	Input.parse_input_event(e)


func _to_window(at: Vector2) -> Vector2:
	return get_window().get_final_transform() * at


func _escape() -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.set_meta(OURS, true)
		e.keycode = KEY_ESCAPE
		e.physical_keycode = KEY_ESCAPE
		e.pressed = down
		Input.parse_input_event(e)


func _draw_cursor() -> void:
	var r := CURSOR * (0.82 if _held else 1.0 + 0.05 * sin(_pulse * 4.0))
	_face.draw_circle(cursor + Vector2(0, 3), r, Color(0, 0, 0, 0.35), true, -1.0, true)
	_face.draw_circle(cursor, r, Color(1.0, 0.95, 0.75, 0.9 if _held else 0.45), true, -1.0, true)
	_face.draw_arc(cursor, r, 0.0, TAU, 36, Color("ffd873"), 4.0, true)
	_face.draw_circle(cursor, 3.5, Color("3b2208"), true, -1.0, true)
