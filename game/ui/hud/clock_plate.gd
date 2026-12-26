## 머리 장식 한가운데의 시계 (docs/HUD_LAYOUT.md 「머리줄」): 보석과 월계잎을 인 판 · 남은 시간 · 그 아래 가는 시간 줄 (금빛 = 지나온 만큼, 진홍 마름모 = 보스가 오는 때).
## 두 날개의 안쪽 끝이 이 판 밑으로 들어가므로 늘 맨 위에 그린다. 이 컨트롤의 네모 = 판의 몸 (보석은 그 위로 나온다).
extends Control

const ART := preload("res://art/ui/battle/crest_clock.png")
## 원화의 자리 (px): 판의 몸 · 늘이는 두 곳의 시작과 끝 (모서리와 월계잎은 지킨다)
const BODY := Rect2(24, 57, 470, 218)
const CUTS: Array[float] = [0.0, 100.0, 155.0, 363.0, 418.0, 518.0]
const IVORY := Color("fff5de")
const RAIL := Color("0c1430")
const DONE := Color("ffcf5c")
const BOSS := Color("ee4350")

var label: Label
## 글자 크기 · 지나온 몫 · 보스가 오는 때 (0 ~ 1, 없으면 음수)
var font_px := 40:
	set(v):
		font_px = v
		_fit()
var gone := 0.0:
	set(v):
		if absf(v - gone) * size.x >= 0.4:
			gone = v
			queue_redraw()
var boss_at := -1.0:
	set(v):
		if v != boss_at:
			boss_at = v
			queue_redraw()
var _length := 0


func _init(words: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label = HudKit.plain(words, font_px, IVORY)
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.10, 0.75))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(label)
	resized.connect(_seat)


func _seat() -> void:
	label.position = Vector2(0.0, size.y * 0.13)
	label.size = Vector2(size.x, size.y * 0.60)
	_fit()
	queue_redraw()


func say(words: String) -> void:
	label.text = words
	if words.length() != _length:
		_fit()


## 자릿수가 늘면 (결전의 "+1:05") 판 안쪽 폭의 칠 할에 맞춰 줄인다
func _fit() -> void:
	_length = label.text.length()
	var px := font_px
	label.add_theme_font_size_override("font_size", px)
	while size.x > 40.0 and px > HudKit.MIN_FONT and HudKit.text_width(label) > size.x * 0.72:
		px -= 1
		label.add_theme_font_size_override("font_size", px)


## 좁은 시계는 민무늬 토막을 누르지 않고 그만큼만 잘라 쓴다 (누르면 흐려진다)
func _draw() -> void:
	var s := size.y / BODY.size.y
	var from := -BODY.position.x * s
	var room := size.x + (CUTS[5] - BODY.size.x) * s
	var fixed := (CUTS[1] - CUTS[0] + CUTS[3] - CUTS[2] + CUTS[5] - CUTS[4]) * s
	var give := (room - fixed) * 0.5
	for i: int in 5:
		var part := CUTS[i + 1] - CUTS[i]
		var wide := give if i % 2 == 1 else part * s
		draw_texture_rect_region(ART, Rect2(from, -BODY.position.y * s, wide, ART.get_height() * s), Rect2(CUTS[i], 0.0, minf(part, wide / s), ART.get_height()))
		from += wide
	_draw_rail()


func _draw_rail() -> void:
	var wide := size.x * 0.58
	var from := Vector2((size.x - wide) * 0.5, size.y * 0.77)
	var now := from + Vector2(wide * clampf(gone, 0.0, 1.0), 0.0)
	draw_line(from, from + Vector2(wide, 0.0), RAIL, 5.0, true)
	draw_line(from + Vector2(0.0, 0.8), from + Vector2(wide, 0.8), Color("33457c"), 2.6, true)
	draw_line(from, now, DONE, 3.4, true)
	if boss_at >= 0.0:
		var at := from + Vector2(wide * minf(boss_at, 1.0), 0.0)
		for step: Array in [[7.0, Color("0a0e20")], [5.6, BOSS], [2.4, Color("ffc0b4")]]:
			var r := float(step[0])
			draw_colored_polygon(PackedVector2Array([at + Vector2.UP * r, at + Vector2.RIGHT * r, at + Vector2.DOWN * r, at + Vector2.LEFT * r]), step[1])
	draw_circle(now, 4.6, Color("0a0e20"), true, -1.0, true)
	draw_circle(now, 3.6, Color("fff3cf"), true, -1.0, true)
