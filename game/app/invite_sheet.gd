## 두 사람의 등록 보상과 누적 초대 보상은 모두 우편으로 지급된다.
## 연결 전에는 보상 표만 보여 주고, 코드와 실제 인원은 서버 응답으로만 채운다.
class_name InviteSheet
extends ColorRect

signal notice_requested(text: String)
signal redeemed
signal mail_requested

const Opt := preload("res://game/ui/option_skin.gd")
const SideSkin := preload("res://game/ui/side_skin.gd")
const LETTER := preload("res://art/ui/social/invite.png")
const CODE_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const PASTE_LIMIT := 256
const GOLD := Color("ffdb89")
const MINT := Color("96ffce")
const FRIENDS_SHOWN := 6
const GIFT_ART := { "coin": "coins", "gem": "gems", "character": "character", "tower": "part", "weapon": "weapon" }
const GIFT_TONES := { "gem": Color("ff7777"), "character": Color("956aea"), "weapon": Color("50c4cc") }

var copy_button: Button
var redeem_button: Button
var code_edit: LineEdit
var info: Dictionary = {}
var _code_panel: HBoxContainer
var _code: Label
var _copy_plain: Button
var _status: Label
var _retry: Button
var _redeem_box: VBoxContainer
var _redeem_row: HBoxContainer
var _redeem_note: Label
var _paste: Button
var _mail: Button
var _friends: Label
var _steps: GridContainer
var _rewards: HBoxContainer
var _names: Label
var _space: Control
var _scroll: ScrollContainer
var _safe_bottom := 0.0
var _waiting := false
var _ask := 0
var _seen_code := ""
var _sent: Array[int] = []


class Letter extends PanelContainer:
	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		if size.x < 150 or size.y < 90:
			return
		var paper := Color("182642")
		draw_style_box(UiTheme.box(paper, Color("704526"), 2, 0, 12), rect)
		var wide := minf(size.y * LETTER.get_size().aspect(), 213)
		var picture := Rect2(3, 3, wide, size.y - 6)
		draw_texture_rect(LETTER, picture, false)
		var x := picture.end.x
		var blend := PackedVector2Array([Vector2(x * 0.65, 2), Vector2(x + 1, 2), Vector2(x + 1, size.y - 2), Vector2(x * 0.72, size.y - 2)])
		draw_polygon(blend, PackedColorArray([Color(paper, 0), paper, paper, Color(paper, 0)]))
		draw_texture_rect(SideSkin.Trim.GLOW, Rect2(165, 6, 260, size.y - 12), false, Color("4488ce64"))
		for y: float in [3, size.y - 4]:
			draw_line(Vector2(4, y), Vector2(size.x - 7, y), Color("edc16b99"), 1.6, true)


func _ready() -> void:
	var box := Opt.mount(self, "invite", T.t("invite.title"))
	var body := Opt.scroll(box, 840)
	_space = box.get_meta("space")
	_safe_bottom = -_space.offset_bottom
	_scroll = body.get_meta("scroll")
	_scroll.resized.connect(_show_entry, Object.CONNECT_DEFERRED)
	resized.connect(_fit_spacing.bind(body))
	_fit_spacing(body)
	set_process(false)
	body.add_child(_build_code())
	body.add_child(_build_redeem())
	var bonus := Opt.ink(T.t("invite.bonus"), 22)
	bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(bonus)
	_rewards = HBoxContainer.new()
	_rewards.add_theme_constant_override("separation", 4)
	body.add_child(_rewards)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	body.add_child(head)
	var milestones := Opt.ink(T.t("invite.milestones"), 26)
	milestones.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_child(milestones)
	var rule := ColorRect.new()
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.custom_minimum_size.y = 2
	rule.color = Color("e3c28080")
	head.add_child(rule)
	_friends = Opt.ink("", 22, true)
	head.add_child(_friends)
	_steps = GridContainer.new()
	_steps.add_theme_constant_override("h_separation", 4)
	_steps.add_theme_constant_override("v_separation", 6)
	body.add_child(_steps)
	_names = Opt.ink("", 20)
	_names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_names)


func _fit_spacing(body: VBoxContainer) -> void:
	body.add_theme_constant_override("separation", 8 if size.y < 1024 else 14)


## 키보드가 올라온 동안만 아래 여백을 조절한다. 기기 픽셀을 게임 화면 단위로 바꾼다.
func _process(_delta: float) -> void:
	var scale_y := get_screen_transform().get_scale().y
	if scale_y > 0.0:
		_keyboard_gap(ceilf(DisplayServer.virtual_keyboard_get_height() / scale_y))


func _keyboard_gap(height: float) -> void:
	var bottom := maxf(height, _safe_bottom)
	if _space.offset_bottom != -bottom:
		_space.offset_bottom = -bottom


func _show_entry() -> void:
	if _space.offset_bottom < -_safe_bottom and _redeem_row.is_visible_in_tree():
		if _scroll.size.y >= _redeem_box.size.y:
			_scroll.ensure_control_visible(_redeem_box)
		else:
			_scroll.ensure_control_visible(_redeem_row)


func _end_entry() -> void:
	set_process(false)
	_keyboard_gap(0.0)


func open() -> void:
	visible = true
	reload()


func reload() -> void:
	if _waiting:
		return
	_ask += 1
	var ask := _ask
	_code_panel.hide()
	_redeem_box.hide()
	_retry.hide()
	_status.show()
	_status.text = T.t("mail.loading")
	_friends.hide()
	_names.hide()
	if _steps.get_child_count() == 0 or not info.is_empty():
		_fill_rewards({})
	info = {}
	Backend.invite_info(func(result: Dictionary) -> void:
		if ask != _ask:
			return
		if not bool(result["ok"]):
			var error := str(result.get("error", ""))
			_retry.visible = Backend.is_online()
			_status.add_theme_font_size_override("font_size", 22 if _retry.visible else 27)
			if error == Backend.ERR_OFFLINE and not _retry.visible:
				_status.text = T.t("invite.offline")
			else:
				_status.text = NetText.error(error).replace(". ", ".\n").replace("。", "。\n").strip_edges()
			return
		_fill(result))


static func share_text(code: String) -> String:
	var url := str(GameDB.bal("invite.share_url", ""))
	return T.t("invite.share", [code]) + ("\n" + url if url != "" else "")


func copy_code(message: bool = true) -> void:
	var code := str(info.get("code", ""))
	if code.is_empty():
		return
	DisplayServer.clipboard_set(share_text(code) if message else code)
	Sfx.play("click")
	SideSkin.celebrate(self, copy_button if message else _copy_plain, {}, false, true)
	notice_requested.emit(T.t("invite.copied") if message else T.t("invite.code_copied"))


## 초대 글을 통째로 붙여도 코드만 남긴다. 인계 코드처럼 더 긴 값의 일부를 떼어 등록하지 않는다.
static func _normalize(raw: String) -> String:
	var first := raw.strip_edges().get_slice("\n", 0).replace("：", ":")
	first = first.split("https://", true, 1)[0].split("http://", true, 1)[0]
	var value := first.rsplit(":", true, 1)[-1].strip_edges()
	if value.length() > PASTE_LIMIT:
		return ""
	var out := ""
	for i: int in value.length():
		var point := value.unicode_at(i)
		if point >= 0xff01 and point <= 0xff5e:
			point -= 0xfee0
		out += String.chr(point)
	return out.replace(" ", "").replace("　", "").replace("-", "").to_upper()


static func _length() -> int:
	return int(GameDB.bal("invite.code_length", 8))


static func _valid(code: String) -> bool:
	if code.length() != _length():
		return false
	for c: String in code:
		if not CODE_ALPHABET.contains(c):
			return false
	return true


func _paste_code() -> void:
	_accept_paste(DisplayServer.clipboard_get())


func _accept_paste(raw: String) -> void:
	if _waiting or not bool(info.get("can_redeem", false)):
		return
	var code := _normalize(raw)
	if not _valid(code):
		code_edit.clear()
		_update_input()
		_warn(T.t("invite.err.format", [_length()]))
		return
	code_edit.text = code
	code_edit.caret_column = code.length()
	_update_input()


func _warn(message: String) -> void:
	_redeem_note.text = message
	_redeem_note.add_theme_color_override("font_color", Opt.GOLD)
	notice_requested.emit(message)


func _typed(raw: String) -> void:
	var code := _normalize(raw)
	if raw != code:
		var at := code_edit.caret_column
		code_edit.text = code
		code_edit.caret_column = clampi(at + code.length() - raw.length(), 0, code.length())
	_update_input()


func _update_input() -> void:
	var can := bool(info.get("can_redeem", false))
	var code := code_edit.text
	var own := code != "" and code == str(info.get("code", ""))
	var valid := _valid(code)
	var warning := ""
	if own:
		warning = T.t("invite.err.self")
	elif code.length() >= _length() and not valid:
		warning = T.t("invite.err.format", [_length()])
	redeem_button.disabled = _waiting or not can or not valid or own
	redeem_button.text = T.t("invite.pending") if _waiting else T.t("invite.redeem")
	code_edit.editable = can and not _waiting
	_paste.disabled = not can or _waiting
	_redeem_row.visible = can
	_mail.visible = bool(info.get("redeemed", false))
	_redeem_note.add_theme_color_override("font_color", Opt.ICE if warning.is_empty() else Opt.GOLD)
	if can:
		_redeem_note.text = warning if warning != "" else T.t("invite.enter_note", [int(GameDB.bal("invite.redeem_days", 30))])
	else:
		_redeem_note.text = T.t("invite.done") if _mail.visible else T.t("invite.closed")


func redeem() -> void:
	if _waiting or not bool(info.get("can_redeem", false)):
		return
	_typed(code_edit.text)
	var code := code_edit.text
	if redeem_button.disabled:
		_warn(T.t("invite.err.self") if code == str(info.get("code", "")) else T.t("invite.err.format", [_length()]))
		return
	_waiting = true
	code_edit.release_focus()
	_update_input()
	Backend.redeem_invite(code, func(result: Dictionary) -> void:
		_waiting = false
		if not bool(result["ok"]):
			Sfx.play("deny")
			var error := str(result.get("error", ""))
			var known := { "not_found": "invite.err.not_found", "self": "invite.err.self", Backend.ERR_ALREADY: "invite.err.already",
					"expired": "invite.err.expired", "device_used": "invite.err.device" }
			var message := T.t(known[error]) if known.has(error) else NetText.error(error)
			if error in [Backend.ERR_ALREADY, "expired", "device_used"]:
				info["can_redeem"] = false
				info["redeemed"] = error == Backend.ERR_ALREADY
			_update_input()
			_warn(message)
			return
		Sfx.play("supply")
		SideSkin.celebrate(self, redeem_button, {}, false, true)
		code_edit.clear()
		info["can_redeem"] = false
		info["redeemed"] = true
		_update_input()
		var inviter := str(result.get("inviter", ""))
		notice_requested.emit(T.t("invite.redeemed", [inviter if inviter != "" else T.t("profile.default_name")]))
		redeemed.emit())


func _build_code() -> Control:
	var plate := Letter.new()
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var margins := StyleBoxEmpty.new()
	margins.set_content_margin_all(13)
	margins.content_margin_left = 215
	plate.add_theme_stylebox_override("panel", margins)
	plate.custom_minimum_size.y = 154
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	plate.add_child(line)
	_status = _caption("", 27, Color.WHITE)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_status)
	_retry = Opt.command(T.t("invite.retry"), 66, true)
	_retry.custom_minimum_size.x = 166
	_retry.pressed.connect(reload)
	_retry.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_retry)
	_code_panel = HBoxContainer.new()
	_code_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_panel.add_theme_constant_override("separation", 12)
	line.add_child(_code_panel)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	_code_panel.add_child(col)
	col.add_child(_caption(T.t("invite.my_code"), 22, GOLD))
	_code = UiTheme.label("", 42, Color.WHITE)
	_code.add_theme_constant_override("outline_size", 3)
	_code.clip_text = true
	_code.resized.connect(_fit_label.bind(_code, 42, 18))
	col.add_child(_code)
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 182
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 7)
	_code_panel.add_child(actions)
	copy_button = Opt.command(T.t("invite.copy_message"), 62, true)
	copy_button.pressed.connect(copy_code)
	actions.add_child(copy_button)
	_copy_plain = SideSkin.secondary(T.t("invite.copy"), 58)
	_copy_plain.pressed.connect(copy_code.bind(false))
	actions.add_child(_copy_plain)
	return plate


static func _fit_label(label: Label, start: int, minimum: int, detail := "") -> void:
	var width := label.size.x - 2.0
	if width <= 0.0 or label.text.is_empty():
		return
	var font := label.get_theme_font("font")
	var px := start
	var lines := PackedStringArray()
	for row: String in (detail if detail != "" else label.text).split("\n"):
		while px > minimum and font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			px -= 1
		if detail != "" and font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			lines.append_array(row.rsplit(" ", false, 1))
		else:
			lines.append(row)
	if detail != "" and label.text != "\n".join(lines):
		label.text = "\n".join(lines)
	if label.get_theme_font_size("font_size") != px:
		label.add_theme_font_size_override("font_size", px)


func _build_redeem() -> Control:
	_redeem_box = VBoxContainer.new()
	_redeem_box.add_theme_constant_override("separation", 6)
	var header := HBoxContainer.new()
	_redeem_box.add_child(header)
	var caption := Opt.ink(T.t("invite.enter"), 25)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(caption)
	_mail = Opt.command(T.t("mail.title"), 62)
	_mail.custom_minimum_size.x = 164
	_mail.pressed.connect(func() -> void:
		visible = false
		mail_requested.emit())
	header.add_child(_mail)
	_redeem_row = HBoxContainer.new()
	_redeem_row.add_theme_constant_override("separation", 9)
	_redeem_box.add_child(_redeem_row)
	code_edit = LineEdit.new()
	code_edit.max_length = PASTE_LIMIT
	code_edit.placeholder_text = T.t("invite.code_hint", [_length()])
	code_edit.accessibility_name = T.t("invite.enter")
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.custom_minimum_size.y = 68
	code_edit.clear_button_enabled = true
	code_edit.add_theme_font_size_override("font_size", 22)
	var field := UiTheme.battle_skin("plate", UiTheme.box(Color("182340"), Color("8f6531"), 2, 12, 22))
	field.content_margin_left = 19
	field.content_margin_right = 19
	field.content_margin_top = 8
	field.content_margin_bottom = 8
	code_edit.add_theme_stylebox_override("normal", field)
	code_edit.add_theme_stylebox_override("focus", UiTheme.box(Color.TRANSPARENT, Color("79eaff"), 3, 12, 26))
	code_edit.add_theme_color_override("font_color", Color.WHITE)
	code_edit.add_theme_color_override("font_placeholder_color", Color("c1cee5"))
	code_edit.add_theme_color_override("caret_color", GOLD)
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		code_edit.focus_entered.connect(set_process.bind(true))
		code_edit.focus_exited.connect(_end_entry)
	code_edit.text_changed.connect(_typed)
	code_edit.text_submitted.connect(func(_t: String) -> void: redeem())
	_redeem_row.add_child(code_edit)
	_paste = Opt.command(T.t("invite.paste"), 68)
	_paste.custom_minimum_size.x = 130
	_paste.pressed.connect(_paste_code)
	_redeem_row.add_child(_paste)
	redeem_button = Opt.command(T.t("invite.redeem"), 68, true)
	redeem_button.custom_minimum_size.x = 130
	redeem_button.pressed.connect(redeem)
	_redeem_row.add_child(redeem_button)
	_redeem_note = Opt.ink("", 20)
	_redeem_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_redeem_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_redeem_box.add_child(_redeem_note)
	return _redeem_box


func _fill(result: Dictionary) -> void:
	info = result.duplicate()
	var online := not result.is_empty()
	_code_panel.visible = online
	_redeem_box.visible = online
	_status.visible = not online
	_status.text = "" if online else T.t("invite.offline")
	_retry.visible = not online and Backend.is_online()
	_code.text = str(result.get("code", ""))
	_fit_label(_code, 42, 18)
	copy_button.disabled = _code.text.is_empty()
	_copy_plain.disabled = copy_button.disabled
	_update_input()
	_fill_rewards(result)
	_friends.visible = online
	_friends.text = T.t("invite.count", [int(result.get("friends", 0))])
	_names.visible = online
	var names: Array[String] = []
	for f: Dictionary in (result.get("list", []) as Array).slice(0, FRIENDS_SHOWN):
		var shown := str(f.get("nickname", ""))
		names.append(shown if shown != "" else T.t("profile.default_name"))
	_names.text = T.t("invite.names", [", ".join(names)]) if not names.is_empty() else T.t("invite.no_friends")


func _fill_rewards(result: Dictionary) -> void:
	for group: Container in [_steps, _rewards]:
		for child: Node in group.get_children():
			group.remove_child(child)
			child.queue_free()
	var have := int(result.get("friends", 0))
	var limit := int(result.get("max_friends", GameDB.bal("invite.max_friends", 50)))
	var milestones: Array = result.get("milestones", GameDB.bal("invite.milestones", []))
	_steps.columns = clampi(milestones.size(), 1, 4)
	var highlight := not result.is_empty()
	var code := str(result.get("code", ""))
	var sent: Array[int] = []
	var newest: Control
	for step: Dictionary in milestones:
		var need := int(step.get("friends", 0))
		var done := bool(step.get("sent", have >= need))
		var kind := "green" if done else "gold" if highlight else "navy"
		var item := _gift(T.t("invite.step", [need]), step, kind, done)
		_steps.add_child(item)
		if done:
			sent.append(need)
			if code != "" and _seen_code == code and not _sent.has(need):
				newest = item
		if not done:
			highlight = false
	if code != "":
		_seen_code = code
		_sent = sent
		if newest != null:
			_mark_milestone.call_deferred(newest)
	_rewards.add_child(_gift(T.t("invite.friend_gift"), result.get("invitee", GameDB.bal("invite.invitee", {})), "royal"))
	var mine := T.t("invite.maxed") if have >= limit else T.t("invite.my_gift", [limit])
	_rewards.add_child(_gift(mine, result.get("inviter", GameDB.bal("invite.inviter", {})), "green" if have >= limit else "navy"))


func _mark_milestone(item: Control) -> void:
	if not is_instance_valid(item) or not item.is_visible_in_tree():
		return
	item.pivot_offset = item.size * 0.5
	item.create_tween().tween_property(item, "scale", Vector2.ONE, 0.42).from(Vector2.ONE * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	SideSkin.celebrate(self, item, {}, true, true)


static func _caption(value: String, px: int, tone: Color) -> Label:
	var label := UiTheme.label(value, px, tone)
	label.add_theme_constant_override("outline_size", 2)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _gift(title: String, reward: Dictionary, kind: String, done := false) -> Control:
	var milestone := reward.has("friends")
	var cell := SideSkin.card("taken" if done else "milestone" if kind == "gold" else "partner" if kind == "royal" else "doing", 8)
	if milestone:
		cell.ornament = _path.bind(cell, kind, done)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	cell.add_child(col)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 30
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(head)
	if done:
		head.add_child(IconView.create("check", 28, Color("1bc98a")))
	var caption := UiTheme.label(title, 21, MINT if done else GOLD if not milestone or kind == "gold" else Color("c6d5f0"))
	caption.add_theme_constant_override("outline_size", 2)
	head.add_child(caption)
	if milestone:
		var space := Control.new()
		space.custom_minimum_size.y = 11
		space.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(space)
	var art := HBoxContainer.new()
	art.custom_minimum_size.y = 56
	art.add_theme_constant_override("separation", 0)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(art)
	var parts := RewardUi.parts(reward)
	for part: Array in parts:
		var icon := str(part[0])
		if reward.has("friends") and parts.size() > 1 and icon in ["coin", "gem"]:
			var token := SideSkin.icon(icon, 52)
			token.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			art.add_child(token)
			continue
		var piece := ShopArt.create(str(GIFT_ART.get(icon, "")), GIFT_TONES.get(icon, GOLD), 1)
		piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		art.add_child(piece)
	var detail := RewardUi.text(reward)
	cell.accessibility_name = title + "  " + detail
	var label := _caption(detail.replace(" · ", "\n") if reward.has("friends") else detail, 19, Color.WHITE)
	label.resized.connect(_fit_label.bind(label, 19, 16, label.text))
	col.add_child(label)
	return cell


func _path(cell: Control, kind: String, done: bool) -> void:
	var middle := Vector2(cell.size.x * 0.5, 47)
	var edge := Vector2(cell.size.x * 0.5 + 2, 0)
	var tone := MINT if done else GOLD if kind == "gold" else Color("7388af")
	var active := kind == "gold"
	var slot := cell.get_index()
	if slot % _steps.columns > 0:
		cell.draw_line(middle - edge, middle, MINT if done else Color("7388af"), 3, true)
	if (slot + 1) % _steps.columns != 0 and slot < _steps.get_child_count() - 1:
		var next := _steps.get_child(slot + 1) as SideSkin.Tile
		cell.draw_line(middle, middle + edge, MINT if done and next.kind == "taken" else Color("7388af"), 3, true)
	if active:
		cell.draw_texture_rect(SideSkin.Trim.GLOW, Rect2(Vector2(0, 15), Vector2(cell.size.x, 115)), false, Color("ffbf428a"))
		cell.draw_style_box(UiTheme.box(Color.TRANSPARENT, GOLD, 2, 0, 12), Rect2(Vector2.ZERO, cell.size))
	var radius := Vector2.ONE * (11 if active else 7)
	SideSkin.Trim.stone(cell, middle, radius, tone)
