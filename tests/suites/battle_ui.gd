## 전투 화면: 켜지기 · 일시정지와 HUD · 배속 · 스킬 단추 · 손맛
extends "res://tests/suite.gd"


func test_battle_scene_boots() -> void:
	var scene: PackedScene = load("res://scenes/battle.tscn")
	var battle := scene.instantiate()
	add_child(battle)
	await get_tree().process_frame
	battle._start_battle("swordsman")
	for i: int in 30:
		battle._process(1.0)   # 30초 빨리 감기
		await get_tree().physics_frame
	check(battle.state != battle.State.CLASS_SELECT, "전투 시작됨")
	check(battle._spawner.alive_count() > 0, "몬스터 생성됨")
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


func test_pause_and_hud() -> void:
	var battle: Node = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	add_child(battle)
	await get_tree().process_frame
	battle._start_battle("swordsman")
	var hud: Hud = battle._hud
	hud.header.pause_button.pressed.emit()
	check(battle.state == battle.State.PAUSED and get_tree().paused and hud.is_modal_open(), "일시정지: 머리줄 단추 → 상태 PAUSED + 멈춤 + 메뉴")
	battle.pause()
	check(battle.state == battle.State.PAUSED, "일시정지: 두 번 눌러도 그대로")
	await get_tree().process_frame
	var menu := hud.layout_zones().filter(func(z: Dictionary) -> bool: return str(z["group"]) == "action")
	var menu_clash := false
	for i: int in menu.size():
		for j: int in range(i + 1, menu.size()):
			menu_clash = menu_clash or (menu[i]["rect"] as Rect2).grow(-0.5).intersects(menu[j]["rect"])
	check(menu.size() == 8 and not menu_clash, "일시정지 창: 누르는 것 8개(계속 · 다시 · 로비 · 소리 슬라이더 · 배경음악 · 효과음 · 진동 · 스킬 타이머 스위치)가 겹치지 않음 (%d개)" % menu.size())
	var vib_before := bool(Profile.setting("vibration"))
	var switches := menu.filter(func(z: Dictionary) -> bool: return str(z["name"]) == "스위치")
	var toggle := ToggleSwitch.create(vib_before)
	toggle.toggled.connect(func(on: bool) -> void: Profile.set_setting("vibration", on))
	toggle.set_on(not vib_before)
	check(switches.size() == 4 and bool(Profile.setting("vibration")) == (not vib_before), "설정 스위치: 누르면 값이 뒤집혀 저장됨")
	toggle.set_on(vib_before)
	var finger := InputEventScreenTouch.new()
	finger.pressed = true
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	add_child(toggle)
	var lift: InputEventMouseButton = click.duplicate()
	lift.pressed = false
	for event: InputEvent in [click, finger, lift]:
		toggle._gui_input(event)
	check(toggle.on == (not vib_before), "설정 스위치: 폰에서 한 번 누르고 떼면(터치 + 마우스) 한 번만 뒤집힌다")
	toggle._gui_input(click)
	toggle.notification(Control.NOTIFICATION_SCROLL_BEGIN)
	toggle._gui_input(lift)
	check(toggle.on == (not vib_before), "설정 스위치: 스위치 위에서 목록을 밀면 뒤집히지 않는다")
	toggle.set_on(vib_before)
	toggle.free()
	battle.resume()
	check(battle.state == battle.State.RUNNING and not get_tree().paused and not hud.is_modal_open(), "계속하기: RUNNING + 다시 움직임 + 메뉴 닫힘")
	await get_tree().process_frame
	var slot: SkillButton = hud.hero.skill_buttons[0]
	var timer_on := slot.visible
	Profile.set_setting("skill_timer", false)
	await get_tree().process_frame
	var timer_off := slot.visible
	Profile.set_setting("skill_timer", true)
	check(slot.auto and not slot.is_empty() and timer_on and not timer_off, "스킬 타이머: 기술 칸에 자동 스킬 남은 시간 (누르는 버튼 아님), 설정을 끄면 숨김")
	battle.elapsed = 59.5
	battle._process(1.0)
	check(battle.state == battle.State.CHOOSING_UPGRADE and hud.is_modal_open(), "보급: 전투 60초에 카드 창이 열림")
	var time_before := hud.notices.banner_t
	var remaining_before := hud.upgrade.auto_pick_t
	var warnings_before := hud.notices.warnings.size()
	hud._process(3.0)
	check(time_before > 0.0 and is_equal_approx(hud.notices.banner_t, time_before) and warnings_before > 0
			and hud.notices.warnings.size() == warnings_before and hud.upgrade.auto_pick_t < remaining_before,
			"보급: 선택 중에는 전장 안내와 관문 경고는 멈추고 자동 선택 시간만 흐름")
	hud.upgrade.pick(hud.upgrade.pending_cards[0])
	check(battle.state == battle.State.RUNNING and not get_tree().paused, "보급: 카드를 고르면 전투 재개")
	Events.gold_changed.emit(9999)
	hud.set_build_available(true)
	var all_on := hud.is_build_ready() and hud.build_bar.tray.visible
	for btn: Button in hud.build_bar.buttons.values():
		all_on = all_on and not btn.disabled
	check(all_on, "HUD: 지을 수 있는 땅이면 타워 설치 칸이 모두 켜짐")
	var fx_card: Button = hud.build_bar.buttons["arrow"]
	fx_card.button_down.emit()
	fx_card.button_up.emit()
	check(hud.click_fx != null and hud.build_bar.swap_button.has_meta("click_fx") and fx_card.has_meta("click_fx") and hud.click_fx.live_bursts() == 1
			and fx_card.scale == Vector2.ONE, "눌림 연출: 전투 HUD 의 단추에도 붙음 — 타워 설치 칸은 이펙트만 터지고 크기는 그대로 (고르면 커지는 연출과 안 겹침)")
	hud.set_build_available(false)
	var all_dim := not hud.is_build_ready() and hud.build_bar.tray.visible
	for btn: Button in hud.build_bar.buttons.values():
		all_dim = all_dim and btn.disabled
	check(all_dim, "HUD: 지을 수 없는 땅이어도 타워 설치 판은 그대로 보이고 칸만 꺼짐")
	hud.set_build_available(true)
	Events.gold_changed.emit(0)
	var all_off := true
	for id: String in hud.build_bar.buttons:
		all_off = all_off and (hud.build_bar.buttons[id] as Button).disabled and hud.is_short(id)
	check(all_off, "HUD: 골드가 모자라면 타워 설치 칸이 꺼짐 (값이 빨갛게)")
	battle._update_build_preview()
	check(not hud.has_affordable_tower() and not battle._ghost.visible and not hud.build_bar.hint.visible,
			"설치 판: 골드가 없을 때 시작 지점의 발밑 표시와 설치 불가 사유를 모두 숨김")
	var min_price := int(Battle.deck_basic().map(func(def: Dictionary) -> int: return int(def["cost"])).min())
	Events.gold_changed.emit(min_price)
	battle._update_build_preview()
	check(hud.has_affordable_tower() and battle._ghost.visible and not battle._ghost.valid and hud.build_bar.hint.visible,
			"설치 판: 일반 타워 최저가에 도달하면 막힌 땅에서도 발밑 표시와 사유가 나타남")
	hud.set_build_available(false)
	var heroes := Profile.hero_deck().size()
	var empty_slots := hud.build_bar.hero_row.get_children().filter(func(c: Node) -> bool: return (c as Button).disabled and String(c.name).begins_with("Empty"))
	check(hud.build_bar.hero_row.get_child_count() == 3 and empty_slots.size() == 3 - heroes and hud.build_bar.basic_row.get_child_count() == 5
			and hud.build_bar.buttons.size() == 5 + heroes, "설치 판: 일반 5칸 + 특별 3칸(만든 특별 타워 %d + 빈 칸)" % heroes)
	check(not hud.is_special_deck() and hud.build_bar.basic_row.visible and not hud.build_bar.hero_row.visible, "설치 판: 처음에는 일반 타워 묶음")
	(hud.build_bar.buttons["arrow"] as Button).pressed.emit()
	hud.build_bar.swap_button.pressed.emit()
	check(hud.is_special_deck() and hud.build_bar.hero_row.visible and not hud.build_bar.basic_row.visible and hud.selected_tower() == ""
			and hud.build_bar.swap_button.title.text == "일반\n타워", "설치 판: 교체 버튼 → 특별 타워 묶음으로 (고르던 타워는 풀림, 버튼은 돌아갈 쪽 이름)")
	battle._update_build_preview()
	check(not hud.has_affordable_tower() and not battle._ghost.visible and not hud.build_bar.hint.visible,
			"설치 판: 일반 타워 값만 있을 때 특별 묶음으로 바꾸면 표시와 사유를 숨김")
	hud.swap_deck()
	check(not hud.is_special_deck() and hud.build_bar.basic_row.visible and not hud.build_bar.hero_row.visible, "설치 판: 한 번 더 → 일반 타워 묶음으로")
	Events.gold_changed.emit(9999)
	hud.set_build_available(true)
	var asked_build: Array[String] = []
	hud.build_requested.connect(func(id: String) -> void: asked_build.append(id))
	var slot_bounds := fx_card.get_global_rect()
	(hud.build_bar.buttons["arrow"] as Button).pressed.emit()
	check(hud.selected_tower() == "arrow" and asked_build.is_empty() and battle._ghost.range_shown > 0.0
			and hud.build_bar.hint.text.contains("화살") and (hud.build_bar.labels["arrow"] as Label).text == "설치!",
			"설치 판: 칸을 한 번 누르면 고르기만 — 사거리 원 + 한 줄 설명, 아직 짓지 않음")
	var coin_label: Label = hud.build_bar.buttons["arrow"].price
	check(slot_bounds == fx_card.get_global_rect(), "설치 판: 선택해도 터치 위치와 크기가 그대로 유지됨")
	check(coin_label.is_visible_in_tree() and coin_label.text == str(int(GameDB.towers["arrow"]["cost"])),
			"설치 판: 선택해도 설치 비용이 정수 골드로 표시됨")
	hud.set_build_available(false)
	check(fx_card.disabled and hud.selected_tower() == "arrow" and hud.build_bar.labels["arrow"].text == "화살",
			"설치 판: 불가 지역에 들어가면 선택을 기억하고 설치 문구만 숨김")
	hud.set_build_available(true)
	check(not fx_card.disabled and hud.build_bar.labels["arrow"].text == "설치!" and coin_label.is_visible_in_tree(),
			"설치 판: 지을 수 있는 땅으로 돌아오면 설치 문구와 가격이 함께 보임")
	(hud.build_bar.buttons["cannon"] as Button).pressed.emit()
	check(hud.selected_tower() == "cannon" and asked_build.is_empty(), "설치 판: 다른 칸을 누르면 그 타워로 바꿔 고름")
	(hud.build_bar.buttons["cannon"] as Button).pressed.emit()
	check(asked_build == ["cannon"] and hud.selected_tower() == "" and is_zero_approx(battle._ghost.range_shown), "설치 판: 고른 칸을 한 번 더 누르면 설치 요청 + 고르기 해제")
	hud.set_build_reason("길 위에는 지을 수 없어요")
	hud.set_build_available(false)
	check(hud.build_bar.hint.text == "길 위에는 지을 수 없어요" and hud.build_bar.hint.visible, "설치 판: 못 짓는 땅이면 판 위에 이유 한 줄")
	hud.set_build_reason("")
	check(not hud.build_bar.hint.visible, "설치 판: 알릴 것이 없으면 안내 알약 판을 숨김")
	Events.time_changed.emit(280.0, 300.0)
	check(hud.next_wave_text().begins_with("다음 적 0:10"), "HUD: 다음 적 예고 — 20초 시점에 30초 웨이브까지 0:10 (%s)" % hud.next_wave_text())
	Events.gold_changed.emit(0)
	check(not hud.is_boss_bar_shown(), "HUD: 보스가 없으면 가운데 위 보스 막대 숨김")
	Events.boss_spawned.emit("golem_boss")
	Events.boss_hp_changed.emit(500.0, 1000.0)
	check(hud.is_boss_bar_shown() and is_equal_approx(hud.header.boss_bar.value, 500.0), "HUD: 보스가 나오면 이름 + 체력 막대")
	Events.boss_hp_changed.emit(0.0, 1000.0)
	hud._process(HudHeader.BOSS_HIDE_DELAY + 0.1)
	check(not hud.is_boss_bar_shown(), "HUD: 보스가 쓰러지면 잠깐 뒤 보스 막대 숨김")
	var view := hud.notices.warn_layer.get_rect()
	hud.hero.place_skill_buttons()
	await get_tree().process_frame
	var fan: Array[Rect2] = []
	for i: int in hud.hero.skill_buttons.size():
		fan.append(hud.skill_rect(i))
	var s0 := fan[0]
	var s1 := fan[1]
	var fan_ok := hud.hero.skill_buttons.size() == int(GameDB.bal("ui.skill_slots", 4)) and s0.size.x > s1.size.x
	for i: int in fan.size():
		fan_ok = fan_ok and view.encloses(fan[i]) and fan[i].get_center().x > view.get_center().x and fan[i].get_center().y > view.get_center().y
		for j: int in range(i + 1, fan.size()):
			fan_ok = fan_ok and not fan[i].intersects(fan[j])
	check(fan_ok and fan[1].get_center().x < s0.get_center().x and fan[fan.size() - 1].get_center().y < s0.get_center().y,
			"HUD: 기술 칸 4개가 오른쪽 아래 부채꼴 — 큰 칸이 모서리, 나머지는 그 왼쪽에서 위로 호를 그리며 화면 안 · 서로 안 겹침 (화면 %s, 칸 %s)" % [view, fan])
	var tray := hud.build_bar.tray.get_global_rect()
	var above_tray := true
	for r: Rect2 in fan:
		above_tray = above_tray and not r.intersects(tray) and not r.intersects(hud.build_bar.hint.get_global_rect())
	check(tray.end.y <= view.end.y and absf(tray.get_center().x - view.get_center().x) < 1.0 and tray.size.x >= minf(view.size.x, 800.0) and above_tray,
			"HUD: 건설 터는 화면 아래 가운데에 늘 있고 기술 칸은 모두 그 위 (판 %s, 화면 %s, 안내 %s, 칸 %s)" % [tray, view, hud.build_bar.hint.get_global_rect(), fan])
	var asked: Array[int] = []
	hud.skill_requested.connect(func(slot: int) -> void: asked.append(slot))
	hud.hero.skill_buttons[1].pressed_slot.emit(1)
	check(asked == [1], "HUD: 기술 버튼을 누르면 그 칸 번호로 알림")
	hud.set_skill(0, "돌진")
	hud.set_skill_cooldown(0, 3.0, 8.0)
	check(not hud.hero.skill_buttons[0].is_empty() and not hud.hero.skill_buttons[0].is_ready() and hud.hero.skill_buttons[1].is_empty(), "HUD: 기술을 끼우면 채워지고 쿨타임 중에는 준비 안 됨")
	hud.set_skill(0, "")
	check(not hud.hero.skill_buttons[0].visible and hud.hero.skill_buttons[0].mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"HUD: 쿨타임 도중 기술을 빼도 즉시 숨기고 전장 터치를 가로막지 않음")
	hud.set_skill_cooldown(0, 0.0, 0.0)
	var fired: Array[int] = []
	hud.skill_fired.connect(func(slot: int) -> void: fired.append(slot))
	check(hud.start_skill(0, "돌진", 0.5, 2.0) and hud.hero.skill_buttons[0].is_casting() and fired.is_empty(), "기술 시전: 누르면 버튼 둘레 고리가 차기 시작 (아직 발동 전)")
	check(not hud.start_skill(0, "돌진", 0.5, 2.0), "기술 시전: 시전 중에는 다시 못 씀")
	hud.hero.update_skill_runs(0.3)
	check(hud.hero.skill_buttons[0].is_casting() and is_equal_approx(hud.hero.cast_bar.value, 0.3) and hud.hero.cast_name.text == "돌진" and fired.is_empty(),
			"기술 시전: 시전 막대가 흐른 시간만큼 참 + 기술 이름")
	hud.hero.update_skill_runs(0.3)
	check(fired.has(0) and not hud.hero.skill_buttons[0].is_casting() and hud.is_skill_busy(0) and not hud.is_casting(), "기술 시전: 다 차면 발동 → 고리 · 막대가 사라지고 쿨타임")
	hud.hero.update_skill_runs(2.5)
	hud.hero.update_skill_runs(0.1)
	check(not hud.is_skill_busy(0), "기술 시전: 쿨타임이 끝나면 다시 쓸 수 있음")
	var guard := hud.header.circle_row.get_global_rect()
	var map := hud.header.minimap.get_global_rect()
	check(map.position.x < 40.0 and map.position.y > guard.end.y and not map.intersects(hud.header.next_row.get_global_rect()),
			"HUD: 미니맵은 왼쪽 위, 수호석 줄 바로 아래 (체력을 가리지 않음)")
	var small := hud.header.minimap.size.x
	hud.toggle_minimap()
	var big := hud.header.minimap.get_global_rect()
	check(hud.is_minimap_big() and hud.header.minimap.size.x > small * 2.0, "HUD: 미니맵을 누르면 크게")
	check(not big.intersects(guard) and not big.intersects(hud.header.next_row.get_global_rect()) and not big.intersects(hud.header.time_plate.get_global_rect()),
			"HUD: 펼친 미니맵은 머리줄 아래로 내려와 시간 · 수호석 체력 · 다음 적 예고를 가리지 않음")
	hud.toggle_minimap()
	Events.gold_changed.emit(37)
	check(hud.build_bar.gold_label.text == "37", "HUD: 금화 상자의 명판에 지금 골드")
	var info: Array[Dictionary] = BattleLedger.of(battle)
	var crit_card: Dictionary = {}
	for c: Dictionary in GameDB.upgrades:
		if str(c.get("stat", "")) == "crit_chance":
			crit_card = c
	var crit_before := float(battle._tower_stats("arrow")["crit_chance"])
	battle._upgrades.apply(crit_card)
	var crit_after := float(battle._tower_stats("arrow")["crit_chance"])
	var arrow_before: Array = ((info[1]["table"] as Dictionary)["rows"] as Array)[0]["values"]
	var arrow_after: Array = ((BattleLedger.of(battle)[1]["table"] as Dictionary)["rows"] as Array)[0]["values"]
	check(info.size() == 4 and (info[0]["chips"] as Array).size() == 3 and ((info[1]["table"] as Dictionary)["rows"] as Array).size() >= 5
			and (((info[2]["table"] as Dictionary)["rows"] as Array)[0]["values"] as Array).size() == BattleLedger.HERO_COLUMNS.size()
			and arrow_before.size() == BattleLedger.TOWER_COLUMNS.size()
			and str(arrow_before[3]["text"]) == "%d%%" % roundi(crit_before * 100.0) and bool(arrow_before[3]["up"]) == (crit_before > 0.0)
			and crit_after > crit_before and str(arrow_after[3]["text"]) == "%d%%" % roundi(crit_after * 100.0) and bool(arrow_after[3]["up"])
			and bool(arrow_after[0]["up"]) == bool(arrow_before[0]["up"])
			and (BattleLedger.of(battle)[3]["lines"] as Array).size() >= maxi(1, (info[3]["lines"] as Array).size()),
			"전투 정보: 기록 3칸 · 타워 표 · 용사 표 · 고른 카드, 치명 카드를 고르면 치명 칸만 오르고 초록 표시 (%s)" % str(arrow_after[3]["text"]))
	var heal_row := BattleLedger.tower_row({ "attack": "heal", "heal": 12.0, "interval": 2.0, "range": 4.0, "damage": 0.0 }, { "heal": 10.0, "interval": 2.0, "range": 4.0, "damage": 0.0 })
	var both_row := BattleLedger.tower_row({ "attack": "splash", "damage": 20.0, "interval": 1.0, "range": 4.0, "splash": 1.6, "extra_targets": 2 }, { "damage": 20.0, "interval": 1.0, "range": 4.0, "splash": 1.6 })
	check(str(both_row[4]["text"]).length() <= 10 and bool(both_row[4]["up"]), "전투 정보: 폭발 + 연쇄가 함께 있어도 특수 칸 글자가 짧게 (%s)" % str(both_row[4]["text"]))
	check(str(heal_row[0]["text"]) == "+12" and bool(heal_row[0]["up"]) and not bool(heal_row[1]["up"]) and str(heal_row[3]["text"]) == Hud.DETAILS_NONE and str(heal_row[4]["text"]) == Hud.DETAILS_NONE,
			"전투 정보: 회복 타워는 위력 칸에 회복량, 치명 · 특수 칸은 비움")
	var fx: BattleFx = battle._fx
	var texts_before := fx.shown_texts()
	var hits_before := int(Sfx.played.get("hit", 0)) + int(Sfx.played.get("crit", 0))
	var heard: Array = []
	var listen := func(_at: Vector3, amount: float, crit: bool, _edge: float) -> void: heard.append([amount, crit])
	Events.monster_hit.connect(listen)
	battle._spawner.call_one({ "monster": "slime" }, 0.0, GameDB.map_layout.common_gate_ids()[0])
	var victim: Monster = get_tree().get_nodes_in_group("monsters").back()
	victim.take_damage(3.0, null, true)
	Events.monster_hit.disconnect(listen)
	check(heard.size() == 1 and is_equal_approx(float(heard[0][0]), 3.0) and bool(heard[0][1]) and fx.shown_texts() == texts_before + 1,
			"전투 연출: 몬스터가 맞으면 monster_hit 신호(피해량 · 치명타) + 피해 숫자 하나")
	while Sfx._reading >= 0:
		await get_tree().process_frame
	check(int(Sfx.played.get("hit", 0)) + int(Sfx.played.get("crit", 0)) >= hits_before and Sfx._sounds.size() >= 10 and Sfx._streams.size() == Sfx._sounds.size(),
			"효과음: 목록의 소리 파일이 모두 로드됨 (%d / %d)" % [Sfx._streams.size(), Sfx._sounds.size()])
	var hit_takes: Array = Sfx._streams.get("hit", [])
	var rotated := true
	var previous: AudioStream = null
	for i: int in 12:
		var picked := Sfx._pick("hit")
		rotated = rotated and hit_takes.has(picked) and picked != previous
		previous = picked
	check(hit_takes.size() >= 2 and rotated, "효과음: 자주 나는 소리(hit)는 후보 %d개를 번갈아, 같은 후보를 연달아 틀지 않음" % hit_takes.size())
	for sound: String in ["atk_sword", "kill_slime", "kill"]:
		Sfx._last_ms.erase(sound)
	var sword_before := int(Sfx.played.get("atk_sword", 0))
	var slime_before := int(Sfx.played.get("kill_slime", 0))
	var plain_before := int(Sfx.played.get("kill", 0))
	Events.hero_attacked.emit("sword", Vector3.ZERO)
	Events.hero_attacked.emit("no_such_weapon", Vector3.ZERO)
	Events.monster_killed.emit("slime", Vector3.ZERO, 0)
	Events.monster_killed.emit("no_such_monster", Vector3.ZERO, 0)
	check(int(Sfx.played.get("atk_sword", 0)) == sword_before + 1 and int(Sfx.played.get("kill_slime", 0)) == slime_before + 1
			and int(Sfx.played.get("kill", 0)) == plain_before + 1,
			"효과음: 검으로 치면 atk_sword, 슬라임이 쓰러지면 kill_slime, 전용 소리가 없는 몬스터는 공통 kill, 모르는 무기는 조용히")
	Sfx._last_ms.erase("skill_fireball")
	var skill_before := int(Sfx.played.get("skill_fireball", 0))
	Events.hero_skill_fired.emit("fireball", Vector3.ZERO, 2.0)
	Events.hero_skill_fired.emit("sharp_edge", Vector3.ZERO, 0.0)
	check(int(Sfx.played.get("skill_fireball", 0)) == skill_before + 1 and not Sfx.played.has("skill_sharp_edge"),
			"효과음: 화염구가 터지면 skill_fireball, 소리가 없는 스킬(패시브)은 조용히")
	for sound: String in ["cast_magic", "skill_fireball", "skill_whirl"]:
		Sfx._last_ms.erase(sound)
	var cast_before := int(Sfx.played.get("cast_magic", 0))
	Events.hero_skill_fired.emit("whirl", Vector3.ZERO, 2.0)
	var cast_after_whirl := int(Sfx.played.get("cast_magic", 0))
	Events.hero_skill_fired.emit("fireball", Vector3.ZERO, 2.0)
	check(cast_after_whirl == cast_before and int(Sfx.played.get("cast_magic", 0)) == cast_before + 1,
			"효과음: 마법 스킬(화염구)에는 공통 시전음 cast_magic 을 깔고, 검 스킬(회오리 베기)에는 안 깖")
	var voiced := 0
	var voiceless: Array[String] = []
	for class_id: String in GameDB.classes:
		var lines := ["skill", "hurt", "down"].filter(func(line: String) -> bool: return Sfx._streams.has("vo_%s_%s" % [line, class_id]))
		voiced += 1 if lines.size() == 3 else 0
		if lines.size() in [1, 2]:
			voiceless.append(class_id)
	check(voiced == GameDB.classes.size() and voiceless.is_empty(), "용사 목소리: 모든 용사(%d / %d명)에게 기합 · 피격 · 쓰러짐 목소리가 있음 (빠진 줄이 있는 용사 %s)" % [voiced, GameDB.classes.size(), str(voiceless)])
	var me: String = battle._players[0].class_id
	check(Sfx._hero == me, "용사 목소리: 전투에 나온 용사(%s)의 목소리를 씀 (%s)" % [me, Sfx._hero])
	for voice: AudioStreamPlayer in Sfx._voices:
		voice.stop()
	for line: String in ["skill", "hurt", "down"]:
		Sfx._last_ms.erase("vo_%s_%s" % [line, me])
	Sfx._last_ms.erase("skill_fireball")
	var said := func(line: String) -> int: return int(Sfx.played.get("vo_%s_%s" % [line, me], 0))
	var said_before: Array = [said.call("skill"), said.call("hurt"), said.call("down")]
	Events.hero_skill_fired.emit("fireball", Vector3.ZERO, 2.0)
	Sfx._last_ms.erase("skill_fireball")
	Events.hero_skill_fired.emit("fireball", Vector3.ZERO, 2.0)
	Events.hero_skill_fired.emit("sharp_edge", Vector3.ZERO, 0.0)
	var real_hp: float = battle._players[0].hp
	var real_max := float(battle._players[0].stats["max_hp"])
	Events.player_hp_changed.emit(real_hp - 1.0, real_max)
	Events.player_hp_changed.emit(real_hp - 2.0, real_max)
	Events.player_hp_changed.emit(0.0, real_max)
	Events.player_downed.emit(battle._players[0])
	Events.player_hp_changed.emit(real_hp, real_max)
	check(said.call("skill") == said_before[0] + 1 and said.call("hurt") == said_before[1] + 1 and said.call("down") == said_before[2] + 1,
			"용사 목소리: 스킬에 기합 한 번(6초 안 반복 없음, 패시브는 조용히) · 맞으면 비명 한 번(간격) · 쓰러지는 순간은 비명 대신 쓰러짐 (%s → %s)"
			% [str(said_before), str([said.call("skill"), said.call("hurt"), said.call("down")])])
	Events.hero_spawned.emit(me)
	Events.player_hp_changed.emit(real_hp - 1.0, real_max)
	check(said.call("hurt") == said_before[1] + 1, "용사 목소리: 새 전투의 첫 체력 알림에는 비명이 나지 않음 (지난 전투 체력과 비교 안 함)")
	var music: MusicPlayer = Sfx.music
	var music_scenes: Dictionary = music._spec.get("scenes", {})
	var music_events: Dictionary = music._spec.get("events", {})
	music.leave()
	music.on_scene(Routes.BATTLE)
	var before_delay := music.current
	music._process(1.0)
	var battle_song := music._decks[music._active].stream as AudioStreamOggVorbis
	check(before_delay == "" and music.current != "" and music.current == str(music_scenes.get(Routes.BATTLE, "")) and battle_song != null and battle_song.loop and battle_song.loop_offset > 1.0,
			"배경음악: 전투 화면이 보이고 잠깐 뒤에 music.json 이 정한 전투 곡을 도입부부터, 반복은 도입부 뒤부터 (loop_offset %.2f초)" % (battle_song.loop_offset if battle_song != null else -1.0))
	music._on_event("boss_spawned")
	var boss_song := music.current
	music.play("no_such_track")
	var silent_unknown := music.current == ""
	music.on_scene(Routes.LOBBY)
	music._process(1.0)
	var lobby_song := music.current
	music.leave()
	check(boss_song != "" and boss_song == str(music_events.get("boss_spawned", "")) and silent_unknown and lobby_song != "" and lobby_song == str(music_scenes.get(Routes.LOBBY, "")) and music.current == "",
			"배경음악: 보스가 나오면 보스 곡, 로비는 로비 곡, 출전 버튼(장면을 떠남)에 멈춤, 목록에 없는 곡은 조용히 멈춤")
	var scene_list: Variant = music_scenes.get(Routes.LOBBY)
	music_scenes[Routes.LOBBY] = ["battle_f", "boss"]
	music.on_scene(Routes.LOBBY)
	music._process(1.0)
	var listed_first := music.current
	music._process(float(music._spec.get("rotate_sec", 0.0)) + 0.1)
	var listed_next := music.current
	music.leave()
	music_scenes[Routes.LOBBY] = scene_list
	check(["battle_f", "boss"].has(listed_first) and ["battle_f", "boss"].has(listed_next) and listed_next != listed_first,
			"배경음악: 장면 곡이 배열이면 들어올 때 하나, 머무는 동안 rotate_sec 마다 다음 곡으로")
	var params_before: Dictionary = Router.current_params
	var chapter_songs: Array = (music._spec.get("chapters", {}) as Dictionary).get("pass", [])
	Router.current_params = { "stage_id": "pass_3", "mode": "story" }
	music.on_scene(Routes.BATTLE)
	music._process(1.0)
	var winter_first := music.current
	music._process(float(music._spec.get("rotate_sec", 0.0)) + 0.1)
	var winter_held := music.current
	music._on_event("boss_spawned")
	var pass_boss := music.current
	music.leave()
	music.on_scene(Routes.BATTLE)
	music._process(1.0)
	var winter_second := music.current
	Router.current_params = { "stage_id": "pass_10", "mode": "story" }
	music._on_event("boss_spawned")
	var frost_boss := music.current
	music.leave()
	Router.current_params = params_before
	music.on_scene(Routes.BATTLE)
	music._process(1.0)
	music.hold(true)
	music.play("")
	music.hold(false)
	var stays_quiet := music.current == "" and music._pending == ""
	music.leave()
	check(stays_quiet, "배경음악: 보스 등장 장면으로 곡을 미루던 중 전투가 끝나면(멈춤 요청) 풀린 뒤에도 다시 틀지 않음")
	check(chapter_songs.size() == 2 and chapter_songs.has(winter_first) and winter_held == winter_first and chapter_songs.has(winter_second) and winter_second != winter_first
			and pass_boss == str(music_events.get("boss_spawned", "")) and frost_boss != "" and frost_boss == str((music._spec.get("boss_stages", {}) as Dictionary).get("pass_10", "")),
			"배경음악: 겨울 챕터 전투는 겨울 곡 둘을 판마다 번갈아 (판 도중엔 안 바꿈), 10스테이지 보스는 제 보스 곡 (%s → %s, 보스 %s)" % [winter_first, winter_second, frost_boss])
	Events.player_hp_changed.emit(real_hp, real_max)
	Sfx._last_ms.erase("click")
	check(Sfx.play("click") and not Sfx.play("click") and not Sfx.play("no_such_sound"), "효과음: 같은 소리는 최소 간격 안에 다시 안 틂, 목록에 없는 이름은 조용히 거절")
	victim.take_damage(victim.hp + 1.0)
	var engine_theme := ThemeDB.get_default_theme()
	var engine_font := engine_theme.default_font
	var narrow := FontVariation.new()
	narrow.base_font = engine_font
	narrow.spacing_glyph = -12
	engine_theme.default_font = narrow
	hud.header.details_button.pressed.emit()
	engine_theme.default_font = engine_font
	await get_tree().process_frame
	await get_tree().process_frame
	var column_x: Array[float] = []
	var columns_line_up := true
	var cells_fit := true
	var spilled: Array[String] = []
	for strip: Node in hud.details.scroll_box.get_children():
		if not (strip is PanelContainer) or not (strip.get_child(0) is HBoxContainer) or strip.get_child(0).get_child_count() != BattleLedger.TOWER_COLUMNS.size() + 2:
			continue
		var crit_cell: Label = strip.get_child(0).get_child(5)
		column_x.append(crit_cell.global_position.x)
		columns_line_up = columns_line_up and is_equal_approx(crit_cell.global_position.x, column_x[0])
		for cell: Node in strip.get_child(0).get_children():
			if cell is Label:
				var label: Label = cell
				if HudKit.text_width(label) > label.size.x:
					cells_fit = false
					spilled.append("「%s」 %.1f > %.1f" % [label.text, HudKit.text_width(label), label.size.x])
	check(column_x.size() >= 6 and columns_line_up and cells_fit, "전투 정보 표: 머리줄과 타워 줄의 열이 맞고 글자가 칸에서 잘리지 않음 (%d줄, 열 맞음 %s, 안 잘림 %s %s)" % [column_x.size(), columns_line_up, cells_fit, ", ".join(spilled)])
	check(battle.state == battle.State.PAUSED and hud.is_modal_open() and hud.modal.title_label.text == "전투 정보", "전투 정보 버튼: 멈추고 정보 창을 연다")
	battle.resume()
	check(battle.state == battle.State.RUNNING and not hud.is_modal_open(), "전투 정보 창: 닫으면 이어서 진행")
	await get_tree().process_frame
	var zones := hud.layout_zones()
	var screen := get_viewport().get_visible_rect()
	var solid := zones.filter(func(z: Dictionary) -> bool: return str(z["group"]) != "area")
	var clashes: Array[String] = []
	var outside: Array[String] = []
	for i: int in solid.size():
		var a: Rect2 = solid[i]["rect"]
		if not screen.grow(0.5).encloses(a) or a.size.x <= 0.0 or a.size.y <= 0.0:
			outside.append(str(solid[i]["id"]))
		for j: int in range(i + 1, solid.size()):
			if a.grow(-0.5).intersects(solid[j]["rect"]):
				clashes.append("%s×%s" % [solid[i]["id"], solid[j]["id"]])
	check(solid.size() >= 14 and clashes.is_empty() and outside.is_empty(),
			"HUD 배치: 구역 %d개가 화면 안에 있고 서로 겹치지 않음 (겹침 %s, 화면 밖 %s)" % [solid.size(), str(clashes), str(outside)])
	check(Hud.format_gold(0) == "0" and Hud.format_gold(1234) == "1,234" and Hud.format_gold(99999) == "99,999" and Hud.format_gold(999998) == "99.9만"
			and Hud.format_gold(12345678) == "1234만" and Hud.format_gold(2000000000) == "20.0억",
			"골드 표기: 10만 미만은 쉼표, 그 위는 만 · 억으로 줄임 (999,998 → %s)" % Hud.format_gold(999998))
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	check(Hud.format_gold(99999) == "99,999" and Hud.format_gold(999998) == "999K" and Hud.format_gold(12345678) == "12.3M", "골드 표기: 영어는 K · M (12,345,678 → %s)" % Hud.format_gold(12345678))
	TranslationServer.set_locale(locale)
	var chest_before: Rect2 = hud.build_bar.chest.get_global_rect()
	var gold_fits := true
	for amount: int in [0, 99999, 999998, 12345678, 2000000000]:
		Events.gold_changed.emit(amount)
		await get_tree().process_frame
		gold_fits = gold_fits and hud.build_bar.chest.get_global_rect() == chest_before and HudKit.text_width(hud.build_bar.gold_label) <= HudBuildBar.Yard.PLAQUE.x * hud.build_bar._k * 0.86
	Events.gold_changed.emit(0)
	check(gold_fits, "금화 상자: 20억이 들어와도 상자는 그대로, 글자는 명판 테에 닿지 않음")
	Events.circle_hp_changed.emit(640.0, 1000.0)
	var calm: Color = hud.header.circle_bar.color
	Events.circle_hp_changed.emit(400.0, 1000.0)
	var warn: Color = hud.header.circle_bar.color
	Events.circle_hp_changed.emit(200.0, 1000.0)
	check(calm == HudHeader.CIRCLE_COLOR and warn == HudHeader.CIRCLE_WARN_COLOR and hud.header.circle_bar.color == HudHeader.CIRCLE_DANGER_COLOR
			and hud.header.circle_row.amount.text == "200" and hud.header.circle_row.limit.text == " / 1,000" and hud.header.circle_row.percent() == "20%", "수호석 체력: 막대 위에 남은 양 / 전체, 절반 이하 노랑 · 4분의 1 이하 빨강")
	Events.boss_spawned.emit("golem_boss")
	Events.time_changed.emit(268.0, 300.0)
	await get_tree().process_frame
	## 보스 체력 줄이 다 뻗어 나온 뒤에 잰다 (battle_live.gd)
	await get_tree().create_timer(0.5, true, false, true).timeout
	var axis: float = get_viewport().get_visible_rect().get_center().x
	var clock: Rect2 = hud.header.time_plate.get_global_rect()
	var ours: Rect2 = hud.header.circle_row.get_global_rect()
	var theirs: Rect2 = hud.header.boss_row.get_global_rect()
	var weak: Rect2 = hud.header.weak_tag.get_global_rect()
	var next: Rect2 = hud.header.next_tag.get_global_rect()
	check(absf(clock.get_center().x - axis) < 1.0 and absf((axis - ours.position.x) - (theirs.end.x - axis)) < 1.0 and is_equal_approx(ours.position.y, theirs.position.y) and ours.size.is_equal_approx(theirs.size),
			"머리줄: 시계는 화면 가운데, 수호석과 보스는 시계를 축으로 좌우가 똑같음")
	check(hud.header.weak_tag.is_visible_in_tree() and hud.header.next_tag.is_visible_in_tree() and weak.size.is_equal_approx(next.size) and is_equal_approx(weak.position.y, next.position.y)
			and absf((axis - weak.end.x) - (next.position.x - axis)) < 1.0 and weak.end.x < axis,
			"머리줄 둘째 줄: 보스 약점은 왼쪽 · 다음 적은 오른쪽, 폭 · 높이 · 가운데까지의 거리가 같음 (%s %s)" % [weak, next])
	check(_airy(hud.header.circle_row) and _airy(hud.header.boss_row), "머리줄: 이름과 숫자가 판의 테에 닿지 않고 서로 떨어져 있음")
	hud.header.boss_row.visible = false
	var slots := zones.filter(func(z: Dictionary) -> bool: return str(z["id"]).begins_with("slot_"))
	var yard := hud.build_bar.yard.get_global_rect()
	var step := (slots[1]["rect"] as Rect2).position.x - (slots[0]["rect"] as Rect2).position.x
	var even := true
	for i: int in slots.size():
		var slot_rect: Rect2 = slots[i]["rect"]
		even = even and slot_rect.position.x >= yard.position.x and slot_rect.end.x <= yard.end.x and slot_rect.end.y <= yard.end.y and slot_rect.size.is_equal_approx((slots[0]["rect"] as Rect2).size)
		even = even and (i == 0 or absf(slot_rect.position.x - (slots[i - 1]["rect"] as Rect2).position.x - step) < 3.0)
	check(slots.size() == 5 and even and hud.build_bar.swap_button.get_global_rect().end.x <= (slots[0]["rect"] as Rect2).position.x + 0.5
			and hud.build_bar.chest.get_global_rect().position.x >= (slots[4]["rect"] as Rect2).end.x - 0.5,
			"건설 터: 문 | 타워 5채 | 금화 상자가 한 그림 위에 고른 간격으로 놓이고 겹치지 않음")
	check(_plaques_airy(hud), "건설 터: 명판의 글자가 테에 닿지 않고 (양옆 8% 이상), 이름과 값의 줄이 모든 명판에서 같음")
	var top_before: float = hud.header.time_plate.get_global_rect().position.y
	var tray_before: float = hud.build_bar.tray.get_global_rect().end.y
	hud.apply_safe_margins({ "top": 90.0, "bottom": 40.0, "left": 0.0, "right": 0.0 })
	await get_tree().process_frame
	check(is_equal_approx(hud.header.time_plate.get_global_rect().position.y, top_before + 90.0) and is_equal_approx(hud.build_bar.tray.get_global_rect().end.y, tray_before - 40.0)
			and is_zero_approx(hud.modal.overlay.get_global_rect().position.y) and hud.modal.overlay.get_global_rect().end.y >= screen.size.y - 0.5, "HUD 배치: 노치 · 홈 바 여백만큼 머리줄은 내려오고 설치 판은 올라감 (모달 덮개는 화면 전체)")
	hud.apply_safe_margins({})
	await get_tree().process_frame
	hud.cycle_wireframe()
	check(hud._wireframe.visible and hud._wireframe.mode == HudWireframe.Mode.OVERLAY, "와이어프레임: 한 번 돌리면 게임 위에 겹쳐 보기")
	hud.set_wireframe(HudWireframe.Mode.OFF)
	var area := hud.warning_area()
	check(area.position.y >= hud.header.bottom and area.end.y < hud.build_bar.tray.get_global_rect().position.y,
			"HUD: 관문 경고는 위 HUD·아래 버튼 자리를 피함")
	_check_gate_markers(battle)
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


## 날개의 이름 · 숫자가 판 안에 여백을 두고 들어가고 서로 겹치지 않는가
func _airy(row: HudHeader.UnitBar) -> bool:
	var plate := Rect2(row.global_position, row.size)
	var spots: Array[Rect2] = []
	for line: Label in [row.title, row.amount, row.limit]:
		if not line.is_visible_in_tree() or line.text.is_empty():
			continue
		var wide := HudKit.text_width(line)
		var left := line.global_position.x
		if line.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			left += line.size.x - wide
		elif line.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			left += (line.size.x - wide) * 0.5
		spots.append(Rect2(left, plate.position.y, wide, 1.0))
	for i: int in spots.size():
		if spots[i].position.x < plate.position.x + 6.0 or spots[i].end.x > plate.end.x - 6.0:
			return false
		for j: int in i:
			if spots[i].grow(-1.0).intersects(spots[j]):
				return false
	return not spots.is_empty()


func _plaques_airy(hud: Hud) -> bool:
	var bar := hud.build_bar
	var most := HudBuildBar.Yard.PLAQUE.x * bar._k * 0.84
	var tops := {}
	var values := {}
	for id: String in bar.row_ids():
		var card := bar.buttons[id] as HudBuildBar.SLOT
		var medal := (card._medal.size.x + 4.0) if card._medal.visible else 0.0
		if HudKit.text_width(card.title) + medal > most or HudKit.text_width(card.price) + card._coin_px() > most:
			return false
		tops[roundi(card.title.get_global_rect().get_center().y)] = true
		values[roundi(card.price.get_global_rect().get_center().y)] = true
	return tops.size() == 1 and values.size() == 1


func _check_gate_markers(battle: Battle) -> void:
	var hud := battle._hud
	hud.notices.update_warnings(INF)
	hud.apply_safe_margins({ "top": 90.0, "bottom": 40.0 })
	battle._spawner._warn({ "start": 4.0, "gate": MapLayout.GATE_ALL }, 0.0)
	var room := hud._safe_frame.get_global_rect()
	var band := hud.notices.band.get_global_rect()
	var clear := not band.intersects(hud.header.boss_row.get_global_rect())
	var occupied: Array[Rect2] = [band, hud.build_bar.hint.get_global_rect()]
	for warning: Dictionary in hud.notices.warnings:
		var arrow: Control = warning["arrow"]
		var tag: Label = warning["tag"]
		var disc := Rect2(arrow.global_position, Vector2.ZERO).grow(HudNotices.GATE_MARK.RADIUS)
		clear = clear and arrow.visible and tag.visible
		for rect: Rect2 in [disc, tag.get_global_rect()]:
			clear = clear and room.encloses(rect)
			for other: Rect2 in occupied:
				clear = clear and not rect.intersects(other)
			occupied.append(rect)
	check(clear and hud.notices.warnings.size() == battle._layout.common_gate_ids().size(), "관문: 안전 영역 안에 메달과 이름표가 배너 및 설치 안내와 겹치지 않게 배치")
	hud.toggle_minimap()
	hud.notices.update_warnings(0.0)
	check(not hud.header.minimap.get_global_rect().intersects(hud.notices.band.get_global_rect())
			and hud.header.minimap._marked.size() == hud.notices.warnings.size()
			and hud.notices.warnings.all(func(w: Dictionary) -> bool: return not w["arrow"].visible and not w["tag"].visible),
			"관문: 큰 지도에서는 표시를 지도 안으로 옮기고 배너는 지도를 피함")
	hud.toggle_minimap()
	hud.notices.update_warnings(INF)
	check(hud.notices.warnings.is_empty() and hud.header.minimap._marked.is_empty(), "관문: 경고가 끝나면 화면과 미니맵 표시를 함께 해제")
	hud.apply_safe_margins({})


## VIP 전투 속도 단추: 혜택이 있을 때만 머리줄에 생기고, 누를 때마다 ×1 ↔ ×2 · 설정에 남고 · 레이드 상한을 넘지 않는다
func test_vip_speed_key() -> void:
	var perks := (Profile.data["shop"] as Dictionary)["perks"] as Array
	var had := perks.has("speed_x2")
	var setting_before := bool(Profile.setting("battle_speed_x2"))
	perks.erase("speed_x2")
	var plain: Battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	add_child(plain)
	await get_tree().process_frame
	check(plain._hud.header.speed_button == null and is_equal_approx(Engine.time_scale, 1.0), "전투 속도 단추: VIP 혜택이 없으면 머리줄에 없고 1배")
	plain.free()
	perks.append("speed_x2")
	Profile.set_setting("battle_speed_x2", true)
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var header := battle._hud.header
	var fast := float(GameDB.bal("shop.battle_speed", 2.0))
	var key := header.speed_button
	check(key != null and key.visible and header.keys().back() == key and is_equal_approx(Engine.time_scale, fast) and header._speed_label.text == "×%d" % roundi(fast),
			"전투 속도 단추: VIP 면 전투 정보 옆에 생기고, 설정대로 ×%d 로 시작" % roundi(fast))
	if key == null:
		battle.free()
		return
	var rect := key.get_global_rect()
	check(not rect.intersects(header.time_plate.get_global_rect()) and is_equal_approx(rect.position.x, header.details_button.get_global_rect().position.x)
			and rect.position.y >= header.details_button.get_global_rect().end.y and is_equal_approx(rect.size.y, header.pause_button.get_global_rect().size.y),
			"전투 속도 단추: 시간 판과 겹치지 않고 다른 단추와 같은 크기로 한 줄에 (%s)" % str(rect))
	key.pressed.emit()
	check(is_equal_approx(Engine.time_scale, 1.0) and not bool(Profile.setting("battle_speed_x2")) and header._speed_label.text == "×1"
			and header._speed_icon.modulate == Color.WHITE, "전투 속도 단추: 누르면 ×1 · 설정에도 남음 (다음 전투 · 설정 창이 같은 값)")
	key.pressed.emit()
	check(is_equal_approx(Engine.time_scale, fast) and bool(Profile.setting("battle_speed_x2")) and header._speed_icon.modulate == HudHeader.SPEED_ON
			and key.accessibility_name == T.t("battle.speed_name", [roundi(fast)]), "전투 속도 단추: 다시 누르면 ×%d · 금빛" % roundi(fast))
	check(header.zones().any(func(z: Dictionary) -> bool: return str(z["name"]) == "전투 속도"), "전투 속도 단추: 머리줄 배치 구역에 들어감 (겹침 검사 대상)")
	battle.speed_cap = 1.0
	battle.apply_speed()
	check(is_equal_approx(Engine.time_scale, 1.0) and not key.visible, "전투 속도 단추: 레이드 상한이 1배면 단추를 숨기고 1배")
	battle.speed_cap = fast
	battle.apply_speed()
	check(is_equal_approx(Engine.time_scale, fast) and key.visible, "전투 속도 단추: 레이드 상한 안에서는 그대로 ×%d" % roundi(fast))
	battle.free()
	check(is_equal_approx(Engine.time_scale, 1.0), "전투 속도: 전투를 나가면 보통 속도")
	var raid_battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	raid_battle.enter({ "class_id": "swordsman", "mode": "boss", "stage_id": "forest_3" })
	add_child(raid_battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var raid_header := raid_battle._hud.header
	var raid_key := raid_header.speed_button
	var plate := raid_header.time_plate.get_global_rect()
	check(raid_key != null and raid_key.visible and plate.size.x >= 120.0 and not plate.intersects(raid_key.get_global_rect())
			and not raid_header.boss_row.get_global_rect().intersects(raid_key.get_global_rect()),
			"전투 속도 단추: 레이드 머리줄에서도 시계 · 용의 체력과 겹치지 않음 (판 %s)" % str(plate))
	raid_battle.free()
	if not had:
		perks.erase("speed_x2")
	Profile.set_setting("battle_speed_x2", setting_before)


## 레이드의 패턴 판: 모든 패턴에 그림 · 이름 · 할 일이 있고, 네 언어에서 글이 판 안에 여백을 두고 들며, 초와 시각은 판정과 같다
func test_raid_cue_panel() -> void:
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "swordsman", "mode": "boss" })
	add_child(battle)
	await get_tree().process_frame
	battle.set_process(false)
	battle.set_physics_process(false)
	var header := battle._hud.header
	var cue := header.cue
	var line := RaidTimeline.new(GameDB.bal("boss", {}), float(GameDB.bal("boss.duration_sec", 600)))
	var kinds: Array[String] = []
	for level: Array in GameDB.bal("boss.salvo.rounds", []):
		for row: Array in level:
			if not kinds.has(str(row[0])):
				kinds.append(str(row[0]))
	check(not kinds.is_empty() and kinds.all(func(id: String) -> bool: return cue.LOOKS.has(id)), "패턴 판: 표에 있는 추가 공격(%s)마다 그림과 말이 있음" % ", ".join(kinds))
	var locale := TranslationServer.get_locale()
	for lang: String in GameDB.locales():
		TranslationServer.set_locale(lang)
		var bad := PackedStringArray()
		for id: String in cue.LOOKS:
			line.time = 1.0
			header.raid_clock(line)
			cue.id = ""
			cue.tell(id, 9.2)
			line.time = 5.5
			header.raid_clock(line)
			var room := cue.size.x - cue._ring() * 4.0 - 8.0
			if cue.title.text.begins_with("boss.cue") or cue.act.text.begins_with("boss.cue") or cue.title.text.is_empty() or cue.act.text.is_empty():
				bad.append(id + " 글 없음")
			if HudKit.text_width(cue.act) > room or HudKit.text_width(cue.title) > room or cue.act.get_theme_font_size("font_size") < 17:
				bad.append("%s %d" % [id, cue.act.get_theme_font_size("font_size")])
			if cue.count.text != "4":
				bad.append("%s %s초" % [id, cue.count.text])
		check(bad.is_empty(), "패턴 판 %s: 패턴 %d가지의 글이 줄지 않고 들고 남은 초가 맞음 %s" % [lang, cue.LOOKS.size(), ", ".join(bad)])
	TranslationServer.set_locale(locale)
	line.time = 5.5
	cue.tell("moon", 12.0, 2)
	check(cue.title.text == T.t("boss.cue.step", [2]), "패턴 판: 두 발판을 밟는 단계에서는 몇 번째인지 알림")
	var panel := cue.get_global_rect()
	var axis := get_viewport().get_visible_rect().get_center().x
	check(absf(panel.get_center().x - axis) < 1.0 and panel.position.y >= header.time_plate.get_global_rect().end.y and (header.minimap == null or not panel.intersects(header.minimap.get_global_rect()))
			and header.keys().all(func(key: Button) -> bool: return not panel.intersects(key.get_global_rect())), "패턴 판: 시계 바로 아래 가운데, 미니맵 · 단추와 겹치지 않음")
	battle.free()


## 손가락을 댄 채 카드 창 · 일시정지가 열리면 뗀 것을 듣지 못한다 → 닫힌 뒤 용사가 혼자 걷지 않는다
func test_touch_stick_lets_go() -> void:
	var stick := PlayerInput.new()
	add_child(stick)
	var press := func(index: int, down: bool, at: Vector2) -> void:
		var touch := InputEventScreenTouch.new()
		touch.index = index
		touch.pressed = down
		touch.position = at
		stick._unhandled_input(touch)
	var drag := func(index: int, at: Vector2) -> void:
		var move := InputEventScreenDrag.new()
		move.index = index
		move.position = at
		stick._unhandled_input(move)
	press.call(0, true, Vector2(100, 100))
	drag.call(0, Vector2(300, 100))
	check(stick._touch_vec.x > 0.9, "조이스틱: 끄는 쪽으로 걷는다")
	get_tree().paused = true
	get_tree().paused = false
	check(stick._touch_vec == Vector2.ZERO, "조이스틱: 멈췄다 돌아오면 놓은 것이다")
	press.call(1, true, Vector2(200, 200))
	drag.call(1, Vector2(200, 400))
	check(stick._touch_vec.y > 0.9, "조이스틱: 다음 손가락은 바로 듣는다")
	stick.free()


## 매 프레임 불러도 달라진 것이 없으면 다시 그리지 않는다 (전투 내내 칸마다 원과 호를 새로 짰다)
func test_skill_button_rests() -> void:
	var btn := SkillButton.create(0, HudHeroDock.SKILL_SIZE)
	add_child(btn)
	btn.auto = true
	btn.set_skill("돌진", SkillArt.icon(str(GameDB.skills.keys()[0])))
	var drawn := [0]
	btn._top.draw.connect(func() -> void: drawn[0] += 1)
	for i: int in 4:
		await get_tree().process_frame
	drawn[0] = 0
	for i: int in 10:
		btn.set_cooldown(8.9 - i * 0.05, 10.0)
		await get_tree().process_frame
	check(drawn[0] <= 1, "스킬 타이머: 숫자가 그대로면 다시 그리지 않는다 (%d번)" % drawn[0])
	btn.set_cooldown(7.5, 10.0)
	await get_tree().process_frame
	await get_tree().process_frame
	check(drawn[0] >= 1, "스킬 타이머: 숫자가 바뀌면 다시 그린다")
	btn.free()


func test_skill_button_input() -> void:
	var btn := SkillButton.create(1, HudHeroDock.SKILL_SIZE)
	add_child(btn)
	var requests: Array[int] = []
	btn.pressed_slot.connect(func(slot: int) -> void: requests.append(slot))
	var mid := btn.size * 0.5
	check(not btn.visible and btn.mouse_filter == Control.MOUSE_FILTER_IGNORE, "기술 버튼: 빈 칸은 전장의 이동 영역")
	btn.set_skill("돌진")
	check(btn.visible and btn.mouse_filter == Control.MOUSE_FILTER_STOP and btn._has_point(mid) and not btn._has_point(Vector2.ONE),
			"기술 버튼: 장착하면 보이고 원형 안에서만 터치를 받음")
	_touch_skill(btn, mid, true)
	_touch_skill(btn, Vector2.ONE, false)
	_touch_skill(btn, mid, true)
	_touch_skill(btn, mid, false, 0, true)
	_touch_skill(btn, mid, true)
	btn.set_skill("방패")
	_touch_skill(btn, mid, false)
	check(requests.is_empty(), "기술 버튼: 원 밖에서 뗌 · 터치 취소 · 누른 채 기술 교체는 발동하지 않음")
	_touch_skill(btn, mid, true)
	_touch_skill(btn, mid, false, 1)
	check(requests.is_empty(), "기술 버튼: 다른 손가락을 떼도 발동하지 않음")
	_touch_skill(btn, mid, false)
	check(requests == [1], "기술 버튼: 처음 누른 손가락을 떼면 해당 칸을 한 번만 요청")
	btn.set_cooldown(1.0, 2.0)
	_touch_skill(btn, mid, true)
	_touch_skill(btn, mid, false)
	check(requests == [1], "기술 버튼: 쿨타임 중에는 다시 요청하지 않음")
	btn.set_skill("")
	btn.set_cooldown(0.0, 0.0)
	btn.set_skill("돌진")
	check(btn.visible and btn.is_ready() and btn.mouse_filter == Control.MOUSE_FILTER_STOP,
			"기술 버튼: 다시 장착하면 같은 칸의 표시와 조작이 복구됨")
	btn.free()


func _touch_skill(button: SkillButton, at: Vector2, pressed: bool, finger := 0, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = pressed
	event.canceled = canceled
	button._gui_input(event)


## 타격감: 여러 번 나눠 때리는 스킬 · 늦게 떨어지는 첫 타격 · 3타 콤보 · 쓰러질 때 튕겨 나감 · 화면 흔들림 · 불길 묶음의 상한
func test_combat_feel() -> void:
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var hero: Player = battle._players[0]
	var runner: SkillRunner = battle._skills
	runner._runs = []
	var slime := GameDB.get_monster("slime")
	var foe := Monster.new()
	add_child(foe)
	foe.spawn("slime", slime, hero.global_position + Vector3.RIGHT * 1.5, 1000.0, PackedVector2Array(), 0.0, hero._layout)
	var full := foe.hp
	var pulses: Array[bool] = []
	var heard := func(_id: String, _at: Vector3, _r: float, main: bool) -> void: pulses.append(main)
	Events.hero_skill_pulsed.connect(heard)
	var whirl: Dictionary = GameDB.skills["whirl"]
	runner.fire({ "id": "whirl", "def": whirl, "level": 0 })
	var first := full - foe.hp
	runner.advance(1.0)
	var total := full - foe.hp
	var whole := float(hero.stats["damage"]) * float(whirl["value"]) * HeroSkills.scale(whirl, 0)
	check(first > 0.0 and first < total and absf(total - whole) < 0.001 and pulses.size() == SkillRunner.plan("whirl").size() - 1 and pulses.count(true) == 1,
			"스킬 다단 히트: '회전 베기'가 %d번에 나눠 때리고 총 피해는 그대로 (%.1f → %.1f / %.1f), 결정타는 한 번" % [SkillRunner.plan("whirl").size(), first, total, whole])
	var before := foe.hp
	runner.fire({ "id": "fireball", "def": GameDB.skills["fireball"], "level": 0 })
	var waiting := foe.hp == before and SkillRunner.lead("fireball") > 0.0
	runner.advance(SkillRunner.lead("fireball") + 0.01)
	check(waiting and foe.hp < before, "스킬 다단 히트: '화염구'는 불덩이가 날아가는 %.2f초 뒤에 첫 피해" % SkillRunner.lead("fireball"))
	Events.hero_skill_pulsed.disconnect(heard)
	var share_ok := true
	for id: String in (GameDB.bal("hero_skills.pulses", {}) as Dictionary):
		var sum := 0.0
		for step: Array in SkillRunner.plan(id):
			sum += float(step[1])
		share_ok = share_ok and GameDB.skills.has(id) and (str(GameDB.skills[id]["effect"]) == "frost" or absf(sum - 1.0) < 0.0001)
	check(share_ok, "스킬 다단 히트: 시간표의 피해 몫 합이 1 (둔화 스킬 제외), 모두 있는 스킬")
	var finishers: Array[bool] = []
	var fired := func(_from: Vector3, _to: Vector3, _sec: float, _hue: Color, melee: bool) -> void: finishers.append(melee)
	Events.hero_finisher_fired.connect(fired)
	hero._combo = 0
	hero._combo_idle = 0.0
	for i: int in 4:
		hero._attack_cd = 0.0
		hero._auto_attack(float(hero.stats["attack_interval"]) + 0.01)
	Events.hero_finisher_fired.disconnect(fired)
	check(hero.combo_steps() == 3 and hero.is_finisher(2) and not hero.is_finisher(1) and finishers == [true],
			"기본 공격 콤보: 세 번째 타가 마무리 일격 (세 번 쏘면 한 번, 검은 근접 연출) %s" % str(finishers))
	var victim := Monster.new()
	add_child(victim)
	var spot := hero.global_position + Vector3.RIGHT * 2.2
	victim.spawn("slime", slime, spot, 1.0, PackedVector2Array(), 0.0, hero._layout)
	victim.take_damage(1.0e9, hero, true, Color.SKY_BLUE, hero.global_position, 1.6)
	var left := not victim.is_alive() and not victim.is_in_group("monsters") and victim._dying > 0.0
	victim._physics_process(Monster.DEATH_SEC * 0.6)
	var flying := victim._sprite != null and victim._sprite.offset.x > 0.0 and victim._sprite.modulate.a < 1.0 and victim.global_position == spot
	victim._physics_process(Monster.DEATH_SEC)
	await get_tree().process_frame
	check(left and flying and not is_instance_valid(victim), "처치 연출: 쓰러진 순간 표적에서 빠지고, 그림만 맞은 반대쪽으로 튕겨 나가며 사라진 뒤 정리")
	var cam: Camera3D = battle._cam
	var kick: RefCounted = battle._fx.kick
	kick.add(1.0, Vector2.RIGHT)
	kick.tick(0.016, cam)
	var shaken := absf(cam.h_offset) + absf(cam.v_offset) > 0.0
	for i: int in 120:
		kick.tick(0.016, cam)
	check(shaken and cam.h_offset == 0.0 and cam.v_offset == 0.0 and kick.strength() == 0.0, "화면 흔들림: 큰 타격에 흔들렸다가 잦아들면 카메라가 제자리")
	var marks: RefCounted = battle._fx.skill_fx
	marks.clear()
	var fx: BattleFx = battle._fx
	var first_id := fx._next_text % fx._texts.size()
	var second_id := (first_id + 1) % fx._texts.size()
	for shot: int in 2:
		fx._show_text("14", foe.impact_point(), BattleFx.HIT_TEXT_COLOR, 40, 1.3)
	var readable := true
	for frame: int in 15:
		var a: Rect2 = fx._text_runs[first_id].bounds
		var b: Rect2 = fx._text_runs[second_id].bounds
		readable = readable and not a.intersects(b)
		fx._process(0.016)
	check(readable, "일반 전장: 마법사의 두 발이 같은 자리에 맞아도 두 숫자의 상승 경로가 분리됨")
	var origin := hero.global_position
	var hp_before := hero.hp
	hero.take_damage(2.0, foe)
	hero.take_damage(2.0, foe)
	var hurt_once: bool = hero.hp == hp_before - 2.0 and marks._hits.size() == 2 and kick._punch.x < 0.0
	hero.heal(1.0)
	check(hurt_once and marks._hits.size() == 2, "용사 피격: 무적 중 재타격과 회복은 피해 반응을 중복하지 않음")
	var rig := hero._sprite
	if rig != null:
		rig._process(0.06)
		var compressed := rig.scale.y < 0.95
		rig._process(0.26)
		rig._process(0.02)
		check(compressed and rig.scale.is_equal_approx(Vector3.ONE) and hero.global_position == origin,
				"용사 피격: 카메라 정렬 뒤에도 눌림이 남고, 위치와 크기가 복구됨")
	kick.release(cam)
	marks.clear()
	var contact := foe.impact_point()
	battle._fx._on_blow(contact, Vector3.FORWARD, Color.SKY_BLUE, 2.0)
	var punch: Vector2 = kick._punch
	battle._fx._on_blow(contact, Vector3.RIGHT, Color.GOLD, 1.0)
	check(marks._hits[0].at == contact and marks._hits[1].at == contact and punch.y > 0.0 and kick._punch == punch,
			"마무리 일격: 접촉점에 섬광과 파동이 일치하고 다음 약타가 반동 방향을 덮지 않음")
	marks.clear()
	for n: int in 40:
		marks.shock(contact, Color.GOLD, Vector2.RIGHT, 0.6, 0.2, true)
	var reserve: bool = marks._hits.size() <= marks.HIT_CAP - 6
	marks.tick(0.5)
	marks.tick(0.0)
	check(reserve and marks._hits.is_empty(), "타워 연타에도 용사의 타격과 피격 자리를 남기고 종료 후 정리")
	kick.release(cam)
	marks.charge("frost_nova", hero, 4.0, 0.2)
	marks.charge("frost_nova", hero, 4.0, 0.2)
	marks.charge("meteor", hero, 1.5, 0.2)
	marks.tick(0.1)
	var written: int = marks._seals.size()
	var drawn_seals: int = marks._floor.visible_instance_count
	marks.cast("frost_nova", hero.global_position, 4.0, hero)
	marks.cast("meteor", hero.global_position + Vector3.RIGHT * 3.0, 3.0, hero)
	var handed: bool = marks._seals.size() == 1 and float(marks._seals[0]["let_go"]) >= 0.0
	marks.tick(marks.SEAL_FADE + 0.05)
	marks.charge("lightning", hero, 1.5, 0.2)
	marks.tick(0.6)
	marks.tick(marks.SEAL_FADE + 0.05)
	check(written == 2 and drawn_seals == 2 and handed and marks._seals.is_empty(),
			"시전 마법진: 준비하면 용사 발밑에 하나씩 써지고, 제자리 기술은 이어서 타고 · 멀리 떨어지는 기술과 터지지 않은 준비는 사그라듦")
	marks.clear()
	var plasma: RefCounted = battle._fx.plasma
	plasma.clear()
	for id: String in battle._fx.SKILL_FX.CAST:
		var spec: Array = battle._fx.SKILL_FX.CAST[id]
		plasma.cast(id, hero.global_position, 3.0, spec[1], hero, hero.cast_origin(), 0.1)
		plasma.pulse(id, hero.global_position, 3.0, spec[1], hero, true)
		plasma.halo(hero.global_position, 3.0, spec[1], 0.5, hero)
	plasma.volley(hero.global_position, 12, 0.02, 11.0, 8.0, Color.WHITE)
	for i: int in 40:
		plasma.hit(hero.global_position, Vector3.RIGHT, Color.WHITE, 2.0)
		plasma.puff(hero.global_position, Color.WHITE, 1.0)
	plasma.tick(0.08, cam, hero)
	var drawn: int = plasma._mesh.visible_instance_count
	var capped: bool = plasma.active() <= plasma.RUN_CAP and drawn > 0 and drawn <= plasma.CAP
	plasma.tick(3.0, cam, hero)
	check(capped and plasma.active() == 0 and plasma._mesh.visible_instance_count == 0,
			"불길 묶음: 모든 기술 · 적중 · 처치가 겹쳐도 상한(효과 %d · 판 %d) 안, 끝나면 그리기를 멈춤 (%d장)" % [plasma.RUN_CAP, plasma.CAP, drawn])
	foe.free()
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


func _open_battle(stage: String) -> Battle:
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman", "stage_id": stage })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	return battle


func _close_battle(battle: Battle) -> void:
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


## 첫 판 안내: 첫 스테이지를 못 깬 사람에게만, 시킨 일을 하면 넘어가고, 타워를 지으면 다시 안 나온다. 전투는 멈추지 않는다
func test_first_steps() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["story"] = { "stars": {}, "stage": "" }
	Profile.set_setting(FirstSteps.SEEN, false)
	var first := GameDB.stage_ids()[0]
	var battle := await _open_battle(first)
	check(battle.state == Battle.State.RUNNING and battle._hud.find_children("*", "FirstSteps", true, false).is_empty(), "첫 판 안내: 테스트 실행에서는 저절로 뜨지 않는다")
	check(FirstSteps.due(battle), "첫 판 안내: 첫 스테이지를 못 깼으면 띄울 차례")
	var guide := FirstSteps.show_on(battle)
	await get_tree().process_frame
	var seen: Array[String] = [guide.words.text]
	var hero := battle._players[0]
	hero.global_position += Vector3(0.0, 0.0, FirstSteps.WALKED + 1.2)
	guide._process(0.1)
	seen.append(guide.words.text)
	check(guide.step == FirstSteps.Step.FIGHT, "첫 판 안내: 움직이면 싸우기로")
	battle._wallet.add(60)
	Events.gold_changed.emit(battle._wallet.gold)
	guide._process(0.1)
	check(guide.step == FirstSteps.Step.BUILD and battle._hud.first_affordable() == battle._hud.build_bar.buttons["arrow"], "첫 판 안내: 지을 골드가 모이면 짓기로, 살 수 있는 첫 칸을 가리킨다")
	battle._hud.set_build_available(false)
	guide._process(0.1)
	seen.append(guide.words.text)
	battle._hud.set_build_available(true)
	guide._process(0.1)
	seen.append(guide.words.text)
	battle._hud.press_tower(0)
	guide._process(0.1)
	seen.append(guide.words.text)
	check(seen == ["move_keys", "fight", "build_off", "build", "build_again"].map(func(id: String) -> String: return Guide.keep(T.t("guide." + id))), "첫 판 안내: 지금 할 일을 그때그때 말한다")
	var band := guide.words.get_global_rect()
	var screen := get_viewport().get_visible_rect()
	check(screen.encloses(band) and band.position.y >= battle._hud.notices.band.get_global_rect().end.y - 1.0 and not band.intersects(battle._hud.build_bar.tray.get_global_rect())
			and not guide.mouse_filter == Control.MOUSE_FILTER_STOP, "첫 판 안내: 화면 안, 안내 띠 아래, 단추를 가리지 않는다")
	Events.tower_built.emit("arrow", 0)
	guide._process(0.1)
	check(guide.step == FirstSteps.Step.GUARD and bool(Profile.setting(FirstSteps.SEEN)) and not FirstSteps.due(battle), "첫 판 안내: 타워를 지으면 끝말만 남기고 다음부터 안 나온다")
	guide._process(FirstSteps.GUARD_SEC)
	check(guide.is_queued_for_deletion() and not get_tree().paused and battle.state == Battle.State.RUNNING, "첫 판 안내: 스스로 사라지고 전투는 한 번도 멈추지 않았다")
	await _close_battle(battle)
	Profile.set_setting(FirstSteps.SEEN, false)
	(Profile.data["story"] as Dictionary)["stars"] = { first: 1 }
	battle = await _open_battle(first)
	check(not FirstSteps.due(battle), "첫 판 안내: 이미 깬 사람에게는 안 나온다")
	await _close_battle(battle)
	Profile.data = saved
	Profile.save_now()


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
	Input.flush_buffered_events()


func _pad(button: JoyButton, down := true) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func test_battle_shortcuts() -> void:
	var battle := await _open_battle(GameDB.stage_ids()[0])
	var bar := battle._hud.build_bar
	_key(KEY_1)
	check(battle._hud.selected_tower() == "", "단축키: 골드가 모자란 칸은 숫자 키로 고를 수 없다")
	battle._wallet.add(500)
	Events.gold_changed.emit(battle._wallet.gold)
	var asked: Array[String] = []
	battle._hud.build_requested.connect(func(id: String) -> void: asked.append(id))
	_key(KEY_2)
	var picked := battle._hud.selected_tower()
	_key(KEY_2)
	check(picked == bar.row_ids()[1] and asked == [picked], "단축키: 숫자 키도 한 번 고르고 한 번 더 누르면 짓는다 (%s)" % picked)
	_key(KEY_TAB)
	var special := battle._hud.is_special_deck()
	_key(KEY_TAB)
	check(special and not battle._hud.is_special_deck(), "단축키: Tab 으로 일반 · 특별 타워를 바꾼다")
	_key(KEY_ESCAPE)
	var stopped := battle.state == Battle.State.PAUSED
	_key(KEY_ESCAPE)
	check(stopped and battle.state == Battle.State.RUNNING and not get_tree().paused, "단축키: Esc 로 멈추고 Esc 로 이어 한다")
	asked.clear()
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(Pad.active and Pad.driving() and not Pad._face.visible and battle._hud.selected_tower() == bar.row_ids()[0], "패드: 전투에서는 커서 없이 RB 로 첫 타워를 고른다")
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	var last := battle._hud.selected_tower()
	_pad(JOY_BUTTON_A)
	check(last == bar.row_ids().back() and asked == [last], "패드: LB 는 거꾸로 돌고 A 로 짓는다 (%s)" % last)
	_pad(JOY_BUTTON_START)
	await get_tree().process_frame
	check(battle.state == Battle.State.PAUSED and not Pad.driving() and Pad._face.visible, "패드: START 로 멈추면 커서가 나온다")
	_pad(JOY_BUTTON_B)
	Input.flush_buffered_events()
	await get_tree().process_frame
	check(battle.state == Battle.State.RUNNING and Pad.active, "패드: B 는 Esc 처럼 창을 닫고 이어 한다 (스스로 보낸 키에 패드 표시가 꺼지지 않는다)")
	_key(KEY_W)
	check(not Pad.active and Pad.stick() == Vector2.ZERO, "패드: 키보드를 쓰면 패드 표시가 꺼진다")
	await _close_battle(battle)
	check(not Pad.driving(), "패드: 전투를 나가면 다시 커서로")


## 패드 커서는 마우스로 누른 것과 똑같이 단추를 누른다 (화면마다 패드를 따로 만들지 않는다)
func test_pad_cursor() -> void:
	var button := Button.new()
	button.position = Vector2(200, 300)
	button.size = Vector2(160, 80)
	add_child(button)
	var clicks: Array[int] = []
	button.pressed.connect(func() -> void: clicks.append(1))
	await get_tree().process_frame
	_pad(JOY_BUTTON_DPAD_UP)
	Pad.move(button.get_global_rect().get_center() - Pad.cursor)
	Input.flush_buffered_events()
	button.grab_focus()
	_pad(JOY_BUTTON_A)
	Input.flush_buffered_events()
	var held := button.button_pressed or button.get_draw_mode() == BaseButton.DRAW_PRESSED
	_pad(JOY_BUTTON_A, false)
	Input.flush_buffered_events()
	check(held and clicks.size() == 1, "패드 커서: A 로 단추를 한 번만 누른다 — 포커스가 있어도 두 번 눌리지 않는다 (%d)" % clicks.size())
	Pad.move(Vector2(-99999, -99999))
	check(get_viewport().get_visible_rect().has_point(Pad.cursor), "패드 커서: 화면 밖으로 나가지 않는다")
	button.queue_free()
	_key(KEY_SHIFT)
	check(not Pad.active and not Pad._face.visible, "패드 커서: 키보드 · 마우스를 쓰면 사라진다")


func test_calm_setting() -> void:
	var was: Variant = Profile.setting("calm_fx")
	var kick := preload("res://game/battle/camera_kick.gd").new()
	kick.setup((GameDB.bal("fx", {}) as Dictionary).get("shake", {}))
	Profile.set_setting("calm_fx", true)
	kick.add(1.0, Vector2.RIGHT)
	check(kick.strength() == 0.0 and Calm.light() < 0.5, "흔들림 줄이기: 켜면 화면이 흔들리지 않고 번쩍임이 약해진다")
	Profile.set_setting("calm_fx", false)
	kick.add(1.0, Vector2.RIGHT)
	check(kick.strength() > 0.0 and Calm.light() == 1.0, "흔들림 줄이기: 끄면 원래대로")
	Profile.set_setting("calm_fx", was)
