## 로비 바로 가기와 보상 수령 전후를 4개 언어로 촬영한다. 초대 · 서버 순위는 예시 응답을 쓴다.
## godot --path . res://tools/verify/side_shots.tscn [-- 폴더이름]
extends Node

const LANGS: Array[String] = ["ko", "en", "ja", "zh"]
const SIZES := [1280, 960, 1560]

var _dir := ""
var _screen := SubViewport.new()
var _lobby: Lobby
var _issues: Array[String] = []
var _count := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := Time.get_datetime_string_from_system().replace(":", "")
	if not args.is_empty() and args[0].is_valid_filename():
		folder = args[0]
	_dir = "res://evidence/side/%s/" % folder
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_screen.size = Vector2i(720, SIZES[0])
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.unlock_all = true
	Profile.open("user://side_preview.json")
	Gacha.date_override = "2026-12-14"
	for code: String in LANGS:
		Profile.data = Profile.DEFAULTS.duplicate(true)
		Profile.set_setting("language", code)
		Profile.data["attendance"] = { "count": 6, "last_day": "" }
		Profile.daily_bump("pull", 3)
		Profile.daily_bump("battle", 1)
		Profile.daily_bump("kills", 120)
		Profile.daily_bump("win", 5)
		Profile.ensure_welcome_mail()
		Profile.add_local_mail("admin", { "ko": "점검 보상 안내", "en": "Maintenance reward", "ja": "メンテナンス報酬", "zh": "维护补偿" },
				{ "ko": "점검 동안 기다려 주셔서 고마워요.", "en": "Thanks for waiting during maintenance!", "ja": "メンテナンス中お待ちいただきありがとうございます。", "zh": "感谢您在维护期间的耐心等待！" },
				{ "gems": 300, "tickets": "weapon:2" })
		_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
		var lobby := _lobby
		lobby.enter({})
		_screen.add_child(lobby)
		await _views(code, "home")
		lobby.open_attendance()
		await _views(code, "attendance")
		(lobby._attendance._cells.back() as Button).pressed.emit()
		await _shot(code, "attendance_done")
		_close(lobby._attendance)
		lobby.open_daily()
		await _views(code, "daily")
		lobby._daily.claim_all_button.pressed.emit()
		await _shot(code, "daily_claimed")
		_close(lobby._daily)
		lobby.open_events("frost_trial")
		await _views(code, "event_missions")
		lobby._events.select("season:frost")
		await _views(code, "event_season")
		lobby._events.select("newyear_trial")
		await _shot(code, "event_preview")
		lobby._events.select("winter_login")
		await _views(code, "event_login")
		lobby._events.login_button.pressed.emit()
		await _shot(code, "event_done")
		_close(lobby._events)
		lobby.open_mail()
		await _views(code, "mail")
		lobby._mail.claim_all_button.pressed.emit()
		await _shot(code, "mail_claimed")
		_close(lobby._mail)
		lobby.open_invite()
		await _shot(code, "invite_offline")
		lobby._invite._fill({ "code": "K7M2QH9X", "friends": 3, "list": [{ "nickname": "Dawnstar" }, { "nickname": "Clover" }, { "nickname": "Maple" }], "redeemed": false, "can_redeem": true, "max_friends": 50,
				"milestones": GameDB.bal("invite.milestones", []), "invitee": GameDB.bal("invite.invitee", {}), "inviter": GameDB.bal("invite.inviter", {}) })
		await _views(code, "invite")
		_close(lobby._invite)
		lobby.start_endless()
		await _shot(code, "locked")
		lobby._notice_t = 0.001
		var stars := {}
		for stage: String in GameDB.stage_ids().slice(0, 9):
			stars[stage] = 3
		Profile.data["story"] = { "stars": stars, "stage": "" }
		Profile.data["stats"] = { "plays": 24, "wins": 18, "total_kills": 5932, "best_sec": 300 }
		lobby._ranking.open()
		var names := ["Maple", "Rhea", "Clover", Profile.nickname(), "Ravi", "Pine", "Rin", "Berry", "Dawnstar", "Leona"]
		var top := []
		for i: int in 10:
			top.append({ "rank": i + 1, "nickname": names[i], "score": 30 - i, "me": i == 3 })
		lobby._ranking._show_board({ "ok": true, "top": top, "me": top[3] })
		await _views(code, "ranking")
		_close(lobby._ranking)
		lobby.queue_free()
		await get_tree().process_frame
	Gacha.date_override = ""
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	var summary := { "captures": _count, "issues": _issues, "languages": LANGS, "heights": SIZES }
	var file := FileAccess.open(_dir + "summary.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(summary, "\t"))
	file.close()
	print("side: ", ProjectSettings.globalize_path(_dir), " ", summary)
	get_tree().quit(0 if _issues.is_empty() else 1)


func _close(sheet: Control) -> void:
	(sheet.get_meta("side_close") as Button).pressed.emit()
	_lobby._notice_t = 0.001


func _views(code: String, label: String) -> void:
	await _shot(code, label)
	for height: int in SIZES.slice(1):
		_screen.size.y = height
		await _shot(code, label + "_" + str(height), false)
	_screen.size.y = SIZES[0]
	for i: int in 4:
		await get_tree().process_frame
	var map := _lobby._battle_page.stage_map
	map.scroll.scroll_vertical = int(map.follow_target())


func _shot(code: String, label: String, animate := true) -> void:
	if animate:
		await get_tree().create_timer(0.32).timeout
	if label.ends_with("_claimed") or label.ends_with("_done"):
		await get_tree().create_timer(0.95).timeout
	for i: int in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var id := "%s_%s" % [code, label]
	var canvas := Rect2(Vector2.ZERO, _screen.size)
	var page := _lobby._battle_page
	if not _lobby.overlay_open():
		var host := _lobby._page_host.get_global_rect()
		_inside(id, host, page.start_button)
		for b: Button in page.side_buttons.values():
			_inside(id, host, b)
			if b.size.y < 72:
				_issues.append(id + " button < 72")
	for sheet: Control in [_lobby._attendance, _lobby._daily, _lobby._events, _lobby._mail, _lobby._invite, _lobby._ranking]:
		if not sheet.visible:
			continue
		var frame: Control = sheet.get_meta("side_frame")
		_inside(id, canvas, frame)
		_inside(id, frame.get_global_rect(), sheet.get_meta("side_close"))
		if frame.receipt.visible:
			_inside(id + " receipt", frame.caption.get_global_rect(), frame.receipt)
			if frame.receipt.get_visible_line_count() < frame.receipt.get_line_count():
				_issues.append(id + " receipt clipped")
		for banner: EventBanner in sheet.find_children("*", "EventBanner", true, false):
			if banner.is_visible_in_tree() and banner._title.get_rect().intersects(banner._period.get_rect()):
				_issues.append(id + " banner")
		for scroll: ScrollContainer in sheet.find_children("*", "ScrollContainer", true, false):
			if scroll.is_visible_in_tree() and scroll.get_child(0).size.x > scroll.size.x + 1:
				_issues.append(id + " scroll width")
			if scroll.is_visible_in_tree() and scroll.size.y < 88:
				_issues.append(id + " list collapsed")
	if _screen.get_texture().get_image().save_png(_dir + id + ".png") != OK:
		_issues.append(id + " save")
	_count += 1


func _inside(id: String, area: Rect2, control: Control) -> void:
	if not area.grow(1).encloses(control.get_global_rect()):
		_issues.append("%s %s %s" % [id, control.name, control.get_global_rect()])
