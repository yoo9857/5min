## 결과 화면 보상 · 광고 보상 배수 증거 (docs/ADS.md): 실제 전투 화면 위 결과 창을 언어 4개로 찍는다. 화면이 필요하므로 --headless 없이:
##   godot --path . res://tools/verify/reward_shots.tscn [-- quick]   (quick = 한국어만)
## -- quick movie 와 --fixed-fps 60 --write-movie 를 함께 지정하면 정산 연출을 별도 녹화한다.
## 장면: 숫자가 올라가는 중 · 2배 단추 · 가짜 광고(세는 중 · 다 봄) · 받은 뒤 2배 · 패배 잭팟 단추 · 잭팟 받은 뒤 · 중간에 닫음 안내 · VIP · 긴 밤 · 기록 거절(보상 없음) · 끊겨서 대기.
## 글자 넘침(한 줄 글이 칸보다 김 · 단추 글이 단추보다 김 · 창이 화면 밖)을 검사해 summary.json 의 issues 에 적고, 종료 코드 = 어긋난 수.
extends Node

const AdRewardRules := preload("res://game/net/ad_reward_rules.gd")
const RewardPanel := preload("res://game/ui/hud/hud_reward_panel.gd")
const FakeAd := preload("res://game/ads/fake_ad.gd")
const LANGS: Array[String] = ["ko", "en", "ja", "zh"]
const BUTTON_TEXT_PAD := 16.0

var _dir := ""
var _prefix := ""
var _shots: Array[String] = []
var _issues: Array[String] = []
var _battle: Battle
var _saved_cfg := {}
var _film := false


func _ready() -> void:
	_film = "movie" in OS.get_cmdline_user_args()
	Profile.unlock_all = true
	_dir = "res://evidence/reward_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var errors_before := GameLog.error_count
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://reward_shots_profile.json")
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.data.story = {"stage":"pass_3","stars":{"forest_10":3}}
	Gacha.date_override = "2026-12-21"
	_saved_cfg = (GameDB.balance["ad_reward"] as Dictionary).duplicate(true)
	_cfg("fake_ad_sec", 1.2)
	AdService.forced_provider = AdService.PROVIDER_FAKE
	var languages: Array[String] = LANGS.duplicate()
	if "quick" in OS.get_cmdline_user_args():
		languages = ["ko"]
	for lang: String in languages:
		_prefix = lang + "_"
		Profile.data.erase("ad_bonus")
		(Profile.data["shop"]["perks"] as Array).erase("no_ads")
		Profile.set_setting("language", lang)
		if _film:
			await _film_results()
		else:
			await _open_battle()
			await _scenarios()
		get_tree().paused = false
		_battle.queue_free()
		await get_tree().process_frame
	GameDB.balance["ad_reward"] = _saved_cfg
	AdService.forced_provider = ""
	AdService.forced_outcome = ""
	Gacha.date_override = ""
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	var summary := { "languages": languages, "shots": _shots, "issues": _issues, "errors_logged": GameLog.error_count - errors_before }
	JsonIO.write(_dir + "summary.json", summary, false)
	GameLog.info("Verify", "결과 보상 증거: %s  %s" % [ProjectSettings.globalize_path(_dir), str(summary)])
	get_tree().quit(_issues.size() + int(summary["errors_logged"]))


func _cfg(key: String, value: Variant) -> void:
	(GameDB.balance["ad_reward"] as Dictionary)[key] = value


func _open_battle(stage_id := "forest_5", boss := false) -> void:
	if is_instance_valid(_battle):
		get_tree().paused = false
		_battle.queue_free()
		await get_tree().process_frame
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter({"class_id":"swordsman","mode":"boss" if boss else "story","stage_id":stage_id})
	add_child(_battle)
	await _wait(0.6)
	if boss:
		_battle.raid.cut_entrance()
		await _wait(.22)
		_expect(_battle._hud.visible and _battle.raid.keeper != null,"raid background")
	_battle.set_process(false)


## 실제 local Backend 로 결과를 적어 받을 수 있는 제안을 만든다 (잭팟 여부를 정해 굴린 뒤 화면 안내용 확률은 원래 값으로)
func _offer(gold: int, jackpot: bool) -> Dictionary:
	_cfg("jackpot_chance", 1.0 if jackpot else 0.0)
	var box := {}
	Backend.report_battle("", false, { "mode": "story", "survived_sec": 120.0, "kills": 40, "gold_earned": gold }, func(r: Dictionary) -> void: box["r"] = r)
	_cfg("jackpot_chance", float(_saved_cfg["jackpot_chance"]))
	return AdRewardRules.clean_offer((box.get("r", {}) as Dictionary).get("ad_offer"))


## 결과 창을 연다 (Battle 이 끝났을 때처럼 멈춘 채) → 광고 보상 제안
func _end(victory: bool, reason: String, summary: Dictionary, offer: Dictionary) -> RewardPanel:
	var hud := _battle._hud
	hud.result.ad_offer({})
	get_tree().paused = true
	Events.battle_ended.emit(victory, reason, summary)
	hud.ad_offer(offer)
	return hud.result.rewards


func _film_results() -> void:
	await _open_battle("pass_3")
	var story := {"survived_sec":300,"kills":214,"gold_earned":486,"stage":"pass_3",
		"stars":3,"circle_ratio":.97,"reward":250,"next":"pass_4"}
	var panel := _end(true,"",story,{})
	await _wait(1.2)
	_battle._hud.ad_offer(_offer(736,false))
	await _wait(1.65)
	AdService.forced_outcome = AdService.COMPLETED
	panel.ad_button.pressed.emit()
	await _wait(2.)
	_expect(panel.state == RewardPanel.AdState.DONE and panel.shown_total()==1472,"movie payout")
	await _open_battle("",true)
	var raid := {"mode":"boss","outcome":"victory","phase":3,"circle_ratio":.74,"survived_sec":213.0,"echoes":7,"attempts":9,"boss_hp":0.}
	_end(true,"",raid,{})
	await _wait(1.2)
	_battle._hud.raid_receipt({"ok":true,"reward":1400,"new_record":true,"claws":1,"scales":1,"gems":10})
	await _wait(2.)


func _scenarios() -> void:
	var story := { "survived_sec": 300, "kills": 214, "gold_earned": 486, "stage": "forest_5", "stars": 2, "circle_ratio": 0.64, "reward": 250, "next": "forest_6" }
	var offer := _offer(736,false)
	var panel := _end(true, "", story, {})
	await _shot("1_story_counting", 0.45)
	var exits := _battle._hud.result._exits
	var bottom := exits[1].get_global_rect()
	await _wait(.65)
	_battle._hud.ad_offer(offer)
	await _shot("2_story_offer", 1.15)
	_expect(bottom.is_equal_approx(exits[1].get_global_rect()),"offer moved exit")
	AdService.forced_outcome = ""
	panel.ad_button.pressed.emit()
	await _shot("3_fake_ad_counting", 0.3)
	await _wait(1.3)
	var ad := _fake(panel)
	await _shot("4_fake_ad_ready", 0.1)
	if ad != null:
		ad.close_button.pressed.emit()
	await _shot("5_story_claimed", 1.3)
	_expect(bottom.is_equal_approx(exits[1].get_global_rect()),"claim moved exit")
	_expect(panel.state == RewardPanel.AdState.DONE and panel.shown_total() == 1472, "story claimed 2x")

	panel = _end(false, T.t("battle.all_down"), { "survived_sec": 187, "kills": 96, "gold_earned": 1234 }, _offer(1234, true))
	await _shot("6_defeat_jackpot", 1.4)
	AdService.forced_outcome = AdService.COMPLETED
	panel.ad_button.pressed.emit()
	await _shot("7_defeat_jackpot_claimed", 1.3)
	_expect(panel.state == RewardPanel.AdState.DONE and panel.shown_total() == 3702, "jackpot claimed 3x")

	panel = _end(false, T.t("battle.stone_lost"), { "survived_sec": 142, "kills": 51, "gold_earned": 640 }, _offer(640, false))
	await _wait(1.3)
	AdService.forced_outcome = AdService.SKIPPED
	panel.ad_button.pressed.emit()
	await _shot("8_skipped_note", 0.2)

	(Profile.data["shop"]["perks"] as Array).append("no_ads")
	panel = _end(true, T.t("battle.stone_ready"), { "survived_sec": 300, "kills": 188, "gold_earned": 512 }, _offer(512, false))
	await _shot("9_vip", 1.3)
	(Profile.data["shop"]["perks"] as Array).erase("no_ads")

	panel = _end(false, T.t("battle.stone_lost"), { "mode": EndlessPlan.MODE, "survived_sec": 412.0, "kills": 377,
			"gold_earned": 2345, "ring": 7, "new_record": true, "best_before": 380.0 }, _offer(2345, false))
	await _shot("10_endless", 1.3)
	_battle._hud.reported({ "ok": false, "error": "implausible" })
	panel = _end(true, "", story, {})
	await _shot("15_story_unsaved", 0.5)
	_expect(panel.record == RewardPanel.RECORD_FAILED and not panel.ad_button.visible and panel._tag.visible, "unsaved story")
	_battle._hud.reported({ "ok": true })
	panel = _end(false, T.t("battle.all_down"), { "survived_sec": 95, "kills": 30, "gold_earned": 120 }, {})
	await _wait(1.0)
	_battle._hud.reported({ "ok": false, "error": Backend.ERR_OFFLINE, "pending": true })
	await _shot("16_defeat_pending", 0.2)
	_expect(panel.record == RewardPanel.RECORD_PENDING and panel.note.visible, "pending defeat")
	_battle._hud.reported({ "ok": true })
	AdService.forced_outcome = ""
	await _open_battle("",true)
	var raid := {"mode":"boss","outcome":"victory","phase":3,"circle_ratio":.74,"survived_sec":213.0,"echoes":7,"attempts":9,"boss_hp":0.}
	var hud := _battle._hud
	hud.raid_receipt({})
	_end(true,"",raid,{})
	await _shot("11_raid_pending",.28)
	var pending := hud.modal.frame.get_global_rect()
	hud.raid_receipt({"ok":true,"reward":1400,"new_record":true,"claws":1,"scales":1,"gems":10})
	await _shot("12_raid_landing",.42)
	await _shot("12_raid_win",1.3)
	_expect(pending.is_equal_approx(hud.modal.frame.get_global_rect()),"receipt moved frame")
	hud.raid_receipt({"ok":true,"reward":0})
	raid.outcome = "timeout"
	raid.boss_hp = 5640.
	_end(false,"",raid,{})
	await _shot("13_raid_loss",.35)
	await _open_battle("pass_3")
	story.stage = "pass_3"
	story.stars = 3
	story.circle_ratio = .97
	story.next = "pass_4"
	story.gold_earned = 12400
	_end(true,"",story,{})
	await _shot("14_pass",1.15)


func _fake(panel: Node) -> FakeAd:
	for c: Node in panel.get_children():
		if c is FakeAd:
			return c
	return null


func _shot(label: String, delay: float) -> void:
	await _wait(delay)
	await RenderingServer.frame_post_draw
	_check(label)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_expect(false, label + " 스크린샷 실패 (--headless 로 실행했나요?)")
		return
	_expect(img.save_png(_dir + _prefix + label + ".png") == OK, label + " save")
	_shots.append(_prefix + label)


## 글자 넘침: 창이 화면 안 · 한 줄 글이 칸 안 · 단추 글이 단추 안
func _check(label: String) -> void:
	var modal := _battle._hud.modal
	var screen := get_viewport().get_visible_rect().grow(1.0)
	_expect(screen.encloses(modal.frame.get_global_rect()) and screen.encloses(modal.title_label.get_global_rect()), label + " 창이 화면 안")
	for node: Node in modal.overlay.find_children("*", "Label", true, false):
		var text := node as Label
		if not text.is_visible_in_tree() or text.text.is_empty() or text.autowrap_mode != TextServer.AUTOWRAP_OFF or text.clip_text:
			continue
		var width := text.get_theme_font("font").get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, text.get_theme_font_size("font_size")).x
		_expect(width <= text.size.x + 2.0, "%s 글 넘침: %s (%d > %d)" % [label, text.text.left(30), roundi(width), roundi(text.size.x)])
	for node: Node in modal.overlay.find_children("*", "Button", true, false):
		var b := node as Button
		if not b.is_visible_in_tree():
			continue
		_expect(screen.encloses(b.get_global_rect()), "%s 단추가 화면 밖: %s" % [label, b.text])
		if b.text.is_empty():
			continue
		var width := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
		_expect(width <= b.size.x - BUTTON_TEXT_PAD, "%s 단추 글 넘침: %s (%d > %d)" % [label, b.text, roundi(width), roundi(b.size.x - BUTTON_TEXT_PAD)])


func _expect(ok: bool, where: String) -> void:
	if not ok:
		_issues.append(_prefix + where)
		printerr("  어긋남: ", _prefix, where)


func _wait(sec: float) -> void:
	if _film:
		for frame: int in roundi(sec*60.):
			await get_tree().process_frame
		return
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	await get_tree().process_frame
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
