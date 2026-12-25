## 뽑기: 규칙 · 화면 · 연출
extends "res://tests/suite.gd"


## 뽑기 규칙: 확률표가 실제 물건 · 등급과 맞고 합이 100%, 천장 안에 최고 등급이 반드시 나오고, 값 · 무료 · 보유 기록이 맞다
func test_gacha_rules() -> void:
	var wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	Gacha.date_override = "2026-12-15"
	var frost := Gacha.season()
	var plain := 0.0
	var boosted := 0.0
	for row: Dictionary in Gacha.rates("character"):
		if str(row["item"]) == "mage":
			boosted = float(row["percent"])
	Gacha.date_override = "2030-06-01"
	for row: Dictionary in Gacha.rates("character"):
		if str(row["item"]) == "mage":
			plain = float(row["percent"])
	check(Gacha.season().is_empty() and Gacha.pickup("character") == "" and Gacha.next_season().is_empty(), "뽑기 시즌: 기간 밖의 날은 시즌 없음 (표 그대로, 픽업 없음)")
	Gacha.date_override = "2026-12-15"
	check(str(frost.get("id", "")) == "frost" and Gacha.pickup("character") == "mage" and str(Gacha.season_at("2026-11-01").get("id", "")) == "harvest"
			and str(Gacha.next_season().get("id", "")) == "ember" and Gacha.days_until(str(frost["end"])) == 27 and Gacha.days_until("2026-12-15") == 0,
			"뽑기 시즌: 12월 15일 = 서리 축제(끝까지 %d일), 다음은 %s, 11월 1일은 수확의 달" % [Gacha.days_until(str(frost["end"])), str(Gacha.next_season().get("id", ""))])
	var first_epic: Dictionary = Gacha.rates("character").filter(func(row: Dictionary) -> bool: return str(row["rarity"]) == "epic")[0]
	check(boosted > plain * 1.8 and bool(first_epic["pickup"]) and str(first_epic["item"]) == "mage",
			"뽑기 픽업: 시즌 픽업의 확률이 오름 (마법사 %.1f%% → %.1f%%), 같은 등급의 맨 위에" % [plain, boosted])
	_check_pickup_share()
	var seasons_ok := GameDB.gacha_seasons.size() >= 2
	for i: int in GameDB.gacha_seasons.size() - 1:
		seasons_ok = seasons_ok and str(GameDB.gacha_seasons[i]["end"]) < str(GameDB.gacha_seasons[i + 1]["start"])
	check(seasons_ok, "뽑기 시즌 표: 날짜 순이고 기간이 겹치지 않음 (%d개)" % GameDB.gacha_seasons.size())
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	var table_ok := GameDB.gacha.size() > 0
	for row: Dictionary in GameDB.gacha:
		var item := str(row["item"])
		var own: Dictionary = GameDB.weapons.get(item, {}) if str(row["pool"]) == "weapon" else GameDB.tower_parts.get(item, {}) if str(row["pool"]) == "part" else {}
		table_ok = table_ok and Gacha.item_exists(str(row["pool"]), item) and (own.is_empty() or str(own.get("rarity", "")) == str(row["rarity"]))
	check(table_ok, "뽑기 표: 모든 줄의 물건이 있고 등급이 무기 · 부품 표와 같음 (%d줄)" % GameDB.gacha.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261213
	for pool: String in Gacha.POOLS:
		var total := 0.0
		for row: Dictionary in Gacha.rates(pool):
			total += float(row["percent"])
		var limit := Gacha.pity_limit(pool)
		var top := Gacha.top_rarity(pool)
		var ids := Gacha.rows(pool).map(func(row: Dictionary) -> String: return str(row["item"]))
		var rolled := Gacha.roll(pool, 2000, rng, 0)
		var dry := 0
		var worst := 0
		var inside := true
		var seen := {}
		for got: Dictionary in rolled["items"]:
			inside = inside and str(got["item"]) in ids
			seen[got["item"]] = true
			dry = 0 if str(got["rarity"]) == top else dry + 1
			worst = maxi(worst, dry)
		check(absf(total - 100.0) < 0.001 and Gacha.cost(pool, 1) > 0 and Gacha.cost(pool, Gacha.ten_count()) <= Gacha.cost(pool, 1) * Gacha.ten_count() and limit > 0,
				"뽑기 %s: 확률 합 %.2f%%, 값이 있고 묶음이 낱개보다 비싸지 않음, 천장 %d회" % [pool, total, limit])
		check(inside and seen.size() == ids.size() and worst < limit and int(rolled["pity"]) == dry,
				"뽑기 %s: 2000번 — 표의 물건만, 전부 한 번은 나옴, 최고 등급 없이 가장 길게 %d번 (천장 %d 미만)" % [pool, worst, limit])
	var forced := Gacha.roll("part", 1, rng, Gacha.pity_limit("part") - 1)
	check(str((forced["items"] as Array)[0]["rarity"]) == Gacha.top_rarity("part") and int(forced["pity"]) == 0, "뽑기 천장: 마지막 한 번은 최고 등급 확정 → 횟수 0 으로")
	Profile.data["wallet"] = { "coins": Gacha.cost("part", 1) * 2, "gems": 0 }
	check(Gacha.free_ready("part") and Gacha.any_free(), "뽑기 무료: 오늘 아직 안 썼으면 남아 있음")
	var free_pull := Gacha.pull("part", 1, rng)
	check(str(free_pull["error"]) == Gacha.OK and bool(free_pull["free"]) and Profile.currency("coins") == Gacha.cost("part", 1) * 2 and not Gacha.free_ready("part"),
			"뽑기 무료: 한 번은 값 없이, 쓰고 나면 오늘은 끝")
	var first: Dictionary = (free_pull["items"] as Array)[0]
	check(bool(first["new"]) and int(first["count"]) == 1 and Profile.owned("part", str(first["item"])) == 1, "뽑기 기록: 처음 얻은 물건은 new, 보유 1")
	var paid := Gacha.pull("part", 1, rng)
	check(str(paid["error"]) == Gacha.OK and not bool(paid["free"]) and Profile.currency("coins") == Gacha.cost("part", 1), "뽑기 값: 무료를 쓴 뒤에는 코인이 1회 값만큼 줄어듦")
	var before := Profile.currency("coins")
	var short := Gacha.pull("part", Gacha.ten_count(), rng)
	check(str(short["error"]) == Gacha.ERR_SHORT and (short["items"] as Array).is_empty() and Profile.currency("coins") == before, "뽑기 값: 모자라면 뽑히지 않고 코인도 그대로")
	check(str(Gacha.pull("nothing", 1, rng)["error"]) == Gacha.ERR_POOL and not Profile.spend("coins", before + 1) and Profile.spend("coins", 0), "뽑기 예외: 없는 묶음 거부, 모자란 값은 치르지 않음")
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	Profile.unlock_all = false
	var own_all: Variant = (GameDB.balance["gacha"] as Dictionary).get("own_everything", false)
	(GameDB.balance["gacha"] as Dictionary)["own_everything"] = false
	var worn_before := Profile.weapon_of("swordsman")
	check(Profile.has("character", "swordsman") and not Profile.has("character", "mage") and Profile.has("weapon", "training_sword") and not Profile.has("weapon", "obsidian_greatsword")
			and Profile.has("part", "base_oak") and not Profile.has("part", "base_crystal"), "보유: 첫 용사 · 기본 무기 · 히어로 타워의 처음 부품은 처음부터, 나머지는 뽑아야")
	check(not Profile.equip_weapon("swordsman", "obsidian_greatsword") and not Profile.equip_part("guardian", "base", "base_crystal") and Profile.weapon_of("swordsman") == ""
			and str(Profile.hero_parts("guardian")["base"]) == "base_oak", "보유: 얻지 못한 무기 · 부품은 장착되지 않음 (저장돼 있던 것도 기본으로)")
	Profile.gain("weapon", "obsidian_greatsword")
	Profile.gain("character", "mage")
	check(Profile.has("weapon", "obsidian_greatsword") and Profile.equip_weapon("swordsman", "obsidian_greatsword") and Profile.has("character", "mage"), "보유: 뽑아서 얻으면 장착 · 출전할 수 있음")
	Profile.equip_weapon("swordsman", "")
	Profile.unlock_all = true
	(GameDB.balance["gacha"] as Dictionary)["own_everything"] = own_all
	Profile.equip_weapon("swordsman", worn_before)
	Gacha.date_override = ""
	Profile.data["wallet"] = wallet
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }


## 시즌 픽업: 화면에 적는 배수(boost)만큼 정확히 오르고, 등급별 확률 합은 시즌이 없을 때와 같다. 캐릭터 하나가 확률을 독차지하지 않는다
func _check_pickup_share() -> void:
	var today := Gacha.date_override
	for season: Dictionary in GameDB.gacha_seasons:
		for pool: String in Gacha.POOLS:
			Gacha.date_override = "2030-06-01"
			var tiers := Gacha.rarity_rates(pool)
			var before := {}
			for row: Dictionary in Gacha.rates(pool):
				before[row["item"]] = row["percent"]
			Gacha.date_override = str(season["start"])
			var ok := true
			var up := 0.0
			var most := 0.0
			for row: Dictionary in Gacha.rates(pool):
				most = maxf(most, float(row["percent"]))
				if row["pickup"]:
					up = float(row["percent"]) / float(before[row["item"]])
			var now := Gacha.rarity_rates(pool)
			for rarity: String in tiers:
				ok = ok and absf(float(tiers[rarity]) - float(now[rarity])) < 0.001
			check(ok and absf(up - float(season["boost"])) < 0.001 and (pool != "character" or most < 30.0),
					"뽑기 픽업 %s · %s: 확률이 정확히 %.1f배, 등급별 합은 그대로, 가장 높은 확률 %.1f%%" % [season["id"], pool, up, most])
	Gacha.date_override = today


## 뽑기 탭: 종류 칸 셋 · 무대 · 확률 표 · 뽑으면 연출이 돌고 스스로 끝남 · 건너뛰기 · 무료 점 · 값이 모자라면 안내
func test_rate_text() -> void:
	check(Gacha.percent_text(0.625) == "0.63%" and Gacha.percent_text(0.1) == "0.10%" and Gacha.percent_text(29.2) == "29.20%" and Gacha.percent_text(1.005) == "1.01%" and Gacha.percent_text(100.0) == "100.00%",
			"확률 글: 소수 셋째 자리에서 반올림, 어느 기기에서나 같다")


func test_gacha_page() -> void:
	var wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	Gacha.date_override = "2026-12-15"
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	Profile.data["wallet"] = { "coins": 100000, "gems": 0 }
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "tab": "gacha" })
	add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	var page := lobby._gacha_page
	page.animate_switch = false
	var home := page.home
	check(page.is_visible_in_tree() and page.is_home() and home.carousel.slide_count() == Gacha.POOLS.size() + 2 and home.rows.size() == Gacha.POOLS.size()
			and home.carousel.current_id() == GachaHome.SEASON_SLIDE and lobby.tab_badge("gacha"), "뽑기 첫 화면: 배너 %d장(시즌 + 이벤트 + 뽑기마다, 처음은 시즌) · 목록 %d줄, 무료가 남아 [뽑기] 칸에 알림 점" % [home.carousel.slide_count(), home.rows.size()])
	check(GachaHome.free_left() == Gacha.POOLS.size() and not home.free_button.disabled and GachaHome.clock_text(3723) == "01:02:03"
			and GachaHome.seconds_to_reset() > 0 and GachaHome.seconds_to_reset() <= GachaHome.DAY_SEC, "뽑기 이벤트: 매일 무료 %d번 남음, 초기화까지 %s" % [GachaHome.free_left(), GachaHome.clock_text(GachaHome.seconds_to_reset())])
	var before_slide := home.carousel.index()
	home.carousel.go(1)
	await pass_time(0.7)
	check(home.carousel.index() == (before_slide + 1) % home.carousel.slide_count() and not home.carousel.is_moving(), "뽑기 캐러셀: 다음 배너로 넘어가 멈춤 (%d → %d)" % [before_slide, home.carousel.index()])
	home.carousel.tap()
	check(not page.is_home() and page.pool() == Gacha.POOLS[0] and page.stage.motif() == "snow" and page.stage.featured_rarity() == Gacha.top_rarity(Gacha.POOLS[0]),
			"뽑기 캐러셀: 배너를 누르면 무대로 — 시즌 분위기(%s), 대표는 가장 높은 등급(%s)" % [page.stage.motif(), page.stage.featured()])
	var preview_wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	var preview_book: Dictionary = (Profile.data["gacha"] as Dictionary).duplicate(true)
	var stage := page.stage
	var poses: Dictionary = JsonIO.read(GachaStage.Portrait.POSES).get("data", {})
	var misaligned: Array[String] = []
	for row: Dictionary in Gacha.rates("character"):
		var hero := str(row["item"])
		if not _summon_pose_matches(hero, poses.get(hero, {})):
			misaligned.append(hero)
	check(misaligned.is_empty(), "뽑기 미리보기: 초상 크기·두 눈·손·빛 위치가 어긋난 용사 %s" % [misaligned])
	for pool: String in Gacha.POOLS:
		page.select_pool(pool)
		var rates := Gacha.rates(pool)
		check(not stage.is_reacting() and stage.feature_index() == 0, "뽑기 미리보기 %s: 종류를 바꾸면 반응 종료·첫 칸으로 초기화" % pool)
		var ordered := not rates.is_empty() and stage.feature_count() == rates.size()
		for row: Dictionary in rates:
			ordered = ordered and stage.featured() == str(row["item"]) and stage.featured_pickup() == bool(row["pickup"])
			stage.step(1)
		check(ordered and stage.featured() == str(rates[0]["item"]), "뽑기 미리보기 %s: 확률표 순서대로 마지막에서 처음까지 순환" % pool)
		stage.step(-1)
		stage.react()
		check(stage.is_reacting() and not rates.is_empty() and stage.featured() == str(rates.back()["item"]), "뽑기 미리보기 %s: 처음에서 이전으로 가면 마지막 물건이 반응" % pool)
	page.select_pool(Gacha.POOLS[0])
	check(not page.reveal.is_playing() and Profile.data["wallet"] == preview_wallet and Profile.data["gacha"] == preview_book,
			"뽑기 미리보기: 이동·반응 중 추첨 없이 재화와 보유·무료·천장 기록 유지")
	page.back_button.pressed.emit()
	check(page.is_home(), "뽑기 무대: [목록] 칸으로 첫 화면에 돌아옴")
	home.free_button.pressed.emit()
	check(not page.is_home() and page.pool() == Gacha.POOLS[0], "뽑기 이벤트: [받기] → 무료가 남은 첫 뽑기로")
	page.show_home(false)
	(home.rows["weapon"] as Button).pressed.emit()
	check(not page.is_home() and page.pool() == "weapon" and page.banner_buttons.size() == Gacha.POOLS.size(), "뽑기 목록: 줄을 누르면 그 무대로, 무대 위에는 종류 칸 %d개" % page.banner_buttons.size())
	(page.banner_buttons["part"] as Button).pressed.emit()
	check(page.pool() == "part" and page.stage.pool() == "part" and page.stage.feature_count() == Gacha.rows("part").size()
			and page.stage.featured_rarity() == Gacha.top_rarity("part"), "뽑기 탭: 칸을 누르면 무대가 그 종류로 (대표는 가장 높은 등급부터)")
	page.rates_button.pressed.emit()
	check(page.is_rates_open() and page.rate_row_count() == Gacha.rows("part").size() + Gacha.rarity_rates("part").size(), "뽑기 확률 표: 모든 물건 + 등급별 합계 %d줄" % page.rate_row_count())
	check(not page.pull(1) and not page.reveal.is_playing(), "확률표를 보는 동안에는 뒤에 있는 뽑기가 실행되지 않음")
	page.close_rates()
	var notices: Array[String] = []
	page.notice_requested.connect(func(text: String) -> void: notices.append(text))
	page.one_button.pressed.emit()
	check(page.reveal.is_playing() and page.reveal.is_waiting() and not page.reveal.is_done() and page.reveal.item_count() == 1 and Profile.currency("coins") == 100000,
			"뽑기 1회: 마법진이 기다림(눌러서 소환), 오늘 첫 번은 무료")
	check(not page.pull(1), "뽑기: 연출이 도는 동안에는 또 뽑히지 않음")
	page.reveal.open()
	check(not page.reveal.is_waiting() and not page.reveal.is_done(), "뽑기 연출: 누르면 차오르기 시작")
	await pass_time(page.reveal.length() + 0.4)
	check(page.reveal.is_done() and page.reveal.flipped_count() == 1 and page.reveal.ok_button.is_visible_in_tree(), "뽑기 연출: %.1f초 뒤 스스로 끝나고 단추가 나옴" % page.reveal.length())
	page.reveal.again_button.pressed.emit()
	check(page.reveal.is_playing() and page.reveal.is_waiting() and Profile.currency("coins") == 100000 - Gacha.cost("part", 1), "뽑기 한 번 더: 값을 치르고 연출을 다시")
	var high: Array[Dictionary] = [{ "item": "rune_crit", "rarity": "epic", "pickup": false, "new": true, "count": 1 }]
	page.reveal.play("part", high)
	page.reveal.open()
	var cut_seen := false
	var left := page.reveal.length() + 0.4
	while left > 0.0:
		cut_seen = cut_seen or page.reveal.cutin_index() == 0
		await get_tree().process_frame
		left -= get_process_delta_time()
	check(cut_seen and page.reveal.is_done() and page.reveal.cutin_index() == -1, "뽑기 컷인: 높은 등급은 뒤집힐 때 컷인이 돌고, 끝나면 사라짐")
	page.reveal.ok_button.pressed.emit()
	check(not page.reveal.is_playing() and not page.reveal.visible, "뽑기 연출: [확인] 으로 닫힘")
	page.ten_button.pressed.emit()
	await get_tree().process_frame
	page.reveal.skip()
	check(page.reveal.is_done() and page.reveal.item_count() == Gacha.ten_count() and page.reveal.flipped_count() == Gacha.ten_count()
			and Profile.currency("coins") == 100000 - Gacha.cost("part", 1) - Gacha.cost("part", Gacha.ten_count()), "뽑기 %d회: 건너뛰면 모두 뒤집힌 끝 장면" % Gacha.ten_count())
	page.reveal.close()
	check(not (page._dots["part"] as Panel).visible and (page._dots["weapon"] as Panel).visible, "뽑기 무료 점: 쓴 종류는 꺼지고 남은 종류는 켜져 있음")
	(page.banner_buttons["weapon"] as Button).pressed.emit()
	page.ten_button.pressed.emit()
	check(not page.reveal.is_playing() and notices.size() == 1 and notices[0] == T.t("gacha.short.gems"), "뽑기: 보석이 모자라면 연출 없이 안내")
	lobby.queue_free()
	await get_tree().process_frame
	Gacha.date_override = ""
	Profile.data["wallet"] = wallet
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }


## 초상 규격이나 여백이 바뀌면 눈꺼풀과 손끝 효과가 그림에서 벗어날 수 있다. 원본 픽셀로 확인한다.
func _summon_pose_matches(id: String, rig: Dictionary) -> bool:
	var art := Gacha.item_texture("character", id)
	if art == null or rig.is_empty():
		return false
	var image := Image.new()
	var extent: Array = rig.get("size", [])
	if extent.size() != 2 or image.load_png_from_buffer(FileAccess.get_file_as_bytes(art.resource_path)) != OK:
		return false
	if image.get_size() != Vector2i(int(extent[0]), int(extent[1])):
		return false
	for key: String in ["eye_l", "eye_r", "focus", "hand"]:
		var v: Array = rig.get(key, [])
		if v.size() < 2 or not Rect2i(Vector2i.ZERO, image.get_size()).has_point(Vector2i(roundi(v[0]), roundi(v[1]))):
			return false
		var pixel := image.get_pixel(roundi(v[0]), roundi(v[1]))
		if pixel.a < 0.5 or (key.begins_with("eye") and (v.size() != 4 or pixel.get_luminance() > 0.42)):
			return false
	return rig["eye_l"][0] < rig["eye_r"][0]


## 정해진 결과를 재생해 공개 순서와 경계를 확인한다. 실제 시간이나 추첨 결과에 의존하지 않는다.
func test_gacha_reveal() -> void:
	var saved_book: Dictionary = Profile.data["gacha"]
	Profile.data["gacha"] = { "owned": {}, "pity": { "weapon": 4 }, "free": {} }
	var book: Dictionary = (Profile.data["gacha"] as Dictionary).duplicate(true)
	var wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	check(Profile.tickets("weapon") == 0 and Profile.gacha_pity("weapon") == 4 and Profile.data["gacha"] == book,
			"뽑기권 항목이 없던 저장 파일은 조회만으로 바뀌지 않음")
	var reveal := GachaReveal.new()
	add_child(reveal)
	var common := { "item": "oak_staff", "rarity": "common" }
	var rare := { "item": "royal_blade", "rarity": "rare" }
	var epic := { "item": "starlight_staff", "rarity": "epic" }
	var legend := { "item": "dawn_saber", "rarity": "legend" }
	var ten: Array[Dictionary] = [common, rare, epic, legend, common, rare, common, rare, common, epic]
	reveal.play("weapon", [epic])
	var epic_sec := reveal.length()
	reveal.play("weapon", [legend])
	check(reveal.length() > epic_sec, "뽑기 연출: 전설 한 장은 영웅 한 장보다 길게 공개")
	reveal.play("weapon", ten)
	reveal._process(float(GameDB.bal("gacha.reveal.ready_auto_sec", 5.0)))
	check(not reveal.is_waiting() and reveal.best_rarity() == "legend", "뽑기 연출: 입력이 없어도 자동 시작, 최고 등급은 전설")
	var seals: Array[int] = []
	var cuts: Array[int] = []
	var order_ok := true
	var flipped := 0
	var first_seal_sec := 0.0
	for frame: int in ceili(reveal.length() * 60.0) + 1:
		reveal._process(1.0 / 60.0)
		var seal := reveal.seal_index()
		var cut := reveal.cutin_index()
		var count := reveal.flipped_count()
		order_ok = order_ok and count >= flipped and count <= flipped + 1
		if seal >= 0:
			order_ok = order_ok and cut == -1 and count == reveal._place[seal]
			if seals.is_empty():
				first_seal_sec = (frame + 1) / 60.0
			if seals.is_empty() or seals.back() != seal:
				seals.append(seal)
		if cut >= 0:
			order_ok = order_ok and count == reveal._place[cut] + 1 and cut in seals
			if cuts.is_empty() or cuts.back() != cut:
				order_ok = order_ok and flipped == reveal._place[cut]
				cuts.append(cut)
		flipped = count
	check(order_ok and seals == [2, 9, 3] and cuts == seals, "뽑기 연출: 보통 카드를 먼저 열고, 영웅 → 전설 순서로 봉인 후 공개와 동시에 컷인 (봉인 %s, 컷인 %s)" % [seals, cuts])
	check(reveal.is_done() and flipped == ten.size() and reveal.cutin_index() == -1, "뽑기 연출: 마지막 고등급의 컷인이 끝난 뒤 열 장 모두 공개")
	check(absf(first_seal_sec - reveal.plan.reveal_at[2] + reveal.plan.seals[2]) < 1.0, "뽑기 연출: 멈칫을 더해도 봉인은 시간표대로 온다")
	reveal.play("weapon", ten)
	reveal.open()
	reveal._process(reveal.plan.reveal_at[2] - reveal.plan.seals[2] + 0.01)
	check(reveal.seal_index() == 2, "뽑기 연출: 첫 고등급의 봉인 중 건너뛰기 준비")
	reveal.skip()
	check(reveal.is_done() and reveal.flipped_count() == ten.size() and reveal.seal_index() == -1 and reveal.cutin_index() == -1,
			"뽑기 연출: 봉인 중 건너뛰면 곧바로 결과만 표시")
	var settled := Profile.data.duplicate(true)
	reveal.inspect_card(ten.size())
	check(reveal._inspect < 0 and reveal.ok_button.is_visible_in_tree(), "뽑기 연출: 범위 밖의 카드는 다시 보기를 열지 않음")
	reveal.inspect_card(3)
	reveal._process(0.78)
	check(reveal._inspect == 3 and reveal.is_done() and reveal.flipped_count() == ten.size()
			and not reveal.again_button.is_visible_in_tree() and Profile.data == settled,
			"뽑기 연출: 건너뛴 전설 무기 다시 보기는 재화·지급·뒤집은 수를 바꾸지 않음")
	reveal.play("weapon", [rare])
	check(reveal.is_waiting() and reveal.flipped_count() == 0 and reveal.best_rarity() == "rare" and not reveal.ok_button.is_visible_in_tree(),
			"뽑기 연출: 다시 시작하면 이전 등급·뒤집은 수·결과 단추 초기화")
	reveal.open()
	reveal._process(reveal.length() + 1.0)
	check(reveal.is_done() and reveal.flipped_count() == 1 and reveal.ok_button.is_visible_in_tree(), "뽑기 연출: 한 프레임에 끝까지 지나도 결과와 단추 표시")
	reveal.close()
	reveal.queue_free()
	check(Profile.data["gacha"] == book and Profile.data["wallet"] == wallet, "뽑기 연출: 재생과 건너뛰기로 보유·천장·무료 기록과 재화가 바뀌지 않음")
	Profile.add_tickets("weapon", 2)
	check(Profile.tickets("weapon") == 2 and Profile.gacha_pity("weapon") == 4,
			"뽑기권을 받을 때는 예전 기록을 유지하고 수량을 반영")
	Profile.data["gacha"] = saved_book


## 별을 묶은 사슬: 누를 때마다 하나씩, 빛깔은 결과를 넘지 않게 오르고, 전설만 불이 꺼진다
func test_star_seal() -> void:
	var cfg: Dictionary = GameDB.bal("gacha.reveal", {})
	var want := { "common": ["common", "common", "common"], "rare": ["rare", "rare", "rare"], "epic": ["rare", "epic", "epic"], "legend": ["rare", "epic", "epic"] }
	for rarity: String in Gacha.RARITY_RANK:
		var plan := SummonPlan.new([rarity] as Array[String], [""] as Array[String], cfg, false)
		check(plan.tiers == (want[rarity] as Array) and (plan.hush_at >= 0.0) == (rarity == "legend"), "봉인: %s 의 빛깔은 결과보다 높게 보이지 않고, 암전은 전설에만 (%s)" % [rarity, plan.tiers])
	var reveal := GachaReveal.new()
	add_child(reveal)
	var legend: Array[Dictionary] = [{ "item": "dawn_saber", "rarity": "legend" }]
	reveal.play("weapon", legend)
	reveal.hurry()
	reveal._process(0.1)
	check(not reveal.is_waiting() and reveal._rite._chains[2].is_broken() and not reveal._rite._chains[1].is_broken(), "봉인: 첫 누름에 앞의 사슬 하나만 끊긴다")
	reveal.hurry()
	check(reveal._t < reveal.plan.strikes[1], "봉인: 너무 빨리 두 번 누른 것은 세지 않는다")
	for turn: int in 2:
		reveal._process(0.6)
		reveal.hurry()
		reveal._process(0.12)
	check(reveal._t >= reveal.plan.strikes[2] and reveal._t < reveal.plan.hush_at + 0.3 and reveal._rite._chains.all(func(chain: Node) -> bool: return chain.call("is_broken")), "봉인: 세 번 누르면 사슬이 모두 끊긴다")
	var dark := reveal._t
	reveal.hurry()
	check(reveal._t == dark, "봉인: 암전은 눌러도 건너뛰지 않는다")
	reveal.leap_out()
	check(reveal.seal_index() == 0 and not reveal.is_done(), "건너뛰기: 아직 못 본 전설이 있으면 그 카드부터 보여 준다")
	reveal.leap_out()
	check(reveal.is_done() and reveal.ok_button.is_visible_in_tree() and not reveal.skip_button.visible, "건너뛰기: 한 번 더 누르면 결과로")
	reveal.close()
	var rows: Array[Dictionary] = [{ "item": "oak_staff", "rarity": "common" }, { "item": "royal_blade", "rarity": "rare" }]
	reveal.play("weapon", rows)
	reveal.leap_out()
	check(reveal.is_done() and reveal.flipped_count() == 2, "건너뛰기: 전설이 없으면 바로 결과로")
	reveal.close()
	check(reveal._soft == 0.0, "뽑기 연출: 닫으면 배경음악이 제 크기로 돌아온다")
	reveal.play("weapon", legend)
	var taps := 0
	while not reveal.is_done() and taps < 400:
		reveal.hurry()
		reveal._process(0.05)
		taps += 1
	check(reveal.is_done(), "뽑기 연출: 계속 눌러도 끝까지 간다 (%d번)" % taps)
	reveal.queue_free()


## 가로 화면: 카드 · 틀이 화면 안에 있고, 무대가 화면 폭만큼 늘어나지 않는다
func test_wide_stage() -> void:
	for view: Vector2 in [Vector2(720, 1280), Vector2(2275, 1280), Vector2(1707, 1280)]:
		var width: float = GachaReveal.Hall.stage_width(view)
		check(width <= view.x and width <= view.y * 0.7, "뽑기 무대: %s 에서 폭 %.0f" % [view, width])


## 카드의 빛이 카드의 실제 외곽을 따라가고, 전설 틀 바깥에 어두운 띠가 없고, 배경 이음매의 밝기가 같다
func test_card_outline() -> void:
	var back := Image.load_from_file("res://art/gacha/card_back.png")
	var rim := Image.load_from_file("res://art/gacha/card_rim.png")
	var pad := int(GachaReveal.Card.BACK_RIM_PAD)
	check(rim.get_size() == back.get_size() + Vector2i.ONE * pad * 2, "카드 빛: 그림 크기 = 뒷면 + 여백 %d" % pad)
	var worst := 0
	for y: int in range(0, back.get_height(), 16):
		var card := 0
		while back.get_pixel(card, y).a < 0.5:
			card += 1
		var light := 0
		for x: int in range(1, pad + 80):
			if rim.get_pixel(x, y + pad).a > rim.get_pixel(light, y + pad).a:
				light = x
		worst = maxi(worst, absi(light - pad - card))
	check(worst <= 6, "카드 빛: 가장 밝은 줄이 카드 외곽에서 %d점 이내 (한도 6)" % worst)
	var hall := GachaReveal.Hall
	check(hall._shade(0.7, 0.0, 1.0) == Color(0.7, 0.7, 0.7), "소환 배경: 이어 붙인 자리의 밝기가 가운데 그림과 같다")
	var reveal := GachaReveal.new()
	add_child(reveal)
	var rows: Array[Dictionary] = [{ "item": "oak_staff", "rarity": "common" }, { "item": "dawn_saber", "rarity": "legend" }]
	reveal.play("weapon", rows)
	reveal.open()
	reveal._process(reveal.plan.reveal_at[0] + 0.12)
	await get_tree().process_frame
	await get_tree().process_frame
	var face := reveal._faces[0]
	var box := reveal._focus._face_box(0)
	check(face._light.visible and box.get_center().is_equal_approx(face.position) and box.size.is_equal_approx(reveal._plain_slot(0).size * face.scale), "카드 빛: 튀어 오르는 카드에 붙어 같이 움직인다")
	reveal.queue_free()


## 정체가 드러나는 찰나 · 영웅의 띠 · 손에 오는 세기
func test_reveal_punch() -> void:
	var strip: GDScript = load("res://game/app/pages/summon_strip.gd")
	check(strip.call("opening", 0.0, 1.0) == 0.0 and absf(float(strip.call("opening", 1.2, 1.0)) - 1.0) < 0.02 and strip.call("opening", 1.2, 0.0) == 0.0, "영웅의 띠: 닫힌 데서 벌어지고, 자리로 돌아갈 때 다시 닫힌다")
	var plan := SummonPlan.new(["legend"] as Array[String], [""] as Array[String], GameDB.bal("gacha.reveal", {}), false)
	var hearts := plan.cues.filter(func(cue: Dictionary) -> bool: return cue["sound"] == "gacha_beat")
	var weakest := 1.0
	for hit: Dictionary in plan.hits:
		weakest = minf(weakest, float(hit["punch"]))
	var felt := hearts.filter(func(cue: Dictionary) -> bool: return cue.has("buzz"))
	check(felt.size() == plan.beats.size() * 2 and felt.all(func(cue: Dictionary) -> bool: return cue["buzz"] > 0.0 and cue["buzz"] < weakest), "진동: 심장 박동은 어떤 충격보다도 약하게 온다")
	var reveal := GachaReveal.new()
	add_child(reveal)
	var rows: Array[Dictionary] = [{ "item": "mage", "rarity": "epic" }]
	reveal.play("character", rows)
	check(reveal._portraits.art.get("mage") != null, "영웅의 띠: 도감 원화를 미리 부른다")
	reveal.open()
	reveal.skip()
	await get_tree().process_frame
	await get_tree().process_frame
	check(reveal._heroes[0]._ink.get_shader_parameter("opacity") == 1.0, "그림자에서 건너뛰어도 결과의 용사가 흐려지지 않는다")
	reveal.close()
	reveal.queue_free()
