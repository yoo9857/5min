## 수련원 공책: 로비에서 하나씩 가르치기 · 전투 도움말 한 줄 · 가이드북 (docs/ONBOARDING.md)
extends "res://tests/suite.gd"

const LOOK := 1.0


## 새로 온 사람의 세이브
func _newcomer() -> void:
	open_fresh_profile()
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["weapons"] = {}
	Profile.data["heroes"] = {}
	Profile.data["stats"] = {}
	Profile.data["story"] = { "stars": {}, "stage": "" }
	Guide.start_over()


## 가이드북의 장을 모두 열어 둔다 (장의 내용을 보는 시험들)
func _open_all() -> void:
	for id: String in GameDB.bal("guide.chapters", {}):
		Guide.open_chapter(id)


func _open_lobby() -> Lobby:
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	return lobby


func _close(node: Node) -> void:
	get_tree().paused = false
	node.queue_free()
	await get_tree().process_frame


func _hero() -> String:
	return Profile.selected_class()


## 어떤 종류의 스킬을 같이 가진 무기 (바로 공명하는 것) — 없으면 ""
func _mate_now() -> String:
	for id: String in GameDB.weapons:
		if not bool(GameDB.weapons[id].get("starter", false)) and WeaponPage.resonance_of(_hero(), id) == WeaponPage.WeaponCard.Resonance.NOW:
			return id
	return ""


## 할 일 목록에서 지금 할 것의 이름
func _now(guide: LobbyGuide) -> String:
	for step: Dictionary in guide._steps(guide.lesson):
		if not step.done:
			return step.name
	return ""


func _learn_before(id: String) -> void:
	for before: String in Guide.order().slice(0, Guide.number(id) - 1):
		Guide.learn(before)


## 순서: 정해진 차례대로 하나씩, 앞 장을 건너뛰지 않는다
func test_order() -> void:
	_newcomer()
	Profile.data["wallet"] = { "coins": 50000, "gems": 0 }
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	check(guide != null and not guide.is_processing() and not guide.note.visible, "공책: 테스트 · 증거 도구에서는 저절로 뜨지 않는다")
	var seen: Array[String] = []
	var plays: Array[int] = []
	for played: int in 9:
		Profile.data["stats"] = { "plays": played }
		if played == 1:
			for id: String in ["build", "supply", "mix"]:
				Guide.learn(id)
		var next := guide.next_lesson()
		check(guide.next_lesson() == next, "공책: 같은 자리에서는 같은 장 (%d판)" % played)
		if next != "":
			seen.append(next)
			plays.append(played)
			Guide.learn(next)
	check(seen == ["fight", "enhance", "summon", "weapon", "resonance", "craft", "stars", "graduate"], "공책: 로비 수업은 정해진 순서대로 %s" % str(seen))
	check(plays == [0, 1, 2, 3, 4, 5, 6, 7], "공책: 전투 한 판에 한 장씩 %s" % str(plays))
	check(Guide.order().all(func(id: String) -> bool: return Guide.learned(id)) and Guide.next_after("stars") == "", "공책: 열 장을 모두 마친다")
	await _close(lobby)


func test_waits_for_battle_lessons() -> void:
	_newcomer()
	Profile.data["wallet"] = { "coins": 50000, "gems": 0 }
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	Profile.data["stats"] = { "plays": 1 }
	check(guide.next_lesson() == "" and Guide.learned("fight"), "공책: 전투 안의 수업이 남았으면 로비 수업은 기다린다")
	Profile.data["stats"] = { "plays": 1 + int(GameDB.bal("guide.patience", 0)) }
	check(guide.next_lesson() == "enhance", "공책: 오래 기다리게 하지는 않는다")
	_learn_before("enhance")
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	Profile.data["mail_unclaimed"] = 0
	check(guide.next_lesson() == "", "공책: 코인도 선물도 없으면 강화를 말하지 않고, 뒤의 장으로 건너뛰지도 않는다")
	Profile.data["mail_unclaimed"] = 1
	check(guide.next_lesson() == "enhance", "공책: 우편함에 선물이 있으면 그것부터 받게 한다")
	guide.lesson = "enhance"
	check(_now(guide) == "mail" and guide._steps("enhance").size() == 3, "공책: 할 일 목록의 첫 줄이 우편함")
	Profile.data["mail_unclaimed"] = 0
	Profile.set_enhance_level("character", _hero(), 1)
	check(guide.next_lesson() != "enhance" and Guide.learned("enhance"), "공책: 이미 할 줄 아는 것은 말없이 넘어간다")
	await _close(lobby)


## 여는 장 → 할 일 목록을 하나씩 → 도장과 다음 수업. 딴 데로 가도 길을 잃지 않는다
func test_lesson_walk() -> void:
	_newcomer()
	Profile.data["stats"] = { "plays": 1 }
	Profile.data["wallet"] = { "coins": 50000, "gems": 0 }
	_learn_before("enhance")
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	var note := guide.note
	guide.look()
	check(note.kind == GuideNote.Kind.CARD and note.scene.visible and note.scene.scene == "enhance" and note.rows.size() == 2, "공책: 그림과 할 일 두 줄로 연다")
	check(note._title.text == T.t("guide.book.enhance.title"), "공책: 제목은 배울 것의 이름만 (번호 없음)")
	note.begin_button.pressed.emit()
	check(note.kind == GuideNote.Kind.COACH and note.target == lobby._nav_bar.cells["character"]["cell"], "공책: 전투 탭에서는 캐릭터 탭을 비춘다")
	lobby.select_tab("character")
	guide.look()
	check(note.target == lobby._character_page.loadout.enhance_button and (note.rows[0].get_child(0) as Label).text == "✓", "공책: 첫 줄을 지우고 강화 단추를 비춘다")
	lobby.select_tab("tower")
	guide.look()
	check(note.target == lobby._nav_bar.cells["character"]["cell"], "공책: 딴 데로 가도 길을 잃지 않는다")
	lobby.select_tab("character")
	guide.look()
	await get_tree().process_frame
	var paper := note.paper_rect()
	check(get_viewport().get_visible_rect().encloses(paper) and not paper.intersects(note.target.get_global_rect()), "공책: 종이는 화면 안에 있고 누를 단추를 가리지 않는다")
	check(guide.mouse_filter == Control.MOUSE_FILTER_IGNORE and note.mouse_filter == Control.MOUSE_FILTER_IGNORE and note._dim.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"공책: 따라 하는 동안은 어두운 곳도 그대로 눌린다")
	lobby._character_page.loadout.enhance_button.pressed.emit()
	guide.look()
	check(Guide.learned("enhance") and note.kind == GuideNote.Kind.PRAISE and note.words.text == Guide.keep(T.t("guide.enhance.done")),
			"공책: 해내면 도장만 찍고 다음 숙제를 내지 않는다")
	guide._process(float(GameDB.bal("guide.praise_sec", 0.0)) + 0.1)
	Profile.data["stats"] = { "plays": 9 }
	guide.look()
	check(guide.lesson == "" and not note.is_open(), "공책: 로비에 한 번 들어오면 한 장만 가르친다")
	await _close(lobby)


func test_later() -> void:
	_newcomer()
	Profile.data["stats"] = { "plays": 1 }
	Profile.data["wallet"] = { "coins": 50000, "gems": 0 }
	_learn_before("enhance")
	for turn: int in int(GameDB.bal("guide.later_max", 0)):
		var lobby := await _open_lobby()
		var guide := lobby.entry.guide
		guide.look()
		check(guide.lesson == "enhance" and guide.note.kind == GuideNote.Kind.CARD, "공책: 미뤄도 다음에 한 번 더 묻는다 (%d)" % (turn + 1))
		guide.note.later_button.pressed.emit()
		guide.look()
		check(not guide.note.is_open(), "공책: [나중에] 를 누르면 이번에는 조용하다")
		await _close(lobby)
	check(not Guide.learned("enhance") and Guide.hushed("enhance"), "공책: 미룬 것을 배운 것으로 치지 않는다")
	var calm := await _open_lobby()
	calm.entry.guide.look()
	check(not calm.entry.guide.note.is_open(), "공책: 여러 번 미루면 저절로 펴지지 않는다")
	calm.entry.guide.open_book()
	var leaf := calm.entry.guide.book.leaf as GuideBook.Lessons
	check(leaf.picked == "enhance" and leaf.try_button.visible, "가이드북: 미룬 수업은 공책에 남아 있다")
	leaf.try_button.pressed.emit()
	check(calm.entry.guide.lesson == "enhance" and calm.entry.guide.note.kind == GuideNote.Kind.CARD, "가이드북: 누르면 이어서 한다")
	await _close(calm)


## 강화 의식을 끝까지 넘긴다
func _end_rite(lobby: Lobby) -> void:
	for page: Node in [lobby._character_page, lobby._weapon_page]:
		for rite: Node in page.get_children().filter(func(one: Node) -> bool: return one.get_script() == LobbyGuide.EnhanceRite):
			for i: int in 400:
				if rite.is_queued_for_deletion():
					break
				rite.call("skip")
				rite.call("_process", 0.05)


func test_calm() -> void:
	_newcomer()
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	check(guide.calm(), "공책: 열린 창이 없으면 말할 수 있다")
	guide._calm = LOOK
	guide._process(LOOK)
	check(guide.lesson == "fight" and guide.note.is_open(), "공책: 처음 온 사람에게 첫 장을 편다")
	lobby.open_mail()
	check(not guide.calm(), "공책: 창이 열려 있으면 기다린다")
	guide._process(LOOK)
	check(not guide.note.is_open(), "공책: 창이 열리면 쪽지를 접는다")
	lobby._mail.hide()
	guide._calm = LOOK
	guide._process(LOOK)
	check(guide.note.is_open(), "공책: 창을 닫으면 이어서 한다")
	lobby.go_back()
	check(not guide.note.is_open() and lobby.current_tab() == Lobby.HOME_TAB and not Guide.learned("fight"), "공책: 뒤로 가기로 접으면 미룬 횟수에 넣지 않는다")
	Profile.data["wallet"]["coins"] = 90000
	lobby.select_tab("character", false)
	lobby._character_page.loadout.enhance_button.pressed.emit()
	check(LobbyGuide.EnhanceRite.on_stage == 1 and not guide.calm(), "공책: 강화 의식이 화면을 쓰는 동안 말을 걸지 않는다")
	lobby.go_back()
	var rite := LobbyGuide.EnhanceRite.front as LobbyGuide.EnhanceRite
	check(rite != null and is_equal_approx(rite._age, rite._burst_at) and lobby.current_tab() == "character", "뒤로 가기: 강화 의식은 건너뛴다 (밑에서 화면이 바뀌지 않는다)")
	_end_rite(lobby)
	await get_tree().process_frame
	check(LobbyGuide.EnhanceRite.on_stage == 0 and guide.calm(), "공책: 의식이 끝나면 이어서 말한다")
	await _close(lobby)


## 무기: 없으면 무료 뽑기부터, 있으면 꺼내 놓고 장착
func test_weapon_and_resonance() -> void:
	_newcomer()
	_learn_before("weapon")
	Profile.data["stats"] = { "plays": 3 }
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	guide.look()
	var push := InputEventMouseButton.new()
	push.pressed = true
	guide.note._dim.gui_input.emit(push)
	check(guide.note.words.visible_ratio == 1.0, "공책: 누르면 하던 말을 다 보여 준다")
	guide.note.begin_button.pressed.emit()
	check(guide.lesson == "weapon" and _now(guide) == "pull_weapon" and guide.note.target == lobby._nav_bar.cells["gacha"]["cell"], "공책: 무기가 없으면 상점부터")
	lobby.select_tab("gacha")
	guide.look()
	check(guide.note.target == lobby._gacha_page.home.rows["weapon"], "공책: 상점에서는 무기 줄")
	lobby._gacha_page.open_pool("weapon")
	guide.look()
	check(guide.note.target == lobby._gacha_page.one_button, "공책: 무기 뽑기에서는 무료 단추")
	var mate := _mate_now()
	Profile.gain("weapon", mate)
	lobby.select_tab("weapon")
	guide.look()
	check(lobby._weapon_page.viewing() == mate and guide.note.target == lobby._weapon_page.equip_button, "공책: 무기 방에서는 그 무기를 꺼내 장착 단추를 비춘다")
	Guide.learn("weapon")
	guide._finish()
	guide._taught = false
	Profile.data["stats"] = { "plays": 4 }
	guide.look()
	guide.note.begin_button.pressed.emit()
	check(guide.lesson == "resonance" and _now(guide) == "pair", "공책: 짝이 되는 무기를 가졌으면 장착해 본다")
	Profile.equip_weapon(_hero(), mate)
	guide.look()
	check(Guide.learned("resonance") and guide.note.kind == GuideNote.Kind.PRAISE, "공책: 짝을 장착하면 공명을 배운다")
	await _close(lobby)


## 짝이 없어도 막히지 않는다: 그림을 보고 [알겠어요] 로 닫는 장
## 하던 중에 할 일이 사라져도 (무료 뽑기에서 기본 무기가 나왔다) 말없이 멈추지 않는다: 읽는 장으로 마무리한다
func test_never_stuck() -> void:
	for hero: String in GameDB.classes:
		_newcomer()
		Profile.gain("character", hero)
		Profile.select_class(hero)
		_learn_before("weapon")
		Profile.data["stats"] = { "plays": 3 }
		var lobby := await _open_lobby()
		var guide := lobby.entry.guide
		guide.look()
		guide.note.begin_button.pressed.emit()
		check(guide.lesson == "weapon" and guide.note.kind == GuideNote.Kind.COACH, "안 멈춤: %s 의 무기 수업을 시작했다" % hero)
		Profile.gain("weapon", GameDB.starter_weapon(hero))
		Profile.record_gacha("weapon", 1, Gacha.today())
		guide.note.fold()
		guide.look()
		check(guide.note.is_open() and guide.note.kind == GuideNote.Kind.CARD and guide.note.ok_button.visible, "안 멈춤: %s — 기본 무기가 나와도 읽는 장으로 이어진다" % hero)
		guide.note.ok_button.pressed.emit()
		check(Guide.learned("weapon"), "안 멈춤: %s — 수업을 마친다" % hero)
		await _close(lobby)


## 장마다 쓰는 그림은 뒤에서 미리 읽는다. 적어 둔 파일이 정말 있고, 책을 덮거나 읽는 도중에 로비를 떠나면 모두 놓는다
func test_book_pictures() -> void:
	_newcomer()
	_open_all()
	var lobby := await _open_lobby()
	var listed: Array[String] = []
	for id: String in GuideBook.CHAPTERS:
		listed.append_array((GuideBook.CHAPTERS[id][0] as GDScript).call("pictures"))
	var lost := listed.filter(func(path: String) -> bool: return not ResourceLoader.exists(path))
	check(listed.size() > 30 and lost.is_empty(), "가이드북 그림: 미리 읽을 %d장이 모두 있다 %s" % [listed.size(), lost])
	lobby.entry.guide.open_book("lessons")
	var book := lobby.entry.guide.book
	for i: int in 200:
		await get_tree().process_frame
		if not book.is_processing():
			break
	check(not book.is_processing() and book._asked.is_empty() and book._shelf.size() > 30, "가이드북 그림: 펴 두면 뒤에서 다 읽는다 (%d장)" % book._shelf.size())
	book.shut()
	check(book._shelf.is_empty(), "가이드북 그림: 덮으면 놓는다")
	book.open("lessons")
	book._process(0.0)
	var pending := book._asked.duplicate()
	await _close(lobby)
	check(not pending.is_empty() and pending.all(func(path: String) -> bool: return ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE), "가이드북 그림: 읽는 도중에 떠나도 남기지 않는다")


func test_reading_page() -> void:
	_newcomer()
	_learn_before("resonance")
	Profile.data["stats"] = { "plays": 4 }
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	guide.look()
	check(guide.lesson == "resonance" and guide.note.rows.is_empty() and guide.note.ok_button.visible and not guide.note.begin_button.visible, "공책: 할 일이 없으면 읽는 장")
	check(guide.note.scene._skill != "" and guide.note.scene._weapon != "", "공책: 그림에는 내 용사와 실제로 통하는 무기를 보여 준다")
	guide.note.ok_button.pressed.emit()
	check(Guide.learned("resonance"), "공책: [알겠어요] 로 배운다")
	await _close(lobby)


func test_craft() -> void:
	_newcomer()
	_learn_before("craft")
	Profile.data["stats"] = { "plays": 5 }
	Profile.gain("part", str(GameDB.tower_parts.keys()[-1]))
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	lobby.select_tab("tower")
	guide.look()
	guide.note.begin_button.pressed.emit()
	var page := lobby._tower_page
	check(_now(guide) == "sets" and guide.note.target == page._preset_button, "공책: 추천 장착이 든 목록부터 연다")
	page._preset_button.pressed.emit()
	guide.look()
	check(_now(guide) == "craft" and guide.note.target == page._auto and page._auto.is_visible_in_tree(), "공책: 열리면 추천 장착 단추를 비춘다")
	page._auto.pressed.emit()
	guide.look()
	check(Guide.learned("craft"), "공책: 이미 가장 센 부품이라 바뀐 것이 없어도 넘어간다")
	await _close(lobby)


## 가이드북: 설정 첫 화면의 줄에서 열리고, 열한 장이 모두 펴진다
func test_book() -> void:
	_newcomer()
	_open_all()
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	lobby._settings.show()
	check(lobby._settings.book.is_visible_in_tree(), "가이드북: 설정을 열면 바로 보인다")
	lobby._settings.book.pressed.emit()
	var book := guide.book
	check(not lobby._settings.visible and book.visible and book.chapter == "lessons" and not guide.calm() and lobby.overlay_open(), "가이드북: 설정에서 열리고 처음에는 수업부터")
	lobby.go_back()
	check(not book.visible and lobby.current_tab() == Lobby.HOME_TAB, "가이드북: 뒤로 가기로 닫힌다")
	guide.open_book()
	for id: String in GuideBook.CHAPTERS:
		(book.marks[id] as Button).pressed.emit()
		check(book.chapter == id and book.leaf.get_child_count() > 0 and book._title.text == T.t("guidebook.%s" % id) and not book._note.text.begins_with("guidebook."), "가이드북: %s 장" % id)
	book.close_button.pressed.emit()
	check(not book.visible and book.leaf == null, "가이드북: 닫으면 장을 놓아준다")
	guide.open_book()
	check(book.chapter == "daily", "가이드북: 다시 열면 보던 장")
	await _close(lobby)


## 설정의 가이드북 띠를 진짜로 누른다: 글이 바뀌거나 창을 다시 열어 줄이 다시 놓인 뒤에도 띠의 어디를 눌러도 책이 펴진다
func test_book_press() -> void:
	_newcomer()
	_open_all()
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	var sheet := lobby._settings
	var missed := []
	for again: int in 3:
		sheet.show()
		await pass_time(0.5)
		sheet._pages[0].queue_sort()
		for i: int in 3:
			await get_tree().process_frame
		var band: Control = (sheet._bands[0] as Control).get_meta("band")
		var act: Control = (sheet._bands[0] as Control).get_meta("act")
		for spot: Vector2 in [act.get_global_rect().get_center(), band.get_global_rect().get_center(), band.get_global_rect().position + Vector2(24, 24)]:
			await _press_at(spot)
			if not guide.reading():
				missed.append([again, spot, sheet.book.get_global_rect(), band.get_global_rect()])
				continue
			guide.book.shut()
			sheet.show()
			for i: int in 3:
				await get_tree().process_frame
		sheet.hide()
	check(missed.is_empty(), "가이드북: 설정의 [펼쳐 보기] 와 띠 어디를 눌러도 펴진다 (안 눌린 자리 %s)" % [missed])
	await _close(lobby)


## 장을 여는 규칙: 모든 장에 진짜 스테이지와 (있으면) 할 줄 아는 일이 적혀 있고, 뒤 장일수록 나중에 열린다
func test_chapter_rules() -> void:
	_newcomer()
	var rules: Dictionary = GameDB.bal("guide.chapters", {})
	var closed := GuideBook.CHAPTERS.keys().filter(func(id: String) -> bool: return not Guide.chapter_open(id))
	check(closed.size() == GuideBook.CHAPTERS.size() - 1 and Guide.chapter_open("lessons"), "봉인: 처음에는 「처음 배우기」만 펴진다 %s" % [closed])
	check(rules.keys().all(func(id: String) -> bool: return GuideBook.CHAPTERS.has(id) and GameDB.stage_ids().has(str(rules[id].stage))), "봉인: 규칙마다 진짜 장 · 진짜 스테이지")
	for id: String in rules:
		var deed := str(rules[id].get("deed", ""))
		check(deed in ["", "dragon"] or GuideBook.Sealed.DEEDS.has(deed) and T.has("guidebook.deed.%s" % deed), "봉인: %s 의 「해 보면 열리는 일」에 그림과 글이 있다" % id)
		_newcomer()
		Profile.record_stage(str(rules[id].stage), true, 1)
		check(Guide.chapter_open(id), "봉인: %s 은(는) %s 을(를) 깨면 열린다" % [id, rules[id].stage])


## 스테이지를 깨지 않아도 그 일을 처음 해 보면 열린다
func test_chapter_deeds() -> void:
	var deeds := {
		"cards": func() -> void: Guide.learn("supply"),
		"enhance": func() -> void: Profile.set_enhance_level("character", _hero(), 1),
		"pull": func() -> void: Profile.gain("character", "mage"),
		"echo": func() -> void: Profile.gain("weapon", GameDB.weapons.keys()[-1]),
		"combo": func() -> void: Profile.gain("part", str(GameDB.tower_parts.keys()[-1])),
		"bless": func() -> void: Profile._add_currency("scales", 1),
	}
	for id: String in deeds:
		_newcomer()
		var before := Guide.chapter_open(id)
		(deeds[id] as Callable).call()
		check(not before and Guide.chapter_open(id), "봉인: %s 은(는) 그 일을 처음 해 보면 열린다" % id)
	_newcomer()
	var lobby := await _open_lobby()
	check(not Guide.chapter_open("match"), "봉인: 상성 장은 닫혀 있다")
	lobby._battle_page.elements_requested.emit("fire")
	check(Guide.chapter_open("match") and lobby.entry.guide.book.leaf is GuideBook.Match and not Guide.chapter_new("match"), "봉인: 이야기 카드의 약점을 누르면 상성 장이 바로 열린다")
	await _close(lobby)


## 하던 사람에게는 이미 연 장을 새것이라고 말하지 않고, 새로 열린 장만 쪽지 하나로 알린다. 한 번 열린 장은 다시 닫히지 않는다
func test_chapter_news() -> void:
	_newcomer()
	Profile.data["stats"] = { "plays": 1 }
	Profile.record_stage(GameDB.stage_ids()[0], true, 3)
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	var mark := guide.bookmark
	guide.tell_chapters()
	check(Guide.chapter_open("cards") and Guide.new_chapters().is_empty() and not mark.visible and not mark._dot.visible, "새 장: 하던 사람에게는 말없이 열어 둔다")
	for stage: String in GameDB.stage_ids().slice(1, 3):
		Profile.record_stage(stage, true, 1)
	guide.tell_chapters()
	check(mark.visible and mark._dot.visible and mark._chapters.has("match") and mark._chapters.has("stuff") and not mark._chapters.has("cards"), "새 장: 새로 열린 장만 쪽지 하나로 %s" % [mark._chapters])
	var first := mark._chapters[0]
	mark.pressed.emit()
	check(not mark.visible and guide.book.visible and guide.book.chapter == first and guide.book.leaf is GuideBook.Sealed, "새 장: 쪽지를 누르면 그 장의 봉인이 풀린다")
	guide.book._unsealed(guide.book.leaf)
	check(not guide.book.leaf is GuideBook.Sealed and not Guide.chapter_new(first), "새 장: 풀리면 진짜 쪽이 나오고 새 장 표가 사라진다")
	guide.book.shut()
	check(mark._dot.visible, "새 장: 아직 안 펴 본 장이 있으면 톱니바퀴에 붉은 점이 남는다")
	for id: String in Guide.new_chapters():
		guide.open_book(id)
	guide.book.shut()
	check(not mark._dot.visible, "새 장: 다 펴 보면 점이 사라진다")
	guide.tell_chapters()
	check(not mark.visible, "새 장: 한 번 알린 장은 다시 알리지 않는다")
	Profile.data["story"] = { "stars": {}, "stage": "" }
	Guide.start_over()
	check(Guide.chapter_open("match") and Guide.chapter_open("stuff") and not Guide.chapter_new("match"), "새 장: 이야기를 처음으로 돌리거나 수업을 다시 배워도 열린 장은 그대로")
	await _close(lobby)


## 닫힌 장: 여는 두 길이 모두 어딘가로 데려다 주고, 덮으면 아무것도 남지 않는다
func test_sealed_page() -> void:
	_newcomer()
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	for id: String in GameDB.bal("guide.chapters", {}):
		guide.open_book(id)
		check(guide.book.leaf is GuideBook.Sealed, "봉인: %s 은(는) 봉인된 쪽" % id)
		var ways := (guide.book.leaf as GuideBook.Sealed).ways
		check(ways.size() == (2 if GuideBook.Sealed.DEEDS.has(str(Guide.chapter_rule(id).get("deed", ""))) else 1), "봉인: %s 을(를) 여는 길 %d개" % [id, ways.size()])
		for i: int in ways.size():
			guide.open_book(id)
			(guide.book.leaf as GuideBook.Sealed).ways[i].pressed.emit()
			check(not guide.book.visible and guide.book.leaf == null, "봉인: %s 의 %d번째 길을 누르면 책을 덮고 그리로 간다" % [id, i + 1])
			lobby._close_side_menu()
	await _close(lobby)


## 처음 배우기: 열 수업과 전투 요령, 다음에 배울 장이 펴진다
func test_book_lessons() -> void:
	_newcomer()
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	guide.open_book("lessons")
	var leaf := guide.book.leaf as GuideBook.Lessons
	check(leaf.picked == "fight" and leaf.cells.size() == 10 + GuideBook.Lessons.TIPS.size(), "가이드북: 첫 수업부터, 수업과 전투 요령이 모두 있다")
	for id: String in leaf.cells:
		(leaf.cells[id] as Button).pressed.emit()
		check(leaf.scene.scene == id and leaf.title.text != "" and not leaf.title.text.contains("guide") and not leaf.body.text.contains("guide."), "가이드북: 수업 %s 의 그림과 글" % id)
	_learn_before("enhance")
	guide.open_book()
	leaf = guide.book.leaf as GuideBook.Lessons
	check(leaf.picked == "enhance", "가이드북: 다음에 배울 장을 편다")
	leaf.again_button.pressed.emit()
	check(not Guide.learned("fight") and leaf.picked == "fight" and not guide.reading() and guide.lesson == "fight", "가이드북: 처음부터 다시 → 책을 덮고 첫 수업을 편다")
	await _close(lobby)


## 이미 다 할 줄 아는 사람도 [처음부터 다시 배우기] 로 어두워지며 가리키는 안내를 처음부터 끝까지 다시 본다. 억지로 쓰게 하지 않는다
func test_book_tour() -> void:
	_newcomer()
	Profile.data["stats"] = { "plays": 30 }
	Profile.data["wallet"] = { "coins": 50000, "gems": 900 }
	Profile.gain("character", "mage")
	Profile.gain("weapon", GameDB.weapons.keys()[3])
	Profile.set_enhance_level("character", _hero(), 4)
	Profile.equip_weapon(_hero(), GameDB.weapons.keys()[3])
	for stage: String in GameDB.stage_ids().slice(0, 8):
		Profile.record_stage(stage, true, 3)
	for id: String in Guide.order():
		Guide.learn(id)
	Guide.learn(LobbyGuide.GRADUATE)
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	guide.look()
	check(not guide.note.is_open(), "다시 배우기: 다 배운 사람에게 저절로 말하지 않는다")
	guide.open_book("lessons")
	(guide.book.leaf as GuideBook.Lessons).again_button.pressed.emit()
	var coins := Profile.currency("coins")
	var gems := Profile.currency("gems")
	var seen: Array[String] = []
	var lit := 0
	for turn: int in 80:
		guide._tick = 0.0
		guide._calm = LOOK
		guide._process(LobbyGuide.LOOK_SEC)
		await get_tree().process_frame
		var note := guide.note
		if lobby._gacha_page.reveal.visible:
			lobby._gacha_page.reveal.skip()
			lobby._gacha_page.reveal.close()
			continue
		if note.kind == GuideNote.Kind.PRAISE and guide._praise > 0.0:
			guide._process(20.0)
			continue
		if not note.is_open():
			break
		if guide.lesson not in seen:
			seen.append(guide.lesson)
		if guide.lesson == LobbyGuide.GRADUATE:
			note.ok_button.pressed.emit()
			continue
		if note.kind == GuideNote.Kind.CARD:
			(note.begin_button if note.begin_button.visible else note.ok_button).pressed.emit()
			continue
		lit += int(note.target != null and note.target.is_visible_in_tree())
		var tab := str(["character", "gacha", "weapon", "tower"].filter(func(id: String) -> bool: return note.target == guide._tab(id)).pop_front())
		if tab != "<null>":
			lobby.select_tab(tab, false)
		elif guide._reading:
			note._fold.pressed.emit()
		else:
			(note.target as BaseButton).pressed.emit()
	check(seen == ["enhance", "summon", "weapon", "resonance", "craft", "stars", LobbyGuide.GRADUATE], "다시 배우기: 로비의 수업을 차례로 모두 다시 본다 %s" % [seen])
	check(lit >= 6, "다시 배우기: 누를 곳을 어둠 속에서 비춘다 (%d번)" % lit)
	check(Profile.currency("coins") == coins and Profile.currency("gems") == gems and Profile.enhance_level("character", _hero()) == 4, "다시 배우기: [알겠어요] 로 넘어가면 아무것도 쓰지 않는다")
	check(Guide.order().all(func(id: String) -> bool: return Guide.learned(id)) and guide.lesson == "", "다시 배우기: 끝나면 다시 조용하다")
	await _close(lobby)


## 전투 안 수업 · 아직 안 열린 수업 · 지금 할 수 있는 수업
func test_book_try() -> void:
	_newcomer()
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	check(guide.next_goal() == "build" and Guide.battles_left("build") == -1, "가이드북: 전투 안 수업은 전투에서 배운다")
	_learn_before("summon")
	Profile.data["stats"] = { "plays": 1 }
	check(Guide.battles_left("summon") == 1, "가이드북: 전투 몇 번 뒤에 열리는지 안다")
	guide.open_book()
	var leaf := guide.book.leaf as GuideBook.Lessons
	check(leaf.picked == "summon" and not leaf.try_button.visible, "가이드북: 아직 안 열린 수업에는 [해 보기] 가 없다")
	Profile.data["stats"] = { "plays": 2 }
	leaf.turn_to("summon")
	check(leaf.try_button.visible, "가이드북: 할 수 있는 수업에는 [해 보기]")
	leaf.try_button.pressed.emit()
	check(not guide.book.visible and guide.lesson == "summon" and guide.note.is_open() and not guide.note.rows.is_empty(), "가이드북: [해 보기] 를 누르면 그 수업을 편다")
	guide._finish()
	Profile.set_enhance_level("character", _hero(), 1)
	guide.start("enhance")
	check(not guide.note.rows.is_empty() and guide.note.begin_button.visible, "가이드북: 이미 할 줄 아는 수업도 [해 보기] 로 다시 데려다 준다")
	guide.note.ok_button.pressed.emit()
	check(not guide.note.is_open(), "가이드북: 다시 읽은 장은 도장 없이 접는다")
	await _close(lobby)


## 강화 장의 숫자 = 실제로 강화할 때 드는 값
func test_book_enhance() -> void:
	_newcomer()
	var leaf := preload("res://game/app/guide/book/leaf_enhance.gd").new()
	add_child(leaf)
	leaf.open(Vector2(1000, 700), true)
	check(leaf.cells.size() == Enhance.max_level() and leaf.picked(0) == 1, "강화 장: 단계마다 한 칸, 다음 단계를 먼저 보여 준다")
	for pool: String in leaf.POOLS:
		leaf.pool = pool
		var item := leaf._item()
		for level: int in Enhance.max_level():
			Profile.set_enhance_level(pool, item, level)
			check(leaf.price(level + 1) == Enhance.cost(pool, item), "강화 장: %s +%d 의 코인이 실제 값과 같다" % [pool, level + 1])
	leaf.queue_free()


## 상성 장: 순서와 화살표가 전투의 계산과 같다
func test_book_match() -> void:
	_newcomer()
	var Match := preload("res://game/app/guide/book/leaf_match.gd")
	var leaf := Match.new()
	add_child(leaf)
	leaf.open(Vector2(1000, 700), true)
	for chapter: int in Match.CHAPTERS.size():
		check(Match.foes(chapter).size() == [10, 10, 15][chapter], "상성 장: 챕터 %d 의 마물이 모두 있다" % (chapter + 1))
		for foe: Dictionary in Match.foes(chapter):
			check(FileAccess.file_exists("res://art/sprites/%s/frame_00.png.import" % leaf.Kit.FrostRoster.sprite(foe.stage, foe.role)) and not str(foe.name).contains("."), "상성 장: %s 의 그림과 이름" % foe.name)
	check(leaf.rows.size() == 5 and leaf.cells.size() == 10, "상성 장: 다섯 타워가 모두 나온다")
	check(Match.grade(1.4) == 2 and Match.grade(1.15) == 1 and Match.grade(1.0) == 0 and Match.grade(0.8) == -1 and Match.grade(0.5) == -2, "상성 장: 화살표 단계")
	leaf.queue_free()


## 이야기 카드의 약점을 누르면 그 판의 적을 편다
func test_book_doors() -> void:
	_newcomer()
	var lobby := await _open_lobby()
	var entry := lobby.entry
	for stage: String in [GameDB.stage_ids()[0], "forest_6", "pass_3", "isle_7", "isle_10"]:
		lobby._battle_page.stage_id = stage
		lobby._battle_page.elements_requested.emit("fire")
		var leaf := entry.guide.book.leaf as GuideBook.Match
		var foe: Dictionary = leaf.foes(leaf.chapter)[leaf.picked]
		var role := leaf.Kit.FrostRoster.featured_role(stage, str(GameDB.stages[stage].threat))
		check(foe.name == T.foe(stage, role), "가이드북: %s 의 약점을 누르면 %s" % [stage, foe.name])
	await _close(lobby)


## 표가 실제로 주는 곳을 재료 장이 빠뜨리지 않는다: 보상 표를 고치거나 더하면 여기서 걸린다
func test_book_sources() -> void:
	var Stuff := preload("res://game/app/guide/book/leaf_stuff.gd")
	var places := { "attendance": GameDB.attendance, "daily": GameDB.missions.values() + (GameDB.bal("missions.chests", []) as Array),
		"events": _flat(GameDB.event_missions) + _flat(GameDB.event_login), "ranking": GameDB.bal("ranking.rewards.tiers", []),
		"invite": [GameDB.bal("invite.invitee", {}), GameDB.bal("invite.inviter", {})] + (GameDB.bal("invite.milestones", []) as Array), "raid": [GameDB.bal("boss.clear_reward", {})] }
	for place: String in places:
		check(not (places[place] as Array).is_empty(), "재료 장: %s 의 보상 표를 읽었다" % place)
		for id: String in ["coins", "gems", "tickets", "claws", "scales"]:
			var gives := (places[place] as Array).any(func(row: Dictionary) -> bool: return str(row.get(id, "")) not in ["", "0", "0.0", "{}", "[]"])
			if gives and not (place == "invite" and id == "coins"):
				check(place in Stuff.ITEMS[id].from, "재료 장: %s 은(는) %s 에서도 얻는다" % [id, place])
			elif place in Stuff.ITEMS[id].from:
				check(gives, "재료 장: %s 이(가) 정말 %s 을(를) 준다" % [place, id])


func _flat(table: Variant) -> Array:
	var out: Array = []
	for rows: Variant in (table as Dictionary).values() if table is Dictionary else table as Array:
		if rows is Array:
			out.append_array(rows as Array)
		else:
			out.append(rows)
	return out


## 보급 카드 장 = 전투의 카드 모두, 뽑기 장 = 뽑기 화면과 같은 확률 · 확정
func test_book_cards_and_pull() -> void:
	_newcomer()
	for broad: bool in [true, false]:
		var cards := preload("res://game/app/guide/book/leaf_cards.gd").new()
		add_child(cards)
		cards.open(Vector2(1000 if broad else 590, 700), broad)
		check(cards.cells.map(func(cell: Control) -> String: return str(cell.get_meta("id"))) == GameDB.upgrades.map(func(card: Dictionary) -> String: return str(card.id)), "보급 카드 장: 전투에 나오는 %d장이 모두 있다" % GameDB.upgrades.size())
		check(cards.CARD_ART == HudUpgradeSheet.CARD_ART and cards.TOWER_ART == HudKit.TOWER_ICON and cards.RUNE_TONE == HudUpgradeSheet.RUNE_CARD_COLOR and cards.ALL_TONE == HudKit.GOLD_COLOR
				and GameDB.upgrades.all(func(card: Dictionary) -> bool: return ResourceLoader.exists(cards.CARD_ART % str(card.id))), "보급 카드 장: 그림과 색이 전투의 카드 창과 같다")
		cards.queue_free()
		var pull := preload("res://game/app/guide/book/leaf_pull.gd").new()
		add_child(pull)
		pull.open(Vector2(1000 if broad else 590, 700), broad)
		for pool: String in Gacha.POOLS:
			pull.pool = pool
			pull.rebuild()
			var whole := 0.0
			for grade: String in pull.bands:
				whole += pull.bands[grade]
				check(is_equal_approx(pull.bands[grade], float(Gacha.rarity_rates(pool)[grade])), "뽑기 장: %s · %s 의 확률이 뽑기 화면과 같다" % [pool, grade])
			check(is_equal_approx(whole, 100.0), "뽑기 장: %s 확률의 합 = 100%% (%.3f)" % [pool, whole])
		pull.queue_free()


## 재료 장: 얻는 길과 쓰는 곳이 모두 실제로 가는 곳을 가리킨다
func test_book_ways() -> void:
	_newcomer()
	_open_all()
	var Stuff := preload("res://game/app/guide/book/leaf_stuff.gd")
	for id: String in Stuff.ITEMS:
		for side: String in ["from", "to"]:
			for road: String in Stuff.ITEMS[id][side]:
				check(Stuff.ROADS.has(road) and T.has("guidebook.way.%s" % road) and not Stuff._note(road).contains("%d"), "재료 장: %s · %s" % [id, road])
				var where := str(Stuff.ROADS[road][1])
				check(not where.begins_with("guide:") or GuideBook.CHAPTERS.has(where.trim_prefix("guide:")), "재료 장: %s 가 가리키는 장" % road)
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	for pair: Array in [["character", "character"], ["weapon", "weapon"], ["tower", "tower"], ["battle", Lobby.HOME_TAB], ["pull:part", "gacha"], ["gems", "gacha"]]:
		guide.open_book("stuff")
		guide.travel(str(pair[0]))
		check(not guide.book.visible and lobby.current_tab() == str(pair[1]), "가이드북: [가기] %s" % pair[0])
	for pair: Array in [["attendance", lobby._attendance], ["daily", lobby._daily], ["mail", lobby._mail], ["ranking", lobby._ranking], ["raid", lobby._boss]]:
		guide.open_book("daily")
		guide.travel(str(pair[0]))
		check((pair[1] as Control).visible, "가이드북: [가기] %s 창" % pair[0])
		(pair[1] as Control).hide()
	await _close(lobby)


## 안내 종이의 크기는 글의 길이와 상관없다: 네 언어의 모든 글을 넣어도 종류마다 한 가지 크기이고, 글은 그 자리에 다 들어간다
func test_note_size() -> void:
	_newcomer()
	var view := SubViewport.new()
	view.size = Vector2i(720, 1280)
	add_child(view)
	for code: String in GameDB.locales():
		Profile.set_setting("language", code)
		var note := GuideNote.new()
		view.add_child(note)
		var says := {}
		for id: String in Guide.order():
			says["card " + id] = func() -> void: note.card(id, ["a", "b"])
			says["read " + id] = func() -> void: note.card(id, [])
			says["praise " + id] = func() -> void: note.praise(id)
		for step: String in ["mail", "enhance", "pull_character", "pull_weapon", "pull_part", "equip", "pair", "sets", "craft", "go_character", "go_weapon", "go_tower", "go_gacha", "start"]:
			says["coach " + step] = func() -> void: note.coach("craft", [T.t("guide.step." + step), T.t("guide.step.pair")], 0, T.t("guide.say." + step), note)
		for room: String in RoomTour.rooms():
			var spots: Array = RoomTour.rooms()[room]
			for i: int in spots.size():
				says["tour %s %d" % [room, i]] = func() -> void:
					note.tour(room, spots.map(func(spot: String) -> String: return T.t("guide.room.%s.%s" % [room, spot])), i, RoomTour.words(room, spots[i], "mage"), note)
		var sizes := {}
		var spilt := []
		for face: String in says:
			(says[face] as Callable).call()
			for i: int in 2:
				await get_tree().process_frame
			(sizes.get_or_add(face.get_slice(" ", 0), {}) as Dictionary)[Vector2i(note._paper.size)] = face
			if note.words.get_line_count() > note.words.get_visible_line_count():
				spilt.append(face)
		check(sizes.values().all(func(of: Dictionary) -> bool: return of.size() == 1), "안내 종이 %s: 글이 길어도 짧아도 크기가 같다 %s" % [code, sizes])
		check(spilt.is_empty(), "안내 종이 %s: 글이 자리에 다 들어간다 %s" % [code, spilt])
		note.queue_free()
	Profile.set_setting("language", "ko")
	view.queue_free()


## 방 둘러보기: 다섯 방 모두 적어 둔 곳이 진짜 화면에 있고, 종이가 비춘 곳을 가리지 않는다 (세로 · 가로 · 4:3)
func test_room_spots() -> void:
	_newcomer()
	Profile.data["stats"] = { "plays": 3 }
	var view := SubViewport.new()
	add_child(view)
	for shape: Vector2i in [Vector2i(720, 1280), Vector2i(2354, 1280), Vector2i(1706, 1280)]:
		view.size = shape
		var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
		lobby.enter({})
		view.add_child(lobby)
		for i: int in 4:
			await get_tree().process_frame
		var tour := lobby.entry.guide.rooms
		var note := lobby.entry.guide.note
		for id: String in RoomTour.rooms():
			tour.visit(id)
			for i: int in 4:
				await get_tree().process_frame
			tour._process(RoomTour.SETTLE_SEC)
			check(tour._spots == RoomTour.rooms()[id], "둘러보기 %s: %s 의 비출 곳이 모두 보인다 %s" % [shape, id, tour._spots])
			check(id != "tower" or lobby._tower_page.leaf == null or lobby._tower_page.leaf.draft.quiet, "둘러보기 %s: 타워 방의 시험 전투는 쉰다" % shape)
			var papers := {}
			for spot: String in tour._spots.duplicate():
				for i: int in 3:
					await get_tree().process_frame
				tour.follow()
				note._process(1.0)
				var lit := tour.get_global_rect()
				papers[Vector2i(note._paper.size)] = spot
				var hidden := note.paper_rect().intersection(lit).get_area() / maxf(1.0, lit.get_area())
				check(note.kind == GuideNote.Kind.TOUR and note.is_open() and lit.has_area() and hidden < 0.2, "둘러보기 %s: %s 의 %s 을(를) 비추고 가리지 않는다 (%d%%)" % [shape, id, spot, roundi(hidden * 100.0)])
				check(id != "character" or (spot == "element") == RoomTour._has_medal(lobby._character_page.viewing()), "둘러보기: 속성을 말할 때는 속성 스킬이 있는 용사가 펼쳐져 있다 (%s)" % spot)
				check(T.has("guide.room.%s.%s" % [id, spot]) and T.has("guide.room.%s.%s.say" % [id, spot]), "둘러보기: %s 의 %s 글" % [id, spot])
				note.ok_button.pressed.emit()
			check(papers.size() == 1, "둘러보기 %s: %s 을(를) 넘기는 동안 종이 크기가 그대로 %s" % [shape, id, papers])
			check(tour.room == "" and not note.is_open() and Guide.room_seen(id), "둘러보기: %s 을(를) 다 보면 조용히 끝난다" % id)
			check(id != "character" or lobby._character_page.viewing() == _hero() and lobby._character_page._info._stats.visible, "둘러보기 %s: 보기로 펼친 용사를 되돌려 놓는다" % shape)
		await _close(lobby)
	view.queue_free()


## 처음 들어선 방에서만, 수업과 겹치지 않게 한 번. 도중에 나가면 다음에 다시, 건너뛰면 그만
func test_room_first_visit() -> void:
	_newcomer()
	Profile.data["stats"] = { "plays": 1 }
	for id: String in Guide.order():
		Guide.learn(id)
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	var tour := guide.rooms
	lobby.select_tab("character", false)
	check(not tour.enter(true) and not tour.enter(false), "둘러보기: 수업 중에 들어선 방은 그때 끼어들지 않는다")
	lobby.select_tab("weapon", false)
	check(tour.enter(false) and tour.room == "weapon", "둘러보기: 처음 들어선 방에서 시작한다")
	await get_tree().process_frame
	tour._process(RoomTour.SETTLE_SEC)
	lobby.select_tab("character", false)
	tour.look()
	check(tour.room == "" and not Guide.room_seen("weapon") and tour.enter(false), "둘러보기: 도중에 다른 방으로 가면 접고, 지난번에 지나친 방은 다시 들어올 때 한다")
	await get_tree().process_frame
	tour._process(RoomTour.SETTLE_SEC)
	guide.note.put_off.emit()
	check(tour.room == "" and Guide.room_seen("character"), "둘러보기: [건너뛰기] 면 다시 저절로 나오지 않는다")
	lobby.select_tab("weapon", false)
	check(tour.enter(false), "둘러보기: 다 못 본 방은 다시 들어서면 처음부터")
	check(guide.close_book() and tour.room == "", "둘러보기: 뒤로 가기로 닫힌다")
	lobby.select_tab("character", false)
	check(not tour.enter(false), "둘러보기: 본 방은 다시 말하지 않는다")
	Guide.learn(LobbyGuide.GRADUATE)
	lobby.select_tab("tower", false)
	check(not tour.enter(false), "둘러보기: 수료한 사람에게는 저절로 말하지 않는다")
	guide.open_book("lessons")
	var leaf := guide.book.leaf as GuideBook.Lessons
	check(leaf.doors.keys() == RoomTour.rooms().keys(), "둘러보기: 가이드북에 다섯 방의 문이 있다")
	(leaf.doors["tower"] as Button).pressed.emit()
	check(not guide.reading() and tour.room == "tower" and lobby.current_tab() == "tower", "둘러보기: 가이드북에서 누르면 그 방에서 다시 시작한다")
	await _close(lobby)


func test_graduation() -> void:
	_newcomer()
	_learn_before("stars")
	Profile.data["stats"] = { "plays": 6 }
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	guide.look()
	guide.note.ok_button.pressed.emit()
	check(guide.note.kind == GuideNote.Kind.PRAISE and guide.note.words.text.contains(Guide.keep(T.t("guide.all_done"))), "수료: 마지막 장의 도장")
	guide._process(float(GameDB.bal("guide.praise_sec", 0.0)) + 0.1)
	guide.look()
	check(guide.lesson == LobbyGuide.GRADUATE and guide.note.scene.scene == "graduate" and guide.note._title.text == T.t("guide.graduate.title"), "수료: 이어서 수료 장면")
	guide.note.ok_button.pressed.emit()
	guide._taught = false
	guide.look()
	check(guide.lesson == "" and not guide.note.is_open(), "수료: 한 번만")
	await _close(lobby)


## 안내하는 친구: 미아, 미아로 놀고 있으면 리오
func test_mentor() -> void:
	_newcomer()
	check(Guide.mentor() == "mage" and Guide.mentor_name() == T.t("class.mage.hero"), "친구: 미아가 안내한다")
	Profile.select_class("mage")
	check(Guide.mentor() == "swordsman", "친구: 미아로 놀고 있으면 다음 친구가 맡는다")


## 졌을 때의 조언: 그 판에서 있었던 일을 보고 하나만, 같은 말을 되풀이하지 않는다
func test_defeat_coach() -> void:
	_newcomer()
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman", "stage_id": GameDB.stage_ids()[0] })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	battle.set_process(false)
	battle._wallet.add(500)
	var said: Array[String] = []
	for turn: int in 4:
		var advice := DefeatCoach.read(battle)
		said.append(advice.id)
		check(LessonScene.SCENES.has(DefeatCoach.SCENES[advice.id]) and not T.t("guide.coach." + str(advice.id), advice.args).contains("%"), "조언: %s 에 그림과 글이 있다" % advice.id)
	check(said == ["gold", "few", "special", "cards"], "조언: 남긴 골드 → 적은 타워 → 특별 타워 순으로 한 번씩 %s" % str(said))
	Guide.start_over()
	battle._wallet.gold = 0
	battle.elapsed = battle.duration - 12.0
	battle._players[0].downed = true
	said.clear()
	var last := {}
	for turn: int in 4:
		last = DefeatCoach.read(battle)
		said.append(last.id)
	check(said.has("hunted") and said.has("close") and not said.has("gold"), "조언: 쓰러졌으면 피하는 법, 아깝게 졌으면 남은 시간 %s" % str(said))
	battle._hud.result.show(false, "", { "stage": GameDB.stage_ids()[0], "survived_sec": 200.0, "kills": 30, "gold_earned": 120, "advice": { "id": "gold", "args": [140] } })
	await pass_time(0.6)
	var rows := battle._hud.find_children("DefeatCoach", "", true, false)
	var line: Control = rows[0] if rows.size() == 1 else null
	var spot := line.get_global_rect() if line != null else Rect2()
	var window := battle._hud.modal.frame.get_global_rect()
	check(line != null and line.is_visible_in_tree() and window.encloses(spot), "조언: 결과 창 안에 한 줄 (%d개, 창 %s, 줄 %s)" % [rows.size(), window, spot])
	await _close(battle)


## 모든 장면이 처음부터 끝까지 오류 없이 그려지고, 쓰는 글이 모두 있다
func test_pictures_and_words() -> void:
	_newcomer()
	var scene := LessonScene.new()
	add_child(scene)
	var tips: Array = (GameDB.bal("guide.battle", []) as Array) + (GameDB.bal("guide.moments", []) as Array)
	var named: Array = Guide.order() + (GameDB.bal("guide.moments", []) as Array) + ["graduate"]
	for id: String in named:
		check(LessonScene.SCENES.has(id) and scene.has_method("_play_" + id), "그림: %s" % id)
		scene.play(id)
		for part: int in 6:
			scene.clock = float(LessonScene.SCENES[id]) * part / 6.0
			scene.queue_redraw()
			await get_tree().process_frame
		check(scene._held.values().all(func(tex: Variant) -> bool: return tex != null), "그림: %s 에 빠진 파일이 없다" % id)
	check(scene._held.values().has(HeroLook.portrait(Profile.selected_class())), "그림: 그리는 동안 받은 그림을 붙들어 둔다 (놓으면 흰 네모)")
	for id: String in tips:
		check(T.t("guide.tip." + id) != "guide.tip." + id, "글: 전투 한 줄 %s" % id)
	for id: String in GameDB.bal("guide.after_plays", {}):
		check(T.t("guide.%s.done" % id) != "guide.%s.done" % id, "글: 도장 %s" % id)
	await _close(scene)


## 전투 안: 수업은 번호 순서대로, 도움말은 겪은 그때 한 번, 사이를 띄우고, 한 판에 정해진 수까지
func test_battle_tips() -> void:
	_newcomer()
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman", "stage_id": GameDB.stage_ids()[0] })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	check(BattleTips.due(battle) and battle._hud.find_children("*", "BattleTips", true, false).is_empty(), "전투 도움말: 테스트 실행에서는 저절로 뜨지 않는다")
	var first := FirstSteps.show_on(battle)
	var tips := BattleTips.show_on(battle, first)
	first.set_process(false)
	for wait: int in 240:
		if not tips._coming.is_empty():
			await get_tree().process_frame
	check(tips._coming.is_empty() and LessonScene.BATTLE_ART.all(func(path: String) -> bool: return tips._scene._held.get(path) != null), "전투 도움말: 쓸 그림을 싸우기 전에 뒤에서 읽어 둔다")
	tips.set_process(false)
	Events.player_hurt.emit(battle._players[0], 1.0, Vector3.ZERO)
	tips._process(0.1)
	check(tips.tip == "", "전투 도움말: 첫 판 안내가 끝날 때까지 기다린다")
	check(first._tag.text == T.t("guide.book.fight.title"), "첫 판 안내: 배울 것의 이름만 보인다")
	first._go(FirstSteps.Step.BUILD)
	first._say()
	check(Guide.learned("fight") and first._tag.text == T.t("guide.book.build.title"), "첫 판 안내: 타워 짓기는 둘째 수업")
	first._go(FirstSteps.Step.GUARD)
	check(Guide.learned("build"), "첫 판 안내: 지으면 둘째 수업을 마친다")
	first.queue_free()
	tips._process(0.1)
	check(tips.tip == "hunted" and tips._scene.scene == "hunted" and tips._tag.text == T.t("guide.tip"), "전투 도움말: 처음 맞았을 때 그림과 한 줄")
	await get_tree().process_frame
	check(not get_tree().paused and not tips.band_rect().intersects(battle._hud.build_bar.tray.get_global_rect()), "전투 도움말: 전투를 멈추지 않고 단추를 가리지 않는다")
	tips._process(float(GameDB.bal("guide.tip_sec", 0.0)))
	check(tips.tip == "" and not tips._band.visible, "전투 도움말: 스스로 사라진다")
	var gap := float(GameDB.bal("guide.battle_gap_sec", 0.0))
	Events.boss_spawned.emit("golem")
	tips._process(0.1)
	check(tips.tip == "", "전투 도움말: 잇달아 나오지 않는다")
	for turn: int in BattleTips.BUILT:
		Events.tower_built.emit("arrow", turn)
	tips._process(gap)
	check(tips.tip == "", "전투 수업: 보급 카드(3)를 배우기 전에 타워 고르기(4)로 건너뛰지 않는다")
	battle._hud.upgrade_chosen.emit({})
	Events.boss_spawned.emit("golem")
	tips._process(0.1)
	check(tips.tip == "supply" and tips._tag.text == T.t("guide.book.supply.title"), "전투 수업: 도움말보다 수업이 먼저")
	tips._process(float(GameDB.bal("guide.tip_sec", 0.0)))
	tips._process(gap + 0.1)
	check(tips.tip == "mix" and tips.told == 1, "전투 수업: 이어서 넷째 수업")
	tips._close()
	tips._rest = 0.0
	tips.told = int(GameDB.bal("guide.moments_max", 0))
	Events.boss_spawned.emit("golem")
	tips._process(0.1)
	check(tips.tip == "", "전투 도움말: 한 판에 정해진 수까지만")
	(Profile.data["story"] as Dictionary)["stars"] = { str(GameDB.bal("guide.battle_until", "")): 1 }
	check(BattleTips.due(battle) and not BattleTips._wanted("gate", battle) and BattleTips._wanted("boss", battle) and BattleTips._wanted("finish", battle),
			"전투 도움말: 익숙해진 사람에게는 새로 만나는 보스 이야기만 남는다")
	for last: String in ["forest_7", "forest_10"]:
		(Profile.data["story"] as Dictionary)["stars"][last] = 1
	check(not BattleTips.due(battle), "전투 도움말: 보스까지 깨 본 사람에게는 안 나온다")
	await _close(battle)


## 화면의 그 자리를 진짜로 누른다 (위에 무엇이 덮여 있으면 그것이 눌린다)
func _press_at(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	get_viewport().push_input(move, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.position = at
		tap.global_position = at
		tap.pressed = down
		get_viewport().push_input(tap, true)
		await get_tree().process_frame


## 공책이 시키는 곳만 누르는 새 사용자가 로비 수업을 끝까지 마친다: 전투 한 판에 한 장, 비춘 곳은 정말로 눌리고, 어디에서도 막히지 않는다
func test_whole_path_by_clicking() -> void:
	_newcomer()
	Profile.data["mail"] = { "items": [], "next_id": 1, "welcomed": false }
	Profile.ensure_welcome_mail()
	for id: String in ["fight", "build", "supply", "mix"]:
		Guide.learn(id)
	var path: Array[String] = []
	for played: int in range(1, 7):
		Profile.data["stats"] = { "plays": played }
		var lobby := await _open_lobby()
		var guide := lobby.entry.guide
		var note := guide.note
		guide._calm = LOOK
		var taught := ""
		var clicks := 0
		for turn: int in 60:
			guide._process(LobbyGuide.LOOK_SEC)
			guide._calm = LOOK
			await get_tree().process_frame
			await get_tree().process_frame
			if lobby._mail.visible:
				await pass_time(0.5)
				await _press_at((lobby._mail.buttons.values()[0] as Button).get_global_rect().get_center())
				check(Profile.mail_unclaimed() == 0, "따라 누르기: 우편 선물을 받았다")
				lobby._mail.hide()
			elif LobbyGuide.EnhanceRite.on_stage > 0:
				check(not note.is_open() or note.kind == GuideNote.Kind.COACH, "따라 누르기: 강화 의식 위에 쪽지를 새로 펴지 않는다")
				_end_rite(lobby)
			elif lobby._gacha_page.reveal.visible:
				lobby._gacha_page.reveal.skip()
				lobby._gacha_page.reveal.close()
			elif note.is_open() and note.kind == GuideNote.Kind.PRAISE:
				taught = guide.lesson
				break
			elif note.is_open():
				var spot := (note.begin_button if note.begin_button.visible else note.ok_button) if note.kind == GuideNote.Kind.CARD else note.target
				await _press_at(spot.get_global_rect().get_center())
				clicks += 1
		check(taught != "" and clicks <= 9, "따라 누르기: %d판 뒤 '%s' 를 %d번 만에 마친다" % [played, taught, clicks])
		path.append(taught)
		await _close(lobby)
	check(path == ["enhance", "summon", "weapon", "resonance", "craft", "stars"], "따라 누르기: 순서대로 끝까지 %s" % str(path))
	check(Profile.enhance_level("character", _hero()) == 1 and (Profile.weapon_of(_hero()) != "" or LobbyGuide._best_weapon() == "") and Guide.order().all(func(id: String) -> bool: return Guide.learned(id)),
			"따라 누르기: 정말로 강화하고 무기를 들었다 (강화 %d · 든 무기 '%s' · 가진 무기 %s)" % [Profile.enhance_level("character", _hero()), Profile.weapon_of(_hero()), GameDB.weapons.keys().filter(func(id: String) -> bool: return Profile.owned("weapon", id) > 0)])
