## 설정과 전투를 오갈 때 같은 모양과 입력 규칙을 쓰는 조작부.
extends RefCounted

const SideSkin := preload("res://game/ui/side_skin.gd")
const Gilt := preload("res://game/ui/gilt_plate.gd")
const Trim := preload("res://game/ui/side_trim.gd")
## 손그림 그림표 (art/ui/battle/prompts.json 의 lobby_marks · lobby_marks_b). 차례는 Mark 와 같다
const MARKS: Array[Texture2D] = [
	preload("res://art/ui/battle/opt_game.png"),
	preload("res://art/ui/battle/opt_account.png"),
	preload("res://art/ui/battle/opt_coupon.png"),
	preload("res://art/ui/battle/opt_language.png"),
	preload("res://art/ui/battle/opt_sound.png"),
	preload("res://art/ui/battle/opt_vibrate.png"),
	preload("res://art/ui/battle/opt_frames.png"),
	preload("res://art/ui/battle/opt_rotate.png"),
	preload("res://art/ui/battle/opt_damage.png"),
	preload("res://art/ui/battle/opt_timer.png"),
	preload("res://art/ui/battle/opt_speed.png"),
	preload("res://art/ui/battle/opt_tools.png"),
	preload("res://art/ui/battle/icon_stone.png"),
	preload("res://art/ui/battle/mark_play.png"),
	preload("res://art/ui/battle/opt_music.png"),
	preload("res://art/ui/battle/opt_effects.png"),
	preload("res://art/ui/battle/opt_voice.png"),
	preload("res://art/ui/battle/opt_full.png"),
	preload("res://art/ui/battle/opt_paint.png"),
	preload("res://art/ui/battle/opt_hush.png"),
	preload("res://art/ui/battle/mark_camp.png"),
	preload("res://art/ui/shortcuts/guide.png"),
	preload("res://art/ui/icons/gem.png"),
]
const BEAD := preload("res://art/ui/battle/opt_bead.png")
const GOLD := Color("ffda88")
const ICE := Color("c1d8f5")
const IVORY := Color("fff5da")
const SKY := Color("82edff")
const NIGHT := Color("060e21")
const RIM := Color("5776a2")
## 설정 줄에서 글자 칸 · 단추의 높이
const FIELD := 66.0
enum Mark { GAME, ACCOUNT, COUPON, LANGUAGE, SOUND, VIBE, FRAMES, ROTATE, DAMAGE, TIMER, SPEED, TOOLS, STONE, PLAY, MUSIC, EFFECTS, VOICE, FULL, PAINT, HUSH, CAMP, BOOK, GEM }


static func mount(sheet: ColorRect, id: String, title: String) -> VBoxContainer:
	var consent := id == "consent"
	var outer := SideSkin.mount(sheet, "settings" if consent else id, title, not consent)
	var frame := sheet.get_meta("side_frame") as SideSkin.Frame
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.custom_minimum_size.y = 244.0
	if consent:
		var badge := sheet.get_meta("side_badge") as Control
		badge.hide()
	if id == "account":
		var old := sheet.get_meta("side_badge") as Control
		var helmet := icon(Mark.ACCOUNT, 66)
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
	var view := TextureRect.new()
	view.texture = MARKS[index]
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.custom_minimum_size = Vector2.ONE * px
	view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return view


## 내용을 담는 남색 칸 (계정 카드 · 동의 글 · 쿠폰)
class Plate extends PanelContainer:
	func _init(pad: int) -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var inset := StyleBoxEmpty.new()
		inset.set_content_margin_all(pad)
		inset.content_margin_left = pad + 6
		inset.content_margin_right = pad + 6
		add_theme_stylebox_override("panel", inset)

	func _draw() -> void:
		Gilt.paint(self, "stat", Rect2(Vector2.ZERO, size), Gilt.STAT_SCALE)


class Rule extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = 10

	func _draw() -> void:
		Gilt.fade(self, Rect2(0, size.y * 0.5 - 1, size.x, 2), Color(GOLD, 0.6))


## 창의 단추: 넓고 글이 잎사귀 사이에 들어가면 잎사귀 단추(btn_*), 아니거나 쌓은 탭이면 네 모서리만 장식한 작은 판(key_*). 켜짐 · 주요 = 금, 보통 = 남색, danger = 붉은색.
## 그림 뒤에 판(gilt_plate.dress)이 깔리고, 글과 그림표는 여기서 그린다.
class Action extends Button:
	const WIDE := 2.9
	const BIG := 59.0
	## 잎사귀 단추에서 양 끝이 차지하는 폭 (높이의 배수) · 작은 판의 양 끝 (px)
	const LEAVES := 1.36
	const CORNERS := 36.0
	const TAB_CORNERS := 48.0
	const TAB_PX := 23
	const LEAST := 14
	var primary := false
	var danger := false
	var symbol := -1
	var tab := false
	var px := 24

	func _init(caption: String, height: float, bright: bool, mark: int, stacked: bool) -> void:
		text = caption
		clip_text = true
		primary = bright
		symbol = mark
		tab = stacked
		px = TAB_PX if stacked else clampi(roundi(height * 0.36), 20, 32)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = height
		set_meta("no_click_fx", true)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_theme_constant_override("outline_size", 0)
		add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
		add_theme_font_size_override("font_size", px)
		for state: String in ["normal", "focus", "hover", "pressed", "disabled", "hover_pressed"]:
			var key := "font_color" if state == "normal" else "font_" + state + "_color"
			add_theme_color_override(key, Color.TRANSPARENT)
		Gilt.dress(self, skin, 1.0 if bright and height >= 74 else 0.0)

	func is_big() -> bool:
		return not tab and size.y >= BIG and size.x >= size.y * WIDE and _wide(px) + _lead() <= size.x - size.y * LEAVES

	func _wide(font_px: int) -> float:
		return get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x

	func _lead() -> float:
		return 0.0 if symbol < 0 or tab else 52.0

	## 판의 장식을 피해 글이 들어가는 크기
	func fitted() -> int:
		var font_px := px
		while font_px > LEAST and _wide(font_px) + _lead() > size.x - (TAB_CORNERS if tab else CORNERS):
			font_px -= 1
		return font_px

	func skin() -> String:
		var tone := "ruby" if danger else ("gold" if primary else "blue")
		return tone if is_big() else "key_" + tone

	func _draw() -> void:
		var gold := primary and not danger
		var mid := size * 0.5 - Vector2(0, 1)
		var font := get_theme_font("font")
		var font_px := fitted()
		var space := _lead()
		var width := _wide(font_px)
		var first := roundf(mid.x - (width+space)*0.5)
		if symbol >= 0:
			var d := 54. if tab else 46.
			var origin := Vector2(mid.x-d*0.5, mid.y-43) if tab else Vector2(first,mid.y-d*0.5)
			draw_texture_rect(MARKS[symbol],Rect2(origin,Vector2.ONE*d),false,Color("8994aa") if disabled else Color.WHITE)
			if tab:
				mid.y += 21.
		var base := Vector2(first+space,roundf(mid.y+(font.get_ascent(font_px)-font.get_descent(font_px))*0.5))
		Trim.lettering(self, font, base, text, font_px, gold and not disabled, disabled)
		if has_focus() and not disabled and not primary:
			Gilt.fade(self, Rect2(18, size.y - 13, size.x - 36, 2), Color.WHITE)


static func action(caption: String, height: float, bright := false, mark := -1, tab := false) -> Action:
	return Action.new(caption, height, bright, mark, tab)


## 나란한 탭의 글을 가장 작은 하나에 맞춘다
static func even(tabs: Array[Action]) -> void:
	var least := Action.TAB_PX
	for one: Action in tabs:
		one.px = Action.TAB_PX
		least = mini(least, one.fitted())
	for one: Action in tabs:
		one.px = least
		one.queue_redraw()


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


## 설정 묶음: 잎사귀 머리글과 그 아래 줄들
static func group(parent: Control, key: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	parent.add_child(column)
	column.add_child(Gilt.heading(T.t(key)))
	return column


static func row(parent: Control, key: String, mark: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 68
	line.add_theme_constant_override("separation", 14)
	parent.add_child(line)
	line.add_child(icon(mark, 50))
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
		Trim.pill(self,track,rim,Color("6b4423"))
		Trim.pill(self,track.grow(-2.5),NIGHT,NIGHT)
		Trim.pill(self,Rect2(11,center-6,x-7,12),Color("70f8fe"),Color("1364bd"))
		for i: int in range(1,10):
			var tick := 22.0 + (size.x-44.0)*i*0.1
			draw_line(Vector2(tick,center-4),Vector2(tick,center+4),Color("90bada88") if tick>x else Color("06468d88"),1.6)
		Trim._halo(self,x,center,82,64,Color("38cdff88"))
		var d := 56. if dragging else 51.
		draw_texture_rect(BEAD,Rect2(Vector2(x,center)-Vector2.ONE*d*0.5,Vector2.ONE*d),false)


static func audio(group_box: VBoxContainer) -> void:
	var line := row(group_box,"volume",Mark.SOUND)
	var percent := ink("",24,true)
	percent.custom_minimum_size.x = 76
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := Volume.new(percent)
	line.add_child(slider)
	line.add_child(percent)
	var dim := func() -> void:
		for part: Control in [slider, percent]:
			part.modulate.a = 1.0 if bool(Profile.setting("volume_on")) else 0.42
	slider.value_changed.connect(func(_level: float) -> void:
		if not bool(Profile.setting("volume_on")):
			Profile.set_setting("volume_on", true)
			dim.call())
	dim.call()
	add_switch(row(group_box,"music_volume",Mark.MUSIC),"music_volume_on")
	add_switch(row(group_box,"effects_volume",Mark.EFFECTS),"effects_volume_on")
	toggle(group_box,"vibration",Mark.VIBE)


static func toggle(group_box: VBoxContainer, key: String, mark: int) -> ToggleSwitch:
	return add_switch(row(group_box,key,mark),key)


static func add_switch(line: HBoxContainer, key: String) -> ToggleSwitch:
	var control := ToggleSwitch.create(Profile.dev_mode() if key=="dev_mode" else bool(Profile.setting(key)))
	decorate(control)
	control.accessibility_name = T.t("settings." + key.trim_suffix("_on"))
	control.toggled.connect(func(on: bool) -> void:
		Profile.set_setting(key, on)
		if key == "vibration":
			Buzz.mark("on")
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
	Trim.pill(c,track,rim,rim.darkened(0.45))
	Trim.pill(c,track.grow(-3),NIGHT,NIGHT)
	Trim.pill(c,track.grow(-5),Color("14223a").lerp(Color("026399"),amount),Color("384962").lerp(Color("22c2d2"),amount))
	var left := track.position + Vector2(26,23)
	var mark := PackedVector2Array([left+Vector2(-9,0),left+Vector2(-3,6),left+Vector2(9,-7)])
	c.draw_polyline(mark,Color(IVORY,amount),4.0,true)
	c.draw_line(left+Vector2(42,0),left+Vector2(58,0),Color(ICE,1.0-amount),4.0,true)
	var tint := Color("95a6bb").lerp(Color.WHITE,amount)
	c.draw_texture_rect(BEAD, Rect2(center-Vector2.ONE*24,Vector2.ONE*48), false, tint)
