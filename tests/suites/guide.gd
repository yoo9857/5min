## 수련원 공책: 로비에서 하나씩 가르치기 · 전투 도움말 한 줄 · 공책 창 (docs/ONBOARDING.md)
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
	check(calm.entry.guide.book.page == 4 and calm.entry.guide.book.try_button.visible, "공책 창: 미룬 수업은 공책에 남아 있다")
	calm.entry.guide.book.try_button.pressed.emit()
	check(calm.entry.guide.lesson == "enhance" and calm.entry.guide.note.kind == GuideNote.Kind.CARD, "공책 창: 누르면 이어서 한다")
	await _close(calm)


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


func test_book() -> void:
	_newcomer()
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	lobby._settings.book_requested.emit()
	var book := guide.book
	check(book.visible and book.marks.size() == 10 and book.page == 0 and not guide.calm(), "공책 창: 설정에서 열리고 첫 장부터")
	for id: String in Guide.order():
		check(book.scene.scene == id and book._title.text.begins_with("%d. " % Guide.number(id)) and not book._body.text.begins_with("guide."), "공책 창: %d장 %s" % [Guide.number(id), id])
		book.next_button.pressed.emit()
	check(book.page == 9 and book.next_button.disabled, "공책 창: 마지막 장에서 멈춘다")
	_learn_before("enhance")
	book.open()
	check(book.page == 4 and book.marks[0].text == "✓" and book.marks[4].text == "5", "공책 창: 배운 장에 표시하고 다음에 배울 장을 편다")
	book.again_button.pressed.emit()
	check(not Guide.learned("fight") and book.page == 0, "공책 창: 처음부터 다시")
	lobby.go_back()
	check(not book.visible and lobby.current_tab() == Lobby.HOME_TAB, "공책 창: 뒤로 가기로 닫힌다")
	await _close(lobby)


## 공책 창: 전투 안 수업 · 아직 안 열린 수업 · 지금 할 수 있는 수업
func test_book_try() -> void:
	_newcomer()
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	check(guide.next_goal() == "build" and Guide.battles_left("build") == -1, "공책 창: 전투 안 수업은 전투에서 배운다")
	_learn_before("summon")
	Profile.data["stats"] = { "plays": 1 }
	check(Guide.battles_left("summon") == 1, "공책 창: 전투 몇 번 뒤에 열리는지 안다")
	guide.open_book()
	check(guide.book != null and guide.book.visible and guide.book.page == 5 and not guide.book.try_button.visible, "공책 창: 다음에 배울 장이 펴지고, 아직 안 열렸으면 [해 보기] 가 없다")
	Profile.data["stats"] = { "plays": 2 }
	guide.book.turn_to(5)
	check(guide.book.try_button.visible, "공책 창: 할 수 있는 수업에는 [해 보기]")
	guide.book.try_button.pressed.emit()
	check(not guide.book.visible and guide.lesson == "summon" and guide.note.is_open() and not guide.note.rows.is_empty(), "공책 창: [해 보기] 를 누르면 그 수업을 편다")
	guide._finish()
	Profile.set_enhance_level("character", _hero(), 1)
	guide.start("enhance")
	check(guide.note.rows.is_empty() and guide.note.ok_button.visible, "공책 창: 이미 할 줄 아는 수업은 읽기만 한다")
	guide.note.ok_button.pressed.emit()
	check(not guide.note.is_open(), "공책 창: 다시 읽은 장은 도장 없이 접는다")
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
	check(Profile.enhance_level("character", _hero()) == 1 and Profile.weapon_of(_hero()) != "" and Guide.order().all(func(id: String) -> bool: return Guide.learned(id)),
			"따라 누르기: 정말로 강화하고 무기를 들었다")
