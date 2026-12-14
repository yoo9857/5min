## 친구 초대 창 (로비 지도 옆 [친구 초대]): 양피지 판 위에
##   내 초대 코드 (금테 판, 큰 글자) + [코드 복사] (친구에게 보낼 글이 클립보드로)
##   초대한 친구 n / 최대 · 누적 보상 단계 칸 (1 · 3 · 5 · 10명, 닿으면 우편으로 — 받은 칸은 체크)
##   친구가 등록하면: 친구 보상 · 내 보상 안내
##   내가 받은 코드 등록 칸 (가입 redeem_days 일 안에 한 번) / 이미 등록 / 기간 지남
##   초대한 친구 이름들
## 서버가 있어야 한다: local 모드 · 끊김이면 보상 안내와 "서버에 연결하면" 한 줄만. 표: balance invite.
class_name InviteSheet
extends ColorRect

signal notice_requested(text: String)
## 등록했다 (보상은 우편으로 — 로비가 빨간 점을 다시 그린다)
signal redeemed

const PANEL_WIDTH := 660.0
const CODE_HEIGHT := 110.0
const STEP_HEIGHT := 110.0
const FRIENDS_SHOWN := 6

var copy_button: Button
var redeem_button: Button
var code_edit: LineEdit
## 지금 보이는 정보 (invite_info 결과, 끊김이면 {})
var info: Dictionary = {}
var _code: Label
var _friends: Label
var _steps: HBoxContainer
var _rewards: VBoxContainer
var _redeem_box: VBoxContainer
var _redeem_note: Label
var _redeem_row: HBoxContainer
var _names: Label
var _status: Label
var _online_parts: Array[Control] = []
var _waiting := false
var _ask := 0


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
	head.add_child(IconView.create("invite", 44, UiTheme.GOLD_DARK))
	head.add_child(UiTheme.panel_label(T.t("invite.title"), UiTheme.HEADING_SIZE))
	box.add_child(head)
	_status = UiTheme.panel_label("", UiTheme.SMALL_SIZE + 1, "dim")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	box.add_child(_build_code())
	_friends = UiTheme.panel_label("", UiTheme.FONT_SIZE - 2, "accent")
	box.add_child(_friends)
	_online_parts.append(_friends)
	_steps = HBoxContainer.new()
	_steps.add_theme_constant_override("separation", 8)
	box.add_child(_steps)
	_rewards = VBoxContainer.new()
	_rewards.add_theme_constant_override("separation", 4)
	box.add_child(_rewards)
	box.add_child(_build_redeem())
	_names = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "dim")
	_names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_names)
	_online_parts.append(_names)
	var close := UiTheme.button(T.t("settings.close"), 64)
	close.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	close.pressed.connect(func() -> void: visible = false)
	box.add_child(close)
	_fill({})


func open() -> void:
	visible = true
	reload()


func reload() -> void:
	_ask += 1
	var ask := _ask
	_status.text = T.t("mail.loading")
	Backend.invite_info(func(result: Dictionary) -> void:
		if ask != _ask:
			return
		if not bool(result["ok"]):
			_fill({})
			_status.text = T.t("invite.offline") if str(result.get("error", "")) == Backend.ERR_OFFLINE else NetText.error(str(result.get("error", "")))
			return
		_fill(result))


## 친구에게 보낼 글 (코드 포함, balance invite.share_url 이 있으면 게임 받기 주소도 끝에)
static func share_text(code: String) -> String:
	var url := str(GameDB.bal("invite.share_url", ""))
	return T.t("invite.share", [code]) + ("
" + url if url != "" else "")


## [코드 복사]
func copy_code() -> void:
	var code := str(info.get("code", ""))
	if code == "":
		return
	DisplayServer.clipboard_set(share_text(code))
	Sfx.play("click")
	notice_requested.emit(T.t("invite.copied"))


## [등록]: 친구의 코드
func redeem() -> void:
	var code := code_edit.text.strip_edges().to_upper()
	if _waiting or code.length() < 4:
		return
	_waiting = true
	redeem_button.disabled = true
	Backend.redeem_invite(code, func(result: Dictionary) -> void:
		_waiting = false
		if not bool(result["ok"]):
			Sfx.play("deny")
			var error := str(result.get("error", ""))
			var known := { "not_found": "invite.err.not_found", "self": "invite.err.self", Backend.ERR_ALREADY: "invite.err.already",
					"expired": "invite.err.expired", "device_used": "invite.err.device" }
			notice_requested.emit(T.t(known[error]) if known.has(error) else NetText.error(error))
			redeem_button.disabled = false
			return
		Sfx.play("supply")
		code_edit.text = ""
		notice_requested.emit(T.t("invite.redeemed", [str(result.get("inviter", ""))]))
		redeemed.emit()
		reload())


func _build_code() -> Control:
	var plate := PanelContainer.new()
	plate.custom_minimum_size = Vector2(0, CODE_HEIGHT)
	plate.add_theme_stylebox_override("panel", UiTheme.skin_or("tab_cell_active", UiTheme.box(Color(0.2, 0.15, 0.05, 0.95), UiTheme.GOLD, 3, 12, 16)))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	plate.add_child(line)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(col)
	var caption := UiTheme.label(T.t("invite.my_code"), UiTheme.SMALL_SIZE, RewardUi.ON_GOLD)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(caption)
	_code = UiTheme.label("", UiTheme.HEADING_SIZE + 8, Color.WHITE)
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_code.add_theme_constant_override("outline_size", 10)
	_code.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.02))
	col.add_child(_code)
	copy_button = UiTheme.button(T.t("invite.copy"), 70)
	copy_button.custom_minimum_size = Vector2(150, 70)
	copy_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy_button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	copy_button.pressed.connect(copy_code)
	line.add_child(copy_button)
	_online_parts.append(plate)
	return plate


func _build_redeem() -> Control:
	_redeem_box = VBoxContainer.new()
	_redeem_box.add_theme_constant_override("separation", 6)
	var caption := UiTheme.panel_label(T.t("invite.enter"), UiTheme.SMALL_SIZE, "accent")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_redeem_box.add_child(caption)
	_redeem_row = HBoxContainer.new()
	_redeem_row.add_theme_constant_override("separation", 10)
	_redeem_box.add_child(_redeem_row)
	code_edit = LineEdit.new()
	code_edit.max_length = int(GameDB.bal("invite.code_length", 8))
	code_edit.placeholder_text = T.t("invite.placeholder")
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.custom_minimum_size = Vector2(0, 60)
	code_edit.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE)
	code_edit.text_changed.connect(func(t: String) -> void:
		var upper := t.to_upper()
		if upper != t:
			var at := code_edit.caret_column
			code_edit.text = upper
			code_edit.caret_column = at)
	code_edit.text_submitted.connect(func(_t: String) -> void: redeem())
	_redeem_row.add_child(code_edit)
	redeem_button = UiTheme.button(T.t("invite.redeem"), 60)
	redeem_button.custom_minimum_size = Vector2(120, 60)
	UiTheme.primary(redeem_button)
	redeem_button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	redeem_button.pressed.connect(redeem)
	_redeem_row.add_child(redeem_button)
	_redeem_note = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "dim")
	_redeem_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_redeem_box.add_child(_redeem_note)
	_online_parts.append(_redeem_box)
	return _redeem_box


## 정보를 화면에 (info = {} 이면 서버 없이 볼 수 있는 보상 안내만)
func _fill(result: Dictionary) -> void:
	info = result
	var online := not result.is_empty()
	for part: Control in _online_parts:
		part.visible = online
	_status.text = "" if online else T.t("invite.offline")
	_status.visible = not online
	var max_friends := int(result.get("max_friends", GameDB.bal("invite.max_friends", 50)))
	_code.text = str(result.get("code", "--------"))
	_friends.text = T.t("invite.friends", [int(result.get("friends", 0)), max_friends])
	for child: Node in _steps.get_children():
		child.queue_free()
		_steps.remove_child(child)
	var milestones: Array = result.get("milestones", GameDB.bal("invite.milestones", []))
	for m: Dictionary in milestones:
		_steps.add_child(_step(m, int(result.get("friends", 0))))
	for child: Node in _rewards.get_children():
		child.queue_free()
		_rewards.remove_child(child)
	_rewards.add_child(_reward_row("invite.for_friend", result.get("invitee", GameDB.bal("invite.invitee", {}))))
	_rewards.add_child(_reward_row("invite.for_me", result.get("inviter", GameDB.bal("invite.inviter", {}))))
	var can := bool(result.get("can_redeem", false))
	_redeem_row.visible = can
	_redeem_note.text = T.t("invite.enter_note", [int(GameDB.bal("invite.redeem_days", 30))]) if can else (T.t("invite.done") if bool(result.get("redeemed", false)) else T.t("invite.closed"))
	redeem_button.disabled = _waiting
	var names: Array[String] = []
	for f: Variant in (result.get("list", []) as Array).slice(0, FRIENDS_SHOWN):
		var shown := str((f as Dictionary).get("nickname", ""))
		names.append(shown if shown != "" else T.t("profile.default_name"))
	_names.text = T.t("invite.names", [", ".join(names)]) if not names.is_empty() else T.t("invite.no_friends")


## 누적 보상 단계 칸: "n명" · 보상 · 받았으면(우편으로 보냄) 체크, 아직이면 흐리게
func _step(m: Dictionary, have: int) -> Control:
	var need := int(m.get("friends", 0))
	var done := bool(m.get("sent", false)) or have >= need
	var cell := PanelContainer.new()
	cell.custom_minimum_size = Vector2(0, STEP_HEIGHT)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel", UiTheme.skin_or("tab_cell_active" if done else "tab_cell", UiTheme.box(Color(0.12, 0.13, 0.3, 0.95), UiTheme.GOLD if done else UiTheme.PANEL_EDGE, 3, 6, 14)))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	cell.add_child(col)
	var tag := UiTheme.label(T.t("invite.step", [need]), UiTheme.SMALL_SIZE, RewardUi.ON_GOLD if done else UiTheme.TEXT)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(tag)
	col.add_child(RewardUi.reward_line(m, 0, true))
	if done:
		var check := IconView.create("check", 30, Color(0.35, 0.95, 0.45))
		check.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(check)
	else:
		cell.modulate = Color(1, 1, 1, 0.75)
	return cell


func _reward_row(key: String, reward: Variant) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	var caption := UiTheme.panel_label(T.t(key), UiTheme.SMALL_SIZE, "text")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.custom_minimum_size.x = 230
	line.add_child(caption)
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", UiTheme.box(Color(0.1, 0.1, 0.22, 0.9), UiTheme.PANEL_EDGE, 2, 6, 12))
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.add_child(RewardUi.reward_line(reward if reward is Dictionary else {}))
	line.add_child(tray)
	return line
