## 출석표는 마지막 보상을 받은 날까지 완료 상태를 보인다. 다음 날 첫 칸부터 새로 시작한다.
class_name AttendanceSheet
extends ColorRect

signal notice_requested(text: String)
signal claimed(day: int)

const Opt := preload("res://game/ui/option_skin.gd")
const SideSkin := preload("res://game/ui/side_skin.gd")
const DAILY_GIFT := "res://art/ui/social/attendance.png"

var claim_button: Button
var _cells: Array[Control] = []
var _banner: EventBanner
var _hint: Label
var _total: Label
var _cycle: Label
var _waiting := false
var _date := ""
var _clock_t := 0.0


func _ready() -> void:
	var box := Opt.mount(self, "attendance", T.t("attendance.title"))
	var content := Opt.scroll(box, 740)
	content.add_theme_constant_override("separation", 16)
	_banner = EventBanner.new()
	_banner.custom_minimum_size.y = 205
	content.add_child(_banner)
	var row := HBoxContainer.new()
	content.add_child(row)
	_cycle = Opt.ink("", 27, true)
	row.add_child(_cycle)
	var rule := ColorRect.new()
	rule.color = Color("e3c28080")
	rule.custom_minimum_size.y = 2
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(rule)
	row.add_theme_constant_override("separation", 14)
	_total = Opt.ink("", 22)
	row.add_child(_total)
	content.add_child(RewardUi.day_grid(GameDB.attendance, _cells, claim))
	_hint = Opt.ink("", 21)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_hint)
	claim_button = Opt.command("", 89, true)
	claim_button.pressed.connect(claim)
	box.add_child(claim_button)
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())
	refresh()


func open() -> void:
	visible = true
	refresh()


func _collected() -> int:
	var next := Profile.attendance_next()
	if next == 0 and Profile.attendance_count() > 0 and not Profile.attendance_ready():
		return _cells.size()
	return next


func cell_state(index: int) -> String:
	return RewardUi.day_state(index, _collected(), Profile.attendance_ready(), true)


func refresh() -> void:
	_date = Gacha.today()
	var can_claim := Profile.attendance_ready()
	var count := _collected()
	var day := count + 1 if can_claim else count
	_total.text = T.t("attendance.total", [Profile.attendance_count()])
	_cycle.text = T.t("attendance.cycle", [day, _cells.size()])
	_hint.text = T.t("attendance.restart") if count == _cells.size() else T.t("attendance.sub", [_cells.size()])
	if day > 0:
		var title := T.t("attendance.reward") if can_claim else T.t("attendance.earned")
		var tone := Color("ffca62") if can_claim else Color("81eab9")
		_banner.show_card(load(DAILY_GIFT) as Texture2D, tone, T.t("attendance.day", [day]), title, RewardUi.text(GameDB.attendance[day - 1]))
	for i: int in _cells.size():
		RewardUi.style_day_cell(_cells[i], RewardUi.day_state(i, count, can_claim, true))
		(_cells[i] as Button).disabled = _waiting or not can_claim or i != count
	claim_button.disabled = not can_claim or _waiting
	_tick_clock()


func claim() -> void:
	if _waiting or not Profile.attendance_ready():
		return
	_waiting = true
	claim_button.disabled = true
	var at := Profile.attendance_next()
	(_cells[at] as Button).disabled = true
	_tick_clock()
	Backend.claim_attendance(func(result: Dictionary) -> void:
		_waiting = false
		refresh()
		if not bool(result["ok"]):
			Sfx.play("deny")
			var error := str(result.get("error", ""))
			notice_requested.emit(T.t("attendance.already") if error == Backend.ERR_ALREADY else NetText.error(error))
			return
		Sfx.play("supply")
		var day := int(result.get("day", at + 1))
		RewardUi.stamp(_cells, day - 1)
		SideSkin.celebrate(self, _cells[at], result, day == _cells.size())
		notice_requested.emit(T.t("attendance.done", [RewardUi.text(result)]))
		claimed.emit(day))


func _process(delta: float) -> void:
	_clock_t -= delta
	if _clock_t <= 0.0:
		_clock_t = 1.0
		if _date != Gacha.today():
			refresh()
		elif claim_button.disabled:
			_tick_clock()


func _tick_clock() -> void:
	if Profile.attendance_ready():
		claim_button.text = T.t("daily.collecting") if _waiting else T.t("attendance.claim")
	else:
		claim_button.text = T.t("attendance.next", [GachaHome.clock_text(Gacha.seconds_to_next_day())])
