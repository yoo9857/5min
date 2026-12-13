## 체력 막대: 어두운 테두리 + 채움 + 위쪽 광택. 값이 줄면 줄어든 만큼 밝은 띠(trail)가 잠깐 남았다가 따라온다 — 방금 얼마나 맞았는지 보인다.
## ProgressBar 처럼 value · max_value 를 쓴다. ticks 를 주면 그만큼 등분하는 눈금을 긋는다.
class_name GaugeBar
extends Control

const EDGE := Color(0.05, 0.04, 0.1, 0.95)
const BACK := Color(0.12, 0.11, 0.2, 0.85)
const TRAIL := Color(1.0, 0.95, 0.8, 0.9)
const SHINE := Color(1, 1, 1, 0.28)
const BORDER := 3.0
const TRAIL_HOLD_SEC := 0.25
const TRAIL_SPEED := 0.9
const SHINE_SHARE := 0.38
const TICK := Color(0.05, 0.04, 0.1, 0.45)
const TICK_WIDTH := 2.0

var color := Color.WHITE
var ticks := 0
var max_value := 100.0:
	set(v):
		max_value = maxf(1.0, v)
		queue_redraw()
var value := 100.0:
	set(v):
		var next := clampf(v, 0.0, max_value)
		if next < value:
			_hold = TRAIL_HOLD_SEC
		else:
			_trail = next
		value = next
		queue_redraw()

var _trail := 100.0
var _hold := 0.0


static func create(p_color: Color, height: float) -> GaugeBar:
	var g := GaugeBar.new()
	g.color = p_color
	g.custom_minimum_size = Vector2(0, height)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


func _process(delta: float) -> void:
	if _trail <= value:
		return
	if _hold > 0.0:
		_hold -= delta
		return
	_trail = maxf(value, _trail - max_value * TRAIL_SPEED * delta)
	queue_redraw()


func _draw() -> void:
	var r := size.y * 0.5
	_pill(Rect2(Vector2.ZERO, size), r, EDGE)
	var inner := Rect2(Vector2(BORDER, BORDER), size - Vector2(BORDER, BORDER) * 2.0)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return
	_pill(inner, inner.size.y * 0.5, BACK)
	_fill(inner, _trail / max_value, TRAIL)
	_fill(inner, value / max_value, color)
	var lit := _fill_rect(inner, value / max_value)
	if lit.size.x > lit.size.y:
		var shine := Rect2(lit.position + Vector2(lit.size.y * 0.5, lit.size.y * 0.12), Vector2(lit.size.x - lit.size.y, lit.size.y * SHINE_SHARE))
		_pill(shine, shine.size.y * 0.5, SHINE)
	for i: int in range(1, ticks):
		var x := inner.position.x + inner.size.x * i / ticks
		draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), TICK, TICK_WIDTH)


func _fill_rect(inner: Rect2, ratio: float) -> Rect2:
	return Rect2(inner.position, Vector2(inner.size.x * clampf(ratio, 0.0, 1.0), inner.size.y))


func _fill(inner: Rect2, ratio: float, c: Color) -> void:
	var rect := _fill_rect(inner, ratio)
	if rect.size.x < 1.0:
		return
	_pill(rect, minf(rect.size.y, rect.size.x) * 0.5, c)


func _pill(rect: Rect2, radius: float, c: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	draw_style_box(sb, rect)
