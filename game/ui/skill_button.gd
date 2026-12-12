## 기술 버튼 (둥근 돌 테 + 금 테두리). 기술이 없으면 빈 칸(흐린 번호), 있으면 이름 · 쿨타임 부채꼴 + 남은 초.
## 시전 중(set_cast)에는 둘레를 밝은 금색 고리가 12시부터 시계 방향으로 차오른다 — 다 차면 발동.
## 누르면 pressed_slot(slot). 터치는 GUI 가 먼저 받으므로 조이스틱(_unhandled_input)과 겹치지 않는다.
class_name SkillButton
extends Control

signal pressed_slot(slot: int)

const BASE := Color(0.1, 0.09, 0.2, 0.82)
const BASE_DOWN := Color(0.22, 0.2, 0.4, 0.92)
const RIM := Color(0.36, 0.33, 0.62)
const EMPTY_TEXT := Color(0.7, 0.68, 0.85, 0.7)
const COOL := Color(0, 0, 0, 0.62)
const RIM_WIDTH := 5.0
const INNER_RIM := 0.86
const LABEL_SHARE := 0.2
const COUNT_SHARE := 0.34
const ARC_STEPS := 48
const CAST_RING := Color(1.0, 0.9, 0.45)
const CAST_WIDTH := 9.0

var slot := 0
var _title := ""
var _icon: Texture2D
var _tint := UiTheme.GOLD
var _remain := 0.0
var _total := 0.0
var _down := false
var _cast_done := 0.0
var _cast_total := 0.0


static func create(p_slot: int, diameter: float) -> SkillButton:
	var b := SkillButton.new()
	b.slot = p_slot
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.size = b.custom_minimum_size
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	return b


## 기술을 끼운다. title 이 비면 빈 칸으로 돌아간다
func set_skill(title: String, icon: Texture2D = null, tint: Color = UiTheme.GOLD) -> void:
	_title = title
	_icon = icon
	_tint = tint
	queue_redraw()


func set_cooldown(remain: float, total: float) -> void:
	_remain = maxf(0.0, remain)
	_total = maxf(0.0, total)
	queue_redraw()


## 시전 진행 (done / total 초). total 이 0 이면 고리를 지운다
func set_cast(done: float, total: float) -> void:
	_cast_done = maxf(0.0, done)
	_cast_total = maxf(0.0, total)
	queue_redraw()


func is_casting() -> bool:
	return _cast_total > 0.0


func is_empty() -> bool:
	return _title == ""


func is_ready() -> bool:
	return not is_empty() and _remain <= 0.0


func _gui_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var click := event as InputEventMouseButton
	var is_press := (touch != null and touch.pressed) or (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT)
	var is_release := (touch != null and not touch.pressed) or (click != null and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT)
	if is_press and _inside(touch.position if touch != null else click.position):
		_down = true
		accept_event()
		queue_redraw()
	elif is_release and _down:
		_down = false
		accept_event()
		queue_redraw()
		pressed_slot.emit(slot)


func _inside(at: Vector2) -> bool:
	return at.distance_to(size * 0.5) <= size.x * 0.5


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - RIM_WIDTH * 0.5
	var edge := RIM if is_empty() else _tint
	draw_circle(c, r, BASE_DOWN if _down else BASE)
	draw_arc(c, r, 0.0, TAU, ARC_STEPS, UiTheme.INK, RIM_WIDTH + 4.0, true)
	draw_arc(c, r, 0.0, TAU, ARC_STEPS, edge, RIM_WIDTH, true)
	draw_arc(c, r * INNER_RIM, 0.0, TAU, ARC_STEPS, Color(edge, 0.35), 2.0, true)
	if _cast_total > 0.0:
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(_cast_done / _cast_total, 0.0, 1.0), ARC_STEPS, CAST_RING, CAST_WIDTH, true)
	var font := get_theme_default_font()
	if is_empty():
		_text(font, "기술 %d" % (slot + 1), c, int(size.x * LABEL_SHARE), EMPTY_TEXT)
		return
	if _icon != null:
		var side := r * 1.3
		draw_texture_rect(_icon, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)), false)
	else:
		_text(font, _title, c, int(size.x * LABEL_SHARE), UiTheme.TEXT)
	if _remain > 0.0 and _total > 0.0:
		var pts := PackedVector2Array([c])
		var sweep := TAU * clampf(_remain / _total, 0.0, 1.0)
		for i: int in ARC_STEPS + 1:
			var a := -PI * 0.5 - sweep * i / ARC_STEPS
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, COOL)
		_text(font, str(ceili(_remain)), c, int(size.x * COUNT_SHARE), UiTheme.TEXT)


func _text(font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
	var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at := center + Vector2(-extent.x * 0.5, extent.y * 0.3)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, UiTheme.INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
