## 지도 오른쪽 잿불룡부터 준비창, 편성·복귀까지 실제 버튼 위치를 누른다.
## godot --path . res://tools/verify/boss_ready_shots.tscn [-- 폴더이름]
extends Node

const LANGS := ["ko", "en", "ja", "zh"]
const HEIGHTS := [960, 1280, 1560]
var _screen := SubViewport.new()
var _lobby: Lobby
var _dir := ""
var _prefix := ""
var _issues: Array[String] = []
var _captures := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := "ready_" + Time.get_datetime_string_from_system().replace(":", "")
	if not args.is_empty() and args[0].is_valid_filename():
		folder = args[0]
	_dir = "res://evidence/boss/%s/" % folder
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_screen.size = Vector2i(720, HEIGHTS[0])
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://boss_ready_preview.json")
	Profile.unlock_all = true
	Gacha.date_override = "2026-12-17"
	var languages := ["ko"] if "quick" in args else LANGS
	for lang: String in languages:
		for height: int in HEIGHTS:
			_screen.size.y = height
			_prefix = "%s_%d_" % [lang, height]
			await _scenario(lang)
	Gacha.date_override = ""
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	var summary := { "languages": languages, "heights": HEIGHTS, "captures": _captures, "issues": _issues }
	var file := FileAccess.open(_dir + "summary.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(summary, "\t"))
	file.close()
	print("boss_ready: ", ProjectSettings.globalize_path(_dir), " ", summary)
	get_tree().quit(0 if _issues.is_empty() else 1)


func _scenario(lang: String) -> void:
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language", lang)
	var unlock := str(GameDB.bal("boss.unlock_stage", ""))
	var stars := {}
	for id: String in GameDB.stage_ids():
		if id == unlock:
			break
		stars[id] = 3
	Profile.data.story = { "stars": stars, "stage": unlock }
	_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	_lobby.enter({})
	_screen.add_child(_lobby)
	var page := _lobby._battle_page
	var sheet := _lobby._boss
	var bell: Button = page.side_buttons.boss
	await _settle()
	page.stage_map._follow_t = 0.0
	page.stage_map.scroll.scroll_vertical = int(page.stage_map.follow_target())
	var scroll := page.stage_map.scroll.scroll_vertical
	var chapter := page.chapter_id
	await _capture("home")
	_expect(bell.accessibility_description == BattlePage.ShortcutButton.boss_lock(), "lock explanation")
	_expect(is_equal_approx(bell.position.y, page.side_buttons.mail.position.y), "bell row")
	_tap(bell)
	await _settle()
	_expect(sheet.visible and sheet.launch_button.disabled, "locked")
	_expect(sheet.launch_button.text == BattlePage.ShortcutButton.boss_lock(), "lock title")
	await _capture("locked")
	_tap(sheet.get_meta("side_close"))
	_expect(not _lobby.overlay_open(), "close")
	stars[unlock] = 3
	page.refresh_badges()
	_expect(bell.accessibility_description == "", "unlock")
	var video := _prefix=="ko_1280_" and "video" in OS.get_cmdline_user_args()
	if video:
		DirAccess.make_dir_recursive_absolute(_dir+"frames")
		await _film(0,30)
	_press(bell, true)
	await _capture("pressed")
	if video:
		await _film(30,40)
	_press(bell, false)
	if video:
		await _film(40,460)
		_expect(not sheet.board.is_processing(),"autoplay end")
		sheet.board.replay()
	await _settle()
	_expect(sheet.visible and not sheet.launch_button.disabled, "open")
	_expect(sheet.reward.text == str(Profile.raid_reward()) and sheet.best.text == "—", "first reward")
	await _capture("ready")
	for i: int in 2:
		_tap(sheet.board.pads[i])
		_expect(sheet.board._only == i and sheet.board.is_processing(), "replay " + str(i))
	for i: int in [1,2,0]:
		_tap(sheet._steps[i])
		_expect(sheet.board._phase==i and sheet._steps[i].button_pressed and sheet.board._only==1, "guide "+str(i))
		if i!=0:
			sheet.board._process(1.42 if i==1 else 0.68)
			await _capture("evade" if i==1 else "strike")
	sheet.board._process(7.0)
	_expect(not sheet.board.is_processing() and sheet.board._phase==2, "guide end")
	for tab: String in ["character", "weapon", "tower"]:
		_tap(sheet.edit_buttons[tab])
		_expect(sheet.returning and not sheet.visible and _lobby.current_tab() == tab, "edit " + tab)
		if tab == "character":
			_lobby._character_page.view("mage")
			_lobby._character_page.select_button.pressed.emit()
		elif tab == "weapon":
			_lobby._weapon_page.view("starlight_staff")
			_lobby._weapon_page.equip_button.pressed.emit()
		_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await _settle()
		_expect(_lobby.current_tab() == "battle" and sheet.visible and not sheet.returning, "return " + tab)
	_expect(sheet._items.character.text == Gacha.item_name("character", "mage"), "hero")
	_expect(sheet._items.weapon.text == Gacha.item_name("weapon", "starlight_staff"), "weapon")
	_expect(Profile.data.raid.is_empty(), "no battle requested")
	await _capture("return")
	var version := str(int(GameDB.bal("boss.rules_version", 1)))
	Profile.data.raid = { "first_won": true, "records": { version: { "best_ms": 208542 } } }
	sheet.refresh()
	_expect(sheet.reward.text == str(int(GameDB.bal("boss.daily_coins", 0))) and sheet.best.text == "03:28.542", "daily reward")
	Profile.data.raid.daily_day = Gacha.today()
	sheet.refresh()
	_expect(sheet.reward.text == "0" and not sheet.launch_button.disabled, "claimed reward")
	await _capture("claimed")
	_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_expect(not _lobby.overlay_open() and page.chapter_id == chapter and page.stage_id == unlock and Profile.current_stage() == unlock, "story stage")
	_expect(page.stage_map.scroll.scroll_vertical == scroll, "story scroll")
	_lobby.queue_free()
	await get_tree().process_frame


func _film(first: int, end: int) -> void:
	for tick: int in range(first,end):
		await RenderingServer.frame_post_draw
		if tick%2==0:
			var shot := _screen.get_texture().get_image()
			_expect(shot.save_jpg(_dir+"frames/%04d.jpg"%(tick/2),0.96)==OK,"video")


func _press(button: Button, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center()
	event.global_position = event.position
	event.pressed = down
	_screen.push_input(event, true)


func _tap(button: Button) -> void:
	_press(button, true)
	_press(button, false)


func _settle() -> void:
	await get_tree().create_timer(0.26).timeout
	for i: int in 4:
		await get_tree().process_frame


func _expect(ok: bool, where: String) -> void:
	if not ok:
		_issues.append(_prefix + where)


func _capture(label: String) -> void:
	for i: int in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var canvas := Rect2(Vector2.ZERO, _screen.size)
	var sheet := _lobby._boss
	if sheet.visible:
		var frame: Control = sheet.get_meta("side_frame")
		_expect(canvas.grow(1).encloses(frame.get_global_rect()), label + " frame")
		_expect(frame.get_global_rect().encloses(sheet.launch_button.get_global_rect()), label + " launch")
		for button: Button in sheet.edit_buttons.values():
			_expect(absf(button.global_position.y - sheet.edit_buttons.character.global_position.y) <= 1.0, label + " edit alignment")
		for button: Button in sheet.board.pads:
			_expect(sheet.board.get_global_rect().encloses(button.get_global_rect()), label + " pad")
		for button: Button in sheet._steps:
			_expect(frame.get_global_rect().encloses(button.get_global_rect()) and button.size.y>=52,label+" guide tap")
		for scroll: ScrollContainer in sheet.find_children("*", "ScrollContainer", true, false):
			_expect(scroll.get_child(0).size.x <= scroll.size.x + 1, label + " scroll width")
			_expect(scroll.get_child(0).size.y <= scroll.size.y + 1, label + " scroll height")
		for text: Label in sheet.find_children("*", "Label", true, false):
			if text.is_visible_in_tree() and text.clip_text:
				var font := text.get_theme_font("font")
				var width := font.get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, text.get_theme_font_size("font_size")).x
				_expect(width <= text.size.x + 1, label + " clip " + text.text)
	else:
		for b: Button in _lobby._battle_page.side_buttons.values():
			_expect(_lobby._page_host.get_global_rect().encloses(b.get_global_rect()) and b.size.y >= 72, label + " shortcut")
	_expect(_screen.get_texture().get_image().save_png(_dir + _prefix + label + ".png") == OK, label + " save")
	_captures += 1
