## 공책 한 장 (LobbyGuide 가 부른다). 네 가지 모습:
## tour = 방 둘러보기 (RoomTour): 있는 것들을 하나씩 비추며 한 줄. 어두운 데를 눌러도 다음으로 넘어간다.
## card = 수업을 여는 장 (움직이는 그림 · 한 문단 · 할 일 목록) → coach = 화면을 살짝 어둡게 하고 누를 곳을 비추며 목록을 하나씩 지워 간다 → praise = 도장과 다음 수업.
## 따라 하는 동안은 막지 않는다: 어두운 곳도 그대로 눌리고 종이만 손가락을 받는다.
class_name GuideNote
extends Control

signal put_off
signal began
signal understood
## 방 둘러보기: 다음 곳으로
signal stepped

const Opt := preload("res://game/ui/option_skin.gd")
const DIM := preload("res://game/app/guide/guide_dim.gdshader")
const SEAL := preload("res://art/story/seal_clear.png")
const HAND := preload("res://art/ui/guide/hand.svg")
const GOLD := Color("ffd873")
const NAVY := Color("23407c")
const WIDTH := 580.0
const MARGIN := 18.0
const PAD := Vector2(26, 22)
## 비춘 곳에서 종이까지 (화살표가 들어가는 틈)
const GAP := 50.0
const BUTTON_HEIGHT := 66.0
const SMALL := Vector2(132, 46)
## 종이의 크기는 글의 길이와 상관없이 같다: 설명은 늘 이 높이 안에서 글자를 줄이고, 있는 것 · 할 일의 이름은 두 줄짜리 표에 놓인다
const TEXT := 108.0
## 따라 하기는 짧은 한마디라 두 줄 자리면 된다
const TEXT_COACH := 74.0
const TEXT_PX := Vector2i(26, 17)
const LIST := Vector2i(2, 2)
const CELL := 40.0
const GAP_Y := 10
## 제목 줄 (보조 글꼴의 글자가 섞여 줄이 높아져도 같은 높이)
const HEAD := 54.0
const FADE_SEC := 0.22
const RISE := 26.0
## 종이 위로 고개를 내민 친구: 키 · 보이는 만큼 (여는 장 / 따라 하기)
const FRIEND := Vector2(236, 142)
const PEEK := Vector2(150, 84)
const TALK_SEC := 0.02
const HAND_SIZE := Vector2(88, 110)
## 가로 화면은 논리 높이가 세로와 같아 글이 절반으로 보인다 → 종이를 키운다
const WIDE_SCALE := 1.55
const WIDE_CARD := 1.3
## 이보다 좁은 가로 화면(4:3)에서는 비춘 곳을 가리지 않게 종이를 덜 키운다
const WIDE_ROOM := 1400.0

enum Kind { CARD, COACH, PRAISE, TOUR }

var kind := Kind.CARD
var words: Label
var later_button: Button
var begin_button: Button
var ok_button: Button
var target: Control
var scene := LessonScene.new()
var rows: Array[HBoxContainer] = []
var _title: Label
var _paper := PanelContainer.new()
var _steps := CenterContainer.new()
var _table := GridContainer.new()
var _sheet := VBoxContainer.new()
## 도장과 한 문단
var _body := HBoxContainer.new()
var _buttons := HBoxContainer.new()
var _fold: Button
var _seal := TextureRect.new()
var _friend := TextureRect.new()
var _name: Label
var _spoken: Label
var _dim := ColorRect.new()
var _pen := Control.new()
var _hole := Rect2()
var _age := 0.0
var _shown := 0.0
var _open := false
var _face := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer: Control in [_dim, _friend, _pen]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_friend.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_friend.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_friend.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var glass := ShaderMaterial.new()
	glass.shader = DIM
	_dim.material = glass
	_pen.draw.connect(_draw_mark)
	_build_paper()
	for area: Control in [_dim, _paper]:
		area.gui_input.connect(_hurry)
	_name = chip()
	add_child(_name)
	move_child(_pen, -1)
	hide()


func _build_paper() -> void:
	var skin := UiTheme.skin_or("panel", UiTheme.box(Color("f4e2bd"), Color("a5713a"), 3, 20)).duplicate() as StyleBox
	skin.content_margin_left = PAD.x
	skin.content_margin_right = PAD.x
	skin.content_margin_top = PAD.y
	skin.content_margin_bottom = PAD.y
	_paper.add_theme_stylebox_override("panel", skin)
	_paper.custom_minimum_size.x = WIDTH
	add_child(_paper)
	var col := _sheet
	col.add_theme_constant_override("separation", GAP_Y)
	_paper.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	top.custom_minimum_size.y = HEAD
	col.add_child(top)
	_title = UiTheme.panel_label("", 30, "accent")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_fold = _button("guide.later", SMALL.y, put_off)
	_fold.custom_minimum_size = SMALL
	_fold.size_flags_horizontal = Control.SIZE_SHRINK_END
	top.add_child(_fold)
	col.add_child(scene)
	_body.add_theme_constant_override("separation", 14)
	col.add_child(_body)
	_seal.texture = SEAL
	_seal.custom_minimum_size = Vector2(92, 92)
	_seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_seal)
	words = UiTheme.panel_label("", 26)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(words)
	_steps.custom_minimum_size.y = CELL * LIST.y
	_table.columns = LIST.x
	for way: String in ["h_separation", "v_separation"]:
		_table.add_theme_constant_override(way, 0)
	_steps.add_child(_table)
	col.add_child(_steps)
	_buttons.add_theme_constant_override("separation", 12)
	col.add_child(_buttons)
	later_button = _button("guide.later", BUTTON_HEIGHT, put_off)
	begin_button = _button("guide.begin", BUTTON_HEIGHT, began, true)
	ok_button = _button("guide.ok", BUTTON_HEIGHT, understood, true)
	for button: Button in [later_button, begin_button, ok_button]:
		_buttons.add_child(button)


func _button(key: String, height: float, then: Signal, bright := false) -> Button:
	var button := Opt.action(T.t(key), height, bright)
	button.pressed.connect(func() -> void:
		Sfx.play("click")
		then.emit())
	return button


## 이름 딱지 (전투 도움말 띠에도 단다)
static func chip() -> Label:
	var label := UiTheme.label("", 21, Color("fff2c4"))
	label.add_theme_constant_override("outline_size", 0)
	var skin := UiTheme.box(NAVY, GOLD, 2, 0, 12)
	skin.content_margin_left = 12
	skin.content_margin_right = 12
	skin.content_margin_top = 4
	skin.content_margin_bottom = 4
	label.add_theme_stylebox_override("normal", skin)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


## 수업을 연다. steps = 할 일의 짧은 이름들 (비었으면 읽고 [알겠어요] 로 닫는 장)
func card(id: String, steps: Array) -> void:
	if not _turn("card/%s/%d" % [id, steps.size()], Kind.CARD, Guide.title(id)):
		return
	scene.play(id)
	_list(steps, -1)
	_tell(Guide.page(id))
	begin_button.visible = not steps.is_empty()
	later_button.visible = not steps.is_empty()
	ok_button.visible = steps.is_empty()
	ok_button.text = T.t("guide.ok")
	Sfx.play("gacha_card")
	_settle()


## 따라 하기: steps 의 at 번째가 지금 할 일이고 text 가 그 자세한 말, to = 비출 곳
## again = 이미 아는 것을 다시 보는 중: 하지 않고 [알겠어요] 로 넘어갈 수 있다
func coach(id: String, steps: Array, at: int, text: String, to: Control, again := false) -> void:
	target = to
	_fold.text = T.t("guide.ok" if again else "guide.later")
	_fold.queue_redraw()
	if not _turn("coach/%s/%d/%s" % [id, at, text], Kind.COACH, Guide.title(id)):
		return
	_list(steps, at)
	_tell(Guide.keep(text))
	if at > 0:
		Sfx.play("heal_chime")
	_settle()


func praise(id: String) -> void:
	target = null
	if not _turn("praise/" + id, Kind.PRAISE, T.t("guide.finished", [Guide.title(id)])):
		return
	_tell(Guide.keep(T.t("guide.%s.done" % id)) + ("\n" + Guide.keep(T.t("guide.all_done")) if Guide.next_after(id) == "" else ""))
	Sfx.play("supply")
	_settle()


## 방 둘러보기: names = 이 방에 있는 것들, at 번째를 text 로 말하며 to 를 비춘다
func tour(room: String, names: Array, at: int, text: String, to: Control) -> void:
	target = to
	_fold.text = T.t("guide.skip")
	_fold.queue_redraw()
	if not _turn("tour/%s/%d" % [room, at], Kind.TOUR, T.t("guide.room.%s" % room)):
		return
	_list(names, at)
	later_button.hide()
	begin_button.hide()
	ok_button.show()
	ok_button.text = T.t("guide.next" if at < names.size() - 1 else "guide.ok")
	ok_button.queue_redraw()
	_tell(Guide.keep(text))
	Sfx.play("page_pick")
	_settle()


## 수료: 열 장을 모두 마친 사람에게 한 번
func graduate() -> void:
	target = null
	if not _turn("graduate", Kind.CARD, T.t("guide.graduate.title")):
		return
	scene.play("graduate")
	_list([], -1)
	_tell(Guide.keep(T.t("guide.graduate.body", [Profile.nickname()])))
	begin_button.hide()
	later_button.hide()
	ok_button.show()
	ok_button.text = T.t("guide.ok")
	Sfx.play("win")
	_settle()


## 기다리지 않고 누르면 하던 말을 한 번에 다 보여 준다
func _hurry(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and is_instance_valid(_spoken)):
		return
	if kind == Kind.TOUR and _spoken.visible_ratio >= 1.0:
		stepped.emit()
	_spoken.visible_ratio = 1.0


## 설명을 정해진 자리에 넣고 (넘치면 글자를 줄인다) 말하듯 한 글자씩 보인다. 자리는 처음부터 다 잡혀 있어 종이가 움직이지 않는다
func _tell(text: String) -> void:
	var room := Vector2(WIDTH - PAD.x * 2.0, TEXT_COACH if kind == Kind.COACH else TEXT)
	if kind == Kind.PRAISE:
		room.x -= _seal.custom_minimum_size.x + 14.0
	elif kind == Kind.CARD and rows.is_empty():
		room.y += _steps.custom_minimum_size.y + GAP_Y
	fit(words, text, room, TEXT_PX)
	_spoken = words
	words.visible_ratio = 0.0


## 글이 room 안에 들어갈 때까지 글자를 줄인다 (px.x 에서 px.y 까지). 칸은 늘 room 그대로다
static func fit(label: Label, text: String, room: Vector2, px: Vector2i) -> void:
	var font := label.get_theme_font("font")
	var size_now := px.x
	while size_now > px.y and _tall(font, text, room.x, size_now) > room.y:
		size_now -= 1
	label.text = text
	label.custom_minimum_size.y = room.y
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_size_override("font_size", size_now)


## 그 폭에서 줄을 바꾼 글의 높이
static func _tall(font: Font, text: String, width: float, px: int) -> float:
	var block := TextParagraph.new()
	block.width = width - 4.0
	block.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	block.add_string(text, font, px)
	return block.get_line_count() * (font.get_height(px) + 3.0)


func fold() -> void:
	_open = false
	_face = ""


func is_open() -> bool:
	return _open


func paper_rect() -> Rect2:
	return _paper.get_global_transform() * Rect2(Vector2.ZERO, _paper.size)


## 다른 장으로 넘긴다. 이미 그 장이면 false
func _turn(face: String, to: Kind, title: String) -> bool:
	if _open and _face == face:
		return false
	_face = face
	_open = true
	_age = 0.0
	kind = to
	target = target if to in [Kind.COACH, Kind.TOUR] else null
	_title.text = title
	scene.visible = to == Kind.CARD
	_sheet.move_child(_steps, 3 if to == Kind.CARD else 2)
	_seal.visible = to == Kind.PRAISE
	_steps.visible = to != Kind.PRAISE
	_buttons.visible = to in [Kind.CARD, Kind.TOUR]
	_fold.visible = to in [Kind.COACH, Kind.TOUR]
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP if to in [Kind.CARD, Kind.TOUR] else Control.MOUSE_FILTER_IGNORE
	_friend.texture = HeroLook.portrait(Guide.mentor())
	_name.text = Guide.mentor_name()
	_name.reset_size()
	show()
	return true


func _settle() -> void:
	_paper.reset_size()
	_place()


## 할 일 · 있는 것의 이름표 (두 칸씩 두 줄): 끝난 것은 ✓ 와 흐린 글, 지금 것은 금빛, 남은 것은 번호만. at -1 = 아직 시작하지 않았다
func _list(steps: Array, at: int) -> void:
	for row: HBoxContainer in rows:
		row.queue_free()
		_table.remove_child(row)
	rows.clear()
	_steps.visible = not steps.is_empty()
	for i: int in steps.size():
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2((WIDTH - PAD.x * 2.0) / LIST.x, CELL)
		row.add_theme_constant_override("separation", 10)
		var mark := UiTheme.label("✓" if i < at else str(i + 1), 19, Color.WHITE if i <= at else Color("6b5234"))
		mark.custom_minimum_size = Vector2(32, 32)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.add_theme_constant_override("outline_size", 0)
		mark.add_theme_stylebox_override("normal", UiTheme.box(Color("3c9a63") if i < at else Color("c8641e") if i == maxi(at, 0) else Color("e2c792"), Color("8a5a28"), 2, 0, 16))
		row.add_child(mark)
		var line := UiTheme.panel_label(str(steps[i]), 22, "accent" if i == at else "text" if i > at else "dim")
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.clip_text = true
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_FILL
		row.add_child(line)
		ShopSkin.fit(line, 22, 14)
		_table.add_child(row)
		rows.append(row)


func _process(delta: float) -> void:
	_age += delta
	_shown = move_toward(_shown, 1.0 if _open else 0.0, delta / FADE_SEC)
	modulate.a = _shown
	if _shown <= 0.0 and not _open:
		hide()
		return
	if is_instance_valid(_spoken) and _spoken.visible_ratio < 1.0:
		_spoken.visible_ratio = maxf(_spoken.visible_ratio, minf(1.0, _age / maxf(0.01, TALK_SEC * _spoken.text.replace("\u2060", "").length())))
	_place()
	_pen.queue_redraw()


## 비출 곳은 화면이 바뀌면 움직이므로 매번 다시 잰다 (페이지를 키운 가로 화면의 배율도 함께)
func _place() -> void:
	var zoom := 1.0
	if ScreenMode.landscape(self):
		zoom = WIDE_CARD if kind == Kind.CARD else clampf(size.x / WIDE_ROOM, WIDE_CARD, WIDE_SCALE)
	_paper.scale = Vector2.ONE * zoom
	_paper.size = Vector2(minf(WIDTH, (size.x - MARGIN * 2.0) / zoom), 0.0)
	var lit := target != null and is_instance_valid(target) and target.is_visible_in_tree()
	_hole = Rect2()
	if lit:
		_hole = (get_global_transform().affine_inverse() * target.get_global_transform() * Rect2(Vector2.ZERO, target.size)).grow(4.0)
	var glass := _dim.material as ShaderMaterial
	glass.set_shader_parameter("extent", size)
	glass.set_shader_parameter("hole", Vector4(_hole.get_center().x, _hole.get_center().y, _hole.size.x * 0.5, _hole.size.y * 0.5) if lit else Vector4.ZERO)
	var rise := RISE * pow(1.0 - clampf(_age / 0.3, 0.0, 1.0), 2.0)
	_paper.position = _spot(_paper.size * zoom, zoom) + Vector2(0, rise if _hole.position.y > _paper.position.y or not lit else -rise)
	_place_friend(zoom)


## 친구는 종이 오른쪽 위에 서서 살짝 들썩인다. 말하는 동안은 조금 더
func _place_friend(zoom: float) -> void:
	var look := FRIEND if kind == Kind.CARD else PEEK
	var talking := is_instance_valid(_spoken) and _spoken.visible_ratio < 1.0
	var hop := absf(sin(_age * (9.0 if talking else 2.2))) * (5.0 if talking else 2.5)
	var up := look.y * (1.0 - pow(1.0 - clampf(_age / 0.34, 0.0, 1.0), 3.0)) + hop
	_friend.size = Vector2(look.x, look.x) * zoom
	var right := _paper.position.x + _paper.size.x * zoom
	_friend.position = Vector2(right - _friend.size.x * 0.92, _paper.position.y - up * zoom)
	_name.scale = Vector2.ONE * zoom
	_name.position = Vector2(_friend.position.x - _name.size.x * zoom * 0.72, _paper.position.y - _name.size.y * zoom * 1.12)


## 종이 자리 (위에는 친구가 설 틈을 남긴다): 비춘 곳의 위 → 아래 → 오른쪽 → 왼쪽 가운데 화면 안에 들어가는 첫 자리 (친구까지 안 가리는 자리를 먼저 찾고, 다 가리면 가장 덜 가리는 자리). 비출 곳이 없으면 가운데보다 조금 위
func _spot(sheet: Vector2, zoom: float) -> Vector2:
	var head := (FRIEND.y if kind == Kind.CARD else PEEK.y) * zoom
	var room := Rect2(Vector2(MARGIN, head), size - Vector2(MARGIN * 2.0, MARGIN + head))
	if not _hole.has_area():
		return Vector2((size.x - sheet.x) * 0.5, maxf(head, (size.y - sheet.y) * 0.5))
	var mid := _hole.get_center() - sheet * 0.5
	var spots: Array[Vector2] = [Vector2(mid.x, _hole.position.y - GAP - sheet.y), Vector2(mid.x, _hole.end.y + maxf(GAP, head + 6.0)), Vector2(_hole.end.x + GAP, mid.y), Vector2(_hole.position.x - GAP - sheet.x, mid.y)]
	for friend: float in [head, 0.0]:
		for at: Vector2 in spots:
			var inside := at.clamp(room.position, room.end - sheet)
			var whole := Rect2(inside, sheet).grow(GAP * 0.5).merge(Rect2(inside - Vector2(0, friend), sheet))
			if not whole.intersects(_hole):
				return inside
	spots.append_array([room.position, Vector2(room.end.x - sheet.x, room.position.y), Vector2(room.position.x, room.end.y - sheet.y), room.end - sheet])
	var best := mid.clamp(room.position, room.end - sheet)
	for at: Vector2 in spots:
		var inside := at.clamp(room.position, room.end - sheet)
		if Rect2(inside, sheet).intersection(_hole).get_area() < Rect2(best, sheet).intersection(_hole).get_area():
			best = inside
	return best


## 비춘 곳을 두르는 금빛 고리와, 그곳을 누르는 손. 손은 화면 밖으로 나가지 않는 쪽에서 온다
func _draw_mark() -> void:
	if not _hole.has_area() or kind not in [Kind.COACH, Kind.TOUR]:
		return
	var beat := (0.5 + 0.5 * sin(_age * 4.6)) * Calm.light()
	var ring := UiTheme.box(Color.TRANSPARENT, Color(GOLD, 0.65 + 0.35 * beat), 4, 0, 16)
	_pen.draw_style_box(ring, _hole.grow(2.0 + 5.0 * beat).intersection(Rect2(Vector2.ZERO, size).grow(-2.0)))
	if kind == Kind.TOUR:
		return
	var zoom := WIDE_SCALE if ScreenMode.landscape(self) else 1.0
	var tall := HAND_SIZE.y * zoom
	var tip := _hole.get_center() + Vector2(minf(_hole.size.x * 0.2, 90.0), minf(_hole.size.y * 0.14, 30.0))
	var turn := -0.5
	if tip.y + tall > size.y:
		turn = -1.35 if tip.x + tall < size.x else 1.35
	var press := fposmod(_age, 1.1) / 1.1
	var away := 1.0 - smoothstep(0.0, 0.32, press) + smoothstep(0.55, 1.0, press)
	if press > 0.3 and press < 0.8:
		var wave := (press - 0.3) / 0.5
		_pen.draw_arc(tip, (12.0 + 34.0 * wave) * zoom, 0.0, TAU, 40, Color(Color.WHITE, 0.95 * (1.0 - wave)), 5.0 * zoom, true)
	_pen.draw_set_transform(tip + Vector2.DOWN.rotated(turn) * 20.0 * away * zoom, turn, Vector2.ONE * zoom)
	_pen.draw_texture_rect(HAND, Rect2(Vector2(-HAND_SIZE.x * 0.38, 0.0), HAND_SIZE), false)
	_pen.draw_set_transform(Vector2.ZERO)
