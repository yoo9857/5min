## 공통 디자인: 색·글자 크기·버튼/패널/막대 모양을 Theme 하나로. 화면 루트에 theme 으로 걸면 자식이 모두 따른다.
## 키 아트(art/concept/opening_a.png → 로비 배경 art/ui/lobby_bg.jpg)의 밤하늘 남보라 + 마법진 하늘색 + 금색 강조에서 색을 땄다.
## 그림 테두리(skin): art/ui/kit/<이름>.png + kit.json(9분할 여백)이 있으면 그 그림, 없으면 코드로 그린 둥근 상자.
## 이름: panel · button(금 입힌 주요) · button_dark(양피지 일반) · chip(재화·배지) · tab_cell / tab_cell_active(하단 탭 칸).
## 전투 HUD 는 따로 뽑은 세트(art/ui/kit_battle/, battle_skin · battle_texture)를 쓴다: 기술 버튼 ring · 보급 카드 card · 모달 창 dialog · ribbon · btn · btn_primary. 머리줄과 건설 터는 hud_plate.gd · build_yard.gd (art/ui/battle/).
## 세트 목록 · 지시문 · 쓰는 곳은 art/ui/prompts.json 의 battle_kit, 화면 배치는 docs/HUD_LAYOUT.md. 린트(ui-kit)가 그림 · kit.json · 코드가 부르는 이름을 맞춰 본다.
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
const HEADING_SIZE := 36
const SMALL_SIZE := 20
const BUTTON_HEIGHT := 96.0
const OUTLINE := 8
const FONT_PATH := "res://art/fonts/Jua-Regular.ttf"
## 슬라이더 막대 두께의 절반 (StyleBox 안쪽 여백이 곧 막대 두께)
const SLIDER_THICKNESS := 5

const KIT_DIR := "res://art/ui/kit/"
const BATTLE_KIT_DIR := "res://art/ui/kit_battle/"
const KIT_META_FILE := "kit.json"
const HOVER_TINT := Color(1.12, 1.12, 1.12)
const PRESSED_TINT := Color(0.82, 0.82, 0.86)
const DISABLED_TINT := Color(0.5, 0.5, 0.58, 0.9)
const SKIN_PADDING := 14
## 눌린 상태 그림이 따로 있는 세트 조각 (art/ui/prompts.json kit 의 <이름>_pressed)
const PRESSED_SKINS: Array[String] = ["button_pressed", "button_dark_pressed", "tab_cell_pressed"]
## 패널 그림 테두리 두께 대비 안쪽 여백 비율 (글자가 돌 테두리 위에 올라타지 않게)
const PANEL_INSET := 0.95

## 폴더 → kit.json 내용 (그림 이름 → { margin_x, margin_y }). 폴더마다 처음 쓸 때 한 번 읽는다 (Object 가 아니라 정적 보관해도 종료 때 새지 않음).
static var _kits: Dictionary = {}
## 경로 → 테두리 그림 (없으면 null). 한 번 읽으면 붙들어 둔다: 창을 닫아 마지막 사용처가 사라지면 그림이 풀려,
## 다시 열 때마다 디스크에서 다시 풀었다 (테두리 하나 약 5ms — 전투 창을 열 때마다 수십 ms, docs/PERFORMANCE.md). 그림을 바꾸면 clear_cache
static var _textures: Dictionary = {}
## 엔진 기본 테마에 넣어 둔 글꼴의 언어 (_ground)
static var _grounded := ""


## 개발 중 테두리 그림이 바뀌었을 때 (Boot._on_dev_reload)
static func clear_cache() -> void:
	_kits.clear()
	_textures.clear()


static func _texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[path]


## 화면마다 새로 만든다 (Theme 을 정적으로 붙잡아 두면 앱 종료 때 해제되지 않은 객체로 남는다). 그림은 ResourceLoader 가 캐시.
static func get_theme() -> Theme:
	return _build()


static func _kit_meta(dir: String) -> Dictionary:
	if not _kits.has(dir):
		var meta_path := dir + KIT_META_FILE
		var meta: Variant = JsonIO.read(meta_path)["data"] if FileAccess.file_exists(meta_path) else null
		_kits[dir] = meta if meta is Dictionary else {}
	return _kits[dir]


## 그림 테두리 하나 (dir 을 비우면 지금 키트 폴더). 그림이 없으면 null → 부르는 쪽이 코드 모양으로 대신한다.
static func skin(skin_name: String, tint: Color = Color.WHITE, dir: String = "") -> StyleBoxTexture:
	var from := KIT_DIR if dir == "" else dir
	var kit := _kit_meta(from)
	var tex := _texture(from + skin_name + ".png") if kit.has(skin_name) else null
	if tex == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	var meta: Dictionary = kit[skin_name]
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
## 눌린 상태의 모습: 세트에 <이름>_pressed 그림이 있으면 그것(PRESSED_SKINS), 없으면 보통 그림을 어둡게
static func pressed_skin(skin_name: String, fallback: StyleBox) -> StyleBox:
	var sunk := skin(skin_name + "_pressed") if (skin_name + "_pressed") in PRESSED_SKINS else null
	return sunk if sunk != null else skin_or(skin_name, fallback, PRESSED_TINT)


static func skin_or(skin_name: String, fallback: StyleBox, tint: Color = Color.WHITE) -> StyleBox:
	var sb := skin(skin_name, tint)
	return sb if sb != null else fallback


## 전투 HUD 세트의 그림 테두리 (없으면 코드 모양)
static func battle_skin(skin_name: String, fallback: StyleBox, tint: Color = Color.WHITE) -> StyleBox:
	var sb := skin(skin_name, tint, BATTLE_KIT_DIR)
	return sb if sb != null else fallback


## 전투 HUD 세트의 통짜 그림 (9분할 없이 그리는 둥근 기술 버튼 테). 없으면 null
static func battle_texture(skin_name: String) -> Texture2D:
	return _texture(BATTLE_KIT_DIR + skin_name + ".png") if _kit_meta(BATTLE_KIT_DIR).has(skin_name) else null


## 그 언어의 글꼴: 기본 글꼴(한글 · 라틴) + 그 언어의 보조 글꼴들 (balance.json fonts.extra.<언어>, 없으면 기본 글꼴만).
## 보조 글꼴을 붙이면 줄 높이가 그 글꼴만큼 커진다 → 필요한 언어에만 붙인다 (한국어 · 영어 화면의 배치는 그대로).
## 일본어 · 중국어는 같은 한자를 다르게 그리므로 언어마다 보조 글꼴 순서가 다르다 (중국어 = 중국어 글꼴 먼저).
## 없는 파일은 건너뛴다 (경고 한 번) → 글꼴이 하나도 없으면 엔진 기본 글꼴.
static func font_for(locale: String) -> Font:
	var base_path := str(GameDB.bal("fonts.base", FONT_PATH))
	if not ResourceLoader.exists(base_path):
		GameLog.warn_once("font:" + base_path, "UiTheme", "기본 글꼴 없음 '%s' → 엔진 기본 글꼴" % base_path)
		return null
	var font := FontVariation.new()
	font.base_font = load(base_path) as Font
	var extra: Dictionary = GameDB.bal("fonts.extra", {})
	var paths: Array = extra.get(locale.get_slice("_", 0), [])
	var chain: Array[Font] = []
	for path: Variant in paths:
		if ResourceLoader.exists(str(path)):
			chain.append(load(str(path)) as Font)
		else:
			GameLog.warn_once("font:" + str(path), "UiTheme", "보조 글꼴 없음 '%s' → 그 글꼴의 글자는 네모로 나올 수 있다" % str(path))
	font.fallbacks = chain
	return font


## 글자 칸은 화면에 끼워질 때 우리 테마를 받기 전에 엔진 기본 글꼴로 먼저 한 번 배치된다. 그 글꼴(영문)에는 한글 · 가나 · 한자가 없어
## 글자마다 기기의 글꼴을 뒤졌다: 칸 하나 0.7ms, 영문은 0.07ms. 그래서 기본 자리에도 우리 글꼴을 넣는다. 언어가 바뀔 때만 (넣으면 떠 있는 화면이 모두 다시 배치된다)
static func _ground(font: Font) -> void:
	var locale := TranslationServer.get_locale()
	if font != null and _grounded != locale:
		_grounded = locale
		ThemeDB.get_default_theme().default_font = font


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	t.default_font = font_for(TranslationServer.get_locale())
	_ground(t.default_font)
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
	t.set_stylebox("pressed", "Button", pressed_skin("button_dark", box(PANEL.darkened(0.2), ACCENT, 3)))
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
	b.add_theme_stylebox_override("pressed", pressed_skin("button", box(GOLD.darkened(0.15), GOLD_DARK, 4)))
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
