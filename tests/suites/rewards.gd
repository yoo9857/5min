## 보상: 출석 · 일일 미션 · 이벤트 · 우편 · 초대 · 첫 클리어 선물 · 쿠폰 · 광고 · 랭킹
extends "res://tests/suite.gd"


func test_attendance() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var days := GameDB.attendance.size()
	check(days == 7 and bool((GameDB.attendance[days - 1] as Dictionary)["big"]), "출석: 표 7일, 마지막 날은 큰 보상")
	Profile.data["attendance"] = { "count": 0, "last_day": "" }
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["gacha"]["tickets"] = {}
	Gacha.date_override = "2026-12-14"
	check(Profile.attendance_ready() and Profile.attendance_next() == 0, "출석: 처음에는 오늘 받을 수 있고 1일 칸부터")
	var box := {}
	Backend.claim_attendance(func(r: Dictionary) -> void: box["r"] = r)
	var first: Dictionary = box["r"]
	check(bool(first["ok"]) and int(first["day"]) == 1 and Profile.currency("coins") == int(GameDB.attendance[0]["coins"]) and not Profile.attendance_ready(),
			"출석: 받으면 1일 보상 지급 · 오늘은 닫힘")
	Backend.claim_attendance(func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_ALREADY and Profile.attendance_count() == 1, "출석: 같은 날 또 받으면 already, 아무것도 안 바뀜")
	var day := 15
	for i: int in days:
		Gacha.date_override = "2026-12-%02d" % day
		day += 2 if i == 1 else 1
		Backend.claim_attendance(func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.attendance_count() == days + 1 and Profile.attendance_next() == 1 and int((box["r"] as Dictionary)["day"]) == 1,
			"출석: 빠진 날이 있어도 이어서, 표를 다 돌면 다시 1일 (누적 %d)" % Profile.attendance_count())
	check(Profile.tickets("part") == 3 and Profile.tickets("character") == 1, "출석: 뽑기권 보상(5일 재료 3장 · 7일 용사 1장)")
	Profile.data["attendance"] = { "count": 2, "last_day": "2026-12-01" }
	Gacha.date_override = "2026-12-14"
	var sheet := AttendanceSheet.new()
	sheet.size = Vector2(720, 1280)
	add_child(sheet)
	await get_tree().process_frame
	sheet.open()
	check(sheet.cell_state(0) == "claimed" and sheet.cell_state(1) == "claimed" and sheet.cell_state(2) == "today" and sheet.cell_state(3) == "later"
			and not sheet.claim_button.disabled and sheet.claim_button.text == T.t("attendance.claim"), "출석 창: 받은 칸 · 오늘 칸 · 남은 칸, [오늘 보상 받기]")
	var claimed := []
	sheet.claimed.connect(func(d: int) -> void: claimed.append(d))
	sheet.claim_button.pressed.emit()
	check(claimed == [3] and sheet.cell_state(2) == "claimed" and sheet.cell_state(3) == "next" and sheet.claim_button.disabled
			and sheet.claim_button.text.begins_with(T.t("attendance.next", [""]).strip_edges()), "출석 창: 받으면 체크 · 내일 칸 · 단추는 다음 보상까지 시간")
	Profile.data["attendance"] = { "count": days - 1, "last_day": "" }
	sheet.refresh()
	(sheet._cells.back() as Button).pressed.emit()
	sheet.claim()
	check(claimed == [3, days] and sheet.cell_state(days - 1) == "claimed" and sheet.cell_state(0) == "claimed"
			and sheet._hint.text == T.t("attendance.restart"), "출석 창: 마지막 칸을 눌러 받으면 오늘은 모두 완료, 연타해도 한 번만 지급")
	Gacha.date_override = "2026-12-15"
	sheet._process(1.1)
	check(sheet.cell_state(0) == "today" and sheet.cell_state(days - 1) == "later" and not sheet.claim_button.disabled,
			"출석 창: 열린 채 다음 날이 되면 첫 칸부터 다시 시작")
	sheet.queue_free()
	Profile.data["attendance"] = { "count": 0, "last_day": "" }
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	check(lobby._battle_page.side_dot("attendance") and not lobby.attendance_open(), "출석: 받을 수 있으면 지도 옆 배지에 빨간 점, 테스트에서는 저절로 안 열림")
	(lobby._battle_page.side_buttons["attendance"] as Button).pressed.emit()
	check(lobby.attendance_open(), "출석: 배지를 누르면 출석 창")
	lobby._attendance.claim()
	check(not lobby._battle_page.side_dot("attendance"), "출석: 받으면 빨간 점이 꺼짐")
	lobby.queue_free()
	await get_tree().process_frame
	Profile.data["attendance"] = { "count": 0, "last_day": "" }
	DevReload.enabled = true
	Lobby._attendance_auto_day = ""
	Profile.set_setting("terms_agreed", "")
	var auto: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	auto.enter({})
	add_child(auto)
	await get_tree().process_frame
	check(auto.consent.visible and not auto.attendance_open(), "약관: 실제 실행에서 아직 동의 전이면 동의 창이 먼저, 출석 창은 미룸")
	auto.consent.agree_button.pressed.emit()
	check(auto.consent.visible and not Legal.agreed() and auto.consent.agree_button.disabled, "약관: 필수 줄을 고르기 전에는 시작 단추가 잠기고 동의가 남지 않음")
	(auto.consent.ticks["terms"] as Button).button_pressed = true
	(auto.consent.ticks["terms"] as Button).pressed.emit()
	check(auto.consent.agree_button.disabled and not auto.consent.all_tick.button_pressed, "약관: 하나만 고르면 아직 잠김")
	(auto.consent.ticks["privacy"] as Button).button_pressed = true
	(auto.consent.ticks["privacy"] as Button).pressed.emit()
	check(not auto.consent.agree_button.disabled and auto.consent.all_tick.button_pressed, "약관: 둘 다 고르면 [모두 동의하기]도 켜지고 시작할 수 있음")
	auto.consent.tick_all(false)
	check(auto.consent.agree_button.disabled, "약관: [모두 동의하기]를 끄면 다시 잠김")
	auto.consent.tick_all(true)
	auto._account._waiting = true
	auto.consent.agree_button.pressed.emit()
	check(not auto.attendance_open() and not auto.consent.visible, "출석: 로그인 창에 다녀오는 동안에는 띄우지 않는다 (곧 다른 계정이 될 수 있다)")
	auto._account._waiting = false
	auto._on_server_state()
	var opened := auto.attendance_open()
	auto.queue_free()
	await get_tree().process_frame
	var again: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	again.enter({})
	add_child(again)
	await get_tree().process_frame
	check(opened and not again.attendance_open() and not again.consent.visible, "출석: 실제 실행에서는 그날 처음 로비에 오면 (동의한 뒤) 저절로 한 번만 열림, 동의 창은 다시 안 뜸")
	again.queue_free()
	await get_tree().process_frame
	DevReload.enabled = false
	Gacha.date_override = ""
	Gacha.server_day = "2000-01-01"
	var follows := Gacha.today() > "2000-01-01"
	Gacha.server_day = "2999-01-01"
	check(follows and Gacha.today() == "2999-01-01", "서버 날짜: 켜 둔 채 자정이 지나면 시계를 따라가고, 서버가 알려 준 날보다 앞으로는 안 감")
	Gacha.server_day = ""
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func test_daily() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Gacha.date_override = "2026-12-20"
	Profile.data["daily"] = {}
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["attendance"] = { "count": 0, "last_day": "" }
	check(GameDB.mission_ids().size() == 7 and Profile.daily_progress("battle") == 0 and not Profile.daily_claimable(), "일일 미션: 7개, 처음에는 진행 0 · 받을 것 없음")
	var box := {}
	Backend.pull("part", 1, func(r: Dictionary) -> void: box["r"] = r)
	Backend.pull("part", 1, func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.daily_progress("pull") == 1 and str((box["r"] as Dictionary)["error"]) == Backend.ERR_SHORT, "일일 미션: 성공한 뽑기만 센다 (무료 1회 O, 코인 모자람 X)")
	Backend.claim_attendance(func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.daily_done("attend") and Profile.daily_claimable(), "일일 미션: 출석을 받으면 '출석 체크 하기' 끝 → 받을 것 있음")
	Backend.report_battle("", true, { "survived_sec": 300.0, "kills": 320, "gold_earned": 600, "circle_ratio": 1.0 }, func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.daily_progress("battle") == 1 and Profile.daily_progress("win") == 1 and Profile.daily_progress("kills") == 320 and Profile.daily_progress("gold") == 600,
			"일일 미션: 전투 결과로 판 · 승리 · 처치 · 골드를 센다")
	Backend.claim_daily("battles", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_NOT_DONE, "일일 미션: 덜 한 미션은 not_done")
	var coins := Profile.currency("coins")
	Backend.claim_daily("kills", func(r: Dictionary) -> void: box["r"] = r)
	check(bool((box["r"] as Dictionary)["ok"]) and Profile.currency("coins") == coins + int(GameDB.missions["kills"]["coins"]) and Profile.daily_claimed("kills"),
			"일일 미션: 받기 → 보상 · 점수")
	Backend.claim_daily("kills", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_ALREADY, "일일 미션: 두 번은 already")
	Backend.claim_daily_chest(0, func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_LOCKED and Profile.daily_points() == 20, "일일 미션: 점수(20)가 모자라면 상자는 locked")
	for id: String in ["attend", "win", "gold"]:
		Backend.claim_daily(id, func(r: Dictionary) -> void: box["r"] = r)
	Backend.claim_daily_chest(0, func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.daily_points() == 60 and bool((box["r"] as Dictionary)["ok"]) and Profile.daily_chest_claimed(0), "일일 미션: 점수 60 → 40점 상자 열림")
	Profile.daily_bump("pull", 2)
	var sheet := DailySheet.new()
	sheet.size = Vector2(720, 1280)
	add_child(sheet)
	await get_tree().process_frame
	sheet.open()
	var order := DailySheet.ordered()
	check(DailySheet.mission_state("pulls") == "ready" and order[0] == "pulls" and order.back() in ["kills", "attend", "win", "gold"]
			and (sheet.buttons["pulls"] as Button).text == T.t("daily.claim") and (sheet.buttons["battles"] as Button).text == T.t("daily.go")
			and (sheet.buttons["kills"] as Button).disabled, "일일 미션 창: 받을 줄이 위 · 받은 줄은 아래, [받기] / [이동] / [완료]")
	var gone := []
	sheet.go_requested.connect(func(e: String) -> void: gone.append(e))
	(sheet.buttons["battles"] as Button).pressed.emit()
	check(gone == ["battle"] and not sheet.visible, "일일 미션 창: [이동] 은 창을 닫고 그 미션을 하러 감")
	sheet.open()
	(sheet.buttons["pulls"] as Button).pressed.emit()
	check(Profile.daily_claimed("pulls") and (sheet.buttons["pulls"] as Button).disabled, "일일 미션 창: [받기] 누르면 받고 줄이 완료로")
	sheet.queue_free()
	Gacha.date_override = "2026-12-21"
	check(Profile.daily_progress("battle") == 0 and Profile.daily_points() == 0 and not Profile.daily_claimed("kills"), "일일 미션: 다음 날이 되면 처음으로")
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	Profile.daily_bump("enhance", 2)
	lobby._refresh_attendance_dot()
	check(lobby._battle_page.side_dot("daily"), "일일 미션: 받을 것이 있으면 [일일 미션] 배지에 빨간 점")
	(lobby._battle_page.side_buttons["daily"] as Button).pressed.emit()
	check(lobby.daily_open(), "일일 미션: 배지를 누르면 창")
	lobby.show_notice("창 위 안내")
	var low := lobby.notice_anchor()
	lobby._daily.visible = false
	lobby.show_notice("평소 안내")
	check(low > 0.5 and lobby.notice_anchor() < 0.5, "로비 안내: 창이 열려 있으면 아래쪽(창 제목을 가리지 않게), 평소에는 위쪽")
	lobby.open_daily()
	(lobby._daily.buttons["attend"] as Button).pressed.emit()
	check(lobby.attendance_open() and not lobby.daily_open(), "일일 미션: 출석 이동 시 출석 창만 열림")
	lobby._attendance.claim()
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not lobby.attendance_open() and lobby.daily_open() and (lobby._daily.buttons["attend"] as Button).text == T.t("daily.claim"),
			"일일 미션: 출석 후 뒤로 가면 갱신된 미션으로 돌아옴")
	Profile.daily_bump("win", 1)
	lobby._daily.refresh()
	lobby._refresh_attendance_dot()
	var badge: Button = lobby._battle_page.side_buttons["daily"]
	check(badge.accessibility_description == T.t("side.ready", [3]), "일일 미션: 바로 받을 수 있는 세 건만 표시")
	lobby._daily.claim_all_button.pressed.emit()
	var wallet := Profile.currency("gems")
	lobby._daily.claim_all()
	check(Profile.daily_points() == 45 and Profile.daily_chest_claimed(0) and not Profile.daily_claimable()
			and not lobby._battle_page.side_dot("daily") and Profile.currency("gems") == wallet and lobby._daily.claim_all_button.disabled,
			"일일 미션: 모두 받기는 새로 열린 40점 상자까지 한 번만 지급하고 배지 해제")
	var daily_frame: Control = lobby._daily.get_meta("side_frame")
	check(daily_frame.receipt.visible and not daily_frame.caption.visible and daily_frame.receipt.text.contains(T.t("daily.collected", [4])),
			"일일 미션: 일괄 수령 내역은 목록과 버튼을 가리지 않도록 제목 자리에 표시")
	(lobby._daily.get_meta("side_close") as Button).pressed.emit()
	lobby.open_daily()
	check(daily_frame.caption.visible and not daily_frame.receipt.visible, "일일 미션: 다시 열면 수령 내역 대신 원래 제목으로 복귀")
	lobby._daily.go_requested.emit("enhance")
	check(lobby.current_tab() == "character", "일일 미션: 강화 [이동] → 캐릭터 탭")
	lobby.queue_free()
	await get_tree().process_frame
	Gacha.date_override = ""
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func test_events() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Gacha.date_override = "2026-12-14"
	Profile.data["events"] = {}
	Profile.data["daily"] = {}
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["gacha"]["tickets"] = {}
	check(Profile.events_open() == ["frost_trial", "winter_login"] and Profile.events_soon() == ["newyear_trial"], "이벤트: 12/14 진행 중 2개 · 곧 시작 1개 (%s / %s)" % [str(Profile.events_open()), str(Profile.events_soon())])
	check(EventSheet.cards() == ["frost_trial", "winter_login", "season:frost", "newyear_trial"], "이벤트 창 카드: 진행 중 → 뽑기 시즌 → 곧 시작 %s" % str(EventSheet.cards()))
	var box := {}
	Backend.pull("part", 1, func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.event_progress("frost_trial", "pull") == 1 and Profile.event_progress("newyear_trial", "pull") == 0, "이벤트: 행동은 열린 미션 이벤트에만 센다 (곧 시작은 X)")
	Gacha.date_override = "2026-12-15"
	check(Profile.event_progress("frost_trial", "pull") == 1 and Profile.daily_progress("pull") == 0, "이벤트: 다음 날에도 이벤트 진행은 남고 일일 미션은 처음으로")
	Backend.claim_event_mission("frost_trial", "pulls", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_NOT_DONE, "이벤트: 덜 한 미션은 not_done")
	Profile.daily_bump("pull", 19)
	Backend.claim_event_mission("frost_trial", "pulls", func(r: Dictionary) -> void: box["r"] = r)
	check(bool((box["r"] as Dictionary)["ok"]) and Profile.tickets("character") == 1 and Profile.event_mission_claimed("frost_trial", "pulls"), "이벤트: 뽑기 20번 → 용사 뽑기권 1장")
	Backend.claim_event_mission("frost_trial", "pulls", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_ALREADY, "이벤트: 같은 미션 두 번은 already")
	Backend.claim_event_mission("newyear_trial", "battles", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_CLOSED, "이벤트: 시작 전 이벤트는 closed")
	var days := (GameDB.event_login["winter_login"] as Array).size()
	for i: int in days:
		Gacha.date_override = "2026-12-%02d" % (16 + i)
		Backend.claim_event_login("winter_login", func(r: Dictionary) -> void: box["r"] = r)
		Backend.claim_event_login("winter_login", func(r: Dictionary) -> void: box["r"] = r)
	Gacha.date_override = "2026-12-30"
	check(Profile.event_login_count("winter_login") == days and not Profile.event_login_ready("winter_login") and Profile.tickets("character") == 4,
			"출석 이벤트: 하루 한 번씩 7일 (같은 날 두 번은 안 됨) · 끝까지 받으면 더 없음 · 7일째 용사 뽑기권 3장")
	Gacha.date_override = "2027-01-15"
	check(Profile.events_open() == ["launch_login", "launch_trial"], "이벤트: 출시일(2027-01-15)에는 출시 이벤트 둘만 열려 있다 %s" % [Profile.events_open()])
	Gacha.date_override = "2099-01-01"
	check(Profile.events_open().is_empty() and not Profile.events_claimable(), "이벤트: 기간이 끝나면 목록에서 빠짐")
	Gacha.date_override = "2026-12-14"
	Profile.data["events"] = {}
	Profile.daily_bump("win", 5)
	var sheet := EventSheet.new()
	sheet.size = Vector2(720, 1280)
	add_child(sheet)
	await get_tree().process_frame
	sheet.open()
	check(sheet.selected == "frost_trial" and sheet.chip_dot("frost_trial") and sheet.chip_dot("winter_login") and not sheet.chip_dot("newyear_trial"),
			"이벤트 창: 받을 것이 있는 첫 카드로 열림 · 칩의 빨간 점")
	check((sheet.buttons["win"] as Button).text == T.t("daily.claim") and (sheet.buttons["battles"] as Button).text == T.t("daily.go"), "이벤트 창: 미션 이벤트 = 미션 줄 [받기] / [이동]")
	(sheet.buttons["win"] as Button).pressed.emit()
	check(Profile.event_mission_claimed("frost_trial", "win") and not sheet.chip_dot("frost_trial"), "이벤트 창: [받기] → 받고 칩 점이 꺼짐")
	sheet.select("winter_login")
	check(sheet.login_button != null and not sheet.login_button.disabled and sheet._cells.size() == days, "이벤트 창: 출석 이벤트 = 날짜 칸 + [오늘 보상 받기]")
	sheet.login_button.pressed.emit()
	check(Profile.event_login_count("winter_login") == 1 and sheet.login_button.disabled, "이벤트 창: 출석 받으면 단추는 내일까지 잠김")
	sheet.select("season:frost")
	var gone := []
	sheet.go_requested.connect(func(a: String) -> void: gone.append(a))
	check(sheet._banner.title_text() == Gacha.season_name(Gacha.season()) and sheet.buttons.has("go_gacha"), "이벤트 창: 뽑기 시즌 카드 = 픽업 + [뽑으러 가기]")
	(sheet.buttons["go_gacha"] as Button).pressed.emit()
	check(gone == ["pull"] and not sheet.visible, "이벤트 창: [뽑으러 가기] → 상점 뽑기로")
	sheet.open("newyear_trial")
	check(sheet._banner.period_text().contains(T.t("event.starts", ["12/28"])) and (sheet.buttons["battles"] as Button).disabled, "이벤트 창: 곧 시작 카드는 D-n · 시작 날 · 잠긴 미리 보기")
	Gacha.date_override = "2027-01-11"
	sheet.open("winter_login")
	sheet.claim_login()
	sheet._process(1.1)
	check(sheet.login_button.disabled and sheet.login_button.text.contains(T.t("event.last")) and not sheet.chip_dot("winter_login"),
			"출석 이벤트: 종료일에 받으면 다음 날까지의 시간을 표시하지 않음")
	Gacha.date_override = "2026-12-14"
	Profile.data["events"]["winter_login"]["login"] = { "count": 1, "last_day": Gacha.today() }
	sheet.queue_free()
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	var quiet := lobby._battle_page.side_dot("event")
	Profile.daily_bump("battle", 10)
	lobby._refresh_attendance_dot()
	check(not quiet and lobby._battle_page.side_dot("event"), "이벤트: 받을 것이 없으면 점 없음, 생기면 [이벤트] 배지에 빨간 점")
	(lobby._battle_page.side_buttons["event"] as Button).pressed.emit()
	check(lobby.events_open(), "이벤트: 배지를 누르면 이벤트 창")
	lobby.queue_free()
	await get_tree().process_frame
	Gacha.date_override = ""
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func test_dragon_mail() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var box := {}
	Profile.data["mail"] = { "items": [], "next_id": 1, "welcomed": true }
	var had := [Profile.currency("claws"), Profile.currency("scales")]
	var dragon := Profile.add_local_mail("admin", { "ko": "보상" }, { "ko": "내용" }, { "claws": 2, "scales": 5 })
	Backend.claim_mail(dragon, func(r: Dictionary) -> void: box["r"] = r)
	check(int((box["r"] as Dictionary)["claws"]) == 2 and Profile.currency("claws") == had[0] + 2 and Profile.currency("scales") == had[1] + 5, "우편함: 용의 발톱 · 비늘도 받는다")
	Profile.add_local_mail("admin", { "ko": "보상" }, { "ko": "내용" }, { "scales": 1 })
	Profile.add_local_mail("admin", { "ko": "보상" }, { "ko": "내용" }, { "scales": 3, "gems": 1 })
	Backend.claim_all_mail(func(r: Dictionary) -> void: box["r"] = r)
	check(int((box["r"] as Dictionary)["scales"]) == 4 and Profile.currency("scales") == had[1] + 9, "우편함: [모두 받기]는 비늘도 더해 알린다")
	check(RewardUi.text({ "claws": 2, "scales": 5 }) == "용의 발톱 2 · 용의 비늘 5" and RewardUi.parts({ "claws": 2, "scales": 5 }).map(func(p: Array) -> String: return p[0]) == ["claw", "scale"], "보상 줄: 용의 발톱 · 비늘 그림과 글")
	Profile.data = saved


func test_mail_invite() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["mail"] = { "items": [], "next_id": 1, "welcomed": false }
	Profile.data["mail_unclaimed"] = 0
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["gacha"]["tickets"] = {}
	var box := {}
	Backend.sync(func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.mail_unclaimed() == 1 and Profile.local_mails().size() == 1, "우편함: 새 세이브에는 환영 선물 우편 한 통 (local)")
	Backend.sync(func(r: Dictionary) -> void: box["r"] = r)
	check(Profile.local_mails().size() == 1, "우편함: 환영 선물은 한 번만")
	Profile.add_local_mail("admin", { "ko": "점검 보상", "en": "Maintenance" }, { "ko": "고마워요" }, { "gems": 100, "items": "character:paladin" })
	Backend.mail_list(func(r: Dictionary) -> void: box["r"] = r)
	var list: Array = (box["r"] as Dictionary)["mails"]
	check(list.size() == 2 and int((list[0] as Dictionary)["id"]) == 2 and MailSheet.render((list[0] as Dictionary)["title"]) == "점검 보상"
			and MailSheet.render((list[1] as Dictionary)["title"]) == T.t("mail.welcome.title"), "우편함: 새것 먼저, 글은 언어별 글 · 글자 표 키 둘 다")
	var welcome_id := int((list[1] as Dictionary)["id"])
	Backend.claim_mail(welcome_id, func(r: Dictionary) -> void: box["r"] = r)
	var welcome: Dictionary = GameDB.bal("mail.welcome", {})
	check(bool((box["r"] as Dictionary)["ok"]) and Profile.currency("coins") == int(welcome["coins"]) and Profile.tickets("character") == 1 and Profile.mail_unclaimed() == 1,
			"우편함: 받기 → 보상 · 남은 수 하나 줄어듦")
	Backend.claim_mail(welcome_id, func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_ALREADY, "우편함: 두 번은 already")
	var paladins := Profile.owned("character", "paladin")
	Backend.claim_all_mail(func(r: Dictionary) -> void: box["r"] = r)
	check(int((box["r"] as Dictionary)["count"]) == 1 and Profile.owned("character", "paladin") == paladins + 1 and Profile.mail_unclaimed() == 0, "우편함: 모두 받기 · 물건(용사)도 지급")
	var sheet := MailSheet.new()
	sheet.size = Vector2(720, 1280)
	add_child(sheet)
	await get_tree().process_frame
	Profile.add_local_mail("admin", { "ko": "새 우편" }, { "ko": "내용" }, { "coins": 10 })
	sheet.open()
	check(sheet.mails().size() == 3 and not (sheet.buttons[3] as Button).disabled and (sheet.buttons[1] as Button).disabled and not sheet.claim_all_button.disabled,
			"우편함 창: 받지 않은 것 [받기] · 받은 것 잠김 · [모두 받기]")
	(sheet.buttons[3] as Button).pressed.emit()
	check(Profile.mail_unclaimed() == 0 and sheet.claim_all_button.disabled, "우편함 창: [받기] 누르면 받고 목록이 다시 그려짐")
	var before := Profile.currency("coins")
	for i: int in MailSheet.PAGE_SIZE + 1:
		Profile.add_local_mail("admin", { "ko": "선물 %d" % i }, { "ko": "내용" }, { "coins": 10 })
	sheet.open()
	check(sheet.buttons.size() == MailSheet.PAGE_SIZE and sheet._prev.disabled and not sheet._next.disabled, "우편함: 첫 쪽의 편지만 생성")
	sheet._next.pressed.emit()
	check(not sheet._prev.disabled and sheet._next.disabled and sheet.buttons.has(4), "우편함: 마지막 쪽에 남은 미수령 편지를 표시")
	sheet.claim_all_button.pressed.emit()
	sheet.claim_all()
	check(Profile.mail_unclaimed() == 0 and Profile.currency("coins") == before + 10 * (MailSheet.PAGE_SIZE + 1)
			and sheet.claim_all_button.disabled, "우편함: 둘째 쪽에서도 전체 편지를 한 번만 지급")
	sheet.queue_free()
	var invite := InviteSheet.new()
	invite.size = Vector2(720, 1280)
	add_child(invite)
	await get_tree().process_frame
	invite.open()
	check(invite.info.is_empty() and invite._status.text == T.t("invite.offline") and invite._steps.get_child_count() == (GameDB.bal("invite.milestones", []) as Array).size(),
			"친구 초대 창: 서버 없이는 안내 한 줄 + 보상 안내만")
	invite._fill({ "code": "ABCD2345", "friends": 3, "list": [{ "nickname": "새친구" }], "redeemed": false, "can_redeem": true, "max_friends": 50,
			"milestones": [{ "friends": 1, "coins": 10000, "sent": true }, { "friends": 3, "gems": 300, "sent": true }, { "friends": 5, "tickets": "character:3", "sent": false }],
			"invitee": { "gems": 300 }, "inviter": { "gems": 200 } })
	check(invite._names.text == T.t("invite.names", ["새친구"]), "친구 초대 창: 첫 스테이지를 깬 친구")
	invite._fill({ "code": "ABCD2345", "friends": 1, "list": [{ "nickname": "막온친구", "cleared": false }, { "nickname": "새친구", "cleared": true }], "redeemed": true, "paid": false, "can_redeem": false })
	check(invite._names.text == T.t("invite.names", ["새친구"]) + "\n" + T.t("invite.names_waiting", ["막온친구"]) and invite._redeem_note.text == T.t("invite.done_waiting"),
			"친구 초대 창: 아직 못 깬 친구는 따로 · 내 선물도 첫 스테이지를 깬 뒤라고 알린다")
	invite._fill({ "code": "ABCD2345", "friends": 3, "list": [], "redeemed": false, "can_redeem": true, "max_friends": 50 })
	var copied := []
	invite.notice_requested.connect(func(t: String) -> void: copied.append(t))
	invite.copy_code()
	check(copied == [T.t("invite.copied")] and InviteSheet.share_text("ABCD2345").contains("ABCD2345") and invite._redeem_row.visible,
			"친구 초대 창: [코드 복사] → 코드가 든 초대 글 · 안내 (창 없는 테스트에는 클립보드가 없다) · 등록 칸 보임")
	invite.code_edit.text = "abcd"
	invite.code_edit.text_changed.emit("abcd")
	check(invite.code_edit.text == "ABCD", "친구 초대 창: 코드는 대문자로")
	invite.code_edit.typed.emit("ㅏ7ㅡ2ㅂㅗ9ㅌ")
	check(not invite.redeem_button.disabled and invite.code_edit.text == "ABCD", "친구 초대: 마지막 글자를 조합하는 중에도 여덟 글자가 차면 등록이 켜진다 (칸의 글은 건드리지 않는다)")
	invite.code_edit.text_changed.emit("ABCD")
	invite._accept_paste(InviteSheet.share_text("Ｋ７Ｍ２－ＱＨ９Ｘ"))
	check(invite.code_edit.text == "K7M2QH9X" and not invite.redeem_button.disabled, "친구 초대: 전체 초대 글의 전각 문자와 구분 기호를 정리")
	invite._accept_paste("abcd")
	check(invite.code_edit.text.is_empty() and invite.redeem_button.disabled, "친구 초대: 붙여넣기 실패 뒤 이전 코드 등록 차단")
	invite.queue_free()
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	Profile.add_local_mail("admin", { "ko": "알림" }, { "ko": "x" }, {})
	lobby._refresh_attendance_dot()
	check(lobby._battle_page.side_dot("mail"), "우편함: 받지 않은 우편이 있으면 [우편함] 배지에 빨간 점")
	(lobby._battle_page.side_buttons["mail"] as Button).pressed.emit()
	(lobby._battle_page.side_buttons["invite"] as Button).pressed.emit()
	check(lobby.mail_open() and lobby.invite_open(), "우편함 · 친구 초대: 배지를 누르면 창")
	lobby.queue_free()
	await get_tree().process_frame
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


## PC 테스터 빌드(내보내기 기능 tester)만 첫 실행 때 지원 우편 한 통 — 붉은 보석 (balance tester.mail), 한 번만. 다른 빌드에는 없다
func test_tester_gift() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var was_tester := TesterGift.enabled
	var gift := int((GameDB.bal("tester.mail", {}) as Dictionary).get("gems", 0))
	Profile.data["mail"] = { "items": [], "next_id": 1, "welcomed": false }
	TesterGift.enabled = false
	Profile.ensure_welcome_mail()
	TesterGift.ensure(Profile.data["mail"])
	check(Profile.local_mails().size() == 1 and not Profile.local_mails().any(func(m: Dictionary) -> bool: return str(m["kind"]) == "tester"),
			"테스터 선물: 일반 빌드에는 테스터 우편이 없음 (환영 선물만)")
	Profile.data["mail"] = { "items": [], "next_id": 1, "welcomed": false }
	TesterGift.enabled = true
	Profile.ensure_welcome_mail()
	TesterGift.ensure(Profile.data["mail"])
	Profile.ensure_welcome_mail()
	TesterGift.ensure(Profile.data["mail"])
	var tester := Profile.local_mails().filter(func(m: Dictionary) -> bool: return str(m["kind"]) == "tester")
	check(gift == 3000 and tester.size() == 1 and int((tester[0] as Dictionary)["gems"]) == gift and Profile.local_mails().size() == 2,
			"테스터 선물: 테스터 빌드는 환영 선물 + 붉은 보석 %d개 우편 한 통 (두 번 불러도 한 통)" % gift)
	if tester.size() == 1:
		var before := Profile.currency("gems")
		Profile.claim_local_mail(int((tester[0] as Dictionary)["id"]))
		check(Profile.currency("gems") == before + gift, "테스터 선물: 받으면 붉은 보석 %d → %d" % [before, Profile.currency("gems")])
	TesterGift.enabled = was_tester
	check(bool(ProjectSettings.get_setting("application/config/use_custom_user_dir.tester", false)) and str(ProjectSettings.get_setting("application/config/custom_user_dir_name.tester", "")) != "" and not bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)),
			"테스터판: 저장 폴더가 따로라 개발용 게임의 세이브를 읽지 않는다")
	Profile.data = saved
	Profile.save_now()


## 얼리 억세스 특전: 스팀 정식판에만 우편 한 통(붉은 보석 1,000 + 황금 날개), 사라지지 않고, 받으면 날개를 저절로 달고 떼면 뗀 채로 남는다
func test_early_gift() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var was := [Edition.steam, Edition.demo, Profile.unlock_all, bool(GameDB.balance["early_access"]["on"]), TesterGift.enabled]
	var fresh := { "items": [], "next_id": 1, "welcomed": true }
	var early := func() -> Array: return Profile.local_mails().filter(func(m: Dictionary) -> bool: return str(m["kind"]) == EarlyGift.KIND)
	Profile.unlock_all = false
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {}, "tickets": {} }
	Profile.data[HeroWings.POOL] = HeroWings.AUTO
	for shape: Array in [[false, false, true, "폰판", false], [true, true, true, "체험판", false], [true, false, false, "특전을 끈 스팀판", false], [true, false, true, "테스터판", true]]:
		Edition.steam = shape[0]
		Edition.demo = shape[1]
		GameDB.balance["early_access"]["on"] = shape[2]
		TesterGift.enabled = shape[4]
		Profile.data["mail"] = fresh.duplicate(true)
		EarlyGift.ensure(Profile.data["mail"])
		check((early.call() as Array).is_empty(), "얼리 억세스 특전: %s에는 없음" % shape[3])
	GameDB.balance["early_access"]["on"] = true
	TesterGift.enabled = false
	Profile.data["mail"] = fresh.duplicate(true)
	EarlyGift.ensure(Profile.data["mail"])
	EarlyGift.ensure(Profile.data["mail"])
	var mails: Array = early.call()
	check(mails.size() == 1 and HeroWings.worn() == "" and HeroWings.owned().is_empty(), "얼리 억세스 특전: 스팀 정식판에 한 통만, 받기 전에는 날개 없음")
	if mails.size() == 1:
		var mail: Dictionary = mails[0]
		check(MailSheet.days_left_text(int(mail["expires"])) == T.t("mail.keep"), "얼리 억세스 특전: 사라지지 않는 우편")
		check(RewardUi.text(mail) == "%s · %s" % [T.t("shop.gems", ["1,000"]), HeroWings.title("golden_wings")], "얼리 억세스 특전: 보석 1,000개 · 황금 날개로 보임 (%s)" % RewardUi.text(mail))
		var told: Array[String] = []
		var hear := func(id: String) -> void: told.append(id)
		Events.wings_changed.connect(hear)
		var before := Profile.currency("gems")
		Backend.claim_all_mail(func(_r: Dictionary) -> void: pass)
		check(Profile.currency("gems") == before + 1000 and HeroWings.worn() == "golden_wings" and told == ["golden_wings"], "얼리 억세스 특전: 받으면 보석이 들어오고 날개를 바로 닮")
		HeroWings.wear("")
		check(HeroWings.worn() == "" and HeroWings.owned() == ["golden_wings"], "날개: 떼면 뗀 채로 남고 가진 것은 그대로")
		HeroWings.wear("golden_wings")
		check(HeroWings.worn() == "golden_wings", "날개: 다시 닮")
		Events.wings_changed.disconnect(hear)
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {}, "tickets": {} }
	HeroWings.wear("golden_wings")
	check(HeroWings.worn() == "", "날개: 없는 날개는 달 수 없음")
	Edition.steam = was[0]
	Edition.demo = was[1]
	Profile.unlock_all = was[2]
	GameDB.balance["early_access"]["on"] = was[3]
	TesterGift.enabled = was[4]
	Profile.data = saved
	Profile.save_now()


## 네이티브 리뷰 플러그인(FiveReview) 흉내: 청한 수를 세고 신호만 낸다
class FakeReview extends Object:
	signal review_done(ok: bool)
	var asked := 0

	func request() -> void:
		asked += 1


## 첫 클리어 축하 선물(balance story.clear_gifts)은 깬 사람 모두에게 한 번, 스토어 리뷰 창(ReviewPrompt)은 그 기기에 있을 때만 따로 — 서로 조건이 아니다 (Play 정책)
func test_clear_gift_review() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["mail"] = { "items": [], "next_id": 1, "welcomed": true }
	Profile.data["story"] = { "stars": {}, "stage": "" }
	Profile.data["paid"] = []
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["gacha"]["tickets"] = {}
	Profile.set_setting(ReviewPrompt.ASKED, false)
	var box := {}
	var win := func(id: String) -> void:
		Backend.report_battle(id, true, { "circle_ratio": 1.0, "survived_sec": 300.0 }, func(r: Dictionary) -> void: box["r"] = r)
	var gifts := func() -> Array:
		return Profile.local_mails().filter(func(m: Dictionary) -> bool: return str(m["kind"]) == "clear")
	win.call("forest_1")
	check((gifts.call() as Array).is_empty(), "첫 클리어 선물: 1-1 에는 없음")
	win.call("forest_2")
	var got: Array = gifts.call()
	check(bool((box["r"] as Dictionary)["first_clear"]) and got.size() == 1 and MailSheet.render((got[0] as Dictionary)["title"]) == T.t("mail.clear.title", ["1-2"]),
			"첫 클리어 선물: 1-2 를 처음 깨면 우편 한 통")
	win.call("forest_2")
	Profile.reset_story()
	win.call("forest_1")
	win.call("forest_2")
	check((gifts.call() as Array).size() == 1, "첫 클리어 선물: 다시 깨도 · 이야기를 처음부터 해도 한 번만")
	var before := [Profile.currency("coins"), Profile.currency("gems"), Profile.tickets("character")]
	Backend.claim_mail(int((got[0] as Dictionary)["id"]), func(r: Dictionary) -> void: box["r"] = r)
	check([Profile.currency("coins"), Profile.currency("gems"), Profile.tickets("character")] == [int(before[0]) + 1000, int(before[1]) + 500, int(before[2]) + 1],
			"첫 클리어 선물: 코인 1000 · 붉은 보석 500 · 용사 소환권 1장")
	check(not ReviewPrompt.due("forest_2"), "리뷰 창: 플러그인이 없는 기기(PC · iOS)에는 없음 (선물은 간다)")
	var fake := FakeReview.new()
	Engine.register_singleton(ReviewPrompt.NATIVE, fake)
	check(ReviewPrompt.due("forest_2") and not ReviewPrompt.due(""), "리뷰 창: 1-2 를 깬 뒤 이기고 돌아왔을 때만")
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "cleared": "forest_2", "notice": "x" })
	add_child(lobby)
	await get_tree().process_frame
	var prompts := lobby.get_children().filter(func(n: Node) -> bool: return n is ReviewPrompt)
	check(prompts.size() == 1, "리뷰 창: 차례가 되면 로비에 붙음")
	var prompt: ReviewPrompt = prompts[0]
	prompt._process(9.0)
	check(fake.asked == 0, "리뷰 창: 지도 연출 · 알림 중에는 기다림")
	lobby._battle_page.stage_map.finish_celebration()
	lobby._notice_t = 0.0
	lobby.open_mail()
	prompt._process(9.0)
	check(fake.asked == 0, "리뷰 창: 우편함이 열려 있으면 기다림")
	lobby._mail.hide()
	prompt._process(9.0)
	await get_tree().process_frame
	check(fake.asked == 1 and not is_instance_valid(prompt), "리뷰 창: 다 끝나면 한 번 청하고 사라짐")
	fake.review_done.emit(false)
	check(ReviewPrompt.due("forest_2"), "리뷰 창: 오류였으면 다음에 다시")
	ReviewPrompt.request()
	fake.review_done.emit(true)
	check(fake.asked == 2 and not ReviewPrompt.due("forest_2"), "리뷰 창: 끝났으면 다시 묻지 않음")
	lobby.queue_free()
	await get_tree().process_frame
	Engine.unregister_singleton(ReviewPrompt.NATIVE)
	fake.free()
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func test_network() -> void:
	preload("res://tests/net_checks.gd").new().run(check)


func test_coupons() -> void:
	await preload("res://tests/coupon_checks.gd").new().run(check, self)


func test_ad_rewards() -> void:
	await preload("res://tests/ad_reward_checks.gd").new().run(check, self)


func test_rankings() -> void:
	await preload("res://tests/ranking_checks.gd").new().run(check, self)
