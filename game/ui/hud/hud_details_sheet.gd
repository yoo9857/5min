## 전투 정보 창 (HudModal 안). 맨 위 요약 한 줄 + 열을 맞춘 표(용사 · 타워 능력치, 카드로 오른 값은 초록) + 고른 카드 줄. 닫으면 resume_requested.
## 표 열 폭은 그 열에서 가장 긴 글자에 비례해 나누고, 칸보다 긴 글자는 글자 크기를 줄인다 (잘리지 않게).
## 가로 화면은 왼쪽 = 타워 표 전체(스크롤 없음), 오른쪽 = 요약 · 용사 · 고른 카드 · 닫기.
class_name HudDetailsSheet
extends RefCounted

const Plate := preload("res://game/ui/gilt_plate.gd")
const CHIP_ICONS: Array[String] = ["kills", "gold", "tower"]
const DETAILS_HEIGHT := 780.0
const DETAILS_REST := 380.0
const DETAILS_ICON := 40.0
const DETAILS_NAME_WIDTH := 118.0
const DETAILS_CELL_PAD := 10.0
const DETAILS_ROW_HEIGHT := 46.0
const DETAILS_FONT := 22
const DETAILS_HEAD_FONT := 18
## 전투 정보 표: 보급 카드로 오른 값의 색 · 줄 바탕(번갈아) · 값이 없는 칸
const DETAILS_UP_COLOR := Color(0.5, 1.0, 0.55)
const DETAILS_ROW_FILLS: Array[Color] = [Color("203858c4"), Color("0b162ac4")]
const DETAILS_NONE := "–"
const WIDE_LEFT := 650.0
const WIDE_RIGHT := 506.0
const WIDE_NAME_WIDTH := 164.0

## 내용만큼 길어지고, 화면에 다 들어가지 않을 때만 안에서 민다
class DetailsList extends ScrollContainer:
	var overlay: Control
	var box: Control

	func _ready() -> void:
		overlay.resized.connect(_fit)
		box.minimum_size_changed.connect(_fit)
		_fit()

	func _fit() -> void:
		custom_minimum_size.y = clampf(minf(box.get_combined_minimum_size().y, overlay.size.y - DETAILS_REST), 110.0, DETAILS_HEIGHT)


## 전투 정보 창의 내용 묶음 (열려 있는 동안, 위아래로 민다)
var scroll_box: VBoxContainer
var _modal: HudModal
var _name_width := DETAILS_NAME_WIDTH


func _init(modal: HudModal) -> void:
	_modal = modal


## 전투 정보 창. sections 의 한 묶음은 넷 중 하나:
## { chips: [[이름, 값], …] } 맨 위에 늘 보이는 한 줄 요약 / { title, table: { columns, rows: [{ icon, name, values: [{ text, up }] }] }, note } 열을 맞춘 표 (up = 카드로 오른 값, 초록)
## / { title, lines: [{ badge, name, text }] , empty } 고른 카드 줄. 표와 줄은 길면 창 안에서 위아래로 민다. 닫으면 resume_requested
func show(sections: Array[Dictionary]) -> void:
	_modal.open_pause(T.t("details.title"))
	_name_width = WIDE_NAME_WIDTH if _modal.is_wide() else DETAILS_NAME_WIDTH
	if _modal.is_wide():
		_show_wide(sections)
		return
	for section: Dictionary in sections:
		if section.has("chips"):
			_modal.content.add_child(_chips(section["chips"]))
	var scroll := DetailsList.new()
	scroll.overlay = _modal.overlay
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	scroll.box = box
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	_modal.content.add_child(scroll)
	scroll_box = box
	for section: Dictionary in sections:
		if not section.has("chips"):
			_add_section(box, section)
	_modal.content.add_child(_close())


## 가로 화면: 이름이 있는 표(타워)는 왼쪽에 통째로, 나머지는 오른쪽에 쌓고 고른 카드 줄만 남는 높이 안에서 민다
func _show_wide(sections: Array[Dictionary]) -> void:
	var sides := _modal.sides(WIDE_LEFT, WIDE_RIGHT)
	for section: Dictionary in sections:
		if section.has("chips"):
			sides[1].add_child(_chips(section["chips"]))
		elif section.has("table"):
			var rows: Array = section["table"].get("rows", [])
			var named := rows.any(func(r: Dictionary) -> bool: return str(r.get("name", "")) != "")
			_add_section(sides[0] if named else sides[1], section)
		else:
			sides[1].add_child(Plate.heading(str(section.get("title", ""))))
			var scroll := ScrollContainer.new()
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
			scroll.custom_minimum_size.y = DETAILS_ROW_HEIGHT * 2.0 + 8.0
			sides[1].add_child(scroll)
			scroll_box = VBoxContainer.new()
			scroll_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scroll_box.add_theme_constant_override("separation", 8)
			scroll.add_child(scroll_box)
			_add_lines(scroll_box, section)
	sides[1].add_child(_close())


func _add_section(box: VBoxContainer, section: Dictionary) -> void:
	box.add_child(Plate.heading(str(section.get("title", ""))))
	if section.has("table"):
		_add_table(box, section["table"])
	_add_lines(box, section)


func _add_lines(box: VBoxContainer, section: Dictionary) -> void:
	var lines: Array = section.get("lines", [])
	for i: int in lines.size():
		box.add_child(_line(lines[i], i))
	if section.has("note"):
		var note := HudKit.label(str(section["note"]), DETAILS_HEAD_FONT)
		note.add_theme_color_override("font_color", DETAILS_UP_COLOR)
		box.add_child(note)
	if not section.has("table") and lines.is_empty():
		var none := HudKit.label(str(section.get("empty", "")), DETAILS_FONT)
		none.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		box.add_child(none)


func _close() -> Button:
	var close := Plate.key(T.t("details.close"), true, "play", 92)
	var keys: Array[Button] = [close]
	close.resized.connect(Plate.even.bind(keys, 32, 26, 20))
	close.pressed.connect(func() -> void: _modal.resume_requested.emit())
	return close


## 맨 위 요약 한 줄: 쓰러뜨린 수 · 번 골드 · 지은 타워 칸
func _chips(chips: Array) -> Control:
	var cells: Array[Dictionary] = []
	for i: int in chips.size():
		cells.append({ "icon": CHIP_ICONS[i % CHIP_ICONS.size()], "title": str(chips[i][0]), "value": str(chips[i][1]) })
	return Plate.tiles(WIDE_RIGHT if _modal.is_wide() else _modal.content.custom_minimum_size.x, cells)


## 열을 맞춘 표: 머리줄(열 이름, 흐리게) + 줄마다 그림 · 이름 · 값. 열 폭은 그 열에서 가장 긴 글자에 비례해 나눠, 위아래로 훑어 비교할 수 있고 긴 값도 잘리지 않는다
func _add_table(box: VBoxContainer, table: Dictionary) -> void:
	var rows: Array = table.get("rows", [])
	var columns: Array = table.get("columns", [])
	var named := rows.any(func(r: Dictionary) -> bool: return str(r.get("name", "")) != "")
	var strips: Array[HBoxContainer] = [_row(named, "", "")]
	for column: String in columns:
		var caption := _cell(column, DETAILS_HEAD_FONT)
		caption.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		strips[0].add_child(caption)
	box.add_child(_strip(strips[0], Color.TRANSPARENT, 0.0))
	for i: int in rows.size():
		var data: Dictionary = rows[i]
		var row := _row(named, str(data.get("icon", "")), str(data.get("name", "")))
		for value: Dictionary in data.get("values", []):
			var text := str(value.get("text", ""))
			var cell := _cell(text, DETAILS_FONT)
			if bool(value.get("up", false)):
				cell.add_theme_color_override("font_color", DETAILS_UP_COLOR)
			elif text == DETAILS_NONE:
				cell.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
			row.add_child(cell)
		strips.append(row)
		box.add_child(_strip(row, DETAILS_ROW_FILLS[i % DETAILS_ROW_FILLS.size()], DETAILS_ROW_HEIGHT))
	var first := strips[0].get_child_count() - columns.size()
	for c: int in columns.size():
		var widest := 1.0
		for strip: HBoxContainer in strips:
			if first + c < strip.get_child_count():
				widest = maxf(widest, HudKit.text_width(strip.get_child(first + c)))
		for strip: HBoxContainer in strips:
			if first + c < strip.get_child_count():
				(strip.get_child(first + c) as Label).size_flags_stretch_ratio = widest + DETAILS_CELL_PAD
	for strip: HBoxContainer in strips:
		strip.sort_children.connect(_fit_cells.bind(strip, first))


## 칸 너비가 정해질 때마다, 글자가 칸보다 넓은 칸만 그만큼 글자를 줄인다 — 보급 카드가 여럿 겹쳐 값이 길어져도 잘리지 않게
func _fit_cells(strip: HBoxContainer, first: int) -> void:
	for i: int in range(first, strip.get_child_count()):
		var cell: Label = strip.get_child(i)
		var width := HudKit.text_width(cell)
		var font := cell.get_theme_font_size("font_size")
		while width > cell.size.x and font > HudKit.MIN_FONT:
			font -= 1
			cell.add_theme_font_size_override("font_size", font)
			width = HudKit.text_width(cell)


## 표의 한 줄 뼈대: (이름 열이 있으면) 그림 자리 + 이름. 값 칸은 부르는 쪽이 붙인다
func _row(named: bool, icon_path: String, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if not named:
		return row
	var art := TextureRect.new()
	if icon_path != "" and ResourceLoader.exists(icon_path):
		art.texture = load(icon_path) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(DETAILS_ICON, 0)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	var l := HudKit.label(title, DETAILS_FONT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(_name_width, 0)
	l.clip_text = true
	BattlePage.fit_font(l, [DETAILS_FONT, DETAILS_FONT - 3, DETAILS_FONT - 6, DETAILS_FONT - 9] as Array[int], Vector2(_name_width - l.get_theme_constant("outline_size"), 0.0))
	l.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
	row.add_child(l)
	return row


## 표의 값 한 칸: 폭을 똑같이 나눠 갖는다 (넘치는 글자는 잘라 열이 밀리지 않게)
static func _cell(text: String, font: int) -> Label:
	var cell := HudKit.label(text, font)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.clip_text = true
	return cell


static func _strip(content: Control, fill: Color, height: float) -> PanelContainer:
	var strip := PanelContainer.new()
	strip.custom_minimum_size = Vector2(0, height)
	strip.add_theme_stylebox_override("panel", UiTheme.box(fill, Color.TRANSPARENT, 0, 4, 8))
	strip.add_child(content)
	return strip


## 고른 카드 한 줄: 겹친 수(금색 배지) + 이름 + 효과(흐리게, 오른쪽)
static func _line(line: Dictionary, index: int) -> PanelContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var badge := HudKit.label(str(line.get("badge", "")), DETAILS_FONT)
	badge.custom_minimum_size = Vector2(DETAILS_ICON, 0)
	badge.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
	row.add_child(badge)
	var title := HudKit.label(str(line.get("name", "")), DETAILS_FONT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(title)
	var text := HudKit.label(str(line.get("text", "")), DETAILS_HEAD_FONT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.clip_text = true
	text.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	row.add_child(text)
	return _strip(row, DETAILS_ROW_FILLS[index % DETAILS_ROW_FILLS.size()], DETAILS_ROW_HEIGHT)
