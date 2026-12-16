## 게임 ↔ 서버 끝까지 검사 (python tools/verify/server_e2e.py 가 서버를 띄우고 BACKEND_URL 을 넘겨 이 장면을 돌린다).
## 게임의 Backend(http) 로 실제 요청: 로그인 → 무료 뽑기 → 모자람 → 보석 구매 → 유료 뽑기 → VIP → 코인 구매 → 강화 → 전투 → 랭킹 → 끊김 → 다시 켜도 로그인 유지
## → 계정 잇기 (test 로그인 연결 → 진행이 있는 게스트 합치기 → 인계 코드로 새 폰에 옮기기 → 옛 기기는 새 게스트).
## 종료 코드 = 실패 수. 테스트 전용 세이브 · 로그인 파일을 써서 개발 중인 세이브를 건드리지 않는다.
extends Node

const PROFILE_PATH := "user://e2e_profile.json"
const SESSION_PATH := "user://e2e_session.json"
const FRIEND_SESSION := "user://e2e_friend_session.json"
const MAIN_SESSION := "user://e2e_main_session.json"
const NEW_PHONE := "user://e2e_new_phone_session.json"
const WAIT_SEC := 15.0
## 전체가 이 안에 끝나지 않으면 실패로 끝낸다 (어느 단계가 멈춰도 조용히 매달리지 않게)
const WATCHDOG_SEC := 240.0

var _fails := 0
var _passes := 0


func _ready() -> void:
	get_tree().create_timer(WATCHDOG_SEC).timeout.connect(func() -> void:
		print("  FAIL  %d초 안에 끝나지 않음 (멈춘 단계가 있다)" % int(WATCHDOG_SEC))
		get_tree().quit(99))
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("  PASS  " + label)
	else:
		_fails += 1
		print("  FAIL  " + label)


## Backend 요청을 보내고 끝날 때까지 기다린다 (테스트 전용 — 게임 코드는 콜백으로 받는다)
func ask(op: String, args: Array) -> Dictionary:
	var box := {}
	Backend.callv(op, args + [func(r: Dictionary) -> void: box["r"] = r])
	var waited := 0.0
	while not box.has("r") and waited < WAIT_SEC:
		await get_tree().process_frame
		waited += get_process_delta_time()
	return box.get("r", { "ok": false, "error": "timeout" })


## 장착 묶음이 서버에 저장될 때까지 (backend.loadout_save_sec 의 몇 배까지만 기다린다)
func _loadout_saved(marker: String) -> bool:
	var until := Time.get_ticks_msec() + int(float(GameDB.bal("backend.loadout_save_sec", 3.0)) * 4000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if marker in str(Backend._impl.get("_loadout_known")):
			return true
	return false


func _run() -> void:
	var url := OS.get_environment("BACKEND_URL")
	if url == "":
		print("BACKEND_URL 이 없다 — python tools/verify/server_e2e.py 로 돌린다")
		get_tree().quit(1)
		return
	for path: String in [PROFILE_PATH, SESSION_PATH, FRIEND_SESSION, MAIN_SESSION, NEW_PHONE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Profile.open(PROFILE_PATH)
	Backend.use_mode(Backend.MODE_HTTP, url, SESSION_PATH)

	var free := await ask("pull", ["character", 1])
	check(bool(free["ok"]) and bool(free["free"]) and (free["items"] as Array).size() == 1, "로그인 + 오늘 무료 뽑기 1회 %s" % str(free.get("error", "")))
	var http: HttpBackend = Backend.impl()
	check(http.logged_in() and FileAccess.file_exists(SESSION_PATH), "게스트 로그인 토큰을 저장")
	var got := str((free["items"] as Array)[0]["item"]) if bool(free["ok"]) else ""
	check(got != "" and Profile.owned("character", got) >= 1 and Gacha.server_day != "", "서버 상태가 Profile 에 들어옴 (보유 · 서버 날짜 %s)" % Gacha.server_day)

	var short := await ask("pull", ["character", 1])
	check(not bool(short["ok"]) and str(short["error"]) == Backend.ERR_SHORT and Profile.currency("gems") == 0, "보석 0 → short, 아무것도 안 바뀜")

	var gems := await ask("buy", ["gems_650"])
	check(bool(gems["ok"]) and Profile.currency("gems") == 750, "보석 650(+100) 테스트 결제 → 750 (%d)" % Profile.currency("gems"))
	var paid := await ask("pull", ["character", 1])
	check(bool(paid["ok"]) and not bool(paid["free"]) and Profile.currency("gems") == 750 - Gacha.cost("character", 1), "유료 뽑기는 서버 값으로 보석이 빠짐 (%d)" % Profile.currency("gems"))

	var vip := await ask("buy", ["vip"])
	var again := await ask("buy", ["vip"])
	check(bool(vip["ok"]) and Profile.has_perk("speed_x2") and str(again["error"]) == Backend.ERR_SOLD_OUT, "VIP 혜택 · 두 번째는 sold_out")

	var poor := await ask("enhance", ["weapon", "training_sword"])
	check(str(poor["error"]) == Enhance.ERR_COINS, "코인 0 → 강화는 coins (%s)" % str(poor["error"]))
	await ask("buy", ["coins_55k"])
	var price := Enhance.cost("weapon", "training_sword")
	var up := await ask("enhance", ["weapon", "training_sword"])
	check(bool(up["ok"]) and int(up["level"]) == 1 and Profile.enhance_level("weapon", "training_sword") == 1 and Profile.currency("coins") == 55000 - price,
			"코인 구매 → 강화 +1, 게임이 보여 준 값만큼 빠짐 (%d)" % Profile.currency("coins"))

	Backend.start_battle("forest_1")
	var waited := 0.0
	while http._battle_id == "" and waited < WAIT_SEC:
		await get_tree().process_frame
		waited += get_process_delta_time()
	var lost := await ask("report_battle", ["forest_1", false, { "survived_sec": 3.0, "kills": 2, "gold_earned": 3, "circle_ratio": 0.0 }])
	check(bool(lost["ok"]) and int(Profile.stat("plays")) == 1 and int(Profile.stat("best_sec")) == 3, "전투 시작 → 결과 보고 (기록 · 번 코인)")
	var cheat_start := http._battle_id
	Backend.start_battle("forest_1")
	waited = 0.0
	while (http._battle_id == "" or http._battle_id == cheat_start) and waited < WAIT_SEC:
		await get_tree().process_frame
		waited += get_process_delta_time()
	var cheat := await ask("report_battle", ["forest_1", true, { "survived_sec": 300.0, "kills": 100, "gold_earned": 50, "circle_ratio": 1.0 }])
	check(str(cheat["error"]) == "implausible" and Profile.stage_stars("forest_1") == 0, "시작 몇 초 만의 '승리' 보고는 서버가 거절")

	var rank := await ask("ranking", ["survival"])
	var mine := (rank.get("top", []) as Array).filter(func(r: Dictionary) -> bool: return bool(r["me"]))
	check(bool(rank["ok"]) and mine.size() == 1 and rank["me"] is Dictionary, "랭킹: 내 줄이 있음")

	var coins_before_att := Profile.currency("coins")
	var att := await ask("claim_attendance", [])
	var att_again := await ask("claim_attendance", [])
	check(bool(att["ok"]) and int(att["day"]) == 1 and Profile.currency("coins") == coins_before_att + int(GameDB.attendance[0]["coins"])
			and not Profile.attendance_ready() and str(att_again["error"]) == Backend.ERR_ALREADY, "출석: 서버 날짜로 하루 한 번 (1일 보상 · 두 번째 already)")

	check(Profile.daily_done("attend") and Profile.daily_progress("pull") >= 2 and Profile.daily_progress("battle") >= 1, "일일 미션: 서버가 센 진행이 게임에 들어옴 %s" % str(Profile.data["daily"]["progress"]))
	var gems_before_daily := Profile.currency("gems")
	var mission := await ask("claim_daily", ["attend"])
	var mission_again := await ask("claim_daily", ["attend"])
	var not_yet := await ask("claim_daily", ["battles"])
	check(bool(mission["ok"]) and Profile.daily_claimed("attend") and str(mission_again["error"]) == Backend.ERR_ALREADY and str(not_yet["error"]) == Backend.ERR_NOT_DONE
			and Profile.currency("gems") == gems_before_daily, "일일 미션: 서버에서 받기 · 두 번째 already · 덜 한 것 not_done")

	var open_events := Profile.events_open()
	if open_events.has("winter_login"):
		var ev_login := await ask("claim_event_login", ["winter_login"])
		var ev_again := await ask("claim_event_login", ["winter_login"])
		check(bool(ev_login["ok"]) and Profile.event_login_count("winter_login") == 1 and str(ev_again["error"]) == Backend.ERR_ALREADY, "출석 이벤트: 서버에서 하루 한 번")
	if open_events.has("frost_trial"):
		check(Profile.event_progress("frost_trial", "pull") >= 2, "미션 이벤트: 서버가 센 진행이 게임에 들어옴")
		var ev_not_yet := await ask("claim_event_mission", ["frost_trial", "pulls"])
		check(str(ev_not_yet["error"]) == Backend.ERR_NOT_DONE, "미션 이벤트: 덜 한 것은 서버가 not_done")
	var closed := await ask("claim_event_mission", ["newyear_trial", "battles"])
	check(str(closed["error"]) in [Backend.ERR_CLOSED, Backend.ERR_NOT_DONE], "이벤트: 기간 밖 · 덜 한 것은 서버가 거절 (%s)" % str(closed["error"]))

	var named := await ask("set_nickname", ["끝까지용사"])
	check(bool(named["ok"]), "닉네임 저장")

	Backend.start_battle("", EndlessPlan.MODE)
	var endless_wait := 0.0
	var old_battle := http._battle_id
	while http._battle_id == old_battle and endless_wait < 3.0:
		await get_tree().process_frame
		endless_wait += get_process_delta_time()
	check(http._battle_id == "", "긴 밤: 1-10 을 깨기 전에는 서버가 무한 모드 시작을 막음")

	var box := await ask("mail_list", [])
	var welcome_mail := (box.get("mails", []) as Array).filter(func(m: Dictionary) -> bool: return str(m["kind"]) == "welcome")
	check(bool(box["ok"]) and welcome_mail.size() == 1 and int((welcome_mail[0] as Dictionary)["expires"]) > int(Time.get_unix_time_from_system()), "우편함: 서버의 환영 선물 우편 (기한은 유닉스 초로)")
	var coins_before_mail := Profile.currency("coins")
	var got_mail := await ask("claim_mail", [int((welcome_mail[0] as Dictionary)["id"])])
	check(bool(got_mail["ok"]) and Profile.currency("coins") == coins_before_mail + int((GameDB.bal("mail.welcome", {}) as Dictionary)["coins"]) and Profile.mail_unclaimed() == 0,
			"우편함: 서버에서 받기 → 보상 · 남은 수 0")
	var my_invite := await ask("invite_info", [])
	var my_code := str(my_invite.get("code", ""))
	check(bool(my_invite["ok"]) and my_code.length() == 8 and bool(my_invite["can_redeem"]), "친구 초대: 서버의 내 코드 %s" % my_code)
	var self_try := await ask("redeem_invite", [my_code])
	check(str(self_try["error"]) == "self", "친구 초대: 내 코드는 self")
	Backend.use_mode(Backend.MODE_HTTP, url, FRIEND_SESSION)
	var friend_join := await ask("redeem_invite", [my_code.to_lower()])
	check(bool(friend_join["ok"]) and str(friend_join["inviter"]) == "끝까지용사" and Profile.mail_unclaimed() >= 2, "친구 초대: 다른 기기가 코드 등록 → 친구 우편 (초대한 사람 이름)")
	Backend.use_mode(Backend.MODE_HTTP, url, SESSION_PATH)
	http = Backend.impl()
	var after_invite := await ask("invite_info", [])
	var inbox := await ask("mail_list", [])
	var keys := (inbox.get("mails", []) as Array).map(func(m: Dictionary) -> String: return str((m["title"] as Dictionary).get("key", "")))
	check(int(after_invite["friends"]) == 1 and keys.has("mail.inviter.title") and keys.has("mail.milestone.title"), "친구 초대: 초대한 사람에게 보상 · 1명 달성 우편 %s" % str(keys))
	var all_mail := await ask("claim_all_mail", [])
	check(bool(all_mail["ok"]) and int(all_mail["count"]) >= 2 and Profile.mail_unclaimed() == 0, "우편함: 모두 받기 (%d통)" % int(all_mail.get("count", 0)))

	GameDB.balance["backend"]["timeout_sec"] = 2.0
	var plays_before := int(Profile.stat("plays"))
	Backend.start_battle("forest_1")
	var before_id := http._battle_id
	waited = 0.0
	while http._battle_id == before_id and waited < WAIT_SEC:
		await get_tree().process_frame
		waited += get_process_delta_time()
	http.base_url = "http://127.0.0.1:9"
	var cut := await ask("report_battle", ["forest_1", false, { "survived_sec": 2.0, "kills": 1, "gold_earned": 2, "circle_ratio": 0.0 }])
	check(str(cut["error"]) == Backend.ERR_OFFLINE and http.pending_reports() == 1, "끊긴 채 끝난 판의 결과는 기기에 남김 (%s)" % str(cut["error"]))
	http.base_url = url
	await ask("sync", [])
	waited = 0.0
	while http.pending_reports() > 0 and waited < WAIT_SEC:
		await get_tree().process_frame
		waited += get_process_delta_time()
	check(http.pending_reports() == 0 and int(Profile.stat("plays")) == plays_before + 1, "다시 연결되면 sync 가 밀린 결과를 보내 기록됨 (판 %d)" % int(Profile.stat("plays")))

	var coins_now := Profile.currency("coins")
	Backend.use_mode(Backend.MODE_HTTP, url, SESSION_PATH)
	var http2: HttpBackend = Backend.impl()
	check(http2.logged_in() and http2.device_id() == http.device_id(), "다시 켜도 같은 기기 · 토큰")
	var state_check := await ask("ranking", ["stars"])
	check(bool(state_check["ok"]) and Profile.currency("coins") == coins_now, "다시 켠 뒤에도 같은 계정 (코인 %d)" % Profile.currency("coins"))

	var gone := await ask("delete_account", [])
	check(bool(gone["ok"]) and Profile.currency("coins") == 0 and not (Backend.impl() as HttpBackend).logged_in(), "계정 삭제 → 기기 세이브 처음으로 · 토큰 지움")
	var fresh := await ask("pull", ["character", 1])
	check(bool(fresh["ok"]) and bool(fresh["free"]), "지운 뒤 같은 기기로 새 계정 (오늘 무료 뽑기 다시)")
	await _accounts(url)

	Backend.use_mode(Backend.MODE_HTTP, "http://127.0.0.1:9", SESSION_PATH)
	var offline := await ask("pull", ["character", 1])
	check(str(offline["error"]) == Backend.ERR_OFFLINE, "서버가 없으면 한 번 더 해 보고 offline (%s)" % str(offline["error"]))

	Backend.use_mode(Backend.MODE_LOCAL)
	SignIn.test_subject = ""
	print("결과: 통과 %d / 실패 %d" % [_passes, _fails])
	get_tree().quit(_fails)


## 가진 것 전부의 수 (합치기 전후 비교)
func _owned_total() -> int:
	var total := 0
	var owned: Variant = (Profile.data.get("gacha", {}) as Dictionary).get("owned", {})
	if owned is Dictionary:
		for pool: Variant in owned:
			for item: Variant in ((owned as Dictionary)[pool] as Dictionary):
				total += int(((owned as Dictionary)[pool] as Dictionary)[item])
	return total


## 계정 잇기: SESSION_PATH 는 바로 앞에서 무료 뽑기를 한 '진행이 있는 게스트'
func _accounts(url: String) -> void:
	SignIn.test_subject = "e2e%d" % Time.get_ticks_usec()
	Backend.use_mode(Backend.MODE_HTTP, url, MAIN_SESSION)
	var info := await ask("account_info", [])
	check(bool(info["ok"]) and bool((info["account"] as Dictionary)["guest"]) and ((info["account"] as Dictionary)["available"] as Array).has("test"),
			"계정: 새 기기는 게스트 · 개발 서버는 test 로그인을 받는다 %s" % str(info.get("error", "")))
	var linked := await ask("link_account", ["test"])
	check(str(linked.get("result", "")) == "linked" and not bool((linked["account"] as Dictionary)["guest"]), "계정: test 로그인 연결 → 본 계정 %s" % str(linked.get("error", "")))
	await ask("pull", ["character", 1])
	(Profile.data["weapons"] as Dictionary)["e2e_hero"] = "e2e_weapon"
	Profile.data["hero_deck"] = ["e2e_tower"]
	var saved := await _loadout_saved("e2e_weapon")
	check(saved, "장착 저장: 바꾼 장착이 몇 초 안에 서버로")
	var main_total := _owned_total()
	var made := await ask("make_transfer_code", [])
	var code := str(made.get("code", ""))
	check(bool(made["ok"]) and code.length() == 19 and bool((made["account"] as Dictionary)["transfer_code"]), "계정: 인계 코드 %s" % code)

	Backend.use_mode(Backend.MODE_HTTP, url, SESSION_PATH)
	await ask("sync", [])
	var guest_total := _owned_total()
	var asked := await ask("link_account", ["test"])
	var conflict: Dictionary = asked.get("conflict", {})
	check(str(asked.get("result", "")) == "conflict" and bool(conflict.get("guest", false)) and bool(conflict.get("can_merge", false))
			and int((conflict.get("other", {}) as Dictionary).get("heroes", 0)) >= 1, "계정: 진행이 있는 게스트가 그 로그인 → 고르기 (두 계정 요약)")
	var merged := await ask("resolve_account", [str(conflict.get("ticket", "")), "merge"])
	check(str(merged.get("result", "")) == "merged" and _owned_total() == main_total + guest_total and ((merged["account"] as Dictionary)["providers"] as Array).has("test"),
			"계정: 합치기 → 가진 것이 더해지고 이 기기는 본 계정 (%d + %d = %d)" % [main_total, guest_total, _owned_total()])

	Backend.use_mode(Backend.MODE_HTTP, url, NEW_PHONE)
	var moved := await ask("use_transfer_code", [code.to_lower().replace("-", " ")])
	check(str(moved.get("result", "")) == "switched" and _owned_total() == main_total + guest_total and not bool((moved["account"] as Dictionary)["transfer_code"]),
			"계정: 새 폰(빈 게스트)에서 인계 코드 → 묻지 않고 옮김 · 코드는 없어짐 %s" % str(moved.get("error", "")))
	check(str((Profile.data["weapons"] as Dictionary).get("e2e_hero", "")) == "e2e_weapon" and Profile.data["hero_deck"] == ["e2e_tower"],
			"장착 저장: 새 폰으로 옮기면 장착 · 출전 덱이 따라온다 (합치기 뒤에도 본 계정 것)")
	var again := await ask("use_transfer_code", [code])
	check(str(again["error"]) == "self" or str(again["error"]) == "not_found", "계정: 쓴 인계 코드는 다시 못 쓴다 (%s)" % str(again["error"]))

	var lost: Array[int] = []
	var on_lost := func() -> void: lost.append(1)
	Backend.account_lost.connect(on_lost)
	Backend.use_mode(Backend.MODE_HTTP, url, MAIN_SESSION)
	var old_phone := await ask("account_info", [])
	check(bool(old_phone["ok"]) and bool((old_phone["account"] as Dictionary)["guest"]) and lost.size() == 1 and _owned_total() == 0,
			"계정: 인계 뒤 옛 기기는 로그아웃 → 다시 켜면 새 게스트 · 세이브를 비우고 account_lost (%d)" % lost.size())
	Backend.account_lost.disconnect(on_lost)
