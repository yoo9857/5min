## 도감은 보유나 단서 조회로 열리지 않는다. 실제 조립 기록과 현재 장착의 수명도 서로 다르다.
extends RefCounted


static func run(host: Node, check: Callable, path: String) -> void:
	var original := Profile.data.duplicate(true)
	var unlocked := Profile.unlock_all
	var all_owned: bool = GameDB.balance.gacha.own_everything
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = true
	var page := TowerPage.new()
	page.size = Vector2(720, 1056)
	host.add_child(page)
	await host.get_tree().process_frame
	var hero := page.hero_id
	var before := Profile.hero_parts(hero)
	var book := page._book
	var leaf := page.leaf
	var roles := true
	for slot: String in TowerCraft.SLOTS:
		for part: Dictionary in page.shown_items(slot):
			roles = roles and not str(part.role).is_empty() and part.recipe == "" and not part.combo
	check.call(roles, "부위별 대표 효과는 표시하고 미발견 짝은 숨김")
	page.show_recipes()
	leaf._sync()
	for r: Dictionary in GameDB.part_sets:
		leaf.pick_recipe(r.id)
		check.call(T.has("tower.clue." + str(r.id)) and leaf.recipe == "" and leaf.recipe_cards[r.id].disabled and not Profile.equip_recipe(hero, r.id),
				"발견 전 미리보기와 바로 장착 차단 · " + r.id)
	var opening := book.line()
	leaf.main.pressed.emit()
	leaf._sync()
	check.call(opening == T.t("tower.book_intro") and book.line() != opening and leaf.note.text.replace("\n", " ") == book.line() and Profile.hero_parts(hero) == before,
			"도감: 단서는 청할 때만 보여 주고 조립은 그대로 (%s)" % book.line())
	leaf.main.pressed.emit()
	check.call(not book.open and page._slot == "weapon", "도감: 단서를 본 뒤 단추는 무기를 고르러 간다")
	check.call(Profile.hero_parts(hero) == before and page.combo_with("weapon_cannon") == "", "미발견 짝은 추천 표시로 노출되지 않음")
	page.open_sheet("weapon_cannon")
	leaf._sync()
	check.call(str(leaf.draft._combo["text"]) == "" and leaf._hoist.hanging.has("weapon"), "장착 전 결과 비공개")
	page.close_sheet()
	page.auto_equip()
	check.call(Profile.data.tower_discoveries.is_empty(), "자동 추천은 새 기술을 대신 발견하지 않음")
	page._assembly.finish_swap()
	if Profile.hero_parts(hero) != before:
		check.call(page.undo() and Profile.hero_parts(hero) == before, "추천 장착 한 번에 되돌리기")
		page._assembly.finish_swap()
	check.call(page.select_preset(1) and not page.undo() and not page.can_undo(), "특별 타워 전환 시 이전 타워로 되돌리기 방지")
	page._assembly.finish_swap()
	var first := hero
	hero = page.hero_id
	check.call(page.equip("weapon_cannon"), "직접 무기 조립")
	page._assembly.finish_swap()
	await host.get_tree().process_frame
	check.call(Profile.recipe_known("dragon_breath") and page.Recipes.found() == 1 and leaf.draft._first and leaf.draft.bonded.recipe == "dragon_breath", "첫 발견 한 건과 조립 연출")
	check.call(page.undo() and Profile.hero_parts(hero) == before and Profile.recipe_known("dragon_breath"), "되돌리기는 발견을 지우지 않음")
	page._assembly.finish_swap()
	page.show_recipes()
	leaf.pick_recipe("dragon_breath")
	leaf._sync()
	check.call(leaf.recipe == "dragon_breath" and not leaf.main.disabled and Profile.hero_parts(hero) == before, "발견한 조합 미리보기는 저장하지 않음")
	check.call(page.go_back() and leaf._hoist.hanging.is_empty() and book.open and Profile.hero_parts(hero) == before, "취소 시 매달린 부품은 돌아가고 도감은 그대로")
	check.call(page.go_back() and not book.open and not page.go_back(), "한 번 더 물러나면 부품 쪽으로")
	for r: Dictionary in GameDB.part_sets:
		var parts := before.duplicate()
		parts.body = r.body
		parts.weapon = r.weapon
		parts.base = "base_stone"
		parts.rune = "rune_crit"
		Profile.equip_tower(hero, parts)
		check.call(Profile.recipe_known(r.id), "직접 조립한 기술 기록 · " + r.id)
	page._server_changed()
	page.show_recipes()
	leaf._sync()
	check.call(page.Recipes.found() == GameDB.part_sets.size() and leaf.recipe_cards.values().all(func(card: Button) -> bool: return not card.disabled), "모든 조합을 중복 없이 기록")
	leaf.pick_recipe("dragon_breath")
	leaf._sync()
	leaf.main.pressed.emit()
	page._assembly.finish_swap()
	var restored := Profile.hero_parts(hero)
	check.call(restored.body == "body_fire" and restored.weapon == "weapon_cannon" and restored.base == "base_stone" and restored.rune == "rune_crit",
			"재장착은 받침과 룬을 보존")
	page.select_preset(0)
	hero = first
	check.call(Profile.hero_parts(hero) == before, "도감 재장착은 다른 특별 타워를 건드리지 않음")
	page.queue_free()
	await host.get_tree().process_frame
	Profile.open(path)
	check.call(Profile.data.tower_discoveries.size() == GameDB.part_sets.size(), "파일을 다시 읽어도 발견 기록 유지")
	GameDB.balance.gacha.own_everything = false
	Profile.unlock_all = false
	Profile.gain("part", "body_frost")
	check.call(not Profile.equip_recipe(hero, "frost_beam") and Profile.hero_parts(hero) == before, "무기 없이 몸체만 바뀌는 부분 장착 방지")
	Profile.data.erase("tower_discoveries")
	Profile.import_tower_discoveries(hero)
	check.call(Profile.recipe_known("dragon_breath") and not Profile.recipe_known("frost_beam"), "구버전 저장에서 실제 조립 세트만 복구")
	GameDB.balance.gacha.own_everything = all_owned
	Profile.unlock_all = unlocked
	Profile.data = original
	Profile.save_now()
