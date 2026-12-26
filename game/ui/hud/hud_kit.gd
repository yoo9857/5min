## 전투 HUD 의 공용 꾸밈과 값 (game/ui/hud/*.gd 가 함께 쓴다). 상태가 없는 도우미만 둔다.
## 글자 = 검은 테 두른 가운데 정렬, 쪽지(pill) = 전장 위에 뜨는 작은 글자의 천 판 (HudPlate), 구역 = layout_zones 한 칸.
class_name HudKit
extends RefCounted

const MARGIN := 20.0
## 머리줄 격자의 줄 사이 (안내 띠 · 경고 화살표도 이 간격을 쓴다)
const ROW_GAP := 6.0
const GOLD_COLOR := Color(1.0, 0.85, 0.3)
const NOTICE_COLOR := Color(1.0, 0.66, 0.58)
const PILL_PAD := 22
## 글자를 칸에 맞춰 줄일 때의 가장 작은 크기 (전투 정보 표 · 안내 띠)
const MIN_FONT := 12
const GOLD_PLAIN_BELOW := 100000
const MAN := 10000
const EOK := 100000000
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


## 판 위의 글자: 바탕이 어두워 테두리가 필요 없다
static func plain(text: String, size: int, tone: Color) -> Label:
	var l := label(text, size)
	l.add_theme_color_override("font_color", tone)
	l.add_theme_constant_override("outline_size", 0)
	return l


## 12480 → "12,480"
static func comma(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	for i: int in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return "-" + out if n < 0 else out


## 골드를 명판 폭 안에 들어가는 글자로 (버림): 10만 미만은 쉼표로 다. 그 위는 그 언어의 큰 단위로 — 만 · 억 (99.9만 · 1234만 · 1.2억), 영어는 K · M (999K · 12.3M)
static func gold(amount: int) -> String:
	var n := maxi(0, amount)
	if n < GOLD_PLAIN_BELOW:
		return comma(n)
	var small := MAN
	var large := EOK
	if TranslationServer.get_locale().begins_with("en"):
		small = 1000
		large = 1000000
	if n >= large:
		return "%d.%d%s" % [n / large, n % large * 10 / large, T.t("num.large")]
	if n >= small * (1000 if small == MAN else 100):
		return "%d%s" % [n / small, T.t("num.small")]
	return "%d.%d%s" % [n / small, n % small * 10 / small, T.t("num.small")]


## 전장 위에 뜨는 작은 글자: 머리줄과 같은 천 쪽지 (풀밭 · 길 위에서도 읽히게). 글자 길이만큼만 차지한다
static func pill(text: String, size: int) -> Label:
	var l := plain(text, size, Color("fff5de"))
	l.add_theme_stylebox_override("normal", HudPlate.new("navy", Vector2(PILL_PAD, 6), 0.72))
	l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
