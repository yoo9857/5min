## 전투 HUD 의 창 틀 (Hud 가 조립한다). 창 안의 내용은 HudUpgradeSheet · HudPauseSheet · HudDetailsSheet · HudResultSheet 가 채운다.
## 모달(카드·일시정지·결과)이 열리면 뒤를 어둡게 덮고 안내·경고·타워 버튼·조이스틱을 숨긴다 (어두운 덮개만 화면 끝까지, 안전 영역 무시).
## 모달 창 = 제목 띠(ribbon)가 위에 걸친 돌 테 판(dialog) + 전투 세트 버튼(btn_primary 주요 · btn 일반, 왼쪽에 아이콘). 보급 카드만 판 없이 카드를 바로 띄운다.
## 창의 버튼 결과는 이 틀의 신호로 모이고, Hud 가 같은 이름의 자기 신호로 넘긴다.
class_name HudModal
extends RefCounted

signal class_chosen(class_id: String)
signal upgrade_chosen(card: Dictionary)
signal restart_requested
signal lobby_requested
signal resume_requested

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
const DIVIDER_COLOR := Color(1.0, 0.82, 0.32, 0.35)
const STAT_FILL := Color(0, 0, 0, 0.32)
const STAT_VALUE_FONT := 34
const STAT_NAME_FONT := 20

## 어두운 덮개(화면 전체) · 제목 띠 · 돌 테 판 · 판 안의 내용 줄
var overlay: PanelContainer
var title_label: Label
var frame: PanelContainer
var content: VBoxContainer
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
	overlay.add_child(center)
	var stack := VBoxContainer.new()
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
	title_label.add_theme_stylebox_override("normal", ribbon)
	stack.add_child(title_label)
	frame = PanelContainer.new()
	stack.add_child(frame)
	content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(MODAL_BOX_WIDTH, 0)
	content.add_theme_constant_override("separation", 16)
	frame.add_child(content)


## 모달을 연다: 제목은 띠에, 내용은 content 에. framed = 돌 테 판 위에 (보급 카드처럼 스스로 판인 내용은 false)
func open(heading: String, framed: bool = true) -> void:
	for c: Node in content.get_children():
		c.queue_free()
	title_label.text = heading
	var look: StyleBox = UiTheme.battle_skin("dialog", UiTheme.box(UiTheme.PANEL, UiTheme.GOLD_DARK, 4, 0, 24)) if framed else StyleBoxEmpty.new()
	look.set_content_margin_all(MODAL_PAD if framed else 0)
	look.content_margin_top = MODAL_TOP_PAD
	frame.add_theme_stylebox_override("panel", look)
	overlay.visible = true
	_play_layer.visible = false
	_hero.joystick.release()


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


## 다시 하기 + 로비로. 결과 화면에서는 다시 하기가 주요 행동(금색, 한 줄씩), 일시정지에서는 계속하기가 주요라 둘을 한 줄에 나란히.
func add_exit_buttons(again_is_primary: bool) -> void:
	var again := button("다시 하기", "retry", again_is_primary)
	again.pressed.connect(func() -> void: restart_requested.emit())
	var lobby := button("로비로", "home")
	lobby.pressed.connect(func() -> void: lobby_requested.emit())
	if again_is_primary:
		content.add_child(again)
		content.add_child(lobby)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(again)
	row.add_child(lobby)
	content.add_child(row)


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


## 가운데 글자를 낀 금빛 구분선 (모달 창의 묶음 나누기)
static func divider(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for part: int in 3:
		if part == 1:
			var caption := HudKit.label(text, MODAL_NOTE_FONT)
			caption.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
			row.add_child(caption)
			continue
		var line := ColorRect.new()
		line.color = DIVIDER_COLOR
		line.custom_minimum_size = Vector2(0, 2)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(line)
	return row


## 결과 화면의 기록 한 칸: 값(크게, 금색) 위 · 이름(작게) 아래
static func stat(title: String, value: String, value_font: int = STAT_VALUE_FONT) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel", UiTheme.box(STAT_FILL, DIVIDER_COLOR, 1, 12, 14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	cell.add_child(box)
	var number := HudKit.label(value, value_font)
	number.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
	box.add_child(number)
	var caption := HudKit.label(title, STAT_NAME_FONT)
	caption.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	box.add_child(caption)
	return cell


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
