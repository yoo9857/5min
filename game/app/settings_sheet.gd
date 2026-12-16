## 설정 창 (로비 상단 톱니 · 프로필 칩): 소리 · 화면 · 조작 · 언어 · (개발자) · 계정 · 데이터 · 약관 · 정책 · 사업자 표시 · 버전.
## 계정 · 데이터 묶음: 닉네임 · [계정 연결 · 인계 관리](서버 모드) · 이야기 진행 초기화(local) · 계정 삭제(서버 모드, 두 번 눌러야).
## 내용이 화면보다 길면 스크롤 (개발자 묶음 · 긴 언어에서도 [닫기]가 화면 안에). 로비와는 신호로만 이야기한다.
class_name SettingsSheet
extends ColorRect

signal notice_requested(text: String)
## 진행 · 이름이 바뀌었다 (닉네임 저장 · 이야기 초기화 · 개발자 모드) → 로비가 지도와 칩을 다시 그린다
signal progress_changed
## [계정 연결 · 인계 관리] → 로비가 계정 창을 연다
signal account_requested
## 언어를 바꿨다 → 로비가 새로 열린다 (화면 글자는 만들 때 한 번 정해진다)
signal language_changed

const CONTROL_WIDTH := 250.0
const BUTTON_HEIGHT := 64.0
## 약관 · 정책 링크 단추 높이 (두 줄이라 조금 낮게)
const LINK_HEIGHT := 54.0
## 창 위아래로 남길 여백 + [닫기] 단추 · 판 테두리 몫
const ROOM_MARGIN := 200.0
## 언어 단추를 한 줄에 몇 개 (언어가 늘어도 단추 너비가 줄지 않게 여러 줄로)
const LANGUAGE_COLUMNS := 2

## 닉네임 칸
var nickname_edit: LineEdit
var _scroll: ScrollContainer
var _box: VBoxContainer
var _reset: Button
var _delete: Button
var _reset_armed := false
var _delete_armed := false


func _ready() -> void:
	color = Color(0, 0, 0, 0.6)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_scroll)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_box)
	_box.add_child(UiTheme.panel_label(T.t("settings.title"), UiTheme.HEADING_SIZE))
	_build_options()
	_build_data()
	_section("settings.legal")
	_box.add_child(Legal.links(Legal.PAGES.keys(), LINK_HEIGHT))
	_box.add_child(UiTheme.panel_label(Legal.business_line(), UiTheme.SMALL_SIZE - 4, "dim"))
	_box.add_child(UiTheme.panel_label(version_text(), UiTheme.SMALL_SIZE, "dim"))
	var close := UiTheme.button(T.t("settings.close"), 76)
	close.pressed.connect(close_sheet)
	outer.add_child(close)
	visibility_changed.connect(_fit)


static func version_text() -> String:
	return T.t("settings.version", [str(ProjectSettings.get_setting("application/config/version", "0.0.0"))])


func close_sheet() -> void:
	visible = false
	_reset_armed = false
	_delete_armed = false
	_reset.text = T.t("settings.reset")
	_delete.text = T.t("settings.delete_account")


## 프로필 칩을 눌렀다: 창을 열고 닉네임 칸이 보이게
func open_nickname() -> void:
	visible = true
	_scroll.ensure_control_visible.call_deferred(nickname_edit)


## 서버 값이 들어왔다: 고치는 중이 아니면 닉네임 칸을 서버 값으로
func refresh_nickname() -> void:
	if not nickname_edit.has_focus():
		nickname_edit.text = str(Profile.data.get("nickname", ""))


func _build_options() -> void:
	_section("settings.sound")
	var vol_row := _row("settings.volume")
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = float(Profile.setting("volume"))
	vol.custom_minimum_size = Vector2(CONTROL_WIDTH, 44)
	vol.drag_ended.connect(func(_changed: bool) -> void:
		Profile.set_setting("volume", vol.value)
		Sfx.play("click"))
	vol_row.add_child(vol)
	_section("settings.display")
	_toggle("settings.fps", "smooth_fps")
	_toggle("settings.damage_numbers", "damage_numbers")
	if Profile.has_perk("speed_x2"):
		_toggle("settings.battle_speed_x2", "battle_speed_x2")
	_section("settings.controls")
	_toggle("settings.vibration", "vibration")
	_section("settings.language")
	var lang_row := GridContainer.new()
	lang_row.columns = LANGUAGE_COLUMNS
	lang_row.add_theme_constant_override("h_separation", 10)
	lang_row.add_theme_constant_override("v_separation", 8)
	_box.add_child(lang_row)
	for code: String in GameDB.locales():
		var pick := UiTheme.button(T.t("lang." + code), BUTTON_HEIGHT)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
		pick.add_theme_font_override("font", UiTheme.font_for(code))
		if code == Profile.language():
			UiTheme.primary(pick)
		pick.pressed.connect(_set_language.bind(code))
		lang_row.add_child(pick)
	if DevReload.enabled:
		_section("settings.dev")
		var dev_row := _row("settings.dev_mode")
		var dev_toggle := ToggleSwitch.create(Profile.dev_mode())
		dev_toggle.toggled.connect(func(on: bool) -> void:
			Profile.set_setting("dev_mode", on)
			Sfx.play("click")
			progress_changed.emit())
		dev_row.add_child(dev_toggle)


func _build_data() -> void:
	_section("settings.data")
	var name_row := _row("settings.nickname")
	nickname_edit = LineEdit.new()
	nickname_edit.max_length = Profile.NICKNAME_MAX
	nickname_edit.text = str(Profile.data.get("nickname", ""))
	nickname_edit.placeholder_text = T.t("profile.default_name")
	nickname_edit.custom_minimum_size = Vector2(CONTROL_WIDTH - 90.0, 52)
	nickname_edit.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	name_row.add_child(nickname_edit)
	var name_save := UiTheme.button(T.t("settings.nickname_save"), 52)
	name_save.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	name_save.custom_minimum_size.x = 84
	name_save.pressed.connect(save_nickname)
	nickname_edit.text_submitted.connect(func(_t: String) -> void: save_nickname())
	name_row.add_child(name_save)
	var account_row := _row("settings.account")
	var manage := UiTheme.button(T.t("settings.account_manage"), 52)
	manage.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	manage.custom_minimum_size.x = CONTROL_WIDTH
	manage.pressed.connect(func() -> void: account_requested.emit())
	account_row.add_child(manage)
	account_row.visible = Backend.is_online()
	_reset = UiTheme.button(T.t("settings.reset"), BUTTON_HEIGHT)
	_reset.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	_reset.pressed.connect(_on_reset_pressed)
	_reset.visible = not Backend.is_online()
	_box.add_child(_reset)
	_delete = UiTheme.button(T.t("settings.delete_account"), BUTTON_HEIGHT)
	_delete.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	_delete.pressed.connect(_on_delete_pressed)
	_delete.visible = Backend.is_online()
	_box.add_child(_delete)


## 창 높이: 내용이 화면(안전 영역 안)보다 길면 스크롤
func _fit() -> void:
	if not visible:
		return
	var safe := SafeArea.margins(get_viewport())
	var room := get_viewport_rect().size.y - float(safe["top"]) - float(safe["bottom"]) - ROOM_MARGIN
	_scroll.custom_minimum_size.y = minf(_box.get_combined_minimum_size().y, room)
	_scroll.scroll_vertical = 0


## 묶음 제목 (소리 · 화면 · 조작 · 언어 · 계정)
func _section(key: String) -> void:
	var title := UiTheme.panel_label(T.t(key), UiTheme.SMALL_SIZE, "accent")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_box.add_child(title)


## 한 줄: 왼쪽 이름, 오른쪽에 부르는 쪽이 조작부를 붙인다
func _row(key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var caption := UiTheme.panel_label(T.t(key), UiTheme.FONT_SIZE - 2)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	_box.add_child(row)
	return row


## 켜고 끄는 한 줄 (Profile 설정 키에 바로 저장)
func _toggle(key: String, setting: String) -> void:
	var row := _row(key)
	var toggle := ToggleSwitch.create(bool(Profile.setting(setting)))
	toggle.toggled.connect(func(on: bool) -> void:
		Profile.set_setting(setting, on)
		Sfx.play("click"))
	row.add_child(toggle)


func _set_language(code: String) -> void:
	if code == Profile.language() or Router.busy:
		return
	Profile.set_setting("language", code)
	language_changed.emit()


## 닉네임 저장 (앞뒤 빈칸 빼고 최대 NICKNAME_MAX 글자, 빈칸이면 기본 이름으로)
func save_nickname() -> void:
	var wanted := nickname_edit.text.strip_edges().left(Profile.NICKNAME_MAX)
	nickname_edit.release_focus()
	Backend.set_nickname(wanted, func(result: Dictionary) -> void:
		if not bool(result["ok"]):
			notice_requested.emit(NetText.error(str(result.get("error", ""))))
			return
		Profile.data["nickname"] = wanted
		Profile.save_now()
		nickname_edit.text = wanted
		progress_changed.emit()
		notice_requested.emit(T.t("settings.nickname_saved")))


## 계정 삭제 (서버 모드에서만 보임): 한 번 누르면 확인 글, 한 번 더 누르면 서버에서 지우고 처음부터
func _on_delete_pressed() -> void:
	if not _delete_armed:
		_delete_armed = true
		_delete.text = T.t("settings.delete_confirm")
		return
	_delete_armed = false
	_delete.disabled = true
	Backend.delete_account(func(result: Dictionary) -> void:
		_delete.disabled = false
		_delete.text = T.t("settings.delete_account")
		if not bool(result["ok"]):
			notice_requested.emit(NetText.error(str(result.get("error", ""))))
			return
		Router.goto(Routes.LOBBY, { "notice": T.t("settings.delete_done") }))


## 이야기 진행 초기화 (local 에서만 보임): 한 번 누르면 확인 글로 바뀌고, 한 번 더 누르면 초기화
func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset.text = T.t("settings.reset_confirm")
		return
	_reset_armed = false
	_reset.text = T.t("settings.reset")
	Profile.reset_story()
	visible = false
	progress_changed.emit()
	notice_requested.emit(T.t("settings.reset_done"))
