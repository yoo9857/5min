## 로비 톱니는 게임 설정으로, 프로필은 내 계정으로 바로 연결한다.
class_name SettingsSheet
extends ColorRect

## [새 소식] (NewsSheet 가 듣는다)
signal news_requested
signal book_requested
signal notice_requested(text: String)
signal progress_changed
signal account_requested
signal language_changed

const VipPass := preload("res://game/app/vip_pass.gd")
const SideSkin := preload("res://game/ui/side_skin.gd")
const Opt := preload("res://game/ui/option_skin.gd")
const Portrait := preload("res://game/app/pages/collection_art.gd")
const Coupon := preload("res://game/app/coupon_panel.gd")
const NicknameRules := preload("res://game/net/nickname_rules.gd")
## 모든 탭이 같은 높이를 쓴다: 탭을 바꿔도 창의 크기와 탭 자리가 그대로다. 더 긴 탭(VIP)은 안에서 넘긴다
const PAGE_HEIGHT := 696.0
## 전투 2배속 줄이 보이는 사람은 그만큼 더
const PERK_HEIGHT := 76.0
const TAB_KEYS := ["settings.game", "settings.profile", "coupon.tab", "settings.help"]
enum Page { GAME, PROFILE, COUPON, HELP }

var nickname_edit: LineEdit
var coupon: Coupon
var _tabs: Array[Opt.Action] = []
var _pages: Array[VBoxContainer] = []
var _page := Page.GAME
var _profile_body: VBoxContainer
var _vip: VipPass
var _speed: ToggleSwitch
var _speed_row: HBoxContainer
var _session_ready := false
var _scroll: SideSkin.Body
var _content: VBoxContainer
var _box: VBoxContainer
var _avatar: TextureRect
var _face_mask: Panel
var _ring: VipPass.Nameplate
var _crest_margin: Control
var _identity: HBoxContainer
var _details: VBoxContainer
var _name_label: Label
var _stars: Label
var _count: Label
var _save: Button
var _undo: Button
var _manage: Button
var _danger: Button
var _session: Label
var _detail: Label
var _retry: Button
var _request := 0
var _dirty := false
var _waiting := false
var _confirm: VBoxContainer
var _warning: Label
var _accept: Button
var _cancel: Button
var _confirmed: Callable
var _close: Button
## 쿠폰 보상을 보러 우편함 열기 (로비가 new() 에 넘긴다 — 우편함 창이 설정 위에 열리고, 닫으면 쿠폰 탭으로 돌아온다)
var _open_mail: Callable


func _init(open_mail := Callable()) -> void:
	_open_mail = open_mail


func _ready() -> void:
	var outer := Opt.mount(self, "settings", T.t("settings.title"))
	_close = get_meta("side_close")
	_close.pressed.disconnect(hide)
	_close.pressed.connect(close_sheet)
	var tabs := _line(6)
	outer.add_child(tabs)
	for idx: int in TAB_KEYS.size():
		var tab := Opt.action(T.t(TAB_KEYS[idx]), 96, false, idx, true)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.accessibility_name = tab.text
		tab.pressed.connect(_select.bind(idx))
		tab.visible = idx != Page.COUPON or Coupon.available()
		tabs.add_child(tab)
		_tabs.append(tab)
	tabs.sort_children.connect(Opt.even.bind(_tabs))
	var content := Opt.scroll(outer, PAGE_HEIGHT)
	_content = content
	_scroll = content.get_meta("scroll")
	for idx: int in TAB_KEYS.size():
		_box = VBoxContainer.new()
		_box.add_theme_constant_override("separation", 16)
		content.add_child(_box)
		_pages.append(_box)
		match idx:
			Page.GAME: _build_game()
			Page.PROFILE: _build_profile()
			Page.COUPON:
				coupon = Coupon.new()
				coupon.redeemed.connect(progress_changed.emit)
				coupon.host = self
				coupon.mail_requested.connect(_on_coupon_mail)
				_box.add_child(coupon)
			Page.HELP: _build_help()
	refresh_perks()
	_build_confirmation(_pages[Page.PROFILE])
	visibility_changed.connect(_visibility)
	if visible:
		_visibility()


func _visibility() -> void:
	if visible:
		_cancel_confirmation()
		_show_page(Page.GAME)
	else:
		_request += 1
		_confirmed = Callable()
		_confirm.hide()
		coupon.clear_code()
		nickname_edit.release_focus()
		_dirty = false


func _on_coupon_mail() -> void:
	if _open_mail.is_valid():
		_open_mail.call()


func open_nickname() -> void:
	show()
	_select(Page.PROFILE)


func close_sheet() -> void:
	if _waiting or coupon.is_waiting():
		return
	if _confirm.visible:
		_cancel_confirmation()
	elif _dirty:
		_ask("settings.discard", "settings.discard_ok", hide)
	else:
		hide()


func _select(idx: int) -> void:
	if _waiting or coupon.is_waiting() or _confirm.visible or idx == _page:
		return
	if _dirty:
		_ask("settings.discard", "settings.discard_ok", _show_page.bind(idx))
	else:
		_show_page(idx)


func _show_page(idx: int) -> void:
	_page = idx
	refresh_perks()
	_request += 1
	_dirty = false
	for i: int in _pages.size():
		_pages[i].visible = i == idx
		_tabs[i].primary = i == idx
		_tabs[i].queue_redraw()
	if idx == Page.PROFILE:
		_avatar.texture = Portrait.avatar(Profile.selected_class())
		_restore_name()
		refresh_session()
	elif idx == Page.COUPON:
		coupon.refresh()
		coupon.play_highlight()
	_scroll.reset()


static func _texture(tex: Texture2D) -> TextureRect:
	var image := TextureRect.new()
	image.texture = tex
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return image


static func _line(gap := 12) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	return row


static func _label(value: String, px := 24, accent := false) -> Label:
	var label := Opt.ink(value, px, accent)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _group(key: String) -> VBoxContainer:
	return Opt.group(_box, key)


func _build_game() -> void:
	Opt.audio(_group("settings.audio"))
	var battle := _group("settings.battle")
	var rate := Opt.row(battle, "fps", Opt.Mark.FRAMES)
	var picks := _line(6)
	picks.custom_minimum_size.x = 344
	picks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rate.add_child(picks)
	for choice: String in FrameRate.CHOICES:
		var pick := Opt.action(T.t("settings.fps_auto") if choice == FrameRate.AUTO else choice, Opt.FIELD, choice == Profile.setting("fps"))
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picks.add_child(pick)
		pick.pressed.connect(func() -> void:
			Profile.set_setting("fps", choice)
			Sfx.play("click")
			for option: Opt.Action in picks.get_children():
				option.primary = option == pick
				option.queue_redraw())
	var hint := _label(T.t("settings.auto_note"), 20)
	hint.add_theme_color_override("font_color", Color("a2bddf"))
	battle.add_child(hint)
	Opt.toggle(battle, "damage_numbers", Opt.Mark.DAMAGE)
	Opt.toggle(battle, "skill_timer", Opt.Mark.TIMER)
	Opt.toggle(battle, "calm_fx", Opt.Mark.STONE)
	Opt.toggle(battle, "landscape", Opt.Mark.ROTATE).toggled.connect(ScreenMode.apply)
	_speed_row = Opt.row(battle, "battle_speed_x2", Opt.Mark.SPEED)
	_speed = Opt.add_switch(_speed_row, "battle_speed_x2")
	_speed.toggled.connect(func(_value: bool) -> void: refresh_perks())
	if DevReload.enabled:
		var dev := Opt.toggle(_group("settings.dev"), "dev_mode", Opt.Mark.TOOLS)
		dev.toggled.connect(func(_value: bool) -> void: progress_changed.emit())


func _style_identity(member: bool) -> void:
	var art := VipPass.BADGE if member else VipPass.STANDARD
	if _ring.texture == art:
		return
	_ring.texture = art
	_face_mask.position = Vector2(9, 5 if member else 9)
	_crest_margin.visible = member
	_identity.add_theme_constant_override("separation", 26 if member else 16)
	if member:
		_details.add_theme_constant_override("separation", -3)
	else:
		_details.remove_theme_constant_override("separation")
	_name_label.add_theme_font_size_override("font_size", 27 if member else 31)
	_session.add_theme_font_size_override("font_size", 19 if member else 21)


func refresh_perks() -> void:
	var member := VipPass.member()
	_style_identity(member)
	var enabled := Profile.has_perk("speed_x2")
	var fast := bool(Profile.setting("battle_speed_x2"))
	_speed_row.visible = enabled
	_scroll.target = PAGE_HEIGHT + (PERK_HEIGHT if enabled else 0.0)
	_content.custom_minimum_size.y = _scroll.target
	_speed.on = fast
	if _vip == null and member:
		_vip = VipPass.new()
		Opt.decorate(_vip.speed)
		_vip.speed.toggled.connect(_speed.set_on)
		_profile_body.add_child(_vip)
		_profile_body.move_child(_vip,0)
	if _vip != null:
		_vip.refresh(enabled,fast)


func _build_help() -> void:
	var book := Opt.action(T.t("guide.open"), Opt.FIELD, true)
	book.pressed.connect(func() -> void:
		Sfx.play("click")
		close_sheet()
		book_requested.emit())
	_box.add_child(book)
	if Backend.live != null:
		var news := Opt.action(T.t("news.title"), Opt.FIELD, true)
		news.pressed.connect(func() -> void:
			Sfx.play("click")
			close_sheet()
			news_requested.emit())
		_box.add_child(news)
	var out := _line(10)
	for go: Button in [Community.button(Opt.FIELD), Community.site_button(Opt.FIELD)]:
		if go != null:
			out.add_child(go)
	_box.add_child(out)
	var langs := GridContainer.new()
	langs.columns = 2
	langs.add_theme_constant_override("h_separation", 10)
	langs.add_theme_constant_override("v_separation", 8)
	_group("settings.language").add_child(langs)
	for code: String in GameDB.locales():
		var pick := Opt.action(T.t("lang." + code), Opt.FIELD, code == Profile.language())
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.add_theme_font_override("font", UiTheme.font_for(code))
		pick.pressed.connect(_set_language.bind(code))
		langs.add_child(pick)
	var legal := _group("settings.legal")
	var links := GridContainer.new()
	links.columns = Legal.COLUMNS
	links.add_theme_constant_override("h_separation", 10)
	links.add_theme_constant_override("v_separation", 8)
	legal.add_child(links)
	for page: String in Legal.PAGES:
		var link := Opt.action(T.t("legal." + page), Opt.FIELD)
		link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		link.pressed.connect(Legal.open.bind(page))
		links.add_child(link)
	var info := _label(Legal.business_line(), 20)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legal.add_child(info)
	_box.add_child(Opt.ink(version_text(), 21, true))


static func version_text() -> String:
	return T.t("settings.version", [str(ProjectSettings.get_setting_with_override("application/config/version"))])


func _set_language(code: String) -> void:
	if code == Profile.language() or Router.busy:
		return
	Profile.set_setting("language", code)
	language_changed.emit()


func _build_profile() -> void:
	var card := Opt.Plate.new(16)
	_box.add_child(card)
	_identity = _line(16)
	card.add_child(_identity)
	var portrait := Control.new()
	portrait.custom_minimum_size = Vector2(96, 96)
	_identity.add_child(portrait)
	_face_mask = Panel.new()
	_face_mask.add_theme_stylebox_override("panel", UiTheme.box(Color.WHITE, Color.TRANSPARENT, 0, 0, 48))
	_face_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	portrait.add_child(_face_mask)
	_face_mask.size = Vector2(78, 78)
	_avatar = _texture(null)
	_face_mask.add_child(_avatar)
	_avatar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring = VipPass.Nameplate.new()
	ShopSkin.place(portrait, _ring, -10, -10, 106, 106, Rect2())
	_identity.resized.connect(func() -> void: _ring.offset_right = _identity.size.x + 6)
	_details = VBoxContainer.new()
	_details.alignment = BoxContainer.ALIGNMENT_CENTER
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_identity.add_child(_details)
	_name_label = UiTheme.label("", 31, Color("fff5cc"))
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_name_label.clip_text = true
	_details.add_child(_name_label)
	_session = ShopSkin.text("", 21, Color("a4dfef"))
	_details.add_child(_session)
	_stars = UiTheme.label("", 25, UiTheme.GOLD)
	_identity.add_child(_stars)
	_crest_margin = Control.new()
	_crest_margin.custom_minimum_size.x = 14
	_identity.add_child(_crest_margin)
	_profile_body = VBoxContainer.new()
	_profile_body.add_theme_constant_override("separation", 14)
	_box.add_child(_profile_body)
	_box = _profile_body
	var editor := _group("settings.nickname")
	var row := _line(8)
	editor.add_child(row)
	nickname_edit = LineEdit.new()
	nickname_edit.max_length = Profile.NICKNAME_MAX
	nickname_edit.placeholder_text = T.t("profile.default_name")
	nickname_edit.accessibility_name = T.t("settings.nickname")
	nickname_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nickname_edit.custom_minimum_size.y = Opt.FIELD
	nickname_edit.clear_button_enabled = true
	nickname_edit.add_theme_font_size_override("font_size", 26)
	Opt.input(nickname_edit)
	nickname_edit.text_changed.connect(_edited)
	nickname_edit.text_submitted.connect(func(_t: String) -> void: save_nickname())
	row.add_child(nickname_edit)
	_count = Opt.ink("", 21, true)
	_count.custom_minimum_size.x = 60
	row.add_child(_count)
	_undo = Opt.action(T.t("settings.revert"), Opt.FIELD)
	_undo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_undo.custom_minimum_size.x = 130
	_undo.pressed.connect(_restore_name)
	row.add_child(_undo)
	_save = Opt.action(T.t("settings.nickname_save"), Opt.FIELD, true)
	_save.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_save.custom_minimum_size.x = 110
	_save.pressed.connect(save_nickname)
	row.add_child(_save)
	editor.add_child(_label(T.t("settings.name_hint", [T.t("profile.default_name")]), 20))
	var session := _group("settings.session")
	_detail = _label("", 21)
	_detail.custom_minimum_size.y = 58
	session.add_child(_detail)
	_retry = Opt.action(T.t("invite.retry"), Opt.FIELD)
	_retry.pressed.connect(refresh_session)
	session.add_child(_retry)
	if Backend.is_online():
		_manage = Opt.action(T.t("settings.account_manage"), Opt.FIELD, true)
		_manage.pressed.connect(_open_account)
		session.add_child(_manage)
	_danger = _warning_button()
	_danger.size_flags_horizontal = Control.SIZE_SHRINK_END
	_danger.custom_minimum_size.x = 302
	_danger.text = T.t("settings.delete_account") if Backend.is_online() else T.t("settings.reset")
	_danger.pressed.connect(_ask_danger)
	_box.add_child(_danger)
	_restore_name()


func _open_account() -> void:
	if not _dirty and not _waiting:
		_request += 1
		account_requested.emit()


func refresh_session() -> void:
	if not visible or _page != Page.PROFILE:
		return
	_session.show()
	_retry.hide()
	if not Backend.is_online():
		_session_ready = true
		_session.text = T.t("settings.local")
		_detail.text = T.t("settings.local_note")
		return
	_request += 1
	var ticket := _request
	_session_ready = false
	_session.text = T.t("mail.loading")
	_detail.text = ""
	_danger.disabled = true
	Backend.account_info(func(result: Dictionary) -> void:
		if ticket != _request:
			return
		var account: Dictionary = result.get("account", {})
		if not result.get("ok", false) or account.is_empty():
			_session.hide()
			_detail.text = T.t("account.offline")
			_retry.show()
			return
		_session_ready = true
		_session.text = T.t("settings.guest") if account.get("guest", true) else T.t("account.linked_tag")
		_detail.text = AccountSheet.summary(account)
		_danger.disabled = _dirty or _waiting)


func _restore_name() -> void:
	_dirty = false
	nickname_edit.release_focus()
	refresh_nickname()


func refresh_nickname() -> void:
	_name_label.text = Profile.nickname()
	_stars.text = T.t("account.summary.stars", [Profile.total_stars()])
	if not _dirty and not nickname_edit.has_focus():
		nickname_edit.text = str(Profile.data.get("nickname", ""))
	_edited(nickname_edit.text)


func _edited(value: String) -> void:
	_dirty = value.strip_edges() != str(Profile.data.get("nickname", ""))
	_count.text = "%d/%d" % [value.length(), Profile.NICKNAME_MAX]
	_save.disabled = _waiting or not _dirty
	_undo.disabled = _save.disabled
	if _manage != null:
		_manage.disabled = _dirty or _waiting
	_danger.disabled = _waiting or _dirty or (Backend.is_online() and not _session_ready)


func _lock(on: bool) -> void:
	_waiting = on
	nickname_edit.editable = not on
	_close.disabled = on
	_cancel.disabled = on
	_accept.disabled = on
	for tab: Button in _tabs:
		tab.disabled = on
	_edited(nickname_edit.text)


func save_nickname() -> void:
	var wanted := nickname_edit.text.strip_edges().left(Profile.NICKNAME_MAX)
	if _waiting or wanted == str(Profile.data.get("nickname", "")):
		return
	if NicknameRules.banned(wanted):
		_show_error(Backend.ERR_NICKNAME_BANNED)
		return
	nickname_edit.release_focus()
	_lock(true)
	Backend.set_nickname(wanted, func(result: Dictionary) -> void:
		_lock(false)
		if not bool(result["ok"]):
			_show_error(str(result.get("error", "")))
			return
		_restore_name()
		progress_changed.emit()
		notice_requested.emit(T.t("settings.nickname_saved")))


func _show_error(code: String) -> void:
	notice_requested.emit(T.t("settings.save_error") if code == "save_failed" else NetText.error(code))


static func _warning_button() -> Button:
	var button := Opt.action("", 64)
	button.danger = true
	return button


func _build_confirmation(content: VBoxContainer) -> void:
	_confirm = VBoxContainer.new()
	_confirm.custom_minimum_size.y = 338
	_confirm.alignment = BoxContainer.ALIGNMENT_CENTER
	_confirm.add_theme_constant_override("separation", 24)
	content.add_child(_confirm)
	var emblem := Opt.icon(Opt.Mark.STONE, 80)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_confirm.add_child(emblem)
	_warning = _label("", 25, true)
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.custom_minimum_size.y = 90
	_confirm.add_child(_warning)
	var actions := _line()
	_confirm.add_child(actions)
	_cancel = Opt.action(T.t("account.cancel"), 66)
	_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel.pressed.connect(_cancel_confirmation)
	actions.add_child(_cancel)
	_accept = _warning_button()
	_accept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_accept.pressed.connect(_accept_confirmation)
	actions.add_child(_accept)
	_confirm.hide()


func _ask_danger() -> void:
	if _dirty or _waiting or _danger.disabled:
		return
	if Backend.is_online():
		_ask("settings.delete_warn", "settings.delete_account", _erase_account)
	else:
		_ask("settings.reset_warn", "settings.reset", _reset_story)


func _ask(message: String, action: String, callback: Callable) -> void:
	nickname_edit.release_focus()
	_warning.text = T.t(message)
	_accept.text = T.t(action)
	_confirmed = callback
	_profile_body.hide()
	for tab: Button in _tabs:
		tab.disabled = true
	_confirm.show()
	_scroll.reset()


func _cancel_confirmation() -> void:
	_confirmed = Callable()
	_confirm.hide()
	_profile_body.show()
	for tab: Button in _tabs:
		tab.disabled = false
	_scroll.reset()


func _accept_confirmation() -> void:
	if _waiting or not _confirmed.is_valid():
		return
	var callback := _confirmed
	_cancel_confirmation()
	callback.call()


func _erase_account() -> void:
	if not Backend.is_online():
		return
	_lock(true)
	Backend.delete_account(func(result: Dictionary) -> void:
		_lock(false)
		if not bool(result["ok"]):
			_show_error(str(result.get("error", "")))
			return
		Router.goto(Routes.LOBBY, { "notice": T.t("settings.delete_done") }))


func _reset_story() -> void:
	if Backend.is_online():
		return
	Profile.reset_story()
	hide()
	progress_changed.emit()
	notice_requested.emit(T.t("settings.reset_done"))
