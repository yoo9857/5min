## 이야기 화면 실행 검증: 로비 [전투] 탭을 진행 단계마다 찍고, 스테이지 결과 화면도 찍는다. 화면이 필요하므로 --headless 없이:
##   godot --path . res://tools/verify/story_shots.tscn
## 결과: evidence/story_<날짜_시각>/ (new · mid · locked_stage · chapter_locked · all_clear · result .png, summary.json)
extends Node

var _dir := ""
var _errors_before := 0
var _shots: Array[String] = []
var _problems: Array[String] = []


func _ready() -> void:
	Profile.unlock_all = true
	_dir = "res://evidence/story_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_errors_before = GameLog.error_count
	Profile.open("user://verify_story.json")
	Profile.data["story"] = { "stars": {}, "stage": "" }
	Profile.data["paid"] = []
	var ids := GameDB.stage_ids()
	var lobby := await _lobby({})
	var page: BattlePage = lobby._battle_page
	_expect(page.stage_id == ids[0] and not page.start_button.disabled, "처음에는 첫 스테이지가 골라져 있고 출전할 수 있다")
	await _shot("new")
	page.select_stage(ids[5])
	_expect(page.stage_id == ids[0], "닫힌 스테이지는 골라지지 않는다")
	lobby.queue_free()
	Profile.record_stage(ids[0], true, 3)
	Profile.record_stage(ids[1], true, 3)
	Profile.record_stage(ids[2], true, 2)
	Profile.record_stage(ids[3], true, 2)
	lobby = await _lobby({ "cleared": ids[3] })
	page = lobby._battle_page
	_expect(page.stage_id == ids[4], "네 스테이지를 깨면 다섯째가 골라진다 (지금 %s)" % page.stage_id)
	_expect(page.stage_map.is_celebrating(), "깨고 돌아오면 지도 연출이 시작된다")
	await _wait(0.1)
	await _shot("cele_stamp")
	await _wait(0.75)
	await _shot("cele_walk")
	await _wait(2.6)
	_expect(not page.stage_map.is_celebrating(), "연출은 스스로 끝난다")
	await _shot("mid")
	page._story_button.pressed.emit()
	await _shot("story")
	page._story_button.pressed.emit()
	(page._track._buttons[0] as Button).pressed.emit()
	_expect(Profile.chest_claimed(page.chapter_id, 0), "별 10개면 첫 상자를 받을 수 있다")
	await _shot("chest")
	page.select_stage(ids[0])
	_expect(page.stage_id == ids[0], "깬 스테이지는 다시 고를 수 있다")
	await _shot("replay_pick")
	page._step_chapter(1)
	_expect(page.start_button.disabled, "닫힌 챕터에서는 출전할 수 없다")
	await _shot("chapter_locked")
	lobby.queue_free()
	for id: String in ids:
		Profile.record_stage(id, true, 3)
	lobby = await _lobby({})
	await _shot("all_clear")
	lobby._settings.visible = true
	await _shot("settings")
	lobby._settings.visible = false
	lobby.queue_free()
	Profile.set_setting("language", "en")
	lobby = await _lobby({})
	await _shot("english")
	(lobby._battle_page as BattlePage)._story_button.pressed.emit()
	await _shot("english_plot")
	(lobby._battle_page as BattlePage)._story_button.pressed.emit()
	(lobby._battle_page as BattlePage)._step_chapter(1)
	await _shot("english_locked")
	(lobby._battle_page as BattlePage)._step_chapter(-1)
	lobby._settings.visible = true
	await _shot("settings_english")
	lobby._settings.visible = false
	for code: String in ["ja", "zh"]:
		lobby.queue_free()
		Profile.set_setting("language", code)
		lobby = await _lobby({})
		await _shot("lang_" + code)
		(lobby._battle_page as BattlePage)._story_button.pressed.emit()
		await _shot("lang_%s_plot" % code)
		lobby._settings.visible = true
		await _shot("lang_%s_settings" % code)
		lobby._settings.visible = false
	Profile.set_setting("language", "ko")
	lobby.queue_free()
	lobby = await _lobby({})
	for tab: String in ["character", "tower", "weapon"]:
		lobby.select_tab(tab, false)
		await _shot("tab_" + tab)
	(lobby._character_page as CharacterPage).view("knight")
	lobby.select_tab("character", false)
	await _shot("tab_character_new_hero")
	(lobby._weapon_page as WeaponPage).view("judgement")
	lobby.select_tab("weapon", false)
	await _shot("tab_weapon_new_hero")
	(lobby._battle_page.side_buttons["ranking"] as Button).pressed.emit()
	await _shot("ranking_story")
	lobby._ranking.show_mode("endless")
	await _shot("ranking_endless")
	lobby._ranking.visible = false
	lobby.select_tab("battle", false)
	Profile.data["attendance"] = { "count": 2, "last_day": "" }
	lobby.open_attendance()
	await _shot("attendance")
	lobby._attendance.claim()
	await _shot("attendance_claimed")
	lobby._attendance.visible = false
	Profile.daily_bump("pull", 3)
	Profile.daily_bump("battle", 1)
	Profile.daily_bump("kills", 120)
	lobby.open_daily()
	await _shot("daily")
	lobby._daily.claim("pulls")
	lobby._daily.claim("attend")
	await _shot("daily_claimed")
	lobby._daily.visible = false
	Gacha.date_override = "2026-12-14"
	Profile.data["events"] = {}
	Profile.daily_bump("win", 5)
	Profile.daily_bump("pull", 6)
	lobby.open_events()
	await _shot("event_missions")
	lobby._events.select("winter_login")
	await _shot("event_login")
	lobby._events.select("season:frost")
	await _shot("event_season")
	lobby._events.select("newyear_trial")
	await _shot("event_soon")
	lobby._events.visible = false
	Gacha.date_override = ""
	Profile.data["mail"] = { "items": [], "next_id": 1, "welcomed": false }
	Profile.ensure_welcome_mail()
	Profile.add_local_mail("admin", { "ko": "점검 보상 안내", "en": "Maintenance reward" }, { "ko": "점검 동안 기다려 주셔서 고마워요. 작은 보상을 드려요!", "en": "Thanks for waiting during maintenance!" },
			{ "gems": 300, "tickets": "weapon:2" })
	Profile.add_local_mail("notice", { "ko": "서리 축제 시작!" }, { "ko": "축제 기간 동안 미션 이벤트와 출석 이벤트가 열려요." }, { "coins": 3000 })
	lobby.open_mail()
	await _shot("mail")
	lobby._mail.visible = false
	lobby.open_invite()
	await _shot("invite_offline")
	lobby._invite._fill({ "code": "K7M2QH9X", "friends": 3, "list": [{ "nickname": "새벽별" }, { "nickname": "꼬마기사" }, { "nickname": "불꽃손" }], "redeemed": false,
			"can_redeem": true, "max_friends": 50, "milestones": [{ "friends": 1, "coins": 10000, "sent": true }, { "friends": 3, "gems": 300, "sent": true },
			{ "friends": 5, "tickets": "character:3", "sent": false }, { "friends": 10, "gems": 1000, "tickets": "weapon:5", "sent": false }],
			"invitee": GameDB.bal("invite.invitee", {}), "inviter": GameDB.bal("invite.inviter", {}) })
	await _shot("invite")
	lobby._invite.visible = false
	lobby.select_tab("gacha", false)
	await _shot("shop_gacha")
	lobby._shop_page.show_section("packages")
	await _shot("shop_packages")
	lobby._shop_page.show_section("special")
	await _shot("shop_special")
	lobby._shop_page.show_section("currency")
	await _shot("shop_currency")
	lobby._shop_page.show_section("packages")
	var shop_scroll := lobby._shop_page.buy_buttons["all_in_one"] as Button
	(lobby._shop_page.buy_buttons["vip"] as Button).pressed.emit()
	await _shot("shop_confirm")
	lobby._shop_page._confirm.visible = false
	shop_scroll.grab_focus.call_deferred()
	lobby.queue_free()
	Profile.data["story"] = { "stars": {}, "stage": "" }
	Profile.data["paid"] = []
	Profile.save_now()
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman", "stage_id": ids[0] })
	add_child(battle)
	await _wait(0.6)
	battle.elapsed = battle.duration
	battle._circle.set_charge(1.0)
	Events.time_changed.emit(0.0, battle.duration)
	battle._end(true, T.t("battle.stone_ready"))
	for i: int in 40:
		if not battle._hud.is_modal_open():
			await _wait(0.1)
	await _wait(1.6)
	_expect(battle._hud.is_modal_open(), "귀환길이 열린 뒤 이야기 결과 표시")
	await _shot("result")
	get_tree().paused = false
	battle.queue_free()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	var result := { "shots": _shots, "problems": _problems, "errors_logged": GameLog.error_count - _errors_before }
	JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "이야기 화면 증거 저장: %s  %s" % [ProjectSettings.globalize_path(_dir), JSON.stringify(result)])
	get_tree().quit(0 if result["errors_logged"] == 0 and _problems.is_empty() else 1)


func _lobby(params: Dictionary) -> Node:
	var lobby: Node = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter(params)
	add_child(lobby)
	await _wait(0.4)
	return lobby


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_problems.append(what)
		GameLog.error("Verify", "기대와 다름: " + what)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(label: String) -> void:
	await _wait(0.35)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		GameLog.error("Verify", "스크린샷 실패 (--headless 로 실행했나요?)")
		return
	img.save_png(_dir + "%s.png" % label)
	_shots.append(label)
