## 출석 체크 창 (로비 지도 옆 [출석 체크], 그날 처음 로비에 오면 저절로): 양피지 판 위에 보상 칸들 (data/source/attendance.csv).
## 칸은 RewardUi 의 날짜 칸: 받은 날은 어둡게 + 체크, 오늘 받을 칸은 금테 칸이 숨 쉬듯, 큰 보상(big)은 두 칸 너비.
## 아래 단추: [오늘 보상 받기] → Backend.claim_attendance → 칸이 튀고 체크가 찍힌다. 받은 뒤에는 "다음 보상까지 00:00:00".
class_name AttendanceSheet
extends ColorRect

signal notice_requested(text: String)
## 받았다 (로비가 지갑 · 빨간 점을 다시 그린다)
signal claimed(day: int)

const PANEL_WIDTH := 640.0
const PULSE_SEC := 1.2
const POP_SEC := 0.45

var claim_button: Button
var _cells: Array[Control] = []
var _total: Label
var _waiting := false
var _t := 0.0
var _pop_at := -1
var _pop_t := 0.0
var _clock_t := 0.0


func _ready() -> void:
	color = Color(0, 0, 0, 0.62)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	head.add_child(IconView.create("attendance", 46, UiTheme.GOLD_DARK))
	head.add_child(UiTheme.panel_label(T.t("attendance.title"), UiTheme.HEADING_SIZE))
	box.add_child(head)
	box.add_child(UiTheme.panel_label(T.t("attendance.sub", [GameDB.attendance.size()]), UiTheme.SMALL_SIZE, "dim"))
	_total = UiTheme.panel_label("", UiTheme.FONT_SIZE - 2, "accent")
	box.add_child(_total)
	box.add_child(RewardUi.day_grid(GameDB.attendance, _cells))
	claim_button = UiTheme.button("", 84)
	UiTheme.primary(claim_button)
	claim_button.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE + 2)
	claim_button.pressed.connect(claim)
	box.add_child(claim_button)
	var close := UiTheme.button(T.t("settings.close"), 64)
	close.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	close.pressed.connect(func() -> void: visible = false)
	box.add_child(close)
	refresh()


func open() -> void:
	visible = true
	refresh()


## 칸 상태: "claimed"(받음) · "today"(오늘 받을 칸) · "next"(내일 받을 칸) · "later" — 표를 다 돌면 다시 처음
func cell_state(index: int) -> String:
	var size_total := GameDB.attendance.size()
	var cycle_done := Profile.attendance_count() % size_total if size_total > 0 else 0
	return RewardUi.day_state(index, cycle_done, Profile.attendance_ready(), true)


func refresh() -> void:
	_total.text = T.t("attendance.total", [Profile.attendance_count()])
	for i: int in _cells.size():
		RewardUi.style_day_cell(_cells[i], cell_state(i))
	claim_button.disabled = not Profile.attendance_ready() or _waiting
	_tick_clock()


## [오늘 보상 받기]
func claim() -> void:
	if _waiting or not Profile.attendance_ready():
		return
	_waiting = true
	claim_button.disabled = true
	var at := Profile.attendance_next()
	Backend.claim_attendance(func(result: Dictionary) -> void:
		_waiting = false
		if not bool(result["ok"]):
			Sfx.play("deny")
			var error := str(result.get("error", ""))
			notice_requested.emit(T.t("attendance.already") if error == Backend.ERR_ALREADY else NetText.error(error))
			refresh()
			return
		Sfx.play("supply")
		_pop_at = at
		_pop_t = POP_SEC
		notice_requested.emit(T.t("attendance.done", [RewardUi.text(result)]))
		refresh()
		claimed.emit(int(result.get("day", at + 1))))


func _process(delta: float) -> void:
	if not visible:
		return
	_t = fmod(_t + delta, PULSE_SEC)
	var states: Array[String] = []
	for i: int in _cells.size():
		states.append(cell_state(i))
	RewardUi.animate_cells(_cells, states, _t / PULSE_SEC, _pop_at, _pop_t / POP_SEC)
	_pop_t = maxf(0.0, _pop_t - delta)
	_clock_t -= delta
	if _clock_t <= 0.0:
		_clock_t = 1.0
		_tick_clock()


func _tick_clock() -> void:
	if claim_button == null:
		return
	if Profile.attendance_ready():
		claim_button.text = T.t("attendance.claim")
	else:
		claim_button.text = T.t("attendance.next", [GachaHome.clock_text(Gacha.seconds_to_next_day())])
		if Gacha.seconds_to_next_day() <= 1:
			refresh.call_deferred()
