## 공통 디자인: 색·글자 크기·버튼/패널/막대 모양을 Theme 하나로. 화면 루트에 theme 으로 걸면 자식이 모두 따른다.
## 키 아트(art/concept/opening_a.png → 로비 배경 art/ui/lobby_bg.jpg)의 밤하늘 남보라 + 마법진 하늘색 + 금색 강조에서 색을 땄다.
## 그림 테두리(skin): art/ui/kit/<이름>.png + kit.json(9분할 여백)이 있으면 그 그림, 없으면 코드로 그린 둥근 상자.
## 이름: panel · button(금 입힌 주요) · button_dark(양피지 일반) · chip(재화·배지) · tab_cell / tab_cell_active(하단 탭 칸).
## 글꼴: art/fonts/Jua-Regular.ttf (SIL OFL, art/fonts/OFL.txt) + 두꺼운 외곽선. tools/art/gen_ui.py 로 만들거나 산 UI 팩을 같은 이름으로 넣는다.
class_name UiTheme
extends RefCounted

const INK := Color(0.07, 0.06, 0.16)
const PANEL := Color(0.11, 0.1, 0.24, 0.9)
const PANEL_EDGE := Color(0.36, 0.33, 0.62)
const ACCENT := Color(0.38, 0.88, 1.0)
const GOLD := Color(1.0, 0.82, 0.32)
const GOLD_DARK := Color(0.62, 0.42, 0.08)
const TEXT := Color(0.96, 0.95, 1.0)
const TEXT_DIM := Color(0.7, 0.68, 0.85)
const DANGER := Color(1.0, 0.38, 0.38)
const DISABLED := Color(0.25, 0.24, 0.32, 0.9)
## 양피지(밝은 패널) 위 글자: 진한 갈색, 외곽선 없음
const PAPER_TEXT := Color(0.27, 0.16, 0.07)
const PAPER_DIM := Color(0.42, 0.29, 0.16)
const PAPER_ACCENT := Color(0.62, 0.2, 0.08)
const RADIUS := 18
const FONT_SIZE := 26
const TITLE_SIZE := 64
const HEADING_SIZE := 36
const SMALL_SIZE := 20
const BUTTON_HEIGHT := 96.0
const OUTLINE := 8
const FONT_PATH := "res://art/fonts/Jua-Regular.ttf"
## 슬라이더 막대 두께의 절반 (StyleBox 안쪽 여백이 곧 막대 두께)
const SLIDER_THICKNESS := 5

const KIT_DIR := "res://art/ui/kit/"
const KIT_META_FILE := "kit.json"
const HOVER_TINT := Color(1.12, 1.12, 1.12)
const PRESSED_TINT := Color(0.82, 0.82, 0.86)
const DISABLED_TINT := Color(0.5, 0.5, 0.58, 0.9)
const SKIN_PADDING := 14
## 패널 그림 테두리 두께 대비 안쪽 여백 비율 (글자가 돌 테두리 위에 올라타지 않게)
const PANEL_INSET := 0.95

## kit.json 내용 (그림 이름 → { margin_x, margin_y }). 처음 쓸 때 한 번 읽는다 (Object 가 아니라 정적 보관해도 종료 때 새지 않음).
static var _kit: Dictionary = {}
static var _kit_loaded := false
## 테두리 그림 폴더 (스타일 시안 비교처럼 다른 세트를 잠깐 끼울 때 use_kit 으로 바꾼다)
static var kit_dir := KIT_DIR


static func use_kit(dir: String) -> void:
	kit_dir = dir if dir.ends_with("/") else dir + "/"
	_kit_loaded = false


## 화면마다 새로 만든다 (Theme 을 정적으로 붙잡아 두면 앱 종료 때 해제되지 않은 객체로 남는다). 그림은 ResourceLoader 가 캐시.
static func get_theme() -> Theme:
	return _build()


## 그림 테두리 하나. 그림이 없으면 null → 부르는 쪽이 코드 모양으로 대신한다.
static func skin(skin_name: String, tint: Color = Color.WHITE) -> StyleBoxTexture:
	if not _kit_loaded:
		_kit_loaded = true
		var meta_path := kit_dir + KIT_META_FILE
		var meta: Variant = JsonIO.read(meta_path)["data"] if FileAccess.file_exists(meta_path) else null
		_kit = meta if meta is Dictionary else {}
	var path := kit_dir + skin_name + ".png"
	if not _kit.has(skin_name) or not ResourceLoader.exists(path):
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = load(path) as Texture2D
	var meta: Dictionary = _kit[skin_name]
	var mx := float(meta.get("margin_x", 0))
	var my := float(meta.get("margin_y", 0))
	sb.texture_margin_left = mx
	sb.texture_margin_right = mx
	sb.texture_margin_top = my
	sb.texture_margin_bottom = my
	sb.set_content_margin_all(SKIN_PADDING)
	sb.modulate_color = tint
	return sb


## 그림 테두리가 있으면 그것, 없으면 코드 모양
static func skin_or(skin_name: String, fallback: StyleBox, tint: Color = Color.WHITE) -> StyleBox:
	var sb := skin(skin_name, tint)
	return sb if sb != null else fallback


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	if ResourceLoader.exists(FONT_PATH):
		t.default_font = load(FONT_PATH) as Font
	for type: String in ["Label", "Button", "CheckButton"]:
		t.set_color("font_color", type, TEXT)
		t.set_color("font_outline_color", type, INK)
		t.set_constant("outline_size", type, OUTLINE)
	t.set_color("font_disabled_color", "Button", TEXT_DIM)
	t.set_color("font_pressed_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", TEXT)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_stylebox("normal", "Button", skin_or("button_dark", box(PANEL, PANEL_EDGE, 3)))
	t.set_stylebox("hover", "Button", skin_or("button_dark", box(PANEL.lightened(0.08), ACCENT, 3), HOVER_TINT))
	t.set_stylebox("pressed", "Button", skin_or("button_dark", box(PANEL.darkened(0.2), ACCENT, 3), PRESSED_TINT))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", skin_or("button_dark", box(DISABLED, Color(0.35, 0.34, 0.45), 3), DISABLED_TINT))
	var panel_skin := skin("panel")
	var panel: StyleBox = box(PANEL, PANEL_EDGE, 3, 24)
	if panel_skin != null:
		panel = panel_skin
		panel_skin.content_margin_left = panel_skin.texture_margin_left * PANEL_INSET
		panel_skin.content_margin_right = panel_skin.texture_margin_right * PANEL_INSET
		panel_skin.content_margin_top = panel_skin.texture_margin_top * PANEL_INSET
		panel_skin.content_margin_bottom = panel_skin.texture_margin_bottom * PANEL_INSET
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 0, 0, 8))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, Color(0, 0, 0, 0), 0, 0, 8))
	t.set_stylebox("slider", "HSlider", box(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 0, SLIDER_THICKNESS, 6))
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT, Color(0, 0, 0, 0), 0, SLIDER_THICKNESS, 6))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT.lightened(0.2), Color(0, 0, 0, 0), 0, SLIDER_THICKNESS, 6))
	return t


## 주요 행동 버튼(출전!, 다시 하기)용 금색 모양
static func primary(b: Button) -> void:
	b.add_theme_stylebox_override("normal", skin_or("button", box(GOLD, GOLD_DARK, 4)))
	b.add_theme_stylebox_override("hover", skin_or("button", box(GOLD.lightened(0.12), GOLD_DARK, 4), HOVER_TINT))
	b.add_theme_stylebox_override("pressed", skin_or("button", box(GOLD.darkened(0.15), GOLD_DARK, 4), PRESSED_TINT))
	b.add_theme_stylebox_override("disabled", skin_or("button", box(DISABLED, GOLD_DARK, 4), DISABLED_TINT))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_constant_override("outline_size", 0)


static func box(fill: Color, edge: Color, border: int, padding: int = 14, radius: int = RADIUS) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(padding)
	s.anti_aliasing = true
	return s


static func label(text: String, size: int = FONT_SIZE, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 패널 안 글자: 패널 그림(양피지)이 있으면 진한 갈색·외곽선 없음, 없으면(어두운 기본 패널) 흰 글자 + 외곽선
static func panel_label(text: String, size: int = FONT_SIZE, tone: String = "text") -> Label:
	var paper := has_paper_panel()
	var colors := { "text": PAPER_TEXT if paper else TEXT, "dim": PAPER_DIM if paper else TEXT_DIM, "accent": PAPER_ACCENT if paper else GOLD }
	var l := label(text, size, colors.get(tone, colors["text"]))
	if paper:
		l.add_theme_constant_override("outline_size", 0)
	return l


static func has_paper_panel() -> bool:
	return skin("panel") != null


static func button(text: String, height: float = BUTTON_HEIGHT) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	return b
