## 출전 위의 고정된 한 장. 정보 탭만 바뀌고 지도와 출전 단추 자리는 유지한다.
extends Control

signal selected(index: int)

enum Page { STAGE, PLOT, HERO }

const Trim := preload("res://game/ui/side_trim.gd")
const Paint := preload("res://game/app/pages/summon_skin.gd")
const GOLD := Color("ffcf74")
const BRASS := Color("af7230")
const NIGHT := Color("0a1026")
const CREAM := Color("fff3cf")
const COIN := preload("res://art/ui/icons/coin.png")
const TAB_ART := preload("res://art/ui/icons/story_tabs.svg")
const PORTRAIT_ZOOM := {"archivist": 2.05, "bellkeeper": 1.48, "pyromancer": 1.12, "assassin": 1.14}

var code := UiTheme.label("", 21, GOLD)
var title := UiTheme.label("", 32, CREAM)
var text_box := Control.new()
var body := UiTheme.label("", 22, Color("e7edff"))
var synopsis := ""
var note := UiTheme.label("", 20, GOLD)
var foe := TextureRect.new()
var foe_name := UiTheme.label("", 20, CREAM)
var stars := StarRow.new(0, 29)
var tabs: Array[Button] = []
var section := Page.STAGE
var _landscape: Texture2D
var _focus := Vector2(0.5, 0.5)
var _portrait_zoom := 1.24
var _open := false
var _pips := 0
var _steps := 5
var _prize: Texture2D
var _left := 0.0
var _top := 0.0
var _compact := false
var _danger := UiTheme.label("", 16, Color("e4d8c4"))
var _fade: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size_flags_vertical = Control.SIZE_SHRINK_END
	foe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foe.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	foe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foe)
	for label: Label in [code, title, note, foe_name, _danger]:
		label.clip_text = true
		label.add_theme_constant_override("outline_size", 3)
		add_child(label)
	for label: Label in [title, body, note]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_danger.text = T.t("story.danger")
	text_box.clip_contents = true
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text_box)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing", 2)
	body.add_theme_constant_override("outline_size", 2)
	text_box.add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stars)
	for word: String in [T.t("story.stage"), T.t("story.plot"), T.t("story.hero_tab")]:
		var tab := Button.new()
		var i := tabs.size()
		tab.accessibility_name = word
		tab.toggle_mode = true
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.set_meta(ClickFx.KEEP_SCALE, true)
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			tab.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		tab.draw.connect(_draw_tab.bind(tab, i))
		tab.pressed.connect(_select.bind(i))
		tabs.append(tab)
		add_child(tab)
	resized.connect(arrange)


func _select(i: int) -> void:
	if section == i:
		tabs[i].set_pressed_no_signal(true)
		tabs[i].queue_redraw()
		return
	if _open:
		selected.emit(i)
		if _fade != null:
			_fade.kill()
		_fade = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		for part: Control in [code, title, text_box, foe, foe_name, _danger, note, stars]:
			_fade.tween_property(part, "modulate:a", 1.0, 0.14).from(0.32)


func portrait_focus(id: String) -> Vector2:
	_portrait_zoom = float(PORTRAIT_ZOOM.get(id, 1.24))
	return Paint.eyes(id)


func display(which: Page, unlocked: bool, art: Texture2D, focus: Vector2, filled: int, steps: int, reward: Texture2D) -> void:
	section = which
	_open = unlocked
	_landscape = art
	_focus = focus
	_pips = filled
	_steps = steps
	_prize = reward
	for i: int in tabs.size():
		tabs[i].visible = unlocked
		tabs[i].set_pressed_no_signal(i == which)
		tabs[i].queue_redraw()
	for widget: Control in [foe, foe_name, _danger, stars]:
		widget.visible = which == Page.STAGE
	note.visible = not note.text.is_empty()
	arrange()


func arrange() -> void:
	if size.x < 360 or size.y < 120:
		return
	_compact = size.y < 218
	var tab_h := 48.0 if _compact else 57.0
	var tab_w := (size.x - 16) / tabs.size()
	for i: int in tabs.size():
		_place(tabs[i], 8 + i * tab_w, 7, tab_w, tab_h)
	_top = 8 + tab_h if _open else 11.0
	var h := size.y - _top - 10
	_left = 168 if _compact else 184
	if section == Page.PLOT:
		_left = 25 if _compact else 148
	elif section == Page.HERO:
		_left = 176 if _compact else 208
	var right := size.x - 24
	var w := right - _left
	var head := 34.0 if _compact else 49.0
	var foot := (31.0 if _compact else 45.0) if note.visible else 4.0
	var y := _top + (1.0 if _compact else 7.0)
	var chip_w := clampf(code.get_theme_font("font").get_string_size(code.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 24, 68, w * 0.47)
	var room := stars.custom_minimum_size.x + 12 if stars.visible else 0.0
	if _compact and section == Page.PLOT and note.visible:
		foot = 1.0
		room = 212
	_place(code, _left, y, chip_w, head)
	_place(title, _left + chip_w + 12, y, w - chip_w - room - 12, head)
	_place(stars, right - stars.custom_minimum_size.x, y, stars.custom_minimum_size.x, head)
	var top := y + head + (1.0 if _compact else 5.0)
	var end := size.y - 12 - foot
	_place(text_box, _left, top, w, maxf(1, end - top))
	var symbol := 0.0 if _prize == null else (31.0 if _compact else 39.0)
	_place(note, _left + symbol, end + 1, w - symbol, foot)
	if _compact and section == Page.PLOT and note.visible:
		_place(note, right - room + symbol + 8, y, room - symbol - 8, head)
	if section != Page.STAGE:
		queue_redraw()
		return
	var span := _left - 16
	var info_h := 45.0 if _compact else 58.0
	_place(foe, 12, _top + 1, span - 4, h - info_h)
	_place(foe_name, 10, _top + h - info_h, span, info_h * 0.52)
	_place(_danger, 12, _top + h - info_h * 0.48, span * 0.39, info_h * 0.46)
	queue_redraw()


## 두 줄일 때 문장 끝을 우선하고, 그다음으로 두 줄의 길이가 비슷한 어절 경계를 고른다.
func balance_lines() -> void:
	var split_quote := section == Page.HERO and not _compact and body.get_line_count() == 1
	if (body.get_line_count() != 2 and not split_quote) or not synopsis.contains(" ") or synopsis.contains("\n"):
		return
	if split_quote and 2 * body.get_line_height() + body.get_theme_constant("line_spacing") > text_box.size.y:
		return
	var font := body.get_theme_font("font")
	var px := body.get_theme_font_size("font_size")
	var best := INF
	var split := -1
	for i: int in synopsis.length():
		if i < 1 or synopsis[i] != " ":
			continue
		if split_quote and synopsis[i - 1] not in [".", "!", "?"]:
			continue
		var a := font.get_string_size(synopsis.left(i), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if a > text_box.size.x:
			break
		var b := font.get_string_size(synopsis.substr(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if b > text_box.size.x:
			continue
		var score := absf(a - b)
		if synopsis[i - 1] in [".", "!", "?"]:
			score -= text_box.size.x * 0.5
		if score < best:
			split = i
			best = score
	if split > 0:
		body.text = synopsis.left(split) + "\n" + synopsis.substr(split + 1)
		if body.get_line_count() != 2:
			body.text = synopsis


func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.position = Vector2(x, y).round()
	c.size = Vector2(w, h).round()


func _draw_tab(tab: Button, i: int) -> void:
	if tab.size.x < 50:
		return
	var active := section == i
	var pressed := tab.is_pressed() != active or (tab.is_hovered() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	var area := Rect2(Vector2.ONE * 2, tab.size - Vector2.ONE * 4)
	var point := area.get_center() + Vector2.DOWN * (2 if pressed else 0)
	if active or tab.is_hovered() or tab.has_focus():
		var a := Color("3c6ba0") if active else Color("2d416a")
		Trim.band(tab, area, 10, a.darkened(0.28 if pressed else 0.0), Color("142342"))
	if active:
		var rail := Rect2(9, area.end.y - 1, area.size.x - 14, 2.5)
		tab.draw_line(Vector2(12, 3), Vector2(area.end.x - 10, 3), Color("a0d5ff9a"), 1.5, true)
		Trim.band(tab, rail, 1, CREAM, BRASS)
		Trim._halo(tab, point.x, rail.get_center().y, rail.size.x * 0.97, 9, Color("ffbb43a0"))
		Trim.stone(tab, rail.get_center(), Vector2(9, 6), GOLD)
		Trim.stone(tab, rail.get_center(), Vector2(5, 4), Color("57e3ff"))
	if tab.has_focus() and not active:
		tab.draw_line(Vector2(12, area.end.y - 2), area.end - Vector2(12, 2), CREAM, 2.0, true)
	var text := tab.accessibility_name
	var font := tab.get_theme_font("font")
	var px := 23 if active else 21
	var icon := 38.0 if _compact else 44.0
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while w + icon > area.size.x - 22 and px > 14:
		px -= 1
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var left := point.x - (w + icon + 7) * 0.5
	var r := Rect2(left, point.y - icon * 0.5, icon, icon)
	tab.draw_texture_rect_region(TAB_ART, r, _mark(i), Color.WHITE if active else Color("c2cde4"))
	var baseline := Vector2(left + icon + 7, point.y + px * 0.35).round()
	tab.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, NIGHT)
	tab.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, CREAM if active else Color("cbd7ed"))


func _mark(i: int) -> Rect2:
	var edge := TAB_ART.get_height()
	return Rect2(edge * i, 0, edge, edge)


func _draw() -> void:
	if size.x < 360 or _top == 0:
		return
	var outer := Rect2(Vector2.ZERO, size)
	Trim.band(self, outer, 20, NIGHT, Color("07071b"))
	Trim.band(self, outer.grow(-2), 18, Color("ffebad"), BRASS)
	Trim.band(self, outer.grow(-5), 16, Color("713711"), Color("fac063"))
	Trim.band(self, outer.grow(-7), 14, Color("192949"), Color("080e22"))
	var inside := Rect2(10, _top, size.x - 20, size.y - _top - 13)
	if _landscape != null:
		_paint_scene(inside)
	var seal := minf(inside.size.y * 0.95, 172)
	var pos := Vector2(inside.end.x - seal - 9, inside.get_center().y - seal * 0.5)
	draw_texture_rect_region(TAB_ART, Rect2(pos, Vector2.ONE * seal), _mark(section), Color("8dbfff14"))
	if _open:
		draw_line(Vector2(9, _top), Vector2(size.x - 9, _top), Color("a87842"), 1.6, true)
		for i: int in [1, 2]:
			var x := tabs[i].position.x
			draw_line(Vector2(x, 15), Vector2(x, _top - 8), Color("987449"), 1.4, true)
	if section == Page.STAGE:
		_enemy(inside)
	var badge := 26.0 if _compact else 32.0
	var pill := Rect2(code.position + Vector2(0, 0.5 * (code.size.y - badge)), Vector2(code.size.x, badge))
	Trim.band(self, pill, 8, Color("ffd482"), BRASS)
	Trim.band(self, pill.grow(-1.6), 7, Color("2b3650"), Color("12152b"))
	if section == Page.HERO and note.visible:
		var band := Rect2(note.position - Vector2(9, 0), note.size + Vector2(8, 0))
		Paint.vignette(self, band, Color("3461a065"), Color("18263f00"), true)
		draw_line(band.position, band.position + Vector2(0, band.size.y), Color("f4c972cc"), 1.4, true)
		Trim.stone(self, Vector2(band.position.x, band.get_center().y), Vector2(5, 7), GOLD)
	elif note.visible and not (_compact and section == Page.PLOT):
		var p := Vector2(_left, note.position.y - 2)
		draw_line(p, Vector2(size.x - 28, p.y), Color("c7a26879"), 1.25, true)
		Trim.stone(self, p, Vector2(4, 4), GOLD)
	if note.visible and _prize != null:
		var side := 26.0 if _compact else 34.0
		draw_texture_rect(_prize, Rect2(note.position.x - side - 5, note.get_rect().get_center().y - side * 0.5, side, side), false)
	for side: int in [-1, 1]:
		var at := Vector2(size.x * 0.5 + side * (size.x * 0.5 - 12), size.y - 13)
		Trim.stone(self, at, Vector2(9, 10), GOLD)
		Trim.stone(self, at, Vector2(6, 7), Color("23caff"))


func _paint_scene(area: Rect2) -> void:
	var full := _landscape.get_size()
	var hero := section == Page.HERO
	var w := _left + (36 if hero else 76)
	var rect := Rect2(area.position, Vector2(w, area.size.y))
	var zoom := _portrait_zoom if hero else (1.55 if section == Page.PLOT else 2.65)
	var crop := rect.size * minf(full.x / w, full.y / rect.size.y) / zoom
	var anchor := Vector2(0.43, 0.41) if hero else Vector2(0.32, 0.47)
	var src := (_focus * full - crop * anchor).clamp(Vector2.ZERO, full - crop)
	var tint := Color.WHITE if hero else Color("9ab4da")
	draw_texture_rect_region(_landscape, rect, Rect2(src, crop), tint)
	var clear_ink := Color(NIGHT, 0.0 if hero else (0.16 if section == Page.PLOT else 0.34))
	var fade_start := rect.position.x + maxf(0, _left - (70 if hero else 83))
	var fade_end := minf(rect.end.x, _left + 54)
	draw_rect(Rect2(rect.position, Vector2(fade_start - rect.position.x, area.size.y)), clear_ink)
	Paint.vignette(self, Rect2(fade_start, area.position.y, fade_end - fade_start, area.size.y), clear_ink, NIGHT, true)
	Paint.vignette(self, Rect2(fade_end, area.position.y, area.end.x - fade_end, area.size.y), NIGHT, Color("142445"), true)
	Paint.vignette(self, Rect2(10, area.end.y - 46, size.x - 20, 46), Color(NIGHT, 0), Color(NIGHT, 0.8))


func _enemy(area: Rect2) -> void:
	var pos := foe.get_rect().get_center()
	var radius := minf(foe.size.y * 0.47, 74)
	Trim._halo(self, pos.x, pos.y, radius * 3.4, radius * 2.9, Color("6187c3bb"))
	draw_arc(pos, radius, 0, TAU, 56, Color("ffdc86bd"), 1.5, true)
	Trim._halo(self, pos.x, pos.y + radius * 0.83, radius * 2.4, 21, Color("04061ff2"))
	Paint.vignette(self, Rect2(10, foe_name.position.y - 9, _left - 12, area.end.y - foe_name.position.y + 9), Color(NIGHT, 0.28), NIGHT)
	var start := _danger.position.x + _danger.size.x + 5
	var gap := (_left - start - 10) / _steps
	for i: int in _steps:
		var p := Vector2(start + gap * (i + 0.5), _danger.get_rect().get_center().y)
		var radius_xy := Vector2(minf(8, gap * 0.46), 9)
		if i < _pips:
			Trim.stone(self, p, radius_xy, Color("ff594f"))
		else:
			_diamond(p, radius_xy, Color("8895ad"))
			_diamond(p, radius_xy - Vector2(1.6, 2.0), NIGHT)


func _diamond(p: Vector2, r: Vector2, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p - Vector2(0, r.y), p + Vector2(r.x, 0), p + Vector2(0, r.y), p - Vector2(r.x, 0)]), tint)
