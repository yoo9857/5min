## 책 위에 인쇄한 조작부 (설정 · 쿠폰): 염료 단추 · 스위치 · 밀대 · 글 쓰는 칸 · 삽화가 있는 머리 띠. 용사 · 무기 · 타워 책과 같은 물감을 쓴다 (docs/DESIGN.md 「설정 책」).
## 전투의 일시정지 창은 책이 아니므로 option_skin.gd 를 그대로 쓴다. 그림표(Opt.MARKS)는 둘이 함께 쓴다
extends RefCounted

const Kit := preload("res://game/app/guide/book/guide_kit.gd")
const Opt := preload("res://game/ui/option_skin.gd")
const Album := Kit.Album
const Print := Kit.Print
const ON := preload("res://art/ui/settings/switch_on.png")
const OFF := preload("res://art/ui/settings/switch_off.png")
const KNOB := preload("res://art/ui/settings/knob.png")
const FIELD := 54.0
const ROW := 57.0
## 스위치의 길 · 손잡이
const TRACK := Vector2(92, 40)
const BEAD := 46.0
## 소리 줄의 이름 칸 (넷의 밀대가 같은 자리에서 시작한다)
const LEVEL_NAME := 122.0
## 머리 띠의 높이 (가로)
const BAND := 226.0
## 삽화: 종이에 스미는 폭 · 물이 번지는 폭
const SOAK := 17.0
const STRAY := 22.0
const SHADED := Color(0.86, 0.80, 0.74)

enum Tone { NAVY, QUIET, DANGER }


## 양 끝이 둥근 길. 가운데만 늘인다
class Rail:
	static func lay(c: Control, tex: Texture2D, rect: Rect2, tone := Color.WHITE) -> void:
		var tall := tex.get_height()
		Album.piece(c, tex, rect, Vector2(tall * 0.5, tall * 0.5 - 1.0), rect.size.y / tall, tone)


## 염료 단추. 글(text)과 색(tone)을 언제든 바꿀 수 있다
class Press extends Button:
	var tone := Tone.QUIET:
		set(value):
			tone = value
			queue_redraw()
	var px := 21

	func _init(caption: String, height: float, look: Tone) -> void:
		text = caption
		tone = look
		clip_text = true
		px = clampi(roundi(height * 0.40), 18, 26)
		custom_minimum_size.y = height
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		set_meta(ClickFx.KEEP_SCALE, true)
		ClickFx.sounds(self, "page_pick")
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
			add_theme_color_override("font_color" if state == "normal" else "font_%s_color" % state, Color.TRANSPARENT)
		add_theme_color_override("font_outline_color", Color.TRANSPARENT)
		add_theme_color_override("font_shadow_color", Color.TRANSPARENT)

	func _draw() -> void:
		var dyed := tone != Tone.QUIET and not disabled
		var tex: Texture2D = Album.SEPIA if not dyed else Album.NAVY if tone == Tone.NAVY else Album.CRIMSON
		var box := Rect2(Vector2.ZERO, size)
		if disabled:
			Album.piece(self, tex, box, Vector2(150, 62), size.y / tex.get_height(), Color(1, 1, 1, 0.5))
		else:
			Album.bar(self, tex, box, button_pressed, is_hovered())
		var pad := size.y * 0.62
		Print.say(self, text, Rect2(pad, 0, size.x - pad * 2.0, size.y), px, Color(Kit.FAINT, 0.7) if disabled else Kit.BRIGHT if dyed else Kit.INK)


static func press(caption: String, tone := Tone.QUIET, height := FIELD, width := 0.0) -> Press:
	var b := Press.new(caption, height, tone)
	if width > 0.0:
		b.custom_minimum_size.x = width
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## 하나만 고르는 칸 (화면 프레임 · 언어). 고른 것 = 남색 물감
static func pick(caption: String, on: bool, height := FIELD, px := 21) -> Button:
	var b := Print.tab(caption, px, "page_pick")
	b.text = caption
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_hover_pressed_color", "font_outline_color"]:
		b.add_theme_color_override(key, Color.TRANSPARENT)
	b.clip_text = true
	b.custom_minimum_size.y = height
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Print.press(b, on)
	return b


## 작은 제목과 그 아래 줄들
static func group(parent: Control, key: String) -> VBoxContainer:
	var column := Kit.column(0, parent)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(Kit.head(T.t(key), 23))
	column.add_child(Kit.space(4))
	return column


## 설정 한 줄: 그림표 · 이름 · 오른쪽 끝의 조작부. 줄 아래에 가는 잉크 줄
static func row(parent: Control, key: String, mark: int) -> HBoxContainer:
	var line := Kit.row(12, parent)
	line.custom_minimum_size.y = ROW
	line.draw.connect(func() -> void:
		var y := line.size.y - 1.0
		line.draw_polyline_colors(PackedVector2Array([Vector2(4, y), Vector2(line.size.x - 4.0, y)]), PackedColorArray([Color(Kit.FAINT, 0.34), Color(Kit.FAINT, 0.08)]), 1.2, true))
	line.add_child(Kit.picture(Opt.MARKS[mark], 42))
	var words := Kit.text(T.t("settings." + key), 22)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.max_lines_visible = 2
	words.add_theme_constant_override("line_spacing", -3)
	line.add_child(words)
	return line


static func toggle(parent: Control, key: String, mark: int) -> ToggleSwitch:
	return add_switch(row(parent, key, mark), key)


static func add_switch(line: HBoxContainer, key: String) -> ToggleSwitch:
	var control := ToggleSwitch.create(Profile.dev_mode() if key == "dev_mode" else bool(Profile.setting(key)))
	dress_switch(control)
	control.accessibility_name = T.t("settings." + key.trim_suffix("_on"))
	control.toggled.connect(func(on: bool) -> void:
		Profile.set_setting(key, on)
		if key == "vibration":
			Buzz.mark("on")
		Sfx.play("page_pick"))
	line.add_child(control)
	return control


static func dress_switch(control: ToggleSwitch) -> void:
	control.ornament = _paint_switch
	control.focus_mode = Control.FOCUS_ALL
	control.custom_minimum_size = Vector2(TRACK.x + 8.0, 54)
	control.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## 꺼짐 = 잉크 선의 빈 길, 켜짐 = 남색 물감이 채운 길. 손잡이는 책 모서리의 보석과 같은 금테 구슬
static func _paint_switch(c: ToggleSwitch, _center: Vector2, amount: float) -> void:
	var track := Rect2((c.size - TRACK) * 0.5, TRACK)
	Rail.lay(c, OFF, track)
	if amount > 0.0:
		Rail.lay(c, ON, track, Color(1, 1, 1, amount))
	if c.has_focus():
		c.draw_style_box(UiTheme.box(Color.TRANSPARENT, Color("c98a1d"), 2, 0, 24), track.grow(3.0))
	var from := track.position.x + BEAD * 0.5 - 4.0
	var at := Vector2(lerpf(from, track.end.x - BEAD * 0.5 + 4.0, amount), track.get_center().y)
	var tick := Vector2(track.position.x + 25.0, at.y)
	c.draw_polyline(PackedVector2Array([tick + Vector2(-8, 0), tick + Vector2(-2, 6), tick + Vector2(8, -6)]), Color(Kit.BRIGHT, amount), 3.6, true)
	c.draw_texture_rect(KNOB, Rect2(at - Vector2.ONE * BEAD * 0.5, Vector2.ONE * BEAD), false, SHADED.lerp(Color.WHITE, amount))


## 소리 크기 밀대 (key = SoundMix.LEVELS 의 이름)
class Volume extends HSlider:
	const RAIL := 20.0
	const HOLD := 46.0
	var dragging := false
	var readout: Label
	var key := "volume"

	func _init(label: Label, level_key: String) -> void:
		readout = label
		key = level_key
		accessibility_name = T.t("settings." + key)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		max_value = 1.0
		step = 0.05
		value = float(Profile.setting(key))
		custom_minimum_size = Vector2(90, 54)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_stretch_ratio = 1.5
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		scrollable = false
		var empty := GradientTexture2D.new()
		empty.width = int(HOLD)
		empty.height = int(HOLD)
		empty.gradient = Gradient.new()
		empty.gradient.colors = PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT])
		for part: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
			add_theme_icon_override(part, empty)
		for part: String in ["slider", "grabber_area", "grabber_area_highlight", "focus"]:
			add_theme_stylebox_override(part, StyleBoxEmpty.new())
		_read(value)
		drag_started.connect(func() -> void: dragging = true)
		value_changed.connect(_adjust)
		drag_ended.connect(_save)

	func _read(level: float) -> void:
		readout.text = "%d%%" % roundi(level * 100.0)

	func _adjust(level: float) -> void:
		_read(level)
		if not dragging:
			Profile.set_setting(key, level)
		queue_redraw()

	func _save(adjusted: bool) -> void:
		dragging = false
		if adjusted:
			Profile.set_setting(key, value)
			Sfx.play("page_pick")

	func _draw() -> void:
		var mid := size.y * 0.5
		var x := HOLD * 0.5 + (size.x - HOLD) * ratio
		var rail := Rect2(4, mid - RAIL * 0.5, size.x - 8, RAIL)
		Rail.lay(self, OFF, rail)
		if x - 4.0 > RAIL:
			Rail.lay(self, ON, Rect2(4, mid - RAIL * 0.5, x - 4.0, RAIL))
		for i: int in range(1, 10):
			var tick := HOLD * 0.5 + (size.x - HOLD) * i * 0.1
			draw_line(Vector2(tick, mid - 3), Vector2(tick, mid + 3), Color(Kit.BRIGHT, 0.45) if tick < x else Color(Kit.FAINT, 0.55), 1.5, true)
		var d := HOLD * (1.1 if dragging else 1.0)
		if has_focus():
			draw_arc(Vector2(x, mid), d * 0.5 + 3.0, 0.0, TAU, 40, Color("c98a1d"), 2.0, true)
		draw_texture_rect(KNOB, Rect2(Vector2(x, mid) - Vector2.ONE * d * 0.5, Vector2.ONE * d), false)


## 소리 한 갈래: 밀대와 켜고 끄기. 꺼도 크기는 남고, 꺼진 채로 밀면 다시 켜진다
static func level(parent: Control, key: String, mark: int) -> Volume:
	var line := row(parent, key, mark)
	var words: Label = line.get_child(1)
	words.custom_minimum_size.x = LEVEL_NAME
	words.size_flags_horizontal = Control.SIZE_FILL
	ShopSkin.fit(words, 22, 15)
	var percent := Kit.line("", 21, Kit.RED)
	percent.custom_minimum_size.x = 56
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := Volume.new(percent, key)
	line.add_child(slider)
	line.add_child(percent)
	var control := add_switch(line, key + "_on")
	var dim := func(on: bool) -> void:
		for part: Control in [slider, percent]:
			part.modulate.a = 1.0 if on else 0.42
	control.toggled.connect(dim)
	slider.value_changed.connect(func(_level: float) -> void:
		if not control.on:
			control.set_on(true)
			Profile.set_setting(key + "_on", true)
			dim.call(true))
	dim.call(control.on)
	return slider


## 종이에 글을 적는 칸
static func input(edit: LineEdit) -> void:
	edit.custom_minimum_size.y = FIELD
	edit.add_theme_font_size_override("font_size", 24)
	edit.add_theme_constant_override("outline_size", 0)
	var inks := { "font_color": Kit.INK, "font_placeholder_color": Color(Kit.FAINT, 0.75), "font_uneditable_color": Kit.FAINT, "caret_color": Kit.RED,
			"selection_color": Color("e9a52a66"), "clear_button_color": Kit.FAINT, "clear_button_color_pressed": Kit.RED }
	for key: String in inks:
		edit.add_theme_color_override(key, inks[key])
	edit.add_theme_stylebox_override("normal", UiTheme.box(Color("fffaeb99"), Color(Kit.FAINT, 0.75), 2, 12, 8))
	edit.add_theme_stylebox_override("read_only", UiTheme.box(Color("e8d3a866"), Color(Kit.FAINT, 0.45), 2, 12, 8))
	edit.add_theme_stylebox_override("focus", UiTheme.box(Color.TRANSPARENT, Color("c98a1d"), 3, 12, 8))


## 종이에 인쇄한 삽화: 가장자리가 물감처럼 스민다
static func plate(tex: Texture2D) -> TextureRect:
	var art := TextureRect.new()
	art.texture = tex
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := Album.ink_plate(SOAK, STRAY)
	art.material = paint
	art.resized.connect(func() -> void: paint.set_shader_parameter("extent", art.size))
	return art


## 장마다 맨 위의 띠: 가로 = 왼쪽에 글과 단추 (돌려주는 칸에 넣는다), 오른쪽에 삽화. 세로 = 삽화 아래에 글. 네 장의 높이가 같아 장을 넘겨도 아래 줄이 움직이지 않는다
static func band(parent: Control, tex: Texture2D) -> VBoxContainer:
	var line := BoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	var words := Kit.column(6, line)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var art := plate(tex)
	line.add_child(art)
	words.set_meta("band", line)
	words.set_meta("art", art)
	return words


## 띠 안의 제목 · 설명과 단추 하나: 가로 = 위아래로, 세로 = 나란히
static func lead(words: VBoxContainer, title: String, note: String, act: Control) -> Label:
	var box := BoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(box)
	words.set_meta("lead", box)
	words.set_meta("act", act)
	var lines := Kit.column(4, box)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_child(Kit.line(title, 35, Kit.RED))
	var small := Kit.text(note, 19, Kit.FAINT)
	lines.add_child(small)
	act.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(act)
	return small


static func fit_band(words: Control, wide: bool) -> void:
	var line: BoxContainer = words.get_meta("band")
	var art: Control = words.get_meta("art")
	line.vertical = not wide
	line.add_theme_constant_override("separation", 26 if wide else 8)
	line.move_child(art, 1 if wide else 0)
	line.custom_minimum_size.y = BAND if wide else 0.0
	art.custom_minimum_size = Vector2(532, 0) if wide else Vector2(0, 222)
	words.custom_minimum_size.y = 0.0 if wide else 96.0
	if words.has_meta("lead"):
		var box: BoxContainer = words.get_meta("lead")
		box.vertical = wide
		box.add_theme_constant_override("separation", 14)
