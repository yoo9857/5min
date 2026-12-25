## 결과 화면 보상 · 광고 보상 배수 (docs/ADS.md): 규칙(서버 ad_reward.test.ts 와 같은 예) · local 제안과 받기(한 번만 · 하루 수 · 날 바뀜) ·
## http 받기(보내기 전에 세션에 적고 끊기면 sync 때 같은 request_id) · 결과 창(하나씩 나타남 · 숫자 올라감 · 2배 / 잭팟 단추 · 광고 끝까지 / 중간에 닫음 /
## 실패 / 광고 없음 / VIP · 받는 중 나가기 단추 잠금 · 연타 · 가짜 광고 화면 · 광고 중 창이 사라짐) · 4개 언어 글.
## 실제 서버로는 server/test/ad_reward.test.ts.
extends RefCounted

const AdRewardRules := preload("res://game/net/ad_reward_rules.gd")
const RewardPanel := preload("res://game/ui/hud/hud_reward_panel.gd")
const FakeAd := preload("res://game/ads/fake_ad.gd")
const TEST_SESSION := "user://test_ad_session.json"
const TEST_DAY := "2026-12-21"


## 응답을 손에 쥔 HttpBackend: 보낸 [경로, 본문] 을 모으고 정해 둔 결과를 바로 돌려준다 (네트워크 없음)
class FakeHttp extends HttpBackend:
	var sent: Array[Array] = []
	var replies: Array[Dictionary] = []

	func _send(_method: int, path: String, body: Dictionary, done: Callable, _attempt: int = 0, _authed: bool = true, _request_owner := "") -> void:
		sent.append([path, body.duplicate()])
		done.call(replies.pop_front() if not replies.is_empty() else { "ok": true, "error": "" })


var _saved_cfg := {}


func run(check: Callable, root: Node) -> void:
	_saved_cfg = (GameDB.balance["ad_reward"] as Dictionary).duplicate(true)
	Gacha.date_override = TEST_DAY
	Profile.data.erase("ad_bonus")
	_rules(check)
	_local(check)
	_http(check)
	await _sheet(check, root)
	await _fake_ad(check, root)
	_texts(check)
	GameDB.balance["ad_reward"] = _saved_cfg
	AdService.forced_outcome = ""
	AdService.forced_provider = ""
	Gacha.date_override = ""
	Profile.data.erase("ad_bonus")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SESSION))


func _cfg(key: String) -> Variant:
	return (GameDB.balance["ad_reward"] as Dictionary)[key]


func _set_cfg(key: String, value: Variant) -> void:
	(GameDB.balance["ad_reward"] as Dictionary)[key] = value


func _rules(check: Callable) -> void:
	var mult := int(_cfg("mult"))
	var jackpot := int(_cfg("jackpot_mult"))
	var limit := int(_cfg("daily_limit"))
	var jack_limit := int(_cfg("jackpot_daily_limit"))
	var chance := float(_cfg("jackpot_chance"))
	var min_base := int(_cfg("min_base"))
	check.call(bool(_cfg("enabled")) and mult == 2 and jackpot == 3 and chance > 0.0 and chance < 1.0 and limit > 0 and jack_limit > 0 and jack_limit <= limit,
			"광고 보상 설정 (balance ad_reward): 2배 · 잭팟 3배 · 확률 0~1 · 하루 수 > 0 · 잭팟 하루 수 ≤ 하루 수")
	check.call(AdRewardRules.offer_mult(0, 0, 0, 0.5) == 0 and AdRewardRules.offer_mult(min_base - 1, 0, 0, 0.5) == 0
			and AdRewardRules.offer_mult(min_base, 0, 0, 0.99) == mult and AdRewardRules.offer_mult(500, limit, 0, 0.0) == 0
			and AdRewardRules.offer_mult(500, 0, 0, chance * 0.5) == jackpot and AdRewardRules.offer_mult(500, 0, jack_limit, 0.0) == mult,
			"광고 보상 규칙: 적게 번 판 · 하루 다 씀 = 제안 없음, 잭팟은 확률 안 · 잭팟 하루 수 안에서만 (서버 offerMult 와 같은 예)")
	check.call(AdRewardRules.bonus(300, 2) == 300 and AdRewardRules.bonus(300, 3) == 600 and AdRewardRules.bonus(300, 1) == 0
			and AdRewardRules.base_of(486, 250) == 736 and AdRewardRules.base_of(-5, 0) == 0,
			"광고 보상: 더 주는 양 = base × (배수 - 1) (base 는 이미 받았다) · base = 번 골드 + 첫 클리어 보상")
	check.call(AdRewardRules.clean_offer({ "id": "a", "base": 10, "mult": 2 }) == { "id": "a", "base": 10, "mult": 2 } and AdRewardRules.clean_offer(null).is_empty()
			and AdRewardRules.clean_offer({ "id": "", "base": 10, "mult": 2 }).is_empty() and AdRewardRules.clean_offer({ "id": "a", "base": 0, "mult": 2 }).is_empty()
			and AdRewardRules.clean_offer({ "id": "a", "base": 10, "mult": 1 }).is_empty(), "광고 보상 제안 정리: 모양이 틀리면 제안 없음")
	_set_cfg("enabled", false)
	check.call(AdRewardRules.offer_mult(500, 0, 0, 0.0) == 0, "광고 보상: enabled = false 면 제안하지 않는다")
	_set_cfg("enabled", true)


## local 모드: 자유 전투(스테이지 없음) 결과 → 제안 → 받기
func _report(gold: int) -> Dictionary:
	var box := {}
	Backend.report_battle("", false, { "mode": "story", "survived_sec": 60.0, "kills": 10, "gold_earned": gold }, func(r: Dictionary) -> void: box["r"] = r)
	return box.get("r", {})


func _claim(offer_id: String) -> Dictionary:
	var box := {}
	Backend.claim_ad_bonus(offer_id, func(r: Dictionary) -> void: box["r"] = r)
	return box.get("r", {})


func _local(check: Callable) -> void:
	check.call(Backend.mode() == Backend.MODE_LOCAL, "광고 보상 테스트: local 모드")
	_set_cfg("jackpot_chance", 0.0)
	var report := _report(300)
	var offer := AdRewardRules.clean_offer(report.get("ad_offer"))
	check.call(bool(report.get("ok", false)) and int(offer.get("base", 0)) == 300 and int(offer.get("mult", 0)) == 2,
			"local 결과: 번 골드 300 → 광고 보상 제안 { base 300, 2배 } %s" % [report.get("ad_offer")])
	var coins := Profile.currency("coins")
	var first := _claim(str(offer.get("id", "")))
	var after_first := Profile.currency("coins")
	var again := _claim(str(offer.get("id", "")))
	check.call(bool(first.get("ok", false)) and int(first["bonus"]) == 300 and int(first["mult"]) == 2 and after_first == coins + 300
			and str(again.get("error", "")) == AdRewardRules.ERR_CLAIMED and Profile.currency("coins") == after_first,
			"local 받기: 광고 뒤 +300 (2배), 같은 판을 또 받으면 claimed · 코인 그대로 (두 번 주지 않음)")
	var stale := AdRewardRules.clean_offer(_report(200).get("ad_offer"))
	var newer := AdRewardRules.clean_offer(_report(250).get("ad_offer"))
	check.call(str(_claim(str(stale["id"])).get("error", "")) == AdRewardRules.ERR_CLAIMED and bool(_claim(str(newer["id"])).get("ok", false)),
			"local 받기: 다음 판의 결과가 오면 이전 판의 받지 않은 제안은 사라진다 (지난 판으로 받기 불가)")
	_set_cfg("jackpot_chance", 1.0)
	var jack := AdRewardRules.clean_offer(_report(100).get("ad_offer"))
	var got := _claim(str(jack.get("id", "")))
	check.call(int(jack.get("mult", 0)) == 3 and int(got.get("bonus", 0)) == 200, "local 잭팟: 확률에 걸리면 3배 제안 → +200")
	(Profile.data["ad_bonus"] as Dictionary)["jackpots"] = int(_cfg("jackpot_daily_limit"))
	check.call(int(AdRewardRules.clean_offer(_report(100).get("ad_offer")).get("mult", 0)) == 2, "local 잭팟: 오늘 잭팟 수를 다 쓰면 확률에 걸려도 2배")
	var pending := AdRewardRules.clean_offer(_report(100).get("ad_offer"))
	(Profile.data["ad_bonus"] as Dictionary)["used"] = int(_cfg("daily_limit"))
	check.call(str(_claim(str(pending["id"])).get("error", "")) == AdRewardRules.ERR_LIMIT and _report(100).get("ad_offer", {}).is_empty(),
			"local 하루 수: 다 쓰면 쌓아 둔 제안도 limit · 새 결과에는 제안이 없다")
	check.call(_report(int(_cfg("min_base")) - 1).get("ad_offer", {}).is_empty(), "local: 적게 번 판은 제안 없음")
	Gacha.date_override = "2026-12-22"
	var tomorrow := AdRewardRules.clean_offer(_report(100).get("ad_offer"))
	check.call(not tomorrow.is_empty() and int(tomorrow["mult"]) == 3 and bool(_claim(str(tomorrow["id"])).get("ok", false)),
			"local: 날이 바뀌면 하루 수 · 잭팟 수가 다시 (서버 날짜 기준)")
	Gacha.date_override = TEST_DAY
	_set_cfg("jackpot_chance", 0.0)
	Profile.data.erase("ad_bonus")


func _http(check: Callable) -> void:
	var http := FakeHttp.new()
	http.session_path = TEST_SESSION
	var got: Array[Dictionary] = []
	var keep := func(r: Dictionary) -> void: got.append(r)
	http.replies = [{ "ok": false, "error": Backend.ERR_OFFLINE }]
	http.claim_ad_bonus("00000000-0000-4000-8000-000000000001", keep)
	var saved: Variant = JsonIO.read(TEST_SESSION)["data"]
	var kept: Array = (saved as Dictionary).get("pending_ads", []) if saved is Dictionary else []
	check.call(got.size() == 1 and str(got[0]["error"]) == Backend.ERR_OFFLINE and http.pending_ad_claims() == 1 and kept.size() == 1
			and str(http.sent[0][0]) == "/v1/battle/ad_bonus" and str((http.sent[0][1] as Dictionary)["battle_id"]) == "00000000-0000-4000-8000-000000000001",
			"광고 보상 http: 보내기 전에 세션 파일에 적고, 끊기면 남긴다 (광고를 본 보상을 잃지 않게)")
	var first_id := str((http.sent[0][1] as Dictionary)["request_id"])
	http.replies = [{ "ok": true, "error": "" }, { "ok": false, "error": "not_reported" }]
	http.sync(func(_r: Dictionary) -> void: pass)
	check.call(http.sent.size() == 3 and str((http.sent[2][1] as Dictionary).get("request_id", "")) == first_id and http.pending_ad_claims() == 1,
			"광고 보상 http: sync 때 같은 request_id 로 다시 (서버가 두 번 주지 않음) · 결과보다 먼저 닿으면 not_reported → 남겨 둔다")
	http.replies = [{ "ok": true, "error": "" }, { "ok": true, "error": "", "bonus": 300, "mult": 2 }]
	http.sync(func(_r: Dictionary) -> void: pass)
	saved = JsonIO.read(TEST_SESSION)["data"]
	check.call(http.pending_ad_claims() == 0 and ((saved as Dictionary).get("pending_ads", [1]) as Array).is_empty(), "광고 보상 http: 받아지면 목록 · 세션에서 지운다")
	http.replies = [{ "ok": false, "error": AdRewardRules.ERR_CLAIMED }]
	got.clear()
	http.claim_ad_bonus("00000000-0000-4000-8000-000000000002", keep)
	check.call(http.pending_ad_claims() == 0 and str(got[0]["error"]) == AdRewardRules.ERR_CLAIMED, "광고 보상 http: 서버가 거절(claimed · limit)하면 다시 보내지 않는다")
	http.replies = [{ "ok": true, "error": "", "stars": 0, "ad_offer": { "id": "b1", "base": 120, "mult": 3 } }]
	http._battle_id = "00000000-0000-4000-8000-000000000003"
	got.clear()
	http.report_battle("", false, { "mode": "story", "survived_sec": 60.0, "kills": 3, "gold_earned": 120 }, keep)
	check.call(got.size() == 1 and got[0]["ad_offer"] == { "id": "b1", "base": 120, "mult": 3 }, "광고 보상 http: 결과 응답의 ad_offer 를 그대로 (서버가 정한 배수)")
	http.replies = [{ "ok": false, "error": Backend.ERR_OFFLINE }, { "ok": false, "error": "implausible" }]
	got.clear()
	for id: String in ["00000000-0000-4000-8000-000000000004", "00000000-0000-4000-8000-000000000005", ""]:
		http._battle_id = id
		http.report_battle("", false, { "mode": "story", "survived_sec": 60.0, "kills": 3, "gold_earned": 120 }, keep)
	check.call(got.size() == 3 and bool(got[0]["pending"]) and http.pending_reports() == 1 and not bool(got[1]["pending"]) and str(got[1]["error"]) == "implausible"
			and not bool(got[2]["pending"]) and str(got[2]["error"]) == Backend.ERR_OFFLINE,
			"결과 기록 http: 끊기면 대기열(pending) · 서버가 거절하거나 전투 시작을 못 알린 판은 pending 아님 (보상이 들어오지 않았다)")
	http.free()


## 결과 창: 실제 Hud 를 띄워 HudResultSheet → HudRewardPanel
func _sheet(check: Callable, root: Node) -> void:
	var hud := Hud.new()
	root.add_child(hud)
	await root.get_tree().process_frame
	AdService.forced_provider = AdService.PROVIDER_FAKE
	var summary := { "survived_sec": 300, "kills": 214, "gold_earned": 486, "stage": "forest_5", "stars": 2, "circle_ratio": 0.64, "reward": 250, "next": "forest_6" }
	hud.result.show(true, "", summary)
	var panel := hud.result.rewards
	var labels := _amounts(panel)
	check.call(is_instance_valid(panel) and labels.size() == 3 and labels[0] == "+0" and not panel.ad_button.visible and panel.state == RewardPanel.AdState.NONE,
			"결과 창: 보상 줄 셋(번 골드 · 첫 클리어 · 합계)이 0 에서 시작, 광고 제안 전에는 단추 없음 %s" % [labels])
	var offer := AdRewardRules.clean_offer(_report(736).get("ad_offer"))
	_set_cfg("jackpot_chance", float(_saved_cfg["jackpot_chance"]))
	hud.ad_offer(offer)
	check.call(not panel.ad_button.visible, "결과 창: 숫자가 다 올라가기 전에는 광고 단추를 띄우지 않는다")
	await _wait(root, RewardPanel.ROW_GAP_SEC * 3 + RewardPanel.COUNT_SEC + 0.3)
	labels = _amounts(panel)
	check.call(labels == ["+486", "+250", "736 G"] and panel.ad_button.visible and panel.state == RewardPanel.AdState.READY
			and panel._ad_title.text == T.t("ad.double", [2]) and panel._ad_sub.text == T.t("ad.bonus", ["736"]) and panel.note.text.contains(T.t("ad.note")),
			"결과 창: 줄마다 숫자가 올라가 486 · 250 · 합계 736, 다 뒤 [광고 보고 2배 받기] + 더 받는 양 · 안내 %s" % [labels])
	check.call(RewardPanel.percent(0.1) == "10" and RewardPanel.percent(0.025) == "2.5" and RewardPanel.percent(0.0) == "0"
			and panel.note.text.contains(T.t("ad.odds", [int(_cfg("jackpot_mult")), RewardPanel.percent(float(_cfg("jackpot_chance")))])) == bool(_cfg("show_odds")),
			"결과 창: show_odds 면 잭팟 확률을 단추 아래에 적는다 (%s)" % panel.note.text)
	_set_cfg("jackpot_chance", 0.0)
	var exits := hud.result._exits
	AdService.forced_outcome = AdService.SKIPPED
	var coins := Profile.currency("coins")
	panel.ad_button.pressed.emit()
	check.call(Profile.currency("coins") == coins and panel.state == RewardPanel.AdState.READY and not panel.ad_button.disabled
			and panel.note.text == T.t("ad.skipped") and not exits[0].disabled, "결과 창: 광고를 중간에 닫으면 보상 없음 · 안내 · 다시 누를 수 있다")
	AdService.forced_outcome = AdService.FAILED
	panel.ad_button.pressed.emit()
	check.call(Profile.currency("coins") == coins and panel.note.text == T.t("ad.failed") and panel.state == RewardPanel.AdState.READY,
			"결과 창: 광고를 못 불러오면 보상 없음 · 안내 · 다시 누를 수 있다")
	_set_cfg_backend_delay(0.2)
	AdService.forced_outcome = AdService.COMPLETED
	panel.ad_button.pressed.emit()
	panel.ad_button.pressed.emit()
	var locked := exits.size() == 2 and exits[0].disabled and exits[1].disabled and panel.state == RewardPanel.AdState.CLAIMING
	await _wait(root, 0.4)
	_set_cfg_backend_delay(0.0)
	check.call(locked and Profile.currency("coins") == coins + 736 and panel.state == RewardPanel.AdState.DONE and not exits[0].disabled,
			"결과 창: 광고를 끝까지 보면 받는 동안 나가는 단추를 막고, 연타해도 한 번만 +736")
	await _wait(root, RewardPanel.BONUS_COUNT_SEC + 0.2)
	labels = _amounts(panel)
	check.call(labels == ["+972", "+500", "1,472 G"] and not panel.ad_button.visible and panel.note.text == T.t("ad.done", [2])
			and panel._tag.visible and panel._tag.text == T.t("reward.mult_tag", [2]) and panel.shown_total() == 1472,
			"결과 창: 받으면 숫자가 2배로 다시 올라가고(972 · 500 · 1,472) 단추 대신 안내 · 제목 옆 2배 %s" % [labels])
	panel.ad_button.pressed.emit()
	hud.ad_offer(offer)
	check.call(Profile.currency("coins") == coins + 736 and panel.state == RewardPanel.AdState.DONE, "결과 창: 받은 뒤에는 단추 · 같은 제안이 다시 와도 아무것도 하지 않는다")

	_set_cfg("jackpot_chance", 1.0)
	hud.result.ad_offer({})
	hud.result.show(false, T.t("battle.all_down"), { "survived_sec": 95, "kills": 30, "gold_earned": 120 })
	panel = hud.result.rewards
	var jack := AdRewardRules.clean_offer(_report(120).get("ad_offer"))
	hud.ad_offer(jack)
	panel.finish_reveal()
	check.call(hud.modal.title_label.text == T.t("result.defeat") and _amounts(panel) == ["+120"] and panel._ad_title.text == T.t("ad.jackpot", [3])
			and panel._ad_sub.text == T.t("ad.bonus", ["240"]) and _gleams(panel.ad_button)
			and exits != hud.result._exits and hud.result._exits[1].text == T.t("result.retry"),
			"결과 창 (패배): 번 골드 한 줄 · 잭팟이면 [잭팟! 3배] 단추에 빛이 지나간다 · [로비로] [다시 하기]")
	coins = Profile.currency("coins")
	panel.ad_button.pressed.emit()
	await _wait(root, RewardPanel.BONUS_COUNT_SEC + 0.2)
	check.call(Profile.currency("coins") == coins + 240 and _amounts(panel) == ["+360"] and panel._tag.text == T.t("reward.mult_tag", [3]),
			"결과 창 (잭팟): 받으면 +240 · 숫자가 3배(360)로")
	_set_cfg("jackpot_chance", 0.0)

	AdService.forced_provider = AdService.PROVIDER_NONE
	hud.result.ad_offer({})
	hud.result.show(false, T.t("battle.all_down"), { "survived_sec": 95, "kills": 30, "gold_earned": 120 })
	panel = hud.result.rewards
	hud.ad_offer(AdRewardRules.clean_offer(_report(120).get("ad_offer")))
	panel.finish_reveal()
	check.call(not panel.ad_button.visible and panel.state == RewardPanel.AdState.NONE and not panel.note.visible,
			"결과 창: 광고를 띄울 수 없는 빌드(SDK 없음 · 출시 빌드의 가짜 광고 막기)에서는 단추가 없다 — 기본 보상만")
	var perks: Array = (Profile.data["shop"] as Dictionary)["perks"]
	perks.append("no_ads")
	hud.result.ad_offer({})
	hud.result.show(false, T.t("battle.all_down"), { "survived_sec": 95, "kills": 30, "gold_earned": 120 })
	panel = hud.result.rewards
	hud.ad_offer(AdRewardRules.clean_offer(_report(120).get("ad_offer")))
	panel.finish_reveal()
	AdService.forced_outcome = AdService.SKIPPED
	coins = Profile.currency("coins")
	var vip_title := panel._ad_title.text
	panel.ad_button.pressed.emit()
	perks.erase("no_ads")
	check.call(vip_title == T.t("ad.vip", [2]) and Profile.currency("coins") == coins + 120 and panel.state == RewardPanel.AdState.DONE,
			"결과 창 (VIP 광고 제거): 광고 없이 [VIP 혜택으로 2배 받기] → 바로 +120")
	AdService.forced_provider = AdService.PROVIDER_FAKE
	hud.result.ad_offer({})
	hud.result.show(false, T.t("battle.all_down"), { "survived_sec": 95, "kills": 30, "gold_earned": 120 })
	panel = hud.result.rewards
	var odd := AdRewardRules.clean_offer(_report(200).get("ad_offer"))
	hud.ad_offer(odd)
	panel.finish_reveal()
	check.call(not odd.is_empty() and not panel.ad_button.visible and panel.state == RewardPanel.AdState.NONE,
			"결과 창: 제안의 기본 보상(200)이 화면의 보상 합(120)과 다르면 단추를 띄우지 않는다 — 보이는 배수와 실제로 받는 양이 늘 같게")
	hud.result.ad_offer({})
	hud.result.show(true, "", { "mode": EndlessPlan.MODE, "survived_sec": 400.0, "kills": 90, "gold_earned": 0, "ring": 7 })
	panel = hud.result.rewards
	hud.ad_offer(AdRewardRules.clean_offer(_report(0).get("ad_offer")))
	panel.finish_reveal()
	check.call(_amounts(panel) == ["+0"] and not panel.ad_button.visible, "결과 창 (긴 밤): 번 골드 줄 · 받은 것이 없으면 광고 단추도 없다")
	await _records(check, hud)
	AdService.forced_provider = ""
	AdService.forced_outcome = ""
	hud.queue_free()
	await root.get_tree().process_frame
	Profile.data.erase("ad_bonus")


## 실제 가짜 광고 화면: [닫기] 를 일찍 누르면 SKIPPED, 다 센 뒤 [보상 받기] = COMPLETED. 광고 중 결과 창이 사라져도 결과는 한 번 · 다음 광고를 막지 않는다
func _fake_ad(check: Callable, root: Node) -> void:
	_set_cfg("fake_ad_sec", 0.2)
	var hud := Hud.new()
	root.add_child(hud)
	await root.get_tree().process_frame
	AdService.forced_provider = AdService.PROVIDER_FAKE
	hud.result.show(false, T.t("battle.all_down"), { "survived_sec": 95, "kills": 30, "gold_earned": 150 })
	var panel := hud.result.rewards
	hud.ad_offer(AdRewardRules.clean_offer(_report(150).get("ad_offer")))
	panel.finish_reveal()
	var coins := Profile.currency("coins")
	panel.ad_button.pressed.emit()
	var ad := _find_fake(panel)
	check.call(ad != null and AdService.showing() and panel.state == RewardPanel.AdState.WATCHING and hud.result._exits[0].disabled
			and ad.close_button.text == T.t("ad.fake_close"), "가짜 광고: 화면을 덮고 세는 동안 [닫기] · 결과 창 단추는 잠김")
	ad.close_button.pressed.emit()
	await root.get_tree().process_frame
	check.call(not AdService.showing() and Profile.currency("coins") == coins and panel.state == RewardPanel.AdState.READY and panel.note.text == T.t("ad.skipped"),
			"가짜 광고: 다 보기 전에 닫으면 SKIPPED → 보상 없음")
	panel.ad_button.pressed.emit()
	ad = _find_fake(panel)
	await _wait(root, 0.35)
	var ready_text := ad.close_button.text
	ad.close_button.pressed.emit()
	await root.get_tree().process_frame
	check.call(ready_text == T.t("ad.fake_claim") and Profile.currency("coins") == coins + 150 and panel.state == RewardPanel.AdState.DONE,
			"가짜 광고: 다 센 뒤 [보상 받기] → COMPLETED → +150")
	hud.result.ad_offer({})
	hud.result.show(false, T.t("battle.all_down"), { "survived_sec": 95, "kills": 30, "gold_earned": 150 })
	panel = hud.result.rewards
	hud.ad_offer(AdRewardRules.clean_offer(_report(150).get("ad_offer")))
	panel.finish_reveal()
	coins = Profile.currency("coins")
	panel.ad_button.pressed.emit()
	hud.queue_free()
	await root.get_tree().process_frame
	await root.get_tree().process_frame
	check.call(not AdService.showing() and Profile.currency("coins") == coins, "가짜 광고: 광고 중에 결과 창이 사라지면(장면 바뀜) 보상 없이 끝나고 다음 광고를 막지 않는다")
	AdService.forced_provider = ""
	_set_cfg("fake_ad_sec", float(_saved_cfg["fake_ad_sec"]))
	Profile.data.erase("ad_bonus")


## 결과 기록의 답 (Hud.reported): 거절 · 못 보냄이면 보상이 들어오지 않았다고, 끊겨서 대기열이면 연결되면 기록된다고
func _records(check: Callable, hud: Hud) -> void:
	var win := { "survived_sec": 300, "kills": 214, "gold_earned": 486, "stage": "forest_5", "stars": 2, "circle_ratio": 0.64, "reward": 250, "next": "forest_6" }
	var loss := { "survived_sec": 95, "kills": 30, "gold_earned": 120 }
	hud.reported({ "ok": false, "error": "implausible", "pending": false })
	hud.result.show(true, "", win)
	var panel := hud.result.rewards
	hud.ad_offer(AdRewardRules.clean_offer(_report(736).get("ad_offer")))
	check.call(panel.record == RewardPanel.RECORD_FAILED and _amounts(panel) == ["+486", "+250", "736 G"] and (panel._rows[0]["line"] as Control).modulate.a < 0.5
			and panel._tag.visible and panel._tag.text == T.t("reward.unsaved_tag") and panel.note.visible and panel.note.text == T.t("reward.unsaved")
			and not panel.ad_button.visible and not panel._chest.visible and panel.state == RewardPanel.AdState.CLOSED,
			"결과 창 (기록 거절 · 답이 먼저): 보상 줄을 흐리게 · [기록 실패] · 들어오지 않았다는 안내 · 상자 · 광고 없음 (제안이 와도) %s" % [_amounts(panel)])
	hud.reported({ "ok": true })
	hud.result.show(false, T.t("battle.all_down"), loss)
	panel = hud.result.rewards
	panel.finish_reveal()
	hud.reported({ "ok": false, "error": "already_reported" })
	check.call(panel.record == RewardPanel.RECORD_FAILED and panel._tag.visible and panel.note.text == T.t("reward.unsaved") and not panel._chest.visible
			and (panel._rows[0]["line"] as Control).modulate.a < 0.5, "결과 창 (기록 거절 · 답이 늦게): 숫자가 다 오른 뒤에도 흐리게 · [기록 실패] · 열린 상자를 거둔다")
	hud.reported({ "ok": true })
	hud.result.show(false, T.t("battle.all_down"), loss)
	panel = hud.result.rewards
	panel.finish_reveal()
	hud.reported({ "ok": false, "error": Backend.ERR_OFFLINE, "pending": true, "ad_offer": {} })
	check.call(panel.record == RewardPanel.RECORD_PENDING and panel.note.visible and panel.note.text == T.t("reward.pending") and not panel._tag.visible
			and (panel._rows[0]["line"] as Control).modulate.a == 1.0 and _amounts(panel) == ["+120"], "결과 창 (끊겨서 대기열): 보상 줄은 그대로 · '연결되면 기록' 안내")
	hud.reported({ "ok": true })
	hud.result.show(false, T.t("battle.all_down"), loss)
	panel = hud.result.rewards
	panel.finish_reveal()
	hud.reported({ "ok": true, "ad_offer": AdRewardRules.clean_offer(_report(120).get("ad_offer")) })
	check.call(panel.record == "" and panel.ad_button.visible and panel.state == RewardPanel.AdState.READY and not panel._tag.visible,
			"결과 창 (기록됨): 결과 답의 ad_offer 로 광고 단추")
	hud.reported({ "ok": true })
	await hud.get_tree().process_frame


func _texts(check: Callable) -> void:
	var keys := ["result.victory", "result.defeat", "result.lobby", "battle.all_down", "reward.heading", "reward.first_clear", "reward.total", "reward.mult_tag",
			"reward.unsaved_tag", "reward.unsaved", "reward.pending",
			"ad.double", "ad.jackpot", "ad.vip", "ad.bonus", "ad.note", "ad.vip_note", "ad.odds", "ad.done", "ad.skipped", "ad.failed", "ad.pending", "ad.limit",
			"ad.claimed", "ad.fake_title", "ad.fake_body", "ad.fake_wait", "ad.fake_ready", "ad.fake_close", "ad.fake_claim"]
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/generated/texts.json"))
	var missing := []
	for key: String in keys:
		var row: Dictionary = (rows as Dictionary).get(key, {}) if rows is Dictionary else {}
		for lang: String in ["ko", "en", "ja", "zh"]:
			if str(row.get(lang, "")).strip_edges().is_empty():
				missing.append(lang + ":" + key)
	check.call(missing.is_empty(), "결과 화면 · 광고 보상 글: 4개 언어 칸이 모두 채워짐 %s" % [missing])


func _amounts(panel: RewardPanel) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in panel._all_rows():
		out.append((row["label"] as Label).text)
	return out


func _find_fake(panel: Node) -> FakeAd:
	for c: Node in panel.get_children():
		if c is FakeAd:
			return c
	return null


func _set_cfg_backend_delay(sec: float) -> void:
	(GameDB.balance["backend"] as Dictionary)["local_delay_sec"] = sec


## 실제로 sec 초가 지날 때까지 프레임을 넘긴다 (무거운 프레임 바로 뒤에 만든 타이머는 그 프레임의 긴 delta 로 바로 끝나 버린다)
func _wait(root: Node, sec: float) -> void:
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	await root.get_tree().process_frame
	while Time.get_ticks_msec() < until:
		await root.get_tree().process_frame


## 광고 단추: 지나가는 빛이 켜져 있고, 왼쪽 그림이 단추 안 가운데 높이에 있다
static func _gleams(button: Button) -> bool:
	var layer := button.get_children().filter(func(c: Node) -> bool: return c is Control and (c as Control).material is ShaderMaterial)
	var icons := button.get_children().filter(func(c: Node) -> bool: return c is TextureRect)
	if layer.is_empty() or icons.is_empty():
		return false
	var icon := icons.back() as TextureRect
	return float(((layer[0] as Control).material as ShaderMaterial).get_shader_parameter("sweep")) > 0.0 \
			and absf(icon.position.y + icon.size.y * 0.5 - button.size.y * 0.5) < 2.0
