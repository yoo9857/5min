## godot --path . --fixed-fps 60 res://tools/verify/pass_lobby_shots.tscn
## 별도 프로필로 1장 완료 → 2장 진입 → 3장 예고, 전환과 깃발 배치를 네 언어에서 확인한다.
extends Node

var _dir := "res://evidence/chapter2/lobby/"

var screen := SubViewport.new()
var page: BattlePage
var issues: Array[String] = []
var shots := {}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].is_valid_filename():
		_dir = "res://evidence/chapter2/" + args[0] + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	for lang: String in GameDB.locales():
		await _check(lang)
		if "quick" in args:
			break
	JsonIO.write(_dir + "summary.json", {"shots": shots, "issues": issues, "errors": GameLog.error_count}, false)
	print("PASS LOBBY ", shots.size(), " ", issues, " errors=", GameLog.error_count)
	get_tree().quit(0 if issues.is_empty() and GameLog.error_count == 0 else 1)


func _check(lang: String) -> void:
	Profile.open("user://pass_lobby_%s_%d.json" % [lang, Time.get_ticks_usec()])
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language", lang)
	Profile.select_class("swordsman")
	screen.size = Vector2i(720, 1280)
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({})
	screen.add_child(lobby)
	page = lobby._battle_page
	await _wait(8)
	await _shot(lang + "_forest", 4)
	page._next.pressed.emit()
	_expect(page.prepare_stage() == "" and page.start_button.text.contains("1-10"), lang + "_lock")
	await _shot(lang + "_locked")
	for id: String in GameDB.stage_ids("forest"):
		Profile.record_stage(id, true, 3)
	_expect(page.celebrate("forest_10") and page.start_button.disabled, lang + "_stamp")
	var world := page.stage_map
	await _wait(5)
	world._process(world._phase_end(3) - float(world._cele.t))
	await _shot(lang + "_clear", 3)
	world.finish_celebration()
	_expect(page.chapter_id == "pass" and page.prepare_stage() == "pass_1", lang + "_next")
	await _shot(lang + "_pass_1")
	_expect(world._trails.size() == 9, lang + "_trails")
	var positions: Array[Rect2] = []
	for hit: Button in world._buttons.values():
		for old: Rect2 in positions:
			_expect(not old.intersects(hit.get_rect()), lang + "_overlap_" + hit.accessibility_name)
		positions.append(hit.get_rect())
	for id: String in GameDB.stage_ids("pass"):
		page.refresh()
		await _wait(3)
		_expect(page.stage_id == id and page._threat.texture != null, lang + "_" + id + "_pick")
		_check_copy(lang + "_" + id)
		if id in ["pass_5", "pass_10"] or (lang == "ko" and id != "pass_1"):
			await _shot(lang + "_" + id)
		if id == "pass_3":
			await _read_tabs(lang, true)
		if id != "pass_10":
			Profile.record_stage(id, true, 3)
	page._next.pressed.emit()
	_expect(page.start_button.disabled and page.prepare_stage() == "", lang + "_teaser")
	await _shot(lang + "_castle")
	page._prev.pressed.emit()
	page._prev.pressed.emit()
	_expect(Profile.current_stage() == "pass_10" and page.prepare_stage() == "forest_10", lang + "_back")
	page._next.pressed.emit()
	_expect(page.prepare_stage() == "pass_10", lang + "_again")
	screen.size = Vector2i(720, 960)
	await _wait(8)
	page.select_stage("pass_3")
	await _settle_map(2, lang + "_backtrack")
	await _shot(lang + "_short_stage", 3)
	await _read_tabs(lang + "_short", false)
	for id: String in GameDB.stage_ids("pass"):
		page.select_stage(id)
		await _wait(3)
		_check_copy(lang + "_short_" + id)
	await _settle_map(9, lang + "_return")
	await _shot(lang + "_960")
	lobby.queue_free()
	await _wait(3)


func _settle_map(index: int, tag: String) -> void:
	var world := page.stage_map
	for frame: int in 150:
		if world._follow_t <= 0.0:
			break
		await get_tree().process_frame
	_expect(is_equal_approx(world._hero_at, float(index)), tag + "_arrived")
	var y := world.node_at(index).y - world.scroll.scroll_vertical
	_expect(y > 40 and y < world.scroll.size.y - 20, tag + "_visible")
	_expect(absf(world.follow_target() - world.scroll.scroll_vertical) < 18, tag + "_tracking")


func _check_copy(tag: String) -> void:
	for label: Label in [page._stage_name, page._stage_note, page._threat_name, page._title, page._stage_code, page._card._danger]:
		if not label.visible:
			continue
		_expect(BattlePage.text_need(label, false) <= label.size.x + 1.0, tag + " " + label.text)
	_expect(BattlePage.text_need(page._stage_text, true) <= page._text_box.size.y + 1.0, tag + "_body")
	_expect(page._stage_text.text.replace("\n", " ") == page._card.synopsis.replace("\n", " "), tag + "_copy")


func _read_tabs(tag: String, all_heroes: bool) -> void:
	var selected := Profile.current_stage()
	var start := page.start_button.get_global_rect()
	var origin := page._card.get_global_rect()
	var tabs := page._card.tabs
	_click(tabs[1])
	await _shot(tag + "_plot", 28)
	_expect(page._card.synopsis == T.t("tale.pass_3." + ("after" if Profile.stage_stars("pass_3") > 0 else "scene")).replace("|", "\n"), tag + "_plot")
	_check_copy(tag + "_plot")
	_click(tabs[2])
	await _shot(tag + "_hero", 28)
	_click(tabs[2])
	await _wait(2)
	_expect(tabs[2].button_pressed and not tabs[1].button_pressed, tag + "_repeat_hero")
	_expect(page._card.synopsis == T.t("tale.pass_3.diary"), tag + "_bio")
	for id: String in GameDB.classes:
		page.show_hero(id)
		await _wait(3)
		_check_copy(tag + "_" + id)
		_expect(page._stage_name.text == T.t("class.archivist.hero"), tag + "_name_" + id)
		if all_heroes and (tag == "ko" or id in ["priest", "archivist"]):
			await _shot(tag + "_" + id, 3)
	page.show_hero("swordsman")
	_click(tabs[0])
	await _wait(4)
	_expect(page._card.synopsis == T.t("stage.pass_3.synopsis"), tag + "_stage")
	_expect(page.stage_id == "pass_3" and Profile.current_stage() == selected, tag + "_save")
	_expect(start == page.start_button.get_global_rect() and origin == page._card.get_global_rect(), tag + "_position")


func _click(tab: Button) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = tab.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = down
		screen.push_input(event, true)


func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


func _expect(ok: bool, label: String) -> void:
	if not ok:
		issues.append(label)


func _shot(id: String, frames: int = 33) -> void:
	await _wait(frames)
	await RenderingServer.frame_post_draw
	var img := screen.get_texture().get_image()
	_expect(img != null and img.save_png(_dir + id + ".png") == OK, id)
	shots[id] = {"stage": page.stage_id, "chapter": page.chapter_id, "start": page.start_button.text,
		"height": screen.size.y, "map": str(page.stage_map.size), "hero": str(page.stage_map._hero.position)}
	print(id, " ", page.stage_id)
