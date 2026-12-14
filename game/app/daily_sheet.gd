## 일일 미션 창 (로비 지도 옆 [일일 미션]): 양피지 판 위에
##   위 = 제목 · 초기화까지 남은 시간 → 미션 점수 막대 · 점수 상자 칸들 (balance missions.chests)
##   아래 = 미션 줄들 (data/source/missions.csv): 그림 · 이름 · 진행 막대 · 보상 · 단추 [받기](끝냄) / [이동](하러 가기) / [완료](받음).
## 받을 수 있는 줄이 위, 받은 줄은 맨 아래로. 받기는 Backend.claim_daily · claim_daily_chest (진행은 서버 · local 이 행동이 성공할 때 센다).
class_name DailySheet
extends ColorRect

signal notice_requested(text: String)
## 받았다 (로비가 지갑 · 빨간 점을 다시 그린다)
signal claimed
## [이동]: 그 미션을 하러 간다 (event = missions.csv event — 로비가 탭 · 창을 연다)
signal go_requested(event: String)

const PANEL_WIDTH := 660.0
const LIST_HEIGHT := 520.0
const POINTS_BAR_HEIGHT := 22.0
const CHEST_HEIGHT := 92.0
const DONE_TINT := Color(0.6, 0.6, 0.66)
const POINTS_FILL := Color(1.0, 0.78, 0.3)
const TRACK := Color(0.05, 0.05, 0.12, 0.7)

## mission id → [받기 · 이동 · 완료] 단추 (테스트 · verify 가 본다)
var buttons: Dictionary = {}
## 점수 상자 단추
var chest_buttons: Array[Button] = []
var _list: VBoxContainer
var _points: Label
var _fill: ColorRect
var _track: Control
var _reset: Label
var _waiting := false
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
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	head.add_child(IconView.create("daily", 44, UiTheme.GOLD_DARK))
	head.add_child(UiTheme.panel_label(T.t("daily.title"), UiTheme.HEADING_SIZE))
	box.add_child(head)
	_reset = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "dim")
	box.add_child(_reset)
	box.add_child(_build_points())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, LIST_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	var close := UiTheme.button(T.t("settings.close"), 64)
	close.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	close.pressed.connect(func() -> void: visible = false)
	box.add_child(close)
	refresh()


func open() -> void:
	visible = true
	refresh()


## 미션 줄 상태: "ready"(받기) · "doing"(이동) · "claimed"(완료)
static func mission_state(mission_id: String) -> String:
	if Profile.daily_claimed(mission_id):
		return "claimed"
	return "ready" if Profile.daily_done(mission_id) else "doing"


## 받을 수 있는 줄 → 하는 중 → 받은 줄, 같으면 표 순서
static func ordered() -> Array[String]:
	var rank := { "ready": 0, "doing": 1, "claimed": 2 }
	var ids := GameDB.mission_ids()
	var out: Array[String] = ids.duplicate()
	out.sort_custom(func(a: String, b: String) -> bool:
		var ra: int = rank[mission_state(a)]
		var rb: int = rank[mission_state(b)]
		return ra < rb if ra != rb else ids.find(a) < ids.find(b))
	return out


static func max_points() -> int:
	var total := 0
	for id: String in GameDB.mission_ids():
		total += int((GameDB.missions[id] as Dictionary).get("points", 0))
	return total


func refresh() -> void:
	var total := max_points()
	_points.text = T.t("daily.points", [Profile.daily_points(), total])
	_fill.anchor_right = clampf(float(Profile.daily_points()) / maxf(1.0, float(total)), 0.0, 1.0)
	var chests: Array = GameDB.bal("missions.chests", [])
	for i: int in chest_buttons.size():
		var b := chest_buttons[i]
		var opened := Profile.daily_chest_claimed(i)
		var can_open := Profile.daily_chest_ready(i)
		b.disabled = not can_open or _waiting
		b.modulate = DONE_TINT if opened else Color.WHITE
		var tag: Label = b.get_meta("tag")
		tag.text = T.t("daily.done") if opened else T.t("daily.chest", [int((chests[i] as Dictionary).get("points", 0))])
		tag.add_theme_color_override("font_color", UiTheme.GOLD if can_open else UiTheme.TEXT)
		b.add_theme_stylebox_override("normal", UiTheme.skin_or("tab_cell_active" if can_open else "tab_cell", UiTheme.box(Color(0.12, 0.13, 0.3, 0.95), UiTheme.GOLD if can_open else UiTheme.PANEL_EDGE, 3, 4, 14)))
		b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("normal"))
	for child: Node in _list.get_children():
		child.queue_free()
		_list.remove_child(child)
	buttons.clear()
	for id: String in ordered():
		_list.add_child(_row(id))
	_tick_clock()


## 끝낸 미션의 [받기]
func claim(mission_id: String) -> void:
	if _waiting:
		return
	_waiting = true
	Backend.claim_daily(mission_id, func(result: Dictionary) -> void:
		_waiting = false
		_finish(result, "daily.got"))


## 점수 상자 [열기]
func claim_chest(index: int) -> void:
	if _waiting:
		return
	_waiting = true
	Backend.claim_daily_chest(index, func(result: Dictionary) -> void:
		_waiting = false
		_finish(result, "daily.chest_got"))


func _finish(result: Dictionary, done_key: String) -> void:
	if not bool(result["ok"]):
		Sfx.play("deny")
		var error := str(result.get("error", ""))
		var known := { Backend.ERR_NOT_DONE: "daily.not_done", Backend.ERR_LOCKED: "daily.chest_locked", Backend.ERR_ALREADY: "daily.already" }
		notice_requested.emit(T.t(known[error]) if known.has(error) else NetText.error(error))
		refresh()
		return
	Sfx.play("supply")
	notice_requested.emit(T.t(done_key, [RewardUi.text(result)]))
	refresh()
	claimed.emit()


## 점수 막대 + 상자 칸들
func _build_points() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_points = UiTheme.panel_label("", UiTheme.FONT_SIZE - 2, "accent")
	col.add_child(_points)
	_track = Panel.new()
	_track.custom_minimum_size = Vector2(0, POINTS_BAR_HEIGHT)
	_track.add_theme_stylebox_override("panel", UiTheme.box(TRACK, UiTheme.GOLD_DARK, 2, 0, int(POINTS_BAR_HEIGHT * 0.5)))
	col.add_child(_track)
	_fill = ColorRect.new()
	_fill.color = POINTS_FILL
	_fill.anchor_bottom = 1.0
	_fill.offset_left = 3
	_fill.offset_top = 3
	_fill.offset_bottom = -3
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.add_child(_fill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var chests: Array = GameDB.bal("missions.chests", [])
	for i: int in chests.size():
		var reward: Dictionary = chests[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, CHEST_HEIGHT)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(claim_chest.bind(i))
		var inner := VBoxContainer.new()
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override("separation", 0)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(inner)
		var tag := UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(tag)
		b.set_meta("tag", tag)
		inner.add_child(RewardUi.reward_line(reward, 0, true))
		row.add_child(b)
		chest_buttons.append(b)
	return col


## 미션 한 줄 (RewardUi.mission_row)
func _row(mission_id: String) -> Control:
	var mission: Dictionary = GameDB.missions[mission_id]
	var action := str(mission["event"])
	var goal := int(mission["goal"])
	var row := RewardUi.mission_row(T.t("mission.%s.name" % mission_id, [goal]), action, Profile.daily_progress(action), goal, mission,
			int(mission.get("points", 0)), mission_state(mission_id), claim.bind(mission_id), func() -> void:
				visible = false
				go_requested.emit(action))
	buttons[mission_id] = row.get_meta("button")
	return row


func _process(delta: float) -> void:
	if not visible:
		return
	_clock_t -= delta
	if _clock_t <= 0.0:
		_clock_t = 1.0
		_tick_clock()


func _tick_clock() -> void:
	if _reset != null:
		_reset.text = T.t("daily.reset", [GachaHome.clock_text(Gacha.seconds_to_next_day())])
