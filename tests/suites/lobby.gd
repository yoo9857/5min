## 로비: 탭 · 개발자 모드 · 출전 들어가기 · 누르는 느낌 · 글자와 설정
extends "res://tests/suite.gd"


func test_lobby() -> void:
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "notice": "안내 테스트" })
	add_child(lobby)
	await get_tree().process_frame
	check(lobby.current_tab() == Lobby.HOME_TAB, "로비: 처음 탭은 전투")
	check(BattlePage.SIDE_LEFT == ["attendance", "daily", "event", "mail"] and BattlePage.SIDE_RIGHT == ["invite", "ranking", "endless", "boss"],
			"전투 탭: 받을 보상은 왼쪽 네 칸, 오른쪽 무한 모드 바로 아래 보스 모드")
	check(lobby._progress_label.text == Profile.nickname() and lobby._avatar.texture != null, "로비: 왼쪽 위 칩 = 용사 얼굴 + 닉네임")
	var old_name := str(Profile.data.get("nickname", ""))
	Profile.set_nickname("  가나다라마바사아자차  ")
	check(Profile.nickname() == "가나다라마바사아" and Profile.nickname().length() == Profile.NICKNAME_MAX, "닉네임: 앞뒤 빈칸을 빼고 최대 8글자 (%s)" % Profile.nickname())
	Profile.set_nickname(old_name)
	(lobby._battle_page.side_buttons["ranking"] as Button).pressed.emit()
	check(lobby._ranking.visible and lobby._ranking.current_mode() == RankingSheet.default_mode(), "랭킹: 트로피를 누르면 창이 열림 (보스가 열렸으면 보스 칸, 아니면 이야기)")
	lobby._ranking.show_mode("story")
	check(lobby._ranking.rows().size() == 4, "랭킹: 이야기 기록 4줄")
	var best_row: Array = lobby._ranking.rows()[1]
	check(best_row[1] == RankingSheet.clock(Profile.stat("best_sec")), "랭킹: 가장 오래 버틴 시간 = 프로필 기록 (%s)" % best_row[1])
	lobby._ranking.show_mode("endless")
	check(lobby._ranking.rows().size() == 2 and lobby._ranking.rows()[0][1] == (EndlessPlan.clock(Profile.endless_best_sec()) if Profile.endless_best_sec() > 0.0 else "—"),
			"랭킹: 무한 모드 칸 = 내 최고 시간 · 가장 높은 고리")
	check(RankingSheet.clock(125.0) == "2:05", "랭킹: 시간 표기 분:초")
	lobby._ranking.visible = false
	var ids: Array[String] = []
	for t: Dictionary in Lobby.TABS:
		ids.append(t["id"])
	check(ids == ["character", "tower", "battle", "weapon", "gacha"], "로비: 하단 탭 순서 캐릭터·타워·전투·무기·뽑기")
	for id: String in ids:
		lobby.select_tab(id)
		check(lobby.current_tab() == id and (lobby._pages[id] as Control).visible, "로비: [%s] 탭으로 이동하면 그 페이지만 보임" % id)
	lobby.select_tab("weapon")
	var shown := []
	for id: String in ids:
		if ((lobby._nav[id] as Dictionary)["label"] as Label).visible:
			shown.append(id)
	check(shown == ["weapon"], "로비: 하단 탭 이름은 고른 칸에만 %s" % str(shown))
	lobby.set_tab_badge("gacha", true)
	check(lobby.tab_badge("gacha") and not lobby.tab_badge("tower"), "로비: 탭 칸에 알림 점 켜기")
	lobby.set_tab_badge("gacha", false)
	check(not lobby.tab_badge("gacha"), "로비: 알림 점 끄기")
	lobby.select_tab("nope")
	check(lobby.current_tab() == Lobby.HOME_TAB, "로비: 없는 탭은 전투 탭으로")
	lobby.select_tab("character")
	var classes: Array = GameDB.classes.keys()
	var other: String = classes[classes.size() - 1]
	var before := Profile.selected_class()
	(lobby._character_page.class_buttons[other] as Button).pressed.emit()
	check(lobby._character_page.viewing() == other and Profile.selected_class() == before, "로비: 캐릭터 카드를 누르면 보기만 바뀜 (선택은 그대로)")
	lobby._character_page.select_button.pressed.emit()
	check(Profile.selected_class() == other and lobby._battle_page.hero_text().contains(str(GameDB.classes[other]["name"])),
			"로비: [출전 용사로] 를 누르면 저장되고 전투 탭 출전 용사에 반영")
	check(lobby._character_page.select_button.disabled and lobby._character_page.select_button.text == "출전 중", "로비: 이미 출전 중인 용사는 버튼이 '출전 중'")
	check(lobby._weapon_page._target.text == T.t("weapon.target", [Gacha.item_name("character", other)]),
			"로비: 출전을 바꾼 직후 무기 장착 대상도 동기화")
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(lobby.current_tab() == Lobby.HOME_TAB, "로비: 뒤로 가기 → 전투 탭")
	check(lobby._notice.text == "안내 테스트", "로비: 전환 params 의 안내를 보여 줌")
	var side_ids := BattlePage.SIDE_LEFT + BattlePage.SIDE_RIGHT
	var notes := []
	lobby._battle_page.notice_requested.connect(func(text: String) -> void: notes.append(text))
	for id: String in side_ids:
		(lobby._battle_page.side_buttons[id] as Button).pressed.emit()
	check(side_ids.size() == 8 and notes.size() == 0 and lobby._ranking.visible and lobby.attendance_open() and lobby.daily_open() and lobby.events_open() and lobby.mail_open() and lobby.invite_open() and lobby._boss.visible, "전투 탭: 지도 양옆 바로 가기 8개 — 모두 연결됨 (준비 중 안내 %d)" % notes.size())
	lobby._attendance.visible = false
	lobby._daily.visible = false
	lobby._events.visible = false
	lobby._mail.visible = false
	lobby._invite.visible = false
	lobby._ranking.visible = false
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not lobby._boss.visible and lobby.current_tab() == Lobby.HOME_TAB, "로비: 뒤로 가기로 보스 준비 창만 닫기")
	lobby._settings.visible = true
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not lobby.is_settings_open() and lobby.current_tab() == Lobby.HOME_TAB, "로비: 뒤로 가기로 설정 창 먼저 닫기")
	var quits: Array[bool] = []
	lobby.leaving.quit = func() -> void: quits.append(true)
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(quits.is_empty() and lobby._notice.text == T.t("lobby.leave_again"), "로비: 더 닫을 것이 없을 때 뒤로 가기 한 번은 안내만")
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(quits.size() == 1, "로비: 안내가 떠 있는 동안 한 번 더 누르면 게임을 끝낸다")
	check(not get_tree().quit_on_go_back, "뒤로 가기: 엔진이 앱을 바로 끄지 않는다 (project.godot quit_on_go_back — 전투 중에 누르면 일시정지여야 한다)")
	var coins := Profile.currency("coins")
	Profile.record_battle(false, { "survived_sec": 10.0, "kills": 1, "gold_earned": 12 })
	check(Profile.currency("coins") == coins + 12 and lobby._coin_label.text == str(coins + 12), "로비: 판에서 번 골드가 코인으로 쌓이고 상단 바에 바로 반영")
	check(Lobby._short_number(12345) == "12.3K" and Lobby._short_number(999) == "999", "로비: 큰 재화는 줄여서 표시")
	check(Lobby._short_number(999999) == "999.9K" and Lobby._short_number(999999999) == "999.9M"
			and Lobby._short_number(1000000000) == "1.0B", "로비: 단위 경계에서 재화가 실제 잔액보다 높게 보이지 않음")
	lobby.queue_free()
	await get_tree().process_frame


func test_dev_mode() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["story"] = { "stars": {}, "stage": "" }
	var last := GameDB.stage_ids().back() as String
	check(not Profile.dev_mode() and not Profile.stage_open(last) and not Profile.chapter_open("castle"), "개발자 모드: 테스트 · 증거 도구(dev_run 아님)에서는 꺼짐 — 잠금 그대로")
	DevReload.enabled = true
	check(Profile.dev_mode() and Profile.stage_open(last) and Profile.chapter_open("pass") and Profile.chapter_open("castle"),
			"개발자 모드: dev_run 실행 + 설정 켬 → 모든 스테이지 · 챕터 열림")
	var page := BattlePage.new()
	page.size = Vector2(720, 1100)
	add_child(page)
	await get_tree().process_frame
	page.show_chapter("castle")
	check(page.stage_map.chapter_open and page._track.modulate.a == 0.0, "개발자 모드: 스테이지가 없는 챕터도 열린 그림, 별 막대는 숨김")
	page.show_chapter(str(GameDB.stages[last]["chapter"]))
	page.select_stage(last)
	check(Profile.current_stage() == last, "개발자 모드: 아직 못 깬 마지막 스테이지도 고를 수 있음")
	page.queue_free()
	Profile.set_setting("dev_mode", false)
	check(not Profile.dev_mode() and not Profile.stage_open(last), "개발자 모드: 설정에서 끄면 다시 잠김")
	Profile.set_setting("dev_mode", true)
	DevReload.enabled = false
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	lobby._settings.nickname_edit.text = "가나다라마바사아자차"
	lobby._settings.save_nickname()
	check(lobby._settings.nickname_edit.text.length() == Profile.NICKNAME_MAX and Profile.nickname() == "가나다라마바사아" and lobby._progress_label.text == "가나다라마바사아", "닉네임: 설정 칸은 8글자까지만 들어가고, 저장하면 칩에 반영")
	var sheet := lobby._settings
	sheet.open_nickname()
	sheet.nickname_edit.text = "새 이름"
	sheet.nickname_edit.text_changed.emit(sheet.nickname_edit.text)
	sheet.refresh_nickname()
	check(sheet.nickname_edit.text == "새 이름" and not sheet._save.disabled and sheet._danger.disabled, "설정: 갱신 때 편집 중인 이름을 유지하고 초기화를 잠금")
	sheet.close_sheet()
	check(sheet._confirm.visible, "설정: 저장하지 않은 이름을 버리기 전에 확인")
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(sheet.visible and not sheet._confirm.visible and sheet.nickname_edit.text == "새 이름", "설정: 뒤로 가면 편집을 계속함")
	sheet._undo.pressed.emit()
	check(sheet.nickname_edit.text == Profile.nickname() and sheet._save.disabled, "설정: 되돌리기 후 중복 저장 방지")
	sheet._danger.pressed.emit()
	lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(sheet.visible and not sheet._confirm.visible and not sheet._confirmed.is_valid(), "설정: 초기화 확인 취소")
	Profile.apply_server_state({ "nickname": "" })
	check(Profile.nickname() == T.t("profile.default_name") and sheet.nickname_edit.text.is_empty(), "설정: 서버에서 이름을 지우면 기본 이름 반영")
	lobby.queue_free()
	await get_tree().process_frame
	Profile.data["wallet"]["gems"] = 99
	Profile.set_setting("volume", 0.3)
	Profile.wipe()
	check(Profile.currency("gems") == 0 and is_equal_approx(float(Profile.setting("volume")), 0.3), "계정 삭제 뒤 세이브는 처음으로 · 설정은 남김")
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func test_battle_entry() -> void:
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": GameDB.classes.keys()[0] })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	check(battle.state == battle.State.RUNNING and not battle._hud.is_modal_open(), "전투 진입: params 의 직업으로 바로 시작 (직업 선택 창 없음)")
	var hero: Player = battle._players[0]
	var spawn := Vector2(hero.global_position.x, hero.global_position.z)
	check(is_equal_approx(hero.global_position.y, GameDB.map_layout.height_at(spawn)), "용사: 시작부터 땅 높이에 서 있음 (발이 묻히지 않음)")
	await get_tree().process_frame
	var art := hero._sprite
	check(art == null or is_equal_approx(art.position.length(), float(GameDB.bal("visual.billboard_pull", 0.0))),
			"용사 그림: 카메라 쪽으로 당겨져 경사면에 발이 먹히지 않음")
	battle.queue_free()
	var direct: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	direct.enter({ "class_id": "no_such_class" })
	add_child(direct)
	await get_tree().process_frame
	check(direct.state == direct.State.CLASS_SELECT and direct._hud.is_modal_open(), "전투 진입: 직업이 없거나 틀리면 직업 선택 창")
	direct.queue_free()
	get_tree().paused = false
	await get_tree().process_frame


## 눌림 연출: 로비의 단추는 누르면 작아지고 떼면 튀었다 제자리로, 누른 자리에서 탭 이펙트가 한 번 터졌다 사라진다. 코인 아이콘은 프레임으로 돈다
func test_click_fx() -> void:
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	var fx := lobby.click_fx
	var button := lobby._battle_page.start_button
	var hooked := button.has_meta("click_fx")
	var late := Button.new()
	lobby.add_child(late)
	check(fx != null and hooked and late.has_meta("click_fx"), "눌림 연출: 로비의 단추에 저절로 붙음 (나중에 생긴 단추도)")
	button.button_down.emit()
	await pass_time(0.12)
	var pressed_scale := button.scale.x
	var bursts := fx.live_bursts()
	button.button_up.emit()
	await pass_time(0.7)
	check(pressed_scale < 0.97 and bursts == 1 and is_equal_approx(button.scale.x, 1.0) and fx.live_bursts() == 0,
			"눌림 연출: 누르면 작아지고(×%.2f) 이펙트가 하나 터짐 → 떼면 제자리로, 이펙트는 사라짐" % pressed_scale)
	var coin := IconView.create("coin", 30.0)
	check(coin.spin_frames() == 0 or coin.spin_frames() >= 6, "돌아가는 아이콘: 코인 프레임 %d장 (없으면 멈춘 그림)" % coin.spin_frames())
	coin.free()
	late.queue_free()
	lobby.queue_free()
	await get_tree().process_frame


## 글로벌 운영 뼈대: 글자는 표에서 언어별로, 언어를 바꾸면 화면 글자가 바뀌고, 설정은 저장된다
## 로비의 단추는 누르면 소리가 난다. 책 화면(용사 · 무기 도감)은 종이 · 잉크 · 봉인 소리를 낸다
## 용사 탭 = 능력치 숫자, 무기 탭 = 번져 나오는 빛의 재질
func _page_look(page: Control) -> String:
	if page is CharacterPage:
		return " ".join((page as CharacterPage)._stats_labels.values().map(func(l: Label) -> String: return l.text))
	return " ".join(page.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text))


## 오로라 창에서 단계가 오르면 뒤에 있는 용사 · 무기 탭도 바로 바뀌고, 올릴 수 있을 때만 단추에 빨간 점이 뜬다
func test_aura_spreads() -> void:
	var ears := Profile.currency_changed.get_connections().size()
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	add_child(lobby)
	await get_tree().process_frame
	var mark := preload("res://game/app/pages/aura_button.gd")
	var hero := Profile.selected_class()
	var arm := Profile.worn_weapon(hero)
	Profile._add_currency("scales", -Profile.currency("scales"))
	Profile._add_currency("coins", 100000)
	for pool: String in Aura.POOLS:
		var tab := "character" if pool == "character" else "weapon"
		var id := hero if pool == "character" else Aura.SHARED
		lobby.select_tab(tab)
		var page: Control = lobby._weapon_page
		if tab == "character":
			page = lobby._character_page
		page.call("view", hero if tab == "character" else arm)
		await get_tree().process_frame
		check(not mark._ready_to_raise(page), "오로라 단추: 비늘이 없으면 점이 없다 (%s)" % tab)
		Profile._add_currency("scales", Aura.scales(pool, id))
		check(mark._ready_to_raise(page), "오로라 단추: 올릴 수 있으면 빨간 점 (%s)" % tab)
		var before := _page_look(page)
		check(Aura.run(pool, id) == Aura.OK, "오로라: 한 단계 오름 (%s)" % tab)
		Events.aura_changed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		check(_page_look(page) != before and not mark._ready_to_raise(page), "오로라: 뒤쪽 탭의 숫자 · 빛이 바로 바뀐다 (%s: %s → %s)" % [tab, before, _page_look(page)])
	lobby.queue_free()
	await get_tree().process_frame
	check(Profile.currency_changed.get_connections().size() == ears, "오로라 단추: 로비를 닫으면 지갑을 듣던 연결도 모두 사라진다 (%d → %d)" % [ears, Profile.currency_changed.get_connections().size()])


## 신의 축복: 칸 목록이 진입칸과 창에 똑같이 놓이고, 칸을 누르면 그 칸이 골라진 채 열린다. 입어 보기는 고른 칸에만 걸린다
func test_radiance() -> void:
	var gacha: Dictionary = Profile.data["gacha"]["owned"]
	var had: Variant = gacha.get("wings")
	var worn: Variant = Profile.data.get("wings")
	var ears := Events.wings_changed.get_connections().size()
	var rules := GameDB.balance["gacha"] as Dictionary
	var open: Variant = rules.get("own_everything", false)
	rules["own_everything"] = false
	var free := Profile.unlock_all
	Profile.unlock_all = false
	gacha.erase("wings")
	Profile.data["wings"] = "auto"
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	add_child(lobby)
	lobby.select_tab("character")
	await get_tree().process_frame
	var early := AuraSheet.new()
	add_child(early)
	await get_tree().process_frame
	check(not (early._rite as Control).is_processing(), "신의 축복: 단계가 오르지 않았는데 축하 연출이 저절로 돌지 않는다")
	early.queue_free()
	var names := func(cells: Array) -> Array: return cells.map(func(cell: Control) -> String: return str(cell.get("slot")["id"]))
	lobby._character_page.shelf.aura.pressed.emit()
	await get_tree().process_frame
	for tab: String in ["weapon", "character"]:
		lobby.select_tab(tab)
		await get_tree().process_frame
		await get_tree().process_frame
		var bless: Button = lobby._weapon_page.shelf.aura if tab == "weapon" else lobby._character_page.shelf.aura
		check(bless.text == T.t("radiance.title") and bless.size.y >= 56.0 and bless.size.x >= 260.0, "신의 축복: 큰 단추로 보인다 %s" % bless.size)
	check((lobby._aura as AuraSheet).slot == "character" and names.call((lobby._aura as AuraSheet).sockets) == ["character", "strike"], "신의 축복: 용사 탭의 단추는 몸 오로라 칸을 연다. 날개가 없으면 날개 칸도 없다")
	lobby._aura.hide()
	gacha["wings"] = { "golden_wings": 1 }
	Events.wings_changed.emit("golden_wings")
	for id: String in ["strike", "wings", "character"]:
		lobby._weapon_page.shelf.aura.pressed.emit()
		(lobby._aura as AuraSheet).pick(id)
		await get_tree().process_frame
		var sheet := lobby._aura as AuraSheet
		var shown: Array = sheet.rows.keys().filter(func(pool: String) -> bool: return sheet.rows[pool].visible)
		check(sheet.visible and sheet.slot == id and names.call(sheet.sockets) == ["character", "strike", "wings"], "신의 축복: 날개를 받으면 칸이 생기고, %s 칸을 고를 수 있다" % id)
		check(shown == ([] if id == "wings" else [id]) and sheet.wing_row.visible == (id == "wings"), "신의 축복: %s 칸의 줄만 보인다 %s" % [id, str(shown)])
		if id != "wings":
			sheet.looks[2].pressed.emit()
			check(sheet.hero.aura_view == (2 if id == "character" else -1) and sheet._target.visible == (id == "strike") and (id != "strike" or sheet._target.step == 2), "신의 축복: 입어 보기는 고른 칸(%s)에만 걸린다 %s" % [id, str(sheet.hero.aura_view)])
			var tried := sheet.trial.visible
			sheet.looks[0].pressed.emit()
			check(tried and not sheet.trial.visible, "신의 축복: 입어 보는 동안에만 미리보기라고 알린다 (%s → %s)" % [tried, sheet.trial.visible])
		else:
			var before := sheet.hero._wings != null
			sheet.wing_row.button.pressed.emit()
			check(before and HeroWings.worn() == "" and sheet.hero._wings == null, "신의 축복: [떼기] 를 누르면 무대의 용사에게서도 날개가 사라진다")
			sheet.pick("character")
			sheet.pick("wings")
			check(sheet.hero._wings == null, "신의 축복: 떼어 둔 날개는 칸을 다시 골라도 달려 보이지 않는다")
			sheet.wing_row.button.pressed.emit()
			check(HeroWings.worn() == "golden_wings" and sheet.hero._wings != null, "신의 축복: [달기] 로 날개를 단다")
		var still := true
		for turn: int in 40:
			sheet._process(0.1)
			sheet.hero._process(0.1)
			still = still and HeroWings.direction(String(sheet.hero._body.animation), sheet.hero._flip) == Vector2.DOWN and sheet.hero._once_t <= 0.0
		check(still and sheet.hero.mouse_filter == Control.MOUSE_FILTER_IGNORE, "신의 축복: %s 칸에서 용사는 정면만 보고 서 있다" % id)
		sheet._dawn.finish()
		sheet.sockets.map(func(cell: Control) -> void: cell._process(1.0))
		check(sheet.sockets.all(func(cell: Control) -> bool: return cell.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(cell.modulate.a, 1.0)) and sheet._links.visible, "신의 축복: 여는 연출을 건너뛰어도 칸이 모두 켜진다")
		var stage: Control = sheet.get("_stage")
		check(sheet.hero.size.x < stage.size.x * 0.5 and sheet.sockets.all(func(cell: Control) -> bool: return not Rect2(cell.position, cell.size).intersects(Rect2(sheet.hero.position, sheet.hero.size))), "신의 축복: 용사는 무대의 절반 안에 서고 칸에 가리지 않는다 (%s / %s)" % [str(sheet.hero.size), str(stage.size)])
		sheet.hide()
	lobby.queue_free()
	await get_tree().process_frame
	check(Events.wings_changed.get_connections().size() == ears, "신의 축복: 로비를 닫으면 날개를 듣던 연결도 사라진다 (%d → %d)" % [ears, Events.wings_changed.get_connections().size()])
	rules["own_everything"] = open
	Profile.unlock_all = free
	Profile.data["wings"] = worn if worn != null else "auto"
	if had == null:
		gacha.erase("wings")
	else:
		gacha["wings"] = had


## 강화 단추의 가격표: 재료 그림이 둥근 알약 밖으로 나가지 않고, 좁은 책 · 긴 언어에서도 제목이 잘리지 않는다
func test_enhance_price() -> void:
	var kept: Dictionary = Profile.data.duplicate(true)
	var lang: Variant = Profile.setting("language")
	Profile.data["wallet"]["claws"] = 13
	Profile.data["wallet"]["coins"] = 999999
	var outside := PackedStringArray()
	var cut := PackedStringArray()
	for code: String in GameDB.locales():
		Profile.set_setting("language", code)
		for shape: Vector3 in [Vector3(294, 68, 1), Vector3(374, 68, 1), Vector3(335, 90, 0)]:
			var button := LoadoutBox.LobbyButton.new()
			var price := LoadoutBox.CollectionPrice.new()
			add_child(button)
			button.size = Vector2(shape.x, shape.y)
			ShopSkin.place(button, price, 16, 0, -17, -2)
			price.print_on(shape.z > 0.0)
			for level: int in range(0, Enhance.max_level()):
				Profile.data["enhance"] = { "levels": { "character": { "swordsman": level } }, "spent": {}, "aura": {} }
				price.display(button, "swordsman", level, "character")
				var where := "%s %d +%d" % [code, int(shape.x), level]
				if BattlePage.text_need(price.title, false) > price.title.size.x + 1.0:
					cut.append(where)
				for pill: Panel in [price._coins, price._copies]:
					if not pill.visible:
						continue
					var round_end := pill.size.y * 0.5
					for picture: Control in price._icons:
						if picture.get_parent() != pill or not picture.visible:
							continue
						var reach := picture.size.x * 0.5 * (1.0 if pill == price._coins else sqrt(2.0))
						if absf(picture.get_rect().get_center().x - round_end) > 1.0 or reach > round_end or not Rect2(Vector2.ZERO, pill.size).encloses(picture.get_rect()):
							outside.append(where)
					var amount := price.cost if pill == price._coins else price.dupes
					if BattlePage.text_need(amount, false) > amount.size.x + 1.0:
						cut.append(where + " " + amount.text)
			button.free()
	check(outside.is_empty(), "강화 가격표: 재료 그림이 알약의 둥근 끝 안에 있다 %s" % [outside.slice(0, 4)])
	check(cut.is_empty(), "강화 가격표: 제목과 값이 잘리지 않는다 %s" % [cut.slice(0, 6)])
	Profile.data = kept
	Profile.set_setting("language", lang)


## 상단의 재화 서랍: 붉은 보석 아래에서 펼쳐지고, 용사 · 무기 탭에는 재화 판이 없다
func test_pouch() -> void:
	var wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	Profile.data["wallet"]["claws"] = 3
	Profile.data["wallet"]["scales"] = 12345
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	var pouch := lobby.entry.pouch
	var gem: Control = lobby._wallet_buttons["gem"]
	var tab := pouch.handle.get_global_rect()
	var bar := lobby._top_row.get_global_rect()
	check(pouch.handle.visible and not pouch.opened and tab.position.x >= gem.get_global_rect().end.x and bar.grow(1.0).encloses(tab) and tab.size.y >= 44.0, "재화 서랍: 접힌 상자는 보석 칸 옆, 상단 막대 안에 들어 있어 아래 화면을 가리지 않는다 %s" % str(tab))
	for id: String in ["character", "weapon"]:
		lobby.select_tab(id)
		await get_tree().process_frame
		check(lobby._pages[id].find_children("*", "Button", true, false).all(func(n: Node) -> bool: return not n is DragonPurse), "재화 서랍: %s 탭에는 재화 판을 두지 않는다" % id)
	pouch.handle.pressed.emit()
	await pass_time(0.5)
	var room := get_viewport().get_visible_rect()
	var fits := true
	for key: String in pouch.chips:
		var chip := pouch.chips[key]
		var line := chip.get_child(0) as HBoxContainer
		fits = fits and room.encloses(chip.get_global_rect()) and line.size.x <= chip.size.x - 40.0 and BattlePage.text_need(line.get_child(1) as Label, false) <= (line.get_child(1) as Control).size.x + 1.0 and chip.accessibility_name.ends_with(str(Profile.currency(key)))
	check(pouch.opened and pouch.chips.keys() == Materials.all().map(func(item: Dictionary) -> String: return str(item["id"])) and fits, "재화 서랍: 펼치면 재화마다 칩이 있고 화면 안에 들어간다")
	var plate := Rect2((lobby._wallet_buttons["coin"] as Control).global_position, Vector2(pouch.Top.PLATE_WIDTH, pouch.Top.PLATE.y))
	var sheet := pouch._fold.get_global_rect()
	check(absf(sheet.position.x - plate.position.x) < 1.0 and is_equal_approx(sheet.size.x, plate.size.x) and absf(sheet.position.y - plate.end.y) < 6.0 and tab.end.x <= plate.end.x + 1.0, "재화 서랍: 펼친 판은 위 판과 폭이 같고 바로 이어진다 %s %s" % [str(sheet), str(plate)])
	lobby.go_back()
	check(not pouch.opened and lobby._tab == "weapon", "재화 서랍: 뒤로 가기는 주머니부터 접는다")
	pouch.open()
	(pouch.chips["claws"] as Button).pressed.emit()
	check(not pouch.opened and lobby._boss.visible, "재화 서랍: 칩을 누르면 얻는 곳(잿불룡 창)이 열린다")
	lobby.queue_free()
	await get_tree().process_frame
	Profile.data["wallet"] = wallet


## 재화가 일곱으로 늘어도: 손잡이는 그대로이고, 칩이 겹치지 않고 화면 안에 다 내려온다. 아직 모르는 재화는 보이지 않는다
func test_pouch_grows() -> void:
	var wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	var lang: Variant = Profile.setting("language")
	var rules := GameDB.balance["pouch"] as Dictionary
	var kept: Array = rules["items"]
	var many := kept.duplicate(true)
	for i: int in 6:
		var more := (kept[i % kept.size()] as Dictionary).duplicate(true)
		more["id"] = "later_%d" % i
		more["from"] = ""
		many.append(more)
		Profile.data["wallet"][more["id"]] = i * 1000
	Profile.data["wallet"]["claws"] = 3
	Profile.data["wallet"]["scales"] = 1
	rules["items"] = many
	for code: String in GameDB.locales():
		Profile.set_setting("language", code)
		var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
		add_child(lobby)
		await get_tree().process_frame
		await get_tree().process_frame
		var pouch := lobby.entry.pouch
		var closed := pouch.handle.size
		pouch.handle.pressed.emit()
		await pass_time(0.5)
		var row := pouch.shown()
		var neat := row.size() == 7 and not pouch.chips["later_0"].visible
		for i: int in row.size():
			neat = neat and pouch._fold.get_global_rect().encloses(row[i].get_global_rect()) and get_viewport().get_visible_rect().encloses(row[i].get_global_rect()) and (i == 0 or is_equal_approx(row[i].position.y - row[i - 1].position.y, pouch.STEP))
		check(neat and closed.is_equal_approx(pouch.handle.size) and get_viewport().get_visible_rect().encloses(pouch.handle.get_global_rect()), "재화 서랍: 재화가 일곱이어도 %s 에서 가지런히 다 내려온다 (%d)" % [code, row.size()])
		lobby.queue_free()
		await get_tree().process_frame
	rules["items"] = kept
	Profile.data["wallet"] = wallet
	Profile.set_setting("language", lang)


func test_enhance_rite() -> void:
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	add_child(lobby)
	await get_tree().process_frame
	var hero := Profile.selected_class()
	var arm := Profile.worn_weapon(hero)
	var opened := func() -> Array[Node]: return lobby.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n.has_method("burst_time") and not n.is_queued_for_deletion())
	Profile._add_currency("coins", 9000000)
	var lengths: Array[float] = []
	for level: int in [1, 6, 11]:
		for tab: String in ["weapon", "character"]:
			var id := arm if tab == "weapon" else hero
			Profile.set_enhance_level(tab, id, level - 1)
			for i: int in 6:
				Profile.gain(tab, id)
			Profile._add_currency("claws", 5)
			lobby.select_tab(tab, false)
			var page: Control = lobby._character_page
			if tab == "weapon":
				page = lobby._weapon_page
			page.call("view", id)
			await get_tree().process_frame
			(page.get("loadout") as LoadoutBox).enhance_button.pressed.emit()
			await get_tree().process_frame
			var rites: Array[Node] = opened.call()
			check(rites.size() == 1 and Enhance.level(tab, id) == level, "강화 의식: +%d 에서 하나만 열리고 단계는 이미 올라 있다 (%s)" % [level, tab])
			if rites.is_empty():
				continue
			var band: Control = page.get("_enhance_fx")
			check(not band.visible and (tab != "weapon" or not lobby._weapon_page.art_view._front.visible), "강화 의식: 도는 동안 전시대는 비고 결과 띠는 아직 없다 (%s)" % tab)
			if tab == "weapon":
				lengths.append(float(rites[0].call("length")))
			rites[0].call("skip")
			await get_tree().process_frame
			check((rites[0].get("_number") as Label).visible, "강화 의식: 누르면 터지는 순간으로 건너뛴다 (%s)" % tab)
			rites[0].call("skip")
			await pass_time(0.45)
			check((opened.call() as Array[Node]).is_empty() and band.visible and (tab != "weapon" or lobby._weapon_page.art_view._front.visible), "강화 의식: 한 번 더 누르면 끝나고 무기와 결과 띠가 돌아온다 (%s)" % tab)
	check(lengths.size() == 3 and lengths[0] < lengths[1] and lengths[1] < lengths[2] and lengths[2] < 3.6, "강화 의식: 단계가 높을수록 길되 3.6초 안 %s" % str(lengths))
	lobby._weapon_page.loadout.enhance_button.pressed.emit()
	lobby.queue_free()
	await get_tree().process_frame
	check(not is_instance_valid(lobby), "강화 의식: 도는 중에 로비를 나가도 남지 않는다")


func test_press_sounds() -> void:
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	var unknown := PackedStringArray()
	for button: BaseButton in lobby.find_children("*", "BaseButton", true, false):
		var sound := str(button.get_meta(ClickFx.SOUND, "click"))
		if sound != "" and not Sfx._streams.has(sound):
			unknown.append(sound)
	check(unknown.is_empty(), "단추 소리: 단추에 적은 소리가 모두 있다 %s" % unknown)
	var heroes: CharacterPage = lobby._character_page
	var arms: WeaponPage = lobby._weapon_page
	var other: String = heroes.class_buttons.keys().filter(func(id: String) -> bool: return id != heroes.viewing())[0]
	var steps := {
		"탭 넘기기": ["page_turn", func() -> void: lobby.select_tab("character")],
		"용사 고르기": ["page_pick", func() -> void: heroes.class_buttons[other].pressed.emit()],
		"스킬 탭": ["pen_tick", func() -> void: heroes._switches[1].pressed.emit()],
		"정렬 펴기": ["paper_open", func() -> void: heroes._order.button.pressed.emit()],
		"원화 보기": ["page_turn", heroes.open_art],
		"다음 원화": ["page_turn", func() -> void: heroes.gallery.cycle(1)],
		"원화 닫기": ["paper_open", heroes.close_art],
		"출전": ["seal_stamp", func() -> void: heroes.select_button.pressed.emit()],
		"무기 고르기": ["page_pick", func() -> void: arms.weapon_buttons.values()[1].pressed.emit()],
		"장착": ["seal_stamp", func() -> void: arms.equip_button.pressed.emit()],
	}
	var silent := PackedStringArray()
	for step: String in steps:
		var sound: String = steps[step][0]
		Sfx._last_ms.erase(sound)
		var before := int(Sfx.played.get(sound, 0))
		(steps[step][1] as Callable).call()
		if int(Sfx.played.get(sound, 0)) != before + 1:
			silent.append("%s(%s) %d번" % [step, sound, int(Sfx.played.get(sound, 0)) - before])
	check(silent.is_empty(), "책 화면: 넘기기 · 고르기 · 펴기 · 도장이 저마다 한 번씩 소리 난다 %s" % silent)
	lobby.queue_free()
	await get_tree().process_frame


func test_texts_and_settings() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var codes := GameDB.locales()
	check(codes.size() >= 2 and "ko" in codes and "en" in codes, "언어: 지원 언어 목록 %s" % str(codes))
	var rows: Dictionary = GameDB._read_dict(GameDB.GENERATED_DIR + "texts.json")
	var holes := PackedStringArray()
	for key: String in rows:
		var first := str(rows[key][codes[0]])
		for code: String in codes:
			var text := str((rows[key] as Dictionary).get(code, ""))
			if text != "" and (text.count("%s") != first.count("%s") or text.count("%d") != first.count("%d")):
				holes.append("%s[%s]" % [key, code])
	check(rows.size() > 40 and holes.is_empty(), "글자 표: %d개 키의 값 자리 수가 언어마다 같음 %s" % [rows.size(), str(holes)])
	var patched := GameDB.text_in({ "key": "k", "ko": "가", "en": "A", "ja": "" }, "ja", codes) == "A" \
			and GameDB.text_in({ "key": "k", "ko": "가", "en": "", "ja": "" }, "ja", codes) == "가" and GameDB.text_in({ "key": "k" }, "ja", codes) == "k"
	check(patched, "글자 표 예외: 빈 칸은 영어 → 한국어 → 키 순으로 대신")
	var errors_before := GameLog.error_count
	var unsafe := T.t("story.start", [])
	var wrong := T.t("story.start", ["1-1", "남는 값"])
	check(unsafe.contains("%s") and wrong.contains("%s") and GameLog.error_count == errors_before + 1,
			"글자 표 예외: 값 개수가 안 맞으면 멈추지 않고 값을 끼우지 않은 글을 보여 주며 오류를 남김")
	GameLog.error_count = errors_before
	for code: String in codes:
		var font := UiTheme.font_for(code)
		var sample := str((rows["chapter.forest.synopsis"] as Dictionary).get(code, ""))
		var lost := 0
		for i: int in sample.length():
			if sample[i] != " " and not font.has_char(sample.unicode_at(i)):
				lost += 1
		check(font != null and lost == 0 and sample != "", "글꼴: %s 줄거리의 모든 글자가 그 언어 글꼴 묶음에 있음 (없는 글자 %d)" % [code, lost])
	var first_stage := GameDB.stage_ids()[0]
	Profile.set_setting("language", "ko")
	var ko_start := T.t("story.start", ["1-1"])
	var ko_name := T.data("stage", first_stage, "name", "")
	Profile.set_setting("language", "en")
	check(Profile.language() == "en" and T.t("story.start", ["1-1"]) != ko_start and T.t("story.start", ["1-1"]).contains("1-1")
			and T.data("stage", first_stage, "name", "") != ko_name, "언어: 영어로 바꾸면 화면 글자 · 스테이지 이름이 영어 (%s)" % T.t("story.start", ["1-1"]))
	check(T.data("stage", "nope", "name", "원래 값") == "원래 값", "글자 표: 표에 없는 데이터 글자는 원래 값으로")
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	add_child(lobby)
	await get_tree().process_frame
	check(lobby._battle_page.start_button.text == T.t("story.start", [GameDB.stage_code(lobby._battle_page.stage_id)])
			and lobby._progress_label.text == Lobby.badge_text(), "언어: 영어 로비의 출전 단추 '%s', 상단 진행 '%s'" % [lobby._battle_page.start_button.text, lobby._progress_label.text])
	var chips_fit := true
	var worst := ""
	var cells := [lobby._wallet_buttons["coin"], lobby._wallet_buttons["gem"]]
	for cell: Control in cells:
		cell.custom_minimum_size.x = Lobby.Top.share(true)
	lobby.entry.pouch.handle.show()
	await get_tree().process_frame
	await get_tree().process_frame
	for amount: int in [0, 9999, 61600, 999900, 12345678, 999999999]:
		var text := Lobby._short_number(amount)
		for row: HBoxContainer in lobby._chip_rows:
			var number: Label = row.get_child(1)
			number.text = text
			var need := number.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, number.get_theme_font_size("font_size")).x
			var room := number.size.x
			if need > room or not (row.get_parent() as Control).get_global_rect().encloses(row.get_global_rect()):
				chips_fit = false
				worst = "%s (필요 %.0f / 자리 %.0f)" % [text, need, room]
	check(chips_fit and lobby._chip_rows.size() == 2, "상단 재화 판: 상자 칸이 있어도 0 ~ 10억까지 숫자가 제 칸에 들어감 %s" % worst)
	lobby.queue_free()
	Profile.set_setting("language", "")
	check(Profile.language() in codes, "언어: 안 골랐으면 기기 언어(지원할 때) 또는 영어")
	Profile.set_setting("language", TEST_LANGUAGE)
	Profile.set_setting("fps", "30")
	check(Engine.max_fps == FrameRate.SAVER, "설정: 화면 프레임 30 을 고르면 %d프레임 제한" % FrameRate.SAVER)
	Profile.set_setting("fps", "40")
	check(Engine.max_fps == 40, "설정: 화면 프레임 40 을 고르면 40프레임 제한")
	Profile.set_setting("fps", FrameRate.AUTO)
	var old_save := { "smooth_fps": false, "fps": "auto" }
	FrameRate.carry_old(old_save)
	var odd := { "fps": "75" }
	FrameRate.carry_old(odd)
	check(old_save == { "fps": "30" } and odd == { "fps": "auto" }, "설정: 예전 세이브의 부드러운 화면 끔 → 30, 모르는 값 → 자동")
	Profile.data["story"] = { "stars": { first_stage: 3 }, "stage": "" }
	Profile.reset_story()
	check(Profile.stage_stars(first_stage) == 0 and Engine.max_fps == FrameRate.SMOOTH, "설정: 이야기 진행 초기화는 별을 지움 (재화 · 장비는 그대로)")
	Profile.data["paid"] = []
	var first_pay := int(Profile.record_stage(first_stage, true, 3)["reward"])
	Profile.reset_story()
	var second := Profile.record_stage(first_stage, true, 3)
	check(first_pay > 0 and int(second["reward"]) == 0 and bool(second["first_clear"]) and Profile.stage_stars(first_stage) == 3,
			"설정: 초기화하고 다시 깨도 첫 클리어 보상은 한 번만 (%d → %d)" % [first_pay, int(second["reward"])])
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()
	await get_tree().process_frame


func test_entries() -> void:
	preload("res://tests/entry_checks.gd").new().run(check)


func test_sheets() -> void:
	preload("res://tests/sheet_checks.gd").new().run(check)
