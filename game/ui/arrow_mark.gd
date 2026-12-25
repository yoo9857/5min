## 화살촉 표시 (단추 위에 얹는다): 부모가 꺼져 있으면 흐리게. 글꼴의 < > 대신 도형이라 어느 언어 글꼴에서도 같은 모양
class_name ArrowMark
extends Control

const REACH := 0.2
const THICK := 7.0
const INK := Color(1.0, 0.82, 0.32)
const OFF := Color(1.0, 0.82, 0.32, 0.22)

var points_left := false
## 얹힌 단추 (꺼져 있으면 흐리게 그린다)
var host: BaseButton


var _faded := false


func _process(_delta: float) -> void:
	var now := host != null and host.disabled
	if now != _faded:
		_faded = now
		queue_redraw()


func _draw() -> void:
	var color := OFF if host != null and host.disabled else INK
	var c := size * 0.5
	var r := minf(size.x, size.y) * REACH
	var tip := c + Vector2(-r if points_left else r, 0)
	var back := c + Vector2(r * 0.6 if points_left else -r * 0.6, 0)
	var shape := PackedVector2Array([back + Vector2(0, -r * 1.25), tip, back + Vector2(0, r * 1.25)])
	draw_polyline(shape, Color(0.05, 0.04, 0.1, color.a), THICK + 5.0, true)
	draw_polyline(shape, color, THICK, true)
