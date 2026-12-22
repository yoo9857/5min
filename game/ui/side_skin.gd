## 지도 바로 가기 창의 공통 틀. 머리와 주요 동작은 고정하고, 목록은 실제 내용 높이와 안전 영역에 맞춘다.
extends RefCounted

const Trim := preload("res://game/ui/side_trim.gd")
const Flight := preload("res://game/ui/reward_flight.gd")
const ShortcutArt := preload("res://game/app/pages/story_shortcut.gd")
const INSET := 30
const WIDTH := 688.0


class Frame extends PanelContainer:
	var animation: Tween
	var flight: Flight
	var caption: Label
	var receipt: Label
	var restore: Tween
	var decoration: Callable

	func _draw() -> void:
		if decoration.is_valid():
			set_meta("showing_receipt", receipt != null and receipt.visible)
			decoration.call(self)
			return
		Trim.frame(self, receipt != null and receipt.visible, caption)

	func reveal() -> void:
		if animation != null:
			animation.kill()
		if restore != null:
			restore.kill()
			_reset_title()
		scale = Vector2.ONE
		modulate.a = 1.0
		if not is_visible_in_tree():
			return
		animation = create_tween().set_parallel()
		animation.tween_property(self, "modulate:a", 1.0, 0.14).from(0.35)
		animation.tween_property(self, "scale", Vector2.ONE, 0.22).from(Vector2.ONE * 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	## 수령 내역은 제목 자리에 잠시 표시해 목록과 다음 동작을 가리지 않는다.
	func feedback(text: String, seconds: float) -> bool:
		if restore != null:
			restore.kill()
			_reset_title()
		receipt.size = caption.size
		receipt.text = text
		receipt.modulate.a = 1.0
		for px: int in [26, 24, 22, 20, 18]:
			receipt.add_theme_font_size_override("font_size", px)
			if receipt.get_line_count() * receipt.get_line_height() <= caption.size.y:
				caption.hide()
				receipt.show()
				queue_redraw()
				restore = create_tween()
				restore.tween_interval(seconds - 0.25)
				restore.tween_property(receipt, "modulate:a", 0.0, 0.25)
				restore.tween_callback(_reset_title)
				return true
		return false

	func _reset_title() -> void:
		receipt.hide()
		caption.show()
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			pivot_offset = size * 0.5


class Tile extends PanelContainer:
	var kind := "navy"
	var ornament: Callable

	func _draw() -> void:
		Trim.panel(self, kind)
		if ornament.is_valid():
			ornament.call()


class Action extends Button:
	var primary := false
	var close := false
	var tab := false
	var quiet := false
	var taken := false
	var gleam := 1.0
	var reveal: Tween

	func _ready() -> void:
		if primary and not tab and custom_minimum_size.y >= 74:
			visibility_changed.connect(_light)
			_light()

	## 창을 열 때 보상 버튼의 금속 면을 한 번만 비춘다.
	func _light() -> void:
		if reveal != null:
			reveal.kill()
		gleam = 1.0
		if not is_visible_in_tree():
			return
		reveal = create_tween()
		reveal.tween_interval(0.38)
		reveal.tween_method(_shine, 0.0, 1.0, 0.68)

	func _shine(t: float) -> void:
		gleam = t
		if not disabled:
			queue_redraw()

	func _draw() -> void:
		if quiet:
			Trim.secondary(self, primary, taken)
		else:
			Trim.button(self, primary, close, tab, gleam)


class Body extends ScrollContainer:
	var column: VBoxContainer
	var content: VBoxContainer
	var gutter: MarginContainer
	var space: Control
	var target: float

	func adjust() -> void:
		if not is_inside_tree() or space.size.y <= 0:
			return
		var fixed := column.get_combined_minimum_size().y - custom_minimum_size.y
		var room := maxf(88, space.size.y - fixed - 172)
		var need := content.get_combined_minimum_size().y
		custom_minimum_size.y = ceilf(minf(room, minf(target, need)))
		var gap := 16 if need > custom_minimum_size.y else 0
		if gutter.get_theme_constant("margin_right") != gap:
			gutter.add_theme_constant_override("margin_right", gap)

	func reset() -> void:
		if is_visible_in_tree():
			scroll_vertical = 0
			adjust.call_deferred()


static func mount(sheet: ColorRect, id: String, title: String, closable := true) -> VBoxContainer:
	if sheet.theme == null and sheet.get_theme_default_font_size() != UiTheme.FONT_SIZE:
		sheet.theme = UiTheme.get_theme()
	sheet.color = Color("05081bc9")
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := SafeArea.margins(sheet.get_viewport())
	var center := CenterContainer.new()
	sheet.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = float(safe.top)
	center.offset_bottom = -float(safe.bottom)
	center.offset_left = float(safe.left)
	center.offset_right = -float(safe.right)
	var frame := Frame.new()
	var margin := StyleBoxEmpty.new()
	margin.set_content_margin_all(INSET)
	margin.content_margin_top = 120
	frame.add_theme_stylebox_override("panel", margin)
	frame.custom_minimum_size.x = WIDTH
	center.add_child(frame)
	sheet.set_meta("side_frame", frame)
	frame.visibility_changed.connect(frame.reveal)
	var box := VBoxContainer.new()
	box.set_meta("space", center)
	box.add_theme_constant_override("separation", 12)
	frame.add_child(box)
	var header := Control.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(header)
	var badge := icon(id, 70)
	badge.position = Vector2(10, -98)
	sheet.set_meta("side_badge", badge)
	header.add_child(badge)
	var caption := UiTheme.label(title, 38, Color("fff1bc"))
	caption.add_theme_constant_override("outline_size", 6)
	caption.add_theme_color_override("font_outline_color", Color("0e102b"))
	caption.add_theme_color_override("font_shadow_color", Color("050922bf"))
	caption.add_theme_constant_override("shadow_offset_y", 3)
	caption.add_theme_constant_override("shadow_offset_x", 0)
	header.add_child(caption)
	caption.position = Vector2(80, -102)
	caption.size = Vector2(468, 78)
	frame.caption = caption
	frame.receipt = UiTheme.label("", 26, Color("ffe499"))
	frame.receipt.add_theme_constant_override("outline_size", 4)
	frame.receipt.add_theme_color_override("font_outline_color", Color("0e102b"))
	frame.receipt.add_theme_constant_override("line_spacing", 0)
	frame.receipt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frame.receipt.clip_text = true
	frame.receipt.hide()
	header.add_child(frame.receipt)
	frame.receipt.position = caption.position
	frame.receipt.size = caption.size
	if not closable:
		return box
	var close := action("", 72) as Action
	close.close = true
	close.custom_minimum_size.x = 70
	close.tooltip_text = T.t("settings.close")
	close.accessibility_name = close.tooltip_text
	close.position = Vector2(550, -99)
	close.pressed.connect(sheet.hide)
	header.add_child(close)
	sheet.set_meta("side_close", close)
	return box


static func scroll(box: VBoxContainer, desired: float) -> VBoxContainer:
	var body := Body.new()
	body.column = box
	body.space = box.get_meta("space")
	body.target = desired
	body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.follow_focus = true
	body.scroll_deadzone = 12
	body.custom_minimum_size.y = desired
	box.add_child(body)
	var content := VBoxContainer.new()
	content.set_meta("scroll", body)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	body.content = content
	body.gutter = MarginContainer.new()
	body.gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(body.gutter)
	body.gutter.add_child(content)
	var bar := body.get_v_scroll_bar()
	bar.custom_minimum_size.x = 10
	bar.add_theme_stylebox_override("scroll", UiTheme.box(Color("58392e32"), Color.TRANSPARENT, 0, 2, 4))
	for key: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(key, UiTheme.box(Color("98613a"), Color("774429"), 1, 4, 5))
	body.visibility_changed.connect(body.reset)
	body.space.resized.connect(body.adjust, Object.CONNECT_DEFERRED)
	content.minimum_size_changed.connect(body.adjust, Object.CONNECT_DEFERRED)
	box.minimum_size_changed.connect(body.adjust, Object.CONNECT_DEFERRED)
	body.adjust.call_deferred()
	return content


static func celebrate(sheet: Control, source: Control, reward: Dictionary, grand := false, letter := false) -> void:
	if not sheet.is_visible_in_tree() or not is_instance_valid(source):
		return
	var frame: Frame = sheet.get_meta("side_frame")
	var active := frame.flight
	if is_instance_valid(active):
		sheet.remove_child(active)
		active.queue_free()
	var flight := Flight.new()
	frame.flight = flight
	flight.name = "RewardFlight"
	var origin := source.get_global_rect().get_center() if source.is_visible_in_tree() else frame.get_global_rect().get_center()
	flight.start(sheet, origin, reward, grand, letter)


static func card(kind := "navy", padding := 14) -> Tile:
	var tile := Tile.new()
	tile.kind = kind
	var margin := StyleBoxEmpty.new()
	margin.set_content_margin_all(padding)
	tile.add_theme_stylebox_override("panel", margin)
	return tile


static func secondary(text: String, height: float, reward := false, taken := false) -> Button:
	var b := action(text, height, reward) as Action
	b.quiet = true
	b.taken = taken
	return b


static func action(text: String, height: float, primary := false, tab := false) -> Button:
	var b := Action.new()
	b.primary = primary
	b.tab = tab
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.clip_text = true
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = height
	b.set_meta(ClickFx.KEEP_SCALE, true)
	b.add_theme_font_size_override("font_size", clampi(roundi(height * 0.36), 20, 31))
	b.add_theme_constant_override("outline_size", 0)
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "pressed", "hover", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, empty)
	for key: String in ["font_color", "font_hover_color", "font_disabled_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, Color.TRANSPARENT)
	return b


static func ink(text: String, px: int, accent := false) -> Label:
	var label := UiTheme.label(text, px, Color("963e18") if accent else Color("4d2a1e"))
	label.add_theme_constant_override("outline_size", 0)
	return label


static func icon(id: String, px: float) -> Control:
	if id != "settings" and not ShortcutArt.ART.has(id):
		return IconView.create(id, px, Color.WHITE, false)
	var art := TextureRect.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture = preload("res://art/collection/trim/settings.svg") if id == "settings" else ShortcutArt.ART[id]
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2.ONE * px
	return art
