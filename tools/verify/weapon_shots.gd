## 실제 로비의 무기 탭. --fixed-fps 60 res://tools/verify/weapon_shots.tscn -- 폴더 [quick]
extends Node

const Rite := preload("res://game/app/pages/enhance_rite.gd")
## 이름 → 진짜로 나오는 화면 크기 (4:3 태블릿 · 10:16 태블릿 · 긴 폰)
const SHAPES := { "960": Vector2i(960, 1280), "1080": Vector2i(800, 1280), "1560": Vector2i(720, 1560) }

var screen := SubViewport.new()
var lobby: Lobby
var page: WeaponPage
var directory := ""
var issues: Array[String] = []
var shots := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args.size() > 0 and args[0].is_valid_filename() else "review"
	directory = "res://evidence/weapon/" + folder + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	screen.size = Vector2i(720, 1280)
	add_child(screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	GameDB.balance["gacha"]["own_everything"] = false
	Profile.unlock_all = false
	for lang: String in (["ko"] if args.has("quick") else ["ko", "en", "ja", "zh"]):
		Profile.open("user://armory_%s_%d.json" % [lang, Time.get_ticks_usec()])
		Profile.data = Profile.DEFAULTS.duplicate(true)
		Profile.data.wallet = {"coins": 6400, "gems": 1500}
		Profile.set_setting("language", lang)
		for id: String in ["obsidian_greatsword","royal_blade","starlight_staff","venom_kris","dragon_lance"]:
			Profile.gain("weapon",id)
		Profile.gain("character", "mage")
		Profile.select_class("swordsman")
		Profile.set_enhance_level("weapon","obsidian_greatsword", 3)
		screen.size = Vector2i(720,1280)
		lobby = (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
		lobby.enter({"tab":"weapon"})
		screen.add_child(lobby)
		page = lobby._weapon_page
		if args.has("bench"):
			await _benchmark()
			lobby.queue_free()
			await _settle(3)
			get_tree().quit()
			return
		await _shot(lang+"_open")
		_expect(page.viewing() == "training_sword" and page.equip_button.disabled, lang+"_starter")
		var wheel := InputEventMouseButton.new()
		wheel.position = page._scroll.get_global_rect().get_center()
		wheel.global_position = wheel.position
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		for down: bool in [true, false]:
			wheel.pressed = down
			screen.push_input(wheel, true)
			await get_tree().process_frame
		await _settle(3)
		_expect(page._scroll.scroll_vertical > 0 and page.viewing() == "training_sword", lang+"_scroll")
		page.view("dawn_saber")
		var shown: float = page._info.values.damage.text.to_float() - String.num(HeroLoadout.stats("swordsman", "training_sword").damage, 1).to_float()
		_expect(is_equal_approx(page._info.changes.damage.text.to_float(), snappedf(shown, 0.1)), lang + "_rounded_delta")
		page._show_worn()
		await _tap(page.weapon_buttons["obsidian_greatsword"])
		await _shot(lang+"_compare")
		_expect(page.viewing() == "obsidian_greatsword" and Profile.worn_weapon("swordsman") == "training_sword", lang+"_preview")
		await _tap(page._info._tabs[1])
		_expect(page._info._skills.visible, lang+"_tab")
		await _shot(lang+"_skills")
		await _tap(page._info._tabs[0])
		await _tap(page.equip_button)
		await _shot(lang+"_equipped")
		_expect(Profile.worn_weapon("swordsman") == "obsidian_greatsword" and page._info.changes["damage"].text == "–", lang+"_equipped")
		await _tap(page._sort)
		if lang == "ko":
			await _shot(lang+"_menu")
		await _tap(page.slip._rows.get_child(WeaponPage.SORTS.find("weapon.by_attack")))
		_expect(page._sort_key == "weapon.by_attack" and not page._menu.visible, lang+"_sort")
		var damage := INF
		for card: Button in page._grid.get_children():
			var current := float(HeroLoadout.stats("swordsman", page.weapon_buttons.find_key(card))["damage"])
			_expect(current <= damage, lang+"_order")
			damage = current
		if lang == "ko":
			await _shot(lang+"_damage")
		page._scroll.ensure_control_visible(page.weapon_buttons["glacier_heart"])
		await _tap(page.weapon_buttons["glacier_heart"])
		await _shot(lang+"_locked")
		_expect(page.viewing() == "glacier_heart" and page._summon.visible and page.loadout.enhance_button.disabled, lang+"_locked")
		await _tap(page._filters[1])
		_expect(page.viewing() == "obsidian_greatsword" and not page.weapon_buttons["glacier_heart"].visible, lang+"_owned")
		page._sort_by("weapon.by_owned")
		page.view("starlight_staff")
		for shape: String in SHAPES:
			screen.size = SHAPES[shape]
			await _shot(lang + "_" + shape)
			if shape == "960":
				var second: Control = page._grid.get_child(page._grid.columns)
				_expect(page._scroll.get_global_rect().encloses(second.get_global_rect()), lang+"_second_row")
				_expect(page._worn_name.text.contains("+3"), lang+"_baseline_level")
				await _tap(page._info._tabs[1])
				await _shot(lang+"_short_skills")
				await _tap(page._info._tabs[0])
		screen.size = Vector2i(720,1280)
		await _settle(6)
		await _tap(page._return)
		_expect(page.viewing() == "obsidian_greatsword", lang+"_return")
		var coins := Profile.currency("coins")
		var cost := Enhance.cost("weapon", page.viewing())
		await _tap(page.loadout.enhance_button)
		await _shot(lang+"_enhance")
		await _after_rite()
		_expect(Enhance.level("weapon", "obsidian_greatsword") == 4 and Profile.currency("coins") == coins - cost, lang+"_upgrade")
		await _tap(page.equip_button)
		_expect(Profile.worn_weapon("swordsman") == "training_sword" and page.viewing() == "obsidian_greatsword", lang+"_unequip")
		Profile.set_enhance_level("weapon", "starlight_staff", 2)
		page.view("starlight_staff")
		var kept := Profile.currency("coins")
		await _tap(page.loadout.enhance_button)
		await _shot(lang+"_shortage")
		_expect(page.loadout._price.dupes.text == "0/1" and Profile.currency("coins") == kept and Enhance.level("weapon", "starlight_staff") == 2, lang+"_shortage")
		Profile.gain("weapon", "starlight_staff")
		page.refresh()
		await _tap(page.loadout.enhance_button)
		await _shot(lang+"_unlock")
		await _after_rite()
		_expect(Enhance.level("weapon", "starlight_staff") == 3 and Enhance.dupes_have("weapon", "starlight_staff") == 0, lang+"_unlock")
		lobby._select_class("mage")
		_expect(page.viewing() == "oak_staff", lang+"_hero")
		page._set_filter(false)
		page.view("starlight_staff")
		for key: String in WeaponPage.SORTS:
			page._sort_by(key)
			await _settle(5)
			_expect(page._scroll.get_global_rect().encloses(page.weapon_buttons[page.viewing()].get_global_rect()), lang+"_reveal_"+key)
			_expect(page._sort._label.get_minimum_size().y <= page._sort.size.y, lang+"_"+key)
		page._info.show_skills(true)
		for id: String in GameDB.weapons:
			page.view(id)
			await _settle(2)
			_check_copy(lang, page._info)
		page._info.show_skills(false)
		for id: String in GameDB.weapons:
			page.view(id)
			await _settle(1)
			_check_copy(lang, page._info)
			var after := HeroLoadout.stats("mage", id)
			_expect(page._info.values.damage.text == String.num(after.damage, 1), lang + "_damage_" + id)
		page.view("glacier_heart")
		await _settle(8)
		var wallet: Dictionary = Profile.data.wallet.duplicate()
		await _tap(page._summon)
		_expect(lobby._gacha_page.pool() == "weapon" and lobby._gacha_page.is_visible_in_tree() and wallet == Profile.data.wallet, lang+"_summon")
		lobby.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	JsonIO.write(directory+"summary.json", {"shots":shots, "issues":issues,"errors":GameLog.error_count}, false)
	print("WEAPONS ",directory, " ",shots.size(), " ", issues)
	get_tree().quit(0 if issues.is_empty() and GameLog.error_count == 0 else 1)


func _expect(ok: bool, step: String) -> void:
	if not ok:
		issues.append(step)


## 동일한 35개 카드를 순환하며 선택 처리 시간과 렌더링 완료까지의 시간을 따로 기록한다.
func _benchmark() -> void:
	await _settle(50)
	var results := {}
	for mode: String in ["stats", "skills"]:
		page._info.show_skills(mode == "skills")
		await _settle(20)
		var cpu := PackedInt64Array()
		var draw := PackedInt64Array()
		for cycle: int in 7:
			for id: String in GameDB.weapons:
				await get_tree().process_frame
				var start := Time.get_ticks_usec()
				(page.weapon_buttons[id] as Button).pressed.emit()
				var done := Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				if cycle > 0:
					cpu.append(done - start)
					draw.append(Time.get_ticks_usec() - start)
		results[mode] = {"dispatch_us": _distribution(cpu), "draw_us": _distribution(draw)}
	JsonIO.write(directory + "measurements.json", results, false)
	print("ARMORY ", results)


func _distribution(samples: PackedInt64Array) -> Dictionary:
	samples.sort()
	return {"n":samples.size(), "median":samples[floori(samples.size() * 0.5)], "p95":samples[ceili(samples.size() * 0.95)-1]}


func _tap(control: Control) -> void:
	await _settle(3)
	var point := control.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		screen.push_input(event, true)
		await get_tree().process_frame
	await _settle(3)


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
	await _settle(29)
	await RenderingServer.frame_post_draw
	var action := page.equip_button if page.equip_button.visible else page._summon
	_expect(action.get_global_rect().end.y < page._scroll.global_position.y and
			page._scroll.get_global_rect().end.y <= page.get_global_rect().end.y, id + "_layout")
	_check_copy(id.get_slice("_", 0), page)
	if page._enhance_fx.visible:
		_expect(not page._enhance_fx._panel.get_global_rect().intersects(page._info.get_global_rect()) and page._enhance_fx._panel.get_global_rect().end.y < action.global_position.y, id + "_feedback_bounds")
	var img := screen.get_texture().get_image()
	if img.save_png(directory+id+".png") != OK or not page.is_visible_in_tree():
		issues.append(id)
	shots[id] = { "selected":page.viewing(), "area":str(page.get_global_rect()), "action":str(action.get_global_rect()),
			"scroll":str(page._grid.get_parent().get_global_rect()), "cards":page.card_count() }


func _check_copy(lang: String, root: Control) -> void:
	for label: Label in root.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or not label.clip_text or label.text.is_empty():
			continue
		var width := 0.0
		for row: String in label.text.split("\n"):
			width = maxf(width, label.get_theme_font("font").get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x)
		if width > label.size.x + 1.0:
			var issue := "%s %s %.1f > %.1f" % [lang, label.text, width, label.size.x]
			if not issues.has(issue):
				issues.append(issue)
