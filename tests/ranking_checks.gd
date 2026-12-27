## 랭킹 (docs/RANKING.md · game/app/ranking_sheet.gd · Backend.ranking): 표기(보스 ms · 상위 % · 남은 시간 · 주 끝) ·
## 닉네임 금칙어 (서버 server/test/ranking.test.ts 와 같은 예) · http 요청 주소와 답 모양 · local 은 offline · 무한 모드 시작에 용사 ·
## 창: 칸 3개 · 기간 알약 · 위 줄 · 내 주변 · 숨김 · 순위 밖 · 빈 판 · 오류 · 이번 주 남은 시간 · 지난주 정산 줄 · 설정 창의 금칙어 안내.
## 실제 서버로 끝까지는 tests/server_e2e.gd (python tools/verify/server_e2e.py).
extends RefCounted

const NicknameRules := preload("res://game/net/nickname_rules.gd")


## 응답을 손에 쥔 HttpBackend: 보낸 주소 · 본문을 모으고 정해 둔 결과를 바로 돌려준다 (네트워크 없음)
class FakeHttp extends HttpBackend:
	var paths: Array[String] = []
	var sent: Array[Dictionary] = []
	var replies: Array[Dictionary] = []

	func _send(_method: int, path: String, body: Dictionary, done: Callable, _attempt: int = 0, _authed: bool = true, _request_owner := "") -> void:
		paths.append(path)
		sent.append(body)
		done.call(replies.pop_front() if not replies.is_empty() else { "ok": true, "error": "" })


## 정해 둔 순위 답을 주는 local: 창을 시험하는 동안 Backend 의 구현 자리에 둔다
class FakeBoard extends LocalBackend:
	var reply := {}
	var asked: Array = []
	var report_error := ""

	func ranking(board: String, period: String, done: Callable) -> void:
		asked.append([board, period])
		done.call(reply.duplicate(true))

	func report_name(board: String, period: String, ref: String, done: Callable) -> void:
		asked.append([board, period, ref])
		done.call({ "error": report_error })


func run(check: Callable, root: Node) -> void:
	_format(check)
	_nickname(check)
	_backend(check)
	await _sheet(check, root)


func _format(check: Callable) -> void:
	check.call(RankingSheet.boss_clock(77000) == "1:17.00" and RankingSheet.boss_clock(61234) == "1:01.23" and RankingSheet.boss_clock(0) == "0:00.00",
			"랭킹 표기: 보스 기록은 분:초.백분의 일초 (%s)" % RankingSheet.boss_clock(61234))
	check.call(RankingSheet.top_percent(1, 1000) == 1 and RankingSheet.top_percent(57, 120) == 48 and RankingSheet.top_percent(300, 300) == 100
			and RankingSheet.top_percent(0, 10) == 0 and RankingSheet.top_percent(5, 0) == 0, "랭킹 표기: 상위 % = 순위 ÷ 전체를 올림, 1 ~ 100 (모르면 0)")
	check.call(RankingSheet.time_left(2 * 86400 + 4 * 3600 + 5) == T.t("ranking.left_dh", [2, 4]) and RankingSheet.time_left(3 * 3600 + 1200) == T.t("ranking.left_hm", [3, 20])
			and RankingSheet.time_left(30) == T.t("ranking.left_m", [1]), "랭킹 표기: 남은 시간 = 일 · 시간 / 시간 · 분 / 분 (1분 아래는 1분)")
	var sunday_late := Time.get_unix_time_from_datetime_string("2026-12-20T14:59:00")
	var monday := Time.get_unix_time_from_datetime_string("2026-12-20T15:00:00")
	check.call(RankingSheet.week_left(sunday_late) == 60 and RankingSheet.week_left(monday) == 7 * 86400,
			"랭킹: 이번 주는 서버 날짜(UTC+9) 월요일 0시에 끝난다 — 한국 일요일 23:59 = 1분 남음 (서버 weekEnd 와 같은 예)")


func _nickname(check: Callable) -> void:
	check.call(NicknameRules.key(" Ｆ.u-c_k 1 ") == "fuck" and NicknameRules.key("꼬마 용사") == "꼬마용사" and NicknameRules.key("a\\b") == "ab",
			"닉네임 정리: 전각 → 반각 · 소문자 · 빈칸 · 기호(역슬래시 포함) · 숫자 빼기 (서버와 같은 예)")
	var wrong := []
	for bad: String in ["씨 발", "ｆｕｃｋ", "s.h.i.t", "운영자123", "GM", "g m", "병1신"]:
		if not NicknameRules.banned(bad):
			wrong.append(bad)
	for fine: String in ["꼬마 용사", "GMaster", "용사123", "", "별빛"]:
		if NicknameRules.banned(fine):
			wrong.append(fine)
	check.call(wrong.is_empty(), "닉네임 금칙어: 들어 있으면 막고(banned), 전체가 같으면 막는다(reserved) — 서버 ranking.test.ts 와 같은 예 %s" % [wrong])
	var before := str(Profile.data.get("nickname", ""))
	var box := {}
	Backend.set_nickname("시 발 놈", func(r: Dictionary) -> void: box["r"] = r)
	check.call(str((box["r"] as Dictionary)["error"]) == Backend.ERR_NICKNAME_BANNED and str(Profile.data.get("nickname", "")) == before,
			"닉네임: local 도 금칙어는 저장하지 않는다 (nickname_banned)")
	check.call(NetText.error(Backend.ERR_NICKNAME_BANNED) == T.t("settings.nickname_banned"), "닉네임: 금칙어 오류는 안내 글로 (net.failed 아님)")


func _backend(check: Callable) -> void:
	var box := {}
	Backend.ranking("boss", "week", func(r: Dictionary) -> void: box["r"] = r)
	var local: Dictionary = box["r"]
	check.call(not Backend.is_online() and str(local["error"]) == Backend.ERR_OFFLINE and (local["top"] as Array).is_empty() and (local["around"] as Array).is_empty(),
			"랭킹: local 은 순위가 없다 → offline (내 기록은 창이 폰에서)")
	var http := FakeHttp.new()
	var got: Array[Dictionary] = []
	var keep := func(r: Dictionary) -> void: got.append(r)
	http.replies = [{ "ok": true, "error": "", "board": "boss:bell_warden:normal:3:2026-W52", "total": 120, "ends_in": 3600,
			"top": [{ "rank": 1, "nickname": "가", "score": 77000, "tiebreak": 0.9, "class_id": "mage", "me": false },
				{ "rank": 2, "nickname": "나", "score": 80000, "tiebreak": 0.5, "class_id": "nope", "me": false }],
			"me": { "rank": 57, "score": 90000, "tiebreak": 0.4, "class_id": "swordsman", "me": true },
			"around": [{ "rank": 56, "nickname": "다", "score": 89000, "tiebreak": 0.1, "class_id": "", "me": false }, "깨진 줄"] },
		{ "ok": true, "error": "", "board": "endless:2026-W52", "top": [], "me": { "rank": 0, "score": 300, "hidden": true } }]
	http.ranking("boss", "week", keep)
	http.ranking("endless", "week", keep)
	check.call(http.paths[0] == "/v1/ranking?board=boss&period=week&limit=%d" % int(GameDB.bal("ranking.rows", 50)), "랭킹 http: 판 · 기간 · 줄 수를 주소로 (%s)" % http.paths[0])
	var first := got[0]
	var top: Array = first["top"]
	check.call(int(first["total"]) == 120 and int(first["ends_in"]) == 3600 and top.size() == 2 and str((top[0] as Dictionary)["class_id"]) == "mage"
			and str((top[1] as Dictionary)["class_id"]) == "" and is_equal_approx(float((top[0] as Dictionary)["tiebreak"]), 0.9)
			and int((first["me"] as Dictionary)["rank"]) == 57 and (first["around"] as Array).size() == 1,
			"랭킹 http: 답 모양 { total, ends_in, top, me, around } · 모르는 용사는 빈칸 · 깨진 줄은 버림")
	check.call(bool((got[1]["me"] as Dictionary).get("hidden", false)) and (got[1]["around"] as Array).is_empty(), "랭킹 http: 운영자가 뺀 내 기록은 hidden 으로")
	http.replies = [{ "ok": true, "error": "", "top": [{ "rank": 1, "nickname": "가", "ref": "abc" }], "last_week": { "rank": 12, "mailed": true } }, { "ok": false, "error": "too_many_tries" }]
	http.ranking("boss", "week", keep)
	http.report_name("boss", "week", "abc", keep)
	check.call(str(((got[2]["top"] as Array)[0] as Dictionary)["ref"]) == "abc" and int((got[2]["last_week"] as Dictionary)["rank"]) == 12,
			"랭킹 http: 신고할 줄의 표(ref)와 지난주 순위(last_week)를 창까지 넘긴다")
	check.call(http.paths[3] == "/v1/ranking/report" and http.sent[3] == { "board": "boss", "period": "week", "ref": "abc" } and str(got[3]["error"]) == "too_many_tries",
			"닉네임 신고 http: 판 · 기간 · 표를 보내고 오류를 돌려준다")
	http.sent = [{}, {}]
	http.start_battle("", EndlessPlan.MODE, "mage")
	http.start_battle("forest_1", "story", "mage")
	check.call(str(http.sent[2].get("class_id", "")) == "mage" and not http.sent[3].has("class_id"),
			"무한 모드 시작에만 출전 용사를 보낸다 (서버가 보유를 확인해 랭킹 줄 얼굴로)")
	http.free()


## 남의 줄을 누르면 묻고, 신고하면 다시 불러온다 (App Store 지침 1.2)
func _report(check: Callable, sheet: RankingSheet, fake: FakeBoard, top: Array[Dictionary]) -> void:
	var marked: Array[Dictionary] = [top[0].merged({ "ref": "r0" }), top[2].merged({ "ref": "", "me": true })]
	fake.reply = { "error": "", "total": 2, "top": marked, "me": null, "around": [] }
	sheet.show_mode("boss")
	var keys := sheet._board.find_children("*", "Button", true, false)
	check.call(keys.size() == 1 and sheet._hint.visible and sheet.report.text() == "", "닉네임 신고: 남의 줄만 누를 수 있고 (내 줄은 표가 없다) 목록 아래 안내가 보인다")
	(keys[0] as Button).pressed.emit()
	check.call(sheet.report.text() == T.t("ranking.report.ask", ["용사0"]), "닉네임 신고: 누르면 그 이름으로 묻는다 [%s]" % sheet.report.text())
	fake.report_error = "too_many_tries"
	sheet.report.yes.pressed.emit()
	check.call(sheet.report.text() == T.t("ranking.report.many") and not sheet.report.yes.disabled, "닉네임 신고: 하루 상한이면 안내하고 단추가 풀린다")
	fake.report_error = ""
	fake.asked.clear()
	sheet.report.yes.pressed.emit()
	check.call(fake.asked == [["boss", sheet.current_period(), "r0"], ["boss", sheet.current_period()]] and sheet.report.text() == T.t("ranking.report.done"),
			"닉네임 신고: 보낸 뒤 순위를 다시 불러오고 고맙다는 말이 남는다 %s" % [fake.asked])
	sheet.show_mode("endless")
	check.call(sheet.report.text() == "", "닉네임 신고: 다른 칸으로 가면 줄이 닫힌다")
	sheet.show_mode("boss")


func _sheet(check: Callable, root: Node) -> void:
	var fake := FakeBoard.new()
	var real: Object = Backend._impl
	Backend._impl = fake
	var sheet := RankingSheet.new()
	root.add_child(sheet)
	await root.get_tree().process_frame
	var top: Array[Dictionary] = []
	for i: int in 5:
		top.append({ "rank": i + 1, "nickname": "용사%d" % i if i != 1 else "", "score": 77000 + i * 1000, "tiebreak": 0.9 - i * 0.1,
				"class_id": "mage" if i == 0 else "", "me": false })
	var around: Array[Dictionary] = [{ "rank": 56, "nickname": "앞", "score": 99000, "tiebreak": 0.2, "class_id": "", "me": false },
		{ "rank": 57, "nickname": "나", "score": 99500, "tiebreak": 0.3, "class_id": "swordsman", "me": true },
		{ "rank": 58, "nickname": "뒤", "score": 99900, "tiebreak": 0.1, "class_id": "", "me": false }]
	fake.reply = { "error": "", "board": "boss:x", "total": 120, "ends_in": 90000, "top": top, "me": around[1], "around": around,
			"last_week": { "rank": 12, "total": 300, "tier": "top10", "mailed": true } }
	sheet.open()
	check.call(sheet.visible and sheet.current_mode() == RankingSheet.default_mode() and fake.asked.size() == 1, "랭킹 창: 열면 기본 칸으로 한 번 묻는다")
	sheet.show_mode("boss")
	var rows := sheet.board_rows()
	check.call(fake.asked.back() == ["boss", "week"] and (sheet._pills["week"] as Control).visible and rows.size() == 5
			and rows[0] == [T.t("ranking.row", [1, "용사0"]), "1:17.00"] and rows[1][0] == T.t("ranking.row", [2, T.t("profile.default_name")]),
			"랭킹 창 보스: 이번 주부터 · 위 줄 = 순위 · 닉네임(없으면 기본 이름) · 분:초.백분의 일초 %s" % [rows.slice(0, 2)])
	check.call(sheet.rank_text() == T.t("ranking.me", [57]) + "  ·  " + T.t("ranking.top_pct", [48]) and sheet.note_text() == T.t("ranking.resets", [RankingSheet.time_left(90000)]),
			"랭킹 창: 내 순위 · 상위 %% · 이번 주 초기화까지 남은 시간 (서버 값) [%s] [%s]" % [sheet.rank_text(), sheet.note_text()])
	var near := sheet.around_rows()
	check.call(near.size() == 3 and near[1] == [T.t("ranking.row", [57, "나"]), "1:39.50"], "랭킹 창: 50위 밖이면 내 앞뒤 줄 (내 주변) %s" % [near])
	var faces := sheet._board.get_child(0).find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n.has_meta("class_id"))
	var plain := sheet._board.get_child(2).find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n.has_meta("class_id"))
	check.call(faces.size() == 1 and str(faces[0].get_meta("class_id")) == "mage" and plain.size() == 1 and str(plain[0].get_meta("class_id")) == str(GameDB.bal("gacha.starter_class", "")),
			"랭킹 창: 줄마다 기록을 세운 용사 얼굴 (모르면 처음 용사)")
	var detail := sheet._board.get_child(0).find_children("*", "Label", true, false).map(func(n: Node) -> String: return (n as Label).text)
	check.call(T.t("ranking.stone", [90]) in detail, "랭킹 창 보스: 닉네임 아래 남은 수호석 (동점 비교 값) %s" % [detail])
	check.call(sheet.last_week_text() == T.t("ranking.last_week", [12]), "랭킹 창 이번 주: 지난주 정산 순위 · 보상 우편 한 줄 [%s]" % sheet.last_week_text())

	(sheet._pills["all"] as Button).pressed.emit()
	check.call(fake.asked.back() == ["boss", "all"] and sheet.current_period() == "all" and sheet.note_text() == T.t("ranking.boss_note") and sheet.last_week_text() == "",
			"랭킹 창: [역대] 알약 → 역대 판, 오른쪽 글은 겨루는 방법, 지난주 줄은 없음")
	fake.reply = { "error": "", "total": 3, "ends_in": 0, "top": [{ "rank": 1, "nickname": "긴밤", "score": 690.0, "tiebreak": 40, "class_id": "", "me": true }],
			"me": { "rank": 1, "score": 690.0, "tiebreak": 40, "class_id": "", "me": true }, "around": [] }
	(sheet._chips["endless"] as Button).pressed.emit()
	var endless_rows := sheet.board_rows()
	var endless_labels := sheet._board.get_child(0).find_children("*", "Label", true, false).map(func(n: Node) -> String: return (n as Label).text)
	check.call(fake.asked.back() == ["endless", "all"] and endless_rows.size() == 1 and endless_rows[0][1] == EndlessPlan.clock(690.0)
			and T.t("endless.ring", [12]) in endless_labels and sheet.around_rows().is_empty() and sheet.rank_text().begins_with(T.t("ranking.me", [1])),
			"랭킹 창 무한 모드: 고른 기간을 이어서 · 버틴 시간 + 닉네임 아래 고리 · 위 줄 안이면 내 주변 없음 %s" % [endless_labels])
	(sheet._chips["story"] as Button).pressed.emit()
	check.call(fake.asked.back() == ["stars", "all"] and not (sheet._pills["week"] as Control).visible and sheet.note_text() == T.t("ranking.story_note") and sheet.rows().size() == 4,
			"랭킹 창 이야기: 별 판(역대만) · 기간 알약 없음 · 내 기록 4줄")

	_report(check, sheet, fake, top)
	fake.reply = { "error": "", "total": 5, "top": top, "me": null, "around": [] }
	sheet.show_mode("boss")
	check.call(sheet.rank_text() == T.t("ranking.unranked"), "랭킹 창: 이 판에 내 기록이 없으면 '순위 밖'")
	fake.reply = { "error": "", "total": 5, "top": top, "me": { "rank": 0, "score": 1, "hidden": true }, "around": [] }
	sheet.show_mode("boss")
	check.call(sheet.rank_text() == T.t("ranking.hidden"), "랭킹 창: 운영자가 뺀 기록은 본인에게 '확인 중'")
	fake.reply = { "error": "", "total": 0, "top": [], "me": null, "around": [] }
	sheet.show_mode("boss")
	check.call(sheet._board_note.text == T.t("ranking.empty") and not sheet._scores.visible, "랭킹 창: 빈 판 안내")
	fake.reply = { "error": "server", "top": [], "me": null, "around": [] }
	sheet.show_mode("boss")
	check.call(sheet._board_note.text == NetText.error("server") and sheet._retry.visible, "랭킹 창: 서버 오류는 안내 + 다시 불러오기")
	sheet._period = "week"
	sheet.show_mode("boss")
	check.call(sheet.note_text() == T.t("ranking.resets", [RankingSheet.time_left(RankingSheet.week_left(int(Time.get_unix_time_from_system())))]),
			"랭킹 창: 서버 답이 없으면 이번 주 남은 시간은 이 기기 시계로")
	check.call(sheet.last_week_text() == "", "랭킹 창: 오류면 지난주 줄도 없음")
	fake.reply = { "error": "", "total": 0, "ends_in": 5000, "top": [], "me": null, "around": [], "last_week": { "rank": 40, "total": 41, "tier": "", "mailed": false } }
	sheet.show_mode("boss")
	check.call(sheet.last_week_text() == T.t("ranking.last_week_plain", [40]) and sheet._board_note.text == T.t("ranking.empty"),
			"랭킹 창: 월요일 아침 빈 이번 주 판에도 지난주 줄 (보상 없는 구간이면 순위만) [%s]" % sheet.last_week_text())

	Backend._impl = real
	sheet.queue_free()
	await root.get_tree().process_frame
