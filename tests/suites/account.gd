## 계정 · 동의 · 약관 · 서버와 나누기
extends "res://tests/suite.gd"


func test_backend() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	check(Backend.mode() == Backend.MODE_LOCAL and not Backend.busy(), "Backend: 기본은 local (balance backend.mode)")
	var delay_was: Variant = GameDB.balance["backend"]["local_delay_sec"]
	GameDB.balance["backend"]["local_delay_sec"] = 0.25
	Profile.data["wallet"]["gems"] = 10000
	var page := GachaPage.new()
	page.size = Vector2(720, 1100)
	add_child(page)
	await get_tree().process_frame
	page.select_pool("character")
	var busy_seen := []
	Backend.busy_changed.connect(func(on: bool) -> void: busy_seen.append(on))
	var before := Profile.currency("gems") + (0 if Gacha.free_ready("character") else 0)
	check(page.pull(1) and page.waiting() and Backend.busy() and not page.pull(1), "Backend: 늦게 오는 응답 — 뽑기는 기다리는 중이고 또 누르면 무시")
	page.select_pool("weapon")
	check(page.pool() == "character" and page.one_button.disabled and page.ten_button.disabled and page.back_button.disabled, "소환 대기 중에는 종류와 뽑기 버튼을 잠금")
	check(not page.reveal.is_playing() and Profile.currency("gems") == before, "Backend: 응답 전에는 연출도 재화 변화도 없음")
	await get_tree().create_timer(0.4).timeout
	check(not page.waiting() and not Backend.busy() and page.reveal.is_playing() and busy_seen == [true, false], "Backend: 응답이 오면 연출 시작 · 처리 중 신호 켜짐 → 꺼짐 %s" % str(busy_seen))
	check(not page.one_button.disabled and not page.ten_button.disabled and not page.back_button.disabled, "소환 응답 후 버튼 잠금 해제")
	page.queue_free()
	var shop := ShopPage.new()
	shop.size = Vector2(720, 1100)
	add_child(shop)
	await get_tree().process_frame
	shop.show_section("currency")
	shop.ask_purchase("gems_60")
	var gems_before := Profile.currency("gems")
	check(shop.confirm_purchase() and shop.buying() and (shop.buy_buttons["gems_300"] as Button).disabled, "Backend: 구매 요청 중에는 모든 구매 단추 잠김")
	await get_tree().create_timer(0.4).timeout
	check(not shop.buying() and Profile.currency("gems") == gems_before + 60 and not (shop.buy_buttons["gems_300"] as Button).disabled, "Backend: 응답 뒤 지급 · 단추 풀림")
	shop.queue_free()
	GameDB.balance["backend"]["local_delay_sec"] = 1.0
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	Backend.buy("gems_60", func(_r: Dictionary) -> void: pass)
	await get_tree().create_timer(0.3).timeout
	var early := lobby.busy_hint_visible()
	await get_tree().create_timer(0.5).timeout
	var shown := lobby.busy_hint_visible()
	await get_tree().create_timer(0.4).timeout
	check(not early and shown and not lobby.busy_hint_visible(), "Backend: 요청이 busy_hint_sec 넘게 걸리면 로비에 '연결 중', 끝나면 사라짐")
	lobby.queue_free()
	await get_tree().process_frame
	GameDB.balance["backend"]["local_delay_sec"] = delay_was
	Profile.apply_server_state({ "wallet": { "coins": 12.0, "gems": 3.0 }, "gacha": { "owned": { "weapon": { "dawn_saber": 2.0 } }, "pity": { "weapon": 4.0 }, "free": { "weapon": "2026-12-14" }, "tickets": {} },
			"enhance": { "levels": { "weapon": { "dawn_saber": 1.0 } }, "spent": {} }, "story": { "stars": { "forest_1": 3.0 }, "chests": { "forest": [0.0] } },
			"shop": { "bought": { "vip": 1.0 }, "perks": ["no_ads"] }, "stats": { "plays": 2.0, "wins": 1.0, "best_sec": 300.0, "total_kills": 9.0, "total_gold": 40.0 },
			"nickname": "서버용사", "day": "2026-12-14" })
	check(Profile.currency("coins") == 12 and Profile.owned("weapon", "dawn_saber") == 2 and typeof(Profile.data["gacha"]["owned"]["weapon"]["dawn_saber"]) == TYPE_INT
			and Profile.enhance_level("weapon", "dawn_saber") == 1 and Profile.stage_stars("forest_1") == 3 and Profile.chest_claimed("forest", 0)
			and Profile.has_perk("no_ads") and Profile.nickname() == "서버용사" and Gacha.server_day == "2026-12-14" and Gacha.today() >= Gacha.server_day,
			"Backend: 서버 상태를 받아 적음 (JSON 실수 → 정수, 상자 번호 · 혜택 · 닉네임 · 서버 날짜)")
	Gacha.server_day = ""
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


## 서버 모드: 약관에 동의하기 전에는 아무 요청도 나가지 않고(계정을 만들지 않고), 동의한 뒤에 로그인한다. 서버가 모르는 동의는 한 번 보낸다
func test_consent_gate() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var session := "user://test_consent_session.json"
	var sent := func() -> int:
		return Backend.impl().get_children().filter(func(n: Node) -> bool: return n is HTTPRequest).size()
	DevReload.enabled = true
	Profile.set_setting("terms_agreed", "")
	Backend.use_mode(Backend.MODE_HTTP, "http://127.0.0.1:9", session)
	var box := {}
	Backend.sync(func(r: Dictionary) -> void: box["r"] = r)
	check(str((box.get("r", {}) as Dictionary).get("error", "")) == Backend.ERR_OFFLINE and int(sent.call()) == 0 and not Backend.busy(),
			"약관 http: 동의 전에는 서버에 아무것도 보내지 않음 (계정을 만들지 않음)")
	DevReload.enabled = false
	check(not Legal.pending(), "약관 http: 동의 창이 뜨지 않는 실행(테스트 · 증거 도구)은 막지 않음")
	DevReload.enabled = true
	Legal.agree()
	Backend.sync()
	check(int(sent.call()) == 1, "약관 http: 동의하면 게스트 로그인을 보냄")
	Backend.use_mode(Backend.MODE_HTTP, "http://127.0.0.1:9", session)
	var http: HttpBackend = Backend.impl()
	http._player_id = "p1"
	http._token = "t1"
	http._push_consent({ "terms": Legal.version() })
	http._push_consent({})
	check(int(sent.call()) == 0, "약관 http: 서버가 이미 알거나 옛 서버면 동의를 보내지 않음")
	http._push_consent({ "terms": "" })
	http._push_consent({ "terms": "2000-01-01" })
	check(int(sent.call()) == 1, "약관 http: 서버가 모르는 동의는 한 번만 보냄")
	http._player_id = "p2"
	http._push_consent({ "terms": "" })
	check(int(sent.call()) == 2, "약관 http: 다른 계정으로 바뀌면 그 계정에도 남김")
	Backend.use_mode(Backend.MODE_LOCAL)
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session))
	DevReload.enabled = false
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


## 계정 잇기 (docs/SERVER.md "계정"): local 은 서버가 필요하다는 안내 · 로그인 창 다리(SignIn) · 서버 응답 읽기 · 계정 창의 상태 · 인계 코드 · 고르기 화면 · 설정 창 / 동의 창 입구.
## 서버와 끝까지는 python tools/verify/server_e2e.py (연결 · 불러오기 · 합치기 · 인계)
func test_account() -> void:
	var box := {}
	Backend.account_info(func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_OFFLINE, "계정: local 에서는 서버가 있어야 한다 (offline)")
	Backend.use_transfer_code("ABCD-EFGH-JKLM-NPQR", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == Backend.ERR_OFFLINE, "계정: local 인계 코드도 offline")
	check(Backend.server_arg(PackedStringArray(["--dev-reload", "--server=https://api.example.com"])) == "https://api.example.com" and Backend.server_arg(PackedStringArray(["--dev-reload"])) == "",
			"개발 실행: --server=<주소> 면 서버 모드, 없으면 balance 대로")
	var usable := SignIn.usable(["apple", "google", "test"])
	check(usable == [SignIn.GOOGLE, SignIn.TEST] and not SignIn.supported(SignIn.APPLE) and SignIn.web(SignIn.GOOGLE) and not SignIn.web(SignIn.TEST),
			"로그인 창: Google 은 웹 로그인이라 어디서나, Apple 은 플러그인 전에는 없음, 디버그 실행은 test 도 (서버가 받는 것과 겹치는 것)")
	check(SignIn.usable(["test"]) == [SignIn.TEST], "로그인 창: 서버가 Google 을 안 받으면 그 줄이 없다")
	var kit := { "selected_class": "mage", "heroes": { "h1": { "base": "b2" } }, "endless_kit": 3,
			"hero_deck": ["h1"], "weapons": { "mage": "w3" }, "story": { "stars": {}, "stage": "1-4" }, "wallet": { "coins": 99 } }
	var sent := LoadoutSync.pack(kit)
	var back: Variant = JSON.parse_string(JSON.stringify(sent))
	var fresh := { "selected_class": "", "heroes": {}, "hero_deck": [], "weapons": {}, "story": { "stars": {}, "stage": "" }, "wallet": { "coins": 0 } }
	LoadoutSync.unpack(fresh, back)
	check(not sent.has("wallet") and fresh["selected_class"] == "mage" and fresh["hero_deck"] == ["h1"] and fresh["weapons"] == { "mage": "w3" }
			and (fresh["story"] as Dictionary)["stage"] == "1-4" and fresh["heroes"] == { "h1": { "base": "b2" } } and not sent.has("endless_kit") and int(fresh["wallet"]["coins"]) == 0,
			"장착 저장: 고른 것 · 부품 · 덱 · 무기 · 스테이지만 묶고, 서버를 거쳐도 그대로 (지갑은 안 건드림)")
	var one := Profile.hero_parts("guardian")
	var spare := one.merged({ "rune": "rune_crit" }, true)
	var older := { "heroes": {}, "hero_deck": [], "weapons": {}, "selected_class": "" }
	LoadoutSync.unpack(older, { "heroes": { "guardian": one }, "presets": { "guardian": { "active": 0.0, "sets": [one, spare] } } })
	check(older["heroes"] == { "guardian": one, "guardian_2": spare }, "장착 저장: 서버에 남은 옛 조립 세트는 특별 타워 2 로 들어옴")
	LoadoutSync.unpack(fresh, { "hero_deck": "망가진 값", "weapons": null })
	check(fresh["hero_deck"] == ["h1"] and fresh["weapons"] == { "mage": "w3" }, "장착 저장: 모양이 틀린 서버 값은 무시")
	check(LoadoutSync.digest({ "a": 1, "b": 2 }) == LoadoutSync.digest({ "b": 2, "a": 1 }), "장착 저장: 순서만 다른 묶음은 같은 것으로")
	check(SignIn.supported(SignIn.GOOGLE) and SignIn.supported(SignIn.GOOGLE) == (SignIn.web(SignIn.GOOGLE) or SignIn.native(SignIn.GOOGLE)),
			"로그인 창: Google 은 게임 안 창이든 브라우저든 늘 된다 (둘 중 하나)")
	check(not SignIn.native(SignIn.GOOGLE) and SignIn.web(SignIn.GOOGLE) and not Engine.has_singleton(SignIn.NATIVE),
			"로그인 창: 네이티브 플러그인이 없는 PC 는 Google 을 브라우저로 (Android 는 FiveSignIn 의 게임 안 창)")
	check(SignIn.usable(["apple"]).is_empty(), "로그인 창: 서버가 test 를 안 받으면 보일 로그인이 없다")
	SignIn.test_subject = "tester"
	SignIn.request(SignIn.TEST, "nonce-123", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["token"]) == "test.tester.nonce-123", "로그인 창: test 토큰 = test.<계정>.<서버의 일회용 값>")
	SignIn.request(SignIn.APPLE, "n", func(r: Dictionary) -> void: box["r"] = r)
	check(str((box["r"] as Dictionary)["error"]) == SignIn.ERR_UNAVAILABLE, "로그인 창: 안 되는 로그인은 login_unavailable")
	SignIn.test_subject = ""
	var blank := ServerReply.account_of(null)
	var read := ServerReply.summary_of({ "nickname": "용사", "stars": 12.0, "heroes": 3.0, "gems": 50.0, "paid": true, "last_seen": "2026-12-16T03:00:00.000Z" })
	check(bool(blank["guest"]) and (blank["providers"] as Array).is_empty() and int(read["stars"]) == 12 and str(read["last_seen"]) == "2026-12-16" and bool(read["paid"]),
			"계정: 서버 응답 읽기 (빠진 칸은 게스트 · 숫자는 정수 · 마지막 접속은 날짜만)")
	check(not ServerReply.transient(HTTPRequest.RESULT_SUCCESS, 501) and ServerReply.transient(HTTPRequest.RESULT_SUCCESS, 503) and ServerReply.transient(HTTPRequest.RESULT_CANT_CONNECT, 0),
			"Backend: 501(서버에 아직 없는 기능)은 다시 보내지 않고 바로 오류, 503 · 끊김은 다시")
	check(AccountSheet.format_code("abcd efgh2345jklm") == "ABCD-EFGH-2345-JKLM" and AccountSheet.format_code("ab0O1Icd") == "ABCD",
			"인계 코드: 대문자 · 네 글자씩 · 헷갈리는 0 O 1 I 는 뺀다")

	var sheet := AccountSheet.new()
	sheet.size = Vector2(720, 1280)
	add_child(sheet)
	await get_tree().process_frame
	sheet.open()
	check(sheet.account.is_empty() and sheet.status_text() == T.t("account.offline") and not sheet.load_button.is_visible_in_tree(), "계정 창: 서버 없이는 안내 한 줄만")
	sheet._fill({ "guest": true, "providers": [], "transfer_code": false, "available": ["apple", "test"], "merge_ready_at": "" })
	check(sheet.status_text() == Guide.keep(T.t("account.guest")) and sheet.provider_buttons.keys() == ["test"] and (sheet.provider_buttons["test"] as Button).text == T.t("account.link")
			and sheet.make_code_button.text == T.t("account.make_code") and not sheet._code_plate.visible and sheet.load_button.is_visible_in_tree(),
			"계정 창: 게스트 경고 · 이 기기에서 되는 로그인만 [연결] · [인계 코드 만들기] · 불러오기 칸")
	sheet.shown_code = "ABCD-EFGH-JKLM-NPQR"
	sheet._fill({ "guest": false, "providers": ["test"], "transfer_code": true, "available": ["test"], "merge_ready_at": "" })
	check(sheet.status_text() == Guide.keep(T.t("account.linked", [T.t("account.provider.test") + " · " + T.t("account.provider.transfer")]))
			and (sheet.provider_buttons["test"] as Button).text == T.t("account.unlink") and sheet._code_plate.visible and sheet._code_label.text == "ABCD-EFGH-JKLM-NPQR"
			and sheet.make_code_button.text == T.t("account.remake_code") and sheet._code_note.text == Guide.keep(T.t("account.code_warn")),
			"계정 창: 연결된 수단 목록 · [해제] · 방금 만든 코드 판 + 경고 · [새 코드로 바꾸기]")
	var notices: Array[String] = []
	sheet.notice_requested.connect(func(t: String) -> void: notices.append(t))
	sheet.copy_code()
	check(notices.back() == T.t("account.copied"), "계정 창: [복사] → 안내 (창 없는 테스트에는 클립보드가 없다)")
	sheet.shown_code = ""
	sheet._fill({ "guest": false, "providers": ["test"], "transfer_code": false, "available": ["test"], "merge_ready_at": "" })
	(sheet.provider_buttons["test"] as Button).pressed.emit()
	check((sheet.provider_buttons["test"] as Button).text == T.t("account.unlink_confirm") and notices.back() == T.t("account.unlink_last"),
			"계정 창: 마지막 로그인 [해제] 는 한 번 더 눌러야 (게스트가 된다는 안내)")
	(sheet.provider_buttons["test"] as Button).pressed.emit()
	check(notices.back() == NetText.error(Backend.ERR_OFFLINE), "계정 창: 두 번째 누름 → 서버로 (local = offline 안내)")
	sheet.code_edit.text = "abcdefgh"
	sheet.code_edit.text_changed.emit("abcdefgh")
	check(sheet.code_edit.text == "ABCD-EFGH", "계정 창: 코드 칸은 치는 대로 대문자 · 네 글자씩")
	sheet.load_code()
	check(notices.back() == T.t("account.err.short"), "계정 창: 짧은 코드는 보내지 않고 안내")

	var mine := { "nickname": "", "stars": 5, "heroes": 2, "gems": 20, "last_seen": "2026-12-16", "paid": true }
	var other := { "nickname": "본계정", "stars": 30, "heroes": 9, "gems": 500, "last_seen": "2026-12-01", "paid": false }
	sheet.show_conflict({ "ticket": "t", "via": "test", "guest": true, "can_merge": true, "must_merge": true, "merge_ready_at": "", "mine": mine, "other": other })
	check(sheet.choose_view.visible and not sheet.main_view.visible and sheet.merge_button.visible and not sheet.switch_button.visible
			and sheet._choose_note.text == T.t("account.conflict.must_merge") and sheet._cards.get_child_count() == 2 and not sheet.close_button.visible,
			"고르기: 결제한 게스트는 [합치기]만 (두 계정 카드 · [닫기] 대신 [취소] 하나)")
	sheet.show_conflict({ "ticket": "t", "via": "test", "guest": true, "can_merge": true, "must_merge": false, "merge_ready_at": "", "mine": mine, "other": other })
	check(sheet.merge_button.visible and sheet.switch_button.visible and sheet.switch_button.text == T.t("account.switch_guest")
			and sheet._choose_note.text == T.t("account.conflict.merge_note", [int(GameDB.bal("account.merge_cooldown_days", 30))]), "고르기: 게스트는 [합치기] · [불러오기만]")
	sheet.switch_button.pressed.emit()
	check(sheet.switch_button.text == T.t("account.switch_confirm"), "고르기: 게스트 진행을 버리는 [불러오기만] 은 한 번 더 눌러야")
	sheet.show_conflict({ "ticket": "t", "via": "test", "guest": true, "can_merge": false, "must_merge": false, "merge_ready_at": "2027-01-15T03:00:00.000Z", "mine": mine, "other": other })
	check(not sheet.merge_button.visible and sheet.switch_button.visible and sheet._choose_note.text == T.t("account.conflict.locked", ["2027-01-15"]),
			"고르기: 30일 제한이면 합치기 없이 언제 다시 되는지")
	sheet.show_conflict({ "ticket": "t", "via": "test", "guest": false, "can_merge": false, "must_merge": false, "merge_ready_at": "", "mine": mine, "other": other })
	check(sheet.switch_button.text == T.t("account.switch_main") and sheet._choose_note.text == T.t("account.conflict.not_guest"), "고르기: 본 계정끼리는 바꾸기만 (지금 계정은 남는다)")
	sheet.show_conflict({ "ticket": "t", "via": "apple", "guest": false, "can_merge": true, "must_merge": false, "merge_ready_at": "", "mine": mine, "other": other })
	check(sheet.merge_button.visible and sheet.switch_button.visible and sheet.switch_button.text == T.t("account.switch_main")
			and sheet._choose_note.text == T.t("account.conflict.merge_member", [int(GameDB.bal("account.merge_cooldown_days", 30))]), "고르기: Apple 계정과 Google 계정은 합칠 수 있다")
	sheet.show_conflict({ "ticket": "t", "via": "apple", "guest": false, "can_merge": false, "must_merge": false, "merge_ready_at": "2027-01-15T03:00:00.000Z", "mine": mine, "other": other })
	check(not sheet.merge_button.visible and sheet._choose_note.text == T.t("account.conflict.locked", ["2027-01-15"]), "고르기: 본 계정끼리도 30일 제한이면 언제 되는지")
	sheet.cancel_button.pressed.emit()
	check(sheet.main_view.visible and not sheet.choose_view.visible and sheet.conflict.is_empty() and sheet.close_button.visible, "고르기: [취소] → 처음 화면 ([닫기] 다시 보임)")
	var changed: Array[String] = []
	sheet.changed.connect(func(t: String) -> void: changed.append(t))
	sheet._on_outcome({ "ok": true, "error": "", "result": "merged", "account": {}, "conflict": {} }, "test")
	check(changed == [T.t("account.done.merged")] and not sheet.visible, "계정 창: 합쳐지면 창을 닫고 로비에 '합쳤어요'")
	sheet._on_outcome({ "ok": false, "error": "not_found" }, "transfer")
	check(notices.back() == T.t("account.err.not_found") and AccountSheet.error_text("weird") == NetText.error("weird"), "계정 창: 아는 오류는 글자 표, 모르는 것은 공통 안내")
	sheet.queue_free()

	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	var manage_shown := false
	for node: Node in lobby._settings.find_children("*", "Button", true, false):
		if (node as Button).text == T.t("settings.account_manage"):
			manage_shown = (node as Button).is_visible_in_tree() or (node.get_parent() as Control).visible
	check(not manage_shown and not lobby.consent.load_button.visible, "계정: local 에서는 설정 창 [계정 연결] · 동의 창 [이전 계정 불러오기] 가 없다")
	lobby.open_account()
	check(lobby.account_open() and lobby.overlay_open(), "계정: 로비가 계정 창을 연다 (창이 열린 것으로 셈)")
	lobby._account.code_edit.text = "ABCD"
	lobby._account.shown_code = "TEST"
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not lobby.account_open() and lobby._account.code_edit.text.is_empty() and lobby._account.shown_code.is_empty(), "계정: 뒤로 가면 인계 코드와 입력 내용을 비움")
	lobby.queue_free()
	await get_tree().process_frame


## 약관 · 정책: 처음 동의 창 · 설정 창 링크 · 사업자 한 줄 · 상점 청약철회 안내 (web/landing 과 같은 주소)
func test_legal() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	check(Legal.url("terms") == "https://5defense.com/terms/" and Legal.url("refund") == "https://5defense.com/refund/" and Legal.url("support") == "https://5defense.com/support/",
			"약관: 링크는 웹사이트의 /terms/ · /refund/ · /support/ (%s)" % Legal.url("terms"))
	for page: String in Legal.PAGES:
		check(FileAccess.file_exists("res://web/landing" + str(Legal.PAGES[page]) + "index.html"),
				"약관: 게임이 여는 '%s' 페이지가 웹사이트에 있음" % page)
	Profile.set_setting("terms_agreed", "")
	check(not Legal.agreed(), "약관: 처음에는 동의 전")
	Legal.agree()
	check(Legal.agreed() and str(Profile.setting("terms_agreed")) == str(GameDB.bal("legal.terms_version", "")), "약관: 동의하면 지금 버전이 남음")
	Profile.set_setting("terms_agreed", "2000-01-01")
	check(not Legal.agreed(), "약관: 버전이 오르면 다시 동의 전 (동의 창이 다시 뜬다)")
	check(Legal.business_line().contains(str(GameDB.bal("legal.business_reg", "x"))) and Legal.business_line().contains(str(GameDB.bal("legal.mail_order", "x"))),
			"약관: 사업자 한 줄에 사업자등록번호 · 통신판매업 신고번호 (%s)" % Legal.business_line())
	check(FileAccess.get_file_as_string(WebRates.PATH) == WebRates.html(),
			"약관: 웹사이트 확률 정보 페이지가 게임 확률표와 같음 (다르면 <godot> --headless --path . res://tools/web_rates.tscn 으로 다시 만든다)")
	for locale: String in WebRates.LOCALE_PAGES:
		check(FileAccess.get_file_as_string(str(WebRates.LOCALE_PAGES[locale])) == WebRates.page(locale),
				"약관: 웹사이트 %s 확률 페이지(일본 · 중화권)가 게임 확률표와 같음 (res://tools/web_rates.tscn 으로 다시 만든다)" % locale)
	var pick_season: Dictionary = GameDB.gacha_seasons[0]
	Gacha.date_override = str(pick_season["start"])
	var boosted := 0.0
	for row: Dictionary in Gacha.rates("character"):
		if bool(row["pickup"]):
			boosted = float(row["percent"])
	Gacha.date_override = ""
	check(boosted > 0.0 and FileAccess.get_file_as_string(WebRates.PATH).contains("%.2f%%" % boosted), "약관: 확률 페이지에 시즌 픽업의 오른 확률 (%.2f%%)" % boosted)
	var web := FileAccess.get_file_as_string("res://web/landing/index.html")
	check(web.contains(str(GameDB.bal("legal.business_reg", "x"))) and web.contains(str(GameDB.bal("legal.mail_order", "x"))),
			"약관: 웹사이트 맨 아래 사업자 정보와 게임 설정(balance legal)이 같음")
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	check(lobby.consent != null and not lobby.consent.visible, "약관: 테스트 실행에서는 동의 창이 저절로 뜨지 않음 (저절로 뜨는 창 규칙)")
	lobby.consent.visible = true
	lobby.consent.tick_all(true)
	lobby.consent.agree_button.pressed.emit()
	check(not lobby.consent.visible and Legal.agreed() and not lobby._attendance.visible, "약관: [동의하고 시작하기] → 창이 닫히고 동의가 남음")
	var labels: Array[String] = []
	for node: Node in lobby._settings.find_children("*", "Button", true, false):
		labels.append((node as Button).text)
	check(labels.has(T.t("legal.terms")) and labels.has(T.t("legal.privacy")) and labels.has(T.t("legal.refund")) and labels.has(T.t("legal.support")),
			"약관: 설정 창에 이용약관 · 개인정보 · 환불 · 고객 지원 링크")
	var notice := LicenseSheet.notice()
	check(labels.has(T.t("legal.licenses")) and notice.contains("Permission is hereby granted") and notice.contains("SIL OPEN FONT LICENSE") and notice.contains("FreeType"),
			"약관: 설정 창의 오픈소스 라이선스에 엔진(MIT) · 글꼴(OFL) · 부품의 전문이 있다")
	var sheet := LicenseSheet.open(lobby._settings)
	for _wait: int in 300:
		if sheet.words.is_finished() and sheet.words.get_v_scroll_bar().max_value > 2000.0:
			break
		OS.delay_msec(10)
		await get_tree().process_frame
	var push := InputEventMouseMotion.new()
	push.button_mask = MOUSE_BUTTON_MASK_LEFT
	push.relative = Vector2(0, -300)
	sheet.words.gui_input.emit(push)
	check(sheet.words.get_v_scroll_bar().value >= 299.0, "약관: 라이선스 글을 손가락으로 밀어 넘긴다 (%.0f)" % sheet.words.get_v_scroll_bar().value)
	sheet.hide()
	await get_tree().process_frame
	check(not is_instance_valid(sheet), "약관: 라이선스 창은 닫으면 사라진다")
	for font: String in DirAccess.get_files_at("res://art/fonts"):
		if font.ends_with(".ttf"):
			check(LicenseSheet.FONTS.keys().any(func(id: String) -> bool: return font.begins_with(id.replace(" ", ""))), "약관: 글꼴 %s 의 저작권 표시가 라이선스 창에 있다" % font)
	lobby.select_tab("gacha", false)
	var shop: ShopPage = lobby._shop_page
	Profile.data["shop"] = { "bought": {}, "perks": [] }
	shop.ask_purchase("gems_60")
	check(shop.confirm_open() and shop.confirm_refund.visible and shop.confirm_refund.text == T.t("shop.refund_note"), "약관: 현금 상품 구매 창에 청약철회 제한 안내")
	shop._cancel()
	var gem_item := ""
	for id: String in GameDB.shop_ids():
		if str(GameDB.shop[id]["pay"]) == "gems":
			gem_item = id
			break
	shop.ask_purchase(gem_item)
	check(shop.confirm_open() and not shop.confirm_refund.visible, "약관: 보석으로 사는 상품에는 안내 없음 (%s)" % gem_item)
	shop._cancel()
	lobby.queue_free()
	await get_tree().process_frame
	Profile.data = saved
	Profile.save_now()


## 서버가 문을 닫으면(점검 · 옛 버전) 로비를 덮는 창이 뜨고, 막힌 요청은 끊김으로 끝나고, 열리면 저절로 닫힌다
func test_gate() -> void:
	Backend.use_mode(Backend.MODE_HTTP, "http://127.0.0.1:9", "user://test_gate_session.json")
	var http := Backend.impl() as HttpBackend
	var got: Array[Dictionary] = []
	var job := [HTTPClient.METHOD_GET, "/v1/state", {}, func(r: Dictionary) -> void: got.append(r), 0, true, ""]
	var answer := func(code: int, body: String) -> void: http._on_reply(HTTPRequest.RESULT_SUCCESS, code, body.to_utf8_buffer(), job)
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	var sheet := lobby.find_children("*", "GateSheet", false, false)[0] as GateSheet
	check(not sheet.visible, "문: 열려 있으면 창이 없다")
	answer.call(503, '{"error":"maintenance","until":"2099-01-02T03:04:00.000Z"}')
	check(sheet.visible and sheet._title.text == T.t("gate.maintenance.title") and sheet.again.visible and not sheet.update.visible and sheet._until.visible,
			"문: 점검이면 까닭 · 예상 끝 · [다시 연결하기] (%s)" % sheet._until.text)
	check(got.size() == 1 and got[0]["error"] == Backend.ERR_OFFLINE and http._retries.is_empty(), "문: 막힌 요청은 되풀이하지 않고 끊김으로 끝난다 (밀린 전투 결과가 지워지지 않게)")
	var quits: Array[bool] = []
	lobby.leaving.quit = func() -> void: quits.append(true)
	lobby.select_tab("tower", false)
	lobby.go_back()
	lobby.go_back()
	check(quits.size() == 1 and lobby.current_tab() == "tower" and sheet.visible, "문: 뒤로 가기는 가려진 화면을 건드리지 않고 두 번 누르면 끝낸다")
	answer.call(426, '{"error":"update_required"}')
	check(sheet.visible and sheet._title.text == T.t("gate.update.title") and sheet.update.visible and not sheet.again.visible and not sheet._until.visible, "문: 옛 버전이면 [업데이트하러 가기]만")
	answer.call(200, '{}')
	check(not sheet.visible and Backend.gate.is_empty() and bool(got.back()["ok"]), "문: 서버가 답하면 창이 저절로 닫힌다")
	answer.call(503, "")
	check(not sheet.visible and http._retries.size() == 1, "문: 배포 중의 빈 503 은 여느 끊김처럼 다시 보낸다")
	lobby.queue_free()
	Backend.use_mode(Backend.MODE_LOCAL)
	await get_tree().process_frame
	check(ServerReply.app_tag().begins_with(OS.get_name().to_lower() + "/0") and not " " in ServerReply.app_tag(), "문: 요청마다 기기와 버전을 알린다 (%s)" % ServerReply.app_tag())
	var noon := int(Time.get_unix_time_from_datetime_string("2026-12-24T03:00:00"))
	check(GateSheet.clock(noon + 5400, noon, 540) == "13:30" and GateSheet.clock(noon + 43200, noon, 540) == "12/25 00:00" and GateSheet.clock(noon - 1, noon, 540) == "",
			"문: 예상 끝은 이 기기의 시각으로, 날이 다르면 날짜까지, 지났으면 안 보인다")
	check(GateSheet.update_url() == str(GameDB.bal("legal.site", "")) and GateSheet.update_url().begins_with("https://"), "문: 스토어 주소를 아직 모르는 기기는 홈페이지로 보낸다")


func test_editions() -> void:
	await preload("res://tests/edition_checks.gd").new().run(check, self)


func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.position = at
		tap.global_position = at
		tap.pressed = down
		get_viewport().push_input(tap, true)
		await get_tree().process_frame


func _key(code: Key, point := 0, alt := false) -> void:
	var stroke := InputEventKey.new()
	stroke.keycode = code
	stroke.unicode = point
	stroke.alt_pressed = alt
	stroke.pressed = true
	get_viewport().push_input(stroke, true)
	await get_tree().process_frame


## 한 글자를 엔진의 '조합 중' 자리에 둔다 (한글 입력기의 마지막 글자와 같은 자리: 글에는 아직 없고, 칸을 떠날 때 알림 없이 들어간다)
func _compose(letter: String) -> void:
	await _key(KEY_KP_ADD, 0, true)
	for digit: String in "%X" % letter.unicode_at(0):
		await _key(OS.find_keycode_from_string(digit), 0, true)


## 한글 이름: 마지막 글자를 조합하던 채로 저장을 눌러도, 한 글자만 쳐도, 칸 밖을 눌러도 친 그대로 남는다
func test_korean_nickname() -> void:
	open_fresh_profile()
	var sheet: Control = preload("res://game/app/settings_sheet.gd").new()
	add_child(sheet)
	sheet.open_nickname()
	await pass_time(0.4)
	var edit: LineEdit = sheet.nickname_edit
	var save: Button = sheet._save
	await _tap(edit.get_global_rect().get_center())
	check(edit.is_editing(), "이름 칸: 누르면 칠 수 있다")
	for letter: String in ["홍", "길"]:
		await _key(KEY_NONE, letter.unicode_at(0))
	await _compose("동")
	check(edit.text == "홍길" and edit.has_ime_text(), "이름 칸: 마지막 글자는 아직 조합 중이다 (시험의 전제)")
	await _tap(save.get_global_rect().get_center())
	check(Profile.nickname() == "홍길동", "한글 이름: 조합 중이던 마지막 글자까지 저장된다 (%s)" % Profile.nickname())
	await _tap(edit.get_global_rect().get_center())
	edit.select_all()
	await _compose("별")
	edit.release_focus()
	await get_tree().process_frame
	check(edit.text == "별" and not save.disabled and sheet._count.text.begins_with("1/"), "한글 이름: 한 글자만 치고 칸을 떠나도 저장할 수 있다 (%s · %s)" % [edit.text, sheet._count.text])
	sheet.refresh_nickname()
	check(edit.text == "별", "한글 이름: 저장하기 전에 화면이 새로 고쳐져도 친 글이 남는다 (%s)" % edit.text)
	await _tap(save.get_global_rect().get_center())
	check(Profile.nickname() == "별", "한글 이름: 한 글자 이름도 저장된다 (%s)" % Profile.nickname())
	await _tap(edit.get_global_rect().get_center())
	await _compose("빛")
	await _tap((sheet._undo as Control).get_global_rect().get_center())
	check(edit.text == "별" and save.disabled, "한글 이름: 되돌리면 조합 중이던 글자도 사라진다 (%s)" % edit.text)
	sheet.queue_free()
	await get_tree().process_frame


## 엔진이 잃어버린 한글 되살리기: 입력기가 보이는 조합 글자가 차례로 바뀌는 대로 넣으면 친 글이 그대로 남는다 (진짜 자판으로는 tools/verify/ime_type.py)
func test_lost_hangul() -> void:
	const TypeLine := preload("res://game/ui/type_line.gd")
	var spelled := {
		"닉네임": "ㄴ 니 닉 ㄴ 네 넹 이 임", "값이": "ㄱ 가 갑 값 ㅇ 이", "갑시": "ㄱ 가 갑 값 시", "값도": "ㄱ 가 갑 값 ㄷ 도", "각가": "ㄱ 가 각 ㄱ 가", "까치": "ㄲ 까 깣 치", "과자": "ㄱ 고 과 괒 자",
		"닭갈비": "ㄷ 다 달 닭 ㄱ 가 갈 갋 비", "ㄹ용": "ㄹ ㅇ 요 용", "ㅏㅣ": "ㅏ ㅣ", "나": "ㄴ 나 낭 나", "ㄴ": "ㄴ 니 닉 니 ㄴ",
	}
	var wrong := []
	for want: String in spelled:
		var edit := TypeLine.new()
		add_child(edit)
		edit.leaky = true
		edit.max_length = 8
		var live := ""
		for step: String in (spelled[want] as String).split(" "):
			edit.compose(step)
			live = step
		if edit.text + live != want or edit.caret_column != edit.text.length():
			wrong.append([want, edit.text + live])
		edit.queue_free()
	var signals := { "닉네임": "ㄴ 니 닉 . ㄴ 네 넹 . 이 임", "값이": "ㄱ 가 갑 값 . ㅇ 이", "ㅋㅋㅋ": "ㅋ . ㅋ . ㅋ", "각각": "ㄱ 가 각 . ㄱ 가 각", "아이": "ㅇ 아 앙 . 이" }
	for want: String in signals:
		var edit := TypeLine.new()
		add_child(edit)
		edit.leaky = true
		var live := ""
		for step: String in (signals[want] as String).split(" "):
			live = "" if step == "." else step
			edit.compose(live)
		if edit.text + live != want:
			wrong.append([want, edit.text + live])
		edit.queue_free()
	check(wrong.is_empty(), "한글 되살리기: 조합이 다음 글자로 넘어가면 앞 글자가 글에 남고, 낱자를 더하거나 지울 때는 넣지 않는다 %s" % [wrong])
	var late := TypeLine.new()
	add_child(late)
	late.leaky = true
	late.grab_focus()
	late.compose("닉")
	late.compose("")
	late.compose("ㄴ")
	await _key(KEY_NONE, "닉".unicode_at(0))
	check(late.text == "닉", "한글 되살리기: 엔진이 그 글자를 늦게 보내도 두 번 들어가지 않는다 (%s)" % late.text)
	await _key(KEY_NONE, "닉".unicode_at(0))
	check(late.text == "닉닉", "한글 되살리기: 그다음에 친 같은 글자는 들어간다 (%s)" % late.text)
	late.compose("")
	await get_tree().process_frame
	late.compose("ㅋ")
	late.compose("")
	await get_tree().process_frame
	late.compose("ㄱ")
	check(late.text == "닉닉", "한글 되살리기: 지워서 없앤 낱자는 다음 글자를 칠 때 되살아나지 않는다 (%s)" % late.text)
	late.queue_free()
	var sound := TypeLine.new()
	add_child(sound)
	sound.leaky = false
	sound.compose("닉")
	sound.compose("ㄴ")
	check(sound.text == "", "한글 되살리기: 고쳐진 엔진 · 다른 기기에서는 끼어들지 않는다")
	sound.queue_free()
	await get_tree().process_frame


## 코드 칸: 한글 자판인 채로 쳐도 영문 코드가 되고, 조합 중이던 마지막 글자까지 등록한다. 붙여넣은 한글 문장은 코드로 바꾸지 않는다
func test_korean_codes() -> void:
	const TypeLine := preload("res://game/ui/type_line.gd")
	var wrong := []
	var typed := { "뮻": "abc", "안녕": "dkssud", "ㅁㅠㅊ": "abc", "ㄳㅘㅄ": "rthkqt", "돿ㅃㅒ": "ehortQO", "5MIN-가": "5MIN-rk", "abc": "abc", "": "" }
	for raw: String in typed:
		if TypeLine.keys(raw) != typed[raw]:
			wrong.append([raw, TypeLine.keys(raw)])
	check(wrong.is_empty(), "한글 자판으로 친 영문을 되살린다 (겹모음 · 겹받침 · 홀로 선 낱자까지) %s" % [wrong])
	open_fresh_profile()
	var sheet: Control = preload("res://game/app/settings_sheet.gd").new()
	add_child(sheet)
	sheet.show()
	sheet.turn_to("coupon")
	await pass_time(0.4)
	var edit: LineEdit = sheet.coupon.code_edit
	await _tap(edit.get_global_rect().get_center())
	for letter: String in ["ㅗ", "ㄷ", "개"]:
		await _key(KEY_NONE, letter.unicode_at(0))
	check(edit.text == "HERO" and edit.caret_column == 4, "쿠폰 칸: 한글 자판으로 쳐도 영문 코드가 된다 (%s)" % edit.text)
	await _compose("ㄴ")
	edit.release_focus()
	await get_tree().process_frame
	check(edit.text == "HEROS", "쿠폰 칸: 조합 중이던 마지막 글자까지 코드에 들어간다 (%s)" % edit.text)
	sheet.coupon._paste("안녕하세요")
	check(edit.text == "HEROS", "쿠폰 칸: 붙여넣은 한글 문장은 코드로 바꾸지 않는다")
	sheet.queue_free()
	await get_tree().process_frame
