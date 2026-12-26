## 실제 로비에서 설정과 계정 창을 조작한다. 계정 조회는 네트워크 없는 고정 응답으로만 검사한다.
extends Node


class PreviewAccount extends LocalBackend:
	var offline := false
	var guest := false

	func account_info(done: Callable) -> void:
		if offline:
			done.call({ "error": Backend.ERR_OFFLINE })
			return
		done.call({ "account": { "guest": guest, "providers": [] if guest else ["google"], "available": ["test"], "transfer_code": false } })




const LANGS := ["ko", "en", "ja", "zh"]
const HEIGHTS := [960, 1280, 1560]
var _screen := SubViewport.new()
var _lobby: Lobby
var _dir := ""
var _prefix := ""
var _issues: Array[String] = []
var _captures := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := "check_" + Time.get_datetime_string_from_system().replace(":", "")
	if not args.is_empty() and args[0].is_valid_filename():
		folder = args[0]
	_dir = "res://evidence/settings/%s/" % folder
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_screen.size = Vector2i(720, HEIGHTS[0])
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://settings_preview.json")
	Profile.unlock_all = true
	Gacha.date_override = "2026-12-17"
	var heights := [1280] if "quick" in args else HEIGHTS
	var languages := ["ko"] if "quick" in args else LANGS
	for lang: String in languages:
		for height: int in heights:
			_screen.size.y = height
			_prefix = "%s_%d_" % [lang, height]
			if "vip" in args:
				await _membership(lang, height, "motion" in args)
			else:
				await _scenario(lang)
	if "vip" in args:
		var per_view := 212 if "motion" in args else 3
		_expect(_captures == languages.size() * heights.size() * per_view, "incomplete VIP captures")
	Gacha.date_override = ""
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	var summary := { "languages": languages, "heights": heights, "captures": _captures, "issues": _issues }
	var file := FileAccess.open(_dir + "summary.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(summary, "\t"))
	file.close()
	print("settings: ", ProjectSettings.globalize_path(_dir), " ", summary)
	get_tree().quit(0 if _issues.is_empty() else 1)


func _membership(lang: String, height: int, motion: bool) -> void:
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language",lang)
	Profile.select_class("priest")
	Profile.data.nickname = "하늘빛수호기사단" if lang == "ko" else "WWWWWWWW"
	Profile.data.wallet = {"coins":1234567,"gems":9830}
	_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	_lobby.enter({})
	_screen.add_child(_lobby)
	_lobby._attendance.hide()
	_lobby.consent.hide()
	await _settle()
	var sheet := _lobby._settings
	var tag := _lobby._vip_tag
	_expect(not tag.visible and not sheet._speed_row.visible,"unowned")
	await _home_shot("before")
	_lobby.select_tab("gacha",false)
	var shop := _lobby._shop_page
	shop.show_section("packages")
	var item := "all_in_one" if height==960 else "vip"
	shop.ask_purchase(item)
	_expect(shop.confirm_open() and not tag.visible,"unpaid")
	if motion:
		await _settle()
		await _film(0, 18)
	_expect(shop.confirm_purchase() and Profile.bought(item)==1,"local purchase")
	_expect(tag.visible and sheet._vip != null,"instant")
	if motion:
		await _film(18, 58)
		_tap(tag)
		await _film(76, 63)
		_expect(sheet.visible and sheet._vip.is_visible_in_tree(), "direct from shop")
		_tap(sheet._vip.speed)
		await _film(139, 25)
		_tap(sheet._vip.speed)
		await _film(164, 24)
		_tap(sheet.close_button)
		await _film(188, 23)
		_lobby.queue_free()
		await get_tree().process_frame
		return
	_lobby._notice.hide()
	_lobby.select_tab("battle",false)
	await _settle()
	if "plaque" in OS.get_cmdline_user_args():
		await _inspect_plaque()
	await _home_shot("member")
	var name_box := _lobby._progress_label.get_global_rect()
	_expect(tag.global_position.x + tag.size.y <= name_box.position.x + 1., "portrait overlap")
	_expect(name_box.end.x <= tag.get_global_rect().end.x - 20., "ruby overlap")
	_expect(tag.get_global_rect().end.x <= _lobby._coin_label.global_position.x, "currency overlap")
	var label := _lobby._progress_label
	var ink := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size"))
	_expect(ink.x <= name_box.size.x + 1., "name clipped")
	_expect(tag.get_global_rect().end.y<_lobby._page_host.global_position.y,"outside bar")
	var portrait_x := (tag.size.y - tag.size.x) * 0.5
	_tap(tag, Vector2(portrait_x, 36) if height == 960 else Vector2(portrait_x, -36) if height == 1560 else Vector2.ZERO)
	await _settle()
	_expect(sheet.visible and sheet._page==SettingsSheet.Page.PROFILE,"open benefits")
	if sheet._vip != null:
		var panel := sheet._vip
		_expect(sheet._ring.texture == tag.texture and not _lobby._portrait_ring.visible, "same VIP frame")
		await _capture("benefits")
		_expect(sheet._ring.get_global_rect().encloses(sheet._name_label.get_global_rect()), "account name")
		_expect(sheet._ring.get_global_rect().end.x - sheet._stars.get_global_rect().end.x >= 32., "account ruby")
		_expect(panel.is_visible_in_tree() and sheet.scroll.get_global_rect().encloses(panel.get_global_rect()),"benefits in view")
		for line: Label in panel.find_children("*","Label",true,false):
			if line.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var text_width := line.get_theme_font("font").get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,line.get_theme_font_size("font_size")).x
				_expect(text_width<=line.size.x+1,"text "+line.text)
		_tap(panel.speed)
		await _settle()
		_expect(not sheet._speed.on and not panel.speed.on and Battle.speed_scale()==1.,"vip speed off")
		_tap(sheet._tabs[SettingsSheet.Page.GAME])
		await _settle()
		sheet.scroll.ensure_control_visible(sheet._speed)
		await _settle()
		_tap(sheet._speed)
		_expect(sheet._speed.on and panel.speed.on and Battle.speed_scale()>1.,"game speed on")
		_tap(sheet._tabs[SettingsSheet.Page.PROFILE])
		await _settle()
		if height == 1280:
			_tap(panel.speed)
			await _settle()
			_lobby.queue_free()
			await get_tree().process_frame
			_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
			_lobby.enter({})
			_screen.add_child(_lobby)
			_lobby._attendance.hide()
			_lobby.consent.hide()
			await _settle()
			sheet = _lobby._settings
			tag = _lobby._vip_tag
			panel = sheet._vip
			_expect(tag.is_visible_in_tree() and panel != null, "return to lobby")
			_tap(_lobby._profile_button)
			await _settle()
			_expect(panel != null and panel.is_visible_in_tree() and not panel.speed.on and not sheet._speed.on and Battle.speed_scale() == 1., "speed on return")
		Profile.data.shop = Profile.DEFAULTS.shop.duplicate(true)
		Profile.server_state_applied.emit()
		_expect(not tag.visible and panel != null and not panel.visible and not sheet._speed_row.visible,"account changed")
		_expect(sheet._ring.texture == _lobby._portrait_ring.texture and _lobby._portrait_ring.visible, "restore standard frame")
	_lobby.queue_free()
	await get_tree().process_frame


func _inspect_plaque() -> void:
	var label := _lobby._progress_label
	var tag := _lobby._vip_tag
	var saved := Profile.nickname()
	await get_tree().create_timer(1.25).timeout
	for entry: String in ["루", "마법사", "WWWWWWWW", saved]:
		Profile.data.nickname = entry
		_lobby._refresh_name()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		_expect(width + 1. <= label.size.x, "name width " + entry)
		var image := _screen.get_texture().get_image().get_region(Rect2i(0, 0, 720, 92))
		_expect(image.save_png(_dir + _prefix + "name_" + entry + ".png") == OK, "name snapshot")
	var clasp := Vector2(tag.size.x * 0.5 - 11., 0.)
	_press(tag, true, clasp)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_expect(_lobby._profile_button.button_pressed, "pressed ruby")
	var header := _screen.get_texture().get_image().get_region(Rect2i(0, 0, 720, 92))
	_expect(header.save_png(_dir + _prefix + "pressed.png") == OK, "pressed snapshot")
	_press(tag, false, clasp)
	await _settle()
	_expect(_lobby._settings.visible, "ruby opens profile")
	_tap(_lobby._settings.close_button)
	await _settle()


func _film(first: int, count: int) -> void:
	for n: int in count:
		await RenderingServer.frame_post_draw
		var path := _dir + "take_%04d.png" % (n + first)
		_expect(_screen.get_texture().get_image().save_png(path) == OK, "video")
		_captures += 1
		await RenderingServer.frame_post_draw


func _home_shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	_expect(_screen.get_texture().get_image().save_png(_dir+_prefix+label+".png")==OK,"home shot")
	_captures += 1


func _scenario(lang: String) -> void:
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language", lang)
	var unlock := str(GameDB.bal("boss.unlock_stage", ""))
	var stars := {}
	for id: String in GameDB.stage_ids():
		if id == unlock:
			break
		stars[id] = 3
	Profile.data.story = { "stars": stars, "stage": unlock }
	_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	_lobby.enter({})
	_screen.add_child(_lobby)
	await _settle()
	var sheet := _lobby._settings
	for b: Button in _lobby.find_children("*", "Button", true, false):
		if b.accessibility_name == T.t("top.settings"):
			_tap(b)
			break
	await _settle()
	_expect(sheet.visible and sheet._page == SettingsSheet.Page.GAME, "gear")
	await _capture("game")
	for button: Button in sheet.find_children("*", "Button", true, false):
		if button.accessibility_name == "60" and button.is_visible_in_tree():
			_tap(button)
			break
	_expect(Profile.setting("fps") == "60", "fps")
	for item: Control in sheet.find_children("*", "Control", true, false):
		if item is ToggleSwitch and item.accessibility_name == T.t("settings.vibration"):
			_tap(item)
			break
	_expect(not Profile.setting("vibration"), "vibration")
	await _capture("custom")
	_tap(sheet._tabs[2])
	await _capture("coupon")
	var coupon := sheet.coupon
	_expect(coupon.code_edit.is_visible_in_tree(), "coupon tab")
	coupon._paste("  5min-heroes ")
	_expect(coupon.code_edit.text == "5MIN-HEROES" and coupon.status.text.replace("\u2060", "") == T.t("coupon.offline") and coupon.redeem_button.disabled, "paste")
	await _capture("pending")
	coupon._paste("not a code!")
	_expect(coupon.status.text.replace("\u2060", "") == T.t("coupon.format") and coupon.code_edit.text == "5MIN-HEROES", "invalid paste")
	coupon.code_edit.text = "5MIN!HEROES"
	coupon.code_edit.text_changed.emit(coupon.code_edit.text)
	await _capture("invalid")
	_tap(sheet._tabs[3])
	await _capture("help")
	_tap(sheet.close_button)
	_expect(not sheet.visible and coupon.code_edit.text.is_empty(), "close")
	_tap(_lobby._profile_button)
	await _settle()
	_expect(sheet.visible and sheet._page == SettingsSheet.Page.PROFILE, "profile")
	await _capture("profile")
	sheet.nickname_edit.text = "Solaria"
	sheet.nickname_edit.text_changed.emit(sheet.nickname_edit.text)
	_tap(sheet._tabs[0])
	await _capture("discard")
	_expect(sheet._confirm.visible, "discard")
	_tap(sheet._cancel)
	await _capture("edit")
	_tap(sheet._save)
	_expect(Profile.nickname() == "Solaria" and _lobby._progress_label.text == "Solaria", "save")
	await _capture("saved")
	sheet.scroll.scroll_vertical = 1000
	await _settle()
	_tap(sheet._danger)
	await _capture("confirm")
	_expect(sheet._confirm.visible, "reset")
	_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_expect(sheet.visible and not sheet._confirm.visible and Profile.total_stars() > 0, "cancel")
	_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_expect(not sheet.visible, "back")
	var preview := PreviewAccount.new()
	Backend._impl = preview
	Backend._mode = Backend.MODE_HTTP
	var online := SettingsSheet.new()
	online.visible = false
	online.z_index = _lobby._settings.z_index - 1
	_lobby.add_child(online)
	online.account_requested.connect(_lobby.open_account)
	online.open_nickname()
	await _settle()
	await _capture("linked", online)
	preview.offline = true
	online.refresh_session()
	_expect(online._retry.visible and online._danger.disabled, "offline")
	await _capture("offline", online)
	preview.offline = false
	preview.guest = true
	online._retry.pressed.emit()
	_expect(online._session.text == T.t("settings.guest"), "retry")
	online._manage.pressed.emit()
	await _settle()
	var account := _lobby._account
	await _capture("guest", account)
	_expect(account.visible and account.status_text() == T.t("account.guest"), "guest")
	account.show_conflict({ "guest": true, "can_merge": true,
			"mine": { "nickname": "Solaria", "stars": 27, "heroes": 4, "gems": 330, "last_seen": "2026-12-17" },
			"other": { "nickname": "Aria", "stars": 53, "heroes": 9, "gems": 1120, "last_seen": "2026-12-10" } })
	await _settle()
	await _capture("conflict", account)
	_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_expect(account.visible and account.conflict.is_empty(), "conflict cancel")
	_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_expect(not account.visible, "account close")
	Backend.use_mode(Backend.MODE_LOCAL)
	_lobby.queue_free()
	await get_tree().process_frame


func _press(button: Control, down: bool, offset := Vector2.ZERO) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center() + offset
	event.global_position = event.position
	event.pressed = down
	_screen.push_input(event, true)


func _tap(button: Control, offset := Vector2.ZERO) -> void:
	_press(button, true, offset)
	_press(button, false, offset)


func _settle() -> void:
	await get_tree().create_timer(0.26).timeout
	for i: int in 4:
		await get_tree().process_frame


func _expect(ok: bool, where: String) -> void:
	if not ok:
		_issues.append(_prefix + where)


func _capture(label: String, current: Control = null) -> void:
	for i: int in 24:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var sheet: Control = current if current != null else _lobby._settings
	var frame: Control = (sheet as SettingsSheet).scroll if sheet is SettingsSheet else sheet.get_meta("side_frame")
	var canvas := Rect2(Vector2.ZERO, _screen.size)
	_expect(sheet.visible and canvas.grow(1).encloses(frame.get_global_rect()), label + " frame")
	for scroll: ScrollContainer in sheet.find_children("*", "ScrollContainer", true, false):
		_expect(scroll.get_child(0).size.x <= scroll.size.x + 1, label + " scroll width")
	for b: Button in sheet.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			_expect(b.size.y >= 50 and b.global_position.x >= 0 and b.global_position.x + b.size.x <= 720, label + " button " + b.text)
	_expect(_screen.get_texture().get_image().save_png(_dir + _prefix + label + ".png") == OK, label + " save")
	_captures += 1
