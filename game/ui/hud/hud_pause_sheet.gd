## 일시정지 창 (HudModal 안). 골드 칩 옆 버튼 · 뒤로 가기 · Esc · 앱이 뒤로 갈 때 열린다.
## 지금 상황 한 줄 → 계속하기(주요) → 다시 하기 | 로비로 → 「설정」 구분선 → 소리(아이콘 · 금빛 슬라이더 · %) · 진동(아이콘 · 스위치).
## 설정은 로비 설정과 같은 값이고 Profile 에 저장한다.
class_name HudPauseSheet
extends RefCounted

const SETTING_ROW_HEIGHT := 60.0
const SETTING_NAME_WIDTH := 84.0
const SETTING_VALUE_WIDTH := 70.0
const SETTING_FONT := 26
const SLIDER_HALF := 7
const KNOB_PX := 44
const KNOB_RIM := 4.0

var _modal: HudModal


func _init(modal: HudModal) -> void:
	_modal = modal


## time_text · circle_text = 머리줄에 보이는 남은(버틴) 시간과 마법진 %. 무한 모드면 고리 번호도
func show(time_text: String, circle_text: String, endless: bool, ring: int) -> void:
	_modal.open("일시정지")
	var told := T.t("endless.pause_status", [time_text, ring]) if endless else T.t("battle.time_left", [time_text])
	var status := HudKit.label("%s  ·  %s %s" % [told, T.t("battle.stone"), circle_text], HudModal.MODAL_NOTE_FONT)
	status.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_modal.content.add_child(status)
	var resume := HudModal.button("계속하기", "play", true)
	resume.pressed.connect(func() -> void: _modal.resume_requested.emit())
	_modal.content.add_child(resume)
	_modal.add_exit_buttons(false)
	_modal.content.add_child(HudModal.divider("설정"))
	_add_options()


## 일시정지 메뉴의 옵션: 소리 크기 · 진동 (로비 설정과 같은 값, Profile 에 저장). 줄 = 아이콘 + 이름 + 조절 장치
func _add_options() -> void:
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = float(Profile.setting("volume"))
	vol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vol.custom_minimum_size = Vector2(0, KNOB_PX)
	vol.add_theme_stylebox_override("slider", UiTheme.box(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.14), 1, SLIDER_HALF, 8))
	vol.add_theme_stylebox_override("grabber_area", UiTheme.box(HudKit.GOLD_COLOR, UiTheme.GOLD_DARK, 1, SLIDER_HALF, 8))
	vol.add_theme_stylebox_override("grabber_area_highlight", UiTheme.box(HudKit.GOLD_COLOR.lightened(0.2), UiTheme.GOLD_DARK, 1, SLIDER_HALF, 8))
	var knob := _knob_texture()
	for icon_name: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		vol.add_theme_icon_override(icon_name, knob)
	var percent := HudKit.label("%d%%" % roundi(vol.value * 100.0), HudModal.MODAL_NOTE_FONT)
	percent.custom_minimum_size = Vector2(SETTING_VALUE_WIDTH, 0)
	percent.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
	vol.value_changed.connect(func(v: float) -> void: percent.text = "%d%%" % roundi(v * 100.0))
	vol.drag_ended.connect(func(_changed: bool) -> void: Profile.set_setting("volume", vol.value))
	_modal.content.add_child(_setting_row("sound", "소리", [vol, percent]))
	var vib := ToggleSwitch.create(bool(Profile.setting("vibration")))
	vib.toggled.connect(func(on: bool) -> void: Profile.set_setting("vibration", on))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.content.add_child(_setting_row("vibrate", "진동", [spacer, vib]))


static func _setting_row(icon_kind: String, title: String, controls: Array[Control]) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, SETTING_ROW_HEIGHT)
	row.add_theme_constant_override("separation", 14)
	var icon := IconView.create(icon_kind, HudModal.MODAL_ICON, UiTheme.TEXT)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var caption := HudKit.label(title, SETTING_FONT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.custom_minimum_size = Vector2(SETTING_NAME_WIDTH, 0)
	row.add_child(caption)
	for c: Control in controls:
		if c.size_flags_vertical != Control.SIZE_SHRINK_CENTER and not c is Label:
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(c)
	return row


## 슬라이더 손잡이: 어두운 테를 두른 금빛 구슬 (위쪽이 밝다)
static func _knob_texture() -> Texture2D:
	var img := Image.create_empty(KNOB_PX, KNOB_PX, false, Image.FORMAT_RGBA8)
	var half := KNOB_PX * 0.5
	for y: int in KNOB_PX:
		for x: int in KNOB_PX:
			var r := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(half, half))
			var body := HudKit.GOLD_COLOR.lerp(Color.WHITE, clampf(0.55 - float(y) / KNOB_PX, 0.0, 0.55))
			var paint := UiTheme.INK.lerp(body, clampf(half - KNOB_RIM - r, 0.0, 1.0))
			img.set_pixel(x, y, Color(paint, clampf(half - r, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
