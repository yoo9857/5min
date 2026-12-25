## 스팀판 · 체험판 (game/app/edition.gd): 현금 상품 · 광고 제안 · 2배속이 없고, 체험판은 첫 챕터만. 폰판은 그대로
extends RefCounted


func run(check: Callable, host: Node) -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var was := [Edition.steam, Edition.demo, Profile.unlock_all]
	Profile.unlock_all = false
	Profile.data["shop"] = { "bought": {}, "perks": [] }
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	var phone := GameDB.shop_ids().size()
	check.call(not Edition.steam and not Edition.demo and not Profile.has_perk("speed_x2"), "판: 폰 · 개발 실행은 스팀판 · 체험판이 아님")
	var phone_shop := ShopPage.new()
	host.add_child(phone_shop)
	check.call(phone_shop.earn == null and phone_shop.bar.parts == ShopPage.SECTIONS.size(), "폰판: 상점에 보석 모으기가 없고 탭은 그대로")
	phone_shop.free()
	Edition.steam = true
	var rows := GameDB.shop_ids().map(func(id: String) -> Dictionary: return GameDB.shop[id])
	check.call(rows.size() > 0 and rows.size() < phone and rows.all(func(row: Dictionary) -> bool: return str(row["pay"]) == "gems"),
			"스팀판: 상점에 현금 상품 없음 (%d → %d개)" % [phone, rows.size()])
	check.call(not Profile.has_perk("speed_x2") and not Profile.has_perk("no_ads"), "스팀판: 2배속 · VIP 혜택 없음")
	check.call(not Profile.has("character", "archivist") and Profile.has("character", str(GameDB.bal("gacha.starter_class", ""))),
			"스팀판: 테스트용 전부 보유가 켜져 있어도 시작 용사만 가짐")
	var shop := ShopPage.new()
	shop.size = Vector2(720, 1040)
	host.add_child(shop)
	await host.get_tree().process_frame
	var shown: Array = shop._chips.keys().filter(func(id: String) -> bool: return (shop._chips[id] as Button).visible)
	check.call(shown == Edition.SHOP and shop._chips["currency"].anchor_right == 1.0 and shop._chips["gacha"].anchor_right == 0.5,
			"스팀판: 상점 칸은 뽑기 · 재화 둘이 폭을 나눠 채움 %s" % [shown])
	await _earn(check, host, shop)
	shop.queue_free()
	Edition.demo = true
	var forest := GameDB.stage_ids("forest")
	var stars := {}
	for id: String in forest:
		stars[id] = 3
	Profile.data["story"] = { "stars": stars, "chests": {}, "stage": "" }
	check.call(Profile.chapter_open("forest") and not Profile.chapter_open("pass") and not Profile.select_stage("pass_1"),
			"체험판: 첫 챕터를 다 깨도 다음 챕터는 닫혀 있음")
	(Profile.data["story"]["stars"] as Dictionary).erase("forest_10")
	check.call(str(Profile.stage_outcome("forest_10", true, 3)["next"]) == "", "체험판: 1-10 을 처음 깨도 결과가 닫힌 챕터를 가리키지 않음")
	Profile.data["story"]["stars"]["forest_10"] = 3
	check.call(str(GameDB.stages[Profile.current_stage()]["chapter"]) == "forest", "체험판: 출전할 스테이지는 늘 첫 챕터 안")
	Edition.demo = false
	check.call(Profile.chapter_open("pass"), "정식판: 첫 챕터를 깨면 다음 챕터가 열림 (체험판 기록 그대로)")
	Edition.steam = was[0]
	Edition.demo = was[1]
	Profile.unlock_all = was[2]
	Profile.data = saved


## [재화] 탭의 「보석 모으기」: 출석 · 일일 미션 · 보석이 남은 이벤트가 카드로 나오고, 단추가 그 창의 이름을 알린다
func _earn(check: Callable, host: Node, shop: ShopPage) -> void:
	shop.show_section("currency")
	await host.get_tree().process_frame
	var cards := shop.earn.cards
	var expected: Array = ["attendance", "daily"]
	for id: String in Profile.events_open():
		var end := Time.get_unix_time_from_datetime_string(str(GameDB.events[id]["end"]) + "T00:00:00")
		var now := Time.get_unix_time_from_datetime_string(Gacha.today() + "T00:00:00")
		if ShopPage.GemSources.event_gems(id, roundi(float(end - now) / 86400.0)) > 0:
			expected.append(id)
	check.call(cards.keys() == expected, "스팀판: 보석 모으기 카드 = 출석 · 일일 미션 · 열린 이벤트 %s" % [cards.keys()])
	var sum := func(total: int, row: Dictionary) -> int: return total + int(row.get("gems", 0))
	var week: int = GameDB.attendance.reduce(sum, 0)
	check.call(week > 0 and cards["attendance"]._gems.text == ShopPage.grouped(week), "스팀판: 카드의 보석 양은 출석 표의 합 (%d)" % week)
	var asked: Array[String] = []
	shop.earn_requested.connect(func(id: String) -> void: asked.append(id))
	for id: String in cards:
		cards[id].go.pressed.emit()
	check.call(asked == Array(expected, TYPE_STRING, "", null), "스팀판: 카드의 단추가 그 창을 부름 %s" % [asked])
	check.call(shop.bar.parts == Edition.SHOP.size(), "스팀판: 탭 막대의 칸막이는 탭 수만큼")
