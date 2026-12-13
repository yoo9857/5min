## 뽑기 화면 실행 검증: 로비 · 확률 표 · 소환 · 봉인 · 컷인 · 결과 · 용사 다시 보기를 찍는다. 화면이 필요하므로 --headless 없이:
##   godot --path . res://tools/verify/gacha_shots.tscn
## 결과: evidence/gacha_<날짜_시각>/ (one_* · ten_* · solo_* · legend_* · heroes_* · lang_<언어>* .png, summary.json)
extends Node

var _dir := ""
var _errors_before := 0
var _shots: Array[String] = []
var _problems: Array[String] = []


func _ready() -> void:
	_dir = "res://evidence/gacha_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_errors_before = GameLog.error_count
	Profile.open("user://verify_gacha.json")
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	Profile.data["wallet"] = { "coins": 6400, "gems": 1500 }
	Profile.set_setting("language", "ko")
	Gacha.date_override = "2026-12-15"
	var lobby := await _lobby()
	var page: GachaPage = lobby._gacha_page
	_expect(lobby.tab_badge("gacha") and page.is_home(), "들어오면 첫 화면이고, 무료 뽑기가 남아 있으면 [뽑기] 칸에 빨간 점")
	await _shot("home")
	page.home.carousel.go(1)
	await _wait(0.2)
	await _snap("home_sliding")
	await _shot("home_slide_2")
	page.home.carousel.go(1)
	await _shot("home_slide_3")
	page.home.carousel.go(1)
	await _shot("home_slide_4")
	page.home.carousel.go(1)
	await _shot("home_slide_5")
	page.open_pool("character")
	await _wait(0.07)
	await _snap("open_mid")
	await _shot("free")
	await _preview(page)
	_expect(page.pull(1) and Profile.currency("gems") == 1500, "오늘의 첫 한 번은 무료 (보석이 줄지 않는다)")
	await _wait(0.6)
	_expect(page.reveal.is_waiting(), "마법진이 눌러 주기를 기다린다")
	await _snap("one_wait")
	var reveal := page.reveal
	reveal.open()
	await _opening(reveal, "one_charge", "one_burst")
	var before := reveal._seals[0] * 0.4 if reveal._seals[0] > 0.0 else reveal._n("flip_sec") * 0.3
	await _at(reveal, reveal._reveal_at[0] - before)
	await _snap("one_flip")
	await _finished(reveal, "one_done")
	page.reveal.ok_button.pressed.emit()
	_expect(not page.reveal.is_playing(), "[확인] 을 누르면 닫힌다")
	for id: String in Gacha.POOLS:
		Profile.record_gacha(id, Profile.gacha_pity(id), Gacha.today())
		page.select_pool(id)
		await _shot("page_" + id)
	page.select_pool("part")
	await _wait(float(GameDB.bal("gacha.stage.feature_sec", 3.6)) + 0.5)
	_expect(page.stage.feature_index() == 1, "미리보기 자동 전환")
	await _snap("page_part_next")
	_tap(page.stage.get_global_rect().get_center())
	await _shot("page_part_rate")
	page.open_rates()
	_expect(page.rate_row_count() >= Gacha.rows("part").size(), "확률 표에 모든 물건이 나온다")
	await _shot("rates")
	page.close_rates()
	var coins := Profile.currency("coins")
	_expect(page.pull(Gacha.ten_count()) and Profile.currency("coins") == coins - Gacha.cost("part", Gacha.ten_count()), "10회 뽑기는 값을 치른다")
	page.reveal.close()
	var show: Array[Dictionary] = []
	for row: Array in [["base_oak", "rare", true], ["body_frost", "rare", true], ["weapon_crystal", "epic", true], ["rune_chain", "rare", false], ["base_stone", "rare", true],
			["weapon_cannon", "rare", false], ["body_fire", "rare", true], ["rune_crit", "epic", true], ["base_oak", "rare", false], ["weapon_crossbow", "rare", true]]:
		show.append({ "item": row[0], "rarity": row[1], "new": row[2], "count": 1 if row[2] else 3, "pickup": row[0] == "weapon_crystal" })
	_sample(reveal, "part", show)
	reveal.open()
	await _opening(reveal, "ten_charge", "ten_flash")
	await _at(reveal, reveal._deal_start() + reveal._n("deal_sec") * 0.65)
	await _snap("ten_deal")
	await _at(reveal, reveal._reveal_at[0] + reveal._n("flip_gap") * 0.5)
	await _snap("ten_flip_a")
	await _seal(reveal, 2, "ten_seal")
	await _cut(reveal, 2, "ten_cutin_in", 0.13)
	await _cut(reveal, 2, "ten_cutin")
	await _at(reveal, reveal._reveal_at[2] + reveal._cuts[2] - reveal._n("return_sec") * 0.5)
	await _snap("ten_cutin_out")
	await _at(reveal, reveal._reveal_at[5] + reveal._n("flip_gap") * 0.5)
	await _snap("ten_flip_b")
	await _finished(reveal, "ten_done")
	page.reveal.close()
	_sample(reveal, "part", show)
	await _wait(0.3)
	page.reveal.skip()
	_expect(page.reveal.is_done() and page.reveal.flipped_count() == show.size(), "건너뛰면 모두 뒤집힌 끝 장면")
	await _shot("ten_skipped")
	page.reveal.close()
	var wallet: Dictionary = Profile.data["wallet"]
	Profile.data["wallet"] = { "coins": 120, "gems": 0 }
	page.select_pool("part")
	_expect(not page.pull(Gacha.ten_count()) and not page.reveal.is_playing(), "값이 모자라면 뽑히지 않는다")
	await _snap("short")
	page.show_home(false)
	await _shot("home_used")
	Profile.data["wallet"] = wallet
	for id: String in ["character", "weapon"]:
		page.select_pool(id)
		var item := "mage" if id == "character" else "obsidian_greatsword"
		_sample(reveal, id, [{ "item": item, "rarity": "epic", "new": true, "count": 1, "pickup": item == Gacha.pickup(id) }])
		reveal.open()
		await _seal(reveal, 0, "solo_%s_seal" % id)
		if id == "character":
			await _cut(reveal, 0, "solo_character_closeup", 0.12)
		await _cut(reveal, 0, "solo_%s_cutin" % id)
		await _finished(reveal, "solo_" + id)
		reveal.close()
	page.open_pool("character")
	var legend: Array[Dictionary] = [{ "item": "pyromancer", "rarity": "legend", "new": true, "count": 1 }]
	_sample(reveal, "character", legend)
	reveal.open()
	await _seal(reveal, 0, "legend_seal")
	await _cut(reveal, 0, "legend_closeup", 0.11)
	await _cut(reveal, 0, "legend_cutin")
	await _finished(reveal, "legend_done")
	reveal.close()
	await _inspect_cards(reveal)
	lobby.queue_free()
	for day: String in ["2026-11-01", "2027-01-20", "2027-03-01", "2027-06-01"]:
		Gacha.date_override = day
		lobby = await _lobby()
		page = lobby._gacha_page
		page.animate_switch = false
		await _shot("season_%s_home" % day)
		page.open_pool("part")
		await _shot("season_%s_stage" % day)
		lobby.queue_free()
	Gacha.date_override = "2026-12-15"
	for code: String in ["en", "ja", "zh"]:
		Profile.set_setting("language", code)
		lobby = await _lobby()
		page = lobby._gacha_page
		await _shot("lang_%s_home" % code)
		page.animate_switch = false
		page.open_pool("part")
		await _shot("lang_" + code)
		page.open_rates()
		await _shot("lang_%s_rates" % code)
		page.close_rates()
		_sample(page.reveal, "part", show)
		page.reveal.skip()
		await _shot("lang_%s_ten" % code)
		page.reveal.close()
		page.select_pool("character")
		_sample(page.reveal, "character", legend)
		page.reveal.open()
		await _cut(page.reveal, 0, "lang_%s_cutin" % code)
		page.reveal.close()
		lobby.queue_free()
	Profile.set_setting("language", "ko")
	Gacha.date_override = ""
	var result := { "shots": _shots, "problems": _problems, "errors_logged": GameLog.error_count - _errors_before }
	JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "뽑기 화면 증거 저장: %s  %s" % [ProjectSettings.globalize_path(_dir), JSON.stringify(result)])
	get_tree().quit(0 if result["errors_logged"] == 0 and _problems.is_empty() else 1)


func _preview(page: GachaPage) -> void:
	var stage := page.stage
	var box := stage.get_global_rect()
	var wallet: Dictionary = Profile.data["wallet"].duplicate(true)
	var book: Dictionary = Profile.data["gacha"].duplicate(true)
	_tap(box.get_center())
	await _wait(0.78)
	_expect(stage.is_reacting(), "용사 중앙을 누르면 인사")
	await _snap("preview_greeting")
	_tap(box.get_center() + Vector2(box.size.x * 0.42, 0.0))
	await _shot("preview_next")
	_expect(stage.feature_index() == 1 and not stage.is_reacting(), "오른쪽 화살표로 다음 용사")
	_tap(box.get_center(), 135.0)
	await _wait(0.42)
	_expect(stage.feature_index() == 0, "오른쪽으로 밀어 이전 용사")
	_expect(not page.reveal.is_playing() and Profile.data["wallet"] == wallet and Profile.data["gacha"] == book, "미리보기는 추첨도 차감도 없음")


func _sample(reveal: GachaReveal, pool: String, items: Array[Dictionary]) -> void:
	var cost := Gacha.cost(pool, items.size())
	var currency := Gacha.currency(pool)
	reveal.set_again(T.t("gacha.result.again"), str(cost), currency, Profile.currency(currency) >= cost)
	reveal.play(pool, items)


## 캡처에 걸린 시간은 누적하지 않고 실제 연출 시간표를 따라간다. 연출이 멈춰도 검증은 종료한다.
func _at(reveal: GachaReveal, target: float) -> void:
	var left := reveal.length() + 2.0
	while reveal.is_playing() and reveal._t < target and left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
	_expect(reveal._t >= target, "연출이 %.2f초까지 진행됨" % target)


func _opening(reveal: GachaReveal, charge: String, burst: String) -> void:
	await _at(reveal, reveal._n("charge_sec") * 0.73)
	await _snap(charge)
	await _at(reveal, reveal._n("charge_sec") + reveal._n("burst_sec") * 0.2)
	await _snap(burst)


func _seal(reveal: GachaReveal, i: int, label: String) -> void:
	await _at(reveal, reveal._reveal_at[i] - reveal._seals[i] * 0.38)
	_expect(reveal.seal_index() == i and reveal.flipped_count() == i, label + " 공개 전에 해당 카드만 봉인")
	await _snap(label)


func _cut(reveal: GachaReveal, i: int, label: String, fraction: float = 0.59) -> void:
	await _at(reveal, reveal._reveal_at[i] + reveal._cuts[i] * fraction)
	_expect(reveal.cutin_index() == i and reveal.seal_index() == -1, label + " 공개한 카드의 컷인")
	await _snap(label)


func _finished(reveal: GachaReveal, label: String) -> void:
	await _at(reveal, reveal.length() + 0.55)
	_expect(reveal.is_done() and reveal.flipped_count() == reveal.item_count()
			and reveal.ok_button.is_visible_in_tree() and reveal.again_button.is_visible_in_tree(), label + " 모두 공개되고 단추가 나옴")
	await _snap(label)


func _inspect_cards(reveal: GachaReveal) -> void:
	var heroes: Array[Dictionary] = []
	var index := -1
	for row: Dictionary in Gacha.rows("character"):
		if not (row["item"] in ["swordsman", "mage", "lancer", "paladin", "assassin", "priest", "warlock", "frost_witch", "druid", "pyromancer"]):
			continue
		if row["item"] == "druid":
			index = heroes.size()
		var fresh := heroes.size() % 3 != 0
		heroes.append({ "item": row["item"], "rarity": row["rarity"], "pickup": row["pickup"], "new": fresh, "count": 1 if fresh else 2 })
	_expect(heroes.size() == Gacha.ten_count() and index >= 0, "용사 10회 다시 보기용 카드와 드루이드가 있음")
	if index < 0:
		return
	var wallet: Dictionary = Profile.data["wallet"].duplicate(true)
	var inventory: Dictionary = Profile.data["gacha"].duplicate(true)
	_sample(reveal, "character", heroes)
	reveal.skip()
	await _finished(reveal, "heroes_ten")
	var price := (reveal._again_face["cost"] as Label).text
	var again := reveal.again_button.get_global_rect().get_center()
	await get_tree().process_frame
	_tap(reveal._slot(index).get_center())
	await _at(reveal, reveal._t + reveal._n("cutin_sec") * 0.6)
	_expect(reveal._inspect == index and not reveal.ok_button.is_visible_in_tree()
			and not reveal.again_button.is_visible_in_tree(), "선택한 용사만 다시 보고 결과 단추를 숨김")
	await _snap("heroes_inspect")
	await get_tree().process_frame
	if reveal._inspect >= 0:
		_tap(again)
	await _shot("heroes_return")
	_expect(reveal._inspect == -1 and reveal.is_done() and reveal.flipped_count() == heroes.size()
			and reveal.ok_button.is_visible_in_tree() and reveal.again_button.is_visible_in_tree()
			and (reveal._again_face["cost"] as Label).text == price, "한 번 더 자리에서 탭해도 가격과 결과 단추가 그대로 복귀")
	_expect(Profile.data["wallet"] == wallet and Profile.data["gacha"] == inventory, "다시 보기와 복귀는 재화와 보유 기록을 바꾸지 않음")
	reveal.close()


## 모바일의 탭과 같은 왼쪽 누름 · 뗌을 뷰포트에 보내 실제 카드 위치와 단추 가림도 검사한다.
func _tap(at: Vector2, drag_x: float = 0.0) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at if pressed else at + Vector2(drag_x, 0.0)
		event.global_position = event.position
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _lobby() -> Lobby:
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "tab": "gacha" })
	add_child(lobby)
	await _wait(0.4)
	return lobby


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_problems.append(what)
		GameLog.error("Verify", "기대와 다름: " + what)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(label: String) -> void:
	await _wait(0.35)
	await _snap(label)


func _snap(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		GameLog.error("Verify", "스크린샷 실패 (--headless 로 실행했나요?)")
		return
	img.save_png(_dir + "%s.png" % label)
	_shots.append(label)
