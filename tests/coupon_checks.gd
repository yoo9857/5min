## 쿠폰 (game/app/coupon_panel.gd · Backend.redeem_coupon): 코드 정리 규칙(서버 coupon.test.ts 와 같은 예) · 입력 칸 · 연타 · 결과 안내 4개 언어 키 ·
## local 은 등록하지 않음 · 끊긴 뒤 다시 누르면 같은 request_id · 보내는 중에는 설정 창이 닫히지 않음 · 등록 뒤 [우편함] 이 로비 우편함을 연다.
## 실제 서버로 끝까지는 tests/server_e2e.gd (python tools/verify/server_e2e.py).
extends RefCounted

const Coupon := preload("res://game/app/coupon_panel.gd")


## 응답을 손에 쥔 HttpBackend: 보낸 본문을 모으고 정해 둔 결과를 바로 돌려준다 (네트워크 없음)
class FakeHttp extends HttpBackend:
	var sent: Array[Dictionary] = []
	var replies: Array[Dictionary] = []

	func _send(_method: int, _path: String, body: Dictionary, done: Callable, _attempt: int = 0, _authed: bool = true, _request_owner := "") -> void:
		sent.append(body)
		done.call(replies.pop_front() if not replies.is_empty() else { "ok": true, "error": "" })


func run(check: Callable, root: Node) -> void:
	_rules(check)
	_backend(check)
	await _panel(check, root)
	await _sheet(check, root)


func _rules(check: Callable) -> void:
	var cases := {
		"  5min-heroes ": "5MIN-HEROES",
		"５ＭＩＮ－ＨＥＲＯＥＳ": "5MIN-HEROES",
		"5MIN\u2013HEROES": "5MIN-HEROES",
		"5MIN\u2212HEROES": "5MIN-HEROES",
		"5MINーHEROES": "5MIN-HEROES",
		"5MINｰHEROES": "5MIN-HEROES",
		"5MIN HEROES\u3000": "5MINHEROES",
		"5MIN\u200b-HEROES\ufeff": "5MIN-HEROES",
		"5min\theroes\n": "5MINHEROES",
	}
	var wrong := []
	for raw: String in cases:
		if Coupon.normalize(raw) != cases[raw]:
			wrong.append([raw, Coupon.normalize(raw)])
	check.call(wrong.is_empty(), "쿠폰 코드 정리: 전각 · 여러 줄표 · 띄어쓰기 · 보이지 않는 글자 · 소문자 (서버 규칙과 같은 예) %s" % [wrong])
	check.call(Coupon.check("5MIN-HEROES") == Coupon.READY and Coupon.check("") == Coupon.EMPTY and Coupon.check(Coupon.normalize("not a code!")) == Coupon.FORMAT
			and Coupon.check("AB-C") == Coupon.SHORT and Coupon.check("A".repeat(Coupon.max_length() + 1)) == Coupon.FORMAT
			and Coupon.check("쿠폰1234") == Coupon.FORMAT and Coupon.check("A".repeat(Coupon.max_length())) == Coupon.READY,
			"쿠폰 코드 검사: 영문 · 숫자 · 하이픈만, 하이픈 빼고 %d글자 이상 · %d글자 이하" % [int(GameDB.bal("coupon.min_length", 4)), Coupon.max_length()])
	check.call(Coupon.available_on(false) and Coupon.available_on(true) == bool(GameDB.bal("coupon.ios_in_game", false)) and not bool(GameDB.bal("coupon.ios_in_game", true)),
			"쿠폰: iOS 는 App Store 3.1.1 결정 전까지 게임 안 입력 칸을 숨긴다 (coupon.ios_in_game = false), 다른 기기는 보인다")
	var keys := ["coupon.redeem", "coupon.sending", "coupon.ready", "coupon.short", "coupon.done", "coupon.offline", "mail.coupon.title", "mail.coupon.body"]
	for key: String in Coupon.ERRORS.values():
		keys.append(key)
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/generated/texts.json"))
	var missing := []
	for key: String in keys:
		var row: Dictionary = (rows as Dictionary).get(key, {}) if rows is Dictionary else {}
		for lang: String in ["ko", "en", "ja", "zh"]:
			if str(row.get(lang, "")).strip_edges().is_empty():
				missing.append(lang + ":" + key)
	check.call(missing.is_empty(), "쿠폰 안내 · 오류 · 우편 글: 4개 언어 칸이 모두 채워짐 %s" % [missing])


func _backend(check: Callable) -> void:
	var box := {}
	Backend.redeem_coupon("5MIN-HEROES", func(r: Dictionary) -> void: box["r"] = r)
	check.call(not Backend.is_online() and str((box["r"] as Dictionary)["error"]) == Backend.ERR_OFFLINE and not bool((box["r"] as Dictionary)["ok"]),
			"쿠폰: local 모드는 등록하지 않는다 (쿠폰 · 보상은 서버 DB 에만) → offline")
	var http := FakeHttp.new()
	var got: Array[Dictionary] = []
	var keep := func(r: Dictionary) -> void: got.append(r)
	http.replies = [{ "ok": false, "error": Backend.ERR_OFFLINE }, { "ok": true, "error": "", "code": "5MIN-HEROES", "mail_id": 7, "reward": { "gems": 300, "tickets": "character:1" } },
			{ "ok": false, "error": "already" }]
	http.redeem_coupon("5MIN-HEROES", keep)
	http.redeem_coupon("5MIN-HEROES", keep)
	http.redeem_coupon("5MIN-HEROES", keep)
	var ids := http.sent.map(func(b: Dictionary) -> String: return str(b["request_id"]))
	check.call(ids.size() == 3 and ids[0] == ids[1] and ids[1] != ids[2] and str(http.sent[0]["code"]) == "5MIN-HEROES",
			"쿠폰 http: 끊겨 결과를 모르면 다시 눌러도 같은 request_id (서버가 처음 결과를 그대로) · 답을 받으면 새 id")
	check.call(got.size() == 3 and str(got[0]["error"]) == Backend.ERR_OFFLINE and str(got[1]["error"]) == "" and int(got[1]["mail_id"]) == 7
			and int((got[1]["reward"] as Dictionary)["gems"]) == 300 and str((got[1]["reward"] as Dictionary)["tickets"]) == "character:1" and str(got[2]["error"]) == "already",
			"쿠폰 http: 결과 모양 { error, code, mail_id, reward }")
	http.redeem_coupon("OTHER-CODE", keep)
	check.call(str(http.sent[3]["request_id"]) not in ids, "쿠폰 http: 다른 코드는 다른 request_id")
	http.free()


func _panel(check: Callable, root: Node) -> void:
	var panel := Coupon.new()
	panel.size = Vector2(640, 900)
	var calls: Array[Array] = []
	panel.submit = func(code: String, done: Callable) -> void: calls.append([code, done])
	root.add_child(panel)
	await root.get_tree().process_frame
	_type(panel, "5min-heroes")
	check.call(panel.code_edit.text == "5MIN-HEROES" and _said(panel) == T.t("coupon.offline") and panel.redeem_button.disabled,
			"쿠폰 칸 (local): 대문자로 정리 · 서버 연결 안내 · [등록하기] 잠김")
	panel.redeem()
	check.call(calls.is_empty() and _said(panel) == T.t("coupon.offline"), "쿠폰 칸 (local): 눌러도 보내지 않는다")
	Backend._mode = Backend.MODE_HTTP
	panel.refresh()
	check.call(not panel.redeem_button.disabled and _said(panel) == T.t("coupon.ready") and panel.redeem_button.text == T.t("coupon.redeem"),
			"쿠폰 칸 (서버): 올바른 코드면 [등록하기] 열림 · 안내")
	_type(panel, "5min heroes")
	check.call(panel.code_edit.text == "5MINHEROES" and panel.code_edit.caret_column == 10, "쿠폰 칸: 띄어쓰기를 빼고 커서는 끝 글자 뒤에")
	_type(panel, "5MIN!")
	check.call(panel.redeem_button.disabled and _said(panel) == T.t("coupon.format"), "쿠폰 칸: 영문 · 숫자 · 하이픈 밖의 글자는 바로 안내, [등록하기] 잠김")
	_type(panel, "AB")
	check.call(panel.redeem_button.disabled and _said(panel) == T.t("coupon.hint"), "쿠폰 칸: 짧은 코드는 치는 중이면 안내만 (오류 색 아님)")
	panel.redeem()
	check.call(calls.is_empty() and _said(panel) == T.t("coupon.short"), "쿠폰 칸: 짧은 코드로 등록하면 안내하고 보내지 않는다")
	panel._paste("not a code!")
	check.call(panel.code_edit.text == "AB" and _said(panel) == T.t("coupon.format"), "쿠폰 붙여넣기: 틀린 글자는 안내만, 칸은 그대로")
	panel._paste("  ")
	check.call(_said(panel) == T.t("coupon.empty"), "쿠폰 붙여넣기: 빈 클립보드 안내")
	panel._paste("x1")
	check.call(_said(panel) == T.t("coupon.short"), "쿠폰 붙여넣기: 짧은 코드 안내")
	panel._paste("５ｍｉｎ－ｈｅｒｏｅｓ")
	check.call(panel.code_edit.text == "5MIN-HEROES" and not panel.redeem_button.disabled, "쿠폰 붙여넣기: 전각 코드도 정리해서 칸에")
	panel.redeem()
	panel.redeem()
	panel.redeem_button.pressed.emit()
	panel.code_edit.text_submitted.emit(panel.code_edit.text)
	panel._paste("OTHER-CODE")
	check.call(calls.size() == 1 and str(calls[0][0]) == "5MIN-HEROES" and panel.is_waiting() and panel.redeem_button.disabled
			and panel.redeem_button.text == T.t("coupon.sending") and not panel.code_edit.editable and panel.code_edit.text == "5MIN-HEROES",
			"쿠폰 등록: 보내는 동안 연타 · Enter · 붙여넣기는 무시 (요청 한 번), 단추는 '등록 중'")
	var errors := { "not_found": "coupon.err.not_found", "not_started": "coupon.err.not_started", "expired": "coupon.err.expired", "sold_out": "coupon.err.sold_out",
			"closed": "coupon.err.closed", "too_many_tries": "coupon.err.too_many", "format": "coupon.format" }
	var wrong := []
	for error: String in errors:
		if calls.size() > 0:
			(calls.pop_back()[1] as Callable).call({ "ok": false, "error": error })
		if _said(panel) != T.t(errors[error]) or panel.is_waiting() or panel.redeem_button.disabled or panel.mail_button.visible or panel.code_edit.text != "5MIN-HEROES":
			wrong.append(error)
		panel.redeem()
	check.call(wrong.is_empty() and calls.size() == 1, "쿠폰 등록 실패: 오류마다 그 안내 · 다시 누를 수 있고 코드는 그대로 %s" % [wrong])
	(calls.pop_back()[1] as Callable).call({ "ok": false, "error": Backend.ERR_OFFLINE })
	var offline := _said(panel) == T.t("net.offline")
	panel.redeem()
	(calls.pop_back()[1] as Callable).call({ "ok": false, "error": "weird" })
	check.call(offline and _said(panel) == T.t("net.failed", ["weird"]), "쿠폰 등록 실패: 끊김 → 서버 연결 안내, 모르는 오류 → 코드와 함께")
	panel.redeem()
	(calls.pop_back()[1] as Callable).call({ "ok": false, "error": "already" })
	check.call(_said(panel) == T.t("coupon.err.already") and panel.mail_button.visible, "쿠폰: 이미 쓴 쿠폰이면 [우편함] 단추로 보상을 확인하게")
	var events := []
	panel.redeemed.connect(func() -> void: events.append("redeemed"))
	panel.mail_requested.connect(func() -> void: events.append("mail"))
	panel.redeem()
	(calls.pop_back()[1] as Callable).call({ "ok": true, "error": "", "code": "5MIN-HEROES", "mail_id": 3, "reward": {} })
	check.call(_said(panel) == T.t("coupon.done") and panel.code_edit.text.is_empty() and panel.mail_button.visible and panel.redeem_button.disabled
			and not panel.is_waiting() and events == ["redeemed"], "쿠폰 등록 성공: 완료 안내 · 칸 비움 · [우편함] · redeemed 신호 한 번")
	panel.mail_button.pressed.emit()
	_type(panel, "N")
	check.call(events == ["redeemed", "mail"] and not panel.mail_button.visible, "쿠폰: [우편함] → mail_requested, 다시 치기 시작하면 [우편함] 숨김")
	panel.clear_code()
	check.call(panel.code_edit.text.is_empty() and _said(panel) == T.t("coupon.hint"), "쿠폰: 창을 닫으면 칸 · 안내를 비운다")
	Backend._mode = Backend.MODE_LOCAL
	panel.queue_free()
	await root.get_tree().process_frame


func _sheet(check: Callable, root: Node) -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	root.add_child(lobby)
	await root.get_tree().process_frame
	var sheet := lobby._settings
	var calls: Array[Array] = []
	sheet.coupon.submit = func(code: String, done: Callable) -> void: calls.append([code, done])
	sheet.show()
	sheet._select(SettingsSheet.Page.COUPON)
	check.call(sheet._page == SettingsSheet.Page.COUPON and sheet._tabs[SettingsSheet.Page.COUPON].visible == Coupon.available() and _said(sheet.coupon) == T.t("coupon.offline"),
			"설정 쿠폰 탭: 열 때 서버 연결 여부를 다시 본다 · 이 기기에서 보이는 탭")
	Backend._mode = Backend.MODE_HTTP
	sheet.coupon.refresh()
	_type(sheet.coupon, "5MIN-HEROES")
	sheet.coupon.redeem()
	sheet.close_sheet()
	sheet._select(SettingsSheet.Page.GAME)
	lobby._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check.call(calls.size() == 1 and sheet.visible and sheet._page == SettingsSheet.Page.COUPON, "설정: 쿠폰을 보내는 동안에는 닫기 · 뒤로 · 탭 바꾸기를 막는다 (결과를 놓치지 않게)")
	var changed := []
	sheet.progress_changed.connect(func() -> void: changed.append(true))
	(calls.pop_back()[1] as Callable).call({ "ok": true, "error": "", "code": "5MIN-HEROES", "mail_id": 1, "reward": {} })
	sheet.coupon.mail_button.pressed.emit()
	check.call(changed.size() == 1 and lobby.mail_open() and sheet.visible, "쿠폰 등록 뒤: 로비 배지를 다시 그리고 [우편함] 은 설정 위에 우편함을 연다")
	lobby._mail.hide()
	sheet.close_sheet()
	check.call(not sheet.visible and sheet.coupon.code_edit.text.is_empty() and not sheet.coupon.mail_button.visible, "설정: 다 끝나면 닫히고 쿠폰 칸은 비워진다")
	Backend._mode = Backend.MODE_LOCAL
	lobby.queue_free()
	await root.get_tree().process_frame
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


## 안내 글 (줄이 낱말 가운데에서 안 바뀌게 넣은 이음 글자는 뺀다)
static func _said(panel: Coupon) -> String:
	return panel.status.text.replace("\u2060", "")


static func _type(panel: Coupon, value: String) -> void:
	panel.code_edit.text = value
	panel.code_edit.caret_column = value.length()
	panel.code_edit.text_changed.emit(value)
