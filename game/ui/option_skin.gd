## 설정과 전투를 오갈 때 같은 모양과 입력 규칙을 쓰는 조작부.
extends RefCounted

const SideSkin := preload("res://game/ui/side_skin.gd")
const Hall := preload("res://game/ui/hall_frame.gd")
const Trim := preload("res://game/ui/side_trim.gd")
const MARKS := preload("res://art/collection/trim/option_marks.svg")
const GOLD := Color("ffda88")
const ICE := Color("c1d8f5")
const IVORY := Color("fff5da")
const SKY := Color("82edff")
const NIGHT := Color("060e21")
const RIM := Color("5776a2")
enum Mark { TOWER, HELM, TICKET, GLOBE, SOUND, VIBE, DISPLAY, DAMAGE, TIMER, SPEED, STONE, PLAY, RETRY, HOME, BEAD, HOURGLASS }


class Atlas:
	static func region(index: int) -> Rect2:
		return Rect2(Vector2(index % 4, floori(index / 4.0)) * 192.0, Vector2.ONE * 192.0).grow(-3.0)


static func mount(sheet: ColorRect, id: String, title: String) -> VBoxContainer:
	var consent := id == "consent"
	var outer := SideSkin.mount(sheet, "settings" if consent else id, title, not consent)
	var frame := sheet.get_meta("side_frame") as SideSkin.Frame
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.decoration = Hall.frame
	frame.custom_minimum_size.y = 244.0
	var padding := frame.get_theme_stylebox("panel")
	padding.content_margin_bottom = 42
	var caption := frame.caption
	var font := caption.get_theme_font("font")
	var px := caption.get_theme_font_size("font_size")
	while px > 20 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 278:
		px -= 1
	caption.add_theme_font_size_override("font_size", px)
	caption.size = Vector2(468, 78)
	frame.set_meta("title_half", font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5 + 26.0)
	if consent:
		var badge := sheet.get_meta("side_badge") as Control
		badge.hide()
		for x: float in [21.0, 553.0]:
			var seal := icon(Mark.HOURGLASS, 54)
			badge.add_sibling(seal)
			seal.position = Vector2(x, -91)
	else:
		Hall.JewelClose.new(sheet.get_meta("side_close") as Button)
	if id == "account":
		var old := sheet.get_meta("side_badge") as Control
		var helmet := icon(Mark.HELM, 66)
		old.hide()
		old.add_sibling(helmet)
		helmet.position = old.position
	return outer


static func scroll(outer: VBoxContainer, height: float) -> VBoxContainer:
	var box := SideSkin.scroll(outer, height)
	var body := box.get_meta("scroll") as SideSkin.Body
	var bar := body.get_v_scroll_bar()
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, UiTheme.box(GOLD, Color("876237"), 1, 4, 5))
	return box


static func icon(index: int, px: float) -> TextureRect:
	var tile := AtlasTexture.new()
	tile.atlas = MARKS
	tile.region = Atlas.region(index)
	var view := TextureRect.new()
	view.texture = tile
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.custom_minimum_size = Vector2.ONE * px
	view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return view


class Backdrop extends Control:
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Hall.frame(self)
		for x: float in [84.0, size.x - 84.0]:
			Trim._halo(self, x, 56, 92, 82, Color("50cfff52"))
			draw_texture_rect_region(MARKS, Rect2(x-27, 29, 54, 54), Atlas.region(Mark.HOURGLASS))


class Plate extends PanelContainer:
	func _init(pad: int) -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var inset := StyleBoxEmpty.new()
		inset.set_content_margin_all(pad)
		inset.content_margin_left = pad + 6
		inset.content_margin_right = pad + 6
		add_theme_stylebox_override("panel", inset)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Trim.band(self, r, 15, Color("7795ba"), Color("334869"))
		Trim.band(self, r.grow(-1.5), 14, NIGHT, NIGHT)
		Trim.band(self, r.grow(-4), 12, Color("21385d"), Color("101e36"))
		for side: float in [1., -1.]:
			draw_set_transform(Vector2(0.0 if side > 0 else size.x, 0), 0, Vector2(side, 1))
			draw_texture_rect_region(Hall.DETAILS, Rect2(0,0,60,38), Rect2(164,0,156,98), Color("ffdc95"))
			draw_line(Vector2(15,size.y-5), Vector2(64,size.y-5), Color("749bce88"), 1.5)
		draw_set_transform(Vector2.ZERO)


class Rule extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = 10

	func _draw() -> void:
		var y := size.y * 0.5
		draw_line(Vector2(0,y),Vector2(size.x-7,y),Color("c4ab79aa"),1.4,true)
		Trim.stone(self,Vector2(size.x-6,y),Vector2(6,6),GOLD)


class Action extends Button:
	var primary := false
	var danger := false
	var symbol := -1
	var tab := false
	var px := 24
	var sweep := 1.0
	var flash := 0.0
	var release: Tween
	var light_pass: Tween

	func _init(caption: String, height: float, bright: bool, mark: int, stacked: bool) -> void:
		text = caption
		clip_text = true
		primary = bright
		symbol = mark
		tab = stacked
		px = 22 if stacked else clampi(roundi(height * 0.36), 20, 32)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = height
		set_meta("no_click_fx", true)
		button_down.connect(_press)
		button_up.connect(_lift)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_theme_constant_override("outline_size", 0)
		add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
		add_theme_font_size_override("font_size", px)
		for state: String in ["normal", "focus", "hover", "pressed", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
			var key := "font_color" if state == "normal" else "font_" + state + "_color"
			add_theme_color_override(key, Color.TRANSPARENT)
		if bright and height >= 74:
			visibility_changed.connect(_glint)
			ready.connect(_glint)

	func _press() -> void:
		if release != null:
			release.kill()
		_light(1.0)

	func _lift() -> void:
		if release != null:
			release.kill()
		release = create_tween()
		release.tween_method(_light, 1.0, 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	func _light(amount: float) -> void:
		flash = amount
		queue_redraw()

	func _glint() -> void:
		if not is_visible_in_tree():
			return
		if light_pass != null:
			light_pass.kill()
		light_pass = create_tween()
		light_pass.tween_interval(0.16)
		light_pass.tween_method(_reflect, 0.0, 1.0, 0.65)

	func _reflect(t: float) -> void:
		sweep = t
		queue_redraw()

	func _draw() -> void:
		var down := get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
		var over := is_hovered() or has_focus()
		var gold := primary and not disabled
		var edge := GOLD if gold else (Color("dd806f") if danger else RIM)
		var light := Color("fff1af") if gold else (Color("633047") if danger else Color("304c76"))
		var dark := Color("ed9b32") if gold else (Color("321827") if danger else Color("112039"))
		var ink := Color("3c1a0a") if gold else (Color("ffccad") if danger else Color("e1eeff"))
		if disabled:
			light = Color("27344a")
			dark = Color("162139")
			edge = Color("394964")
			ink = Color("8fa2ba")
		elif over:
			edge = Color("fff4bb") if gold else (Color("ffa988") if danger else SKY)
			light = light.lightened(0.12)
		var r := Rect2(Vector2.ZERO,size)
		var cut := 15.0 if tab or symbol >= 0 else 10.0
		if down:
			r = r.grow(-1.5)
			r.position.y += 1.5
		Trim.band(self, r, cut, edge.lightened(0.18), edge.darkened(0.48))
		Trim.band(self, r.grow(-2), cut-1, NIGHT, NIGHT)
		Trim.band(self, r.grow(-4), cut-3, dark if down else light, light if down else dark)
		if gold:
			Trim.band(self,r.grow(-7),cut-5,Color("ffb443") if down else Color("fff4b5"),Color("ffe491") if down else Color("ffb141"))
			draw_line(r.position+Vector2(cut+3,6),Vector2(r.end.x-cut-3,r.position.y+6),Color("fffddb"),1.8,true)
		if tab or symbol == Mark.PLAY:
			var tint := Color("ffbb62") if gold else Color("99b6dc")
			for sign_x: float in [-1.,1.]:
				for sign_y: float in [-1.,1.]:
					var point := Vector2(r.position.x if sign_x>0 else r.end.x, r.position.y if sign_y>0 else r.end.y)
					draw_set_transform(point,0,Vector2(sign_x,sign_y))
					draw_texture_rect_region(Hall.DETAILS,Rect2(0,0,48 if tab else 76,31 if tab else 48),Rect2(164,0,156,98),tint)
			draw_set_transform(Vector2.ZERO)
		if symbol == Mark.PLAY:
			for sign_x: float in [-1.,1.]:
				var edge_x := r.position.x if sign_x>0. else r.end.x
				draw_set_transform(Vector2(edge_x,r.get_center().y),0,Vector2(sign_x,1))
				draw_texture_rect_region(MARKS,Rect2(9,-22,132,44),Rect2(0,768,576,192))
			draw_set_transform(Vector2.ZERO)
			if sweep < 1.0:
				var flare := sin(sweep*PI)
				var x := lerpf(60.,size.x-60.,sweep)
				Trim._halo(self,x,8,130,27,Color(Color.WHITE,flare))
				draw_texture_rect(Trim.STAR,Rect2(x-19,-11,38,38),false,Color(Color.WHITE,flare))
		if flash > 0.0 and not disabled:
			var shine := Color(Color.WHITE if gold else SKY,0.24*flash)
			Trim.band(self,r.grow(-5),cut-4,shine,Color(shine,0.0))
			draw_line(r.position+Vector2(cut,4),Vector2(r.end.x-cut,r.position.y+4),Color(IVORY,flash),2.2,true)
		var mid := r.get_center() + Vector2(0,1 if down else 0)
		var font := get_theme_font("font")
		var font_px := px
		var space := 0.0 if symbol < 0 or tab else 52.0
		var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x
		while font_px>15 and width+space>size.x-22:
			font_px -= 1
			width = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x
		var first := roundf(mid.x - (width+space)*0.5)
		if symbol >= 0:
			var d := 46. if tab else 42.
			var origin := Vector2(mid.x-d*0.5, mid.y-39) if tab else Vector2(first,mid.y-d*0.5)
			draw_texture_rect_region(MARKS,Rect2(origin,Vector2.ONE*d),Atlas.region(symbol),Color("8994aa") if disabled else Color.WHITE)
			if tab:
				mid.y += 21.
		var base := Vector2(first+space,roundf(mid.y+(font.get_ascent(font_px)-font.get_descent(font_px))*0.5))
		draw_string(font,base+Vector2(0,2),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,Color("fff4b491") if gold else Color("050b1cad"))
		draw_string(font,base,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,ink)
		if has_focus() and not disabled and not primary:
			draw_line(Vector2(cut+4,size.y-6),Vector2(size.x-cut-4,size.y-6),Color.WHITE,2.0)


static func action(caption: String, height: float, bright := false, mark := -1, tab := false) -> Action:
	return Action.new(caption, height, bright, mark, tab)


static func command(caption: String, height: float, bright := false) -> Action:
	var button := action(caption, height, bright)
	button.size_flags_horizontal = Control.SIZE_FILL
	return button


static func ink(value: String, px: int, accent := false) -> Label:
	var label := UiTheme.label(value, px, GOLD if accent else ICE)
	label.add_theme_constant_override("outline_size", 0)
	return label


static func input(edit: LineEdit) -> void:
	edit.add_theme_color_override("font_color",IVORY)
	edit.add_theme_color_override("font_placeholder_color",Color("a8bdd9"))
	edit.add_theme_color_override("font_uneditable_color",Color("d8cda4"))
	edit.add_theme_color_override("caret_color",SKY)
	edit.add_theme_color_override("selection_color",Color("295c8c"))
	edit.add_theme_stylebox_override("normal",UiTheme.box(NIGHT,RIM,2,14,7))
	edit.add_theme_stylebox_override("read_only",UiTheme.box(Color("12213b"),RIM,2,14,7))
	edit.add_theme_stylebox_override("focus",UiTheme.box(Color.TRANSPARENT,GOLD,3,14,7))


static func group(parent: Control, key: String) -> VBoxContainer:
	var plate := Plate.new(20)
	parent.add_child(plate)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 11)
	plate.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	column.add_child(head)
	head.add_child(ink(T.t(key), 25, true))
	head.add_child(Rule.new())
	return column


static func row(parent: Control, key: String, mark: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 68
	line.add_theme_constant_override("separation", 14)
	parent.add_child(line)
	line.add_child(icon(mark, 41))
	var name_label := ink(T.t("settings." + key), 24)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.add_theme_color_override("font_color", Color("eaf3ff"))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(name_label)
	return line


class Volume extends HSlider:
	var dragging := false
	var readout: Label

	func _init(label: Label) -> void:
		readout = label
		accessibility_name = T.t("settings.volume")
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		max_value = 1.0
		step = 0.05
		value = float(Profile.setting("volume"))
		custom_minimum_size = Vector2(284,64)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		scrollable = false
		var empty := GradientTexture2D.new()
		empty.width = 44
		empty.height = 44
		empty.gradient = Gradient.new()
		empty.gradient.colors = PackedColorArray([Color.TRANSPARENT,Color.TRANSPARENT])
		for part: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
			add_theme_icon_override(part, empty)
		for part: String in ["slider", "grabber_area", "grabber_area_highlight", "focus"]:
			add_theme_stylebox_override(part, StyleBoxEmpty.new())
		readout.text = "%d%%" % roundi(value * 100)
		drag_started.connect(func() -> void: dragging = true)
		value_changed.connect(_adjust)
		drag_ended.connect(_save)

	func _adjust(level: float) -> void:
		readout.text = "%d%%" % roundi(level * 100)
		if not dragging:
			Profile.set_setting("volume", level)
		queue_redraw()

	func _save(adjusted: bool) -> void:
		dragging = false
		if adjusted:
			Profile.set_setting("volume", value)
			Sfx.play("click")

	func _draw() -> void:
		var center := size.y * 0.5
		var x := 22.0 + (size.x-44.0)*ratio
		var track := Rect2(7,center-10,size.x-14,20)
		var rim := SKY if has_focus() or dragging else Color("c5995d")
		Trim.band(self,track,10,rim,Color("513f39"))
		Trim.band(self,track.grow(-2),8,NIGHT,NIGHT)
		Trim.band(self,Rect2(11,center-6,x-7,12),6,Color("70f8fe"),Color("1364bd"))
		for i: int in range(1,10):
			var tick := 22.0 + (size.x-44.0)*i*0.1
			draw_line(Vector2(tick,center-4),Vector2(tick,center+4),Color("90bada88") if tick>x else Color("06468d88"),1.6)
		Trim._halo(self,x,center,82,64,Color("38cdff88"))
		var d := 50. if dragging else 45.
		draw_texture_rect_region(MARKS,Rect2(Vector2(x,center)-Vector2.ONE*d*0.5,Vector2.ONE*d),Atlas.region(Mark.BEAD))


static func audio(group_box: VBoxContainer) -> void:
	var line := row(group_box,"volume",Mark.SOUND)
	var percent := ink("",24,true)
	percent.custom_minimum_size.x = 76
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(Volume.new(percent))
	line.add_child(percent)
	toggle(group_box,"vibration",Mark.VIBE)


static func toggle(group_box: VBoxContainer, key: String, mark: int) -> ToggleSwitch:
	return add_switch(row(group_box,key,mark),key)


static func add_switch(line: HBoxContainer, key: String) -> ToggleSwitch:
	var control := ToggleSwitch.create(Profile.dev_mode() if key=="dev_mode" else bool(Profile.setting(key)))
	decorate(control)
	control.accessibility_name = T.t("settings." + key)
	control.toggled.connect(func(on: bool) -> void:
		Profile.set_setting(key, on)
		Sfx.play("click"))
	line.add_child(control)
	return control


static func decorate(toggle_box: ToggleSwitch) -> void:
	toggle_box.ornament = _paint_toggle
	toggle_box.focus_mode = Control.FOCUS_ALL
	toggle_box.custom_minimum_size = Vector2(108,64)
	toggle_box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func _paint_toggle(c: ToggleSwitch, center: Vector2, amount: float) -> void:
	var track := Rect2(c.size*0.5 - Vector2(51,23),Vector2(102,46))
	var rim := SKY if c.has_focus() else RIM.lerp(GOLD,amount)
	Trim.band(c,track,20,rim,rim.darkened(0.45))
	Trim.band(c,track.grow(-2),18,NIGHT,NIGHT)
	Trim.band(c,track.grow(-5),16,Color("14223a").lerp(Color("026399"),amount),Color("384962").lerp(Color("22c2d2"),amount))
	var left := track.position + Vector2(26,23)
	var mark := PackedVector2Array([left+Vector2(-9,0),left+Vector2(-3,6),left+Vector2(9,-7)])
	c.draw_polyline(mark,Color(IVORY,amount),4.0,true)
	c.draw_line(left+Vector2(42,0),left+Vector2(58,0),Color(ICE,1.0-amount),4.0,true)
	var tint := Color("95a6bb").lerp(Color.WHITE,amount)
	c.draw_texture_rect_region(MARKS, Rect2(center-Vector2.ONE*22,Vector2.ONE*44),Atlas.region(Mark.BEAD),tint)
