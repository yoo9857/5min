## 용사 스킬
extends "res://tests/suite.gd"


## 무기 · 용사 스킬 표 · 강화: 모든 용사 · 무기의 스킬이 표에 있고, 패시브는 강화할수록 세지고, 강화는 코인 · 중복을 정확히 쓴다
func test_hero_skills() -> void:
	var refs_ok := true
	for table: Dictionary in [GameDB.classes, GameDB.weapons]:
		for id: String in table:
			for slot: String in HeroSkills.SLOTS:
				var sid := str((table[id] as Dictionary).get(slot, ""))
				refs_ok = refs_ok and (sid == "" or GameDB.skills.has(sid))
	var hero_full := GameDB.classes.keys().all(func(id: String) -> bool: return HeroSkills.of(GameDB.classes[id], 0).size() == 3)
	check(refs_ok and hero_full and GameDB.skills.size() >= 20, "스킬 표: 용사 · 무기의 스킬이 모두 표에 있고, 용사는 모두 패시브 1 + 자동 2 (%d종)" % GameDB.skills.size())
	var no_art: Array[String] = []
	for sid: String in GameDB.skills:
		if SkillArt.icon(sid) == null:
			no_art.append(sid)
	var fire := SkillArt.icon("fireball")
	check(no_art.is_empty() and fire != null and SkillArt.icon("fireball") == fire and SkillArt.icon("no_such_skill") == null,
			"스킬 아이콘: %d종 모두 그림이 있고 한 번 읽은 그림을 다시 씀, 없는 스킬은 그림 없이 (빠짐 %s)" % [GameDB.skills.size(), no_art])
	var keen: Dictionary = GameDB.skills["sharp_edge"]
	var low := float(HeroSkills.passive_mods(keen, 0)[0]["value"])
	var high := float(HeroSkills.passive_mods(keen, 10)[0]["value"])
	var opened := HeroSkills.of(GameDB.classes["swordsman"], 0).filter(func(s: Dictionary) -> bool: return bool(s["open"])).size()
	var opened_max := HeroSkills.of(GameDB.classes["swordsman"], 10).filter(func(s: Dictionary) -> bool: return bool(s["open"])).size()
	check(is_equal_approx(low, 1.08) and high > low and is_equal_approx(high, 1.0 + (low - 1.0) * (1.0 + float(keen["per_level"]) * 10)) and opened == 2 and opened_max == 3,
			"스킬 강화: 패시브 ×%.2f → +10 에서 ×%.2f, 자동 스킬은 처음 1개 · 강화하면 2개 열림" % [low, high])
	var wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	var gacha_book: Variant = Profile.data.get("gacha", {}).duplicate(true)
	var enhance_book: Variant = Profile.data.get("enhance", {}).duplicate(true)
	Profile.data["enhance"] = { "levels": {}, "spent": {} }
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	Profile.data["wallet"] = { "coins": 0, "gems": 0 }
	var w := "obsidian_greatsword"
	check(Enhance.check("weapon", w) == Enhance.ERR_COINS and Enhance.run("weapon", w) == Enhance.ERR_COINS and Enhance.level("weapon", w) == 0, "강화: 코인이 없으면 실패하고 아무것도 안 바뀜")
	Profile.data["wallet"] = { "coins": 1000000, "gems": 0 }
	var first_cost := Enhance.cost("weapon", w)
	var ran := 0
	while Enhance.run("weapon", w) == Enhance.OK:
		ran += 1
	check(ran == 2 and Enhance.check("weapon", w) == Enhance.ERR_DUPES and Profile.currency("coins") < 1000000 - first_cost,
			"강화: +3 으로 가려면 중복이 필요 (코인만으로 +%d 에서 멈춤)" % ran)
	for i: int in 7:
		Profile.gain("weapon", w)
	while Enhance.run("weapon", w) == Enhance.OK:
		ran += 1
	var claws := 0
	for need: Variant in (GameDB.bal("enhance.claws", {}) as Dictionary).values():
		claws += int(need)
	check(ran == 10 and Enhance.check("weapon", w) == Enhance.ERR_CLAWS, "강화: +11 부터는 용의 발톱이 필요 (없으면 +%d 에서 멈춤)" % ran)
	Profile.data["wallet"]["claws"] = claws
	while Enhance.run("weapon", w) == Enhance.OK:
		ran += 1
	check(Profile.currency("claws") == 0, "강화: +%d 까지 발톱 %d개" % [Enhance.max_level(), claws])
	check(Enhance.level("weapon", w) == Enhance.max_level() and Enhance.check("weapon", w) == Enhance.ERR_MAX and Profile.spent_dupes("weapon", w) == 6
			and Enhance.dupes_have("weapon", w) == 0, "강화: 중복 6개(+3 · +6 · +10)로 +%d 까지, 더는 안 올라감" % Enhance.level("weapon", w))
	check(Enhance.cost("character", "pyromancer") > Enhance.cost("character", "knight"), "강화: 높은 등급일수록 비쌈")
	var before := float(HeroLoadout.stats("swordsman", w)["damage"])
	Profile.data["enhance"] = { "levels": {}, "spent": {} }
	var plain := float(HeroLoadout.stats("swordsman", w)["damage"])
	var grown := float(HeroSkills.level_mods("weapon", Enhance.max_level(), Enhance.rarity("weapon", w)).filter(func(m: Dictionary) -> bool: return m["stat"] == "damage")[0]["value"])
	check(grown > 1.0 and before >= plain * grown - 0.001, "강화: 끝까지 올린 무기는 공격력이 등급의 성장률만큼 오름 (%.1f → %.1f, ×%.2f)" % [plain, before, grown])
	var climb := ["common", "rare", "epic", "legend"].map(func(grade: String) -> float: return HeroSkills.level_mods("weapon", 10, grade)[0]["value"])
	check(climb[0] < climb[1] and climb[1] < climb[2] and climb[2] < climb[3] and climb[3] < climb[0] * 1.15, "강화: 무기 성장률은 등급마다 조금씩만 높다 %s" % str(climb))
	Profile.data["wallet"] = wallet
	Profile.data["gacha"] = gacha_book
	Profile.data["enhance"] = enhance_book


## 전투: 자동 스킬이 조건대로 터진다 — 공격 N번마다 · 쿨타임마다 · 체력이 낮을 때, 효과(주변 피해 · 회복 · 광폭)가 실제로 들어간다
func test_skill_runner() -> void:
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var hero: Player = battle._players[0]
	var runner: SkillRunner = battle._skills
	check(runner != null and runner.skill_count() >= 1, "스킬: 전투 용사에게 열린 자동 스킬이 붙음 (%d개)" % runner.skill_count())
	var fired: Array[String] = []
	var heard := func(id: String, _at: Vector3, _r: float) -> void: fired.append(id)
	Events.hero_skill_fired.connect(heard)
	var whirl := { "id": "whirl", "def": GameDB.skills["whirl"], "level": 0, "count": 0, "clock": 0.0, "lock": 0.0 }
	runner._runs = [whirl]
	var period := float(GameDB.skills["whirl"]["every"]) * float(hero.stats["attack_interval"])
	hero.attacked.emit()
	runner.advance(period * 0.5)
	var half_left := float(runner.timers()[0][1])
	hero.attacked.emit()
	var early := fired.size()
	runner.advance(period)
	var waiting := float(runner.timers()[0][1])
	var idle := fired.size()
	hero.attacked.emit()
	check(early == 0 and idle == 0 and half_left > 0.0 and is_zero_approx(waiting) and fired == ["whirl"],
			"스킬: 공격 횟수 스킬은 시간으로 충전 — 공격이 없어도 타이머가 흘러 0 에서 준비로 기다리고, 준비 전 공격엔 조용, 준비 뒤 다음 공격에 터짐 (반쯤 %.1f초 남음)" % half_left)
	var meteor := { "id": "earth_slam", "def": GameDB.skills["earth_slam"], "level": 0, "count": 0, "clock": 0.0, "lock": 0.0 }
	runner._runs = [meteor]
	runner._process(float(GameDB.skills["earth_slam"]["every"]) + 0.01)
	check(fired.size() == 2 and fired[1] == "earth_slam", "스킬: 쿨타임 스킬은 그 초가 지나면 터짐")
	var cure := { "id": "second_wind", "def": GameDB.skills["second_wind"], "level": 0, "count": 0, "clock": 0.0, "lock": 0.0 }
	runner._runs = [cure]
	hero.hp = float(hero.stats["max_hp"]) * 0.2
	var low_hp := hero.hp
	runner._process(0.016)
	var healed := hero.hp
	runner._process(0.016)
	check(healed > low_hp and fired.size() == 3, "스킬: 체력이 낮으면 '재기'로 회복 (%.0f → %.0f), 잠금 시간 동안은 다시 안 터짐" % [low_hp, healed])
	var speed := hero.attack_interval()
	var cry := { "id": "battle_cry", "def": GameDB.skills["battle_cry"], "level": 0, "count": 0, "clock": 0.0, "lock": 0.0 }
	runner.fire(cry)
	var fast := hero.attack_interval()
	runner._runs = []
	runner._process(float(GameDB.skills["battle_cry"]["duration"]) + 0.1)
	check(fast < speed and is_equal_approx(hero.attack_interval(), speed), "스킬: '함성' 동안 공격이 빨라졌다가 끝나면 원래대로 (%.2f → %.2f → %.2f)" % [speed, fast, hero.attack_interval()])
	var own_interval := float(hero.stats["attack_interval"])
	hero.stats["attack_interval"] = 0.1
	runner.fire(cry)
	var capped := hero.attack_interval()
	runner._process(float(GameDB.skills["battle_cry"]["duration"]) + 0.1)
	var after_cap := hero.attack_interval()
	hero.stats["attack_interval"] = own_interval
	check(is_equal_approx(capped, 0.08) and is_equal_approx(after_cap, 0.1),
			"스킬: 광폭이 공격 간격 하한(0.08초)에 걸려도 끝나면 정확히 원래 빠르기로 (%.2f → %.2f → %.2f)" % [0.1, capped, after_cap])
	var twins := SkillRunner.new()
	battle.add_child(twins)
	var void_def: Dictionary = GameDB.skills["void_burst"]
	var loadout: Array[Dictionary] = [
		{ "id": "void_burst", "def": void_def, "level": 0, "open": true },
		{ "id": "star_rain", "def": GameDB.skills["star_rain"], "level": 0, "open": true },
		{ "id": "void_burst", "def": void_def, "level": 2, "open": true, "from": "weapon", "weapon": "void_scepter" },
		{ "id": "ring_shot", "def": GameDB.skills["ring_shot"], "level": 0, "open": true, "from": "weapon", "weapon": "starlight_staff" }]
	twins.setup(hero, loadout)
	var rows := twins.timers()
	var before := fired.size()
	var radii: Array[float] = []
	var measured := func(id: String, _at: Vector3, r: float) -> void: radii.append(r)
	var chord_before := int(Sfx.played.get("resonance", 0))
	Sfx._last_ms.erase("resonance")
	Events.hero_skill_fired.connect(measured)
	twins.fire(twins._runs[0])
	Events.hero_skill_fired.disconnect(measured)
	var chord_after := int(Sfx.played.get("resonance", 0))
	var reach := float(void_def.get("radius", 0.0)) * float(GameDB.bal("hero_skills.resonance.reach", 1.0))
	check(twins.skill_count() == 3 and twins.is_resonant("void_burst") and not twins.is_resonant("star_rain") and int(twins._runs[0]["level"]) == 2
			and rows.size() == 3 and bool(rows[0][4]) and str(rows[2][3]) == "weapon" and str(rows[2][5]) == "starlight_staff"
			and fired.size() == before + 1 and radii.size() == 1 and is_equal_approx(radii[0], reach),
			"공명 필살기: 용사 · 무기가 같은 스킬이면 하나로 합쳐 한 번만 터지고 (강화는 높은 쪽) 범위가 넓어짐, 다른 무기 스킬은 그대로 (%d칸)" % twins.skill_count())
	Sfx._last_ms.erase("resonance")
	Events.hero_skill_fired.emit("star_rain", hero.global_position, 1.0)
	check(chord_after == chord_before + 1 and int(Sfx.played.get("resonance", 0)) == chord_after,
			"공명 필살기: 터질 때 스킬 소리 위에 공명음이 한 번 겹치고, 공명이 아닌 스킬엔 안 난다")
	var dock: HudHeroDock = battle._hud.hero
	dock._bind_auto_skills(rows)
	await get_tree().process_frame
	var slots := dock.skill_buttons
	var spread := slots[0].size.x > slots[1].size.x and slots[3].is_empty() and not slots[3].visible
	for i: int in 3:
		for j: int in range(i + 1, 3):
			spread = spread and not slots[i].get_global_rect().intersects(slots[j].get_global_rect())
	check(slots[0].resonance and slots[0].badge == null and not slots[1].resonance and slots[1].badge == null and slots[2].badge != null and spread,
			"전투 기술 칸: 공명 필살기가 모서리 큰 칸, 용사 스킬 다음 무기 스킬(무기 그림 표시), 빈 칸은 숨기고 서로 안 겹침")
	var calm_at_bind := not slots[0].is_popping() and not slots[1].is_popping()
	Events.hero_skill_fired.emit("void_burst", hero.global_position, 1.0)
	check(calm_at_bind and slots[0].is_popping() and not slots[1].is_popping(),
			"전투 기술 칸: 칸을 끼울 때는 튀지 않고, 그 스킬이 실제로 터질 때만 그 칸이 톡 튐")
	twins.queue_free()
	var cure_rows: Array[Array] = [["second_wind", 0.0, 20.0, "character", false, "", "low_hp"]]
	dock._bind_auto_skills(cure_rows)
	dock.skill_buttons[0].set_cooldown(0.0, 20.0)
	var heart_waiting := dock.skill_buttons[0].is_waiting_condition()
	dock.skill_buttons[0].set_cooldown(12.0, 20.0)
	check(heart_waiting and dock.skill_buttons[0].condition == "low_hp" and not dock.skill_buttons[0].is_waiting_condition(),
			"전투 기술 칸: 체력 조건 스킬은 기다리는 동안 준비 빛 대신 하트, 쓴 뒤 잠금 시간엔 남은 초")
	var same := SkillRunner.new()
	battle.add_child(same)
	same.setup(hero, [{ "id": "whirl", "def": GameDB.skills["whirl"], "level": 0, "open": true },
		{ "id": "whirl", "def": GameDB.skills["whirl"], "level": 0, "open": true }])
	check(same.skill_count() == 1 and not same.is_resonant("whirl"), "공명 필살기: 용사와 무기 사이에서만 — 같은 쪽에 같은 스킬이 두 번 있으면 하나만 (공명 아님)")
	same.queue_free()
	var charging := { "id": "whirl", "def": GameDB.skills["whirl"], "level": 0, "charge": 0.0, "clock": 0.0, "lock": 0.0 }
	runner._runs = [charging]
	var whirl_period := float(GameDB.skills["whirl"]["every"]) * float(hero.stats["attack_interval"])
	runner.advance(whirl_period * 0.6)
	var row_before: Array = runner.timers()[0]
	hero.apply_modifier("attack_interval", "mul", 0.5)
	runner.advance(0.0)
	var row_fast: Array = runner.timers()[0]
	hero.apply_modifier("attack_interval", "mul", 2.0)
	var row_after: Array = runner.timers()[0]
	check(is_equal_approx(float(row_before[1]) / float(row_before[2]), float(row_after[1]) / float(row_after[2]))
			and is_equal_approx(float(row_before[1]) / float(row_before[2]), float(row_fast[1]) / float(row_fast[2])) and float(row_fast[1]) < float(row_before[1]),
			"스킬: 공격 횟수 스킬의 충전은 비율이라 광폭(공격 간격 변화)이 시작 · 끝나도 진행도가 줄지 않음")
	for m: Node in get_tree().get_nodes_in_group("monsters"):
		m.remove_from_group("monsters")
	var bolt := { "id": "lightning", "def": GameDB.skills["lightning"], "level": 0, "charge": 0.0, "clock": 0.0, "lock": 0.0 }
	runner._runs = [bolt]
	var shots := fired.size()
	runner.advance(float(GameDB.skills["lightning"]["every"]) + 0.5)
	runner.advance(1.0)
	check(fired.size() == shots and is_zero_approx(float(runner.timers()[0][1])) and is_equal_approx(float(bolt["clock"]), float(GameDB.skills["lightning"]["every"])),
			"스킬: 쿨타임 일격 스킬은 표적이 없으면 헛치지 않고 준비된 채 기다림 (쿨타임이 날아가지 않음)")
	Events.hero_skill_fired.disconnect(heard)
	_check_skill_fx(battle._fx, hero)
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


func _check_skill_fx(fx: BattleFx, hero: Player) -> void:
	var layer := fx.skill_fx
	var modes := {}
	var missing: Array[String] = []
	layer.clear()
	for id: String in GameDB.skills:
		var def: Dictionary = GameDB.skills[id]
		if def.get("kind") != "auto":
			continue
		if not layer.CAST.has(id) or not Sfx._streams.has("skill_" + id):
			missing.append(id)
			continue
		modes[layer.CAST[id][0]] = true
		layer.cast(id, hero.global_position, float(def["radius"]), hero)
	check(missing.is_empty() and modes.size() == layer.CAST.size(), "전투 연출: 자동 스킬별 고유 문양과 음원, 누락 %s" % str(missing))
	for i: int in 72:
		layer.critical(hero.global_position)
		layer.contact("slime", hero.global_position + Vector3.RIGHT * i, hero.global_position)
	layer.tick(0.23)
	layer.tick(0.0)
	check(layer._floor.visible_instance_count == layer.CAP and layer._air.visible_instance_count > 0
			and layer._air.visible_instance_count <= layer._air.instance_count, "전투 연출: 스킬 중첩과 72개 동시 적중 시에도 표시량 상한 유지")
	layer.tick(1.5)
	layer.tick(0.0)
	check(layer._air.visible_instance_count == 0 and layer._floor.visible_instance_count == 0,
			"전투 연출: 종료 뒤 지면·공중의 잔상 제거")
	_check_scenes(fx, hero)
	_check_spirits(fx, hero)
	_check_beds(fx, hero)
	_check_fates(fx)
	var enemy := Monster.new()
	add_child(enemy)
	var pos := hero.global_position + Vector3.RIGHT * 1.7
	enemy.spawn("slime", GameDB.get_monster("slime"), pos, 10.0, PackedVector2Array(), 0.0, hero._layout)
	enemy._swing(Vector3.LEFT, 0.06)
	var poised := enemy._sprite.offset.x > 0.0 and enemy._sprite.scale.y < 1.0
	enemy._swing_age = 0.0
	enemy._swing(Vector3.LEFT, 1.0)
	var lunged := enemy._sprite.offset.x < 0.0 and enemy.global_position == pos
	enemy._swing_age = 0.3
	enemy._swing(Vector3.LEFT, 0.7)
	check(poised and lunged and enemy._sprite.scale.is_equal_approx(Vector3.ONE), "적 공격 예비 동작과 내딛기: 제자리에서 그림만 움직이고 복귀")
	enemy.take_damage(1.0, hero, true, Color.SKY_BLUE, pos)
	enemy._update_flash(0.055)
	var moved := enemy._sprite != null and enemy._sprite.offset.x > 0.0 and enemy.global_position == pos
	enemy._update_flash(0.30)
	check(moved and enemy._sprite.offset.x == 0.0 and enemy._sprite.scale.is_equal_approx(Vector3.ONE),
			"스킬 피격: 시전자 반대쪽으로 그림만 밀리고 충돌 좌표를 유지하며 복귀")
	enemy.free()
	if hero._attack_fx != null:
		hero._attack_fx.hit(hero.global_position, Vector3.RIGHT, Color.WHITE)
		var flashed := hero._attack_fx.visible_instance_count > 0
		hero._attack_fx.tick(1.0)
		check(flashed and hero._attack_fx.visible_instance_count == 0, "전투 연출: 용사 공격 적중광이 사라지면 그리기를 멈춤")


## 기술의 장면(data/config/skill_fx.json): 자동 스킬마다 있고, 조각을 겹겹이 불러도 상한 안이며, 끝나면 하나도 남지 않는다
func _check_scenes(fx: BattleFx, hero: Player) -> void:
	var scenes := fx.plasma
	var bare: Array[String] = []
	for id: String in fx.SKILL_FX.CAST:
		var def := scenes.spec_of(id)
		if (def.get("cast", []) as Array).is_empty() or (SkillRunner.plan(id).size() > 1 and not (def.has("pulse") or def.has("main"))):
			bare.append(id)
	check(bare.is_empty(), "기술 장면: 자동 스킬마다 터지는 순간과 뒤따르는 타격의 조각이 있음, 누락 %s" % str(bare))
	scenes.clear()
	for i: int in 8:
		scenes.cast("frost_nova", hero.global_position, 4.0, Color.SKY_BLUE, hero, hero.cast_origin(), 0.0)
		scenes.pulse("frost_nova", hero.global_position, 4.0, Color.SKY_BLUE, hero, true)
	scenes.cast("meteor", hero.global_position, 3.0, Color.ORANGE, hero, hero.cast_origin(), 0.12)
	var stood: int = scenes.matter.shown()
	scenes.tick(0.2, null, hero)
	var drawn: int = scenes.matter._mesh.visible_instance_count
	for i: int in 60:
		scenes.tick(0.1, null, hero)
	check(stood > 0 and stood <= scenes.matter.CAP and drawn > 0 and drawn <= scenes.matter.CAP and scenes.matter.shown() == 0
			and scenes.matter._mesh.visible_instance_count == 0 and scenes.active() == 0,
			"기술 장면: 솟는 물체는 상한 %d개 안 (%d개), 끝나면 모두 부서져 사라짐" % [scenes.matter.CAP, stood])


## 수호령 · 분신과 화면 반응: 설정이 부르는 그림이 모두 있고, 끝나면 사라지며, 어두워진 전장과 당겨진 화면은 제자리로 돌아온다
func _check_spirits(fx: BattleFx, hero: Player) -> void:
	var scenes := fx.plasma
	var lost: Array[String] = []
	var called := 0
	for id: String in fx.SKILL_FX.CAST:
		for moment: String in ["cast", "pulse", "main"]:
			for part: Dictionary in scenes.spec_of(id).get(moment, []):
				if str(part["kind"]) == "spirit":
					called += 1
					if not scenes.spirits.LOOKS.has(str(part.get("look", ""))):
						lost.append(id)
	var silent: Array[String] = []
	var sounds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/sfx.json"))["sounds"]
	for id: String in fx.SKILL_FX.CAST:
		var late := SkillRunner.main_pulse(id) > 0 or SkillRunner.lead(id) > 0.0
		var landing: Dictionary = sounds.get("land_" + id, {})
		if not late and (scenes.spec_of(id).has("main") or (not landing.is_empty() and not bool(landing.get("follow", false)))):
			silent.append(id)
	check(silent.is_empty(), "결정타: 준비한 결정타 장면 · 소리가 실제로 나오는 시간표임, 한 번도 안 나오는 기술 %s" % str(silent))
	check(called >= 8 and lost.is_empty(), "수호령: 기술이 부르는 그림이 모두 있음 (%d), 없는 것 %s" % [called, str(lost)])
	scenes.clear()
	for i: int in scenes.spirits.CAP + 6:
		scenes.cast("battle_cry", hero.global_position, 2.4, Color.GOLD, hero, hero.cast_origin(), 0.0)
	var most: int = scenes.spirits.shown()
	scenes.dusk.rested()
	scenes.darken("void_burst", hero.global_position, 4.0, Color.PURPLE, 0.1)
	scenes.dusk.tick(0.2)
	var dark: float = scenes.dusk.level().x
	scenes.wash("void_burst", hero.global_position, 4.0, Color.PURPLE)
	var lit: float = scenes.dusk.level().y
	for i: int in 60:
		scenes.tick(0.1, null, hero)
	check(most == scenes.spirits.CAP and scenes.spirits.shown() == 0 and dark > 0.1 and lit > 0.1 and scenes.dusk.level() == Vector2.ZERO,
			"수호령 · 전장의 빛: 상한 %d개, 어두워졌다(%.2f) 물들고(%.2f) 모두 돌아옴" % [most, dark, lit])
	scenes.duel = true
	var veil: Vector2 = scenes.spirits.veil
	scenes.duel = false
	check(veil.x < 0.8 and veil.y < 0.8 and scenes.spirits.veil == Vector2.ONE, "보스전의 수호령: 예고선을 가리지 않게 크기 %.2f · 짙기 %.2f 로 줄고, 다른 전투는 그대로" % [veil.x, veil.y])
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 47.0
	fx.kick.draw_in(1.0)
	fx.kick.tick(0.05, cam)
	var pulled := cam.fov
	for i: int in 20:
		fx.kick.tick(0.05, cam)
	check(pulled < 47.0 and is_equal_approx(cam.fov, 47.0), "결정타의 화면 당김: %.1f 도까지 좁아졌다 제자리" % pulled)
	cam.free()


## 솟는 물체의 발밑: 물질마다 땅이 바뀌고, 아무리 겹쳐도 상한 안이며, 끝나면 제 모습으로 돌아온다
func _check_beds(fx: BattleFx, hero: Player) -> void:
	var scenes := fx.plasma
	scenes.clear()
	for i: int in 9:
		for id: String in ["frost_nova", "earth_slam", "thorns", "void_burst", "ink_brush"]:
			scenes.pulse(id, hero.global_position, 4.0, Color.WHITE, hero, true)
	var most: int = scenes.beds.shown()
	scenes.tick(0.05, null, hero)
	var stones: int = scenes.matter.shown()
	for i: int in 50:
		scenes.tick(0.1, null, hero)
	var missing: Array[String] = []
	for made: String in scenes.matter.ROWS:
		if not scenes.beds.KINDS.has(made):
			missing.append(made)
	check(most == scenes.beds.CAP and stones == scenes.matter.CAP and scenes.beds.shown() == 0 and scenes.matter.shown() == 0 and missing.is_empty(),
			"솟는 물체의 땅: 발밑마다 바닥이 바뀌고(상한 %d) 물체와 함께 모두 돌아옴, 바닥이 없는 물질 %s" % [most, str(missing)])


## 속성: 기술의 속성마다 물드는 색 · 쓰러지는 모습 · 흩어지는 조각이 있고, 그 속성으로 쓰러진 마물도 제 시간에 사라진다
func _check_fates(fx: BattleFx) -> void:
	var gaps: Array[String] = []
	for id: String in fx.SKILL_FX.STYLE.FATE:
		var fate := str(fx.SKILL_FX.STYLE.FATE[id])
		if not Monster.FATE.DEATH.has(fate) or not fx.plasma._fates.has(fate) or Monster.FATE.death(StringName(fate), 0.5, Vector2.RIGHT, 1.0).size() != 4:
			gaps.append(id)
	check(gaps.is_empty(), "속성: 기술마다 쓰러지는 모습과 흩어지는 조각이 있음, 빠진 것 %s" % str(gaps))
	var ids: Array = GameDB.monsters.keys().filter(func(key: String) -> bool: return not bool(GameDB.monsters[key].get("is_boss", false)))
	var seen: Array[StringName] = []
	var note := func(fate: StringName, _at: Vector3, _height: float, _push: Vector3) -> void: seen.append(fate)
	Events.monster_fell.connect(note)
	var stuck: Array[String] = []
	for fate: String in Monster.FATE.DEATH:
		var foe := Monster.new()
		add_child(foe)
		foe.spawn(str(ids[0]), GameDB.monsters[ids[0]], Vector3.ZERO, 1.0)
		foe.take_damage(99999.0, self, true, Color.WHITE, Vector3(1.0, 0.0, 0.0), 1.0, StringName(fate))
		var dying := foe._dying > 0.0 and not foe.is_alive()
		foe._physics_process(float(Monster.FATE.DEATH[fate]) * 0.5)
		var tint := foe._sprite.modulate if foe._sprite != null else Color.WHITE
		if not dying or is_nan(tint.r) or foe._sprite.scale.x <= 0.0 or not is_finite(foe._sprite.offset.y):
			stuck.append(fate)
		foe.on_despawn()
		foe.queue_free()
	Events.monster_fell.disconnect(note)
	check(stuck.is_empty() and seen.size() == Monster.FATE.DEATH.size(), "속성: 쓰러진 마물이 제 모습으로 사라짐 %d가지, 잘못 %s" % [seen.size(), str(stuck)])


## 오로라: 용의 비늘 + 코인으로 한 단계씩, 용사와 무기가 저마다 공격력 · 체력을 올린다. 모자라면 아무것도 바뀌지 않는다
func test_aura() -> void:
	var kept: Dictionary = (Profile.data as Dictionary).duplicate(true)
	Profile.data["enhance"] = { "levels": {}, "spent": {}, "aura": {} }
	var cls := "swordsman"
	var weapon := GameDB.starter_weapon(cls)
	var plain := HeroLoadout.stats(cls, weapon)
	var scales := 0
	var coins := 0
	for i: int in Aura.max_step():
		scales += int(GameDB.bal("aura.scales", [])[i])
		coins += int(GameDB.bal("aura.coins", [])[i])
	Profile.data["wallet"] = { "coins": coins * 2, "gems": 0, "claws": 0, "scales": 0 }
	check(Aura.run("character", cls) == Aura.ERR_SCALES and Aura.step("character", cls) == 0 and Profile.currency("coins") == coins * 2, "오로라: 비늘이 없으면 실패하고 그대로")
	Profile.data["wallet"] = { "coins": 0, "gems": 0, "claws": 0, "scales": scales * 2 }
	check(Aura.run("character", cls) == Aura.ERR_COINS and Profile.currency("scales") == scales * 2, "오로라: 코인이 없어도 그대로")
	Profile.data["wallet"]["coins"] = coins * 2
	for pool: String in Aura.POOLS:
		var id := cls if pool == "character" else Aura.SHARED
		while Aura.run(pool, id) == Aura.OK:
			pass
		check(Aura.check(pool, id) == Aura.ERR_MAX, "오로라: %s %d단계까지" % [pool, Aura.step(pool, id)])
	check(Profile.currency("scales") == 0 and Profile.currency("coins") == 0, "오로라: 둘 다 끝까지 = 비늘 %d · 코인 %d" % [scales * 2, coins * 2])
	var grown := HeroLoadout.stats(cls, weapon)
	for stat: String in GameDB.bal("aura.stats", {}):
		var each := 1.0 + float(GameDB.bal("aura.stats." + stat, 0.0)) * Aura.max_step()
		check(is_equal_approx(float(grown[stat]), float(plain[stat]) * each * each), "오로라: %s %.2f → %.2f" % [stat, plain[stat], grown[stat]])
	var others := HeroLoadout.stats("mage", "inferno_core")
	Profile.data["enhance"]["aura"].erase(Aura.STRIKE)
	var alone := HeroLoadout.stats("mage", "inferno_core")
	check(float(others["damage"]) > float(alone["damage"]) and Aura.check(Aura.STRIKE, "swordsman") == Aura.ERR_LOCKED, "타격 축복: 다른 용사 · 다른 무기도 함께 받는다 (%.2f → %.2f)" % [alone["damage"], others["damage"]])
	var everything := Profile.unlock_all
	Profile.unlock_all = false
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	var locked := "pyromancer"
	check(Profile.has("character", locked) or Aura.run("character", locked) == Aura.ERR_LOCKED, "오로라: 가지지 않은 용사는 못 올림")
	Profile.unlock_all = everything
	Profile.data = kept


## 예전 세이브의 무기 오로라: 쓴 비늘 · 코인이 우편 한 통으로 돌아오고, 다시 켜도 더 오지 않는다
func test_weapon_aura_refund() -> void:
	var kept: Dictionary = (Profile.data as Dictionary).duplicate(true)
	Profile.data["enhance"]["aura"] = { "character": { "swordsman": 2 }, "weapon": { "dawn_saber": 3, "inferno_core": 1 } }
	var mails := func() -> Array: return (Profile._mailbox()["items"] as Array).filter(func(m: Dictionary) -> bool: return m["kind"] == "aura")
	for i: int in 2:
		Aura.retire_weapons()
	var row: Array = GameDB.bal("aura.scales", [])
	var gold: Array = GameDB.bal("aura.coins", [])
	var box: Array = mails.call()
	check(box.size() == 1 and int(box[0]["scales"]) == int(row[0]) * 2 + int(row[1]) + int(row[2]) and int(box[0]["coins"]) == int(gold[0]) * 2 + int(gold[1]) + int(gold[2]), "무기 오로라: 쓴 재료를 우편 한 통으로 모두 돌려준다")
	check(Profile.data["enhance"]["aura"] == { "character": { "swordsman": 2 } }, "무기 오로라: 자리는 비우고 몸 오로라는 그대로 둔다")
	Profile.data = kept


## 오로라 빛: 단계가 있을 때만 붙고, 용사를 바꾸거나 단계가 올라도 앞의 빛이 남지 않는다
func test_aura_light() -> void:
	var preview := HeroPreview.new()
	preview.size = Vector2(300, 300)
	add_child(preview)
	preview.aura_view = 0
	preview.show_hero("swordsman", "")
	check(preview.aura == null, "오로라 빛: 0단계는 붙지 않음")
	preview.aura_view = 3
	var count := func() -> int: return preview.find_children("*", "MeshInstance2D", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion() and not n.get_parent().is_queued_for_deletion()).size()
	preview.show_hero("swordsman", "")
	var once: int = count.call()
	for i: int in 4:
		preview.show_hero("mage" if i % 2 == 0 else "swordsman", "")
		await get_tree().process_frame
	check(once == 1 and count.call() == once, "오로라 빛: 용사를 바꿔도 몸 빛은 하나 (%d → %d)" % [once, count.call()])
	var levels: Dictionary = Profile.data["enhance"]["levels"]
	var kept := levels.duplicate(true)
	levels["weapon"] = { "inferno_core": 15 }
	preview.aura_view = 0
	preview.show_hero("mage", "inferno_core")
	var glow: ShaderMaterial = preview.aura._edge.material if preview.aura != null and preview.aura._edge != null else null
	var tone: Color = HeroLook.glow_of(GameDB.weapons["inferno_core"])[0]
	check(glow != null and preview.aura._fire == null and (glow.get_shader_parameter("blade_tone") as Vector3).is_equal_approx(Vector3(tone.r, tone.g, tone.b)) and glow.get_shader_parameter("blade_halo") != null,
			"강화의 빛: 오로라가 없어도 강화한 무기는 제 색으로 빛난다 (그림이 기본 무기여도 장착한 무기의 색)")
	Profile.data["enhance"]["levels"] = kept
	preview.queue_free()


func test_aura_lamp() -> void:
	const Lamp := preload("res://game/entities/aura_lamp.gd")
	const Burst := preload("res://game/entities/aura_burst.gd")
	var world := Node3D.new()
	add_child(world)
	var foes: Array[Monster] = []
	for i: int in 3:
		var foe := Monster.new()
		world.add_child(foe)
		foe.spawn("slime", GameDB.get_monster("slime"), Vector3(i * 4.0, 0.0, 0.0), 1.0, PackedVector2Array(), 0.0, null)
		foe._sprite.set_alpha(1.0)
		foes.append(foe)
	var lamp := Lamp.new(3, 5.0)
	var lit := func() -> Array: return foes.map(func(foe: Monster) -> bool: return foe._sprite.material_overlay != null)
	lamp.follow(get_tree(), 1.0, Vector3.ZERO, 1.0)
	check(lit.call() == [true, true, false], "등불: 닿는 거리 안의 마물만 물든다 %s" % str(lit.call()))
	lamp.follow(get_tree(), 1.0, Vector3(8.0, 0.0, 0.0), 1.0)
	check(lit.call() == [false, true, true], "등불: 용사가 옮겨 가면 멀어진 마물의 빛은 꺼진다 %s" % str(lit.call()))
	foes[1]._sprite.set_alpha(0.5)
	lamp.follow(get_tree(), 0.0, Vector3(8.0, 0.0, 0.0), 1.0)
	check(foes[1]._sprite.material_overlay == null, "등불: 흐릿한 마물에는 씌우지 않는다 (뒤의 빛이 비친다)")
	foes[2].free()
	lamp.follow(get_tree(), 1.0, Vector3(8.0, 0.0, 0.0), 0.0)
	lamp.clear()
	check(foes[0]._sprite.material_overlay == null and foes[1]._sprite.material_overlay == null, "등불: 꺼지면 아무 마물에도 남지 않는다")
	var burst := Burst.new()
	burst.setup(world)
	for i: int in Burst.COUNT * 2:
		burst.strike(Vector3.ZERO, 1.0, Color.RED, 1.0, i % 3 == 0)
	check(burst.visible_instance_count == Burst.COUNT, "타격 불꽃: 아무리 많이 맞혀도 %d개를 돌려 쓴다" % Burst.COUNT)
	burst.tick(Burst.SEC + 0.01)
	check(burst.visible_instance_count == 0, "타격 불꽃: 다 타면 그리지 않는다")
	const Bless := preload("res://game/entities/strike_bless.gd")
	var bless := Bless.new()
	bless.setup(world, 3)
	for i: int in Bless.COUNT * 2:
		bless.strike(Vector3.ZERO, 1.0, i % 3 == 0, 0.0)
	check(bless.visible_instance_count == Bless.COUNT and Bless.SIZE[0] < Bless.SIZE[1] and Bless.SIZE[1] < Bless.SIZE[2], "타격 축복: 단계마다 커지고, 아무리 많이 맞혀도 %d개를 돌려 쓴다" % Bless.COUNT)
	check(bless._seal.visible_instance_count == 1, "타격 축복: 한 순간에 여럿을 맞혀도 땅의 문장은 하나만 새긴다")
	bless.tick(Bless.Seal.SEC + 0.01)
	check(bless.visible_instance_count == 0 and bless._seal.visible_instance_count == 0, "타격 축복: 다 타면 불꽃도 문장도 그리지 않는다")
	check(Bless.top_of(3, true) > Bless.top_of(3, false) and Bless.top_of(2, true) == Bless.top_of(1, false), "타격 축복: 3단계의 마무리 일격만 하늘까지 빛기둥이 선다")
	world.queue_free()


func test_aura_trail() -> void:
	const Trail := preload("res://game/entities/aura_trail.gd")
	for step: int in [2, 3]:
		var trail := Trail.new()
		add_child(trail)
		trail.setup(1.5, step, 1.0)
		var live := func() -> int: return Array(trail._ages).filter(func(age: float) -> bool: return age < 1.0).size()
		var at := Vector3(10.0, 0.0, 10.0)
		for i: int in 30:
			trail.follow(1.0 / 30.0, at, false, true)
		var still: int = live.call()
		check((still == 0) if step == 2 else still >= 12, "오로라 불자락: 서 있을 때 %d단계 = %d개 (2단계는 없고 3단계는 발밑을 돈다)" % [step, still])
		for i: int in 90:
			at.x += 9.0 / 30.0
			trail.follow(1.0 / 30.0, at, true, true)
		var run: int = live.call()
		var oldest := Array(trail._ages).filter(func(age: float) -> bool: return age < 1.0).max() as float
		check(run > still and run < trail._ages.size() and oldest > 0.9, "오로라 불자락: 달린 자리에 남고, 다 스러지기 전에 자리를 빼앗기지 않는다 (%d / %d)" % [run, trail._ages.size()])
		for i: int in 31:
			trail.follow(1.0 / 30.0, at, true, false)
		check(live.call() == 0, "오로라 불자락: 용사가 쓰러지면 새로 서지 않고 모두 스러진다")
		trail.queue_free()


func test_glow_power() -> void:
	var from := int(GameDB.bal("equip.enhance_glow.from", 5))
	var last := 0.0
	var climbs := true
	for level: int in range(from, Enhance.max_level() + 1):
		var now := AuraLook.power(level)
		climbs = climbs and now > last
		last = now
	check(AuraLook.power(from - 1) == 0.0 and climbs and is_equal_approx(last, 1.0), "강화의 빛: +%d 부터 보이고 단계마다 짙어져 끝에서 1" % from)


func test_weapon_halo() -> void:
	var path := "res://art/weapons/dawn_saber.png"
	var first := WeaponHalo.of(ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D, Vector2(0.2, 0.7), 0.26)
	var kept := WeaponHalo._made.size()
	var loaded := load(path) as Texture2D
	WeaponHalo.of(loaded, Vector2(0.2, 0.7), 0.26)
	var again := WeaponHalo.of(loaded, Vector2(0.2, 0.7), 0.26)
	check(first != null and again == WeaponHalo.of(load(path) as Texture2D, Vector2(0.2, 0.7), 0.26) and WeaponHalo._made.size() <= kept + 1,
			"무기 번짐: 같은 무기는 한 번만 만들고, 그림을 다시 읽어도 쌓이지 않는다")


## 셰이더의 값 이름이 포함 파일의 식 안 변수와 겹치면, 식이 그 값을 읽어 빛이 꺼진다
func test_light_names() -> void:
	var shared := FileAccess.get_file_as_string("res://game/entities/aura_light.gdshaderinc")
	var clash: Array[String] = []
	for path: String in ["res://game/entities/aura_light.gdshader", "res://game/ui/aura_light_2d.gdshader", "res://game/ui/sanctum_stage.gdshader", "res://game/ui/aura_orb.gdshader", "res://game/entities/aura_trail.gdshader", "res://game/entities/aura_burst.gdshader", "res://game/entities/strike_bless.gdshader", "res://game/ui/strike_bless_2d.gdshader", "res://game/entities/strike_seal.gdshader", "res://game/ui/strike_seal_2d.gdshader", "res://game/ui/radiance_dawn.gdshader", "res://game/ui/radiance_link.gdshader", "res://game/ui/radiance_ring.gdshader", "res://game/ui/radiance_rite.gdshader", "res://game/ui/radiance_warp.gdshader", "res://game/ui/radiance_beast.gdshader", "res://game/ui/radiance_melt.gdshader", "res://game/ui/radiance_smoke.gdshader", "res://game/app/pages/enhance_beast.gdshader", "res://game/app/pages/enhance_rite.gdshader"]:
		for found: RegExMatch in RegEx.create_from_string("uniform \\w+ (\\w+)").search_all(FileAccess.get_file_as_string(path)):
			if RegEx.create_from_string("(float|vec\\d|int|sampler2D) " + found.get_string(1) + "\\b").search(shared) != null:
				clash.append(path.get_file() + ":" + found.get_string(1))
	check(shared != "" and clash.is_empty(), "빛 셰이더: 값 이름이 함께 쓰는 식의 변수와 겹치지 않음 %s" % str(clash))


func test_dragon_purse() -> void:
	var wallet: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	Profile.data["wallet"]["claws"] = 0
	Profile.data["wallet"]["scales"] = 0
	var story: Dictionary = (Profile.data["story"] as Dictionary).duplicate(true)
	Profile.data["story"]["stars"] = {}
	var purse := DragonPurse.new()
	add_child(purse)
	var hidden := not purse.visible
	Profile.data["wallet"]["scales"] = 128
	Profile.currency_changed.emit("scales", 128)
	check(hidden and purse.visible and purse.accessibility_name.contains("128"), "재화 판: 잿불룡이 잠겨 있고 하나도 없으면 숨고, 하나라도 생기면 보인다 (%s)" % purse.accessibility_name)
	purse.queue_free()
	var loot := RaidLoot.new(true)
	add_child(loot)
	loot.expect()
	var slots := loot.get_child_count()
	loot.tell({ "claws": 1, "scales": 1, "gems": 10, "reward": 500 })
	var three := loot.get_child_count()
	loot.tell({ "reward": 500 })
	check(slots == 3 and three == 3 and not loot.visible, "보상 칸: 기다리는 동안 빈 자리 셋, 받으면 셋, 오늘 몫을 다 받았으면 숨는다")
	loot.queue_free()
	Profile.data["wallet"] = wallet
	Profile.data["story"] = story
