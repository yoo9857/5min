## 로비 창들(출석 · 일일 미션 · 이벤트 · 우편함 · 친구 초대 · 상점 · 랭킹 · 처음 동의 · 설정 · 구매 확인 · 계정)을 네 언어로 찍는다 → evidence/sheets_<시각>/<언어>_<창>.png
## 계정 창 · 서버 모드의 설정 / 동의 창은 http 처리기(닿지 않는 주소)로 열고 계정 내용은 채워 넣어 찍는다 (게스트 · 연결됨 + 방금 만든 인계 코드 · 고르기).
## 글이 긴 언어(영어 · 일본어)에서 칸을 넘치거나 잘리는지 본다. 세이브는 따로 (user://verify_sheets.json).
extends Node

const LANGS: Array[String] = ["ko", "en", "ja", "zh"]
const OFFLINE_URL := "http://127.0.0.1:9"
const SESSION := "user://verify_sheets_session.json"

var _dir := ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_dir = "res://evidence/sheets_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.unlock_all = true
	Profile.open("user://verify_sheets.json")
	Gacha.date_override = "2026-12-14"
	for code: String in LANGS:
		Profile.data = Profile.DEFAULTS.duplicate(true)
		Profile.set_setting("language", code)
		Profile.data["attendance"] = { "count": 2, "last_day": "" }
		Profile.daily_bump("pull", 3)
		Profile.daily_bump("battle", 1)
		Profile.daily_bump("kills", 120)
		Profile.daily_bump("win", 5)
		Profile.ensure_welcome_mail()
		Profile.add_local_mail("admin", { "ko": "점검 보상 안내", "en": "Maintenance reward", "ja": "メンテナンス報酬", "zh": "维护补偿" },
				{ "ko": "점검 동안 기다려 주셔서 고마워요.", "en": "Thanks for waiting during maintenance!", "ja": "メンテナンス中お待ちいただきありがとうございます。", "zh": "感谢您在维护期间的耐心等待！" },
				{ "gems": 300, "tickets": "weapon:2" })
		var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
		lobby.enter({})
		add_child(lobby)
		await _wait(0.4)
		lobby.open_attendance()
		await _shot(code, "attendance")
		lobby._attendance.visible = false
		lobby.open_daily()
		await _shot(code, "daily")
		lobby._daily.visible = false
		lobby.open_events("frost_trial")
		await _shot(code, "event_missions")
		lobby._events.select("winter_login")
		await _shot(code, "event_login")
		lobby._events.visible = false
		lobby.open_mail()
		await _shot(code, "mail")
		lobby._mail.visible = false
		lobby.open_invite()
		lobby._invite._fill({ "code": "K7M2QH9X", "friends": 3, "list": [{ "nickname": "Dawnstar" }], "redeemed": false, "can_redeem": true, "max_friends": 50,
				"milestones": GameDB.bal("invite.milestones", []), "invitee": GameDB.bal("invite.invitee", {}), "inviter": GameDB.bal("invite.inviter", {}) })
		await _shot(code, "invite")
		lobby._invite.visible = false
		lobby.select_tab("gacha", false)
		for section: String in ["special", "packages", "currency"]:
			lobby._shop_page.show_section(section)
			await _shot(code, "shop_" + section)
		lobby.select_tab("battle", false)
		lobby._ranking.open()
		await _shot(code, "ranking")
		lobby._ranking.visible = false
		lobby.consent.visible = true
		await _shot(code, "consent")
		lobby.consent.visible = false
		lobby._settings.visible = true
		await _shot(code, "settings")
		lobby._settings.visible = false
		lobby.select_tab("gacha", false)
		lobby._shop_page.show_section("packages")
		lobby._shop_page.ask_purchase("starter")
		await _shot(code, "shop_confirm")
		lobby._shop_page._cancel()
		lobby.queue_free()
		await _wait(0.1)
		await _account_shots(code)
	# 개발자 묶음까지 있는 설정 창 (dev_run 실행) — 가장 긴 설정 창도 [닫기]가 화면 안에
	Profile.set_setting("language", "ko")
	DevReload.enabled = true
	var dev: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	dev.enter({})
	add_child(dev)
	await _wait(0.4)
	dev.consent.visible = false
	dev._attendance.visible = false
	dev._settings.visible = true
	await _shot("ko", "settings_dev")
	dev.queue_free()
	DevReload.enabled = false
	Gacha.date_override = ""
	print("sheets: ", ProjectSettings.globalize_path(_dir))
	get_tree().quit(0)


## 서버 모드의 창들: 설정 창의 [계정 연결] 줄 · 동의 창의 [이전 계정 불러오기] · 계정 창 세 가지 모습
func _account_shots(code: String) -> void:
	Backend.use_mode(Backend.MODE_HTTP, OFFLINE_URL, SESSION)
	SignIn.test_subject = "verify"
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await _wait(0.4)
	lobby.consent.visible = true
	await _shot(code, "consent_online")
	lobby.consent.tick_all(true)
	await _shot(code, "consent_ticked")
	lobby.consent.visible = false
	lobby._settings.visible = true
	await _shot(code, "settings_online")
	lobby._settings.visible = false
	var sheet: AccountSheet = lobby._account
	lobby.open_account()
	sheet._fill({ "guest": true, "providers": [], "transfer_code": false, "available": ["test"], "merge_ready_at": "" })
	await _shot(code, "account_guest")
	sheet.shown_code = "K7QX-M2PA-9HTD-R4WZ"
	sheet._fill({ "guest": false, "providers": ["test"], "transfer_code": true, "available": ["test"], "merge_ready_at": "" })
	await _shot(code, "account_linked")
	sheet.show_conflict({ "ticket": "t", "via": "test", "guest": true, "can_merge": true, "must_merge": false, "merge_ready_at": "",
			"mine": { "nickname": "", "stars": 6, "heroes": 2, "gems": 120, "last_seen": "2026-12-16", "paid": false },
			"other": { "nickname": "Dawnstar", "stars": 41, "heroes": 9, "gems": 2350, "last_seen": "2026-12-01", "paid": true } })
	await _shot(code, "account_choose")
	sheet.close_sheet()
	lobby.queue_free()
	await _wait(0.1)
	SignIn.test_subject = ""
	Backend.use_mode(Backend.MODE_LOCAL)


func _shot(code: String, label: String) -> void:
	await _wait(0.35)
	get_viewport().get_texture().get_image().save_png(_dir + "%s_%s.png" % [code, label])


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
