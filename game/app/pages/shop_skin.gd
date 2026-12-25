## 상점 공통 구성. 장식은 입력 영역 밖에 두고 실제 버튼과 스크롤이 탭을 받는다.
class_name ShopSkin
extends RefCounted

const GOLD := Color("ffdd94")
const IVORY := Color("fff5df")
const MUTED := Color("c3cfe6")
const MINT := Color("86f0c8")
const INK := Color("0d1528")
const LINE := Color("65553e")
const SIDE := 22
const Trim := preload("res://game/app/pages/shop_trim.gd")


static func place(parent: Control, child: Control, left: float, top: float, right: float, bottom: float, anchors := Rect2(0, 0, 1, 1)) -> void:
	parent.add_child(child)
	pin(child, left, top, right, bottom, anchors)


## 이미 놓은 것의 자리만 바꾼다 (화면을 돌릴 때)
static func pin(child: Control, left: float, top: float, right: float, bottom: float, anchors := Rect2(0, 0, 1, 1)) -> void:
	child.anchor_left = anchors.position.x
	child.anchor_top = anchors.position.y
	child.anchor_right = anchors.end.x
	child.anchor_bottom = anchors.end.y
	child.offset_left = left
	child.offset_top = top
	child.offset_right = right
	child.offset_bottom = bottom


static func panel(fill: Color, edge: Color, radius: int, border: int = 1) -> Panel:
	var result := Panel.new()
	result.add_theme_stylebox_override("panel", UiTheme.box(fill, edge, border, 0, radius))
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func text(caption: String, px: int, tone := IVORY, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := UiTheme.label(caption, px, tone)
	label.horizontal_alignment = alignment
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_outline_color", Color("0c13239a"))
	label.clip_text = true
	return label


static func fit(label: Label, px: int, minimum: int = 16) -> void:
	label.resized.connect(fit_now.bind(label, px, minimum))


static func fit_now(label: Label, px: int, minimum: int = 16) -> void:
	var width := label.size.x
	if width <= 0.0:
		return
	if is_equal_approx(float(label.get_meta("fit_width", 0.0)), width) and label.get_meta("fit_text", "") == label.text and label.get_meta("fit_px", 0) == px:
		return
	label.set_meta("fit_px", px)
	label.set_meta("fit_width", width)
	label.set_meta("fit_text", label.text)
	var face := label.get_theme_font("font")
	var target := px
	while target > minimum and face.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, target).x > width:
		target = maxi(minimum, target - 2)
	label.add_theme_font_size_override("font_size", target)


static func card(height: float, tone: Color, featured: bool = false) -> Control:
	var base := Control.new()
	base.custom_minimum_size.y = height
	base.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background(base, tone, featured)
	return base


static func background(base: Control, tone: Color, featured: bool = false) -> void:
	var color := INK.lerp(tone, 0.09)
	var rim := GOLD.darkened(0.23) if featured else tone.lerp(Color("546483"), 0.5)
	var outer := panel(color, rim, 18, 2)
	place(base, outer, 0, 0, 0, 0)
	var inner := panel(color.lightened(0.02), Color(tone, 0.18), 14)
	place(base, inner, 5, 5, -5, -5)
	var edge := Trim.new()
	edge.tone = tone
	edge.feature = featured
	place(base, edge, 0, 0, 0, 0)


static func header(title: String, tone := GOLD, heading: Label = null) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 40
	line.add_theme_constant_override("separation", 13)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var star := TextureRect.new()
	star.texture = preload("res://art/story/star_on.png")
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star.custom_minimum_size.x = 26
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(star)
	var label := heading if heading != null else text(title, 26, tone)
	label.clip_text = false
	line.add_child(label)
	var rule := panel(Color("907348"), Color.TRANSPARENT, 0, 0)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.custom_minimum_size.y = 2
	line.add_child(rule)
	return line


static func badge(caption: String, primary: bool = true) -> PanelContainer:
	var tab := PanelContainer.new()
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiTheme.box(Color("963444") if primary else Color("17203a"), Color("ebbc72") if primary else Color("697691"), 1, 2, 8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	tab.add_theme_stylebox_override("panel", style)
	var label := text(caption, 18, IVORY if primary else MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	label.clip_text = false
	tab.add_child(label)
	return tab


## 재화 그림과 수량을 한 줄로. { 아이콘 이름: 수량 } — 0 은 건너뛴다
static func amounts(purse: Dictionary) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 7)
	for coin: String in purse:
		var amount := int(purse[coin])
		if amount <= 0:
			continue
		if line.get_child_count() > 0:
			var gap := Control.new()
			gap.custom_minimum_size.x = 7
			line.add_child(gap)
		var token := IconView.create(coin, 28, Color.WHITE, false)
		token.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(token)
		var label := text(ShopPage.grouped(amount), 23, IVORY)
		label.clip_text = false
		line.add_child(label)
	return line


static func action(button: Button, font_size: int = 26, secondary: bool = false) -> void:
	button.focus_mode = Control.FOCUS_NONE
	var bevel := Trim.new()
	bevel.tone = Color("7494c9") if secondary else Color("c87b26")
	bevel.button = button
	place(button, bevel, 0, 0, 0, 0)
	button.draw.connect(bevel.queue_redraw)
	button.add_theme_constant_override("outline_size", 0)
	button.add_theme_font_size_override("font_size", font_size)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var fill := Color("354972") if secondary else Color("ffcb67")
		var edge := Color("788caf") if secondary else Color("ffe4aa")
		var ink := IVORY if secondary else Color("402512")
		if state == "pressed":
			fill = fill.darkened(0.15)
		elif state == "hover":
			fill = fill.lightened(0.16)
		elif state == "disabled":
			fill = Color("29344a")
			edge = Color("4b5d7b")
			ink = MUTED
		var skin := UiTheme.box(fill, edge, 2, 0, 12)
		skin.shadow_color = fill.darkened(0.52)
		skin.shadow_size = 1
		skin.shadow_offset = Vector2(0, 1 if state == "pressed" else 4)
		button.add_theme_stylebox_override(state, skin)
		button.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", ink)


static func list_in(host: Control, gap: int = 12) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 10
	place(host, scroll, 0, 0, 0, 0)
	var track := Control.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(host, track, 6, 5, 15, -5, Rect2(1, 0, 0, 1))
	var bar := scroll.get_v_scroll_bar()
	track.draw.connect(_draw_track.bind(track, bar))
	bar.changed.connect(track.queue_redraw)
	bar.value_changed.connect(func(_pos: float) -> void: track.queue_redraw())
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", gap)
	scroll.add_child(col)
	return col


static func _draw_track(track: Control, bar: VScrollBar) -> void:
	if bar.page <= 0 or bar.max_value <= bar.page + 1:
		return
	var height := track.size.y
	var y := height * bar.value / bar.max_value
	var length := height * bar.page / bar.max_value
	track.draw_line(Vector2(4, 0), Vector2(4, height), Color("070b1dcc"), 5)
	track.draw_line(Vector2(4, y), Vector2(4, y + length), Color("e4b772cc"), 3)
	track.draw_circle(Vector2(4, y + length), 3, GOLD)
