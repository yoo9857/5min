## 타워 부품 비교와 이전·다음 이동. 장착 또는 뽑기를 직접 눌렀을 때만 로비에 요청을 보낸다.
extends Control

const Forge := preload("res://game/app/pages/tower_skin.gd")
const Action := preload("res://game/ui/lobby_button.gd")
const DELTA_FONT := 21

var _page: TowerPage
var picked := ""
var previous: Button
var next_button: Button
var _before := {}
var _current: Dictionary
var _candidate: Dictionary
var _arrow: Control
var _title: Label
var panel := PanelContainer.new()
var _close := Action.new()
var jump := Action.new()
var _anim: Tween
var _tags: HFlowContainer
var _traits: HFlowContainer
var _desc: Label
var combo_label: Label
var _combo_band := Control.new()
var _combo_detail: Label
var _recipe := ""
var _effect_tint := Forge.GOLD
var _losing := false
var _stats: Dictionary = {}
var equip_button: Button
var _pair: Button
var _other_set := ""


func setup(page: TowerPage) -> void:
	_page = page
	ShopSkin.place(page,self,0,0,0,0)
	z_index = TowerPage.SHEET_Z
	hide()
	var dim := Button.new()
	dim.focus_mode = Control.FOCUS_NONE
	var shade := UiTheme.box(Color("040917c7"),Color.TRANSPARENT,0,0,0)
	for state: String in ["normal","hover","pressed","focus"]:
		dim.add_theme_stylebox_override(state,shade)
	dim.pressed.connect(dismiss)
	ShopSkin.place(self,dim,0,0,0,0)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(self,center,0,0,0,0)
	panel.custom_minimum_size = Vector2(664,656)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel",UiTheme.box(Color.TRANSPARENT,Color.TRANSPARENT,0,23,0))
	panel.draw.connect(_frame)
	panel.resized.connect(panel.queue_redraw)
	center.add_child(panel)
	var box := VBoxContainer.new()
	var fit_panel := func() -> void:
		var small := _page.size.y<840.
		box.add_theme_constant_override("separation",4 if small else 9)
		var edge := panel.get_theme_stylebox("panel")
		edge.content_margin_top = 18 if small else 23
		edge.content_margin_bottom = 18 if small else 23
	_page.resized.connect(fit_panel)
	fit_panel.call()
	panel.add_child(box)
	var pager := HBoxContainer.new()
	box.add_child(pager)
	previous = Forge.chip(T.t("collection.prev"))
	next_button = Forge.chip(T.t("collection.next"))
	previous.pressed.connect(_browse.bind(-1))
	next_button.pressed.connect(_browse.bind(1))
	_title = ShopSkin.text(T.t("tower.compare"),25,Forge.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.size_flags_stretch_ratio = 3.6
	pager.custom_minimum_size.y = 54
	pager.add_child(previous)
	pager.add_child(_title)
	pager.add_child(next_button)
	box.add_child(Forge.rule(false))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",3)
	box.add_child(top)
	_current = _part_tile(top)
	_arrow = Control.new()
	_arrow.custom_minimum_size.x = 40
	top.add_child(_arrow)
	_arrow.draw.connect(func() -> void:
		var middle := _arrow.size*0.5
		for x: int in [-7,5]:
			var point := middle+Vector2(x,0)
			var points := PackedVector2Array([point-Vector2(5,11),point+Vector2(5,0),point+Vector2(-5,11)])
			_arrow.draw_polyline(points,Forge.INK,8,true)
			_arrow.draw_polyline(points,Forge.LIGHT if x>0 else Forge.GOLD,4,true))
	_candidate = _part_tile(top)
	_tags = HFlowContainer.new()
	_tags.alignment = FlowContainer.ALIGNMENT_CENTER
	_tags.add_theme_constant_override("h_separation",6)
	box.add_child(_tags)
	_desc = ShopSkin.text("",20,Color("dbe9ff"),HORIZONTAL_ALIGNMENT_CENTER)
	_desc.clip_text = false
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_desc)
	box.add_child(_combo_band)
	_combo_band.draw.connect(_inlay)
	_combo_band.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_combo_band.resized.connect(_fit_combo)
	combo_label = ShopSkin.text("",21,Forge.GOLD)
	_combo_detail = ShopSkin.text("",18,TowerPage.CAPTION_COLOR)
	_combo_band.add_child(combo_label)
	_combo_band.add_child(_combo_detail)
	_pair = Forge.chip(T.t("tower.book_match"))
	ShopSkin.place(_combo_band,_pair,-150,4,-23,-4,Rect2(1,0,0,1))
	_pair.pressed.connect(func() -> void: _page._book.present(_other_set))
	var plate := Forge.stat_plate()
	box.add_child(plate.frame)
	var lines: VBoxContainer = plate.box
	var headers := HBoxContainer.new()
	lines.add_child(headers)
	for key: String in ["","tower.equipped_now","tower.preview","tower.difference"]:
		var label := _number_column(T.t(key) if key!="" else "",19,TowerPage.CAPTION_COLOR)
		headers.add_child(label)
		ShopSkin.fit(label,19,15)
	for row: Array in TowerPage.STAT_ROWS:
		var key: String = row[0]
		lines.add_child(Forge.rule(false))
		var line := HBoxContainer.new()
		lines.add_child(line)
		var caption := _number_column(T.t(row[1]),20,Forge.GOLD if key=="dps" else Color("d1ddf6"))
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.add_child(caption)
		ShopSkin.fit(caption,20,15)
		var before := _number_column("",22,TowerPage.CAPTION_COLOR)
		var value := _number_column("",25,Forge.GOLD if key=="dps" else Forge.LIGHT)
		var diff := _number_column("",DELTA_FONT,Forge.MINT)
		line.add_child(before)
		line.add_child(value)
		line.add_child(diff)
		_before[key] = before
		_stats[key] = {"value":value,"delta":diff}
	_traits = HFlowContainer.new()
	_traits.add_theme_constant_override("h_separation",6)
	_traits.add_theme_constant_override("v_separation",4)
	_traits.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(_traits)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation",12)
	box.add_child(buttons)
	equip_button = Action.new()
	for b: Button in [_close,equip_button,jump]:
		Forge.press_edges(b)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 74
		b.size_flags_stretch_ratio = 1.0 if b == _close else 1.6
		buttons.add_child(b)
	_close.display(Action.Face.ENHANCE,T.t("tower.sheet.close"))
	_close.pressed.connect(dismiss)
	equip_button.pressed.connect(func() -> void: _page.equip(picked))
	jump.display(Action.Face.SUMMON,T.t("tower.summon"),preload("res://art/ui/icons/gacha.png"))
	jump.pressed.connect(func() -> void:
		dismiss()
		_page.summon_requested.emit())


func _frame() -> void:
	var r := Rect2(Vector2.ZERO,panel.size)
	Forge.panel(panel,r,23,Color("283b64"))
	for side: float in [-1.,1.]:
		var x := r.size.x*0.5+side*(r.size.x*0.5-10.)
		var start := Vector2(x,31.)
		var end := Vector2(x,r.end.y-31.)
		var middle := start.lerp(end,0.5)
		panel.draw_polyline_colors(PackedVector2Array([start,middle,end]),PackedColorArray([
				Forge.GOLD,Color("916838"),Forge.GOLD]),1.25,true)
		for step: float in [0.,0.5,1.]:
			var at := start.lerp(end,step)
			var v := Vector2(0.,17. if step==0.5 else 9.)
			var u := Vector2(6.,0.)
			panel.draw_colored_polygon(PackedVector2Array([at-v,at+u,at+v,at-u]),Forge.INK)
			panel.draw_colored_polygon(PackedVector2Array([at-v*0.85,at+u*0.73,at+v*0.85,at-u*0.73]),Forge.GOLD)
			panel.draw_colored_polygon(PackedVector2Array([at-v*0.62,at+u*0.48,at+v*0.62,at-u*0.48]),_effect_tint if step==0.5 else Color("26568c"))
		for y: float in [11.,r.end.y-11.]:
			var corner := Vector2(x-side*20.,y)
			var along := Vector2(-side*86.,0.)
			panel.draw_polyline_colors(PackedVector2Array([corner,corner+along]),PackedColorArray([Forge.GOLD,Color(Forge.GOLD,0.)]),2.,true)


func _inlay() -> void:
	var r := Rect2(Vector2.ZERO,_combo_band.size)
	if r.size.x<120.:
		return
	var tint := _effect_tint
	Forge.Trim.band(_combo_band,r,13,tint,tint.darkened(0.54))
	Forge.Trim.band(_combo_band,r.grow(-2.),11,Forge.INK.lerp(tint,0.13),Forge.INK)
	var center := Vector2(34.,r.size.y*0.5)
	Forge.Trim._halo(_combo_band,center.x,center.y,105.,r.size.y*1.2,Color(tint,0.67))
	var radius := minf(24.,r.size.y*0.41)
	Forge.medallion(_combo_band,_recipe,center,radius*2.)
	if _losing:
		var cut := Vector2(0.83,-0.83)*radius
		_combo_band.draw_line(center-cut,center+cut,Forge.INK,6.,true)
		_combo_band.draw_line(center-cut,center+cut,tint,3.,true)
	var end := Vector2(r.end.x-14.,center.y)
	_combo_band.draw_colored_polygon(PackedVector2Array([end-Vector2(5,0),end-Vector2(0,8),end+Vector2(5,0),end+Vector2(0,8)]),tint)


func _fit_combo() -> void:
	var wide := _combo_band.size.x - (226. if _pair.visible else 96.)
	if wide<50. or combo_label==null:
		return
	var split := _combo_detail.visible
	var h := _combo_band.size.y
	combo_label.position = Vector2(68.,1.)
	combo_label.size = Vector2(wide,29. if split else h-2.)
	_combo_detail.position = Vector2(68.,28.)
	_combo_detail.size = Vector2(wide,h-31.)
	ShopSkin.fit_now(combo_label,21,14)
	ShopSkin.fit_now(_combo_detail,18,13)
	_combo_band.queue_redraw()


func _part_tile(row: HBoxContainer) -> Dictionary:
	var tile := Control.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size.y = 102
	row.add_child(tile)
	var icon := Forge.picture(null)
	ShopSkin.place(tile,icon,20,19,83,-19,Rect2(0,0,0,1))
	var crest := Forge.picture(null)
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ShopSkin.place(tile,crest,104,15,140,46,Rect2(0,0,0,0))
	var caption := ShopSkin.text("",18,Forge.GOLD)
	var name_label := ShopSkin.text("",25,Forge.LIGHT)
	ShopSkin.fit(name_label,25,15)
	ShopSkin.fit(caption,18,15)
	ShopSkin.place(tile,caption,143,17,-15,45,Rect2(0,0,1,0))
	ShopSkin.place(tile,name_label,108,44,-14,83,Rect2(0,0,1,0))
	tile.resized.connect(tile.queue_redraw)
	tile.draw.connect(func() -> void:
		var accent: Color = tile.get_meta("accent",Forge.GOLD)
		Forge.plate(tile,int(tile.get_meta("rim",0)))
		Forge.Trim._halo(tile,52,51,84,84,Color(accent,0.32)))
	return {"tile":tile,"icon":icon,"crest":crest,"caption":caption,"title":name_label}


func _describe(entry: Dictionary, id: String, current: bool) -> void:
	var data: Dictionary = GameDB.tower_parts[id]
	var accent: Color = Forge.RANK.get(data.get("rarity","common"),Forge.LIGHT)
	var tile: Control = entry.tile
	tile.set_meta("accent",accent)
	tile.set_meta("rim",Forge.EQUIPPED_RIM if current else Forge.RIMS.get(data.get("rarity","common"),0))
	tile.queue_redraw()
	(entry.icon as TextureRect).texture = TowerArt.texture(id,1 if data.slot=="weapon" else 0)
	(entry.crest as TextureRect).texture = Forge.GEMS.get(data.get("rarity","common"))
	var caption: Label = entry.caption
	caption.text = T.t("tower.equipped_now" if current else "tower.preview")
	caption.add_theme_color_override("font_color",TowerPage.CAPTION_COLOR if current else Forge.GOLD)
	var title: Label = entry.title
	title.text = TowerPage.part_name(id)
	ShopSkin.fit_now(title,25,15)


func _browse(step: int) -> void:
	var ids := _page._grid.item_ids()
	if picked not in ids:
		return
	Sfx.play("click")
	present(ids[posmod(ids.find(picked)+step,ids.size())])
	_page._grid.reveal(picked)


func _number_column(txt: String, px: int, color: Color) -> Label:
	var l := ShopSkin.text(txt,px,color,HORIZONTAL_ALIGNMENT_RIGHT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func present(part_id: String) -> void:
	var part: Dictionary = GameDB.tower_parts[part_id]
	picked = part_id
	_page._grid.choose(part_id)
	var ids := _page._grid.item_ids()
	var index := ids.find(part_id)
	previous.visible = index >= 0 and ids.size() > 1
	next_button.visible = previous.visible
	_title.text = T.t("tower.compare")
	if next_button.visible:
		_title.text += "   %d / %d" % [index+1, ids.size()]
	var slot := str(part.slot)
	var rarity := str(part.get("rarity","common"))
	var equipped := Profile.hero_parts(_page.hero_id)
	var on: bool = equipped[slot] == part_id
	var mine := Profile.has("part",part_id)
	var color: Color = Forge.RANK[rarity]
	(_current.tile as Control).visible = not on
	_arrow.visible = not on
	if not on:
		_describe(_current,equipped[slot],true)
	_describe(_candidate,part_id,on)
	Forge.wipe(_tags)
	_tags.add_child(Forge.tag(TowerPage.rarity_name(rarity),color))
	_tags.add_child(Forge.tag(T.t(str(TowerPage.SLOT_KEYS[slot])),TowerPage.TAG_PLAIN))
	if not mine:
		_tags.add_child(Forge.tag(T.t("collection.unowned"),Color("ffba9b")))
	if TowerPage.ATTACK_KEYS.has(str(part.get("attack",""))):
		_tags.add_child(Forge.tag(T.t(TowerPage.ATTACK_KEYS[part.attack]),TowerPage.TAG_PLAIN))
	if str(part.get("element","")) != "":
		_tags.add_child(Forge.element_tag(str(part.element)))
	_desc.text = TowerPage.part_desc(part_id)
	var definition := _page._def_with(TowerPage._with_part(equipped,slot,part_id))
	var now := _page.stats_with(equipped)
	var after := _page._stats(definition)
	var state := bond(_page, part_id)
	combo_label.text = state.text
	_combo_detail.text = state.detail
	_recipe = state.recipe
	_other_set = state.other
	_losing = state.losing
	_effect_tint = state.tint
	_pair.visible = not _other_set.is_empty()
	combo_label.visible = combo_label.text != ""
	_combo_band.visible = combo_label.visible
	_combo_detail.visible = not _combo_detail.text.is_empty()
	_combo_band.custom_minimum_size.y = 57. if _combo_detail.visible else 46.
	combo_label.add_theme_color_override("font_color",_effect_tint)
	_fit_combo()
	panel.queue_redraw()
	Forge.wipe(_traits)
	Forge.traits(_traits,after.traits,{} if on else now.traits)
	_traits.visible = _traits.get_child_count()>0
	for row: Array in TowerPage.STAT_ROWS:
		var key: String = row[0]
		var cell: Dictionary = _stats[key]
		var format := "%." + str(row[2]) + "f"
		(_before[key] as Label).text = format % float(now[key])
		(cell.value as Label).text = format % float(after[key])
		var change := snappedf(float(after[key])-float(now[key]), pow(10.,-int(row[2])))
		var delta: Label = cell.delta
		delta.text = "–" if is_zero_approx(change) else ("%+." + str(row[2]) + "f") % change
		delta.add_theme_color_override("font_color",TowerPage.CAPTION_COLOR if is_zero_approx(change) else (Forge.MINT if change>0. else Color("ff9792")))
	equip_button.disabled = on or not mine
	equip_button.visible = mine
	jump.visible = not mine
	Forge.action(equip_button,on,T.t("tower.sheet.equipped" if on else "tower.sheet.equip"))
	if not visible:
		show()
		modulate.a = 0.
		_anim = create_tween()
		_anim.tween_property(self,"modulate:a",1.,0.16)


## 이 부품이 조합을 완성하나 · 푸나 · 어떤 짝이 있나 (찾아낸 조합만 말한다). recipe = 문장, other = 이 부품이 드는 조합
static func bond(page: TowerPage, part_id: String) -> Dictionary:
	var out := { "recipe": "", "other": "", "text": "", "detail": "", "losing": false, "tint": Forge.GOLD }
	var slot := str(GameDB.tower_parts[part_id].slot)
	var worn := Profile.hero_parts(page.hero_id)
	var current := page._def_with(worn)
	var after := page._def_with(TowerPage._with_part(worn, slot, part_id))
	var combo := TowerPage.combo_name(after)
	var old := TowerPage.combo_name(current)
	var paired := slot in ["body", "weapon"]
	var mate: Dictionary = {}
	if paired:
		for entry: Dictionary in GameDB.part_sets:
			if entry[slot] == part_id and Profile.recipe_known(entry.id):
				mate = entry
				out.other = entry.id
				break
	if combo != "" and paired and Profile.recipe_known(after.set_id):
		out.recipe = after.set_id
		out.text = T.t("tower.combo" if worn[slot] == part_id else "tower.sheet.forms", [combo])
		out.detail = T.data("set", out.recipe, "desc", "")
		if Forge.Effects.SETS.has(out.recipe):
			out.tint = Forge.Effects.SETS[out.recipe][2]
	elif current.set_id != after.set_id and old != "":
		out.recipe = current.set_id
		out.losing = true
		out.text = T.t("tower.lost_combo", [old])
		if out.other != "":
			out.detail = T.data("set", mate.id, "name", mate.name)
		out.tint = Color("ffa08b")
	elif paired:
		out.tint = TowerPage.CAPTION_COLOR
		if out.other != "":
			out.recipe = mate.id
			out.text = T.t("tower.match", [TowerPage.part_name(mate["body" if slot == "weapon" else "weapon"])])
			out.detail = T.data("set", mate.id, "name", mate.name)
	return out


func dismiss() -> void:
	picked = ""
	_page._grid.choose("")
	if _anim != null:
		_anim.kill()
		_anim = null
	hide()
