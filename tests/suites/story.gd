## 이야기 탭과 스테이지
extends "res://tests/suite.gd"


## 이야기: 스테이지는 앞에서부터 열리고, 깨면 별 · 첫 클리어 보상 · 다음 스테이지, 별을 모으면 상자. 로비 지도는 깬 스테이지의 연출을 보여 준다
func test_story() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["story"] = { "stars": {}, "stage": "" }
	Profile.data["paid"] = []
	var ids := GameDB.stage_ids()
	check(ids.size() >= 5 and GameDB.stage_code(ids[0]) == "1-1" and GameDB.next_stage(ids[0]) == ids[1] and GameDB.next_stage(ids.back()) == "",
			"이야기 데이터: 스테이지 %d개가 챕터 · 순서대로 (첫 번호 %s)" % [ids.size(), GameDB.stage_code(ids[0])])
	check(Profile.current_stage() == ids[0] and Profile.stage_open(ids[0]) and not Profile.stage_open(ids[1]) and not Profile.select_stage(ids[1]),
			"이야기 진행: 처음에는 첫 스테이지만 열려 있고 닫힌 스테이지는 고를 수 없음")
	var coins := Profile.currency("coins")
	var lost := Profile.record_stage(ids[0], false, 3)
	check(int(lost["stars"]) == 0 and Profile.stage_stars(ids[0]) == 0 and Profile.currency("coins") == coins, "이야기 진행: 지면 별도 보상도 없음")
	var won := Profile.record_stage(ids[0], true, 2)
	var reward := int(GameDB.stages[ids[0]]["reward"])
	check(bool(won["first_clear"]) and int(won["reward"]) == reward and Profile.currency("coins") == coins + reward and won["next"] == ids[1]
			and Profile.stage_open(ids[1]) and Profile.current_stage() == ids[1], "이야기 진행: 처음 깨면 보상 코인 + 다음 스테이지가 열리고 거기로 넘어감")
	var again := Profile.record_stage(ids[0], true, 1)
	check(not bool(again["first_clear"]) and int(again["reward"]) == 0 and Profile.stage_stars(ids[0]) == 2 and Profile.currency("coins") == coins + reward,
			"이야기 진행: 다시 깨면 보상은 없고 별은 낮아지지 않음")
	check(Battle.stars_for(0.2) == 1 and Battle.stars_for(0.6) == 2 and Battle.stars_for(1.0) == 3, "이야기 별: 마법진 체력이 많이 남을수록 별 1 → 3")
	check(BattlePage.threat_pips(1.0) == 1 and BattlePage.threat_pips(BattlePage.PIP_FULL_HP) == BattlePage.PIPS and BattlePage.threat_pips(1.6) > 1, "이야기 화면: 체력 배수가 클수록 위협 칸이 많음")
	var chapter := str(GameDB.stages[ids[0]]["chapter"])
	check(Profile.claim_chest(chapter, 0) == 0, "별 상자: 별이 모자라면 못 받음")
	for id: String in GameDB.stage_ids(chapter):
		Profile.record_stage(id, true, 3)
	var chest_coins := Profile.claim_chest(chapter, 0)
	check(chest_coins > 0 and Profile.claim_chest(chapter, 0) == 0 and Profile.chest_claimed(chapter, 0), "별 상자: 별을 모으면 한 번만 받음 (+%d)" % chest_coins)
	Profile.data["story"] = { "stars": {}, "stage": "" }
	Profile.record_stage(ids[0], true, 3)
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "cleared": ids[0] })
	add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	var page: BattlePage = lobby._battle_page
	var world: StageMap = page.stage_map
	check(page.stage_id == ids[1] and page.start_button.text.contains(GameDB.stage_code(ids[1])) and world.is_celebrating(),
			"이야기 화면: 깨고 돌아오면 다음 스테이지가 골라지고 지도 연출이 시작됨")
	check(world.state_of(ids[0]) == "open" and world.shown_stars(ids[0]) == 0 and world.state_of(ids[1]) == "locked",
			"지도 연출: 도장이 찍히기 전에는 아직 안 깬 모습, 다음 마디는 잠긴 모습")
	world._process(world._phase_end(1) - 0.01)
	check(world.state_of(ids[0]) == "clear" and world.shown_stars(ids[0]) >= 2 and world.state_of(ids[1]) == "locked", "지도 연출: 도장 뒤에 별이 차례로 뜸")
	world._process(world._phase_end(4))
	check(not world.is_celebrating() and world.state_of(ids[1]) == "open" and world.shown_stars(ids[0]) == 3, "지도 연출: 끝나면 다음 마디가 열린 모습")
	page.select_stage(ids[0])
	check(page.stage_id == ids[0] and Profile.current_stage() == ids[0], "이야기 화면: 깬 스테이지를 다시 고르면 그 스테이지로 출전")
	page._step_chapter(1)
	check(page.start_button.disabled and not world.chapter_open, "이야기 화면: 닫힌 챕터는 예고만 (출전 못 함)")
	lobby.queue_free()
	var spawner := WaveSpawner.new()
	add_child(spawner)
	spawner.setup([{ "start": 0.0, "end": 100.0, "monster": "slime", "interval": 2.0, "count": 1, "gate": "north" }], {}, GameDB.map_layout, 10, 0.0, 300.0, {})
	spawner.set_stage(2.0, 2.0)
	check(spawner.spawn_health("goblin", 0.0) == 2.0, "전장: 이야기 규칙 미지정 시 원래 배수")
	spawner.set_stage(2.0, 2.0, GameDB.bal("story_pressure", {}))
	var wave := { "start": 60.0, "end": 120.0, "interval": 4.0, "ramp": 0.5 }
	check(is_equal_approx(spawner.interval_at(wave, 60.0), 4.0) and is_equal_approx(spawner.interval_at(wave, 120.0), 2.0)
			and spawner.interval_at(wave, 90.0) < 4.0 and spawner.interval_at(wave, 90.0) > 2.0, "전장: ramp 줄은 절반 빠르기로 시작해 적힌 간격까지 점점 몰려온다")
	check(is_equal_approx(spawner.interval_at({ "start": 60.0, "end": 120.0, "interval": 4.0 }, 60.0), 2.0), "전장: ramp 가 없으면 처음부터 적힌 간격")
	check(spawner.spawn_health("slime", 0.0) > 1.0 and spawner.spawn_health("goblin", 0.0) < spawner.spawn_health("goblin", 90.0)
			and spawner.spawn_health("goblin", 150.0) == 2.0 and spawner.spawn_health("orc_elite", 90.0) == 2.0
			and spawner.spawn_health("golem_boss", 240.0) == 2.0, "전장: 일반병은 점진 강화, 정예와 골렘은 원래 체력 유지")
	spawner.update(0.0)
	check(is_equal_approx(float(spawner._entries[0]["_next"]), 1.0) and is_equal_approx(spawner._hp_mul, 2.0), "스테이지 난이도: 등장 빠르기 2배면 다음 등장까지 절반")
	spawner.queue_free()
	Profile.data = saved
	Profile.save_now()
	await get_tree().process_frame


## 이야기 화면 배치: 언어 · 스테이지 · 줄거리 보기 · 챕터를 바꿔도 지도 · 카드 · 출전 단추 자리가 움직이지 않고, 글은 칸 안에 들어간다
func test_story_layout_stable() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["story"] = { "stars": {}, "stage": "" }
	for id: String in GameDB.stage_ids():
		Profile.record_stage(id, true, 2)
	var seen: Dictionary = {}
	var moved := PackedStringArray()
	var cramped := PackedStringArray()
	for code: String in GameDB.locales():
		Profile.set_setting("language", code)
		var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
		add_child(lobby)
		await get_tree().process_frame
		await get_tree().process_frame
		var page: BattlePage = lobby._battle_page
		var steps: Array[Callable] = []
		for chapter: String in GameDB.chapter_ids():
			steps.append(page.show_chapter.bind(chapter))
			for id: String in GameDB.stage_ids(chapter):
				steps.append(page.select_stage.bind(id))
			if not GameDB.stage_ids(chapter).is_empty():
				steps.append(func() -> void: page._story_button.pressed.emit())
		steps.append(page.show_chapter.bind("forest"))
		for i: int in steps.size():
			steps[i].call()
			for frame: int in 3:
				await get_tree().process_frame
				var rects := { "지도": page.stage_map.scroll.get_global_rect(), "시나리오 카드": page._card.get_global_rect(),
						"출전 단추": page.start_button.get_global_rect(), "별 막대": page._track.get_global_rect(), "머리": page._head_box.get_global_rect() }
				for part: String in rects:
					if not seen.has(part):
						seen[part] = rects[part]
					elif not (seen[part] as Rect2).is_equal_approx(rects[part]):
						moved.append("%s[%s #%d] %s → %s" % [part, code, i, str(seen[part]), str(rects[part])])
			var need := BattlePage.text_need(page._stage_text, true)
			var title_w := BattlePage.text_need(page._title, false)
			if need > page._text_box.size.y + 0.5 or title_w > page._title_room() + 0.5:
				cramped.append("%s #%d (글 %.0f / 칸 %.0f, 제목 %.0f / %.0f)" % [code, i, need, page._text_box.size.y, title_w, page._title_room()])
		## 지도 양옆의 단추가 짧은 화면에서 출전을 하단 탭 뒤로 밀어내지 않는다.
		for height: int in [960, 1080, 1280, 1560]:
			lobby.size = Vector2(720, height)
			for frame: int in 3:
				await get_tree().process_frame
			var host := lobby._page_host.get_global_rect()
			var inside := host.encloses(page.start_button.get_global_rect())
			var occupied := [page.stage_map.scroll.get_global_rect(), page._card.get_global_rect(), page._track.get_global_rect()]
			for id: String in BattlePage.SIDE_LEFT + BattlePage.SIDE_RIGHT:
				var b: Button = page.side_buttons[id]
				var hit := b.get_global_rect()
				inside = inside and host.encloses(hit) and hit.size.y >= 72 and b.accessibility_name == T.t("side." + id)
				for other: Rect2 in occupied:
					inside = inside and not hit.intersects(other)
				occupied.append(hit)
			check(inside, "이야기 화면 %s 720×%d: 바로 가기 8개와 출전 단추가 겹치거나 잘리지 않음" % [code, height])
		lobby.queue_free()
		await get_tree().process_frame
	check(moved.is_empty(), "이야기 화면 배치: 언어 · 스테이지 · 줄거리 · 챕터를 바꿔도 자리가 그대로 %s" % str(moved.slice(0, 3)))
	check(cramped.is_empty(), "이야기 화면 배치: 줄거리 글 · 챕터 이름이 칸 안에 들어감 %s" % str(cramped.slice(0, 3)))
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()
	await get_tree().process_frame


func test_story_chapters() -> void:
	await preload("res://tests/story_chapter_checks.gd").new().run(check, self)


func test_tales() -> void:
	await preload("res://tests/tale_checks.gd").new().run(check, self)
