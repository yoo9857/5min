## 받지 않은 우편과 받은 우편을 구분한다. 본문과 보상은 생략 없이 줄바꿈한다.
## 우편은 서버가 보낸다 (운영 보상 · 모두에게 · 친구 초대 · 환영 선물), local 모드는 이 기기의 환영 선물. 글은 MailSheet.render (글자 표 키 또는 언어별 글).
class_name MailSheet
extends ColorRect

signal notice_requested(text: String)
## 받았다 (로비가 지갑 · 빨간 점을 다시 그린다)
signal claimed
## 받은 것 가운데 날개가 있다 (로비가 날개 창의 공개 연출을 연다)
signal wings_gained

const Opt := preload("res://game/ui/option_skin.gd")
const SideSkin := preload("res://game/ui/side_skin.gd")
const KIND_ICONS := { "welcome": "event", "tester": "event", "clear": "event", "early": "wings", "aura": "scale", "invite": "invite", "ranking": "ranking" }
const DAY := 86400
const PAGE_SIZE := 5

## 우편 id → [받기] 단추 (테스트 · verify 가 본다)
var buttons: Dictionary = {}
var claim_all_button: Button
var _list: VBoxContainer
var _status: Label
var _sub: Label
var _summary: HBoxContainer
var _retry: Button
var _footer: HBoxContainer
var _pager: HBoxContainer
var _prev: Button
var _next: Button
var _page_count: Label
var _page := 0
var _next_tick := 0
var _earliest_expiry := 0
var _clocks: Dictionary = {}
var _mails: Array = []
var _waiting := false
var _ask := 0


func _ready() -> void:
	var box := Opt.mount(self, "mail", T.t("mail.title"))
	_summary = HBoxContainer.new()
	_summary.add_theme_constant_override("separation", 16)
	box.add_child(_summary)
	_sub = Opt.ink("", 25, true)
	_summary.add_child(_sub)
	var kept := Opt.ink(T.t("mail.kept", [int(GameDB.bal("mail.keep_claimed_days", 7))]), 20)
	kept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kept.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_child(kept)
	_status = Opt.ink("", 24)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 98
	box.add_child(_status)
	_list = Opt.scroll(box, 740)
	_list.add_theme_constant_override("separation", 12)
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 24)
	box.add_child(_footer)
	_pager = HBoxContainer.new()
	_pager.add_theme_constant_override("separation", 10)
	_pager.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pager.size_flags_stretch_ratio = 1.5
	_footer.add_child(_pager)
	_prev = Opt.command(T.t("mail.prev"), 72)
	_prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prev.pressed.connect(_step.bind(-1))
	_pager.add_child(_prev)
	_page_count = Opt.ink("", 25)
	_page_count.custom_minimum_size.x = 104
	_pager.add_child(_page_count)
	_next = Opt.command(T.t("mail.next"), 72)
	_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next.pressed.connect(_step.bind(1))
	_pager.add_child(_next)
	claim_all_button = Opt.command(T.t("mail.claim_all"), 80, true)
	claim_all_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	claim_all_button.pressed.connect(claim_all)
	_footer.add_child(claim_all_button)
	_retry = Opt.command(T.t("side.reload"), 68)
	_retry.pressed.connect(reload)
	box.add_child(_retry)
	visibility_changed.connect(_update_clock)
	_show([], T.t("mail.loading"))


## 열 때마다 목록을 새로 받는다
func open() -> void:
	visible = true
	reload()


## 받은 직후에는 잠긴 목록을 유지해 서버를 기다리는 동안 창 크기와 읽던 위치를 지킨다.
func reload(keep_list := false) -> void:
	if _waiting:
		return
	_ask += 1
	var ask := _ask
	if keep_list:
		_lock()
		_earliest_expiry = 0
		_update_clock()
	else:
		(_list.get_meta("scroll") as ScrollContainer).scroll_vertical = 0
		_show([], T.t("mail.loading"))
	Backend.mail_list(func(result: Dictionary) -> void:
		if ask != _ask:
			return
		_waiting = false
		if not bool(result["ok"]):
			_show([], _error(str(result.get("error", ""))), true)
			return
		_show(result.get("mails", []), ""))


func mails() -> Array:
	return _mails


## 우편 하나 [받기]
func claim(mail_id: int) -> void:
	if _waiting or not buttons.has(mail_id) or (buttons[mail_id] as Button).disabled:
		return
	_lock(buttons[mail_id])
	Backend.claim_mail(mail_id, func(result: Dictionary) -> void:
		_waiting = false
		_finish(result, "mail.got", mail_id))


## [모두 받기]
func claim_all() -> void:
	if _waiting or claim_all_button.disabled:
		return
	_lock(claim_all_button)
	Backend.claim_all_mail(func(result: Dictionary) -> void:
		_waiting = false
		_finish(result, "mail.got_all"))


func _lock(active: Button = null) -> void:
	_waiting = true
	_prev.disabled = true
	_next.disabled = true
	for button: Button in buttons.values():
		button.disabled = true
	claim_all_button.disabled = true
	if active != null:
		active.text = T.t("mail.loading")


func _error(error: String) -> String:
	var known := { Backend.ERR_ALREADY: "daily.already", "expired": "mail.expired", "unauthorized": "account.err.login_expired" }
	return T.t(known[error]) if known.has(error) else NetText.error(error)


## 물건만 담긴 우편은 수령 응답에서 물건 목록이 빠질 수 있다.
func _finish(result: Dictionary, done_key: String, mail_id := 0) -> void:
	if not bool(result["ok"]):
		Sfx.play("deny")
		notice_requested.emit(_error(str(result.get("error", ""))))
	elif int(result.get("count", 1)) == 0:
		Sfx.play("deny")
		notice_requested.emit(T.t("daily.already"))
		claimed.emit()
	else:
		Sfx.play("supply")
		var receipt := result.duplicate()
		if mail_id > 0 and not receipt.has("items"):
			for m: Dictionary in _mails:
				if int(m["id"]) == mail_id:
					receipt["items"] = m.get("items", "")
					break
		var got := RewardUi.text(receipt)
		SideSkin.celebrate(self, buttons.get(mail_id, claim_all_button), receipt, int(result.get("count", 1)) > 1)
		notice_requested.emit(T.t(done_key, [got]) if got != "" else T.t("mail.accepted"))
		claimed.emit()
		if str(receipt.get("items", "")).contains(HeroWings.POOL + ":"):
			wings_gained.emit()
	reload(true)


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


## 이보다 멀면 사라지지 않는 우편이다 (특전)
const KEEP_DAYS := 3650


## 남은 일수는 올림한다. 마지막 24시간에는 시각 대신 만료까지 남은 시간을 표시한다.
static func days_left_text(expires_unix: int) -> String:
	var left := maxi(0, expires_unix - int(Time.get_unix_time_from_system()))
	if left > KEEP_DAYS * DAY:
		return T.t("mail.keep")
	return T.t("mail.days_left", [ceili(float(left) / DAY)]) if left > DAY else GachaHome.clock_text(left)


func _update_clock() -> void:
	_next_tick = 0
	set_process(is_visible_in_tree() and _earliest_expiry > 0)


## 다음 D-n 경계에서만 갱신. 마지막 24시간에는 초 단위로 센다.
func _process(_delta: float) -> void:
	if Time.get_ticks_msec() < _next_tick or _waiting:
		return
	var now := int(Time.get_unix_time_from_system())
	if _earliest_expiry <= now:
		reload(true)
		return
	var wait := mini(DAY, _earliest_expiry - now)
	for label: Label in _clocks:
		var expires := int(_clocks[label])
		var remaining := expires - now
		wait = mini(wait, (remaining - 1) % DAY + 1 if remaining > DAY else 1)
		label.text = days_left_text(expires)
		label.add_theme_color_override("font_color", Color("ff9e84") if remaining <= DAY else ShopSkin.GOLD)
	_next_tick = Time.get_ticks_msec() + wait * 1000


func _show(list: Array, status: String, failed := false) -> void:
	_mails = list
	_earliest_expiry = 0
	var pending := 0
	var now := int(Time.get_unix_time_from_system())
	for m: Dictionary in list:
		if bool(m.get("claimed", false)):
			continue
		pending += 1
		var expires := int(m.get("expires", 0))
		if expires > now and (_earliest_expiry == 0 or expires < _earliest_expiry):
			_earliest_expiry = expires
	_sub.text = T.t("mail.pending", [pending])
	_summary.visible = not list.is_empty()
	_status.text = status if status != "" else (T.t("mail.empty") if list.is_empty() else "")
	_status.visible = _status.text != ""
	_retry.visible = failed
	claim_all_button.text = T.t("mail.claim_all")
	claim_all_button.disabled = pending == 0 or _waiting
	claim_all_button.visible = pending > 0 and list.size() > 1
	_show_page()


func _step(direction: int) -> void:
	if _waiting or (_prev.disabled if direction < 0 else _next.disabled):
		return
	_page += direction
	(_list.get_meta("scroll") as ScrollContainer).scroll_vertical = 0
	_show_page()


## 한 번에 보이는 우편만 만든다. [모두 받기]와 미수령 수는 전체 목록을 기준으로 한다.
func _show_page() -> void:
	_clocks.clear()
	for child: Node in _list.get_children():
		child.queue_free()
		_list.remove_child(child)
	buttons.clear()
	var pages := ceili(float(_mails.size()) / PAGE_SIZE)
	_page = clampi(_page, 0, maxi(0, pages - 1))
	_pager.visible = pages > 1
	_footer.visible = _pager.visible or claim_all_button.visible
	_prev.disabled = _page == 0
	_next.disabled = _page + 1 >= pages
	_page_count.text = "%d / %d" % [_page + 1, pages]
	var from := _page * PAGE_SIZE
	for m: Dictionary in _mails.slice(from, from + PAGE_SIZE):
		_list.add_child(_row(m))
	_update_clock()


func _row(mail: Dictionary) -> Control:
	var done := bool(mail.get("claimed", false))
	var row := SideSkin.card("taken" if done else "ready", 17)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	row.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 15)
	column.add_child(header)
	var icon := SideSkin.icon(str(KIND_ICONS.get(str(mail.get("kind", "")), "mail")), 70)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if done:
		icon.modulate = Color("a9acbc")
	header.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 5)
	header.add_child(words)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	words.add_child(top)
	var subject := render(mail.get("title", {}))
	var title := ShopSkin.text(subject, 27, ShopSkin.MUTED if done else ShopSkin.IVORY)
	title.clip_text = false
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(title)
	if not done:
		var expires := int(mail.get("expires", 0))
		var future := expires > int(Time.get_unix_time_from_system())
		var left := UiTheme.label(days_left_text(expires) if future else T.t("mail.today"), 22, ShopSkin.GOLD)
		left.add_theme_constant_override("outline_size", 3)
		left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		top.add_child(left)
		if future:
			_clocks[left] = expires
	var body := ShopSkin.text(render(mail.get("body", {})), 21, ShopSkin.MUTED)
	body.clip_text = false
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.visible = not body.text.is_empty()
	words.add_child(body)

	var rule := ColorRect.new()
	rule.color = Color("e2bf814a")
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(rule)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	column.add_child(bottom)
	var rewards := _rewards(mail)
	bottom.add_child(rewards)
	var caption := T.t("daily.claim") if rewards.get_child_count() > 0 else T.t("mail.acknowledge")
	var b := SideSkin.secondary(T.t("mail.claimed") if done else caption, 64, not done, done)
	b.custom_minimum_size.x = 134
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.accessibility_name = "%s · %s" % [subject, b.text]
	b.disabled = done
	var mail_id := int(mail["id"])
	if not done:
		b.pressed.connect(claim.bind(mail_id))
	bottom.add_child(b)
	buttons[mail_id] = b
	return row


## 수량과 아이콘은 함께 개행한다. 뽑기권은 같은 그림을 쓰는 지급 물건과 구분한다.
func _rewards(mail: Dictionary) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	flow.add_theme_constant_override("h_separation", 16)
	flow.add_theme_constant_override("v_separation", 6)
	flow.accessibility_name = RewardUi.text(mail)
	for part: Array in RewardUi.parts(mail):
		var group := HBoxContainer.new()
		group.add_theme_constant_override("separation", 6)
		group.add_child(SideSkin.icon(str(part[0]), 36))
		var amount := str(part[3] if part.size() > 3 else part[2])
		var label := UiTheme.label(amount, 21, ShopSkin.IVORY)
		label.add_theme_constant_override("outline_size", 3)
		group.add_child(label)
		flow.add_child(group)
	return flow
