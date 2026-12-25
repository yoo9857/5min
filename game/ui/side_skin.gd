## 지도 바로 가기 창의 공통 틀. 머리와 주요 동작은 고정하고, 목록은 실제 내용 높이와 안전 영역에 맞춘다.
extends RefCounted

const Trim := preload("res://game/ui/side_trim.gd")
const Gilt := preload("res://game/ui/gilt_frame.gd")
const Plate := preload("res://game/ui/gilt_plate.gd")
const CLOSE := preload("res://art/ui/battle/close.png")
const Flight := preload("res://game/ui/reward_flight.gd")
const ShortcutArt := preload("res://game/app/pages/story_shortcut.gd")
const INSET := 30
const WIDTH := 688.0
## 내용에서 금테까지 (좌우, 위) · 제목 명판의 가운데 · 명판 안에 들어가는 제목의 폭
const RIM := Vector2(22, 112)
const TITLE_AT := -63.0
const TITLE_ROOM := 312.0
## 수령 내역 글이 들어가는 자리 (넓은 판의 금테 안쪽)
const RECEIPT := Vector2(424, 68)
const GEM := Color("82edff")
## 가로 화면에서 창을 키우는 배율의 끝, 그때도 창이 쓸 높이 (세로에서 확인한 가장 낮은 화면)
const GROW := 1.3
const LOWEST := 960.0


## 창이 놓이는 자리. 가로는 논리 높이가 세로와 같아 글자가 절반 크기로 보이므로 통째로 키우고, 안쪽은 줄어든 좌표로 짠다
class Space extends CenterContainer:
	signal fitted

	## 글자판이 올라온 높이
	var raised := 0.0
	## 창이 쓸 수 있는 넓이 (size 는 창의 최소 크기보다 작아지지 않아 돌리는 순간에는 믿을 수 없다)
	var room := Vector2.ZERO

	func follow(sheet: Control) -> void:
		sheet.resized.connect(fit)
		fit()

	func lift(height: float) -> void:
		if raised != height:
			raised = height
			fit()

	## 크기는 여백으로 적는다: size 에 적으면 그때의 최소 크기로 굳어, 화면이 낮아져도 창이 따라 줄지 못한다
	func fit() -> void:
		var view := get_parent_area_size()
		var safe := SafeArea.margins(get_viewport())
		var corner := Vector2(float(safe.left), float(safe.top))
		var whole := view - corner - Vector2(float(safe.right), maxf(raised, float(safe.bottom)))
		var k := clampf(whole.y / LOWEST, 1.0, GROW) if ScreenMode.landscape(self) else 1.0
		room = whole / k
		scale = Vector2.ONE * k
		offset_left = corner.x
		offset_top = corner.y
		offset_right = corner.x + room.x
		offset_bottom = corner.y + room.y
		fitted.emit()


class Frame extends PanelContainer:
	var animation: Tween
	var flight: Flight
	var caption: Label
	var receipt: Label
	var restore: Tween
	var gilt: Gilt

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
		receipt.text = text
		receipt.modulate.a = 1.0
		for px: int in [26, 24, 22, 20, 18]:
			receipt.add_theme_font_size_override("font_size", px)
			if receipt.get_line_count() * receipt.get_line_height() <= RECEIPT.y:
				caption.hide()
				receipt.show()
				gilt.note(true)
				restore = create_tween()
				restore.tween_interval(seconds - 0.25)
				restore.tween_property(receipt, "modulate:a", 0.0, 0.25)
				restore.tween_callback(_reset_title)
				return true
		return false

	func _reset_title() -> void:
		receipt.hide()
		caption.show()
		gilt.note(false)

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
	var taken := false

	func _draw() -> void:
		if not close:
			_caption()
			return
		var held := get_draw_mode() == BaseButton.DRAW_PRESSED
		var d := minf(size.x, size.y) * (0.88 if held else 0.94)
		var tint := Color("d6c4c8") if held else (Color(1.1, 1.1, 1.1) if is_hovered() else Color.WHITE)
		draw_texture_rect(CLOSE, Rect2(size * 0.5 - Vector2.ONE * d * 0.5, Vector2.ONE * d), false, tint)

	func _caption() -> void:
		var font := get_theme_font("font")
		var px := mini(get_theme_font_size("font_size"), 23)
		var badge := taken and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 44 < size.x
		var offset := 13.0 if badge else 0.0
		while px > 13 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 24 - 2 * offset:
			px -= 1
		var center := size * 0.5 - Vector2(0, 1)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := Vector2(roundf(center.x - width * 0.5 + offset), roundf(center.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5))
		if badge:
			var tick := center - Vector2(width * 0.5 + 5, 0)
			draw_circle(tick, 11.0, Color("41c39a"), true, -1, true)
			draw_polyline(PackedVector2Array([tick + Vector2(-6, 0), tick + Vector2(-1, 5), tick + Vector2(6, -5)]), Trim.NIGHT, 3.0, true)
		if disabled:
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("91ebc1") if taken else Color("9caabd"))
		else:
			Trim.lettering(self, font, at, text, px, primary)

	## 받은 뒤에는 판 없이 체크와 글만
	func skin() -> String:
		return "" if disabled else ("key_gold" if primary else "key_blue")


class Body extends ScrollContainer:
	var column: VBoxContainer
	var content: VBoxContainer
	var gutter: MarginContainer
	var space: Control
	var target: float
	## 내용이 짧아도 지키는 높이 (탭마다 창 크기가 달라지지 않게)
	var least := 0.0
	## 두 칸 배치에서 왼쪽 칸: 목록이 그보다 낮아지지 않는다 (window_halves.gd)
	var aside: Control

	func adjust() -> void:
		if not is_inside_tree() or space.size.y <= 0:
			return
		var beside := aside.get_combined_minimum_size().y if aside != null else 0.0
		var fixed := column.get_combined_minimum_size().y - maxf(custom_minimum_size.y, beside)
		var room := maxf(88, space.size.y - fixed - 172)
		var need := content.get_combined_minimum_size().y
		var want := need if aside != null else minf(target, need)
		custom_minimum_size.y = ceilf(minf(room, maxf(want, maxf(least, beside))))
		var gap := 16 if need > custom_minimum_size.y else 0
		if gutter.get_theme_constant("margin_right") != gap:
			gutter.add_theme_constant_override("margin_right", gap)

	func reset() -> void:
		if is_visible_in_tree():
			scroll_vertical = 0
			adjust.call_deferred()


## gem = 테의 보석과 명판의 색
static func mount(sheet: ColorRect, id: String, title: String, closable := true, gem := GEM) -> VBoxContainer:
	if sheet.theme == null and sheet.get_theme_default_font_size() != UiTheme.FONT_SIZE:
		sheet.theme = UiTheme.get_theme()
	sheet.color = Color("05081bc9")
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := Space.new()
	sheet.add_child(center)
	center.follow(sheet)
	var frame := Frame.new()
	var margin := StyleBoxEmpty.new()
	margin.set_content_margin_all(INSET)
	margin.content_margin_top = 120
	margin.content_margin_bottom = 42
	frame.add_theme_stylebox_override("panel", margin)
	frame.custom_minimum_size.x = WIDTH
	center.add_child(frame)
	sheet.set_meta("side_frame", frame)
	frame.gilt = Gilt.new(gem, false, RIM, Gilt.FOOT, TITLE_AT)
	frame.add_child(frame.gilt)
	frame.visibility_changed.connect(frame.reveal)
	var box := VBoxContainer.new()
	box.set_meta("space", center)
	box.add_theme_constant_override("separation", 12)
	frame.add_child(box)
	var header := Control.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(header)
	var badge := icon(id, 62)
	badge.position = Vector2(20, -93)
	sheet.set_meta("side_badge", badge)
	header.add_child(badge)
	var caption := UiTheme.label(title, 38, Color("fff1bc"))
	caption.add_theme_constant_override("outline_size", 6)
	caption.add_theme_color_override("font_outline_color", Color("0e102b"))
	caption.add_theme_color_override("font_shadow_color", Color("050922bf"))
	caption.add_theme_constant_override("shadow_offset_y", 3)
	caption.add_theme_constant_override("shadow_offset_x", 0)
	header.add_child(caption)
	_pin(caption, 0.5, Rect2(-234, -102, 468, 78))
	frame.caption = caption
	var font := caption.get_theme_font("font")
	var px := 38
	while px > 20 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > TITLE_ROOM:
		px -= 1
	caption.add_theme_font_size_override("font_size", px)
	frame.receipt = UiTheme.label("", 26, Color("ffe499"))
	frame.receipt.add_theme_constant_override("outline_size", 4)
	frame.receipt.add_theme_color_override("font_outline_color", Color("0e102b"))
	frame.receipt.add_theme_constant_override("line_spacing", 0)
	frame.receipt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frame.receipt.clip_text = true
	frame.receipt.hide()
	header.add_child(frame.receipt)
	_pin(frame.receipt, 0.5, Rect2(-RECEIPT.x * 0.5, -63.0 - RECEIPT.y * 0.5, RECEIPT.x, RECEIPT.y))
	if not closable:
		return box
	var close := action("", 72) as Action
	close.close = true
	close.custom_minimum_size.x = 70
	close.tooltip_text = T.t("settings.close")
	close.accessibility_name = close.tooltip_text
	close.pressed.connect(sheet.hide)
	header.add_child(close)
	_pin(close, 1.0, Rect2(-81, -99, 70, 72))
	sheet.set_meta("side_close", close)
	return box


## 머리의 칸을 창 폭의 어느 자리(0 = 왼쪽 · 0.5 = 가운데 · 1 = 오른쪽)에 붙인다: 창이 넓어져도 제자리
static func _pin(part: Control, side: float, r: Rect2) -> void:
	part.anchor_left = side
	part.anchor_right = side
	part.offset_left = r.position.x
	part.offset_top = r.position.y
	part.offset_right = r.end.x
	part.offset_bottom = r.end.y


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


## 목록 한 줄의 작은 단추 (받기 · 이동). reward = 금빛
static func secondary(text: String, height: float, reward := false, taken := false) -> Button:
	var b := action(text, height) as Action
	b.primary = reward
	b.taken = taken
	Plate.dress(b, b.skin)
	return b


static func action(text: String, height: float) -> Button:
	var b := Action.new()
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
	if id == "elements":
		return ElementMedal.new("sun", px)
	var own := { "settings": "opt_gear", "community": "opt_language" }
	if not own.has(id) and not ShortcutArt.ART.has(id):
		return IconView.create(id, px, Color.WHITE, false)
	var art := TextureRect.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture = load("res://art/ui/battle/%s.png" % own[id]) if own.has(id) else ShortcutArt.ART[id]
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2.ONE * px
	return art
