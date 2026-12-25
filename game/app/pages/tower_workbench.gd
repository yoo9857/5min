## 타워 작업대의 배치와 입력 연결. 조립 상태와 행동은 TowerPage가 관리한다.
extends RefCounted

const Forge := preload("res://game/app/pages/tower_skin.gd")


static func build(page: TowerPage) -> void:
	_build_bench(page)
	_build_filters(page)
	_build_grid(page)
	_build_sort(page)


static func _build_bench(page: TowerPage) -> void:
	page._column.add_child(page._bench)
	page._bench.clip_contents = true
	page._bench.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	page._bench.resized.connect(page._bench.queue_redraw)
	ShopSkin.place(page._bench,page._dial,10,0,10,0,Rect2(0,0,0.42,1))
	ShopSkin.place(page._bench,page._stage,10,9,10,-27,Rect2(0,0,0.42,1))
	page._assembly = preload("res://game/ui/tower_hoist.gd").new()
	ShopSkin.place(page._stage,page._assembly,0,0,0,0)
	ShopSkin.place(page._stage,page._guide,0,0,0,0)
	page._guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page._guide.draw.connect(TowerPage.Layout.guide.bind(page))
	page._stage.gui_input.connect(page._tap_tower)
	page._tap_hint = ShopSkin.text(T.t("tower.book_touch"),17,TowerPage.CAPTION_COLOR,HORIZONTAL_ALIGNMENT_CENTER)
	page._tap_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(page._bench,page._tap_hint,17,-44,0,-12,Rect2(0,1,0.42,0))
	ShopSkin.fit(page._tap_hint,17,13)
	page._set_badge = ShopSkin.text("",20,Forge.LIGHT,HORIZONTAL_ALIGNMENT_CENTER)
	Forge.set_strip(page._set_badge)
	ShopSkin.place(page._bench,page._set_badge,20,-46,0,-12,Rect2(0,1,0.42,0))
	page._info.alignment = BoxContainer.ALIGNMENT_CENTER
	ShopSkin.place(page._bench,page._info,12,11,-23,-11,Rect2(0.42,0,0.58,1))
	var hero: Dictionary = GameDB.hero_towers[page.hero_id]
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation",9)
	page._info.add_child(title)
	var sigil := Forge.picture(Forge.TOWER)
	sigil.custom_minimum_size = Vector2(39,38)
	title.add_child(sigil)
	page._headline = ShopSkin.text(T.data("hero_tower",page.hero_id,"name",str(hero.name)),32,Forge.LIGHT)
	var heading := Control.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(heading)
	ShopSkin.place(heading,page._headline,0,0,0,0)
	ShopSkin.fit(page._headline,28,17)
	page._preset_button = Forge.dropdown("")
	page._preset_button.custom_minimum_size = Vector2(117,46)
	page._preset_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	page._preset_button.pressed.connect(page._open_presets)
	page._preset_button.draw.connect(func() -> void:
		var at := Vector2(page._preset_button.size.x-16,page._preset_button.size.y*0.5)
		page._preset_button.draw_colored_polygon(PackedVector2Array([at+Vector2(-5,-3),at+Vector2(5,-3),at+Vector2(0,4)]),Forge.GOLD))
	title.add_child(page._preset_button)
	page._feedback = ShopSkin.text("",20,Forge.MINT)
	ShopSkin.place(heading,page._feedback,0,0,0,0)
	page._feedback.hide()
	var plate := Forge.stat_plate()
	page._info.add_child(plate.frame)
	var lines: VBoxContainer = plate.box
	var main := _stat_cell(str(TowerPage.STAT_ROWS[0][1]),38,true)
	lines.add_child(main.cell)
	page._stat_labels["dps"] = main.value
	lines.add_child(Forge.rule(false))
	var small := HBoxContainer.new()
	small.add_theme_constant_override("separation",7)
	lines.add_child(small)
	for i: int in range(1,TowerPage.STAT_ROWS.size()):
		if i > 1:
			small.add_child(Forge.rule(true))
		var cell := _stat_cell(str(TowerPage.STAT_ROWS[i][1]),26,false)
		small.add_child(cell.cell)
		page._stat_labels[TowerPage.STAT_ROWS[i][0]] = cell.value
	page._traits_box = HFlowContainer.new()
	page._traits_box.add_theme_constant_override("h_separation",5)
	page._traits_box.add_theme_constant_override("v_separation",3)
	page._info.add_child(page._traits_box)
	page._column.add_child(page._tools)
	page._tools.add_theme_constant_override("separation",7)
	page._tools.draw.connect(Forge.nav_rail.bind(page._tools))
	page._tools.sort_children.connect(page._tools.queue_redraw)
	page._browse = Forge.option("",true)
	page._browse.size_flags_stretch_ratio = 1.24
	page._manual = Forge.option(T.t("tower.manual"),true)
	page._browse.pressed.connect(func() -> void:
		Sfx.play("click")
		page._combo_fx.stop()
		page.show_recipes())
	page._manual.pressed.connect(func() -> void:
		Sfx.play("click")
		page.select_slot(page._slot))
	page._tools.add_child(page._manual)
	page._tools.add_child(page._browse)
	page._undo = Forge.option(T.t("tower.undo"),true)
	page._undo.draw.connect(func() -> void:
		var at := Vector2(page._undo.size.x*0.5-61.,page._undo.size.y*0.5)
		var tint := Forge.GOLD if not page._undo.disabled else TowerPage.CAPTION_COLOR
		page._undo.draw_arc(at+Vector2(2,1),8.,-PI*0.5,PI*0.58,16,tint,2.,true)
		page._undo.draw_line(at+Vector2(2,-7),at+Vector2(-9,-7),tint,2.,true)
		page._undo.draw_polyline(PackedVector2Array([at+Vector2(-4,-12),at+Vector2(-9,-7),at+Vector2(-4,-2)]),tint,2.,true))
	page._undo.pressed.connect(func() -> void:
		if page.undo():
			Sfx.play("click"))
	page._tools.add_child(page._undo)
	for i: int in GameDB.hero_towers.size():
		var preset := Forge.chip(T.t("tower.preset",[i+1]))
		preset.custom_minimum_size = Vector2(212,60)
		preset.pressed.connect(func() -> void:
			Sfx.play("click")
			page._sort_panel.hide()
			page.select_preset(i))
		page._preset_choices.add_child(preset)
		page._presets.append(preset)
	page._auto.custom_minimum_size = Vector2(232,64)
	Forge.press_edges(page._auto)
	Forge.action(page._auto,false,T.t("tower.auto"),Forge.RECOMMEND)
	page._auto.accessibility_name = T.t("tower.auto")
	page._preset_choices.add_child(page._auto)
	page._slots.add_theme_constant_override("separation",7)
	page._slots.sort_children.connect(page._guide.queue_redraw)
	page._column.add_child(page._slot_strip)
	ShopSkin.place(page._slot_strip,page._slots,0,0,0,0)
	for slot: String in TowerCraft.SLOTS:
		page._slots.add_child(_slot_tile(page, slot))


static func _stat_cell(caption_key: String, value_font: int, wide: bool) -> Dictionary:
	var line: BoxContainer = HBoxContainer.new() as BoxContainer if wide else VBoxContainer.new() as BoxContainer
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_constant_override("separation", 6 if wide else -1)
	var caption := ShopSkin.text(T.t(caption_key), TowerPage.CAPTION_FONT, TowerPage.CAPTION_COLOR,HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(caption)
	ShopSkin.fit(caption,TowerPage.CAPTION_FONT,15)
	var value := ShopSkin.text("0",value_font,Forge.GOLD if wide else Color("fff7df"),HORIZONTAL_ALIGNMENT_RIGHT if wide else HORIZONTAL_ALIGNMENT_CENTER)
	value.clip_text = not wide
	line.add_child(value)
	return {"cell":line, "value":value}


static func _slot_tile(page: TowerPage, slot: String) -> Button:
	var b := Forge.button()
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		page.select_slot(slot))
	var icon := Forge.picture(null)
	b.draw.connect(Forge.bay.bind(b))
	ShopSkin.place(b,icon,15,14,69,-16,Rect2(0,0,0,1))
	var caption := ShopSkin.text(T.t(str(TowerPage.SLOT_KEYS[slot])),22,Forge.LIGHT,HORIZONTAL_ALIGNMENT_CENTER)
	ShopSkin.place(b,caption,75,-33,-7,-4,Rect2(0,0.5,1,0))
	ShopSkin.fit(caption,22,15)
	var count := ShopSkin.text("",18,TowerPage.CAPTION_COLOR,HORIZONTAL_ALIGNMENT_CENTER)
	count.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	count.add_theme_constant_override("line_spacing",-2)
	ShopSkin.place(b,count,74,-6,-8,31,Rect2(0,0.5,1,0))
	ShopSkin.fit(count,18,13)
	page._tabs[slot] = b
	b.set_meta("icon",icon)
	b.set_meta("caption",caption)
	b.set_meta("count",count)
	return b


static func _build_filters(page: TowerPage) -> void:
	page._column.add_child(page._toolbar)
	page._toolbar.add_theme_constant_override("separation",7)
	var head := HBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.size_flags_stretch_ratio = 1.98
	head.add_theme_constant_override("separation",7)
	page._toolbar.add_child(head)
	page._storage = ShopSkin.text("",24,Forge.LIGHT)
	page._storage.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ShopSkin.fit(page._storage,24,15)
	head.add_child(page._storage)
	page._count = ShopSkin.text("",18,TowerPage.CAPTION_COLOR,HORIZONTAL_ALIGNMENT_CENTER)
	page._count.clip_text = false
	head.add_child(page._count)
	page._owned_button = Forge.option(T.t("tower.owned_only"))
	page._owned_button.pressed.connect(func() -> void:
		Sfx.play("click")
		page._show_owned(not page._owned_only))
	page._toolbar.add_child(page._owned_button)
	page._filter_button = Forge.dropdown(T.t("tower.filter.title"))
	page._filter_button.pressed.connect(func() -> void:
		Sfx.play("click")
		page._toggle_filters())
	page._filter_button.draw.connect(func() -> void:
		var at := Vector2(page._filter_button.size.x-19.,page._filter_button.size.y*0.5)
		var d := -3. if page._filters.visible else 3.
		page._filter_button.draw_polyline(PackedVector2Array([at+Vector2(-5,d),at-Vector2(0,d),at+Vector2(5,d)]),Forge.GOLD,2.,true))
	page._toolbar.add_child(page._filter_button)
	page._sort_button = Forge.dropdown("")
	page._sort_button.text = T.t(str(TowerPage.SORT_KEYS[page._sort]))
	page._sort_button.accessibility_name = T.t("tower.sort_label", [page._sort_button.text])
	page._sort_button.size_flags_stretch_ratio = 1.24
	page._sort_button.pressed.connect(page._open_sort)
	page._sort_button.draw.connect(func() -> void:
		var p := Vector2(page._sort_button.size.x - 18,page._sort_button.size.y*0.5)
		page._sort_button.draw_colored_polygon(PackedVector2Array([p+Vector2(-6,-4),p+Vector2(6,-4),p+Vector2(0,4)]),Forge.GOLD))
	page._toolbar.add_child(page._sort_button)
	page._filters.add_theme_constant_override("separation",5)
	page._filters.hide()
	ShopSkin.place(page._slot_strip,page._filters,10,10,-10,-10)
	page._slot_strip.resized.connect(page._slot_strip.queue_redraw)
	page._slot_strip.draw.connect(func() -> void:
		if page._filters.visible:
			Forge.panel(page._slot_strip,Rect2(Vector2.ZERO,page._slot_strip.size),15,Color("223b5b")))
	for rarity: String in ["","legend","epic","rare","common"]:
		var chip := Forge.chip(T.t("collection.all") if rarity == "" else TowerPage.rarity_name(rarity),true)
		chip.pressed.connect(func() -> void:
			Sfx.play("click")
			page.set_filter("" if page._rarity == rarity else rarity,page._combo_only))
		page._filters.add_child(chip)
		if rarity != "":
			Forge.tier_badge(chip,rarity)
		page._chips[rarity] = chip
	page._combo_chip = Forge.chip(T.t("tower.filter.combo"),true)
	page._combo_chip.size_flags_stretch_ratio = 1.24
	page._combo_chip.pressed.connect(func() -> void:
		Sfx.play("click")
		page.set_filter(page._rarity,not page._combo_only))
	page._filters.add_child(page._combo_chip)
	page._compare_button = Forge.chip(T.t("tower.compare_dps"),true)
	page._compare_button.size_flags_stretch_ratio = 1.54
	page._compare_button.pressed.connect(func() -> void:
		Sfx.play("click")
		page._grid.set_comparison(not page._grid.compare_damage)
		page._refresh_chips())
	page._filters.add_child(page._compare_button)
	var closer := page._filter_close
	closer.custom_minimum_size.x = 54
	closer.focus_mode = Control.FOCUS_NONE
	closer.accessibility_name = T.t("tower.filter.title")+" "+T.t("tower.sheet.close")
	Forge.press_edges(closer)
	Forge.mark(closer,false)
	closer.draw.connect(func() -> void:
		var at := closer.size*0.5
		for width: float in [6.,3.]:
			for diagonal: Vector2 in [Vector2(8,8),Vector2(8,-8)]:
				closer.draw_line(at-diagonal,at+diagonal,Forge.INK if width>3. else Forge.LIGHT,width,true))
	page._filters.add_child(closer)


static func _build_sort(page: TowerPage) -> void:
	ShopSkin.place(page,page._sort_panel,0,0,0,0)
	page._sort_panel.z_index = TowerPage.SHEET_Z - 1
	page._sort_panel.hide()
	page._sort_panel.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			page._sort_panel.accept_event()
			page._sort_panel.hide())
	page._sort_panel.add_child(page._sort_choices)
	page._sort_panel.add_child(page._preset_choices)
	page._sort_choices.add_theme_constant_override("separation",2)
	for mode: String in TowerPage.SORTS:
		var item := Forge.chip(T.t(str(TowerPage.SORT_KEYS[mode])))
		item.custom_minimum_size = Vector2(226,60)
		item.pressed.connect(func() -> void:
			Sfx.play("click")
			page.set_sort(mode))
		page._sort_choices.add_child(item)
		page._menu_buttons.append(item)


static func _build_grid(page: TowerPage) -> void:
	var area := page._inventory
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page._column.add_child(area)
	var scroll := ScrollContainer.new()
	ShopSkin.place(area,scroll,0,0,0,0)
	scroll.scroll_deadzone = 10
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	Forge.scrollbar(scroll.get_v_scroll_bar())
	page._grid = PartGrid.new()
	page._grid.scroll = scroll
	page._grid.art_of = func(art_id: String) -> Texture2D:
		return TowerArt.texture(art_id, 1 if str((GameDB.tower_parts.get(art_id, {}) as Dictionary).get("slot", "")) == "weapon" else 0)
	page._grid.combo_text = T.t("tower.badge.combo")
	page._grid.equipped_text = T.t("tower.badge.on")
	page._grid.picked.connect(func(id: String) -> void:
		if not (page.wide and page.leaf.again(id)):
			page.open_sheet(id))
	scroll.add_child(page._grid)
	scroll.get_v_scroll_bar().value_changed.connect(page._grid.on_scrolled)
	scroll.resized.connect(page._grid._layout)
	ShopSkin.place(area,page._empty_area,10,0,-10,0)
	page._empty_area.alignment = BoxContainer.ALIGNMENT_CENTER
	page._empty_area.add_theme_constant_override("separation",14)
	page._empty_area.add_child(ShopSkin.text(T.t("tower.empty"),23,TowerPage.CAPTION_COLOR,HORIZONTAL_ALIGNMENT_CENTER))
	page._reset = Forge.chip(T.t("tower.reset_filter"))
	page._reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page._reset.custom_minimum_size = Vector2(256,57)
	page._empty_area.add_child(page._reset)
