## 계정 창 (설정 창 [계정 연결 · 관리] · 처음 동의 창 [이전 계정 불러오기]): 공통 설정 테두리 위에
##   지금 상태 — 게스트면 "앱을 지우거나 폰을 바꾸면 사라져요" 경고 / 연결된 로그인 (Apple · Google · 인계 코드)
##   로그인 연결 — 서버가 받고 이 기기에서 되는 것만 (SignIn.usable): [연결] / 연결됨 ✓ [해제] (마지막 수단이면 한 번 더 눌러야)
##   인계 코드 — [만들기] → 금테 판에 코드 + [복사] + "남에게 알려 주지 마세요" (코드는 만든 그때만 보인다)
##   다른 계정 불러오기 — 코드 칸 (네 글자씩 저절로 끊음) + [불러오기]
## 이미 진행이 있는 계정이면 '고르기' 화면: 두 계정 요약 + [합치기] · [불러오기만 / 이 계정으로 바꾸기] · [취소] (docs/SERVER.md "계정 · 합치기").
## 이 기기가 다른 계정이 되면 changed(안내) → 로비가 새로 열린다. 서버가 있어야 한다 (local · 끊김 = 안내 한 줄). 규칙 값: balance account.
class_name AccountSheet
extends ColorRect

signal notice_requested(text: String)
## 이 기기의 계정이 바뀌었다 (불러오기 · 합치기) → 로비를 새로 연다
signal changed(notice: String)

const WebWindow := preload("res://game/net/web_window.gd")
const SideSkin := preload("res://game/ui/side_skin.gd")
const TypeLine := preload("res://game/ui/type_line.gd")
const Opt := preload("res://game/ui/option_skin.gd")
const ROW_HEIGHT := 60.0
const CODE_HEIGHT := 104.0
const CARD_HEIGHT := 220.0
const ACTION_HEIGHT := 70.0
const CODE_GROUP := 4
## 화면이 아는 서버 오류 → 글자 표 account.err.*
const KNOWN_ERRORS: Array[String] = ["not_found", "self", "too_many_tries", "ticket_expired", "provider_taken", "login_unavailable", "cancelled",
		"bad_login", "login_expired", "merge_locked", "must_merge", "last_login"]

## 지금 보이는 계정 정보 (account_info 결과의 account, 끊김이면 {})
var account: Dictionary = {}
## 고르기 화면의 내용 (link_account 의 conflict, 아니면 {})
var conflict: Dictionary = {}
## 방금 만든 인계 코드 (창을 닫으면 잊는다 — 서버는 원문을 갖지 않는다)
var shown_code := ""
var code_edit: TypeLine
var load_button: Button
var make_code_button: Button
var copy_button: Button
var merge_button: Button
var switch_button: Button
var cancel_button: Button
## [닫기] (고르기 화면에서는 [취소] 하나만 — 둘이 같이 있으면 무엇이 다른지 헷갈린다)
var close_button: Button
## 로그인 → 그 줄의 단추 ([연결] 또는 [해제])
var provider_buttons := {}
var main_view: VBoxContainer
var choose_view: VBoxContainer
var _status: Label
var _login_box: VBoxContainer
var _login_rows: VBoxContainer
var _code_plate: Control
var _code_label: Label
var _code_note: Label
var _load_box: VBoxContainer
var _online_parts: Array[Control] = []
var _choose_note: Label
var _cards: HBoxContainer
var _waiting := false
var _switch_armed := false
var _unlink_armed := ""
var _ask := 0
var _scroll: ScrollContainer
var _space: SideSkin.Space


func _ready() -> void:
	var outer := Opt.mount(self, "account", T.t("account.title"))
	var box := Opt.scroll(outer, 940)
	_scroll = box.get_meta("scroll")
	_space = outer.get_meta("space")
	_scroll.resized.connect(_show_entry, Object.CONNECT_DEFERRED)
	set_process(false)
	main_view = _build_main()
	box.add_child(main_view)
	choose_view = _build_choose()
	choose_view.visible = false
	box.add_child(choose_view)
	close_button = get_meta("side_close")
	close_button.pressed.disconnect(hide)
	close_button.pressed.connect(close_sheet)
	_fill({})


## 인계 코드를 치는 동안만: 글자판이 올라온 만큼 창을 줄이고 코드 칸이 보이게 민다 (창의 맨 아래라 그대로 두면 가려진다)
func _process(_delta: float) -> void:
	_space.lift(ceilf(TypeLine.keyboard(self)))


func _show_entry() -> void:
	_space.keep_seen(_scroll, _load_box, code_edit)


func _end_entry() -> void:
	set_process(false)
	_space.lift(0.0)


func open() -> void:
	visible = true
	_show_main()
	reload()


func close_sheet() -> void:
	Backend.cancel_login()
	if _waiting:
		return
	_ask += 1
	code_edit.release_focus()
	code_edit.text = ""
	_code_label.text = ""
	_code_plate.hide()
	visible = false
	shown_code = ""
	conflict = {}
	_unlink_armed = ""
	_switch_armed = false


func reload() -> void:
	_ask += 1
	var ask := _ask
	_fill({})
	_status.text = T.t("mail.loading")
	Backend.account_info(func(result: Dictionary) -> void:
		if ask != _ask:
			return
		if not bool(result["ok"]):
			_fill({})
			_status.text = T.t("account.offline") if str(result.get("error", "")) == Backend.ERR_OFFLINE else error_text(str(result.get("error", "")))
			return
		_fill(result.get("account", {})))


## 서버 오류 → 안내 한 줄
static func error_text(code: String) -> String:
	if code in KNOWN_ERRORS:
		return T.t("account.err." + code)
	return NetText.error(code)


## 로그인 이름 (Apple · Google · 인계 코드 · 개발용 test)
static func provider_name(provider: String) -> String:
	return T.t("account.provider." + provider)


## 사람이 치는 인계 코드 → 대문자 · 네 글자씩 붙임표 (코드 글자 밖은 뺀다)
static func format_code(raw: String) -> String:
	var plain := ""
	for c: String in raw.to_upper():
		if (c >= "A" and c <= "Z") or (c >= "2" and c <= "9"):
			if c not in ["O", "I"]:
				plain += c
	var groups: Array[String] = []
	for i: int in range(0, plain.length(), CODE_GROUP):
		groups.append(plain.substr(i, CODE_GROUP))
	return "-".join(groups)


func _code_length() -> int:
	return int(GameDB.bal("account.transfer_code_length", 16))


func _build_main() -> VBoxContainer:
	var view := VBoxContainer.new()
	view.add_theme_constant_override("separation", 16)
	var status_card := Opt.Plate.new(18)
	_status = UiTheme.label("", UiTheme.SMALL_SIZE + 2, Color("fff2bb"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_card.add_child(_status)
	view.add_child(status_card)
	_login_box = VBoxContainer.new()
	_login_box.add_theme_constant_override("separation", 6)
	_login_box.add_child(_section("account.section.login"))
	_login_rows = VBoxContainer.new()
	_login_rows.add_theme_constant_override("separation", 6)
	_login_box.add_child(_login_rows)
	_login_box.add_child(_note(T.t("account.link_note")))
	view.add_child(_login_box)
	_online_parts.append(_login_box)
	var transfer := VBoxContainer.new()
	transfer.add_theme_constant_override("separation", 6)
	transfer.add_child(_section("account.section.transfer"))
	_code_plate = _build_code_plate()
	transfer.add_child(_code_plate)
	_code_note = _note("")
	transfer.add_child(_code_note)
	make_code_button = Opt.action(T.t("account.make_code"), ROW_HEIGHT)
	make_code_button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	make_code_button.pressed.connect(make_code)
	transfer.add_child(make_code_button)
	view.add_child(transfer)
	_online_parts.append(transfer)
	_load_box = VBoxContainer.new()
	_load_box.add_theme_constant_override("separation", 6)
	_load_box.add_child(_section("account.section.load"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_load_box.add_child(row)
	code_edit = TypeLine.new()
	code_edit.take_code()
	code_edit.focus_entered.connect(func() -> void: set_process(DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)))
	code_edit.focus_exited.connect(_end_entry)
	Opt.input(code_edit)
	code_edit.accessibility_name = T.t("account.section.transfer")
	code_edit.max_length = _code_length() + ceili(_code_length() / float(CODE_GROUP)) - 1
	code_edit.placeholder_text = format_code("X".repeat(_code_length()))
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	code_edit.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	code_edit.text_changed.connect(_on_code_typed)
	code_edit.text_submitted.connect(func(_t: String) -> void: load_code())
	row.add_child(code_edit)
	load_button = Opt.action(T.t("account.load"), ROW_HEIGHT, true)
	load_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	load_button.custom_minimum_size.x = 140
	load_button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	load_button.pressed.connect(load_code)
	row.add_child(load_button)
	view.add_child(_load_box)
	_online_parts.append(_load_box)
	return view


func _build_code_plate() -> Control:
	var plate := Opt.Plate.new(16)
	plate.custom_minimum_size = Vector2(0, CODE_HEIGHT)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	plate.add_child(line)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(col)
	var caption := Opt.ink(T.t("account.code_caption"), UiTheme.SMALL_SIZE, true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(caption)
	_code_label = UiTheme.label("", UiTheme.FONT_SIZE + 4, Color.WHITE)
	_code_label.add_theme_font_size_override("font_size", 25)
	_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_code_label.add_theme_constant_override("outline_size", 8)
	_code_label.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.02))
	col.add_child(_code_label)
	copy_button = Opt.action(T.t("account.copy"), 64)
	copy_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	copy_button.custom_minimum_size = Vector2(120, 64)
	copy_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy_button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	copy_button.pressed.connect(copy_code)
	line.add_child(copy_button)
	return plate


func _build_choose() -> VBoxContainer:
	var view := VBoxContainer.new()
	view.add_theme_constant_override("separation", 10)
	var title := Opt.ink(T.t("account.conflict.title"), UiTheme.FONT_SIZE, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	view.add_child(title)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 10)
	view.add_child(_cards)
	_choose_note = _note("")
	view.add_child(_choose_note)
	merge_button = Opt.action(T.t("account.merge"), ACTION_HEIGHT, true)
	merge_button.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE)
	merge_button.pressed.connect(choose_merge)
	view.add_child(merge_button)
	switch_button = Opt.action("", ACTION_HEIGHT)
	switch_button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	switch_button.pressed.connect(choose_switch)
	view.add_child(switch_button)
	cancel_button = Opt.action(T.t("account.cancel"), ROW_HEIGHT)
	cancel_button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	cancel_button.pressed.connect(cancel_choice)
	view.add_child(cancel_button)
	return view


func _section(key: String) -> Label:
	var title := Opt.ink(T.t(key), 25, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return title


func _note(text: String) -> Label:
	var label := Opt.ink(Guide.keep(text), UiTheme.SMALL_SIZE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## 계정 정보를 화면에 (a = {} 이면 서버 없이: 안내 한 줄만)
static func summary(a: Dictionary) -> String:
	var names: Array[String] = []
	for p: Variant in a.get("providers", []):
		names.append(provider_name(str(p)))
	if bool(a.get("transfer_code", false)):
		names.append(provider_name("transfer"))
	return T.t("account.guest") if bool(a.get("guest", true)) else T.t("account.linked", [" · ".join(names)])


func _fill(a: Dictionary) -> void:
	account = a
	var online := not a.is_empty()
	for part: Control in _online_parts:
		part.visible = online
	var providers: Array = a.get("providers", [])
	_status.text = Guide.keep(summary(a)) if online else ""
	_unlink_armed = ""
	for child: Node in _login_rows.get_children():
		child.queue_free()
		_login_rows.remove_child(child)
	provider_buttons.clear()
	var usable := SignIn.usable(a.get("available", []))
	for provider: String in usable:
		_login_rows.add_child(_login_row(provider, providers.has(provider)))
	_login_box.visible = online and not usable.is_empty()
	var has_code := bool(a.get("transfer_code", false))
	_code_plate.visible = online and shown_code != ""
	_code_label.text = shown_code
	_code_note.text = Guide.keep(T.t("account.code_warn") if shown_code != "" else T.t("account.code_exists") if has_code else T.t("account.transfer_note"))
	make_code_button.text = T.t("account.remake_code") if has_code or shown_code != "" else T.t("account.make_code")
	_set_waiting(_waiting)


func _login_row(provider: String, linked: bool) -> Control:
	var row := Opt.Plate.new(12)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)
	var label := Opt.ink(provider_name(provider), UiTheme.FONT_SIZE - 2)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	if linked:
		var tag := HBoxContainer.new()
		tag.add_theme_constant_override("separation", 6)
		tag.add_child(IconView.create("check", 30, Color(0.35, 0.95, 0.45)))
		tag.add_child(UiTheme.label(T.t("account.linked_tag"), UiTheme.SMALL_SIZE, UiTheme.TEXT))
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(tag)
	var button := Opt.action(T.t("account.unlink") if linked else T.t("account.link"), ROW_HEIGHT, not linked)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size.x = 130
	button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 1)
	button.pressed.connect(unlink.bind(provider) if linked else link.bind(provider))
	line.add_child(button)
	provider_buttons[provider] = button
	return row


## 로그인 창에 다녀오는 중인가 (이 창은 안 보여도)
func waiting() -> bool:
	return _waiting


func _set_waiting(on: bool) -> void:
	_waiting = on
	close_button.disabled = on
	for button: Variant in provider_buttons.values():
		(button as Button).disabled = on
	for button: Button in [make_code_button, load_button, merge_button, switch_button, cancel_button]:
		button.disabled = on


## [연결]: 기기의 로그인 창 → 서버 (이미 주인이 있는 로그인이면 불러오기 · 고르기)
func link(provider: String) -> void:
	if _waiting:
		return
	_set_waiting(true)
	close_button.disabled = false
	if SignIn.web(provider):
		notice_requested.emit(T.t(WebWindow.waiting_key(), [provider_name(provider)]))
	Backend.link_account(provider, _on_outcome.bind(provider))


## [해제]: 마지막 로그인이면 한 번 더 눌러야 (게스트가 된다)
func unlink(provider: String) -> void:
	if _waiting:
		return
	var last := (account.get("providers", []) as Array).size() <= 1 and not bool(account.get("transfer_code", false))
	if last and _unlink_armed != provider:
		_unlink_armed = provider
		(provider_buttons[provider] as Button).text = T.t("account.unlink_confirm")
		notice_requested.emit(T.t("account.unlink_last"))
		return
	_unlink_armed = ""
	_set_waiting(true)
	Backend.unlink_account(provider, last, func(result: Dictionary) -> void:
		_set_waiting(false)
		if not bool(result["ok"]):
			Sfx.play("deny")
			notice_requested.emit(error_text(str(result.get("error", ""))))
			return
		Sfx.play("click")
		notice_requested.emit(T.t("account.done.unlinked"))
		_fill(result.get("account", {})))


## [인계 코드 만들기] · [새 코드로 바꾸기]
func make_code() -> void:
	if _waiting:
		return
	_set_waiting(true)
	Backend.make_transfer_code(func(result: Dictionary) -> void:
		_set_waiting(false)
		if not bool(result["ok"]):
			Sfx.play("deny")
			notice_requested.emit(error_text(str(result.get("error", ""))))
			return
		Sfx.play("supply")
		shown_code = str(result.get("code", ""))
		_fill(result.get("account", {})))


## [복사]: 방금 만든 코드를 클립보드로
func copy_code() -> void:
	if shown_code == "":
		return
	DisplayServer.clipboard_set(shown_code)
	Sfx.play("click")
	notice_requested.emit(T.t("account.copied"))


func _on_code_typed(text: String) -> void:
	var shaped := format_code(TypeLine.keys(text))
	if shaped != text:
		code_edit.rewrite(shaped, shaped.length())


## [불러오기]: 다른 기기에서 만든 인계 코드
func load_code() -> void:
	var code := format_code(code_edit.settle())
	if _waiting or code.replace("-", "").length() < _code_length():
		if not _waiting:
			Sfx.play("deny")
			notice_requested.emit(T.t("account.err.short"))
		return
	_set_waiting(true)
	Backend.use_transfer_code(code, _on_outcome.bind("transfer"))


## 연결 · 불러오기 · 고르기의 결과. 동의 창에서 바로 로그인한 새 기기는 서버 상태를 받은 적이 없어, 연결됐거나 안 됐으면 여기서 받는다 (바뀐 계정은 로비가 새로 열리며)
func _on_outcome(result: Dictionary, provider: String) -> void:
	_set_waiting(false)
	if not bool(result["ok"]) or str(result.get("result", "")) == "linked":
		Backend.sync()
	if not bool(result["ok"]):
		Sfx.play("deny")
		notice_requested.emit(error_text(str(result.get("error", ""))))
		if str(result.get("error", "")) == "ticket_expired":
			_show_main()
			reload()
		return
	match str(result.get("result", "")):
		"linked":
			Sfx.play("supply")
			notice_requested.emit(T.t("account.done.linked", [provider_name(provider)]))
			_fill(result.get("account", {}))
		"switched", "merged":
			Sfx.play("supply")
			code_edit.text = ""
			var notice := T.t("account.done.merged") if str(result["result"]) == "merged" else T.t("account.done.switched")
			close_sheet()
			changed.emit(notice)
		"conflict":
			show_conflict(result.get("conflict", {}))


## 고르기 화면: 두 계정 요약 + 고를 수 있는 단추만
func show_conflict(c: Dictionary) -> void:
	visible = true
	conflict = c
	_switch_armed = false
	main_view.visible = false
	choose_view.visible = true
	close_button.visible = false
	_scroll.scroll_vertical = 0
	for child: Node in _cards.get_children():
		child.queue_free()
		_cards.remove_child(child)
	_cards.add_child(_card(T.t("account.conflict.mine"), c.get("mine", {})))
	_cards.add_child(_card(T.t("account.conflict.other"), c.get("other", {})))
	var guest := bool(c.get("guest", false))
	var must := bool(c.get("must_merge", false))
	var can := bool(c.get("can_merge", false))
	if must:
		_choose_note.text = T.t("account.conflict.must_merge")
	elif can:
		_choose_note.text = T.t("account.conflict.merge_note" if guest else "account.conflict.merge_member", [int(GameDB.bal("account.merge_cooldown_days", 30))])
	elif str(c.get("merge_ready_at", "")) != "":
		_choose_note.text = T.t("account.conflict.locked", [str(c.get("merge_ready_at", "")).left(10)])
	else:
		_choose_note.text = T.t("account.conflict.not_guest")
	merge_button.visible = can
	switch_button.visible = not must
	switch_button.text = T.t("account.switch_guest") if guest else T.t("account.switch_main")


func _card(caption: String, s: Dictionary) -> Control:
	var card := Opt.Plate.new(14)
	card.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)
	var head := UiTheme.label(caption, UiTheme.SMALL_SIZE, UiTheme.GOLD)
	col.add_child(head)
	var shown := str(s.get("nickname", ""))
	var name_label := UiTheme.label(shown if shown != "" else T.t("profile.default_name"), UiTheme.FONT_SIZE, Color.WHITE)
	name_label.clip_text = true
	col.add_child(name_label)
	for line: String in [T.t("account.summary.stars", [int(s.get("stars", 0))]), T.t("account.summary.heroes", [int(s.get("heroes", 0))]),
			T.t("account.summary.gems", [int(s.get("gems", 0))]), T.t("account.summary.last", [str(s.get("last_seen", ""))])]:
		var label := UiTheme.label(line, UiTheme.SMALL_SIZE, UiTheme.TEXT)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(label)
	var dragon := { "claws": int(s.get("claws", 0)), "scales": int(s.get("scales", 0)) }
	if dragon["claws"] + dragon["scales"] > 0:
		col.add_child(RewardUi.reward_line(dragon))
	if bool(s.get("paid", false)):
		col.add_child(UiTheme.label(T.t("account.summary.paid"), UiTheme.SMALL_SIZE - 2, UiTheme.GOLD))
	return card


## [합치기]
func choose_merge() -> void:
	if _waiting or conflict.is_empty():
		return
	_set_waiting(true)
	Backend.resolve_account(str(conflict.get("ticket", "")), "merge", _on_outcome.bind(str(conflict.get("via", ""))))


## [불러오기만] (게스트: 이 기기 진행을 버리므로 한 번 더) · [이 계정으로 바꾸기] (본 계정: 지금 계정은 남는다)
func choose_switch() -> void:
	if _waiting or conflict.is_empty():
		return
	if bool(conflict.get("guest", false)) and not _switch_armed:
		_switch_armed = true
		switch_button.text = T.t("account.switch_confirm")
		return
	_set_waiting(true)
	Backend.resolve_account(str(conflict.get("ticket", "")), "switch", _on_outcome.bind(str(conflict.get("via", ""))))


func cancel_choice() -> void:
	if not _waiting:
		_show_main()


func _show_main() -> void:
	_scroll.scroll_vertical = 0
	conflict = {}
	_switch_armed = false
	choose_view.visible = false
	main_view.visible = true
	close_button.visible = true


## 지금 상태 한 줄 (테스트 · 증거 도구)
func status_text() -> String:
	return _status.text
