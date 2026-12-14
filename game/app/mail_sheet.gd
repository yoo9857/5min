## 우편함 창 (로비 지도 옆 [우편함]): 양피지 판 위에 우편 줄들 — 받지 않은 것이 위, 받은 것은 아래에 흐리게 (며칠 더 보인다).
## 줄 = 남색 칸: 종류 그림 · 제목 · 내용 두 줄 · 보상 · 남은 날 "D-n" · [받기] (받으면 "받음"). 아래 [모두 받기] · [닫기].
## 우편은 서버가 보낸다 (운영 보상 · 모두에게 · 친구 초대 · 환영 선물), local 모드는 이 기기의 환영 선물. 글은 MailSheet.render (글자 표 키 또는 언어별 글).
class_name MailSheet
extends ColorRect

signal notice_requested(text: String)
## 받았다 (로비가 지갑 · 빨간 점을 다시 그린다)
signal claimed

const PANEL_WIDTH := 660.0
const LIST_HEIGHT := 700.0
const ROW_HEIGHT := 132.0
const ROW_ICON := 58.0
const BUTTON_SIZE := Vector2(110, 58)
## 우편 종류 → 그림
const KIND_ICONS := { "welcome": "gift", "invite": "invite", "admin": "mail", "notice": "mail", "system": "mail" }

## 우편 id → [받기] 단추 (테스트 · verify 가 본다)
var buttons: Dictionary = {}
var claim_all_button: Button
var _list: VBoxContainer
var _status: Label
var _sub: Label
var _mails: Array = []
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
	head.add_child(IconView.create("mail", 44, UiTheme.GOLD_DARK))
	head.add_child(UiTheme.panel_label(T.t("mail.title"), UiTheme.HEADING_SIZE))
	box.add_child(head)
	_sub = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "dim")
	box.add_child(_sub)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, LIST_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list_box)
	_status = UiTheme.panel_label("", UiTheme.FONT_SIZE - 2, "dim")
	_status.custom_minimum_size = Vector2(0, 120)
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	list_box.add_child(_status)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	list_box.add_child(_list)
	claim_all_button = UiTheme.button(T.t("mail.claim_all"), 76)
	UiTheme.primary(claim_all_button)
	claim_all_button.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE)
	claim_all_button.pressed.connect(claim_all)
	box.add_child(claim_all_button)
	var close := UiTheme.button(T.t("settings.close"), 64)
	close.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	close.pressed.connect(func() -> void: visible = false)
	box.add_child(close)
	_show([], T.t("mail.loading"))


## 열 때마다 목록을 새로 받는다
func open() -> void:
	visible = true
	reload()


func reload() -> void:
	_ask += 1
	var ask := _ask
	_show([], T.t("mail.loading"))
	Backend.mail_list(func(result: Dictionary) -> void:
		if ask != _ask:
			return
		if not bool(result["ok"]):
			_show([], NetText.error(str(result.get("error", ""))))
			return
		_show(result.get("mails", []), ""))


func mails() -> Array:
	return _mails


## 우편 하나 [받기]
func claim(mail_id: int) -> void:
	if _waiting:
		return
	_waiting = true
	Backend.claim_mail(mail_id, func(result: Dictionary) -> void:
		_waiting = false
		_finish(result, "mail.got"))


## [모두 받기]
func claim_all() -> void:
	if _waiting:
		return
	_waiting = true
	Backend.claim_all_mail(func(result: Dictionary) -> void:
		_waiting = false
		_finish(result, "mail.got_all"))


func _finish(result: Dictionary, done_key: String) -> void:
	if not bool(result["ok"]):
		Sfx.play("deny")
		var error := str(result.get("error", ""))
		var known := { Backend.ERR_ALREADY: "daily.already", "expired": "mail.expired" }
		notice_requested.emit(T.t(known[error]) if known.has(error) else NetText.error(error))
	else:
		Sfx.play("supply")
		var got := RewardUi.text(result)
		notice_requested.emit(T.t(done_key, [got if got != "" else T.t("mail.nothing")]))
		claimed.emit()
	reload()


## 우편 글 (제목 · 내용): { key, args } = 글자 표, 아니면 { ko, en, ja, zh } 중 지금 언어 → 영어 → 한국어 → 아무거나
static func render(text_data: Variant) -> String:
	if not (text_data is Dictionary):
		return str(text_data)
	var d: Dictionary = text_data
	if d.has("key"):
		var args: Array = d.get("args", []) if d.get("args") is Array else []
		return T.t(str(d["key"]), args) if not args.is_empty() else T.t(str(d["key"]))
	for lang: String in [Profile.language(), "en", "ko"]:
		if d.has(lang) and str(d[lang]) != "":
			return str(d[lang])
	return str(d.values()[0]) if not d.is_empty() else ""


## "D-29" (하루도 안 남았으면 "오늘까지")
static func days_left_text(expires_unix: int) -> String:
	var left := expires_unix - int(Time.get_unix_time_from_system())
	@warning_ignore("integer_division")
	var days := left / 86400
	return T.t("mail.days_left", [days]) if days >= 1 else T.t("mail.today")


func _show(list: Array, status: String) -> void:
	_mails = list
	for child: Node in _list.get_children():
		child.queue_free()
		_list.remove_child(child)
	buttons.clear()
	var waiting := list.filter(func(m: Dictionary) -> bool: return not bool(m.get("claimed", false))).size()
	_sub.text = T.t("mail.sub", [waiting, int(GameDB.bal("mail.expire_days", 30))])
	_status.text = status if status != "" else (T.t("mail.empty") if list.is_empty() else "")
	_status.visible = _status.text != ""
	for m: Dictionary in list:
		_list.add_child(_row(m))
	claim_all_button.disabled = waiting == 0 or _waiting


func _row(mail: Dictionary) -> Control:
	var done := bool(mail.get("claimed", false))
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.add_theme_stylebox_override("panel", UiTheme.skin_or("tab_cell", UiTheme.box(Color(0.12, 0.13, 0.3, 0.95), UiTheme.PANEL_EDGE, 3, 10, 14)))
	row.modulate = RewardUi.DONE_TINT if done else Color.WHITE
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)
	var icon := IconView.create(str(KIND_ICONS.get(str(mail.get("kind", "")), "mail")), ROW_ICON, UiTheme.GOLD)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(icon)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 2)
	line.add_child(mid)
	var title := UiTheme.label(render(mail.get("title", {})), UiTheme.SMALL_SIZE + 2, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.clip_text = true
	mid.add_child(title)
	var text := UiTheme.label(render(mail.get("body", {})), UiTheme.SMALL_SIZE - 2, UiTheme.TEXT_DIM)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.max_lines_visible = 2
	mid.add_child(text)
	mid.add_child(RewardUi.reward_line(mail))
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 4)
	line.add_child(side)
	var left := UiTheme.label("" if done else days_left_text(int(mail.get("expires", 0))), UiTheme.SMALL_SIZE - 4, UiTheme.TEXT_DIM)
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(left)
	var b := UiTheme.button(T.t("mail.claimed") if done else T.t("daily.claim"), BUTTON_SIZE.y)
	b.custom_minimum_size = BUTTON_SIZE
	b.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	if done:
		b.disabled = true
	else:
		UiTheme.primary(b)
		b.pressed.connect(claim.bind(int(mail["id"])))
	side.add_child(b)
	buttons[int(mail["id"])] = b
	return row
