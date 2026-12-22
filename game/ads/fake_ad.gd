## 개발 빌드의 가짜 보상형 광고 (AdService 만 띄운다): 화면 전체를 덮고 ad_reward.fake_ad_sec 초를 센다.
## 다 세기 전에 [닫기] = SKIPPED, 다 센 뒤 [보상 받기] = COMPLETED. 장면이 바뀌어 사라지면 SKIPPED (결과는 꼭 한 번).
## 게임이 멈춰 있어도(결과 화면) 돈다. 실제 광고처럼 보이지 않게 "테스트 광고" 라고 크게 적는다.
extends CanvasLayer

## watched = 다 센 뒤 [보상 받기] 로 닫았다
signal finished(watched: bool)

const LAYER := 120
const DIM := Color(0.02, 0.02, 0.05, 0.94)
const BOX_WIDTH := 560.0
const TITLE_FONT := 44
const BODY_FONT := 26
const CLOCK_FONT := 30
const BUTTON_HEIGHT := 88.0
const BUTTON_FONT := 28

var close_button: Button
var _clock: Label
var _left := 0.0
var _done := false


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_left = maxf(0.0, float(GameDB.bal("ad_reward.fake_ad_sec", 3.0)))
	var cover := PanelContainer.new()
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.add_theme_stylebox_override("panel", UiTheme.box(DIM, DIM, 0, 0, 0))
	add_child(cover)
	var center := CenterContainer.new()
	cover.add_child(center)
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(BOX_WIDTH, 0)
	box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL, UiTheme.PANEL_EDGE, 3, 36))
	center.add_child(box)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 22)
	box.add_child(rows)
	rows.add_child(_label(T.t("ad.fake_title"), TITLE_FONT, UiTheme.GOLD))
	rows.add_child(_label(T.t("ad.fake_body"), BODY_FONT, UiTheme.TEXT_DIM))
	_clock = _label("", CLOCK_FONT, UiTheme.TEXT)
	rows.add_child(_clock)
	close_button = Button.new()
	close_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.add_theme_font_size_override("font_size", BUTTON_FONT)
	close_button.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.PANEL, UiTheme.PANEL_EDGE, 3))
	close_button.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.PANEL * UiTheme.HOVER_TINT, UiTheme.PANEL_EDGE, 3))
	close_button.add_theme_stylebox_override("pressed", UiTheme.box(UiTheme.PANEL * UiTheme.PRESSED_TINT, UiTheme.PANEL_EDGE, 3))
	close_button.pressed.connect(_on_close)
	rows.add_child(close_button)
	_refresh()


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left = maxf(0.0, _left - delta / maxf(Engine.time_scale, 0.01))
	_refresh()


func _refresh() -> void:
	var counted := _left <= 0.0
	_clock.text = T.t("ad.fake_ready") if counted else T.t("ad.fake_wait", [ceili(_left)])
	close_button.text = T.t("ad.fake_claim") if counted else T.t("ad.fake_close")


## 다 셌으면 끝까지 본 것, 아니면 중간에 닫은 것
func _on_close() -> void:
	_finish(_left <= 0.0)


func _finish(watched: bool) -> void:
	if _done:
		return
	_done = true
	finished.emit(watched)
	queue_free()


func _exit_tree() -> void:
	_finish(false)
