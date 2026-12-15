## 로비 하단 탭. 손가락을 따라 눌리는 그림과 고정된 터치 영역을 분리한다.
## 모든 칸과 금장 표식이 한 시계를 공유한다. 도중에 다시 고르면 그 프레임의 자세에서 이어 간다.
extends Control

const BAR_HEIGHT := 150.0
const ICON := 80.0
const DOT := 19.0
const LIFT := 0.18
const TRAVEL := 0.22
const SETTLE := 0.46
const CREAM := Color("ffebbb")
const GOLD := Color("eac183")
const IDLE := Color("c6cbe0")
const GLOW := preload("res://art/gacha/spark_dot.png")
const SPARK := preload("res://art/gacha/spark_star.png")

var cells: Dictionary = {}
var _active := ""
var _elapsed := SETTLE
var _cursor := 0.0
var _from := 0.0
var _to := 0.0
var _left := 0.0
var _right := 0.0
var _width := 0.0


func setup(tabs: Array[Dictionary], safe: Dictionary, on_selected: Callable) -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -(BAR_HEIGHT + float(safe["bottom"]))
	_left = float(safe["left"])
	_right = float(safe["right"])
	var empty := StyleBoxEmpty.new()
	for tab: Dictionary in tabs:
		var id: String = tab["id"]
		var cell := Button.new()
		cell.set_meta("no_click_fx", true)
		cell.focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			cell.add_theme_stylebox_override(state, empty)
		cell.pressed.connect(on_selected.bind(id))
		cell.button_down.connect(_press.bind(id, true))
		cell.button_up.connect(_press.bind(id, false))
		cell.mouse_exited.connect(_press.bind(id, false))
		add_child(cell)
		var icon := IconView.create(id, ICON)
		icon.size = Vector2.ONE * ICON
		icon.pivot_offset = icon.size * 0.5
		cell.add_child(icon)
		var label := UiTheme.label(T.t(str(tab["label"])), 23, CREAM)
		label.add_theme_constant_override("outline_size", 4)
		label.visible = false
		cell.add_child(label)
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", UiTheme.box(Color("ed3759"), CREAM, 2, 0, int(DOT)))
		dot.size = Vector2.ONE * DOT
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.visible = false
		cell.add_child(dot)
		cells[id] = {
			"cell": cell, "icon": icon, "label": label, "dot": dot, "index": cells.size(),
			"held": false, "press": 0.0, "start": Vector4.ZERO, "pose": Vector4.ZERO,
		}
	resized.connect(_layout)
	set_process(false)


func _layout() -> void:
	_width = maxf(0.0, size.x - _left - _right) / cells.size()
	for id: String in cells:
		var n: Dictionary = cells[id]
		var cell: Button = n["cell"]
		cell.position = Vector2(_left + float(n["index"]) * _width, 0.0)
		cell.size = Vector2(_width, BAR_HEIGHT)
		(n["label"] as Label).size = Vector2(_width, 32.0)
		(n["dot"] as Panel).position = Vector2(_width - DOT - 14.0, 15.0)
	_update(0.0)


func select(id: String, animate: bool) -> void:
	if animate and id == _active and _elapsed < LIFT:
		_press(id, false)
		return
	_active = id
	_from = _cursor
	_to = float(cells[id]["index"])
	_elapsed = 0.0 if animate else SETTLE
	for key: String in cells:
		var n: Dictionary = cells[key]
		n["start"] = n["pose"]
		n["held"] = false
		if not animate:
			n["press"] = 0.0
		(n["label"] as Label).visible = key == id
	_update(0.0)


func _press(id: String, held: bool) -> void:
	var n: Dictionary = cells[id]
	if held == bool(n["held"]):
		return
	n["held"] = held
	set_process(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and _active != "":
		select(_active, false)


func _process(delta: float) -> void:
	_elapsed = minf(SETTLE, _elapsed + delta)
	_update(delta)


func _update(delta: float) -> void:
	_cursor = lerpf(_from, _to, smoothstep(0.0, TRAVEL, _elapsed))
	var moving := _elapsed < SETTLE
	for id: String in cells:
		var n: Dictionary = cells[id]
		var on := id == _active
		var held: bool = n["held"]
		var press := move_toward(float(n["press"]), 1.0 if held else 0.0, delta / (0.065 if held else 0.1))
		n["press"] = press
		moving = moving or (press < 1.0 if held else press > 0.0)
		var start: Vector4 = n["start"]
		var pose := start.lerp(Vector4.ZERO, smoothstep(0.0, LIFT, _elapsed))
		if on and _elapsed < SETTLE:
			pose = start.lerp(_reaction(id), smoothstep(0.0, 0.05, _elapsed))
		if on:
			pose.x = lerpf(start.x, 1.0, smoothstep(0.0, LIFT, _elapsed))
		n["pose"] = pose
		var icon: IconView = n["icon"]
		var ratio := minf(1.0, _width / 122.0) * (1.0 + pose.x * 0.22 - 0.12 * press)
		icon.position = Vector2(_width * 0.5, 76.0 - pose.x * 16.0 + pose.y + press * 5.0) - icon.pivot_offset
		icon.scale = Vector2(1.0 - pose.w, 1.0 + pose.w) * ratio
		icon.rotation_degrees = pose.z
		icon.modulate = IDLE.lerp(Color.WHITE, pose.x + press * 0.35)
		if on:
			var label: Label = n["label"]
			label.position.y = 108.0 + (1.0 - pose.x) * 8.0
			label.modulate.a = pose.x
	set_process(moving)
	queue_redraw()


## 선택 비율, 상하 이동, 기울기, 세로 신축. 예비 동작과 반동을 짧게 겹친다.
func _reaction(id: String) -> Vector4:
	var dip := smoothstep(0.0, 0.05, _elapsed) * (1.0 - smoothstep(0.05, 0.12, _elapsed))
	var up := smoothstep(0.03, 0.14, _elapsed) * (1.0 - smoothstep(0.14, 0.26, _elapsed))
	var land := smoothstep(0.17, 0.25, _elapsed) * (1.0 - smoothstep(0.25, 0.36, _elapsed))
	var echo := smoothstep(0.26, 0.33, _elapsed) * (1.0 - smoothstep(0.33, SETTLE, _elapsed))
	var lift := 4.0 * dip - 7.0 * up + 3.0 * land - 1.0 * echo
	var turn := 0.0
	var stretch := 0.025 * (up - land)
	match id:
		"character":
			turn = -8.0 * up + 4.0 * land - 1.0 * echo
		"tower":
			lift += 3.0 * land
			stretch = -0.055 * dip + 0.04 * up - 0.075 * land + 0.02 * echo
		"battle":
			turn = -6.0 * dip + 6.0 * up - 2.0 * land
			lift -= 2.0 * up
		"weapon":
			turn = -14.0 * dip + 14.0 * up - 5.0 * land + 2.0 * echo
		"gacha":
			turn = 5.0 * dip - 7.0 * up + 4.0 * land - 2.0 * echo
			stretch = -0.045 * dip + 0.06 * up - 0.03 * land
	return Vector4(0.0, lift, turn, stretch)


func _draw() -> void:
	if _width <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("0c0d20"))
	_wash(0.0, size.x, 4.0, BAR_HEIGHT, Color("242945"), Color("0c0d20"))
	for id: String in cells:
		var n: Dictionary = cells[id]
		var i: int = n["index"]
		var x := _left + _width * i
		if i > 0:
			draw_line(Vector2(x, 30), Vector2(x, 120), Color(GOLD, 0.22), 1.0)
			_gem(Vector2(x, 75), 3.5, Color("9a805e"))
		_light(Vector2(x + _width * 0.5, 109), Vector2(146, 31), Color.BLACK)
		_light(Vector2(x + _width * 0.5, 66), Vector2(199, 145), Color(0.33, 0.48, 0.98, 0.26))
		var press: float = n["press"]
		var pose: Vector4 = n["pose"]
		if press > 0.0 or pose.x > 0.0:
			_light(Vector2(x + _width * 0.5, 70), Vector2(_width * 1.5, 157), Color(GOLD, 0.3 * pose.x + 0.35 * press))
	var mid := _left + (_cursor + 0.5) * _width
	var half := minf(83.0, _width * 0.46)
	_wash(mid - half, half * 2.0, 5.0, 146.0, Color(GOLD, 0.23), Color("7360ed", 0.04))
	_light(Vector2(mid, 60), Vector2(half * 3.7, 170), Color(GOLD, 0.19))
	draw_rect(Rect2(0, 2, size.x, 2), Color("bc9059"))
	draw_rect(Rect2(0, 6, size.x, 1), Color(GOLD, 0.38))
	draw_rect(Rect2(0, 144, size.x, 1), Color(GOLD, 0.3))
	draw_rect(Rect2(0, 147, size.x, 1), Color(GOLD, 0.13))
	_light(Vector2(mid, 5), Vector2(half * 3.0, 42), Color(GOLD, 0.8))
	draw_rect(Rect2(mid - half, 2, half * 2.0, 4), CREAM)
	var aligned := 1.0 - smoothstep(0.0, 0.3, absf(_to - _cursor))
	for side: int in [-1, 1]:
		var x := mid + side * half
		draw_polyline(PackedVector2Array([Vector2(x, 5), Vector2(x, 22), Vector2(x - 7 * side, 29)]), GOLD, 1.5, true)
		draw_line(Vector2(x, 29), Vector2(x, 141), Color(GOLD, 0.24 * aligned), 1.0)
		_gem(Vector2(x, 5), 4.0, CREAM)
		_gem(Vector2(_left + (_to + 0.5) * _width + side * (half - 10.0), 124), 3.0, Color(GOLD, aligned))
	if _elapsed < SETTLE:
		_glints(_left + (_to + 0.5) * _width)


func _wash(x: float, w: float, y: float, bottom: float, top_color: Color, end_color: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, bottom), Vector2(x, bottom)]),
			PackedColorArray([top_color, top_color, end_color, end_color]))


func _gem(at: Vector2, r: float, tint: Color) -> void:
	var dx := Vector2.RIGHT * r
	var dy := Vector2.DOWN * r * 1.4
	draw_colored_polygon(PackedVector2Array([at - dx, at - dy, at + dx, at + dy]), tint)


func _light(at: Vector2, extent: Vector2, tint: Color) -> void:
	draw_texture_rect(GLOW, Rect2(at - extent * 0.5, extent), false, tint)


func _glints(mid: float) -> void:
	for i: int in 2:
		var progress := smoothstep(0.07 + i * 0.07, SETTLE, _elapsed)
		var alpha := sin(progress * PI)
		if alpha <= 0.01:
			continue
		var side := 1.0 if i == 0 else -1.0
		var at := Vector2(mid + side * (40.0 + 13.0 * progress), 48.0 + i * 41.0 - 22.0 * progress)
		var span := Vector2.ONE * (56.0 - i * 16.0) * alpha
		_light(at, span, Color(GOLD, alpha * 0.6))
		draw_texture_rect(SPARK, Rect2(at - span * 0.5, span), false, Color(CREAM, alpha))
