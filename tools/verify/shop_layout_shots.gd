## 로비 상점 실화면. 모든 상품은 로컬 테스트 계정으로 확인창에서 취소한다.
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
var _timings := {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := "check_" + Time.get_datetime_string_from_system().replace(":", "")
	if not args.is_empty() and args[0].is_valid_filename():
		folder = args[0]
	_dir = "res://evidence/shop_layout/%s/" % folder
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_screen.size = Vector2i(720, HEIGHTS[0])
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://shop_layout_preview.json")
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
	var summary := { "languages": languages, "heights": heights, "captures": _captures, "issues": _issues, "checks": _checks, "refresh_usec": _timings }
	var file := FileAccess.open(_dir + "summary.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(summary, "\t"))
	file.close()
	print("shop_layout: ", ProjectSettings.globalize_path(_dir), " ", summary)
	get_tree().quit(0 if _issues.is_empty() else 1)


func _scenario(lang: String) -> void:
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language", lang)
	Profile.data.wallet = { "gems": 1500, "coins": 6400 }
	_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	_lobby.enter({ "tab": "battle", "cleared": "" })
	_screen.add_child(_lobby)
	var shop := _lobby._shop_page
	await _settle()
	_tap(_lobby._wallet_buttons["coin"])
	await _settle()
	_expect(_lobby.current_tab() == "gacha" and shop.section() == "currency", "wallet from battle")
	_expect(shop._currency_scroll.get_global_rect().grow(1).encloses(shop._coin_group.get_global_rect()), "first coin visit")
	_tap(_lobby._wallet_buttons["gem"])
	await _settle()
	_tap(shop._chips["gacha"])
	await _settle()
	await _capture("gacha")
	for chip: Button in shop._chips.values():
		var title: Label = chip.get_meta("title")
		var icon: Control = chip.get_meta("icon")
		var pad := chip.get_global_rect().grow_individual(-9, 0, -9, 0)
		_expect(pad.encloses(title.get_global_rect()) and pad.encloses(icon.get_global_rect()), "tab padding " + title.text)
	var home := shop.gacha.home
	for pool: String in home.rows:
		_expect(home.get_global_rect().grow(1).encloses(home.rows[pool].get_global_rect()), "home " + pool)
	_tap(home.rows["character"])
	await _settle()
	_expect(not shop.gacha.is_home(), "pool")
	_tap(shop.gacha.rates_button)
	await _settle()
	_expect(shop.gacha.is_rates_open(), "rates")
	_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_expect(not shop.gacha.is_rates_open() and not shop.gacha.is_home(), "close rates")
	_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_expect(_lobby.current_tab() == "gacha" and shop.gacha.is_home(), "close pool")
	await _settle()
	var start := Time.get_ticks_usec()
	_expect(shop.buy_buttons.size() == GameDB.shop_ids().size(), "catalog")
	for i: int in 100:
		shop.refresh()
	_timings[_prefix] = (Time.get_ticks_usec() - start) / 100.0
	for section: String in ["special", "packages", "currency"]:
		_tap(shop._chips[section])
		await _settle()
		_expect(shop.section() == section, "tab " + section)
		var host: Control = shop._hosts[section]
		var scroll := host.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
		await _capture(section)
		_check_text(host, section)
		if section == "packages":
			_expect(scroll.get_v_scroll_bar().max_value <= scroll.size.y + 1, "package fit")
			for id: String in ["vip", "starter"]:
				var stamp: Control = shop._limits[id]
				for piece: Node in stamp.get_parent().get_children():
					if piece is ShopArt:
						_expect(not stamp.get_global_rect().intersects(piece.get_global_rect()), "badge art " + id)
		if section == "currency":
			_expect(shop._jump.visible == (scroll.get_v_scroll_bar().max_value > scroll.size.y + 1), "jump visibility")
		for id: String in shop.buy_buttons:
			var b: Button = shop.buy_buttons[id]
			if not b.is_visible_in_tree():
				continue
			scroll.ensure_control_visible(b)
			await _frames(3)
			_expect(host.get_global_rect().grow(1).encloses(b.get_global_rect()), "inside " + id)
			_expect(b.text == ShopPage.price_of(GameDB.shop[id]), "price " + id)
			_tap(b)
			await _frames(17)
			if not shop.confirm_open():
				_expect(false, "missing " + id)
				continue
			_expect(shop._pending == id, "pending " + id)
			_expect(_lobby.get_global_rect().grow(-12).encloses(shop._dialog.get_global_rect()), "bounds " + id + str(shop._dialog.get_global_rect()))
			_expect(shop._dialog.get_global_rect().grow(1).encloses(shop._accept.get_global_rect()), "accept " + id)
			_expect(shop._confirm_price.text == b.text, "total " + id)
			_check_text(shop._dialog, id)
			if id in ["hero_bundle", "all_in_one", "gems_650", "coins_120k", "vip"]:
				await _capture("review_" + id)
			var cancel: Button
			for item: Button in shop._confirm.find_children("*", "Button", true, false):
				if item.text == T.t("shop.cancel"):
					cancel = item
			if cancel != null and shop._dialog.get_global_rect().encloses(cancel.get_global_rect()):
				_tap(cancel)
			_expect(not shop.confirm_open(), "cancel " + id)
			shop._cancel()
			await _frames(2)
		if scroll.scroll_vertical > 0:
			await _capture(section + "_end")
	_tap(_lobby._wallet_buttons["gem"])
	await _settle()
	_expect(shop.section() == "currency" and shop._currency_scroll.scroll_vertical == 0, "gem shortcut")
	if shop._jump.is_visible_in_tree():
		_tap(shop._jump)
		await _frames(3)
		_expect(shop._currency_scroll.get_global_rect().grow(1).encloses(shop._coin_group.get_global_rect()), "coin jump")
	_tap(_lobby._wallet_buttons["gem"])
	await _settle()
	_tap(_lobby._wallet_buttons["coin"])
	await _settle()
	_expect(shop._currency_scroll.get_global_rect().grow(1).encloses(shop._coin_group.get_global_rect()), "coin shortcut")
	await _capture("exchange")
	Profile.data.wallet.gems = 16
	shop.refresh()
	shop.ask_purchase("coins_120k")
	await _settle()
	await _capture("short")
	_expect(shop._accept.disabled, "short")
	_tap(_lobby._profile_button)
	_tap(_lobby._nav["battle"]["cell"])
	await _frames(2)
	_expect(not _lobby.is_settings_open() and _lobby.current_tab() == "gacha" and shop.confirm_open(), "modal input")
	_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_expect(_lobby.current_tab() == "gacha" and not shop.confirm_open(), "back")
	shop._cancel()
	_lobby.select_tab("gacha", false)
	shop.show_section("packages")
	Profile.data.shop.perks = ["no_ads", "speed_x2"]
	shop.refresh()
	await _settle()
	await _capture("owned")
	_check_text(shop._hosts.packages, "owned")
	_expect(shop.buy_buttons.vip.disabled, "vip held")
	shop.ask_purchase("all_in_one")
	await _settle()
	await _capture("overlap")
	_check_text(shop._dialog, "overlap")
	_expect(not shop._difference.visible, "all in one carries no VIP perk")
	_expect(Profile.currency("gems") == 16 and Profile.currency("coins") == 6400 and Profile.data.shop.bought.is_empty(), "no transaction")
	_lobby.queue_free()
	await _frames(2)


func _check_text(root: Control, key: String) -> void:
	for label: Label in root.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.text.is_empty():
			continue
		var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		_expect(width <= label.size.x + 1, "%s %s %.1f > %.1f" % [key, label.text, width, label.size.x])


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
