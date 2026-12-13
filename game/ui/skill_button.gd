## 장착한 기술만 둥근 돌 테 안에 표시한다. 빈 자리와 원 바깥은 전장 조작에 쓴다.
## 시전 중(set_cast)에는 둘레를 밝은 금색 고리가 12시부터 시계 방향으로 차오른다 — 다 차면 발동.
## 테는 전투 HUD 세트의 둥근 그림(ring)이 있으면 그 위에 색 고리만 얹고, 없으면 코드로 그린 원.
## 누르면 pressed_slot(slot). 터치는 GUI 가 먼저 받으므로 조이스틱(_unhandled_input)과 겹치지 않는다.
class_name SkillButton
extends Control

signal pressed_slot(slot: int)

const BASE := Color(0.1, 0.09, 0.2, 0.82)
const BASE_DOWN := Color(0.22, 0.2, 0.4, 0.92)
const RIM := Color(0.36, 0.33, 0.62)
const DOWN_TINT := Color(0.8, 0.8, 0.86)
const RING_INNER := 0.8
const TINT_WIDTH := 3.0
const COOL := Color(0.04, 0.04, 0.12, 0.74)
const RIM_WIDTH := 5.0
const INNER_RIM := 0.86
const LABEL_SHARE := 0.23
const COUNT_SHARE := 0.33
const ARC_STEPS := 48
const CAST_RING := Color(1.0, 0.9, 0.45)
const CAST_WIDTH := 6.0

var slot := 0
var _title := ""
var _icon: Texture2D
var _tint := UiTheme.GOLD
var _remain := 0.0
var _total := 0.0
var _down := false
var _finger := -1
var _cast_done := 0.0
var _cast_total := 0.0
var _ring: Texture2D


static func create(p_slot: int, diameter: float) -> SkillButton:
	var b := SkillButton.new()
	b.slot = p_slot
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.size = b.custom_minimum_size
	b.visible = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b._ring = UiTheme.battle_texture("ring")
	return b


## 기술을 끼운다. title 이 비면 빈 칸으로 돌아간다
func set_skill(title: String, icon: Texture2D = null, tint: Color = UiTheme.GOLD) -> void:
	_title = title
	_icon = icon
	_tint = tint
	_down = false
	_sync_state()


func set_cooldown(remain: float, total: float) -> void:
	_remain = maxf(0.0, remain)
	_total = maxf(0.0, total)
	_sync_state()


## 시전 진행 (done / total 초). total 이 0 이면 고리를 지운다
func set_cast(done: float, total: float) -> void:
	_cast_done = maxf(0.0, done)
	_cast_total = maxf(0.0, total)
	_sync_state()


func _sync_state() -> void:
	visible = not is_empty()
	mouse_filter = Control.MOUSE_FILTER_IGNORE if is_empty() else Control.MOUSE_FILTER_STOP
	if not is_ready():
		_down = false
	queue_redraw()


func is_casting() -> bool:
	return _cast_total > 0.0


func is_empty() -> bool:
	return _title == ""


func is_ready() -> bool:
	return not is_empty() and not is_casting() and _remain <= 0.0


func _gui_input(event: InputEvent) -> void:
	if not is_ready():
		return
	var touch := event as InputEventScreenTouch
	var click := event as InputEventMouseButton
	if touch == null and (click == null or click.button_index != MOUSE_BUTTON_LEFT):
		return
	var finger := touch.index if touch != null else -1
	var at := touch.position if touch != null else click.position
	if event.is_pressed() and not _down and _has_point(at):
		_finger = finger
		_down = true
		accept_event()
		queue_redraw()
	elif not event.is_pressed() and _down and finger == _finger:
		_down = false
		accept_event()
		queue_redraw()
		if not event.is_canceled() and _has_point(at):
			pressed_slot.emit(slot)


func _has_point(point: Vector2) -> bool:
	return point.distance_to(size * 0.5) <= minf(size.x, size.y) * 0.5


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - RIM_WIDTH * 0.5
	var font := get_theme_default_font()
	var edge := RIM if _remain > 0.0 else _tint
	draw_circle(c + Vector2(0, 4), r + 2.0, Color(0.09, 0.04, 0.02, 0.46), true, -1.0, true)
	if _ring != null:
		draw_texture_rect(_ring, Rect2(Vector2.ZERO, size), false, DOWN_TINT if _down else Color.WHITE)
		draw_arc(c, r * RING_INNER, 0.0, TAU, ARC_STEPS, Color(edge, 0.9), TINT_WIDTH, true)
		r *= RING_INNER
	else:
		draw_circle(c, r, BASE_DOWN if _down else BASE)
		draw_arc(c, r, 0.0, TAU, ARC_STEPS, UiTheme.INK, RIM_WIDTH + 4.0, true)
		draw_arc(c, r, 0.0, TAU, ARC_STEPS, edge, RIM_WIDTH, true)
		draw_arc(c, r * INNER_RIM, 0.0, TAU, ARC_STEPS, Color(edge, 0.35), 2.0, true)
	if is_casting():
		var tip := -PI * 0.5 + TAU * clampf(_cast_done / _cast_total, 0.0, 1.0)
		draw_arc(c, r, -PI * 0.5, tip, ARC_STEPS, Color(1.0, 0.57, 0.08, 0.4), CAST_WIDTH * 2.0, true)
		draw_arc(c, r, -PI * 0.5, tip, ARC_STEPS, CAST_RING, CAST_WIDTH, true)
		draw_circle(c + Vector2.from_angle(tip) * r, CAST_WIDTH, Color.WHITE, true, -1.0, true)
	if _icon != null:
		var side := r * 1.3
		draw_texture_rect(_icon, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)), false, Color.WHITE if _remain <= 0.0 else DOWN_TINT)
	elif _remain <= 0.0:
		_text(font, _title, c, int(size.x * LABEL_SHARE), CAST_RING if is_casting() else UiTheme.TEXT)
	if _remain > 0.0 and _total > 0.0:
		var pts := PackedVector2Array([c])
		var sweep := TAU * clampf(_remain / _total, 0.0, 1.0)
		for i: int in ARC_STEPS + 1:
			var a := -PI * 0.5 - sweep * i / ARC_STEPS
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, COOL)
		var countdown := c
		if _icon == null:
			countdown.y -= r * 0.19
			_text(font, _title, c + Vector2(0, r * 0.51), int(size.x * 0.16), Color(0.89, 0.85, 0.76))
		_text(font, str(ceili(_remain)), countdown, int(size.x * COUNT_SHARE), UiTheme.TEXT)


func _text(font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
	var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	if extent.x > size.x * 0.65:
		font_size = maxi(1, floori(font_size * size.x * 0.65 / extent.x))
		extent = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at := center + Vector2(-extent.x * 0.5, (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, UiTheme.INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
