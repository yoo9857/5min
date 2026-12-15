## 전투 HUD 의 공용 꾸밈과 값 (game/ui/hud/*.gd 가 함께 쓴다). 상태가 없는 도우미만 둔다.
## 글자 = 검은 테 두른 가운데 정렬, 알약 = 전장 위에 뜨는 작은 글자의 어두운 판, 구역 = layout_zones 한 칸.
class_name HudKit
extends RefCounted

const MARGIN := 20.0
## 머리줄 격자의 줄 사이 (안내 띠 · 경고 화살표도 이 간격을 쓴다)
const ROW_GAP := 6.0
const GOLD_COLOR := Color(1.0, 0.85, 0.3)
const NOTICE_COLOR := Color(1.0, 0.66, 0.58)
const PILL_COLOR := Color(0.05, 0.04, 0.12, 0.74)
const PILL_EDGE := Color(0.62, 0.42, 0.08, 0.8)
const PILL_PAD := 16
## 글자를 칸에 맞춰 줄일 때의 가장 작은 크기 (전투 정보 표 · 안내 띠)
const MIN_FONT := 12
const TOWER_ICON := "res://art/sprites/tower_%s/frame_00.png"


static func label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 전장 위에 뜨는 작은 글자: 어두운 알약 판 + 청동 테 (풀밭 · 길 위에서도 읽히게). 글자 길이만큼만 차지한다
static func pill(text: String, size: int) -> Label:
	var l := label(text, size)
	var plate := UiTheme.battle_skin("pill", UiTheme.box(PILL_COLOR, PILL_EDGE, 2, 4, 16))
	plate.set_content_margin_all(4)
	plate.content_margin_left = PILL_PAD
	plate.content_margin_right = PILL_PAD
	l.add_theme_stylebox_override("normal", plate)
	l.visible = text != ""
	return l


static func button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 120)
	b.add_theme_font_size_override("font_size", 28)
	return b


static func set_bar(bar: GaugeBar, current: float, maximum: float) -> void:
	bar.max_value = maxf(1.0, maximum)
	bar.value = clampf(current, 0.0, bar.max_value)


static func text_width(l: Label) -> float:
	return l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + l.get_theme_constant("outline_size")


## 배치 구역 한 칸 (Hud.layout_zones): { id, name, group, rect }
static func zone(id: String, title: String, group: String, rect: Rect2) -> Dictionary:
	return { "id": id, "name": title, "group": group, "rect": rect }
