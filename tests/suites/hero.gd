## 용사: 도감 · 무기 · 겉모습 · 입어 보기
extends "res://tests/suite.gd"


func test_character_page_many() -> void:
	var base: Dictionary = GameDB.classes.values()[0]
	var many := {}
	for i: int in 40:
		var def := base.duplicate(true)
		def["name"] = "용사 %d" % i
		many["hero_%02d" % i] = def
	var page := CharacterPage.new()
	page.source = many
	page.size = Vector2(720, 1000)
	add_child(page)
	await get_tree().process_frame
	var picked := []
	page.class_selected.connect(func(id: String) -> void: picked.append(id))
	check(page.card_count() == 40 and page._list_title.text.contains("40"), "캐릭터 탭: 용사 40명이 모두 목록에 (%d)" % page.card_count())
	check(page._grid.columns == CharacterPage.GRID_COLUMNS and page._scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED,
			"캐릭터 탭: 많으면 격자 + 세로 스크롤")
	page.mark_selected("hero_00")
	(page.class_buttons["hero_37"] as Button).pressed.emit()
	check(page.viewing() == "hero_37" and picked.is_empty() and page._detail_name.text == "용사 37", "캐릭터 탭: 카드는 보기만 바꿈")
	page.select_button.pressed.emit()
	check(picked == ["hero_37"], "캐릭터 탭: [출전 용사로] 로 선택 신호")
	check(not page._detail_bio.visible, "캐릭터 탭: 소개 글이 없는 용사는 소개 줄을 숨김")
	var real := CharacterPage.new()
	real.size = Vector2(720, 1000)
	add_child(real)
	await get_tree().process_frame
	check(real.find_children("*", "HeroPreview", true, false).is_empty(), "도감: 원화 화면에 전투 모델을 생성하지 않음")
	var stage: Control = real._picture
	stage.display("bellkeeper")
	var alive: bool = stage.is_live() and stage.is_processing()
	var first: Rect2 = stage._picture()[1]
	stage._live_frame = int(stage._live["frames"]) - 1
	var last: Rect2 = stage._picture()[1]
	var sheet_size: Vector2 = (stage._picture()[0] as Texture2D).get_size()
	check(alive and first.position == Vector2.ZERO and last.position != first.position and Rect2(Vector2.ZERO, sheet_size).encloses(last)
			and is_equal_approx(first.size.x * 3.0, first.size.y * 2.0), "도감: 살아 움직이는 카드는 시트 안의 2:3 칸을 차례로 그림")
	stage.display("priest")
	check(not stage.is_live() and not stage.is_processing() and stage._live.is_empty(), "도감: 멈춘 카드로 바꾸면 움직이는 시트를 내려놓음")
	real.mark_selected("swordsman")
	real.view("mage")
	var selected_stats := HeroLoadout.stats("swordsman", Profile.worn_weapon("swordsman"))
	var preview_stats := HeroLoadout.stats("mage", Profile.worn_weapon("mage"))
	check(real._stats_labels.size() == 8 and real._stats_labels["pierce"].text == String.num(preview_stats["pierce"], 0)
			and real._stats_labels["projectile_speed"].text == String.num(preview_stats["projectile_speed"], 1),
			"도감: 관통과 탄속까지 여덟 가지 전투 수치 표시")
	check(real._info.previous["max_hp"].text == String.num(selected_stats["max_hp"], 0)
			and real._stats_labels["max_hp"].text == String.num(preview_stats["max_hp"], 0),
			"도감: 출전 용사와 미리 보는 용사 각각의 장비 적용")
	check(real._return.visible and real._gear_icon.texture == WeaponPage.art(Profile.worn_weapon("mage")),
			"도감: 장착한 무기의 그림과 출전 용사로 돌아가는 단추")
	var price := real.loadout._price
	var title_rect := price.title.get_global_rect()
	var cost_rect := price.cost.get_global_rect()
	check(price.cost.is_visible_in_tree() and price.cost.text == str(Enhance.cost("character", "mage"))
			and not title_rect.intersects(cost_rect) and is_equal_approx(title_rect.get_center().y, cost_rect.get_center().y),
			"도감: 강화 단계와 현재 비용이 한 줄 안에서 겹치지 않음")
	real._enhance_fx.success(3, "+6", "+0.6", HeroSkills.skill_name("prayer"))
	check(real._enhance_fx._extra.visible and real._enhance_fx._extra.text.contains(HeroSkills.skill_name("prayer"))
			and not real._enhance_fx._panel.get_global_rect().intersects(real._detail_bio.get_global_rect()),
			"도감: 스킬 해금은 소개문을 가리지 않고 표시")
	var health: Label = real._delta["max_hp"]
	var interval: Label = real._delta["attack_interval"]
	check(health.visible and health.text.begins_with("-") and interval.text.begins_with("+") and
			health.get_theme_color("font_color") == interval.get_theme_color("font_color"), "도감: 체력 감소와 공격 간격 증가는 모두 불리")
	real.show_skills(true)
	var first_row := real._skills.get_child(0)
	real.view("knight")
	check(not real._enhance_fx.visible, "도감: 다른 용사를 보면 이전 강화 연출 종료")
	check(real._skills.visible and real._skills.get_child_count() == 3 and first_row == real._skills.get_child(0),
			"도감: 용사를 바꿔도 스킬 탭과 행을 유지")
	var knight_skills := HeroSkills.of(GameDB.classes["knight"], Enhance.level("character", "knight"))
	var icons_ok := knight_skills.size() == 3
	for i: int in knight_skills.size():
		var icon: TextureRect = real._skill_icons[i]
		var name_label: Label = real._skill_rows[i][0]
		icons_ok = icons_ok and icon.texture != null and icon.texture == SkillArt.icon(str(knight_skills[i]["id"])) \
				and icon.get_global_rect().end.x <= name_label.get_global_rect().position.x
	check(icons_ok, "도감: 스킬 줄마다 그 스킬의 아이콘이 이름 왼쪽에 (겹치지 않음)")
	real.show_skills(false)
	real.mark_selected("knight")
	check(not health.visible and real.select_button.disabled, "도감: 현재 출전 용사의 차이값은 숨김")
	var missing := []
	for cid: String in GameDB.classes:
		real.view(cid)
		if T.data("class", cid, "hero", "") == "" or not real._detail_bio.text.begins_with(T.data("class", cid, "hero", "") + " · "):
			missing.append(cid)
	check(missing.is_empty(), "캐릭터 탭: 모든 용사에 이름 · 한 줄 소개가 보임 %s" % str(missing))
	real._order.select("collection.by_hp")
	var descending := true
	var last_health := INF
	for cid: String in real._visible_ids:
		var hp := float(HeroLoadout.stats(cid, Profile.worn_weapon(cid))["max_hp"])
		descending = descending and hp <= last_health
		last_health = hp
	check(descending and real._visible_ids.size() == GameDB.classes.size(), "도감: 전투 체력순으로 정렬")
	var earlier := Profile.selected_class()
	real.view(real._visible_ids.back())
	real.open_art()
	real.gallery.cycle(1)
	real.gallery.inspect.pressed.emit()
	check(not real.art_open() and real.viewing() == real._visible_ids.front() and Profile.selected_class() == earlier,
			"도감: 원화는 목록 순서대로 순환하고 상세 보기만으로 출전 용사를 바꾸지 않음")
	real.queue_free()
	page.queue_free()
	await get_tree().process_frame


func test_weapons() -> void:
	check(GameDB.weapons.size() >= 2, "무기: 무기 표 (%d개)" % GameDB.weapons.size())
	for id: String in GameDB.weapons:
		check(WeaponPage.art(id) != null, "무기: '%s' 그림 있음" % id)
	Profile.select_class("swordsman")
	var page := WeaponPage.new()
	page.size = Vector2(720, 1000)
	add_child(page)
	await get_tree().process_frame
	check(page.card_count() == GameDB.weapons.size(), "무기 탭: 무기가 모두 목록에")
	check(page.viewing() == Profile.worn_weapon(WeaponPage.target()), "무기 탭: 출전 용사가 장착한 무기부터 표시")
	var levels_book: Variant = Profile.data.get("enhance", {}).duplicate(true)
	Profile.data["enhance"] = { "levels": {}, "spent": {} }
	page.refresh()
	var marks := [page.weapon_buttons["royal_blade"].resonance(), page.weapon_buttons["dawn_saber"].resonance(),
			page.weapon_buttons["training_sword"].resonance()]
	page.view("royal_blade")
	var row_of := func(id: String) -> Array: return (page._info._descriptions().filter(func(d: Dictionary) -> bool: return d["id"] == id)[0] as Dictionary)["words"]
	var blade_whirl: Array = row_of.call("whirl")
	Profile.data["enhance"] = { "levels": { "weapon": { "dawn_saber": 3 } }, "spent": {} }
	page.refresh()
	page.view("dawn_saber")
	var saber_wait: Array = row_of.call("second_wind")
	var saber_later: int = page.weapon_buttons["dawn_saber"].resonance()
	Profile.data["enhance"] = { "levels": { "weapon": { "dawn_saber": 3 }, "character": { "swordsman": 3 } }, "spent": {} }
	page.refresh()
	var saber_now: int = page.weapon_buttons["dawn_saber"].resonance()
	var saber_note: Array = row_of.call("second_wind")
	Profile.data["enhance"] = levels_book
	page.refresh()
	check(marks == [2, 1, 0] and saber_later == 1 and saber_now == 2,
			"무기 탭: 출전 용사와 같은 자동 스킬인 무기 카드에 공명 표시 (지금 공명 / 강화하면 / 없음 = %s, 둘 다 +3 → %d)" % [marks, saber_now])
	var twin: Dictionary = GameDB.bal("hero_skills.resonance", {})
	var Words := preload("res://game/app/pages/collection_skill.gd")
	var whirl_row := { "id": "whirl", "def": GameDB.skills["whirl"], "level": 0 }
	var cry_row := { "id": "battle_cry", "def": GameDB.skills["battle_cry"], "level": 0 }
	var cry_plain: Array[String] = Words.lines(cry_row)
	var cry_twin: Array[String] = Words.lines(cry_row, twin)
	check(blade_whirl[1] == T.t("hud.resonance_tag") and blade_whirl[3] == Words.lines(whirl_row, twin)[1] and blade_whirl[3] != Words.lines(whirl_row)[1]
			and saber_wait[1] == T.t("weapon.resonance_wait", [3]) and saber_note[1] == T.t("hud.resonance_tag"),
			"무기 탭: 공명 스킬 줄은 「공명」 딱지 + 공명 수치(%s), 용사 쪽이 잠겼으면 딱지 자리에 '%s'" % [blade_whirl[3], saber_wait[1]])
	check(cry_twin[1] != cry_plain[1] and cry_twin[1].contains(Words._number(float(GameDB.skills["battle_cry"]["duration"]) * float(twin.get("power", 1.0))))
			and cry_twin[1].contains(Words._percent(clampf(float(GameDB.skills["battle_cry"]["value"]), 0.0, 0.8))),
			"스킬 설명: 공명한 광폭 · 둔화는 세기가 아니라 지속 시간이 늘어난 대로 (%s → %s)" % [cry_plain[1], cry_twin[1]])
	var lonely: Array[String] = []
	for cls: String in GameDB.classes:
		var mine := HeroSkills.of(GameDB.classes[cls], Enhance.max_level())
		if not GameDB.weapons.keys().any(func(w: String) -> bool: return not HeroSkills.shared(mine, HeroSkills.of(GameDB.weapons[w], Enhance.max_level())).is_empty()):
			lonely.append(cls)
	var summonable := Gacha.rates("weapon").map(func(r: Dictionary) -> String: return str(r["item"]))
	var ink_line := ["inkpot_wand", "inkcloud_brush"].all(func(w: String) -> bool: return GameDB.weapons.has(w) and summonable.has(w))
	check(lonely.is_empty() and ink_line, "무기: 모든 용사가 공명하는 무기를 하나 이상 가진다 (로웬 = 먹물병 완드 · 먹구름 붓, 없는 용사: %s)" % [lonely])
	var sword := "obsidian_greatsword"
	Profile.equip_weapon("swordsman", "")
	(page.weapon_buttons[sword] as Button).pressed.emit()
	check(page.viewing() == sword and Profile.weapon_of("swordsman") == "", "무기 탭: 카드는 보기만 바꿈")
	var fitted := HeroLoadout.stats("swordsman", sword)
	check(page._info.values["damage"].text == String.num(fitted["damage"], 1), "무기 탭: 장착 후 전투 공격력으로 미리보기")
	var baseline := HeroLoadout.stats("swordsman", Profile.worn_weapon("swordsman"))
	check(page._info.previous["damage"].text == String.num(baseline["damage"], 1), "무기 탭: 선택 전 장착 무기의 공격력도 표시")
	var shown_delta: float = page._info.values["damage"].text.to_float() - page._info.previous["damage"].text.to_float()
	check(is_equal_approx(shown_delta, page._info.changes["damage"].text.to_float()), "무기 탭: 증감량은 양쪽 표시값의 차이와 일치")
	check(page.loadout._face.cost.text == str(Enhance.cost("weapon", sword)), "무기 탭: 무기 등급과 강화 단계에 맞는 가격")
	check(WeaponPage.change_text("swordsman", GameDB.weapons[sword]).contains("공격력"), "무기 탭: 능력치 변화 표시 (%s)" % WeaponPage.change_text("swordsman", GameDB.weapons[sword]).replace("\n", " / "))
	page.equip_button.pressed.emit()
	check(Profile.weapon_of("swordsman") == sword and page.equip_button.text == "해제", "무기 탭: [장착] → 저장되고 버튼이 '해제'")
	check(page._info.changes["damage"].text == "–", "무기 탭: 장착 후 새 비교 기준으로 변경")
	page.view("starlight_staff")
	check(page._info.changes["attack_interval"].text.begins_with("-") and page._info.changes["attack_interval"].get_theme_color("font_color") == page._info.UP,
			"무기 탭: 공격 간격이 줄면 이득으로 표시")
	page._return.pressed.emit()
	check(page.viewing() == sword, "무기 탭: 용사를 누르면 장착한 무기로 돌아옴")
	check(Profile.equip_weapon("mage", sword) and Profile.worn_weapon("mage") == sword and HeroLook.worn("mage", sword) == GameDB.starter_weapon("mage"),
			"무기: 어느 용사에게나 장착 (마법사에게 대검 — 능력치만, 그림은 마법사의 기본 무기)")
	Profile.equip_weapon("mage", "")
	page.queue_free()
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var bare: Array = HeroWeapons.preview(GameDB.classes["swordsman"], GameDB.weapons[sword])["damage"]
	var hero: Player = battle._players[0]
	var want := float(HeroLoadout.stats("swordsman", sword)["damage"])
	check(float(bare[1]) > float(bare[0]) and hero.stats["damage"] > float(bare[1]) and is_equal_approx(hero.stats["damage"], want),
			"무기: 전투에서 검사에게 흑요석 대검 공격력 + 패시브가 붙음 (%.1f, 화면 계산 %.1f)" % [hero.stats["damage"], want])
	get_tree().paused = false
	battle.queue_free()
	Profile.equip_weapon("swordsman", "")
	await get_tree().process_frame


## 무기 착용 계산 (docs/DESIGN_HERO_EQUIP.md 5장): 무작위 리그·무기·각도·반전 수백 번
func prop_equip_pose() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412
	var frame := Vector2(488, 420)
	var bad := PackedStringArray()
	for i: int in 400:
		var held := { "size": [rng.randf_range(60, 260), rng.randf_range(300, 700)], "tip_y": 0, "end_y": 0, "grip": [0, 0] }
		var size := JsonIO.vec2(held["size"], Vector2.ONE)
		held["tip_y"] = rng.randf_range(0, 20)
		held["end_y"] = size.y - rng.randf_range(0, 20)
		held["grip"] = [size.x * rng.randf_range(0.4, 0.6), rng.randf_range(float(held["tip_y"]) + 10, float(held["end_y"]) - 5)]
		var rig := { "main": [rng.randf_range(0, frame.x), rng.randf_range(0, frame.y)], "deg": rng.randf_range(-180, 180),
				"layer": "back" if rng.randf() < 0.3 else "front", "tail": "back" if rng.randf() < 0.5 else "front" }
		var s := rng.randf_range(0.1, 0.8)
		var fist := rng.randf_range(0, 60)
		var a := EquipPose.solve(rig, fist, held, s, frame, false)
		var b := EquipPose.solve(rig, fist, held, s, frame, true)
		var grip := JsonIO.vec2(held["grip"], Vector2.ZERO)
		var want := (grip.y - float(held["tip_y"])) * s
		if absf((a["tip"] as Vector2).distance_to(a["grip"]) - want) > 0.01:
			bad.append("길이 %d" % i)
		var mirrored := Vector2(frame.x - (a["tip"] as Vector2).x, (a["tip"] as Vector2).y)
		if (b["tip"] as Vector2).distance_to(mirrored) > 0.01 or not is_equal_approx(float(b["deg"]), -float(a["deg"])):
			bad.append("반전 %d" % i)
		var total := 0.0
		for piece: Dictionary in a["pieces"]:
			total += (piece["region"] as Rect2).size.y
			var behind: bool = piece["part"] == "grip" or (piece["part"] == "head" and rig["layer"] == "back") or (piece["part"] == "tail" and rig["tail"] == "back")
			if bool(piece["behind"]) != behind:
				bad.append("층 %d %s" % [i, piece["part"]])
		if absf(total - size.y) > 0.01:
			bad.append("토막 합 %d (%.1f / %.1f)" % [i, total, size.y])
	check(bad.is_empty(), "착용 계산: 길이 불변 · 좌우 반전 대칭 · 세 토막이 무기 전체 · 손잡이는 늘 몸 뒤 · 머리/꼬리 층 (400회) %s" % str(bad.slice(0, 5)))
	var asymmetric := { "portrait_weapon": "test", "size": [80, 120], "grip": [12, 20], "tip": [68, 96] }
	var left_key := { "main": [82, 170], "deg": 45.0, "weapon_flip": true }
	var direct := EquipPose.solve(left_key, 16, asymmetric, 1, frame, false)
	var fallback := EquipPose.solve(left_key, 16, asymmetric, 1, frame, true)
	check(direct["flip"] and not fallback["flip"] and direct["grip"] == Vector2(82, 170)
			and (fallback["tip"] as Vector2).is_equal_approx(Vector2(frame.x - direct["tip"].x, direct["tip"].y)),
			"착용 계산: 왼쪽 전용 그림과 몸 전체 대체 반전에서 손과 끝점 유지")
	var wrap_keys := { "anchors": {}, "frames": {
			"1": { "main": [12, 30], "deg": 175.0 }, "2": { "main": [12, 30], "deg": -175.0 } } }
	check(is_equal_approx(absf(EquipPose.frame_at(wrap_keys, [1, 2], 0, 0.5)["deg"]), 180.0),
			"착용 계산: 각도 경계를 지날 때 손목이 한 바퀴 돌지 않음")
	var up := EquipPose.solve({ "main": [200, 200], "deg": 0.0 }, 20.0, { "size": [100, 400], "grip": [50, 300], "tip_y": 0, "end_y": 400 }, 0.5, Vector2(400, 400), false)
	check((up["tip"] as Vector2).is_equal_approx(Vector2(200, 50)), "착용 계산: 0도 = 끝이 손 바로 위 (%s)" % str(up["tip"]))
	var right := EquipPose.solve({ "main": [200, 200], "deg": 90.0 }, 20.0, { "size": [100, 400], "grip": [50, 300], "tip_y": 0, "end_y": 400 }, 0.5, Vector2(400, 400), false)
	check((right["tip"] as Vector2).is_equal_approx(Vector2(350, 200)), "착용 계산: 90도 = 끝이 오른쪽 (시계 방향 +) (%s)" % str(right["tip"]))
	check(EquipPose.solve({}, 20.0, { "size": [1, 1] }, 0.5, frame, false).is_empty(), "착용 계산: 그 프레임 리그가 없으면 무기를 그리지 않음 (빈 결과)")
	var head_meta := { "size": [200, 180], "anchor": [100, 170] }
	var still := EquipPose.head_place({ "variant": "neutral", "main": [300, 250], "deg": 0.0, "scale": 1.0 }, head_meta, Vector2(600, 580), false)
	check((still["center"] as Vector2).is_equal_approx(Vector2(300, 170)), "얼굴 겹: 기울기 0 · 크기 1 이면 목 자리에서 그림 가운데가 그대로 (%s)" % str(still.get("center")))
	var tilt := { "variant": "shout", "main": [300, 250], "deg": 12.0, "scale": 0.95 }
	var r := EquipPose.head_place(tilt, head_meta, Vector2(600, 580), false)
	var l := EquipPose.head_place(tilt, head_meta, Vector2(600, 580), true)
	check((l["center"] as Vector2).is_equal_approx(Vector2(600.0 - (r["center"] as Vector2).x, (r["center"] as Vector2).y)) and is_equal_approx(float(l["deg"]), -float(r["deg"])),
			"얼굴 겹: 좌우 반전 대칭 (자리 · 기울기)")
	check(EquipPose.head_place({}, head_meta, Vector2(600, 580), false).is_empty(), "얼굴 겹: 그 프레임 머리 자리가 없으면 그리지 않음")
	var grip_piece := { "part": "grip", "behind": true }
	var plain := { "head": { "variant": "neutral" } }
	var raised := { "head": { "variant": "focus", "over": "frame_09_over.png", "fist_over": true } }
	check(EquipPose.layer_of(grip_piece, plain) < 0.0 and EquipPose.layer_of(grip_piece, {}) < 0.0, "겹: 손잡이는 보통 몸 뒤")
	var lifted := EquipPose.layer_of(grip_piece, raised)
	check(lifted > EquipPose.LAYER_HEAD and lifted < EquipPose.LAYER_OVER, "겹: 주먹이 머리 위 덮개 안이면 손잡이는 머리 위 · 덮개 아래 (주먹 구멍으로 손잡이가 보인다)")
	var order := [EquipPose.LAYER_GLOW, EquipPose.LAYER_BACK, EquipPose.LAYER_GRIP, 0.0, EquipPose.LAYER_TRAIL, EquipPose.LAYER_HEAD, EquipPose.LAYER_GRIP_OVER, EquipPose.LAYER_OVER, EquipPose.LAYER_FRONT]
	var rising := true
	for k: int in range(1, order.size()):
		rising = rising and float(order[k]) > float(order[k - 1])
	check(rising and EquipPose.layer_of({ "part": "head", "behind": false }, raised) == EquipPose.LAYER_FRONT and EquipPose.layer_of({ "part": "tail", "behind": true }, raised) == EquipPose.LAYER_BACK,
			"겹: 빛 < 무기 뒤 < 손잡이 < 몸 < 궤적 < 머리 < (덮개 안 손잡이) < 덮개 < 무기 앞")
	var mono := true
	for kind: String in EquipPose.EASES:
		var prev := -1.0
		for k: int in 21:
			var v := EquipPose.ease_t(kind, k / 20.0)
			mono = mono and v >= prev - 1e-6
			prev = v
	check(mono, "착용 계산: 휘두르기 곡선은 모두 단조 증가")
	var held_len := { "tip_y": 10, "end_y": 610 }
	var len_px := EquipPose.scale_of(held_len, { "length": 0.5 }, { "scale": 1.2 }, 420.0, 0.9) * 600.0
	var capped := EquipPose.scale_of(held_len, { "length": 0.8 }, { "scale": 2.0 }, 420.0, 0.9) * 600.0
	check(is_equal_approx(len_px, 420.0 * 0.6) and is_equal_approx(capped, 420.0 * 0.9), "착용 계산: 길이 = 몸 높이 × 종류 × 무기 배율, 상한 max_length")


## 겉모습 고르기 · 기본 무기 (docs/DESIGN_HERO_EQUIP.md 4·6장)
func test_hero_look() -> void:
	var schema: Dictionary = JsonIO.read("res://data/schema.json")["data"]
	var order: Array = (schema["tables"] as Dictionary).keys()
	var type_col: Dictionary = schema["tables"]["weapons"]["columns"]["type"]
	check(type_col.get("type") == "ref" and type_col.get("table") == "weapon_types" and order.find("weapon_types") < order.find("weapons"),
			"무기 데이터: 무기 종류는 weapon_types 참조 (없는 종류는 빌드 실패)")
	for cls: String in GameDB.classes:
		var starter := GameDB.starter_weapon(cls)
		check(starter != "" and str(GameDB.weapons[starter]["class"]) == cls, "무기 데이터: '%s' 기본 무기 '%s'" % [cls, starter])
		check(GameDB.weapon_types.has(str(GameDB.weapons[starter]["type"])), "무기 데이터: '%s' 기본 무기 종류가 표에 있음" % cls)
		check(HeroLook.worn(cls, "") == starter and HeroLook.worn(cls, "no_such") == starter, "겉모습: 안 꼈거나 없는 무기 → 기본 무기 (%s)" % cls)
	check(HeroLook.worn("swordsman", "obsidian_greatsword") == GameDB.starter_weapon("swordsman"), "겉모습: 다른 무기를 껴도 그림은 늘 기본 무기 (무기는 능력치만)")
	Profile.equip_weapon("swordsman", "obsidian_greatsword")
	check(Profile.equip_weapon("swordsman", GameDB.starter_weapon("swordsman")) and Profile.weapon_of("swordsman") == ""
			and Profile.worn_weapon("swordsman") == GameDB.starter_weapon("swordsman"), "프로필: 기본 무기 장착 = 해제 (저장은 빈 값, 손에는 기본 무기)")
	for cls: String in GameDB.classes:
		check(HeroLook.portrait(cls) != null, "겉모습: '%s' 카드 초상" % cls)
	for cls: String in ["swordsman", "mage"]:
		var look := HeroLook.resolve(cls, "")
		check(str(look.get("body", "")) == cls + "_body" and not (look["held"] as Dictionary).is_empty() and not (look["type"] as Dictionary).is_empty(),
				"겉모습: '%s' 몸 · 얼굴 · 무기 세 겹 (%s)" % [cls, look.get("weapon_id", "")])
		if look.is_empty():
			continue
		var frames := SpriteVisual.frames_of(cls + "_body")
		var rig_frames: Dictionary = (look["rig"] as Dictionary).get("frames", {})
		var heads: Dictionary = (look["rig"] as Dictionary).get("heads", {})
		var keep_head: Array = frames["keep_head"]
		var missing := PackedStringArray()
		for anim: String in frames["indices"]:
			for n: int in frames["indices"][anim]:
				var f: Dictionary = rig_frames.get(str(n), {})
				var head_ok := keep_head.has(float(n)) or keep_head.has(n) or heads.has(str((f.get("head", {}) as Dictionary).get("variant", "")))
				if not f.has("main") or not head_ok:
					missing.append("%s:%d" % [anim, n])
		check(missing.is_empty() and not heads.is_empty(), "겉모습: '%s' 모든 프레임의 손 위치와 얼굴 겹 또는 전신 그림 확인 %s" % [cls, str(missing)])
	check(HeroLook.resolve("no_such_hero", "").is_empty(), "겉모습: 몸 세트가 없는 용사는 빈 사전 (옛 무장 그림으로 대신하지 않음)")


## 주먹 범위: 그 프레임에서 잰 주먹 범위(rig frames.N.fist = [끝 쪽, 손잡이 끝 쪽])만큼만 손잡이를 몸 뒤로 — 구멍이 주먹 한가운데가 아니어도 주먹 밑에서만 가린다
func test_fist_span() -> void:
	var held := { "size": [100, 600], "grip": [50.0, 400.0], "tip_y": 10, "end_y": 590 }
	var plain := EquipPose.solve({ "main": [300, 300], "deg": 0.0 }, 40.0, held, 0.5, Vector2(600, 580), false)
	var spanned := EquipPose.solve({ "main": [300, 300], "deg": 0.0, "fist": [6.0, 24.0] }, 40.0, held, 0.5, Vector2(600, 580), false)
	var grip_of := func(pose: Dictionary) -> Rect2:
		for piece: Dictionary in pose["pieces"]:
			if str(piece["part"]) == "grip":
				return piece["region"]
		return Rect2()
	var a: Rect2 = grip_of.call(plain)
	var b: Rect2 = grip_of.call(spanned)
	check(is_equal_approx(a.position.y, 360.0) and is_equal_approx(a.size.y, 80.0), "주먹 범위: 프레임 값이 없으면 기본 주먹 길이를 손잡이 가운데에서 절반씩 (%s)" % str(a))
	check(is_equal_approx(b.position.y, 388.0) and is_equal_approx(b.size.y, 60.0), "주먹 범위: 프레임에서 잰 범위 [끝 쪽 6, 손잡이 끝 쪽 24]px 만큼만 몸 뒤로 (%s)" % str(b))
	check((spanned["grip"] as Vector2).is_equal_approx(Vector2(300, 300)), "주먹 범위: 손 자리(주먹 구멍)는 그대로 손잡이 가운데")


## 로비 [무기] 탭: 카드를 누르면 큰 무기 그림이 그 무기로, 기본 무기 카드는 [기본 무기](못 누름), 장착 대상은 출전 용사
func test_weapon_try_on() -> void:
	Profile.equip_weapon("swordsman", "")
	Profile.select_class("swordsman")
	var page := WeaponPage.new()
	page.size = Vector2(720, 1000)
	add_child(page)
	await get_tree().process_frame
	var starter := GameDB.starter_weapon("swordsman")
	page.view(starter)
	check(page.equip_button.text == "기본 무기" and page.equip_button.disabled, "무기 탭: 들고 있는 기본 무기는 [기본 무기] (못 누름)")
	page.view("obsidian_greatsword")
	check(page.art_view.texture() == WeaponPage.art("obsidian_greatsword") and page.art_view.texture() != null and WeaponPage.target() == "swordsman",
			"무기 탭: 카드를 누르면 큰 그림이 그 무기로, 장착 대상은 출전 용사")
	page.equip_button.pressed.emit()
	check(Profile.worn_weapon("swordsman") == "obsidian_greatsword", "무기 탭: [장착] → 출전 용사의 무기가 바뀜")
	page.equip_button.pressed.emit()
	check(Profile.worn_weapon("swordsman") == starter and page.equip_button.text == "장착", "무기 탭: [해제] → 기본 무기로")
	page.queue_free()
	await get_tree().process_frame


## 전투를 다시 시작하면 앞 판의 날개는 스킬 신호를 더 받지 않는다 (받으면 스킬마다 사라진 날개를 찾다가 오류)
func test_wings_let_go() -> void:
	var before := Events.hero_skill_fired.get_connections().size()
	var rig := HeroRig.create("swordsman", "", 1.0)
	add_child(rig)
	var wings := WingLight.attach(rig, "golden_wings")
	var listening := Events.hero_skill_fired.get_connections().size() - before
	Events.hero_skill_fired.emit("whirl", Vector3.ZERO, 1.0)
	var flashed := wings.motion._flare > 0.0
	rig.free()
	check(listening == 1 and flashed and Events.hero_skill_fired.get_connections().size() == before,
			"빛 날개: 스킬에 번쩍이고, 용사가 사라지면 신호도 놓는다 (%d → %d)" % [before, Events.hero_skill_fired.get_connections().size()])


## 빛 날개: 모든 용사의 서기 · 달리기 그림에서 어깨 자리가 몸 안에 있고, 얼굴 · 어깨를 가리는 쪽 날개는 몸 뒤로 간다
func test_wing_seats() -> void:
	var off: Array[String] = []
	for id: String in GameDB.classes:
		var look := HeroLook.resolve(id, "")
		var data := SpriteVisual.frames_of(str(look["body"]))
		var frames: SpriteFrames = data["frames"]
		var size := Vector2(float(data["frame_w"]), float(data["frame_h"]))
		var depth := HeroWings.shoulder_depth(id, look["rig"], frames, size)
		var tall := float(data["content_h"])
		for motion: String in ["idle", "run"]:
			for tail: String in HeroWings.SUFFIXES:
				var anim := "%s_%s" % [motion, tail]
				if not frames.has_animation(anim):
					continue
				var top := HeroWings.crown(frames.get_frame_texture(anim, 0), size)
				var high := (size.y - (top + depth if top >= 0.0 else HeroWings.shoulder(id, {}, size))) / tall
				if depth <= 0.0 or (top < 0.0 and motion == "run") or high < 0.3 or high > 0.62:
					off.append("%s/%s %.2f" % [id, anim, high])
	check(off.is_empty(), "날개: 어깨 자리가 키의 30~62%% 높이 %s" % [off])
	var motion := HeroWings.Motion.new("golden_wings", WingLight.SHADER)
	for row: Array in [[Vector2.DOWN, [false, false]], [Vector2.UP, [true, true]], [Vector2.LEFT, [true, false]], [Vector2.RIGHT, [false, true]],
			[Vector2(-1, -1).normalized(), [true, true]], [Vector2(1, 1).normalized(), [false, false]]]:
		motion.unfold(row[0])
		motion.step(0.0, row[0], true, false)
		check(motion.over == row[1], "날개: %s 를 볼 때 몸 앞에 그리는 날개 %s" % [row[0], motion.over])
	check(HeroWings.direction("run_left", false) == Vector2.LEFT and HeroWings.direction("run_left", true) == Vector2.RIGHT
			and HeroWings.direction("idle", false).x > 0.0, "날개: 그림 이름과 뒤집기로 보는 방향을 앎")
	var code := FileAccess.get_file_as_string("res://game/entities/wing_light.gdshaderinc")
	check(code.contains("const float GRAIN = %d.0;" % WingPlumage.SIZE), "날개: 흩은 값의 크기가 셰이더와 같음")
	WingPlumage.table()
	check(WingPlumage._count > 10 and WingPlumage._count <= WingPlumage.SLOTS, "날개: 빛줄기 %d개가 표 안에 들어감" % WingPlumage._count)
	check(code.contains("uniform vec2 trail[%d];" % HeroWings.Motion.PAST_POINTS), "날개: 지나온 자리의 수가 셰이더와 같음")
	motion = HeroWings.Motion.new("golden_wings", WingLight.SHADER)
	for i: int in 40:
		motion.step(1.0 / 60.0, Vector2.RIGHT, true, false, 1.0, Vector2.ZERO, Vector2(16.0, 0.0))
	var past := motion._past()
	check(past[0].length() < 1.0 and past[5].x < past[3].x and past[3].x < past[1].x and past[5].x > -HeroWings.Motion.PAST_SOFT, "날개: 오른쪽으로 달리면 빛줄기 끝일수록 왼쪽에 남음 %s" % past)
	for i: int in 60:
		motion.step(1.0 / 60.0, Vector2.RIGHT, false, false)
	check(motion._past()[5].length() < 1.0, "날개: 멈추면 제자리로 돌아옴")
	var narrow := 1.0
	var lowest := 1.0
	for i: int in 30:
		motion.step(1.0 / 60.0, Vector2.LEFT, true, false)
		narrow = minf(narrow, motion._fold)
		lowest = minf(lowest, motion.facing.y)
		if motion.facing.x > 0.0:
			check(motion.over == [false, false], "날개: 돌아서는 동안은 몸 뒤로 지나감")
	check(motion.facing.x < -0.99 and motion.over == [true, false], "날개: 반대로 돌아섬 %s" % motion.facing)
	check(narrow > 0.9 and lowest > -0.1, "날개: 돌아설 때 작아지지 않고 앞모습 쪽으로 돈다 (접힘 %.2f)" % narrow)


## 날개: 어느 방향에서 어느 방향으로 바로 돌아서도 1초 안에 그쪽을 보고, 앞뒤가 맞는다 (정면 → 뒤에서 제자리를 맴돌아 날개가 몸 앞쪽에 나던 버그)
func test_wing_turns() -> void:
	var ways: Array[Vector2] = [Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)]
	var stuck := PackedStringArray()
	for fps: int in [30, 60, 120]:
		for from: Vector2 in ways:
			for to: Vector2 in ways:
				var motion := HeroWings.Motion.new(str(GameDB.wings.keys()[0]), WingLight2D.SHADER)
				motion.unfold(from.normalized())
				var dir := to.normalized()
				for i: int in fps:
					motion.step(1.0 / fps, dir, false, false)
				var back := dir.y < -0.3
				var side := absf(dir.y) <= 0.3
				var fits := motion.over[0] == (back or (side and dir.x < 0.0)) and motion.over[1] == (back or (side and dir.x > 0.0))
				if motion.facing.distance_to(dir) > 0.01 or not fits:
					stuck.append("%d장 %s → %s" % [fps, from, to])
	check(stuck.is_empty(), "날개: 여덟 방향 어디서 어디로 돌아서도 그쪽을 본다 (어긋남 %d) %s" % [stuck.size(), ", ".join(stuck.slice(0, 6))])


## 사람이 그은 어깨 선 (data/config/wing_seats.json): 이름이 맞고, 몸 안에 있고, 긋지 않은 방향 · 용사도 자리를 얻는다
func test_wing_lines() -> void:
	var heroes: Dictionary = WingSeats.data()["heroes"]
	var off: Array[String] = []
	for id: String in heroes:
		for at: String in heroes[id]:
			var known: bool = GameDB.classes.has(id) and at.get_slice("/", 0) in ["idle", "run", "attack"] and at.get_slice("/", 1) in WingSeats.SECTORS
			var row: Array = heroes[id][at]
			if not known or row.size() != 4 or absf(row[0]) > 140.0 or absf(row[2]) > 140.0 or absf(row[1]) > 130.0 or absf(row[3]) > 130.0:
				off.append("%s %s %s" % [id, at, row])
	check(off.is_empty(), "날개 선: 이름이 맞고 몸 안에 있음 %s" % [off])
	WingSeats._drift = { "": {} }
	var real := WingSeats._data
	WingSeats._data = { "base": "knight", "heroes": { "knight": { "idle/left": [30.0, 8.0, 10.0, -4.0], "idle/up": [-20.0, 0.0, 24.0, 2.0] } } }
	check(str(WingSeats.line("knight", "idle", Vector2.LEFT)) == str([Vector2(10.0, -4.0), Vector2(30.0, 8.0)]), "날개 선: 왼쪽 끝이 먼저")
	check(str(WingSeats.line("mage", "run", Vector2.RIGHT)) == str([Vector2(-30.0, 8.0), Vector2(-10.0, -4.0)]), "날개 선: 다른 용사 · 동작 · 반대쪽은 뒤집어 빌림")
	check(WingSeats.line("mage", "idle", Vector2.DOWN).is_empty(), "날개 선: 빌릴 데가 없으면 빈 선")
	check(str(WingSeats.pair("knight", "idle_left", false, Vector2.LEFT)) == str([Vector2(30.0, 8.0), Vector2(10.0, -4.0)]), "날개 선: 옆모습은 가까운 날개가 아래쪽 끝")
	check(str(WingSeats.pair("knight", "idle_up", false, Vector2.UP)) == str([Vector2(-20.0, 0.0), Vector2(24.0, 2.0)]), "날개 선: 뒷모습은 화면에서 뻗는 쪽 끝")
	check(WingSeats.pair("mage", "idle_down", false, Vector2.DOWN)[0].x > 0.0, "날개 선: 선이 없으면 등 가운데에서 벌어짐")
	WingSeats._drift = { "knight": { "attack/up": [0.0, 0.0, 12.0, -4.0] } }
	check(WingSeats.pair("knight", "attack_up", false, Vector2.UP, 1)[0] == Vector2(-8, -4), "날개 선: 공격 그림에서 등이 움직인 만큼 따라감")
	check(WingSeats.move("knight", "attack", Vector2.UP, 9) == Vector2(12, -4), "날개 선: 표보다 긴 그림은 마지막 장의 값")
	WingSeats._data = real
	WingSeats._drift = {}


## 로비에서 용사를 바꾸고 날개를 떼었다 달아도 몸에 얹은 빛은 한 겹뿐이다 (쌓이면 용사가 하얗게 덮인다)
func test_wing_kiss_swaps() -> void:
	var had: Variant = Profile.data.get("wings")
	var owned: Variant = (Profile.data["gacha"]["owned"] as Dictionary).get("wings")
	Profile.data["gacha"]["owned"]["wings"] = { "golden_wings": 1 }
	Profile.data["wings"] = "auto"
	var hero := HeroPreview.new()
	hero.size = Vector2(300, 300)
	add_child(hero)
	for id: String in ["knight", "mage", "lancer", "warlock"]:
		hero.show_hero(id, "")
	await get_tree().process_frame
	var lit := func() -> int: return hero._body.get_children().filter(func(n: Node) -> bool: return n is Sprite2D).size()
	check(lit.call() == 1, "날개 빛: 용사를 네 번 바꿔도 한 겹 (%d)" % lit.call())
	Profile.data["wings"] = ""
	hero._dress()
	await get_tree().process_frame
	check(lit.call() == 0, "날개 빛: 날개를 떼면 사라짐 (%d)" % lit.call())
	hero.free()
	Profile.data["wings"] = had
	if owned == null:
		(Profile.data["gacha"]["owned"] as Dictionary).erase("wings")
	else:
		Profile.data["gacha"]["owned"]["wings"] = owned


## 날갯짓은 걸음과 같은 박자다: 달리는 그림 한 바퀴에 날갯짓 한 번 (제 박자로 치면 몸과 따로 논다)
func test_wing_beat() -> void:
	var motion := HeroWings.Motion.new("golden_wings", WingLight.SHADER)
	for i: int in 90:
		motion.stride = fmod(i / 30.0, 1.0)
		motion.step(1.0 / 60.0, Vector2.RIGHT, true, false)
	check(absf(angle_difference(motion._phase, motion.stride * TAU)) < 0.9, "날개: 날갯짓이 걸음을 따라감 (%.2f / %.2f)" % [motion._phase, motion.stride * TAU])


## 날개의 빛이 닿는 겹(WingKiss)은 지금 보이는 그림과 늘 같은 장 · 같은 뒤집기여야 한다 (어긋나면 용사 위에 다른 자세의 빛이 뜬다)
func test_wing_kiss() -> void:
	var rig := HeroRig.create("knight", "", 1.7)
	add_child(rig)
	var wings := WingLight.attach(rig, "golden_wings")
	check(wings._kisses.size() >= 1, "날개 빛: 몸에 닿는 겹이 있음")
	for anim: StringName in [&"idle_up", &"run", &"attack_down"]:
		rig._body.play(anim)
		rig._body.frame = 1 if rig._body.sprite_frames.get_frame_count(anim) > 1 else 0
		rig._body.flip_h = anim == &"run"
		wings._process(0.016)
		var kiss: WingKiss = wings._kisses[rig._body]
		var skin := kiss._skin as Sprite3D
		check(skin.texture == rig._body.sprite_frames.get_frame_texture(anim, rig._body.frame) and skin.flip_h == rig._body.flip_h and skin.offset == rig._body.offset,
				"날개 빛: %s 그림과 겹침" % anim)
	rig.free()


## 등을 보이고 움직이면(11 · 12 · 1시) 무기는 모든 용사 · 모든 동작에서 몸과 날개보다 뒤, 앞을 보면 든 손대로 (2026-12-23 제보: 리오의 칼이 날개 위에 그려졌다)
func test_weapon_behind_back() -> void:
	var wrong: Array[String] = []
	var front := 0
	var held := {}
	for id: String in GameDB.weapons:
		held.get_or_add(str(GameDB.weapons[id].type), id)
	## 용사마다 자기 무기로, 그리고 무기 종류마다 번갈아 든 용사로
	var pairs: Array = GameDB.classes.keys().map(func(id: String) -> Array: return [id, ""])
	for i: int in held.size():
		pairs.append([GameDB.classes.keys()[i % GameDB.classes.size()], held.values()[i]])
	for pair: Array in pairs:
		var id := str(pair[0])
		var rig := HeroRig.create(id, str(pair[1]), 1.7)
		add_child(rig)
		var hero := HeroPreview.new()
		add_child(hero)
		hero.show_hero(id, str(pair[1]))
		for motion: StringName in [&"idle", &"run", &"attack"]:
			for way: Vector2 in [Vector2(-1, -1), Vector2.UP, Vector2(1, -1), Vector2.DOWN]:
				var look := HeroRig.dir_anims(motion, way)
				if not rig._body.sprite_frames.has_animation(look["anim"]):
					continue
				rig._body.play(look["anim"])
				rig._flip = bool(look.get("flip", false))
				hero._body.play(look["anim"])
				hero._flip = rig._flip
				for frame: int in rig._body.sprite_frames.get_frame_count(look["anim"]):
					rig._body.frame = frame
					rig._update_layers()
					hero._body.frame = frame
					hero._update_layers()
					for part: String in rig._pieces:
						var piece: Sprite3D = rig._pieces[part]
						if not piece.visible:
							continue
						if way.y > 0.0:
							front += int(piece.render_priority > rig._body.render_priority)
						elif piece.render_priority >= rig._body.render_priority or (hero._pieces[part] as Sprite2D).z_index >= 0:
							wrong.append("%s %s %s %d장 %s" % [id, pair[1], look["anim"], frame, part])
		rig.free()
		hero.free()
	check(wrong.is_empty(), "무기: 등을 보이면 몸과 날개 뒤 %s" % [wrong.slice(0, 5)])
	check(front > 0, "무기: 앞을 보면 든 무기가 몸 앞에도 그려진다 (%d장)" % front)


## 등의 움직임 표(data/config/wing_drift.json)가 지금 그림과 맞는다: 용사 그림을 새로 만들고 tools/art/wing_drift.py 를 안 돌리면 날개가 몸과 따로 논다
func test_wing_drift() -> void:
	var off: Array[String] = []
	for id: String in GameDB.classes:
		var frames: SpriteFrames = SpriteVisual.frames_of(str(HeroLook.resolve(id, "")["body"]))["frames"]
		for motion: String in ["idle", "run", "attack"]:
			for sector: String in WingSeats.SECTORS:
				var anim := motion if sector == "down_right" else motion + "_" + sector
				if not frames.has_animation(anim):
					continue
				var row: Array = WingSeats._measured(id).get(motion + "/" + sector, [])
				if row.size() != frames.get_frame_count(anim) * 2 or row.any(func(v: float) -> bool: return absf(v) > 80.0):
					off.append("%s/%s %d장" % [id, anim, frames.get_frame_count(anim)])
	check(off.is_empty(), "날개: 등의 움직임 표가 그림과 맞음 (tools/art/wing_drift.py) %s" % [off])
