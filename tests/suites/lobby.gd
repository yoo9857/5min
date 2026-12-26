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
	check(not early._rite.is_playing(), "신의 축복: 단계가 오르지 않았는데 축하 연출이 저절로 돌지 않는다")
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
	check((lobby._aura as AuraSheet).slot == "character" and names.call((lobby._aura as AuraSheet).sockets) == ["character", "strike"], "신의 축복: 용사 탭의 단추는 몸 오로라를 연다. 날개가 없으면 날개 카드도 없다")
	lobby._aura.hide()
	gacha["wings"] = { "golden_wings": 1 }
	Events.wings_changed.emit("golden_wings")
	for id: String in ["strike", "wings", "character"]:
		lobby._weapon_page.shelf.aura.pressed.emit()
		(lobby._aura as AuraSheet).pick(id)
		await get_tree().process_frame
		var sheet := lobby._aura as AuraSheet
		check(sheet.visible and sheet.slot == id and names.call(sheet.sockets) == ["character", "strike", "wings"], "신의 축복: 날개를 받으면 카드가 생기고, %s 축복을 고를 수 있다" % id)
		check(sheet.panel.slot == id and sheet.panel.rungs.size() == (1 if id == "wings" else 3), "신의 축복: 단계 판은 고른 축복(%s)의 것만 보인다 %d" % [id, sheet.panel.rungs.size()])
		if id != "wings":
			sheet.panel.rungs[1].pressed.emit()
			check(sheet.hero.aura_view == (2 if id == "character" else -1) and sheet._target.visible == (id == "strike") and (id != "strike" or sheet._target.step == 2), "신의 축복: 입어 보기는 고른 축복(%s)에만 걸린다 %s" % [id, str(sheet.hero.aura_view)])
			var tried := sheet.is_trying() and sheet._words == T.t("radiance.trial", [2]) and sheet.panel.rungs[1].tag == T.t("radiance.try")
			sheet.panel.rungs[1].pressed.emit()
			check(tried and not sheet.is_trying() and sheet.panel.rungs[1].tag == "", "신의 축복: 입어 보는 동안에만 미리보기라고 알리고, 한 번 더 누르면 지금 모습으로 돌아온다")
		else:
			var before := sheet.hero._wings != null
			sheet.panel.button.pressed.emit()
			check(before and HeroWings.worn() == "" and sheet.hero._wings == null, "신의 축복: [떼기] 를 누르면 무대의 용사에게서도 날개가 사라진다")
			sheet.pick("character")
			sheet.pick("wings")
			check(sheet.hero._wings == null, "신의 축복: 떼어 둔 날개는 축복을 다시 골라도 달려 보이지 않는다")
			sheet.panel.button.pressed.emit()
			check(HeroWings.worn() == "golden_wings" and sheet.hero._wings != null, "신의 축복: [달기] 로 날개를 단다")
		var still := true
		for turn: int in 40:
			sheet._process(0.1)
			sheet.hero._process(0.1)
			still = still and HeroWings.direction(String(sheet.hero._body.animation), sheet.hero._flip) == Vector2.DOWN and sheet.hero._once_t <= 0.0
		check(still and sheet.hero.mouse_filter == Control.MOUSE_FILTER_IGNORE, "신의 축복: %s 축복에서 용사는 정면만 보고 서 있다" % id)
		sheet._dawn.finish()
		sheet.sockets.map(func(cell: Control) -> void: cell._process(1.0))
		check(sheet.sockets.all(func(cell: Control) -> bool: return cell.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(cell.modulate.a, 1.0)) and sheet._links.visible, "신의 축복: 여는 연출을 건너뛰어도 카드가 모두 켜진다")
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


## 축복을 올리는 의식: 비늘이 하나씩 스며들고 → 한 번 터지고 → 한 번 도장이 찍힌 뒤 저절로 끝난다. 단계가 오를수록 길고 크다. 누르면 건너뛴다
func test_radiance_rite() -> void:
	const Rite := preload("res://game/app/radiance_rite.gd")
	for key: String in ["gather", "hush", "zoom", "dim", "shake", "lift", "sparks"]:
		check(Rite.PLAN[0][key] < Rite.PLAN[1][key] and Rite.PLAN[1][key] < Rite.PLAN[2][key], "축복 의식: 단계가 오를수록 커진다 (%s)" % key)
	var rite := Rite.new()
	add_child(rite.behind)
	add_child(rite)
	rite.size = Vector2(1200, 1280)
	rite.aim(Vector2(500, 900), 280.0, Vector2(690, 920), Rect2(200, 60, 600, 380))
	var log: Array[String] = []
	rite.struck.connect(func(_share: float) -> void: log.append("s"))
	rite.bloomed.connect(func() -> void: log.append("B"))
	rite.landed.connect(func() -> void: log.append("L"))
	for step: int in [1, 2, 3]:
		for holy: bool in [false, true]:
			log.clear()
			rite.start(step, holy, Vector2(900, 1100), Vector2(1000, 400), 3 * step, "이름")
			var fires := 0
			var puffs := 0
			var frames := 0
			while rite.is_playing() and frames < 900:
				rite._process(1.0 / 60.0)
				var bands := 0
				for sheet: Control in rite._blaze._sheets[0] + rite._blaze._sheets[1]:
					bands += (sheet.get("strips") as Array).size()
				fires = maxi(fires, bands)
				puffs = maxi(puffs, rite._smoke.behind.strips.size() + rite._smoke.front.strips.size())
				frames += 1
			check("".join(log) == "s".repeat(3 * step) + "BL" and frames < 460 and not rite.visible, "축복 의식: %d단계(타격 %s)가 차례대로 끝난다 %s · %.1f초" % [step, holy, "".join(log), frames / 60.0])
			check(fires >= (2 if holy else 6), "축복 의식: %d단계(타격 %s)에 불의 띠가 감긴다 %d" % [step, holy, fires])
			check(puffs >= 6 and rite._smoke.behind.strips.is_empty() and rite._smoke.front.strips.is_empty(), "축복 의식: %d단계(타격 %s)의 불은 연기로 풀리고, 끝나면 연기도 남지 않는다 %d" % [step, holy, puffs])
	log.clear()
	rite.start(3, false, Vector2.ZERO, Vector2(1000, 400), 12, "이름")
	rite.skip()
	rite._process(1.0 / 60.0)
	var burst := "B" in log
	rite.skip()
	var quick := 0
	while rite.is_playing() and quick < 200:
		rite._process(1.0 / 60.0)
		quick += 1
	check(burst and log.count("B") == 1 and log.count("L") == 1 and quick < 60, "축복 의식: 누르면 바로 터지고, 한 번 더 누르면 곧 끝난다 %s %d" % ["".join(log), quick])
	rite.rehearse()
	check(not rite.is_playing() and rite.zoom() == 1.0 and rite.tint() == Color.WHITE, "축복 의식: 창을 열 때 미리 그려 보는 동안에는 연출로 치지 않는다")
	await get_tree().process_frame
	check((rite._blaze._sheets[1][0] as Control).size.is_equal_approx(rite.size), "축복 의식: 불을 그리는 판이 화면만 하다 (크기가 0 이면 화면이 다가갈 때 불이 통째로 사라진다)")
	rite.behind.queue_free()
	rite.queue_free()


## 의식의 불사조와 잿불룡은 한 장의 그림이지만 굳어 있지 않다: 날개 끝은 크게 움직이고 몸통은 제자리다
func test_radiance_puppet() -> void:
	const Puppet := preload("res://game/app/radiance_puppet.gd")
	for who: String in ["불사조", "잿불룡"]:
		var tip := Vector2(INF, -INF)
		var chest := Vector2(INF, -INF)
		for i: int in 40:
			var ends := Puppet.phoenix(Vector2.ZERO, 1000.0, i * 0.16, 0.0) if who == "불사조" else Puppet.dragon(Vector2.ZERO, 1000.0, 0.565, i * 0.064, 1.0, 0.0, 0.0)
			var high := ends[3 * (Puppet.COLS + 1)].y
			var body := ends[10 * (Puppet.COLS + 1) + 13].y
			tip = Vector2(minf(tip.x, high), maxf(tip.y, high))
			chest = Vector2(minf(chest.x, body), maxf(chest.y, body))
		check(tip.y - tip.x > 120.0 and chest.y - chest.x < 60.0, "의식의 %s: 날개 끝 %.0f px, 가슴 %.0f px 움직인다" % [who, tip.y - tip.x, chest.y - chest.x])


## 의식의 불줄기는 접히지 않는다: 바닥을 도는 줄기의 안쪽 가장자리가 바깥쪽을 넘어서면 찢어진 것처럼 구겨진다. 터진 불의 물결은 끊긴 데가 없다
func test_radiance_blaze() -> void:
	const Blaze := preload("res://game/app/radiance_blaze.gd")
	var blaze := Blaze.new()
	blaze.begin()
	blaze.whirl(Vector2.ZERO, 200.0, 120.0, 3, 2.3, 0.4, 40.0, 1.0, 1.0, 0.0)
	var folds := 0
	for strip: Array in (blaze._sheets[1][Blaze.RIBBON] as Blaze.Sheet).strips:
		var ends: PackedVector2Array = strip[1]
		var line := int(strip[4])
		var turned := 0
		for at: int in ends.size() - line:
			if at % line < line - 1:
				var area := (ends[at + 1] - ends[at]).cross(ends[at + line] - ends[at])
				turned += int(signf(area)) if absf(area) > 1.0 else 0
				folds += 1 if absf(area) > 1.0 and signf(area) != signf(turned) else 0
	check(folds == 0, "의식의 불: 바닥을 도는 불줄기가 접히지 않는다 (접힌 칸 %d)" % folds)
	blaze.begin()
	blaze.spill(Vector2.ZERO, 40.0, 300.0, 30.0, 1.0, 1.0, 0.2, 1)
	var back: PackedVector2Array = ((blaze._sheets[0][Blaze.WALL] as Blaze.Sheet).strips[0] as Array)[1]
	var fore: PackedVector2Array = ((blaze._sheets[1][Blaze.WALL] as Blaze.Sheet).strips[0] as Array)[1]
	check(back[0].distance_to(fore[Blaze.SEGMENTS * 2]) < 1.0 and back[-1].distance_to(fore[-1 - Blaze.SEGMENTS * 2]) < 1.0, "의식의 불: 바닥으로 번진 물결은 앞뒤가 이어진 한 겹이다")
	for layer: Control in [blaze.behind, blaze.front]:
		layer.free()


## 빛줄기는 지나온 길을 꼬리로 끌고 한 점으로 모인다: 머리가 꼬리보다 늘 가운데에 가깝다
func test_radiance_threads() -> void:
	const Threads := preload("res://game/app/radiance_threads.gd")
	var threads := Threads.new()
	threads.begin()
	threads.gather(Vector2.ZERO, 280.0, 3.7, 24, Color.ORANGE, 1.0)
	var near := 0
	var all := threads._ends.size() / 20
	for i: int in all:
		var at := i * 20
		near += int((threads._ends[at + 18] + threads._ends[at + 19]).length() <= (threads._ends[at] + threads._ends[at + 1]).length())
	check(all >= 15 and near == all, "축복 의식: 모이는 빛줄기의 머리가 가운데를 향한다 %d / %d" % [near, all])
	threads.begin()
	threads.fan(Vector2.ZERO, 280.0, 0.2, 12, 2.0, Color.ORANGE, 1.0)
	threads.scatter(Vector2.ZERO, 280.0, 0.2, 40, 2, Color.ORANGE)
	check(threads.count() >= 40 * 6, "축복 의식: 터지면 빛줄기와 불티가 뻗는다 %d" % threads.count())


## 의식의 황금 사자: 갈기는 불처럼 일렁이고 얼굴은 제자리이며, 포효하면 턱이 벌어진다
func test_radiance_lion() -> void:
	const Puppet := preload("res://game/app/radiance_puppet.gd")
	var line := Puppet.COLS + 1
	var mane := Vector2(INF, -INF)
	var nose := Vector2(INF, -INF)
	for i: int in 40:
		var ends := Puppet.lion(Vector2.ZERO, 1000.0, i * 0.07, 0.0)
		mane = Vector2(minf(mane.x, ends[6 * line + 1].x), maxf(mane.y, ends[6 * line + 1].x))
		nose = Vector2(minf(nose.x, ends[6 * line + 14].x), maxf(nose.y, ends[6 * line + 14].x))
	var jaw := Puppet.lion(Vector2.ZERO, 1000.0, 1.0, 1.0)[10 * line + 14].y - Puppet.lion(Vector2.ZERO, 1000.0, 1.0, 0.0)[10 * line + 14].y
	check(mane.y - mane.x > 30.0 and nose.y - nose.x < 6.0 and jaw > 80.0, "의식의 사자: 갈기 %.0f px, 콧등 %.0f px, 턱 %.0f px" % [mane.y - mane.x, nose.y - nose.x, jaw])


## 용사를 치받는 바람은 의식 동안에만 분다 (재질이 남으면 평소의 용사가 흔들린다)
func test_hero_gust() -> void:
	var hero := HeroPreview.new()
	hero.size = Vector2(400, 500)
	add_child(hero)
	hero.show_hero("swordsman", GameDB.starter_weapon("swordsman"))
	hero.gust(1.0, Color.ORANGE, 0.4)
	var blown := hero._body.material != null and hero._head.material != null
	hero.gust(0.0, Color.ORANGE, 0.5)
	check(blown and hero._body.material == null and hero._head.material == null, "용사 미리보기: 불의 바람이 불었다가 걷힌다")
	hero.queue_free()


## 신의 축복 화면의 자리: 가로 · 세로 · 4:3 · 긴 폰에서 축복이 일곱 개여도 서로 겹치지 않고 화면 안에 있다. 용사는 무대의 절반 안에 선다
func test_radiance_plan() -> void:
	const Plan := preload("res://game/app/radiance_plan.gd")
	var bad := PackedStringArray()
	for shape: Vector3 in [Vector3(1811, 985, 1), Vector3(1751, 985, 1), Vector3(1280, 960, 1), Vector3(2100, 985, 1), Vector3(720, 1280, 0), Vector3(720, 960, 0), Vector3(720, 1600, 0)]:
		for count: int in [1, 3, 5, 7]:
			for safe: Vector4 in [Vector4.ZERO, Vector4(60, 40, 60, 30)]:
				var room := Vector2(shape.x, shape.y)
				var plan := Plan.new(room, shape.z > 0.0, count, safe)
				var inside := Rect2(safe.x, safe.y, room.x - safe.x - safe.z, room.y - safe.y - safe.w)
				var parts: Array[Rect2] = [plan.panel, plan.gate, plan.close]
				parts.append_array(plan.cells)
				var where := "%s x%d %s" % [room, count, safe]
				for i: int in parts.size():
					if not inside.encloses(parts[i]) or parts[i].size.x < 60.0 or parts[i].size.y < 56.0:
						bad.append("%s: %d 번째 칸 %s" % [where, i, parts[i]])
					for j: int in i:
						if parts[i].grow(-0.5).intersects(parts[j]):
							bad.append("%s: %d · %d 겹침" % [where, i, j])
					if parts[i].grow(-0.5).intersects(plan.hero) or parts[i].grow(-0.5).intersects(plan.plaque):
						bad.append("%s: %d 가 용사나 명판을 가림" % [where, i])
				if plan.hero.size.x > (plan.panel.position.x - plan.gate.end.x if plan.wide else room.x) * 0.5 or plan.hero.size.x < 110.0:
					bad.append("%s: 용사 %s" % [where, plan.hero])
	check(bad.is_empty(), "신의 축복: 어떤 화면 · 몇 개의 축복에서도 칸이 겹치지 않는다 %s" % ", ".join(bad.slice(0, 6)))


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
		Profile.set_setting("language", code)
		UiTheme.get_theme()
		var ground := ThemeDB.get_default_theme().default_font
		check(range(sample.length()).all(func(i: int) -> bool: return sample[i] == " " or ground.has_char(sample.unicode_at(i))),
				"글꼴: %s — 엔진 기본 자리에도 우리 글꼴이 있다 (없으면 글자 칸을 끼울 때마다 기기 글꼴을 뒤져 열 배 느리다)" % code)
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
