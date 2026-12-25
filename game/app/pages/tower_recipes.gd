## 직접 완성한 조합만 기록한다. 미발견 기술은 몸체마다 원할 때만 단서를 보여 준다.
extends VBoxContainer

const Forge := preload("res://game/app/pages/tower_skin.gd")
const Action := preload("res://game/ui/lobby_button.gd")
const SLOTS := ["body", "weapon"]
const MUTED := Color("bcd2eb")
const MISSING := Color("ffab92")
var page: TowerPage
var rows: Dictionary = {}
var scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var ready_only: Button
var _empty: Label
var _title: Label
var overlay := Control.new()
var panel := Control.new()
var model := TowerAssembly.new()
var apply := Action.new()
var back := Action.new()
var picked := ""
var _name: Label
var _effect: Label
var _hint: Label
var _sockets: Array[Dictionary] = []
var _figures: Array[Dictionary] = []
var _available_only := false
var _resume_part := ""
var _traits := HFlowContainer.new()
var _header := HBoxContainer.new()
var _journal := Control.new()
var _body_art: TextureRect
var _body_name: Label
var _line: Label
var clue: Button
var _source := ""
var _revealed := false
var _discovered: Array[String] = []


func setup(owner_page: TowerPage) -> void:
	page = owner_page
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	_build_journal()
	var header := _header
	header.custom_minimum_size.y = 48
	add_child(header)
	_title = ShopSkin.text(T.t("tower.book_tip"), 22, Forge.LIGHT)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	ShopSkin.fit(_title, 22, 15)
	ready_only = Forge.option(T.t("tower.book_ready"))
	ready_only.custom_minimum_size.x = 155
	ready_only.size_flags_horizontal = Control.SIZE_SHRINK_END
	ready_only.pressed.connect(_toggle)
	header.add_child(ready_only)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 9
	add_child(scroll)
	Forge.scrollbar(scroll.get_v_scroll_bar())
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_list.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_empty = ShopSkin.text(T.t("tower.book_empty"), 22, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_empty.custom_minimum_size.y = 98
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_empty.draw.connect(_paint_empty)
	_list.add_child(_empty)
	_build_preview()


func _paint_empty() -> void:
	var edge := minf(148.,_empty.size.y-44.)
	var at := Vector2(_empty.size.x*0.5,(_empty.size.y-30.)*0.5)
	Forge.Trim._halo(_empty,at.x,at.y,edge*1.6,edge*1.4,Color("76d5ff55"))
	_empty.draw_texture_rect(Forge.DIAL,Rect2(at-Vector2.ONE*edge*0.5,Vector2.ONE*edge),false,Color("d7b987ae"))
	Forge.mount(_empty,at,edge*0.67)
	_empty.draw_texture_rect(Forge.HAMMER,Rect2(at-Vector2.ONE*edge*0.22,Vector2.ONE*edge*0.44),false)
	for side: float in [-1.,1.]:
		var tip := at+Vector2(side*edge*0.53,0)
		_empty.draw_polyline_colors(PackedVector2Array([tip,tip+Vector2(side*102.,0)]),
				PackedColorArray([Forge.GOLD,Color(Forge.GOLD,0.)]),1.5)
		_empty.draw_texture_rect(Forge.COMET,Rect2(tip-Vector2(16,16),Vector2(32,32)),false,Forge.GOLD)


func _build_journal() -> void:
	_journal.custom_minimum_size.y = 163
	_journal.draw.connect(_paint_journal)
	add_child(_journal)
	_body_art = Forge.picture(null)
	ShopSkin.place(_journal,_body_art,27,21,98,92,Rect2())
	_body_name = _caption("",24,Forge.GOLD,false)
	ShopSkin.place(_journal,_body_name,120,16,-202,52,Rect2(0,0,1,0))
	_line = _caption("",19,Forge.LIGHT,false)
	ShopSkin.place(_journal,_line,120,54,-192,94,Rect2(0,0,1,0))
	clue = Forge.chip("")
	ShopSkin.place(_journal,clue,-181,26,-19,87,Rect2(1,0,0,0))
	clue.pressed.connect(_clue_pressed)


func compact(small: bool) -> void:
	_empty.custom_minimum_size.y = 98 if small or not _discovered.is_empty() else 232
	_journal.custom_minimum_size.y = 105 if small and not _discovered.is_empty() else 163
	_journal.queue_redraw()


func _paint_journal() -> void:
	var w := _journal.size.x
	Forge.panel(_journal,Rect2(Vector2.ZERO,_journal.size),18,Color("244263"))
	Forge.mount(_journal,Vector2(62,56),88)
	if _journal.size.y < 140.:
		return
	var n := GameDB.part_sets.size()
	var step := (w-66.)/maxi(1,n)
	for i: int in n:
		var at := Vector2(33.+step*i,126.)
		var slot := Rect2(at,Vector2(step-5.,7.))
		var earned := i < _discovered.size()
		Forge.Trim.band(_journal,slot,3.,Forge.LIGHT if earned else Color("506580"),Forge.METAL if earned else Color("263a56"))
		if earned:
			Forge.Trim._halo(_journal,slot.get_center().x,slot.get_center().y,step,18.,Color(Forge.GOLD,0.42))


func _clue_pressed() -> void:
	Sfx.play("click")
	if _source.is_empty() or Profile.recipe_known(_source):
		page.select_slot("body")
	elif _revealed:
		page.select_slot("weapon")
	else:
		_revealed = true
		progress()


func progress() -> void:
	var body := str(Profile.hero_parts(page.hero_id).body)
	var target := ""
	_discovered.clear()
	for recipe: Dictionary in GameDB.part_sets:
		if recipe.body == body:
			target = recipe.id
		if Profile.recipe_known(recipe.id):
			_discovered.append(recipe.id)
	var n := _discovered.size()
	page._browse.text = T.t("tower.book",[n,GameDB.part_sets.size()])
	page._browse.accessibility_name = page._browse.text
	Forge.fit_button(page._browse,21,20.)
	if _source != target:
		_revealed = false
	_source = target
	_body_art.texture = TowerArt.texture(body)
	_body_name.text = TowerPage.part_name(body)
	var found := Profile.recipe_known(target)
	var complete := n == GameDB.part_sets.size()
	var message := "tower.book_intro"
	if found:
		message = "tower.book_all" if complete else "tower.book_found"
	elif _revealed and T.has("tower.clue."+target):
		message = "tower.clue."+target
	_line.text = T.t(message)
	ShopSkin.fit_now(_line,19,14)
	ShopSkin.fit_now(_body_name,24,15)
	clue.text = T.t("tower.book_next" if found or target.is_empty() else ("tower.book_try" if _revealed else "tower.book_clue"))
	clue.accessibility_name = clue.text
	Forge.fit_button(clue,19,16.)
	_journal.queue_redraw()


func _toggle() -> void:
	Sfx.play("click")
	_available_only = not _available_only
	Forge.mark(ready_only, _available_only)
	refresh(true)


func _card(recipe: Dictionary) -> Dictionary:
	var b := Forge.button()
	b.custom_minimum_size.y = 96
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal","pressed","hover","focus","disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_list.add_child(b)
	b.pressed.connect(present.bind(str(recipe.id)))
	b.draw.connect(_paint_card.bind(b,recipe))
	b.button_down.connect(b.queue_redraw)
	b.button_up.connect(b.queue_redraw)
	var title := _caption(T.data("set",recipe.id,"name",recipe.name), 25, Forge.LIGHT, false)
	var desc := _caption(T.data("set",recipe.id,"desc",recipe.desc), 18, MUTED, false)
	ShopSkin.place(b,title,100,10,-164,47,Rect2(0,0,1,0))
	ShopSkin.place(b,desc,100,48,-151,83,Rect2(0,0,1,0))
	var state_text := _caption("",18,Forge.GOLD)
	ShopSkin.place(b,state_text,-145,20,-36,76,Rect2(1,0,0,0))
	return {"button":b,"status":state_text,"recipe":recipe,"name":title.text}


func _caption(value: String, px: int, tint: Color, center := true) -> Label:
	var label := ShopSkin.text(value,px,tint,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.fit(label,px,14)
	return label


func _paint_card(b: Button, recipe: Dictionary) -> void:
	var h := b.size.y
	var w := b.size.x
	if w < 100.:
		return
	var on: bool = b.get_meta("on",false)
	var ratio := Forge.plate(b,Forge.EQUIPPED_RIM if on else Forge.JOURNAL_RIM)
	var glow: Color = Forge.Effects.SETS[recipe.id][2] if Forge.Effects.SETS.has(recipe.id) else Forge.GOLD
	var at := Vector2(48.*ratio,h*0.5)
	Forge.Trim._halo(b,at.x,at.y,86,78,Color(glow,0.33))
	Forge.medallion(b,recipe.id,at,56.*ratio)
	var p := Vector2(w-20,h*0.5)
	b.draw_polyline(PackedVector2Array([p-Vector2(6,8),p+Vector2(1,0),p+Vector2(-6,8)]),Forge.GOLD,3,true)


func refresh(reset := false) -> void:
	progress()
	compact(page.tight())
	_header.visible = not _discovered.is_empty()
	ready_only.visible = _header.visible
	_empty.text = T.t("tower.book_none" if _header.visible else "tower.book_empty")
	for recipe: Dictionary in GameDB.part_sets:
		if Profile.recipe_known(recipe.id) and not rows.has(recipe.id):
			rows[recipe.id] = _card(recipe)
	var parts := Profile.hero_parts(page.hero_id)
	var order: Array[Array] = []
	var shown := 0
	for id: String in rows:
		var r: Dictionary = rows[id]
		var b: Button = r.button
		if not Profile.recipe_known(id):
			b.hide()
			continue
		var missing := 0
		var changed := 0
		for i: int in 2:
			var slot: String = SLOTS[i]
			var item: String = r.recipe[slot]
			var owned := Profile.has("part", item)
			missing += int(not owned)
			changed += int(parts[slot]!=item)
		var on := changed == 0
		var status: Label = r.status
		status.text = T.t("tower.book_locked",[missing]) if missing else T.t("tower.sheet.equipped" if on else "tower.book_view")
		status.add_theme_color_override("font_color",MISSING if missing else (Forge.MINT if on else Forge.GOLD))
		ShopSkin.fit_now(status,18,13)
		b.visible = not _available_only or missing == 0
		b.set_meta("on",on)
		b.accessibility_name = " ".join([r.name,TowerPage.part_name(r.recipe.body),TowerPage.part_name(r.recipe.weapon),status.text])
		b.queue_redraw()
		shown += int(b.visible)
		order.append([missing,changed,order.size(),id])
	order.sort()
	for i: int in order.size():
		_list.move_child(rows[order[i][3]].button,i)
	_empty.visible = shown==0
	if reset:
		scroll.scroll_vertical = 0
	if picked != "":
		if Profile.recipe_known(picked):
			_fill_preview()
		else:
			dismiss()


func _build_preview() -> void:
	ShopSkin.place(page,overlay,0,0,0,0)
	overlay.z_index = TowerPage.SHEET_Z
	overlay.hide()
	var shade := Button.new()
	shade.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal","hover","pressed","focus"]:
		shade.add_theme_stylebox_override(state,UiTheme.box(Color("040918d9"),Color.TRANSPARENT,0,0,0))
	shade.pressed.connect(cancel)
	ShopSkin.place(overlay,shade,0,0,0,0)
	overlay.add_child(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.draw.connect(_paint_panel)
	overlay.resized.connect(_fit_panel)
	_name = _caption("",32,Forge.GOLD,false)
	ShopSkin.place(panel,_name,115,22,-24,66,Rect2(0,0,1,0))
	_effect = _caption("",21,Forge.LIGHT,false)
	ShopSkin.place(panel,_effect,115,69,-24,104,Rect2(0,0,1,0))
	ShopSkin.place(panel,model,21,124,-10,-8,Rect2(0,0,0.43,0.54))
	model.set_process(false)
	for i: int in 2:
		var tile := Control.new()
		var anchor := Rect2(0.43,0,0.57,0.27) if i == 0 else Rect2(0.43,0.27,0.57,0.27)
		ShopSkin.place(panel,tile,4,120 if i==0 else 66,-26,57 if i==0 else 0,anchor)
		var icon := Forge.picture(null)
		ShopSkin.place(tile,icon,13,-35,83,35,Rect2(0,0.5,0,0))
		var slot_name := _caption(T.t(TowerPage.SLOT_KEYS[SLOTS[i]]),18,MUTED,false)
		ShopSkin.place(tile,slot_name,99,-36,-131,-6,Rect2(0,0.5,1,0))
		var item := _caption("",24,Forge.LIGHT,false)
		ShopSkin.place(tile,item,99,-5,-14,35,Rect2(0,0.5,1,0))
		var tag := _caption("",18,Forge.MINT)
		ShopSkin.place(tile,tag,-120,-36,-10,-6,Rect2(1,0.5,0,0))
		tile.draw.connect(_paint_tile.bind(tile))
		_sockets.append({"art":icon,"item":item,"status":tag})
	for i: int in TowerPage.STAT_ROWS.size():
		var x := 0.25*i
		var spec: Array = TowerPage.STAT_ROWS[i]
		var label := _caption(T.t(spec[1]),19,MUTED)
		ShopSkin.place(panel,label,9,21,-9,50,Rect2(x,0.54,0.25,0))
		var value := _caption("",28,Forge.LIGHT)
		ShopSkin.place(panel,value,12,51,-12,90,Rect2(x,0.54,0.25,0))
		var delta := _caption("",20,Forge.MINT)
		ShopSkin.place(panel,delta,9,90,-9,121,Rect2(x,0.54,0.25,0))
		_figures.append({"value":value,"delta":delta})
	_traits.alignment = FlowContainer.ALIGNMENT_CENTER
	_traits.add_theme_constant_override("h_separation",5)
	ShopSkin.place(panel,_traits,23,143,-23,175,Rect2(0,0.54,1,0))
	_hint = _caption("",19,MUTED)
	ShopSkin.place(panel,_hint,23,-142,-23,-101,Rect2(0,1,1,0))
	Forge.press_edges(back)
	Forge.press_edges(apply)
	ShopSkin.place(panel,back,24,-94,-4,-22,Rect2(0,1,0.36,0))
	ShopSkin.place(panel,apply,5,-94,-24,-22,Rect2(0.36,1,0.64,0))
	back.display(Action.Face.ENHANCE,T.t("tower.sheet.close"))
	back.pressed.connect(cancel)
	apply.pressed.connect(_confirm)
	_fit_panel()


func _fit_panel() -> void:
	panel.size = Vector2(clampf(overlay.size.x-28.,300.,664.),clampf(overlay.size.y-38.,600.,724.))
	_traits.visible = panel.size.y >= 700.
	panel.position = ((overlay.size-panel.size)*0.5).round()
	panel.queue_redraw()


func _paint_panel() -> void:
	Forge.panel(panel,Rect2(Vector2.ZERO,panel.size),22,Color("283e67"))
	Forge.medallion(panel,picked,Vector2(66,65),75)
	for y: float in [111.,panel.size.y*0.54+11.,panel.size.y*0.54+130.]:
		panel.draw_line(Vector2(24,y),Vector2(panel.size.x-24,y),Color("7e91af85"),1.5)
	var at := Vector2(panel.size.x*0.217, (panel.size.y*0.54+114.)*0.5)
	panel.draw_texture_rect(Forge.DIAL,Rect2(at-Vector2(113,113),Vector2(226,226)),false,Color("cfab7b8c"))


func _paint_tile(tile: Control) -> void:
	Forge.Trim.band(tile,Rect2(Vector2.ZERO,tile.size),12,Color("344f77"),Color("14233c"))
	Forge.mount(tile,Vector2(48,tile.size.y*0.5),83)


func present(id: String) -> void:
	if page._assembly.is_busy() or not Profile.recipe_known(id):
		return
	if not rows.has(id):
		refresh()
	if not rows.has(id):
		return
	if page.wide:
		page.leaf.pick_recipe(id)
		return
	Sfx.play("click")
	_resume_part = page.picked_part() if page.is_sheet_open() else ""
	page.close_sheet()
	page._sort_panel.hide()
	page._combo_fx.stop()
	picked = id
	overlay.show()
	_fit_panel()
	model.set_process(true)
	_fill_preview()


func _fill_preview() -> void:
	var recipe: Dictionary = rows[picked].recipe
	var current := Profile.hero_parts(page.hero_id)
	var parts := current.duplicate()
	var missing := 0
	for i: int in 2:
		var slot: String = SLOTS[i]
		var id := str(recipe[slot])
		parts[slot] = id
		var own := Profile.has("part",id)
		missing += int(not own)
		var tile: Dictionary = _sockets[i]
		tile.art.texture = TowerArt.texture(id,i)
		tile.item.text = TowerPage.part_name(id)
		tile.status.text = T.t("tower.sheet.equipped" if current[slot]==id else ("tower.book_have" if own else "tower.book_missing"))
		tile.status.add_theme_color_override("font_color",Forge.MINT if own else MISSING)
		ShopSkin.fit_now(tile.item,24,15)
		ShopSkin.fit_now(tile.status,18,13)
	model.show_parts(parts)
	_name.text = rows[picked].name
	_effect.text = T.data("set",picked,"desc",recipe.desc)
	_hint.text = T.t("tower.book_keep")
	var before := page.stats_with(current)
	var after := page.stats_with(parts)
	Forge.wipe(_traits)
	Forge.traits(_traits,after.traits,{},true)
	ShopSkin.fit_now(_effect,21,14)
	ShopSkin.fit_now(_name,32,17)
	for i: int in _figures.size():
		var spec: Array = TowerPage.STAT_ROWS[i]
		var fmt := "%." + str(spec[2]) + "f"
		var diff := snappedf(float(after[spec[0]])-float(before[spec[0]]),pow(10.,-int(spec[2])))
		_figures[i].value.text = fmt % after[spec[0]]
		var label: Label = _figures[i].delta
		label.text = "–" if is_zero_approx(diff) else ("%+."+str(spec[2])+"f") % diff
		label.add_theme_color_override("font_color",MUTED if is_zero_approx(diff) else (Forge.MINT if diff>0. else MISSING))
	var on := current == parts
	apply.disabled = on
	if missing > 0:
		apply.display(Action.Face.SUMMON,T.t("tower.summon"),preload("res://art/ui/icons/gacha.png"))
	else:
		Forge.action(apply,on,T.t("tower.sheet.equipped" if on else "tower.book_apply"))
	apply.accessibility_name = T.t("tower.summon" if missing else ("tower.sheet.equipped" if on else "tower.book_apply"))
	panel.queue_redraw()


func _confirm() -> void:
	if picked.is_empty() or apply.disabled:
		return
	var r: Dictionary = rows[picked].recipe
	if not Profile.has("part",r.body) or not Profile.has("part",r.weapon):
		dismiss()
		page.summon_requested.emit()
	else:
		page.recall(picked)


func cancel() -> void:
	var resume := _resume_part
	dismiss()
	if resume != "":
		page.open_sheet(resume)


func dismiss() -> void:
	_resume_part = ""
	picked = ""
	overlay.hide()
	model.set_process(false)
