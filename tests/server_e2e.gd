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
const RAID_SESSION := "user://e2e_raid_session.json"
const DRAGON_SESSION := "user://e2e_dragon_session.json"
const WAIT_SEC := 15.0
const CouponPanel := preload("res://game/app/coupon_panel.gd")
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
	for path: String in [PROFILE_PATH, SESSION_PATH, FRIEND_SESSION, MAIN_SESSION, NEW_PHONE, RAID_SESSION, DRAGON_SESSION]:
		for suffix: String in ["", SaveStore.BACKUP_SUFFIX, SaveStore.TEMP_SUFFIX, SaveStore.KEPT_SUFFIX]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	Profile.open(PROFILE_PATH)
	Backend.use_mode(Backend.MODE_HTTP, url, SESSION_PATH)

	var free := await ask("pull", ["character", 1])
	check(bool(free["ok"]) and bool(free["free"]) and (free["items"] as Array).size() == 1, "로그인 + 오늘 무료 뽑기 1회 %s" % str(free.get("error", "")))
	var http: HttpBackend = Backend.impl()
	check(http.logged_in() and FileAccess.file_exists(SESSION_PATH), "게스트 로그인 토큰을 저장")
	var got := str((free["items"] as Array)[0]["item"]) if bool(free["ok"]) else ""
	check(got != "" and Profile.owned("character", got) >= 1 and Gacha.server_day != "", "서버 상태가 Profile 에 들어옴 (보유 · 서버 날짜 %s)" % Gacha.server_day)

	Legal.agree()
	await ask("sync", [])
	var noted := http._consent_sent
	await get_tree().create_timer(0.5).timeout
	http._consent_sent = ""
	await ask("sync", [])
	check(noted != "" and http._consent_sent == "", "약관 동의가 서버에 남아 다음 상태부터는 다시 보내지 않음")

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

	var rank := await ask("ranking", ["stars", "all"])
	var mine := (rank.get("top", []) as Array).filter(func(r: Dictionary) -> bool: return bool(r["me"]))
	check(bool(rank["ok"]) and str(rank["board"]) == "stars" and mine.is_empty() and rank["me"] == null, "랭킹: 진 판뿐이면 별 순위에 내 줄이 없음")
	var weekly := await ask("ranking", ["endless", "week"])
	check(bool(weekly["ok"]) and str(weekly["board"]).begins_with("endless:") and int(weekly["ends_in"]) > 0 and int(weekly["ends_in"]) <= 7 * 86400,
			"랭킹: 무한 모드 이번 주 판 · 초기화까지 남은 초 (%s)" % str(weekly.get("board", "")))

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

	var rude := await ask("set_nickname", ["운 영 자"])
	check(str(rude["error"]) == Backend.ERR_NICKNAME_BANNED, "닉네임: 금칙어는 서버가 거절 (nickname_banned)")
	var named := await ask("set_nickname", ["끝까지용사"])
	check(bool(named["ok"]), "닉네임 저장")

	Backend.start_battle("", EndlessPlan.MODE)
	var endless_wait := 0.0
	var old_battle := http._battle_id
	while http._battle_id == old_battle and endless_wait < 3.0:
		await get_tree().process_frame
		endless_wait += get_process_delta_time()
	check(http._battle_id == "", "긴 밤: 1-10 을 깨기 전에는 서버가 무한 모드 시작을 막음")
	var locked_raid := await ask("start_raid", ["swordsman"])
	check(locked_raid.get("error") == Backend.ERR_LOCKED and not Backend.raid_pending(), "레이드: 미해금 계정 거절")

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
	check(bool(friend_join["ok"]) and str(friend_join["inviter"]) == "끝까지용사" and not bool(friend_join["paid"]) and Profile.mail_unclaimed() == 1, "친구 초대: 다른 기기가 코드 등록 → 첫 스테이지를 깨기 전에는 환영 우편뿐")
	var all_mail := await ask("claim_all_mail", [])
	check(bool(all_mail["ok"]) and int(all_mail["count"]) == 1 and Profile.mail_unclaimed() == 0, "우편함: 모두 받기 (%d통)" % int(all_mail.get("count", 0)))
	Backend.use_mode(Backend.MODE_HTTP, url, SESSION_PATH)
	http = Backend.impl()
	await ask("sync", [])
	var after_invite := await ask("invite_info", [])
	var inbox := await ask("mail_list", [])
	var keys := (inbox.get("mails", []) as Array).map(func(m: Dictionary) -> String: return str((m["title"] as Dictionary).get("key", "")))
	var waiting: Array = after_invite["list"]
	check(int(after_invite["friends"]) == 0 and waiting.size() == 1 and not bool((waiting[0] as Dictionary)["cleared"]) and not keys.has("mail.inviter.title") and not keys.has("mail.milestone.title"),
			"친구 초대: 친구가 첫 스테이지를 깰 때까지 초대한 사람의 보상도 없다 %s" % str(keys))

	# 쿠폰: 사전예약 5MIN-HEROES(마이그레이션 013, 보석 300 · 용사 소환권 1) + server_e2e.py 가 운영자 API 로 만든 E2E-LATER(시작 전) · E2E-OLD(끝남)
	var gems_before_coupon := Profile.currency("gems")
	var tickets_before_coupon := Profile.tickets("character")
	var coupon := await ask("redeem_coupon", [CouponPanel.normalize(" 5min－heroes ")])
	check(bool(coupon["ok"]) and str(coupon["code"]) == "5MIN-HEROES" and int((coupon["reward"] as Dictionary)["gems"]) == 300 and Profile.mail_unclaimed() == 1,
			"쿠폰: 정리한 코드로 등록 → 보상 우편 한 통 (보상은 서버가 정함) %s" % str(coupon.get("error", "")))
	var coupon_again := await ask("redeem_coupon", ["5MINHEROES"])
	var coupon_later := await ask("redeem_coupon", ["E2E-LATER"])
	var coupon_old := await ask("redeem_coupon", ["E2E-OLD"])
	var coupon_none := await ask("redeem_coupon", ["NO-SUCH-CODE"])
	check(str(coupon_again["error"]) == Backend.ERR_ALREADY and str(coupon_later["error"]) == "not_started" and str(coupon_old["error"]) == "expired"
			and str(coupon_none["error"]) == "not_found", "쿠폰: 같은 계정 already (하이픈 없이 쳐도 같은 쿠폰) · 시작 전 · 끝남 · 없음")
	var dragon_coupon := await ask("redeem_coupon", ["E2E-DRAGON"])
	var listed := (await ask("mail_list", []))["mails"] as Array
	check(int((dragon_coupon["reward"] as Dictionary)["claws"]) == 2 and listed.any(func(m: Dictionary) -> bool: return int(m["claws"]) == 2 and int(m["scales"]) == 5),
			"쿠폰: 용의 발톱 · 비늘 쿠폰이 우편 목록에 재료로 보임")
	var coupon_mail := await ask("claim_all_mail", [])
	check(int(coupon_mail["claws"]) == 2 and Profile.currency("claws") == 2 and Profile.currency("scales") == 5, "우편: 받으면 용의 발톱 · 비늘이 지갑에 들어옴")
	check(bool(coupon_mail["ok"]) and Profile.currency("gems") == gems_before_coupon + 300 and Profile.tickets("character") == tickets_before_coupon + 1 and Profile.mail_unclaimed() == 0,
			"쿠폰: 우편에서 받으면 보석 · 뽑기권이 서버 값으로 (%d)" % Profile.currency("gems"))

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
	var state_check := await ask("ranking", ["stars", "all"])
	check(bool(state_check["ok"]) and Profile.currency("coins") == coins_now, "다시 켠 뒤에도 같은 계정 (코인 %d)" % Profile.currency("coins"))

	var gone := await ask("delete_account", [])
	check(bool(gone["ok"]) and Profile.currency("coins") == 0 and not (Backend.impl() as HttpBackend).logged_in(), "계정 삭제 → 기기 세이브 처음으로 · 토큰 지움")
	var fresh := await ask("pull", ["character", 1])
	check(bool(fresh["ok"]) and bool(fresh["free"]), "지운 뒤 같은 기기로 새 계정 (오늘 무료 뽑기 다시)")
	await _accounts(url)
	await _doors(url)
	await _news(url)
	await _raid(OS.get_environment("RAID_E2E_URL"))
	await _dragon(OS.get_environment("RAID_E2E_URL"))

	Backend.use_mode(Backend.MODE_HTTP, "http://127.0.0.1:9", SESSION_PATH)
	var offline := await ask("pull", ["character", 1])
	check(str(offline["error"]) == Backend.ERR_OFFLINE, "서버가 없으면 한 번 더 해 보고 offline (%s)" % str(offline["error"]))

	Backend.use_mode(Backend.MODE_LOCAL)
	SignIn.test_subject = ""
	print("결과: 통과 %d / 실패 %d" % [_passes, _fails])
	get_tree().quit(_fails)


## 세션 파일에 지금 적힌 것 (게임과 같은 길로 읽는다)
func _held(path: String) -> Dictionary:
	return SaveStore.new(path, 1, {}).load_data()


## 입장과 보고를 보낸 직후 앱을 껐다고 가정하고 응답 전 세션 파일로 재시작한다.
func _raid(url: String) -> void:
	if url == "":
		check(false, "레이드: 전용 메모리 서버가 없음")
		return
	JsonIO.write(RAID_SESSION, { "device_id": "raid-e2e-device-local" })
	Backend.use_mode(Backend.MODE_HTTP, url, RAID_SESSION)
	await ask("sync", [])
	var start := {}
	Backend.start_raid("swordsman", func(r: Dictionary) -> void: start.merge(r))
	var awaiting_start: Dictionary = JsonIO.read(RAID_SESSION)["data"]
	var held_start: Dictionary = _held(RAID_SESSION).get("raid_start", {})
	var second_start := await ask("start_raid", ["swordsman"])
	check(second_start.get("error") == Backend.ERR_BUSY and not held_start.is_empty(), "레이드: 승인 전 저장과 중복 입장 차단")
	while start.is_empty():
		await get_tree().process_frame
	check(start.get("ok", false) and start.get("first_side") == "left" and start.get("rules_version") == int(GameDB.bal("boss.rules_version", 0)),
			"레이드: 판 승인과 첫 방향 %s" % str(start.get("error", "")))
	if not start.get("ok", false):
		return
	JsonIO.write(RAID_SESSION, awaiting_start)
	Backend.use_mode(Backend.MODE_HTTP, url, RAID_SESSION)
	var replayed := await ask("start_raid", ["swordsman"])
	check(replayed.get("replayed", false) and replayed.get("battle_id") == start["battle_id"], "레이드: 승인 유실 후 같은 판 복구")
	var summary := { "mode": "boss", "raid_id": "bell_warden", "difficulty": "normal", "raid_battle_id": start["battle_id"],
			"survived_sec": 80.0, "outcome": "victory", "circle_ratio": 0.875, "hero_ratio": 0.65, "phase": 3,
			"boss_hp": 0, "echoes": 3, "attempts": 3, "kills": 15, "gold_earned": 0,
			"rounds": [{ "pads_ms": [4400], "success": true, "broken": true },
				{ "pads_ms": [36000], "success": true, "broken": true },
				{ "pads_ms": [66000, 69500], "success": true, "broken": true }] }
	var receipt := {}
	Backend.report_battle("", true, summary, func(r: Dictionary) -> void: receipt.merge(r))
	var pending: Dictionary = JsonIO.read(RAID_SESSION)["data"]
	check(Backend.raid_pending() and _held(RAID_SESSION).get("raid_report", {}).has("request_id") and Profile.currency("coins") == 0,
			"레이드: 보고 전 본문 저장, 코인 선지급 없음")
	while receipt.is_empty():
		await get_tree().process_frame
	check(receipt.get("reward") == 600 and receipt.get("new_record", false) and Profile.raid_best_ms() == 80000
			and Profile.currency("coins") == 600 and not Backend.raid_pending(), "레이드: 첫 승리 + 일일 600, 80초 기록 %s" % str(receipt.get("error", "")))
	check(_loot(receipt) == _clear_reward() and _purse() == _clear_reward(), "레이드: 이기면 발톱 · 비늘 · 보석이 영수증과 지갑에 같게 %s" % str(_purse()))
	JsonIO.write(RAID_SESSION, pending)
	Backend.use_mode(Backend.MODE_HTTP, url, RAID_SESSION)
	var restored := Backend.raid_pending()
	await ask("sync", [])
	var book: Dictionary = Profile.data["raid"]
	var version := str(int(start["rules_version"]))
	var record: Dictionary = book.get("records", {}).get(version, {})
	var first_record := record.duplicate()
	check(restored and not Backend.raid_pending() and Profile.currency("coins") == 600 and Profile.raid_reward() == 0
			and record.get("plays") == 1 and record.get("best_ratio") == 0.875 and Profile.stat("plays") == 0 and Profile.stage_stars("forest_10") == 1,
			"레이드: 재시작 후 중복 보고, 전용 기록·수호석 비율 보존과 일반 기록 분리")
	check(_purse() == _clear_reward(), "레이드: 다시 보고해도 발톱 · 비늘 · 보석은 한 번만 %s" % str(_purse()))
	var next := await ask("start_raid", ["swordsman"])
	var http := Backend.impl() as HttpBackend
	http.base_url = "http://127.0.0.1:9"
	summary["raid_battle_id"] = next.get("battle_id", "")
	var cut := await ask("report_battle", ["", true, summary])
	check(next.get("first_side") == "right" and cut.get("error") == Backend.ERR_OFFLINE and Backend.raid_pending(),
			"레이드: 새 판 첫 방향 전환, 끊긴 결과 대기")
	Backend.use_mode(Backend.MODE_HTTP, url, RAID_SESSION)
	await ask("sync", [])
	record = Profile.data["raid"].get("records", {}).get(version, {})
	check(not Backend.raid_pending() and record.get("plays") == 2 and Profile.currency("coins") == 600, "레이드: 미전송 복구 후 같은 날 재승리 추가 지급 없음")
	check(_purse() == _clear_reward(2), "레이드: 코인은 하루 한 번, 발톱 · 비늘 · 보석은 두 번째 승리에도 %s" % str(_purse()))
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.data["raid"] = {}
	Profile.data["wallet"]["coins"] = 0
	var local := await ask("start_raid", ["swordsman"])
	check(local.get("ok", false) and local.get("rules_version") == start.get("rules_version"), "레이드: 로컬과 HTTP 같은 규칙으로 입장")
	summary["raid_battle_id"] = local.get("battle_id", "")
	var result := await ask("report_battle", ["", true, summary])
	var again := await ask("report_battle", ["", true, summary])
	check(result.get("ok", false) and result.get("reward") == receipt.get("reward") and result.get("new_record") == receipt.get("new_record"),
			"레이드: 로컬과 HTTP 보상·신기록 일치 %s" % str(result.get("error", "")))
	check(_loot(result) == _loot(receipt), "레이드: 로컬과 HTTP 의 발톱 · 비늘 · 보석 일치 %s" % str(_loot(result)))
	check(again.get("ok", false) and again.get("replayed", false) and again.get("reward") == result.get("reward") and Profile.currency("coins") == 600,
			"레이드: 로컬 중복 영수증 지급 1회")
	var local_record := Profile.RaidRules.record(Profile.data["raid"])
	# JSON을 거친 정수는 float이므로 사전의 원소 타입 대신 각 수치와 필드 구성을 확인한다.
	var expected := { "plays": 1, "wins": 1, "kills": 15, "best_ms": 80000, "best_ratio": 0.875 }
	var matches := local_record.size() == expected.size() and first_record.size() == expected.size()
	for key: String in expected:
		matches = matches and local_record.get(key) == expected[key] and first_record.get(key) == expected[key]
	check(matches, "레이드: 첫 승리 기록 일치 (로컬 %s, HTTP %s)" % [local_record, first_record])
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open(PROFILE_PATH)
	var reloaded := await ask("report_battle", ["", true, summary])
	check(reloaded.get("ok", false) and reloaded.get("replayed", false) and reloaded.get("reward") == result.get("reward")
			and Profile.currency("coins") == 600 and Profile.raid_best_ms() == 80000 and Profile.raid_reward() == 0,
			"레이드: 재시작 후 로컬 영수증과 최고 기록 유지, 중복 지급 없음")


## 영수증 · 지갑 · 표의 발톱, 비늘, 보석을 같은 모양으로 (JSON 을 거친 수는 float 라 int 로)
func _loot(receipt: Dictionary) -> Array[int]:
	return [int(receipt.get("claws", -1)), int(receipt.get("scales", -1)), int(receipt.get("gems", -1))]


func _purse() -> Array[int]:
	return [Profile.currency("claws"), Profile.currency("scales"), Profile.currency("gems")]


func _clear_reward(times := 1) -> Array[int]:
	var one := _loot(GameDB.bal("boss.clear_reward", {}) as Dictionary)
	return [one[0] * times, one[1] * times, one[2] * times]


## 용의 발톱 · 비늘 쓰기: +11 강화와 오로라가 게임이 보여 준 값대로 서버에서 빠지고, 모자라면 까닭을 알고, 다시 켜도 남는다.
## 계정은 server/test/raid_e2e.ts 가 만든다 (+10 검사, 한 번씩 올릴 재료)
func _dragon(url: String) -> void:
	JsonIO.write(DRAGON_SESSION, { "device_id": "dragon-e2e-device-local" })
	Backend.use_mode(Backend.MODE_HTTP, url, DRAGON_SESSION)
	await ask("sync", [])
	var claws := Enhance.claws_needed("character", "swordsman")
	var scales := Aura.scales("character", "swordsman")
	check(Profile.enhance_level("character", "swordsman") == 10 and claws > 0 and Profile.currency("claws") == claws and Profile.currency("scales") == scales,
			"용의 재료: 서버의 발톱 %d · 비늘 %d 이 게임 지갑에" % [Profile.currency("claws"), Profile.currency("scales")])
	var coins := Profile.currency("coins")
	var price := Enhance.cost("character", "swordsman")
	var up := await ask("enhance", ["character", "swordsman"])
	check(up.get("ok", false) and up.get("level") == 11 and Profile.enhance_level("character", "swordsman") == 11 and Profile.currency("claws") == 0
			and Profile.currency("coins") == coins - price, "용의 발톱: +11 강화, 게임이 보여 준 값만큼 빠짐 %s" % str(up.get("error", "")))
	var no_claws := await ask("enhance", ["character", "swordsman"])
	check(no_claws.get("error") == Enhance.ERR_CLAWS and Profile.enhance_level("character", "swordsman") == 11 and Profile.currency("coins") == coins - price,
			"용의 발톱: 모자라면 발톱 때문이라고 알고 코인도 그대로 (%s)" % str(no_claws.get("error", "")))
	coins = Profile.currency("coins")
	price = Aura.coins("character", "swordsman")
	var glow := await ask("raise_aura", ["character", "swordsman"])
	check(glow.get("ok", false) and glow.get("step") == 1 and Aura.step("character", "swordsman") == 1 and Profile.currency("scales") == 0
			and Profile.currency("coins") == coins - price, "용의 비늘: 오로라 1단계, 게임이 보여 준 값만큼 빠짐 %s" % str(glow.get("error", "")))
	var no_scales := await ask("raise_aura", ["character", "swordsman"])
	check(no_scales.get("error") == Aura.ERR_SCALES and Aura.step("character", "swordsman") == 1, "용의 비늘: 모자라면 비늘 때문이라고 안다 (%s)" % str(no_scales.get("error", "")))
	Profile.data["enhance"] = {}
	Backend.use_mode(Backend.MODE_HTTP, url, DRAGON_SESSION)
	await ask("sync", [])
	check(Profile.enhance_level("character", "swordsman") == 11 and Aura.step("character", "swordsman") == 1, "용의 재료: 다시 켜도 +11 과 오로라 1단계가 남는다")


## 운영자가 문을 닫고 연다 (POST /v1/admin/gate)
func _gate(url: String, body: Dictionary) -> void:
	await _post(url, "/v1/admin/gate", body)


func _post(url: String, path: String, body: Dictionary) -> void:
	var req := HTTPRequest.new()
	add_child(req)
	req.request(url + path, ["Content-Type: application/json", "X-Admin-Key: " + OS.get_environment("E2E_ADMIN_KEY")], HTTPClient.METHOD_POST, JSON.stringify(body))
	await req.request_completed
	req.queue_free()


## 소식 · 데이터 패치: 앱과 서버가 같은 지문을 계산하고, 표가 다르면 진짜로 받아서 갈아 끼우고, 공지가 게임까지 온다
func _news(url: String) -> void:
	var feed := Backend.live
	var hash := GameDB.data_hash
	var tuned := GameDB.balance
	await _post(url, "/v1/admin/notices", { "kind": "update", "title": { "ko": "바뀐 점" }, "body": { "ko": "고쳤어요" }, "ends_at": "2099-01-01T00:00:00Z" })
	feed.ask()
	await _until(func() -> bool: return not (feed.news["notices"] as Array).is_empty())
	check(MailSheet.render((feed.news["notices"] as Array)[0]["title"]) == "바뀐 점" and feed.patch.is_empty() and not feed.needs_app, "소식: 공지가 오고, 같은 표면 받지 않는다 (%s)" % hash.left(8))
	LivePatch.home = "user://e2e_live/"
	feed.patching = true
	var files := LivePatch.shipped()
	files["shop.json"] = str(files["shop.json"]).replace("\"price\"", "\"was_price\"") + " "
	GameDB._live = files
	GameDB.data_hash = LivePatch.hash_of(files)
	feed.ask()
	await _until(func() -> bool: return not feed.patch.is_empty())
	check(feed.patch.get("hash", "") == hash and feed.apply() and GameDB.data_hash == hash and not LivePatch.stored().is_empty(), "데이터 패치: 표가 다르면 서버의 묶음을 받아 확인하고 갈아 끼운다")
	LivePatch.drop()
	GameDB.use_live({})
	GameDB.balance = tuned
	check(GameDB.data_hash == hash, "데이터 패치: 앱에 든 표의 지문 = 서버가 말한 지문")


func _until(done: Callable) -> void:
	var waited := 0.0
	while not done.call() and waited < WAIT_SEC:
		await get_tree().process_frame
		waited += get_process_delta_time()


## 싸우는 사이에 점검이 시작되면: 결과가 기기에 남고, 문이 열리면 같은 판이 기록된다. 옛 버전도 같은 길로 막힌다
func _doors(url: String) -> void:
	var http := Backend.impl() as HttpBackend
	Backend.start_battle("forest_1")
	await get_tree().create_timer(2.5).timeout
	var plays := int(Profile.stat("plays"))
	await _gate(url, { "maintenance": true, "until": Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 3600) + "Z" })
	var shut := await ask("report_battle", ["forest_1", false, { "survived_sec": 2.0, "kills": 1, "gold_earned": 2, "circle_ratio": 0.0 }])
	check(str(shut["error"]) == Backend.ERR_OFFLINE and http.pending_reports() == 1 and str(Backend.gate.get("kind", "")) == Backend.GATE_MAINTENANCE and int(Backend.gate["until"]) > 0,
			"문: 점검이 시작되면 끝난 판의 결과를 기기에 남기고 까닭과 시각을 안다 %s" % str(Backend.gate))
	await _gate(url, { "maintenance": false })
	await ask("sync", [])
	var waited := 0.0
	while http.pending_reports() > 0 and waited < WAIT_SEC:
		await get_tree().process_frame
		waited += get_process_delta_time()
	await ask("sync", [])
	check(Backend.gate.is_empty() and http.pending_reports() == 0 and int(Profile.stat("plays")) == plays + 1, "문: 열리면 그 판이 기록된다 (판 %d → %d)" % [plays, int(Profile.stat("plays"))])
	var tag := OS.get_name().to_lower()
	await _gate(url, { "min_android": "99.0.0" })
	var open := await ask("sync", [])
	check(bool(open["ok"]) == (tag != "android"), "문: Android 의 최소 버전은 다른 기기를 막지 않는다 (%s)" % ServerReply.app_tag())
	await _gate(url, { "min_android": "" })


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
			"계정: 인계 뒤 옛 기기는 로그아웃 → 다시 켜면 새 게스트 · 세이브를 비우고 account_lost (%d) · 가진 것 %d · %s" % [lost.size(), _owned_total(), str(old_phone.get("error", old_phone.get("account", {})))])
	Backend.account_lost.disconnect(on_lost)
