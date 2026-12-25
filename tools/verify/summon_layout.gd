## 소환 홈과 세 종류의 상세 화면을 실제 로비에서 열어 조작 영역과 비용 표시를 점검한다.
extends Node

const LANGS := ["ko", "en", "ja", "zh"]
const HEIGHTS := [960, 1280, 1560]
var _screen := SubViewport.new()
var _lobby: Lobby
var _dir := ""
var _prefix := ""
var _issues: Array[String] = []
var _captures := 0
var _checks := 0



func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := "check_" + Time.get_datetime_string_from_system().replace(":", "")
	if not args.is_empty() and args[0].is_valid_filename():
		folder = args[0]
	_dir = "res://evidence/summon_layout/%s/" % folder
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_screen.size = Vector2i(720, HEIGHTS[0])
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://summon_layout_preview.json")
	Profile.unlock_all = true
	Gacha.date_override = "2026-12-17"
	var heights := [960, 1280] if "quick" in args else HEIGHTS
	if "wide" in args:
		heights = [1280]
		_screen.size.x = 2276
	var languages := ["ko"] if "quick" in args else LANGS
	for lang: String in languages:
		for height: int in heights:
			_screen.size.y = height
			_prefix = "%s_%d_" % [lang, height]
			await _scenario(lang)
			_expect(_lobby == null or not is_instance_valid(_lobby), "scenario complete")
	Gacha.date_override = ""
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	var summary := { "languages": languages, "heights": heights, "captures": _captures, "issues": _issues, "checks": _checks }
	var file := FileAccess.open(_dir + "summary.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(summary, "\t"))
	file.close()
	print("summon_layout: ", ProjectSettings.globalize_path(_dir), " ", summary)
	get_tree().quit(0 if _issues.is_empty() else 1)


func _scenario(lang: String) -> void:
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language", lang)
	Profile.data.wallet = { "gems": 1500, "coins": 6400 }
	_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	_lobby.enter({ "tab": "gacha", "cleared": "" })
	_screen.add_child(_lobby)
	var page := _lobby._gacha_page
	await _settle()
	await _capture("home")
	var common: Vector2 = page.home._row_parts["character"]._action.size
	for pool: String in Gacha.POOLS:
		var row: Control = page.home._row_parts[pool]
		_expect(row._action.size == common, "home dimensions " + pool)
		_expect(row.get_global_rect().grow(-8).encloses(row._action.get_global_rect()), "home inset " + pool)
		_expect(not row._action.get_global_rect().intersects(row._pity.get_global_rect()), "home pity " + pool)
	_expect(page.home.free_button.size.y == common.y, "daily height")
	_expect(not page.home._daily_face.is_processing(), "static daily")
	_expect(not page.reveal._again_face.is_processing(), "static retry")
	var carousel := page.home.carousel
	var bounds := carousel.cta_rect()
	_expect(bounds.size.y == common.y, "banner height")
	_expect(Rect2(Vector2.ZERO, carousel.size).grow(-6).encloses(bounds), "banner padding")
	var cta := carousel.get_global_rect().position + bounds.get_center()
	_at(cta, true)
	await _frames(4)
	await _capture("banner_down")
	_at(cta, false)
	await _settle()
	_expect(not page.is_home(), "enter pool")
	for id: String in Gacha.POOLS:
		_tap(page.banner_buttons[id])
		await _settle()
		_expect(page.pool() == id, "select " + id)
		_expect(page._one_face._face == page._ten_face._face, "consistent frames " + id)
		_expect(page._one_face.is_processing() and page._ten_face.is_processing(), "active seals " + id)
		var one := page.one_button.get_global_rect()
		var ten := page.ten_button.get_global_rect()
		var in_line := is_equal_approx(one.position.x, ten.position.x) and one.end.y <= ten.position.y if ScreenMode.landscape(page) \
				else is_equal_approx(one.position.y, ten.position.y) and one.end.x <= ten.position.x
		_expect(page.one_button.size == page.ten_button.size and in_line, "pull dimensions " + id)
		_expect(page.stage.preview_extent().y >= 125, "small " + id + str(page.stage.preview_extent()))
		_expect(page._tag_host.get_global_rect().position.y >= page.stage.get_global_rect().end.y - GachaStage.FOOTER * page.stage.get_global_transform().get_scale().y, "footer " + id)
		_expect(page._gauge.get_global_rect().end.y < page.stage.get_global_rect().end.y, "meter " + id)
		_expect(not page.one_button.get_global_rect().intersects(page.ten_button.get_global_rect()), "separation " + id)
		_labels(page._detail, id)
		_expect(page._one_face.caption == T.t("gacha.pull.free_action"), "free " + id)
		await _capture(id)
		var mid := page.stage.get_global_rect().get_center()
		_at(mid, true)
		_at(mid, false)
		await _frames(35)
		_expect(page.stage.is_reacting(), "preview " + id)
		await _capture(id + "_react")
		_tap(page.banner_buttons[id])
		await _settle()
		if id == "character":
			await _held(page.one_button, "free_down")
			await _held(page.ten_button, "ten_down")
		Profile.record_gacha(id, 8, Gacha.today())
		page._refresh()
		await _frames(3)
		_expect(page._one_face.cost_text == ShopPage.grouped(Gacha.cost(id, 1)), "single " + id)
		_expect(page._ten_face.cost_text == ShopPage.grouped(Gacha.cost(id, Gacha.ten_count())), "ten " + id)
		await _capture(id + "_paid")
		if id == "weapon":
			await _held(page.one_button, "one_down")
		if id == "part":
			_tap(page.rates_button)
			await _settle()
			_expect(not page._one_face.is_processing() and not page._ten_face.is_processing(), "paused seals")
			await _capture("rates")
			page.close_rates()
		Profile.add_tickets(id, Gacha.ten_count() + 2)
		page._refresh()
		await _frames(3)
		_expect(page._ten_face.owned_text != "", "ticket " + id)
		_expect(page._one_face._face == page._ten_face._face, "ticket frames " + id)
		if id == "weapon":
			await _capture("tickets")
		Profile.add_tickets(id, -Gacha.ten_count())
		page._refresh()
		await _frames(3)
		_expect(page._one_face.owned_text != "" and page._ten_face.owned_text == "", "mixed " + id)
		if id == "character":
			await _capture("mixed")
		Profile.add_tickets(id, -2)
		for button: Button in [page.one_button, page.ten_button, page.rates_button, page.back_button]:
			_expect(page.get_global_rect().grow(1).encloses(button.get_global_rect()), "bounds " + id + button.accessibility_name)
		_expect(not page.reveal.is_playing(), "cancel hold " + id)
	Profile.data.wallet = { "gems": 2, "coins": 10 }
	page._refresh()
	await _settle()
	_expect(page._ten_face.short and page._one_face.short, "short")
	_expect(page._one_face._face == page._ten_face._face, "short frames")
	await _capture("short")
	_tap(page.back_button)
	await _settle()
	_expect(page.is_home(), "back")
	await _capture("home_used")
	_labels(page.home, "home used")
	for i: int in range(1, carousel.slide_count()):
		carousel.go(1)
		await _frames(34)
		await _capture("slide_" + str(i))
		_expect(Rect2(Vector2.ZERO, carousel.size).grow(-6).encloses(carousel.cta_rect()), "cta " + str(i))
	if lang == "ko":
		await _local_draws(page)
	_lobby.queue_free()
	await _frames(2)


func _local_draws(page: GachaPage) -> void:
	Profile.data.wallet = { "gems": 4800, "coins": 9900 }
	Profile.data.gacha = Profile.DEFAULTS.gacha.duplicate(true)
	page.open_pool("character")
	await _settle()
	var amount := Profile.currency("gems")
	_tap(page.one_button)
	await _frames(4)
	_expect(page.reveal.is_playing() and not Gacha.free_ready("character") and Profile.currency("gems") == amount, "free pull")
	page.reveal.skip()
	await _frames(3)
	_tap(page.reveal.ok_button)
	await _settle()
	_tap(page.one_button)
	await _frames(4)
	amount -= Gacha.cost("character", 1)
	_expect(page.reveal.is_playing() and Profile.currency("gems") == amount, "paid pull")
	page.reveal.skip()
	await _frames(3)
	_tap(page.reveal.ok_button)
	await _settle()
	_tap(page.ten_button)
	await _frames(4)
	amount -= Gacha.cost("character", Gacha.ten_count())
	_expect(page.reveal.is_playing() and Profile.currency("gems") == amount, "ten pull")
	page.reveal.skip()
	await _settle()
	await _capture("result")
	_expect(page.reveal.flipped_count() == Gacha.ten_count(), "ten results")
	_tap(page.reveal.ok_button)
	await _settle()
	Profile.add_tickets("weapon", Gacha.ten_count())
	_tap(page.banner_buttons["weapon"])
	await _settle()
	_tap(page.ten_button)
	await _frames(4)
	_expect(page.reveal.is_playing() and Profile.currency("gems") == amount and Profile.tickets("weapon") == 0, "ten ticket pull")
	page.reveal.close()


func _labels(root: Node, key: String) -> void:
	for label: Label in root.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.text.is_empty():
			continue
		var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		_expect(width <= label.size.x + 1, "%s %s %.1f > %.1f" % [key, label.text, width, label.size.x])


func _at(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = down
	_screen.push_input(event, true)


func _held(button: Button, id: String) -> void:
	var origin := button.get_global_rect()
	_press(button, true)
	await _frames(4)
	_expect(button.get_draw_mode() == BaseButton.DRAW_PRESSED, "press " + id)
	_expect(button.get_global_rect() == origin, "fixed hit area " + id)
	var face: Control = button.get_child(0)
	_expect(Rect2(Vector2.ZERO, origin.size).grow(-4).encloses(face._face), "pressed inset " + id)
	await _capture(id)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = Vector2(4, 4)
	motion.global_position = motion.position
	motion.relative = motion.position - button.get_global_rect().get_center()
	_screen.push_input(motion, true)
	await _frames(2)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = Vector2(4, 4)
	up.global_position = up.position
	_screen.push_input(up, true)
	await _frames(15)
	_expect(button.get_global_rect() == origin, "release area " + id)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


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
	_checks += 1
	if not ok:
		_issues.append(_prefix + where)


func _capture(label: String) -> void:
	for i: int in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_expect(_screen.get_texture().get_image().save_png(_dir + _prefix + label + ".png") == OK, label + " save")
	_captures += 1
