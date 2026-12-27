## 로비 하단 탭. 손가락을 따라 눌리는 그림과 고정된 터치 영역을 분리한다.
## 모든 칸과 금장 표식이 한 시계를 공유한다. 도중에 다시 고르면 그 프레임의 자세에서 이어 간다.
## 가로 화면(set_rail)에서는 왼쪽 세로 막대: 같은 그림을 90° 돌려 그리고(막대 좌표 u = 탭이 늘어선 방향, v = 두께), 칸 이름은 모두 보인다.
extends Control

const BAR_HEIGHT := 150.0
const RAIL_PAD := 16.0
const TOP_ROW_PAD := 16.0
const TOP_ROW_DOWN := 12.0
## 가로 폰의 양옆 여백 가운데 쓰는 몫: 노치(다이내믹 아일랜드)만 비키고, 그 옆의 빈 곳은 화면으로 돌려준다
const WIDE_SIDE := 0.8
## 가로 화면: 위 막대의 프로필 칸 폭 (끝까지 늘리면 긴 빈 막대가 된다 — 재화 칸은 오른쪽에 붙는다)
const WIDE_FACE := 360.0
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
var _rail := false
var _safe: Dictionary = {}
## 함께 놓는 것들 (place)
var _page_host: Control
var _top_row: Control
var _backing: Control
var _top_bar := 0.0


func setup(tabs: Array[Dictionary], safe: Dictionary, on_selected: Callable) -> void:
	_safe = safe
	set_rail(false, 0.0)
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


## 아래 막대(세로 화면) ↔ 왼쪽 세로 막대(가로 화면, top = 위 막대 아래 끝). 다시 불러도 된다 (화면을 돌릴 때)
func set_rail(on: bool, top: float) -> void:
	_rail = on
	if on:
		set_anchors_preset(Control.PRESET_LEFT_WIDE)
		offset_left = float(_safe.get("left", 0.0))
		offset_right = offset_left + BAR_HEIGHT
		offset_top = top
		offset_bottom = -float(_safe.get("bottom", 0.0))
		_left = RAIL_PAD
		_right = RAIL_PAD
	else:
		set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		offset_left = 0.0
		offset_right = 0.0
		offset_top = -(BAR_HEIGHT + float(_safe.get("bottom", 0.0)))
		offset_bottom = 0.0
		_left = float(_safe.get("left", 0.0))
		_right = float(_safe.get("right", 0.0))
	for id: String in cells:
		var label: Label = cells[id]["label"]
		label.visible = on or id == _active
		label.modulate.a = 1.0
	_layout()


## 로비의 페이지 자리와 함께 놓는다: 세로 화면 = 아래 막대, 가로 화면 = 왼쪽 세로 막대 (페이지는 남은 자리, 화면을 돌리면 다시).
## 가로 폰은 노치가 왼쪽 · 오른쪽에 오므로 페이지와 위 막대(top_row, 첫 칸 = 프로필, backing = 그 바탕)도 그만큼 안으로 들인다.
## 세로의 위 여백(노치)은 가로에서 0 이 된다: 위쪽 것도 모두 여기서 다시 놓는다. 폰은 돌린 다음 프레임에야 여백이 바뀔 수 있어 한 번 더 잰다
func place(page_host: Control, top_row: Control, backing: Control, top_bar: float) -> void:
	_page_host = page_host
	_top_row = top_row
	_backing = backing
	_top_bar = top_bar
	_refit()
	get_viewport().size_changed.connect(_refit)
	get_viewport().size_changed.connect(_refit_after)


func _refit_after() -> void:
	_refit.call_deferred()


func _refit() -> void:
	if not is_inside_tree() or not is_instance_valid(_page_host):
		return
	var wide := ScreenMode.landscape(self)
	_safe = SafeArea.margins(get_viewport())
	if wide:
		_safe["left"] = float(_safe["left"]) * WIDE_SIDE
		_safe["right"] = float(_safe["right"]) * WIDE_SIDE
	var top := float(_safe["top"])
	set_rail(wide, top + _top_bar)
	_backing.offset_bottom = top + _top_bar
	_top_row.offset_top = top + TOP_ROW_DOWN
	_top_row.offset_bottom = top + _top_bar - TOP_ROW_DOWN
	_top_row.offset_left = TOP_ROW_PAD + float(_safe["left"])
	_top_row.offset_right = -TOP_ROW_PAD - float(_safe["right"])
	if _top_row.get_child_count() > 0:
		var face := _top_row.get_child(0) as Control
		face.size_flags_horizontal = Control.SIZE_EXPAND if wide else Control.SIZE_EXPAND_FILL
		face.custom_minimum_size.x = WIDE_FACE if wide else 0.0
	_page_host.offset_top = top + _top_bar
	_page_host.offset_left = float(_safe["left"]) + (BAR_HEIGHT if wide else 0.0)
	_page_host.offset_right = -float(_safe["right"])
	_page_host.offset_bottom = -(float(_safe["bottom"]) + (0.0 if wide else BAR_HEIGHT))


func _span() -> float:
	return size.y if _rail else size.x


func _layout() -> void:
	_width = maxf(0.0, _span() - _left - _right) / maxi(cells.size(), 1)
	for id: String in cells:
		var n: Dictionary = cells[id]
		var cell: Button = n["cell"]
		var along := _left + float(n["index"]) * _width
		cell.position = Vector2(0.0, along) if _rail else Vector2(along, 0.0)
		cell.size = Vector2(BAR_HEIGHT, _width) if _rail else Vector2(_width, BAR_HEIGHT)
		(n["label"] as Label).size = Vector2(cell.size.x, 32.0)
		(n["dot"] as Panel).position = Vector2(cell.size.x - DOT - 14.0, 15.0)
	_update(0.0)


func select(id: String, animate: bool) -> void:
	if animate and id != _active:
		Sfx.play("page_turn")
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
		(n["label"] as Label).visible = _rail or key == id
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
		var ratio := minf(1.0, minf(_width, BAR_HEIGHT) / 122.0) * (1.0 + pose.x * 0.22 - 0.12 * press)
		var lift := pose.y + press * 5.0
		if _rail:
			icon.position = Vector2(BAR_HEIGHT * 0.5, _width * 0.5 - 16.0 - pose.x * 8.0 + lift) - icon.pivot_offset
		else:
			icon.position = Vector2(_width * 0.5, 76.0 - pose.x * 16.0 + lift) - icon.pivot_offset
		icon.scale = Vector2(1.0 - pose.w, 1.0 + pose.w) * ratio
		icon.rotation_degrees = pose.z
		icon.modulate = IDLE.lerp(Color.WHITE, pose.x + press * 0.35)
		var label: Label = n["label"]
		if _rail:
			label.position.y = _width * 0.5 + 34.0
			label.modulate = IDLE.lerp(Color.WHITE, pose.x)
		elif on:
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
	var length := _span()
	if _rail:
		draw_rect(Rect2(-offset_left, 0, offset_left, size.y + float(_safe.get("bottom", 0.0))), Color("0c0d20"))
		draw_set_transform_matrix(Transform2D(Vector2.DOWN, Vector2.LEFT, Vector2(BAR_HEIGHT, 0.0)))
	draw_rect(Rect2(0, 0, length, BAR_HEIGHT), Color("0c0d20"))
	_wash(0.0, length, 4.0, BAR_HEIGHT, Color("242945"), Color("0c0d20"))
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
	draw_rect(Rect2(0, 2, length, 2), Color("bc9059"))
	draw_rect(Rect2(0, 6, length, 1), Color(GOLD, 0.38))
	draw_rect(Rect2(0, 144, length, 1), Color(GOLD, 0.3))
	draw_rect(Rect2(0, 147, length, 1), Color(GOLD, 0.13))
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
