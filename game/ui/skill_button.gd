## 장착한 기술만 표시한다. 빈 자리와 원 바깥은 전장 조작에 쓴다.
## 그림이 있는 칸(자동 스킬): 스킬 메달 그림이 곧 테다. 쿨타임은 메달 안 그림을 12시부터 반시계로 어둡게 · 흑백으로 덮고
## 앞 가장자리에 가는 빛줄 (skill_slot.gdshader), 준비되면 뒤에 은은한 빛 + 그림 위로 빛줄기가 지나가고, 터지는 순간 칸이 톡 튀며 빛 고리가 퍼진다.
## 숫자 · 무기 표시 · 「공명」 패는 그림 위 층(_top)에. 그림 없는 칸(글자 기술): 전투 HUD 세트의 둥근 그림(ring) 위에 색 고리, 없으면 코드로 그린 원.
## 시전 중(set_cast)에는 둘레를 밝은 금색 고리가 12시부터 시계 방향으로 차오른다 — 다 차면 발동.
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
const RESONANCE_GOLD := Color(1.0, 0.82, 0.36)
const BADGE_SHARE := 0.34
const PLATE_SHARE := Vector2(0.62, 0.2)
const SLOT_SHADER := preload("res://game/ui/skill_slot.gdshader")
## 그림 칸: 숫자 크기(칸 비율) · 준비 빛 색 · 터질 때 톡 튀는 시간(초) · 튀는 크기 · 빛 고리가 퍼지는 거리(반지름 비율)
const ART_COUNT_SHARE := 0.3
const READY_GLOW := Color(1.0, 0.9, 0.62)
const POP_SEC := 0.38
const POP_SCALE := 0.14
const POP_REACH := 0.55
## 준비 빛 · 공명 고리가 숨 쉬는 그림을 다시 그리는 간격. 둥근 테를 매 프레임 새로 짜면 전투 내내 칸마다 수백 점을 만든다
const GLOW_MSEC := 66

var slot := 0
## 자동 스킬 타이머 칸: 누르지 못하고 남은 시간만 보여 준다 · shown = 설정 skill_timer
var auto := false
var shown := true
## 무기에서 온 스킬이면 그 무기 그림을 오른쪽 아래 작은 원에 · 공명 필살기면 금빛 고리가 숨 쉬고 아래에 「공명」 패
var badge: Texture2D
var resonance := false
## 발동 조건 표시: "low_hp" 면 체력 조건을 기다리는 동안 준비 빛 대신 왼쪽 위 작은 하트
var condition := ""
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
var _art: TextureRect
var _art_mat: ShaderMaterial
var _top: Control
var _pop_ms := -100000
## 마지막으로 그린 모습 (숫자 · 준비 · 숨 쉬는 빛의 차례). -1 = 다시 그려야 한다
var _look := -1
var _moved := false


static func create(p_slot: int, diameter: float) -> SkillButton:
	var b := SkillButton.new()
	b.slot = p_slot
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.size = b.custom_minimum_size
	b.visible = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b._ring = UiTheme.battle_texture("ring")
	b._art_mat = ShaderMaterial.new()
	b._art_mat.shader = SLOT_SHADER
	b._art = TextureRect.new()
	b._art.set_anchors_preset(Control.PRESET_FULL_RECT)
	b._art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b._art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	b._art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b._art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b._art.material = b._art_mat
	b.add_child(b._art)
	b._top = Control.new()
	b._top.set_anchors_preset(Control.PRESET_FULL_RECT)
	b._top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b._top.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b._top.draw.connect(b._draw_top)
	b.add_child(b._top)
	return b


## 기술을 끼운다. title 이 비면 빈 칸으로 돌아간다
func set_skill(title: String, icon: Texture2D = null, tint: Color = UiTheme.GOLD) -> void:
	_title = title
	_icon = icon
	_tint = tint
	_down = false
	_pop_ms = -100000
	_look = -1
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
	visible = shown and not is_empty()
	mouse_filter = Control.MOUSE_FILTER_IGNORE if is_empty() or auto else Control.MOUSE_FILTER_STOP
	if not is_ready():
		_down = false
	_art.visible = _icon != null
	_art.texture = _icon
	var phase := _pop_phase()
	_art_mat.set_shader_parameter("cool", clampf(_remain / _total, 0.0, 1.0) if _total > 0.0 else 0.0)
	var ready_now := is_ready()
	var moving := phase < 1.0 or is_casting() or (_icon == null and _remain > 0.0)
	var look := ceili(_remain) * 4 + int(ready_now) * 2 + int(is_waiting_condition())
	if ready_now or resonance:
		look = look * 1000 + Time.get_ticks_msec() / GLOW_MSEC % 1000
	if look == _look and not moving and not _moved:
		return
	_look = look
	_moved = moving
	_art_mat.set_shader_parameter("flash", (1.0 - phase) * (1.0 - phase) if phase < 1.0 else 0.0)
	var grow := Vector2.ONE * (1.0 + POP_SCALE * sin(PI * phase) if phase < 1.0 else 1.0)
	for layer: Control in [_art, _top]:
		layer.pivot_offset = size * 0.5
		layer.scale = grow
	queue_redraw()
	_top.queue_redraw()


## 스킬이 실제로 터진 순간 (HudHeroDock 이 Events.hero_skill_fired 로 부른다): 칸이 톡 튀고 빛 고리가 퍼진다
func pop() -> void:
	_pop_ms = Time.get_ticks_msec()
	_sync_state()


func is_popping() -> bool:
	return _pop_phase() < 1.0


## 체력 조건 스킬이 체력이 낮아지기를 기다리는 중인가 (준비 빛 대신 하트)
func is_waiting_condition() -> bool:
	return condition == "low_hp" and _remain <= 0.0


## 터진 뒤 지난 비율 0 → 1 (1 이상 = 끝)
func _pop_phase() -> float:
	return (Time.get_ticks_msec() - _pop_ms) / (POP_SEC * 1000.0)


func is_casting() -> bool:
	return _cast_total > 0.0


func is_empty() -> bool:
	return _title == ""


func is_ready() -> bool:
	return not is_empty() and not is_casting() and _remain <= 0.0


func _gui_input(event: InputEvent) -> void:
	if auto or not is_ready():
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
	if _icon != null:
		_draw_art_back()
		return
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
	if _remain <= 0.0:
		_text(font, _title, c, int(size.x * LABEL_SHARE), CAST_RING if is_casting() else UiTheme.TEXT)
	if _remain > 0.0 and _total > 0.0:
		var pts := PackedVector2Array([c])
		var sweep := TAU * clampf(_remain / _total, 0.0, 1.0)
		for i: int in ARC_STEPS + 1:
			var a := -PI * 0.5 - sweep * i / ARC_STEPS
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, COOL)
		_text(font, _title, c + Vector2(0, r * 0.51), int(size.x * 0.16), Color(0.89, 0.85, 0.76))
		_text(font, str(ceili(_remain)), c - Vector2(0, r * 0.19), int(size.x * COUNT_SHARE), UiTheme.TEXT)
	if resonance:
		_draw_resonance(c, r, font)
	if badge != null:
		_draw_badge(c, r)


## 그림 칸 뒤: 부드러운 그림자(여러 겹), 준비되면 숨 쉬는 빛, 공명이면 금빛 고리 두 겹
func _draw_art_back() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	for k: int in 4:
		draw_circle(c + Vector2(0, 3.0 + k), r * (0.98 + 0.03 * k), Color(0.02, 0.01, 0.05, 0.12), true, -1.0, true)
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	if is_ready() and not is_waiting_condition():
		for k: int in 3:
			draw_arc(c, r + 2.0 + 3.0 * k, 0.0, TAU, ARC_STEPS, Color(READY_GLOW, (0.16 - 0.04 * k) * (0.6 + 0.4 * beat)), 4.0, true)
	if resonance:
		draw_arc(c, r + 3.0, 0.0, TAU, ARC_STEPS, Color(RESONANCE_GOLD, 0.45 + 0.35 * beat), 3.0, true)
		draw_arc(c, r + 8.0 + 3.0 * beat, 0.0, TAU, ARC_STEPS, Color(RESONANCE_GOLD, 0.16 * (1.0 - beat) + 0.06), 6.0, true)


## 그림 칸 위: 쿨타임 숫자, 터지는 순간 퍼지는 빛 고리, 무기 표시, 「공명」 패
func _draw_top() -> void:
	if _icon == null:
		return
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	var font := get_theme_default_font()
	if _remain > 0.0 and _total > 0.0:
		_top_text(font, str(ceili(_remain)), c, int(size.x * ART_COUNT_SHARE), UiTheme.TEXT)
	var phase := _pop_phase()
	if phase < 1.0:
		draw_ring_on(_top, c, r * (1.0 + POP_REACH * phase), Color(READY_GLOW, 0.8 * (1.0 - phase)), 6.0 * (1.0 - phase) + 1.0)
	if is_waiting_condition():
		_draw_heart(c + Vector2(-0.68, -0.68) * r, r * 0.22)
	if badge != null:
		var br := r * 0.3
		var at := c + Vector2(0.7, 0.7) * r
		_top.draw_circle(at, br + 2.0, UiTheme.INK, true, -1.0, true)
		_top.draw_circle(at, br, Color(0.12, 0.1, 0.2, 0.96), true, -1.0, true)
		_top.draw_arc(at, br, 0.0, TAU, 24, UiTheme.GOLD, 2.0, true)
		var side := br * 1.5
		_top.draw_texture_rect(badge, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false)
	if resonance:
		var plate := Vector2(size.x * PLATE_SHARE.x, size.y * PLATE_SHARE.y)
		var box := Rect2(Vector2(c.x - plate.x * 0.5, c.y + r - plate.y * 0.6), plate)
		_top.draw_style_box(UiTheme.box(Color(0.18, 0.11, 0.04, 0.96), RESONANCE_GOLD, 2, 0, int(plate.y * 0.5)), box)
		_top_text(font, T.t("hud.resonance_tag"), box.get_center(), int(plate.y * 0.62), RESONANCE_GOLD.lightened(0.3))


## 체력 조건 표시: 어두운 원 위 붉은 하트 (원 두 개 + 아래 삼각형)
func _draw_heart(at: Vector2, size_r: float) -> void:
	_top.draw_circle(at, size_r * 1.35, UiTheme.INK, true, -1.0, true)
	_top.draw_circle(at, size_r * 1.2, Color(0.16, 0.05, 0.08, 0.96), true, -1.0, true)
	var red := Color(0.95, 0.3, 0.35)
	_top.draw_circle(at + Vector2(-0.35, -0.2) * size_r, size_r * 0.4, red, true, -1.0, true)
	_top.draw_circle(at + Vector2(0.35, -0.2) * size_r, size_r * 0.4, red, true, -1.0, true)
	_top.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.74, -0.08) * size_r, at + Vector2(0.74, -0.08) * size_r, at + Vector2(0, 0.72) * size_r]), red)


static func draw_ring_on(item: CanvasItem, c: Vector2, radius: float, color: Color, width: float) -> void:
	item.draw_arc(c, radius, 0.0, TAU, ARC_STEPS, color, width, true)


func _top_text(font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
	var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at := center + Vector2(-extent.x * 0.5, (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
	_top.draw_string_outline(font, at + Vector2(0, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, 0.35))
	_top.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, UiTheme.INK)
	_top.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## 공명 필살기: 테 바깥의 금빛 고리 두 겹이 천천히 숨 쉬고, 아래 테에 걸친 「공명」 패
func _draw_resonance(c: Vector2, r: float, font: Font) -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	var outer := r / RING_INNER if _ring != null else r
	draw_arc(c, outer + 3.0, 0.0, TAU, ARC_STEPS, Color(RESONANCE_GOLD, 0.35 + 0.35 * beat), 4.0, true)
	draw_arc(c, outer + 9.0 + 3.0 * beat, 0.0, TAU, ARC_STEPS, Color(RESONANCE_GOLD, 0.18 * (1.0 - beat) + 0.06), 6.0, true)
	var plate := Vector2(size.x * PLATE_SHARE.x, size.y * PLATE_SHARE.y)
	var box := Rect2(Vector2(c.x - plate.x * 0.5, c.y + outer - plate.y * 0.55), plate)
	draw_style_box(UiTheme.box(Color(0.18, 0.11, 0.04, 0.96), RESONANCE_GOLD, 2, 0, int(plate.y * 0.5)), box)
	_text(font, T.t("hud.resonance_tag"), box.get_center(), int(plate.y * 0.62), RESONANCE_GOLD.lightened(0.3))


## 무기 스킬 표시: 오른쪽 아래 테 위의 작은 원 안에 무기 그림
func _draw_badge(c: Vector2, r: float) -> void:
	var outer := r / RING_INNER if _ring != null else r
	var br := outer * BADGE_SHARE
	var at := c + Vector2(0.72, 0.72) * outer
	draw_circle(at, br + 2.0, UiTheme.INK)
	draw_circle(at, br, Color(0.12, 0.1, 0.2, 0.96))
	draw_arc(at, br, 0.0, TAU, 24, UiTheme.GOLD, 2.0, true)
	var side := br * 1.5
	draw_texture_rect(badge, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false)


func _text(font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
	var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	if extent.x > size.x * 0.65:
		font_size = maxi(1, floori(font_size * size.x * 0.65 / extent.x))
		extent = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at := center + Vector2(-extent.x * 0.5, (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, UiTheme.INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
