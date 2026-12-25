## 전투 HUD 의 창 틀 (Hud 가 조립한다). 창 안의 내용은 HudUpgradeSheet · HudPauseSheet · HudDetailsSheet · HudResultSheet 가 채운다.
## 모달(카드·일시정지·결과)이 열리면 뒤를 어둡게 덮고 안내·경고·타워 버튼·조이스틱을 숨긴다 (어두운 덮개만 화면 끝까지, 안전 영역 무시).
## 모달 창 = 제목 띠(ribbon)가 위에 걸친 돌 테 판(dialog) + 전투 세트 버튼(btn_primary 주요 · btn 일반, 왼쪽에 아이콘). 보급 카드만 판 없이 카드를 바로 띄운다.
## 가로 화면: 창을 넓게 열고 내용을 왼쪽 · 오른쪽 두 칸(sides)에 나눠 담는다 → 스크롤 없이 한눈에. 세로 화면에서는 두 칸이 같은 한 줄이라 쌓는 순서가 그대로다.
## 창의 버튼 결과는 이 틀의 신호로 모이고, Hud 가 같은 이름의 자기 신호로 넘긴다.
class_name HudModal
extends RefCounted

signal class_chosen(class_id: String)
signal upgrade_chosen(card: Dictionary)
signal restart_requested
signal lobby_requested
signal resume_requested

const Opt := preload("res://game/ui/option_skin.gd")
const Art := preload("res://game/ui/gilt_frame.gd")
const DIM_COLOR := Color(0, 0, 0, 0.62)
const MODAL_BOX_WIDTH := 520.0
const MODAL_PAD := 36
const MODAL_TOP_PAD := 64
const MODAL_TITLE_FONT := 40
const RIBBON_SIZE := Vector2(420, 92)
const RIBBON_OVERLAP := 44
const RIBBON_TEXT_LIFT := 12
const RIBBON_FALLBACK := Color(0.6, 0.12, 0.14)
const MODAL_BUTTON_HEIGHT := 92.0
const MODAL_BUTTON_FONT := 30
const MODAL_ICON := 38.0
const MODAL_ICON_LEFT := 30.0
const MODAL_NOTE_FONT := 22
## 가로 화면의 두 칸 사이 · 창과 화면 끝 사이 (장식이 튀어나온 만큼)
const SIDE_GAP := 28
const MARGIN := Vector2(36, 28)
const RESULT_MARGIN := Vector2(92, 96)
const PAUSE_MARGIN := Vector2(76, 36)
## 결과 창의 큰 그림: 한 칸일 때 · 두 칸일 때 크기, 두 칸의 가장 좁은 폭 (이보다 좁아지는 화면에서는 그림을 뺀다)
const PICTURE_ONE := Vector2(372, 540)
const PICTURE_TWO := Vector2(316, 474)
const COLUMN_LEAST := 430.0
## 세로 결과 창: 맨 위 왼쪽의 그림 · 그림과 글 사이 · 창과 화면 끝 사이
const PICTURE_TALL := Vector2(236, 354)
const TALL_GAP := 18
const TALL_MARGIN := Vector2(84, 124)

## 어두운 덮개(화면 전체) · 제목 띠 · 돌 테 판 · 판 안의 내용 줄
var overlay: PanelContainer
var title_label: Label
var frame: PanelContainer
var content: VBoxContainer
## 칸들 아래 한 줄이 들어갈 곳 (그림이 있으면 그림 오른쪽 묶음, 없으면 content)
var foot: VBoxContainer
var _stack: VBoxContainer
var _center: CenterContainer
var _pair: BoxContainer
var _picture: Control
var _split := false
var _tall := false
var _margin := MARGIN
var _ribbon: StyleBox
var _trim: Control
var _opening: Tween
var _play_layer: Control
var _hero: HudHeroDock


## 창이 열리면 전장 층(play_layer)을 숨기고 조이스틱을 놓는다
func build(root: Control, play_layer: Control, hero: HudHeroDock) -> void:
	_play_layer = play_layer
	_hero = hero
	overlay = PanelContainer.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := StyleBoxFlat.new()
	dim.bg_color = DIM_COLOR
	overlay.add_theme_stylebox_override("panel", dim)
	overlay.visible = false
	root.add_child(overlay)
	var center := CenterContainer.new()
	_center = center
	overlay.add_child(center)
	for frame_step: Container in [overlay, center]:
		frame_step.sort_children.connect(_shrink)
	var stack := VBoxContainer.new()
	_stack = stack
	stack.add_theme_constant_override("separation", -RIBBON_OVERLAP)
	center.add_child(stack)
	title_label = HudKit.label("", MODAL_TITLE_FONT)
	title_label.z_index = 1
	title_label.custom_minimum_size = RIBBON_SIZE
	title_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ribbon := UiTheme.battle_skin("ribbon", UiTheme.box(RIBBON_FALLBACK, UiTheme.GOLD, 3, 0, 14))
	ribbon.set_content_margin_all(0)
	ribbon.content_margin_left = RIBBON_SIZE.x * 0.2
	ribbon.content_margin_right = RIBBON_SIZE.x * 0.2
	ribbon.content_margin_bottom = RIBBON_TEXT_LIFT
	_ribbon = ribbon
	title_label.add_theme_stylebox_override("normal", ribbon)
	stack.add_child(title_label)
	frame = PanelContainer.new()
	stack.add_child(frame)
	content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(MODAL_BOX_WIDTH, 0)
	content.add_theme_constant_override("separation", 16)
	frame.add_child(content)


func is_wide() -> bool:
	return ScreenMode.landscape(overlay)


## 창 안의 두 칸: 가로 화면이면 폭이 left · right 인 세로줄 둘, 세로 화면이면 둘 다 content (쌓는 순서 그대로)
func sides(left: float, right: float) -> Array[VBoxContainer]:
	if not is_wide():
		return [content, content]
	content.custom_minimum_size.x = left + right + SIDE_GAP
	return _columns(content, [left, right])


func _columns(box: Control, widths: Array[float]) -> Array[VBoxContainer]:
	_split = true
	_pair = BoxContainer.new()
	_pair.alignment = BoxContainer.ALIGNMENT_CENTER
	_pair.add_theme_constant_override("separation", SIDE_GAP)
	box.add_child(_pair)
	var out: Array[VBoxContainer] = []
	for width: float in widths:
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = width
		column.add_theme_constant_override("separation", content.get_theme_constant("separation"))
		_pair.add_child(column)
		out.append(column)
	return out


## 가로 화면의 결과: 왼쪽에 큰 그림(picture), 오른쪽에 두 칸(pair) 또는 한 칸, 그 아래 foot. 두 칸이 너무 좁아지는 화면에서는 그림을 뺀다.
## 세로 화면이면 맨 위에 그림과 글을 나란히, 나머지는 그 아래 content 에 쌓는다
func staged(picture: Control, pair: bool) -> Array[VBoxContainer]:
	if not is_wide():
		return [_beside(picture), content]
	var room := overlay.get_parent_area_size().x - RESULT_MARGIN.x - Art.PAD * 2.0
	var most := float(Art.WIDTH)
	var width := minf(most, floorf((room - PICTURE_TWO.x - SIDE_GAP * 2.0) * 0.5)) if pair else most
	if width < COLUMN_LEAST:
		picture.queue_free()
		return sides(most, most)
	_picture = picture
	content.add_child(Control.new())
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", SIDE_GAP)
	content.add_child(line)
	picture.custom_minimum_size = PICTURE_TWO if pair else PICTURE_ONE
	line.add_child(picture)
	foot = VBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", content.get_theme_constant("separation"))
	line.add_child(foot)
	content.custom_minimum_size.x = 0.0
	if pair:
		return _columns(foot, [width, width])
	_split = true
	foot.custom_minimum_size.x = width
	return [foot, foot]


## 세로 결과 창의 맨 윗줄: 왼쪽 그림, 오른쪽 글 칸 (돌려주는 것)
func _beside(picture: Control) -> VBoxContainer:
	_split = true
	_tall = true
	_margin = TALL_MARGIN
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", TALL_GAP)
	content.add_child(line)
	picture.custom_minimum_size = PICTURE_TALL
	line.add_child(picture)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", content.get_theme_constant("separation"))
	column.custom_minimum_size.x = Art.WIDTH - PICTURE_TALL.x - TALL_GAP
	line.add_child(column)
	return column


## 창이 열린 채 화면 모양이 바뀌면 두 칸을 위아래로 (또는 다시 나란히)
func refit() -> void:
	if not _split or _tall:
		return
	content.custom_minimum_size.x = 0.0
	if is_instance_valid(_pair):
		_pair.vertical = not is_wide()
	if is_instance_valid(_picture):
		_picture.visible = is_wide()


## 화면보다 큰 창은 들어갈 만큼 줄인다 (가로 화면의 긴 언어 · 열린 채 돌린 창). 세로 화면에서 연 창은 원래 크기 그대로.
## 줄바꿈 글은 첫 배치 때 아주 길게 잡혔다가 제 높이로 돌아오므로, 안쪽이 다시 놓일 때마다 새로 잰다
func _shrink() -> void:
	if not is_wide() and not _split:
		return
	var need := _stack.get_combined_minimum_size() + _margin
	var room := overlay.get_parent_area_size()
	var k := minf(1.0, minf(room.x / need.x, room.y / need.y))
	_center.scale = Vector2.ONE * k
	_center.position = Vector2.ZERO
	_center.size = room / k


## 모달을 연다: 제목은 띠에, 내용은 content 에. framed = 돌 테 판 위에 (보급 카드처럼 스스로 판인 내용은 false)
func open(heading: String, framed: bool = true) -> void:
	if _opening != null:
		_opening.kill()
		_opening = null
		_stack.modulate.a = 1.0
	if is_instance_valid(_trim):
		_trim.hide()
		_trim.queue_free()
		_trim = null
		_stack.add_theme_constant_override("separation",-RIBBON_OVERLAP)
		title_label.custom_minimum_size = RIBBON_SIZE
		title_label.add_theme_stylebox_override("normal",_ribbon)
		title_label.add_theme_font_size_override("font_size",MODAL_TITLE_FONT)
		title_label.remove_theme_color_override("font_color")
		content.custom_minimum_size.x = MODAL_BOX_WIDTH
		content.add_theme_constant_override("separation",16)
		overlay.add_theme_stylebox_override("panel",UiTheme.box(DIM_COLOR,DIM_COLOR,0,0,0))
	_pair = null
	_picture = null
	_split = false
	_tall = false
	foot = content
	_margin = MARGIN
	content.custom_minimum_size.x = MODAL_BOX_WIDTH
	for c: Node in content.get_children():
		if c is Control:
			(c as Control).hide()
		c.queue_free()
	title_label.text = heading
	var look: StyleBox = UiTheme.battle_skin("dialog", UiTheme.box(UiTheme.PANEL, UiTheme.GOLD_DARK, 4, 0, 24)) if framed else StyleBoxEmpty.new()
	look.set_content_margin_all(MODAL_PAD if framed else 0)
	look.content_margin_top = MODAL_TOP_PAD
	frame.add_theme_stylebox_override("panel", look)
	overlay.visible = true
	_play_layer.visible = false
	_hero.joystick.release()


## 일시정지 · 전투 정보: 결과 창과 같은 손그림 테에 푸른 보석, 위쪽 날개 문장은 없다
func open_pause(heading: String) -> void:
	_open_painted(heading, Opt.SKY, Color("02071aba"), false)
	content.add_theme_constant_override("separation", 14)
	_opening = _stack.create_tween()
	_opening.tween_property(_stack, "modulate:a", 1.0, 0.14).from(0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func open_result(heading: String, tint: Color) -> void:
	_open_painted(heading, tint, Color("020717b4"), true)


func _open_painted(heading: String, tint: Color, dim: Color, crest: bool) -> void:
	open(heading, false)
	overlay.add_theme_stylebox_override("panel", UiTheme.box(dim, Color.TRANSPARENT, 0, 0, 0))
	_stack.add_theme_constant_override("separation", -78)
	title_label.custom_minimum_size = Vector2(356, 78)
	title_label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	title_label.add_theme_color_override("font_color", Art.IVORY)
	var font := title_label.get_theme_font("font")
	var px := 43
	while px > 20 and font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 333:
		px -= 1
	title_label.add_theme_font_size_override("font_size", px)
	content.custom_minimum_size.x = Art.WIDTH
	content.add_theme_constant_override("separation", 12)
	_margin = RESULT_MARGIN if crest else PAUSE_MARGIN
	var look := StyleBoxEmpty.new()
	look.set_content_margin_all(Art.PAD)
	look.content_margin_top = Art.HEAD
	look.content_margin_bottom = 34
	frame.add_theme_stylebox_override("panel", look)
	_trim = Art.new(tint, crest)
	frame.add_child(_trim)
	frame.move_child(_trim, 0)


func close() -> void:
	overlay.visible = false
	_play_layer.visible = true


func is_open() -> bool:
	return overlay.visible


func show_class_select(classes: Dictionary) -> void:
	open("직업을 고르세요")
	for id: String in classes:
		var def: Dictionary = classes[id]
		var btn := button("%s\n체력 %d · 사거리 %.1f" % [def["name"], def["max_hp"], def["attack"]["range"]])
		btn.pressed.connect(func() -> void:
			close()
			class_chosen.emit(id))
		content.add_child(btn)


func show_fatal(msg: String) -> void:
	open("오류")
	var text := HudKit.label(msg, 24)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(text)
	var lobby := button("로비로", "home", true)
	lobby.pressed.connect(func() -> void: lobby_requested.emit())
	content.add_child(lobby)


## 모달 창의 버튼: 전투 세트 그림(주요 = 금 btn_primary, 일반 = 돌 btn) + 왼쪽 아이콘. 누르면 어두워진다
static func button(text: String, icon_kind: String = "", primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, MODAL_BUTTON_HEIGHT)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", MODAL_BUTTON_FONT)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	b.add_theme_stylebox_override("normal", _btn_look(primary, Color.WHITE))
	b.add_theme_stylebox_override("hover", _btn_look(primary, UiTheme.HOVER_TINT))
	b.add_theme_stylebox_override("pressed", _btn_look(primary, UiTheme.PRESSED_TINT))
	b.add_theme_stylebox_override("disabled", _btn_look(primary, UiTheme.DISABLED_TINT))
	var ink := UiTheme.INK if primary else UiTheme.TEXT
	if primary:
		for color_name: String in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(color_name, ink)
		b.add_theme_constant_override("outline_size", 0)
	if icon_kind != "":
		var icon := IconView.create(icon_kind, MODAL_ICON, ink)
		icon.anchor_top = 0.5
		icon.anchor_bottom = 0.5
		icon.offset_left = MODAL_ICON_LEFT
		icon.offset_right = MODAL_ICON_LEFT + MODAL_ICON
		icon.offset_top = -MODAL_ICON * 0.5
		icon.offset_bottom = MODAL_ICON * 0.5
		b.add_child(icon)
	return b


static func _btn_look(primary: bool, tint: Color) -> StyleBox:
	if primary:
		return UiTheme.battle_skin("btn_primary", UiTheme.box(UiTheme.GOLD * tint, UiTheme.GOLD_DARK, 4), tint)
	return UiTheme.battle_skin("btn", UiTheme.box(UiTheme.PANEL * tint, UiTheme.PANEL_EDGE, 3), tint)


## 창이 열려 있을 때의 배치 구역: 덮개 · 제목 띠 · 판 + 판 안의 줄(누르는 것 · 글자 · 막대)
func zones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append(HudKit.zone("modal", "모달 (뒤 어둡게)", "area", overlay.get_global_rect()))
	out.append(HudKit.zone("modal_title", "제목 띠: %s" % title_label.text, "status", title_label.get_global_rect()))
	out.append(HudKit.zone("modal_panel", "창", "area", frame.get_global_rect()))
	_collect_zones(content, out)
	return out


## 모달 창 안의 줄: 누르는 것(버튼 · 슬라이더 · 스위치)과 글자 · 막대를 구역으로. 버튼 안쪽은 더 들어가지 않는다
func _collect_zones(node: Control, out: Array[Dictionary]) -> void:
	for c: Node in node.get_children():
		var item := c as Control
		if item == null or item.is_queued_for_deletion():
			continue
		var pressable := item is BaseButton or item is Range or item is ToggleSwitch
		if pressable or item is Label or item is GaugeBar:
			var title := item.get_class()
			if item is Button:
				title = (item as Button).text.get_slice("\n", 0)
			elif item is Label:
				title = (item as Label).text
			elif item is ToggleSwitch:
				title = "스위치"
			elif item is Range:
				title = "슬라이더"
			out.append(HudKit.zone("modal_%d" % out.size(), title if title != "" else "카드", "action" if pressable else "status", item.get_global_rect()))
		else:
			_collect_zones(item, out)
