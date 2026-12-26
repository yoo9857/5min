## 출전 위의 고정된 한 장. 정보 탭만 바뀌고 지도와 출전 단추 자리는 유지한다.
## 세로 화면 = 왼쪽 그림 + 오른쪽 글. 가로 화면(tall) = 위에 넓은 장면(적이 그 자리에 서 있다), 아래에 글.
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
## 가로 화면 카드의 위협 칸 간격
const PIP := 22.0
## 가로 화면의 적 소개 판: 줄 높이 · 안쪽 여백 · 앞말 글자 크기 · 앞말과 값 사이 · 판이 쓰는 너비의 몫
const ROW := 32.0
const PLATE_PAD := 12.0
const WORD_FONT := 18
const WORD_GAP := 12.0
const PLATE_SHARE := 0.47
## 이기는 조건 한 줄의 높이
const GOAL_ROW := 28.0
## 세로 화면 소개 줄의 높이
const LOW_ROW := 28.0
## 가장 큰 몬스터(반지름)와 견줘 작을수록 작게. 실제 비율 그대로면 박쥐가 점이 되므로 눌러 준다
const GIANT := 1.5
const SQUASH := 0.28
## 나는 몬스터가 땅에서 뜨는 높이 (제 키의 몫)
const HOVER := 0.16
## 숨쉬기: 한 번에 걸리는 초 · 부푸는 몫. 나는 몬스터는 그만큼 위아래로 떠다닌다
const BREATH_SEC := 2.6
const BREATH := 0.028
const DRIFT := 5.0
## 문장을 끝내는 전각 부호: 。 ！ ？
const STOPS: Array[int] = [0x3002, 0xFF01, 0xFF1F]
const PORTRAIT_ZOOM := {"archivist": 2.05, "bellkeeper": 1.48, "pyromancer": 1.12, "assassin": 1.14}

var code := UiTheme.label("", 21, GOLD)
var title := UiTheme.label("", 32, CREAM)
var text_box := Control.new()
var body := UiTheme.label("", 22, Color("e7edff"))
var synopsis := ""
var note := UiTheme.label("", 20, GOLD)
## 가로 화면에서 따로 보이는 이기는 조건 (보스까지 잡아야 하는 판)
var goal := UiTheme.label("", 19, Color("ffb8a4"))
var foe := TextureRect.new()
var foe_name := UiTheme.label("", 20, CREAM)
## 그 몬스터의 몸집(반지름) · 나는가
var girth := GIANT
var flying := false
## 그 판의 얼굴 몬스터가 약한 속성
var weak := WeakRow.new(28.0)
var stars := StarRow.new(0, 29)
var tabs: Array[Button] = []
var section := Page.STAGE
var tall := false:
	set(value):
		tall = value
		body.vertical_alignment = VERTICAL_ALIGNMENT_TOP if tall else VERTICAL_ALIGNMENT_CENTER
		foe_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if tall else HORIZONTAL_ALIGNMENT_CENTER
		foe.scale = Vector2.ONE
		foe.pivot_offset = Vector2.ZERO
		weak.named = tall
		_danger.add_theme_font_size_override("font_size", WORD_FONT if tall else 16)
		_danger.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if tall else HORIZONTAL_ALIGNMENT_CENTER
		body.offset_right = 0
		arrange()
var _scene := Rect2()
var _plate := Rect2()
var _ground := 0.0
## 장면에 보이는 몬스터의 몸 (그림의 빈 가장자리를 뺀 자리)
var _body := Rect2()
var _age := 0.0
## 그림에서 빈 가장자리를 뺀 자리 { 그림: Rect2 }
var _inks: Dictionary = {}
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
	add_child(weak)
	for label: Label in [code, title, note, goal, foe_name, _danger]:
		label.clip_text = true
		label.add_theme_constant_override("outline_size", 3)
		add_child(label)
	for label: Label in [title, body, note, goal]:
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
		for part: Control in [code, title, text_box, foe, foe_name, weak, _danger, note, stars]:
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
	for widget: Control in [foe, foe_name, weak, _danger, stars]:
		widget.visible = which == Page.STAGE
	note.visible = not note.text.is_empty()
	goal.visible = tall and which == Page.STAGE and not goal.text.is_empty()
	arrange()


func arrange() -> void:
	if size.x < 360 or size.y < 120:
		return
	_compact = size.y < 218
	var tab_h := 48.0 if _compact else (52.0 if tall else 57.0)
	var tab_w := (size.x - 16) / tabs.size()
	for i: int in tabs.size():
		_place(tabs[i], 8 + i * tab_w, 7, tab_w, tab_h)
	_top = 8 + tab_h if _open else 11.0
	if tall:
		_stack()
		return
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
	if not _compact:
		_label_foe(span)
		queue_redraw()
		return
	weak.column(0.0, WeakRow.FONT)
	_danger.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var info_h := 45.0
	_place(foe, 12, _top + 1, span - 4, h - info_h)
	_place(foe_name, 10, _top + h - info_h, span, info_h * 0.52)
	_place(weak, 14, _top + 3, span - 8, 30)
	_place(_danger, 12, _top + h - info_h * 0.48, span * 0.39, info_h * 0.46)
	queue_redraw()


## 세로 화면의 그림 칸: 몬스터 아래에 이름 · 위협 · 약점 세 줄. 앞말은 같은 칸, 값은 같은 자리에서 시작한다 (약점이 얼굴을 가리지 않는다)
func _label_foe(span: float) -> void:
	var font := _danger.get_theme_font("font")
	var word := 0.0
	for text: String in [_danger.text, T.t("element.weak")]:
		word = maxf(word, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
	word = minf(ceilf(word) + 8.0, span * 0.42)
	_danger.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	weak.column(word - weak.get_theme_constant("separation"), 16)
	var foot := size.y - 12.0
	_place(weak, 20, foot - LOW_ROW, span - 12, LOW_ROW)
	_place(_danger, 20, foot - LOW_ROW * 2.0, word, LOW_ROW)
	_place(foe_name, 10, foot - LOW_ROW * 3.0 - 2.0, span, LOW_ROW + 2.0)
	_place(foe, 12, _top + 3, span - 4, foe_name.position.y - _top - 4)


## 가로 화면: 장면을 크게 (왼쪽 위 = 적 소개 판(이름 · 위협 · 약점), 오른쪽 = 땅에 선 적, 아래 = 스테이지 이름), 글은 그 아래에, 맨 아래 줄에 보상과 별. 카드가 더 높으면 글 칸도 같이 넓어진다. 탭을 바꿔도 자리가 그대로다
func _stack() -> void:
	var inside := size.y - _top - 13
	var words := (156 if goal.visible else 138) + maxf(0, inside - 390) * 0.42
	_scene = Rect2(10, _top, size.x - 20, roundf(clampf(inside - words, inside * 0.42, inside * 0.68)))
	_left = 28
	var w := size.x - _left * 2
	var y := _scene.end.y - 48
	var chip_w := clampf(code.get_theme_font("font").get_string_size(code.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 24, 68, w * 0.47)
	_place(code, _left, y, chip_w, 44)
	_place(title, _left + chip_w + 12, y, w - chip_w - 12, 44)
	var foot := 45.0 if note.visible else 4.0
	var end := size.y - 14 - foot
	var need := GOAL_ROW if goal.visible else 0.0
	_place(text_box, _left, _scene.end.y + 8, w, maxf(1, end - 6 - _scene.end.y - 8 - need))
	_place(goal, _left + 18, end - 4 - need, w - 18, GOAL_ROW)
	var symbol := 0.0 if _prize == null else 39.0
	var medals := stars.custom_minimum_size.x
	_place(note, _left + symbol, end + 1, w - symbol - (medals + 14 if stars.visible else 0.0), foot)
	_place(stars, size.x - 26 - medals, end + 1, medals, foot)
	_introduce(w)
	_ground = y + 6
	_stand(Rect2(_plate.end.x + 4, _top + 10, _scene.end.x - _plate.end.x - 12, _ground - _top - 10))
	queue_redraw()


## 적 소개 판: 세 줄이 같은 높이, 앞말은 같은 칸 · 같은 크기, 값(위협 칸 · 약점 메달)은 같은 자리에서 시작한다
func _introduce(w: float) -> void:
	var font := _danger.get_theme_font("font")
	var word := 0.0
	for text: String in [_danger.text, T.t("element.weak")]:
		word = maxf(word, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_FONT).x)
	word = ceilf(word) + WORD_GAP
	weak.column(word - weak.get_theme_constant("separation"), WORD_FONT)
	var wide := maxf(w * PLATE_SHARE, maxf(word + PIP * _steps, weak.get_combined_minimum_size().x) + PLATE_PAD * 2.0)
	var rows := 3 if weak.get_child_count() > 0 else 2
	_plate = Rect2(_scene.position + Vector2(8, 8), Vector2(wide, ROW * rows + PLATE_PAD))
	var x := _plate.position.x + PLATE_PAD
	var y := _plate.position.y + PLATE_PAD * 0.5
	_place(foe_name, x, y, wide - PLATE_PAD * 2.0, ROW)
	_place(_danger, x, y + ROW, word, ROW)
	_place(weak, x, y + ROW * 2.0, wide - PLATE_PAD * 2.0, ROW)


## 적을 room 의 바닥에 세운다. 그림마다 빈 가장자리와 모양이 달라 칸에 꽉 채우면 슬라임이 골렘보다 커진다
## → 보이는 넓이를 몸집에 맞추고 발끝을 같은 땅에 둔다
func _stand(room: Rect2) -> void:
	if foe.texture == null or room.size.x < 1.0 or room.size.y < 1.0:
		return
	var ink := _ink(foe.texture).size
	var body_px := room.size.y * pow(clampf(girth / GIANT, 0.05, 1.0), SQUASH)
	var by := minf(body_px / sqrt(ink.x * ink.y), minf(room.size.x / ink.x, room.size.y / (ink.y * (1.0 + HOVER) if flying else ink.y)))
	var px := ink * by
	_body = Rect2(room.get_center().x - px.x * 0.5, room.end.y - px.y * (1.0 + HOVER if flying else 1.0), px.x, px.y)
	var full := foe.texture.get_size() * by
	_place(foe, _body.position.x - _ink(foe.texture).position.x * by, _body.position.y - _ink(foe.texture).position.y * by, full.x, full.y)
	foe.pivot_offset = Vector2(_body.get_center().x, _body.end.y) - foe.position


## 가로 화면의 적은 숨을 쉰다: 발끝을 붙인 채 부풀고, 나는 적은 떠다닌다 (적 그림만 움직이고 카드는 다시 그리지 않는다)
func _process(delta: float) -> void:
	if not tall or section != Page.STAGE or foe.texture == null or not is_visible_in_tree():
		return
	_age = fmod(_age + delta, BREATH_SEC)
	var beat := sin(_age / BREATH_SEC * TAU)
	if flying:
		foe.scale = Vector2.ONE
		foe.position.y = roundf(_body.position.y - _ink(foe.texture).position.y * foe.size.y / foe.texture.get_height()) - beat * DRIFT
	else:
		foe.scale = Vector2(1.0 - beat * BREATH * 0.5, 1.0 + beat * BREATH)


func _ink(art: Texture2D) -> Rect2:
	if not _inks.has(art):
		var image := art.get_image()
		if image != null and image.is_compressed():
			image.decompress()
		var used := Rect2(image.get_used_rect()) if image != null else Rect2()
		_inks[art] = used if used.has_area() else Rect2(Vector2.ZERO, art.get_size())
	return _inks[art]


## 가로 화면의 글: 한글은 글자마다 줄이 끊기므로 어절 단위로 나눈다. 가장 적은 줄 수 안에서 줄 길이가 고르고,
## 문장 끝에서 끊기고, 여는 따옴표만 줄 끝에 남지 않는 나눔을 고른다. 띄어쓰기가 없는 언어는 원문 그대로 (라벨이 나눈다)
func phrased(px: int) -> String:
	var room := text_box.size.x
	if not synopsis.contains(" ") or synopsis.contains("\n") or room < 50.0:
		return synopsis
	var words := synopsis.split(" ", false)
	var count := _least_lines(words, px, room)
	## 단어 자리 → [지금까지의 벌점, 나눈 글]
	var reach := { 0: [0.0, ""] }
	for line: int in count:
		var last := line == count - 1
		var ahead := {}
		for from: int in reach:
			var text := ""
			for to: int in range(from + 1, words.size() + 1):
				text = words[to - 1] if text.is_empty() else text + " " + words[to - 1]
				var width := _wide(text, px)
				if width > room and to > from + 1:
					break
				if last and to < words.size():
					continue
				var cost: float = reach[from][0] + _raggedness(text, words[to - 1], 1.0 - width / room, last)
				if not ahead.has(to) or cost < float(ahead[to][0]):
					ahead[to] = [cost, str(reach[from][1]) + ("" if line == 0 else "\n") + text]
		reach = ahead
	return str(reach[words.size()][1]) if reach.has(words.size()) else synopsis


## 줄 하나의 벌점: 남는 자리(마지막 줄은 너그럽게) · 문장 끝이면 덜고 · 따옴표를 연 채 끝나면 더한다
func _raggedness(line: String, tail: String, slack: float, last: bool) -> float:
	var cost := slack * slack * (0.4 if last else 1.0)
	if last:
		return cost
	if tail[-1] in [".", "!", "?"] or tail.ends_with("’") or tail.ends_with("”"):
		cost -= 0.12
	if tail[0] in ["'", "\"", "‘", "“"] and not tail[-1] in ["'", "\"", "’", "”"]:
		cost += 0.5
	return cost + (0.2 if not line.contains(" ") else 0.0)


## 띄어쓰기가 없는 언어: 두 줄이면 문장 끝에서 나누고, 아니면 줄 수를 그대로 두고 폭을 좁혀 마지막 줄에 한두 글자만 남지 않게 한다
func even_out(px: int) -> void:
	body.offset_right = 0
	var count := body.get_line_count()
	if count < 2 or synopsis.contains(" ") or synopsis.contains("\n"):
		return
	var room := text_box.size.x
	for i: int in synopsis.length() - 1 if count == 2 else 0:
		if synopsis.unicode_at(i) in STOPS and maxf(_wide(synopsis.left(i + 1), px), _wide(synopsis.substr(i + 1), px)) <= room:
			body.text = synopsis.left(i + 1) + "\n" + synopsis.substr(i + 1)
			return
	body.offset_right = minf(0.0, _wide(synopsis, px) / count + px * 1.7 - room)
	if body.get_line_count() > count:
		body.offset_right = 0


func _least_lines(words: PackedStringArray, px: int, room: float) -> int:
	var count := 1
	var line := ""
	for word: String in words:
		var longer := word if line.is_empty() else line + " " + word
		if _wide(longer, px) > room and not line.is_empty():
			count += 1
			line = word
		else:
			line = longer
	return count


func _wide(line: String, px: int) -> float:
	return body.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## 두 줄일 때 문장 끝을 우선하고, 그다음으로 두 줄의 길이가 비슷한 어절 경계를 고른다.
func balance_lines() -> void:
	var split_quote := section == Page.HERO and not _compact and body.get_line_count() == 1
	if body.get_line_count() > 2 and body.text == synopsis and synopsis.contains(" "):
		_unbroken()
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


## 세 줄부터는 낱말 가운데에서만 안 끊기게 한다 (그래서 줄이 늘면 원문 그대로)
func _unbroken() -> void:
	var count := body.get_line_count()
	body.text = Guide.keep(synopsis)
	if body.get_line_count() > count:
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
	var icon := 38.0 if _compact else (32.0 if tall else 44.0)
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
	frame(self, Rect2(Vector2.ZERO, size))
	var inside := Rect2(10, _top, size.x - 20, size.y - _top - 13)
	if tall:
		_paint_wide(inside)
	elif _landscape != null:
		_paint_scene(inside)
	var seal := minf(inside.size.y * 0.95, 172)
	var pos := Vector2(inside.end.x - seal - 9, inside.end.y - seal - 4 if tall else inside.get_center().y - seal * 0.5)
	draw_texture_rect_region(TAB_ART, Rect2(pos, Vector2.ONE * seal), _mark(section), Color("8dbfff14"))
	if _open:
		draw_line(Vector2(9, _top), Vector2(size.x - 9, _top), Color("a87842"), 1.6, true)
		for i: int in [1, 2]:
			var x := tabs[i].position.x
			draw_line(Vector2(x, 15), Vector2(x, _top - 8), Color("987449"), 1.4, true)
	if section == Page.STAGE and tall:
		_threat_row(_danger.get_rect().end.x, PIP, _danger.get_rect().get_center().y)
	elif section == Page.STAGE:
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
	if goal.visible:
		Trim.stone(self, Vector2(_left + 7, goal.get_rect().get_center().y), Vector2(6, 7), Color("ff594f"))
	if note.visible and _prize != null:
		var side := 26.0 if _compact else 34.0
		draw_texture_rect(_prize, Rect2(note.position.x - side - 5, note.get_rect().get_center().y - side * 0.5, side, side), false)
	for side: int in [-1, 1]:
		var at := Vector2(size.x * 0.5 + side * (size.x * 0.5 - 12), size.y - 13)
		Trim.stone(self, at, Vector2(9, 10), GOLD)
		Trim.stone(self, at, Vector2(6, 7), Color("23caff"))


## 금테를 두른 남색 판 (가로 화면의 챕터 판도 같은 테두리를 쓴다)
static func frame(c: Control, outer: Rect2) -> void:
	Trim.band(c, outer, 20, NIGHT, Color("07071b"))
	Trim.band(c, outer.grow(-2), 18, Color("ffebad"), BRASS)
	Trim.band(c, outer.grow(-5), 16, Color("713711"), Color("fac063"))
	Trim.band(c, outer.grow(-7), 14, Color("192949"), Color("080e22"))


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


## 고른 스테이지의 자리를 지도에서 넓게 오려 보여 주고 아래로 갈수록 글 바탕에 녹인다. 용사 이야기는 얼굴이 가운데 오게
func _paint_wide(area: Rect2) -> void:
	if _landscape != null:
		var full := _landscape.get_size()
		var hero := section == Page.HERO
		var zoom := 1.04 if hero else (1.15 if section == Page.PLOT else 1.75)
		var crop := _scene.size * minf(full.x / _scene.size.x, full.y / _scene.size.y) / zoom
		var src := (_focus * full - crop * Vector2(0.5 if section != Page.STAGE else 0.62, 0.4 if hero else 0.7)).clamp(Vector2.ZERO, full - crop)
		draw_texture_rect_region(_landscape, _scene, Rect2(src, crop), Color.WHITE if hero else Color("c3cfe8"))
	if section == Page.STAGE:
		Paint.vignette(self, Rect2(_scene.position, Vector2(_scene.size.x, 90)), Color(NIGHT, 0.7), Color(NIGHT, 0))
		_guardian()
		Trim.band(self, _plate, 10, Color("ffd48270"), Color("af723070"))
		Trim.band(self, _plate.grow(-1.5), 9, Color("0f1a38e6"), Color("0a1026e6"))
		var rule := _plate.position + Vector2(PLATE_PAD, PLATE_PAD * 0.5 + ROW)
		draw_line(rule, Vector2(_plate.end.x - PLATE_PAD, rule.y), Color("c7a26879"), 1.25, true)
	var fade := _scene.size.y * 0.42
	Paint.vignette(self, Rect2(_scene.position.x, _scene.end.y - fade, _scene.size.x, fade), Color(NIGHT, 0), Color(NIGHT, 0.8))
	Paint.vignette(self, Rect2(_scene.position.x, _scene.end.y - 30, _scene.size.x, 30), Color(NIGHT, 0), NIGHT)
	Paint.vignette(self, Rect2(area.position.x, _scene.end.y, area.size.x, area.end.y - _scene.end.y), NIGHT, Color("142445"))


## 장면에 선 적의 등 뒤 옅은 빛 · 발밑 그림자 (적 그림은 foe 가 그 위에)
func _guardian() -> void:
	var box := _body
	var at := box.get_center()
	if foe.texture == null:
		return
	var side := maxf(box.size.x, box.size.y)
	Trim._halo(self, at.x, at.y, side * 2.0, side * 1.6, Color("0a1026b0"))
	Trim._halo(self, at.x, at.y, side * 1.5, side * 1.3, Color("8fb4ea90"))
	Trim._halo(self, at.x, _ground - 3, box.size.x * (1.0 if flying else 1.35), 26, Color("04061ff2"))


func _enemy(area: Rect2) -> void:
	var pos := foe.get_rect().get_center()
	var radius := minf(foe.size.y * 0.47, 74)
	Trim._halo(self, pos.x, pos.y, radius * 3.4, radius * 2.9, Color("6187c3bb"))
	draw_arc(pos, radius, 0, TAU, 56, Color("ffdc86bd"), 1.5, true)
	Trim._halo(self, pos.x, pos.y + radius * 0.83, radius * 2.4, 21, Color("04061ff2"))
	Paint.vignette(self, Rect2(10, foe_name.position.y - 9, _left - 12, area.end.y - foe_name.position.y + 9), Color(NIGHT, 0.28), NIGHT)
	var start := _danger.position.x + _danger.size.x + 5
	_threat_row(start, (_left - start - 10) / _steps, _danger.get_rect().get_center().y)


func _threat_row(start: float, gap: float, y: float) -> void:
	for i: int in _steps:
		var p := Vector2(start + gap * (i + 0.5), y)
		var radius_xy := Vector2(minf(8, gap * 0.46), 9)
		if i < _pips:
			Trim.stone(self, p, radius_xy, Color("ff594f"))
		else:
			_diamond(p, radius_xy, Color("8895ad"))
			_diamond(p, radius_xy - Vector2(1.6, 2.0), NIGHT)


func _diamond(p: Vector2, r: Vector2, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p - Vector2(0, r.y), p + Vector2(r.x, 0), p + Vector2(0, r.y), p - Vector2(r.x, 0)]), tint)
