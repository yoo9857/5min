## 로비 용사 선택 화면의 반복 가능한 비교용 시나리오. 별도 로컬 저장만 사용한다.
extends Node

const Rite := preload("res://game/app/pages/enhance_rite.gd")
## 이름 → 진짜로 나오는 화면 크기 (4:3 태블릿 · 10:16 태블릿 · 긴 폰)
const SHAPES := { "960": Vector2i(960, 1280), "1080": Vector2i(800, 1280), "1560": Vector2i(720, 1560) }

var screen := SubViewport.new()
var lobby: Lobby
var page: CharacterPage
var directory := ""
var issues: Array[String] = []
var shots := {}
var baseline := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args.size() > 0 and args[0].is_valid_filename() else "current"
	directory = "res://evidence/hero_selection/" + folder + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	baseline = args.has("baseline")
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	screen.size = Vector2i(720, 1280)
	add_child(screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	GameDB.balance["gacha"]["own_everything"] = false
	Profile.unlock_all = false
	for lang: String in (["ko"] if args.has("quick") else ["ko", "en", "ja", "zh"]):
		Profile.open("user://heroes_%s_%d.json" % [lang, Time.get_ticks_usec()])
		Profile.data = Profile.DEFAULTS.duplicate(true)
		Profile.data.wallet = {"coins": 6400, "gems": 1500}
		Profile.set_setting("language", lang)
		for id: String in GameDB.classes:
			if id not in ["warlock", "frost_witch", "paladin", "druid"]:
				Profile.gain("character", id)
		Profile.gain("weapon", "obsidian_greatsword")
		Profile.equip_weapon("swordsman", "obsidian_greatsword")
		Profile.select_class("swordsman")
		Profile.set_enhance_level("weapon", "obsidian_greatsword", 3)
		Profile.set_enhance_level("character", "swordsman", 2)
		Profile.set_enhance_level("character", "berserker", 4)
		Profile.set_enhance_level("character", "knight", 2)
		screen.size = Vector2i(720,1280)
		lobby = (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
		lobby.enter({"tab":"character"})
		screen.add_child(lobby)
		page = lobby._character_page
		await _settle(24)
		if args.has("bench"):
			await _benchmark()
			lobby.queue_free()
			await _settle(3)
			get_tree().quit()
			return
		await _shot(lang + "_open")
		page.view("berserker")
		await _shot(lang + "_compare")
		page.show_skills(true)
		await _shot(lang + "_skills")
		page.open_art()
		await _shot(lang + "_gallery")
		page.close_art()
		page.show_skills(false)
		page.view("frost_witch")
		await _shot(lang + "_locked")
		page.view("bellkeeper")
		await _shot(lang + "_live")
		for shape: String in SHAPES:
			screen.size = SHAPES[shape]
			await _settle(5)
			page._show_card()
			await _shot(lang + "_" + shape)
			if shape == "960":
				page.show_skills(true)
				await _shot(lang + "_short_skills")
				page.show_skills(false)
		screen.size = Vector2i(720,1280)
		await _settle(6)
		if not baseline:
			await _exercise(lang)
		lobby.queue_free()
		await _settle(3)
	JsonIO.write(directory + "summary.json", {"shots":shots, "issues":issues,"errors":GameLog.error_count}, false)
	print("HEROES ",directory, " ",shots.size(), " ", issues)
	get_tree().quit(0 if issues.is_empty() and GameLog.error_count == 0 else 1)


func _benchmark() -> void:
	var results := {}
	for mode: String in ["stats", "skills"]:
		page.show_skills(mode == "skills")
		await _settle(20)
		var cpu := PackedInt64Array()
		var draw := PackedInt64Array()
		for cycle: int in 9:
			for id: String in GameDB.classes:
				await get_tree().process_frame
				var start := Time.get_ticks_usec()
				(page.class_buttons[id] as Button).pressed.emit()
				var done := Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				if cycle > 0:
					cpu.append(done - start)
					draw.append(Time.get_ticks_usec() - start)
		results[mode] = {"dispatch_us": _distribution(cpu), "draw_us": _distribution(draw)}
	JsonIO.write(directory + "measurements.json", results, false)
	print("HEROES ", results)


func _distribution(samples: PackedInt64Array) -> Dictionary:
	samples.sort()
	return {"n":samples.size(), "median":samples[floori(samples.size() * 0.5)], "p95":samples[ceili(samples.size() * 0.95)-1]}


func _expect(ok: bool, description: String) -> void:
	if not ok and not issues.has(description):
		issues.append(description)


func _tap(node: Control) -> void:
	await _settle(5)
	var point := node.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		screen.push_input(event, true)
		await get_tree().process_frame
	await _settle(6)


func _exercise(lang: String) -> void:
	_expect(page._picture.is_live() and page._picture.is_processing(), lang+"_live")
	await _tap(page._return)
	_expect(page.viewing() == "swordsman" and not page._picture.is_live(), lang+"_back")
	await _tap(page._order.button)
	await _shot(lang + "_menu")
	await _tap(page._order.slip._rows.get_child(page._order.KEYS.find("weapon.by_attack")))
	_expect(page._order.key == "weapon.by_attack" and not page._order.visible, lang+"_order")
	await _shot(lang+"_attack")
	await _tap(page._filters[1])
	_expect(page._owned_only and not page.class_buttons["frost_witch"].visible, lang+"_filter")
	for sort_key: String in page._order.KEYS:
		page._order.select(sort_key)
		await _settle(5)
		_expect(page._scroll.get_global_rect().encloses(page.class_buttons[page.viewing()].get_global_rect()), lang+"_shown_"+sort_key)
		var last := INF
		for id: String in page._visible_ids:
			_expect(Profile.has("character", id), lang+"_owned_only")
			if sort_key not in ["weapon.by_attack", "collection.by_hp"]:
				continue
			var stat := "damage" if sort_key == "weapon.by_attack" else "max_hp"
			var n := float(HeroLoadout.stats(id, Profile.worn_weapon(id))[stat])
			_expect(n <= last and page._sort_badges[id].text == String.num(n, 1 if stat == "damage" else 0), lang+"_score_"+id)
			last = n
	await _tap(page._art_button)
	_expect(page.art_open(), lang + "_art")
	var start := page._visible_ids.find("swordsman")
	page.gallery.cycle(-1)
	var candidate := page._visible_ids[posmod(start-1, page._visible_ids.size())]
	_expect(page.gallery.current == candidate and Profile.has("character", candidate), lang + "_art_order")
	await _tap(page.gallery.inspect)
	_expect(not page.art_open() and page.viewing() == candidate and Profile.selected_class() == "swordsman", lang+"_art_preview")
	page._order.select("collection.by_active")
	await _settle(6)
	await _tap(page.class_buttons["berserker"])
	_expect(page.viewing() == "berserker" and Profile.selected_class() == "swordsman", lang+"_tap")
	await _tap(page._switches[1])
	_expect(page._skills.visible, lang+"_skills")
	await _tap(page._switches[0])
	await _tap(page.select_button)
	_expect(page.select_button.disabled and Profile.selected_class() == "berserker" and lobby._weapon_page.viewing() == Profile.worn_weapon("berserker"), lang+"_deploy")
	await _shot(lang+"_deployed")
	await _tap(page.class_buttons["knight"])
	var coins := Profile.currency("coins")
	await _tap(page.loadout.enhance_button)
	await _shot(lang+"_shortage")
	_expect(page._enhance_fx.visible and Profile.currency("coins") == coins and Enhance.level("character", "knight") == 2, lang+"_material")
	Profile.gain("character", "knight")
	var price := Enhance.cost("character", "knight")
	page.refresh_look()
	await _tap(page.loadout.enhance_button)
	await _shot(lang+"_enhance")
	await _after_rite()
	_expect(Enhance.level("character", "knight") == 3 and Profile.currency("coins") == coins - price and page._enhance_fx._extra.visible, lang+"_upgrade")
	await _tap(page._filters[0])
	for shape: Vector2i in [SHAPES["960"], Vector2i(720, 1280)]:
		screen.size = shape
		await _settle(8)
		for id: String in GameDB.classes:
			page.view(id)
			await _settle(3)
			_check_layout(lang, id)
			page.show_skills(true)
			await _settle(2)
			_check_layout(lang, id)
			page.show_skills(false)
	page.view("frost_witch")
	await _settle(6)
	var wallet: Dictionary = Profile.data.wallet.duplicate()
	await _tap(page._summon)
	_expect(lobby._gacha_page.pool() == "character" and lobby._gacha_page.is_visible_in_tree() and wallet == Profile.data.wallet, lang+"_summon")


func _check_layout(lang: String, id: String) -> void:
	var tag := lang + "_" + id
	_expect(page._picture.hero == id and page._picture.texture != null, tag+"_picture")
	_expect(page._scroll.get_global_rect().encloses(page.class_buttons[id].get_global_rect()), tag+"_selected")
	_expect(page.loadout.get_global_rect().end.y <= page._scroll.global_position.y, tag+"_actions")
	if not page._skills.visible:
		var stats := HeroLoadout.stats(id, Profile.worn_weapon(id))
		for entry: Array in page.STATS:
			var value := String.num(stats[entry[0]], entry[2])
			if entry[0] == "attack_interval":
				value = T.t("collection.seconds", [value])
			_expect(page._stats_labels[entry[0]].text == value, tag + "_" + str(entry[0]))
	for label: Label in page.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.text.is_empty() or not label.clip_text:
			continue
		var wrapped := label.autowrap_mode != TextServer.AUTOWRAP_OFF
		var width := FitText.need(label, wrapped) if wrapped else 0.0
		if not wrapped:
			for row: String in label.text.split("\n"):
				width = maxf(width, label.get_theme_font("font").get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x)
		var room := label.size.y if wrapped else label.size.x
		_expect(width <= room + 1, "%s %s %d > %d" % [lang, label.text, width, room])


## 강화 의식이 끝나 책이 다시 눌릴 때까지
func _after_rite() -> void:
	for i: int in 600:
		await get_tree().process_frame
		if page.find_children("*", "", true, false).all(func(node: Node) -> bool: return node.get_script() != Rite):
			return


func _settle(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


func _shot(id: String) -> void:
	await _settle(25)
	await RenderingServer.frame_post_draw
	if not baseline:
		if id.ends_with("_960") or id.ends_with("_1560"):
			var visible_cards := 0
			for card: Button in page.class_buttons.values():
				if card.visible and page._scroll.get_global_rect().encloses(card.get_global_rect()):
					visible_cards += 1
			_expect(visible_cards >= (8 if id.ends_with("_960") else 13), id + "_rows_" + str(visible_cards))
		if page._enhance_fx.visible:
			_expect(not page._enhance_fx._panel.get_global_rect().intersects(page._detail_bio.get_global_rect()), id+"_fx")
	var img := screen.get_texture().get_image()
	if img.save_png(directory+id+".png") != OK or not page.is_visible_in_tree():
		issues.append(id)
	shots[id] = { "selected":page.viewing(), "area":str(page.get_global_rect()), "action":str(page.select_button.get_global_rect()),
			"scroll":str(page._scroll.get_global_rect()), "cards":page.card_count() }
