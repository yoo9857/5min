## 상점
extends "res://tests/suite.gd"


func test_shop() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["shop"] = { "bought": {}, "perks": [] }
	check(GameDB.shop_ids().slice(0, 3) == ["vip", "starter", "all_in_one"] and GameDB.shop_ids().size() == 17, "상점: 패키지 3 + 재화 9 + 스페셜 5 을 표 순서대로 (%s)" % str(GameDB.shop_ids()))
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	lobby.select_tab("gacha", false)
	var shop: ShopPage = lobby._shop_page
	check(lobby._pages["gacha"] == shop and shop.section() == "gacha" and lobby._gacha_page == shop.gacha and shop.gacha.is_visible_in_tree(),
			"상점: [상점] 탭은 처음에 뽑기를 보여 줌 (뽑기 화면 그대로)")
	check(T.t("nav.gacha") == "상점", "상점: 하단 탭 이름이 상점")
	shop.show_section("packages")
	check(not shop.gacha.is_visible_in_tree() and shop.buy_buttons.keys().filter(func(k: String) -> bool: return (shop.buy_buttons[k] as Button).is_visible_in_tree()).size() == 3 and (shop.buy_buttons["vip"] as Button).text == "14,900원",
			"상점: [패키지] 칩 → 상품 카드 3장, 가격 단추 (%s)" % (shop.buy_buttons["vip"] as Button).text)
	check(not Profile.has_perk("no_ads") and not lobby._vip_tag.visible and Battle.speed_scale() == 1.0, "상점: 사기 전에는 혜택 · VIP 표시 · 2배속 없음")
	var gems := Profile.currency("gems")
	(shop.buy_buttons["vip"] as Button).pressed.emit()
	check(shop.confirm_open() and Profile.bought("vip") == 0, "상점: 구매 단추는 먼저 확인 창 (아직 지급 안 함)")
	check(shop.confirm_purchase() and Profile.bought("vip") == 1 and Profile.has_perk("no_ads") and Profile.has_perk("speed_x2"),
			"상점: 확인하면 테스트 결제로 지급 — VIP 평생 혜택 2개")
	check(lobby._vip_tag.visible and (shop.buy_buttons["vip"] as Button).disabled and (shop.buy_buttons["vip"] as Button).text == T.t("shop.bought"),
			"상점: 산 뒤 프로필 칩에 VIP, 단추는 구매 완료로 잠김")
	check(not Profile.grant_purchase("vip") and Profile.bought("vip") == 1, "상점: 한 번만 사는 상품은 다시 지급하지 않음")
	var vip_settings := lobby._settings
	check(vip_settings._vip != null and vip_settings._vip.visible and vip_settings._speed_row.visible, "VIP 구매 직후 재접속 없이 프로필 특전과 게임 속도 설정이 표시된다")
	if vip_settings._vip != null:
		vip_settings._vip.speed.set_on(false)
		check(not vip_settings._speed.on and Battle.speed_scale() == 1.0, "VIP 특전에서 끈 배속이 게임 설정과 전투에 반영된다")
		vip_settings._speed.set_on(true)
		check(vip_settings._vip.speed.on and Battle.speed_scale() > 1.0, "게임 설정에서 켠 배속이 VIP 특전에 반영된다")
	shop.ask_purchase("all_in_one")
	check(shop.confirm_open() and GameDB.shop_perks(GameDB.shop["all_in_one"]).is_empty() and shop._confirm_body.text.count(T.t("shop.owned")) == 0
			and not shop._accept.disabled, "상점: 올인원에는 VIP 혜택이 없어 VIP 를 먼저 산 사람도 겹치지 않음")
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(lobby.current_tab() == "gacha" and shop.section() == "packages" and not shop.confirm_open(), "상점: 뒤로 가면 구매 확인만 닫고 선택한 탭 유지")
	check(not shop.confirm_purchase() and Profile.bought("all_in_one") == 0, "상점: 확인 취소 뒤 늦게 온 탭은 지급 없이 무시")
	Profile.set_setting("battle_speed_x2", true)
	check(Battle.speed_scale() == float(GameDB.bal("shop.battle_speed", 2.0)), "상점: 2배속 혜택 + 설정 켬 → 전투 2배속")
	Profile.set_setting("battle_speed_x2", false)
	check(Battle.speed_scale() == 1.0, "상점: 설정에서 끄면 보통 속도")
	var swords := Profile.owned("weapon", "obsidian_greatsword")
	check(Profile.grant_purchase("starter") and Profile.currency("gems") == gems + 300 and Profile.owned("weapon", "obsidian_greatsword") == swords + 1,
			"상점: 스타터 = 보석 300 + 흑요석 대검 지급 (보석 %d → %d)" % [gems, Profile.currency("gems")])
	check(not ShopPage.contents("all_in_one").is_empty() and ShopPage.contents("all_in_one").size() == 5, "상점: 올인원 구성 줄 5개 (보석 · 코인 · 물건 3) %s" % str(ShopPage.contents("all_in_one")))
	check(ShopPage.price_text(1234567) == "1,234,567원", "상점: 가격 쉼표")
	shop.show_section("special")
	check((shop.buy_buttons["hero_tickets"] as Button).is_visible_in_tree() and not (shop.buy_buttons["vip"] as Button).is_visible_in_tree()
			and not (shop.buy_buttons["gems_60"] as Button).is_visible_in_tree(), "상점: [스페셜] 칩 → 스페셜 카드만")
	var t0 := Profile.tickets("character")
	shop.ask_purchase("hero_tickets")
	check(shop.confirm_purchase() and Profile.tickets("character") == t0 + 10, "상점: 용사 소환권 10장 지급")
	var gem_before := Profile.currency("gems")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pulled := Gacha.pull("character", 10, rng)
	check(pulled.get("error", "") == "" and (pulled["items"] as Array).size() == 10 and Profile.tickets("character") == t0 and Profile.currency("gems") == gem_before,
			"뽑기권: 10회 뽑기에 보석 대신 뽑기권 10장을 씀")
	shop.ask_purchase("hero_bundle")
	check(shop.confirm_purchase() and Profile.owned("character", "druid") >= 1, "상점: 용사 묶음 → 네 명 지급")
	var coins_before := Profile.currency("coins")
	shop.ask_purchase("gold_chest")
	check(shop.confirm_purchase() and Profile.currency("coins") == coins_before + 200000, "상점: 골드 상자 → 코인 200,000")
	shop.show_section("gacha")
	lobby.select_tab("battle", false)
	lobby.open_currency_shop()
	check(lobby.current_tab() == "gacha" and shop.section() == "currency", "상점: 위 재화 칩 [+] → 상점의 [재화] 칸")
	check(shop.section() == "currency" and (shop.buy_buttons["gems_650"] as Button).is_visible_in_tree() and not (shop.buy_buttons["vip"] as Button).is_visible_in_tree(),
			"상점: [재화] 칩 → 보석 · 코인 칸만")
	check((shop.buy_buttons["coins_55k"] as Button).text == "보석 250" and (shop.buy_buttons["gems_650"] as Button).text == "11,900원", "상점: 코인은 보석 값, 보석은 원 값으로 표시")
	var g0 := Profile.currency("gems")
	shop.ask_purchase("gems_650")
	check(shop._confirm_title.text == "보석 750" and shop._confirm_body.text == T.t("shop.gem_base", ["650", "100"])
			and shop._confirm_price.text == "11,900원" and shop._confirm_note.visible, "상점: 보너스 포함한 합계, 기본량과 보너스, 테스트 결제 안내")
	check(shop.confirm_purchase() and Profile.currency("gems") == g0 + 750, "상점: 보석 650 + 보너스 100 = 750 지급 (%d → %d)" % [g0, Profile.currency("gems")])
	shop.ask_purchase("gems_650")
	check(shop.confirm_purchase() and Profile.bought("gems_650") == 2, "상점: 재화 상품은 여러 번 살 수 있음")
	var c0 := Profile.currency("coins")
	var g1 := Profile.currency("gems")
	shop.ask_purchase("coins_55k")
	check(shop._accept.text == T.t("shop.exchange") and not shop._confirm_note.visible and not shop.confirm_refund.visible
			and shop._difference.text == T.t("shop.gem_after", [ShopPage.grouped(g1 - 250)]), "상점: 교환에 원화 결제 안내 없이 잔액을 미리 표시")
	check(shop.confirm_purchase() and Profile.currency("gems") == g1 - 250 and Profile.currency("coins") == c0 + 55000, "상점: 코인 55,000 = 보석 250 빠지고 코인 지급")
	Profile.data["wallet"]["gems"] = 10
	var c1 := Profile.currency("coins")
	shop.ask_purchase("coins_120k")
	check(shop.confirm_open() and shop._accept.disabled and shop._difference.text == T.t("shop.gem_short", ["490"]),
			"상점: 잔액 부족 시 모자란 금액과 비활성 교환 단추")
	check(not shop.confirm_purchase() and Profile.currency("gems") == 10 and Profile.currency("coins") == c1, "상점: 보석이 모자라면 아무것도 바뀌지 않음")
	Profile.data["shop"] = { "bought": {}, "perks": [] }
	shop.show_section("packages")
	shop.ask_purchase("vip")
	Profile.data["shop"]["perks"] = ["no_ads", "speed_x2"]
	check(shop.confirm_open() and Profile.has_perk("no_ads"), "상점: VIP 확인 도중 다른 경로로 혜택을 모두 획득")
	shop.refresh()
	shop.ask_purchase("vip")
	check(not shop.confirm_open() and not shop.confirm_purchase() and Profile.bought("vip") == 0
			and (shop.buy_buttons["vip"] as Button).disabled and (shop.buy_buttons["vip"] as Button).text == T.t("shop.owned"),
			"상점: 혜택을 모두 가진 사람(예전 올인원 등)은 VIP를 따로 살 수 없음")
	lobby.queue_free()
	await get_tree().process_frame
	check(Engine.time_scale == 1.0, "상점: 전투 밖에서는 시간 배율 1")
	Profile.data = saved
	Profile._apply_settings()


## 스팀판 「보석 모으기」 카드를 진짜 로비에서 누르면 그 창이 열린다
func test_steam_gem_cards_open_windows() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Edition.steam = true
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "tab": "gacha" })
	add_child(lobby)
	await get_tree().process_frame
	lobby._attendance.hide()
	lobby._shop_page.show_section("currency")
	await get_tree().process_frame
	var cards := lobby._shop_page.earn.cards
	check(cards.size() >= 2, "보석 모으기: 카드 %d장" % cards.size())
	for id: String in cards.keys():
		cards[id].go.pressed.emit()
		var shown := lobby.attendance_open() if id == "attendance" else lobby.daily_open() if id == "daily" else lobby.events_open()
		check(shown, "보석 모으기: 「%s」 카드가 그 창을 연다" % id)
		lobby.go_back()
		check(not lobby.overlay_open() and lobby.current_tab() == "gacha", "보석 모으기: 뒤로 가면 다시 상점 (%s)" % id)
	lobby.queue_free()
	await get_tree().process_frame
	Edition.steam = false
	Profile.data = saved
