## 별도 로컬 저장소에서 실제 로비 입력으로 부품 선택, 비교, 장착, 이동, 되돌아가기를 확인한다.
extends Node

var _view := SubViewport.new()
var _lobby: Lobby
var _page: TowerPage
var _errors: Array[String] = []
var _dir := ""
var _prefix := ""
var _shots := 0
var _checks := 0
var _frames := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() and args[0].is_valid_filename() else "layout"
	_dir = "res://evidence/tower_lab/" + folder + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://tower_layout.json")
	Profile.unlock_all = false
	GameDB.balance["gacha"]["own_everything"] = false
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.size = Vector2i(720,1280)
	add_child(_view)
	var errors_before := GameLog.error_count
	var quick := "quick" in args
	for lang: String in (["ko"] if quick else ["ko","en","ja","zh"]):
		for height: int in ([1280,960] if quick else [1280,960,1560]):
			_prefix = "%s_%d_" % [lang,height]
			_view.size = Vector2i(720,height)
			await _exercise(lang)
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	_check(GameLog.error_count==errors_before,"no game errors")
	var result := {"captures":_shots,"checks":_checks,"issues":_errors}
	JsonIO.write(_dir+"summary.json",result,false)
	print("tower QA ",JSON.stringify(result))
	get_tree().quit(0 if _errors.is_empty() and _shots==(42 if quick else 252) else 1)


func _exercise(lang: String) -> void:
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language",lang)
	Profile.data.wallet = {"coins":153700,"gems":8300}
	for id: String in ["weapon_cannon","weapon_stargazer","weapon_pinwheel","weapon_sunprism","weapon_firefly","weapon_crystal","body_frost","rune_paw","base_stone"]:
		Profile.gain("part",id)
	_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	_lobby.enter({"tab":"tower"})
	_view.add_child(_lobby)
	_lobby._attendance.hide()
	_lobby.consent.hide()
	_page = _lobby._tower_page
	await _settle(22)
	await _shot("home")
	var grid_home := _page._grid
	var home_bar := grid_home.scroll.get_v_scroll_bar()
	var original := _inventory_layout()
	_tap(_page._filter_button)
	await _check_steady(original,"open")
	await _shot("filters")
	_check(_page._filters.is_visible_in_tree() and not _page._slots.is_visible_in_tree(),"filters replace slots")
	_check(_page._slot_strip.get_global_rect().encloses(_page._filters.get_global_rect()),"filter in slot strip")
	_tap(_page._filter_close)
	await _check_steady(original,"close")
	_check(not _page._filters.visible and _page._slots.is_visible_in_tree(),"close to slots")
	_check(not home_bar.visible or grid_home._cells[1].get_global_rect().end.x<=home_bar.global_position.x-3.,"first frame gutter")
	var book := _page._book
	_check(not book.visible and book.rows.is_empty() and _page._undo.disabled and not _page._combo_chip.visible,"manual first")
	var initial := Profile.hero_parts(_page.hero_id)
	_tap(_page._browse)
	await _shot("journal")
	_check(book.visible and not book._revealed and book._empty.visible,"no spoilers")
	_tap(book.clue)
	await _shot("clue")
	_check(book._revealed and book._line.text==T.t("tower.clue.dragon_breath"),"optional clue")
	_tap(book.clue)
	await _settle()
	_check(not book.visible and _page._slot=="weapon" and Profile.hero_parts(_page.hero_id)==initial,"try weapon")
	_check(_page._grid.item_count()==13, "catalog")
	var edge := _page._grid._cells[1].get_global_rect().end.x
	var bar := _page._grid.scroll.get_v_scroll_bar()
	_check(not bar.visible or edge <= bar.global_position.x-3.,"scroll rail clear of cards")
	for key: String in _page._tabs:
		var text: Label = _page._tabs[key].get_meta("count")
		_check(text.get_line_count()<=text.get_visible_line_count(),"slot caption "+key)
	_check(not _page._undo.is_visible_in_tree() or _page._undo.disabled,"fresh undo")
	_check(not _page._chips.legend.visible and not _page._chips.common.visible, "absent rarities")
	_check(_page._grid.item_ids().slice(0,7).all(func(id: String) -> bool: return Profile.has("part",id)), "usable first")
	_check(_page._grid.scroll.size.y >= _page._grid.cell_size(), "first row")
	_check(_page._info.get_global_rect().end.y<=_page._bench.get_global_rect().end.y, "info")
	_check(_page._grid.scroll.get_global_rect().end.y<=_lobby._page_host.get_global_rect().end.y+1., "inventory bottom")
	for slot: String in ["base","body","rune","weapon"]:
		var bounds := _page._assembly.slot_bounds(slot)
		var ratio := Vector2(0.5,0.5)
		if slot=="base":
			ratio.y = 0.74
		elif slot=="body":
			ratio = Vector2(0.25,0.68)
		_press_point(_page._stage.global_position+bounds.position+bounds.size*ratio)
		await _settle()
		_check(_page._slot==slot and not book.visible,"tower tap "+slot)
	var grid := _page._grid
	grid.scroll.scroll_vertical = int(grid.custom_minimum_size.y)
	await _settle()
	var scrolled := _inventory_layout()
	_tap(_page._filter_button)
	await _check_steady(scrolled,"bottom open")
	_tap(_page._compare_button)
	await _check_steady(scrolled,"compare on")
	_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _check_steady(scrolled,"bottom back")
	_check(not _page._filters.visible and grid.compare_damage,"back preserves comparison")
	_tap(_page._filter_button)
	await _settle()
	_tap(_page._compare_button)
	_tap(_page._filter_button)
	await _check_steady(scrolled,"bottom toggle")
	var last_id: String = grid.item_ids().back()
	var last_cell: Button
	for cell: Button in grid._cells:
		if cell.visible and cell.get_meta("part_id","")==last_id:
			last_cell = cell
	_check(last_cell!=null and grid.scroll.get_global_rect().grow(1.).encloses(last_cell.get_global_rect()),"last card in bounds")
	if last_cell!=null:
		_tap(last_cell)
		await _settle()
		_check(_page.picked_part()==last_id,"last part after scroll")
		_tap(_page._sheet.next_button)
		await _settle()
		_check(grid.scroll.scroll_vertical==0 and _page.picked_part()==grid.item_ids()[0],"comparison follows first item")
		_tap(_page._sheet.previous)
		await _settle()
		_check(_page.picked_part()==last_id and grid.scroll.get_global_rect().grow(1.).encloses(last_cell.get_global_rect()),"comparison follows last item")
		_page.close_sheet()
		var bookmark := grid.scroll.scroll_vertical
		_tap(_page._tabs.body)
		await _settle()
		_tap(_page._tabs.weapon)
		await _settle()
		_check(absi(grid.scroll.scroll_vertical-bookmark)<=1,"slot scroll position restored")
	grid.scroll.scroll_vertical = 0
	await _settle()
	_tap(_page._sort_button)
	await _shot("sort")
	_check(_page._sort_panel.visible,"sort popup")
	_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(_lobby.current_tab()=="tower" and not _page._sort_panel.visible,"sort back")
	_tap(_page._owned_button)
	await _settle()
	_check(_page._grid.item_count()==7,"owned only")
	_check(not _page._filters.visible and not _page._grid.compare_damage,"quiet default")
	var first := _page._grid._cells[0].get_global_rect()
	var third := _page._grid._cells[2].get_global_rect()
	_check(first.size.x>=320. and first.size.y>=78. and first.end.y<third.position.y and first.position.x==third.position.x,"two columns")
	_tap(_page._filter_button)
	await _settle()
	_tap(_page._compare_button)
	await _shot("metrics")
	_check(_page._grid.compare_damage and _page._filters.visible,"opt in metrics")
	for b: Button in [_page._filter_button,_page._sort_button,_page._preset_button]:
		var face := b.get_theme_stylebox("normal")
		var font := b.get_theme_font("font")
		var px := b.get_theme_font_size("font_size")
		var text_w := font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var right := (b.size.x+text_w+face.get_margin(SIDE_LEFT)-face.get_margin(SIDE_RIGHT))*0.5
		_check(right<=b.size.x-30.,"dropdown arrow space "+b.text)
	_tap(_page._compare_button)
	await _settle()
	_tap(_page._chips["epic"])
	await _settle()
	_check(not _page._combo_chip.visible and _page._grid.item_count()>0,"no answer filter")
	_check(_page._grid._cells[0].get_global_rect()==first,"rarity keeps card size")
	_tap(_page._chips["epic"])
	_tap(_page._owned_button)
	await _settle()
	_check(_page._grid.item_count()==13,"reset")
	_tap(_page._filter_button)
	await _settle()
	_tap(_page._tabs.rune)
	await _shot("rune")
	_check(not _page._combo_chip.visible and _page._grid.item_count()==13,"no combo filter on rune")
	_tap(_page._tabs.weapon)
	await _settle()
	var index := _page._grid.item_ids().find("weapon_cannon")
	if index != -1:
		_tap(_page._grid._cells[index])
	await _shot("compare")
	_check(_page._sheet._recipe=="" and not _page._sheet._pair.visible and not _page._sheet._combo_band.visible,"undiscovered preview")
	_check(_page.picked_part()=="weapon_cannon" and not Profile.recipe_known("dragon_breath"), "compare tap")
	_check(Profile.hero_parts(_page.hero_id).weapon=="weapon_crossbow", "not equipped on preview")
	_check(_lobby._page_host.get_global_rect().encloses(_page._sheet.panel.get_global_rect()),"sheet outside")
	_tap(_page._sheet.next_button)
	await _settle()
	_check(_page.picked_part()!="weapon_cannon","next")
	_tap(_page._sheet.previous)
	await _settle()
	_check(_page.picked_part()=="weapon_cannon","previous")
	_lobby._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(_lobby.current_tab()=="tower" and not _page.is_sheet_open(),"comparison back")
	_page.open_sheet("weapon_cannon")
	await _settle(13)
	if "motion" in OS.get_cmdline_user_args() and _prefix=="ko_1280_":
		await _record(54)
		_tap(_page._sheet.equip_button)
		await _record(83)
		await _shot("first")
		await _record(111)
	else:
		_tap(_page._sheet.equip_button)
		await _settle(83)
		await _shot("first")
		await _settle(73)
	await _shot("assembled")
	var badge := _page._set_badge
	var combo_width := badge.get_theme_font("font").get_string_size(badge.text,HORIZONTAL_ALIGNMENT_LEFT,-1,badge.get_theme_font_size("font_size")).x
	_check(badge.get_meta("recipe","")=="dragon_breath" and (badge.size.x-combo_width)*0.5>=38.,"combo crest clear of text")
	_check(_page._bench.get_global_rect().encloses(_page._traits_box.get_global_rect()), "combo traits")
	_check(Profile.hero_parts(_page.hero_id).weapon=="weapon_cannon" and _page.combo_text()!="","cannon combo")
	_check(Profile.recipe_known("dragon_breath") and book.rows.size()==1,"discovered once")
	_tap(_page._undo)
	await _settle(55)
	_check(Profile.hero_parts(_page.hero_id)==initial and Profile.recipe_known("dragon_breath"),"undo keeps discovery")
	_tap(_page._filter_button)
	await _settle()
	_tap(_page._chips["epic"])
	await _settle()
	_tap(_page._combo_chip)
	await _shot("empty")
	_check(_page._empty_area.is_visible_in_tree(),"empty after combo")
	for grade: String in ["rare","epic"]:
		var label: Label = _page._chips[grade].get_meta("caption")
		var w := label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
		_check(w<=label.size.x+1.,"filter grade "+grade)
	_tap(_page._reset)
	await _settle()
	_tap(_page._combo_chip)
	await _settle()
	_check(_page._grid.item_count()==1,"known pair filter")
	_tap(_page._combo_chip)
	await _settle()
	_tap(_page._browse)
	await _shot("found")
	if book.rows.has("dragon_breath"):
		_tap(book.rows.dragon_breath.button)
	await _shot("recall")
	_check(book.overlay.visible and Profile.hero_parts(_page.hero_id)==initial, "preview only")
	_check(_lobby._page_host.get_global_rect().encloses(book.panel.get_global_rect()), "preview bounds")
	_tap(book.apply)
	await _settle(158)
	_check(Profile.hero_parts(_page.hero_id).weapon=="weapon_cannon" and not book.overlay.visible,"recall")
	_tap(_page._manual)
	await _settle()
	_page.open_sheet("weapon_cannon")
	await _shot("known")
	_check(_page._sheet._pair.visible and _page._sheet._recipe=="dragon_breath","known pair")
	_tap(_page._sheet._pair)
	await _settle()
	_check(book.picked=="dragon_breath" and book.apply.disabled,"known shortcut")
	_page.go_back()
	_check(_page.is_sheet_open(),"return to part")
	_page.close_sheet()
	_tap(_page._preset_button)
	await _settle()
	var symbol := _page._auto._symbol
	_check(symbol.size.x<=30. and symbol.position.y>=8. and symbol.get_rect().end.x<_page._auto._caption.position.x,"recommend spacing")
	_check(_page._auto._caption.get_rect().end.x<_page._auto.size.x-16.,"recommend text margin")
	_tap(_page._presets[1])
	await _settle()
	_check(Profile.preset_index(_page.hero_id)==1,"set")
	_tap(_page._preset_button)
	await _settle()
	_tap(_page._auto)
	await _settle(165)
	await _shot("recommended")
	_check(_page._bench.get_global_rect().encloses(_page._traits_box.get_global_rect()),"recommended traits")
	_tap(_page._preset_button)
	await _settle()
	_tap(_page._presets[0])
	await _settle()
	_page.open_sheet("weapon_moonstar")
	await _shot("locked")
	_check(_page._sheet._recipe=="dragon_breath" and _page._sheet._losing,"lost combo preview")
	_check(_lobby._page_host.get_global_rect().encloses(_page._sheet.panel.get_global_rect()),"locked panel")
	_check(_page._sheet.jump.visible and _page._sheet.equip_button.disabled,"locked actions")
	_check(not _page._combo_fx.is_playing(),"unobstructed sheet")
	_tap(_page._sheet.jump)
	await _settle(18)
	_check(_lobby.current_tab()=="gacha" and _lobby._gacha_page.pool()=="part","part pool")
	_check(not _page._assembly.is_processing(),"hidden preview sleeps")
	_check(not _page._dial.is_processing(),"hidden dial sleeps")
	Profile.gain("part","weapon_moonstar")
	_lobby.select_tab("tower",false)
	await _settle()
	_page.open_sheet("weapon_moonstar")
	_check(not _page._sheet.jump.visible and not _page._sheet.equip_button.disabled,"new drop after return")
	if _view.size.y==960:
		await _review_parts()
	Profile.unlock_all = true
	_page._server_changed()
	_page._clear_filters()
	_page.close_sheet()
	await _settle()
	for slot: String in ["base","body","rune","weapon"]:
		_tap(_page._tabs[slot])
		await _shot("all_"+slot)
		_check(_page._slot==slot and _page._grid.item_count()==13, "all "+slot)
		var visible_cells := _page._grid._cells
		for tile: Button in visible_cells:
			if tile.visible:
				_check(tile.size.x>=320 and tile.size.y>=78 and not tile.accessibility_name.is_empty(),"large readable card "+slot)
	var samples: Array[Dictionary] = _page.shown_items("weapon").duplicate(true)
	var grades := ["common","rare","epic","legend"]
	for i: int in samples.size():
		samples[i].rarity = grades[i%4]
		samples[i].equipped = i==4
		samples[i].locked = i>=5
		samples[i].combo = false
	_page._grid.set_items(samples)
	await _shot("tiers")
	Profile.unlock_all = false
	_lobby.queue_free()
	await get_tree().process_frame


func _inventory_layout() -> Array:
	var grid := _page._grid
	var state := [_page._toolbar.get_global_rect(),_page._filter_button.get_global_rect(),
			grid.scroll.get_global_rect(),grid.scroll.scroll_vertical,grid.cell_size()]
	for item: Button in grid._cells:
		if item.visible:
			state.append([item.get_meta("part_id"),item.get_global_rect()])
	return state


func _check_steady(before: Array, action: String) -> void:
	var stable := true
	for frame: int in 6:
		await RenderingServer.frame_post_draw
		if before!=_inventory_layout():
			stable = false
	_check(stable,"steady inventory "+action)


func _review_parts() -> void:
	var available := _lobby._page_host.get_global_rect()
	for slot: String in TowerCraft.SLOTS:
		_page.select_slot(slot)
		for id: String in _page._grid.item_ids():
			_page.open_sheet(id)
			await _settle(4)
			var sheet := _page._sheet
			var action := sheet.jump if sheet.jump.visible else sheet.equip_button
			for line: Label in [sheet.combo_label,sheet._combo_detail]:
				if line.is_visible_in_tree():
					var span := line.get_theme_font("font").get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,line.get_theme_font_size("font_size")).x
					_check(span<=line.size.x+1,"combo width / "+id)
			_check(available.encloses(sheet.panel.get_global_rect()),"compare / %s %s in %s" % [id,sheet.panel.get_global_rect(),available])
			_check(available.encloses(action.get_global_rect()),"button / "+id)
			var label: Label = sheet._candidate.title
			var needed := label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
			_check(needed<=label.size.x+1,"name / "+id)


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(_prefix+label)


func _record(count: int) -> void:
	for i: int in count:
		await RenderingServer.frame_post_draw
		if i%2==0:
			var err := _view.get_texture().get_image().save_png(_dir+"f%03d.png"%_frames)
			if err != OK:
				_errors.append("video frame %d"%_frames)
			_frames += 1


func _tap(button: Control) -> void:
	_press_point(button.get_global_rect().get_center())


func _press_point(point: Vector2) -> void:
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = point
		e.global_position = e.position
		e.pressed = down
		_view.push_input(e,true)


func _settle(n := 5) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(label: String) -> void:
	await _settle(16)
	await RenderingServer.frame_post_draw
	_check(_view.get_texture().get_image().save_png(_dir+_prefix+label+".png")==OK,label)
	_shots += 1
