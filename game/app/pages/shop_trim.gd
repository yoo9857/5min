## 금속 모서리와 빛 반사. 카드를 늘려도 선 굵기와 장식 크기는 고정한다.
extends Control

const LIGHT := preload("res://art/gacha/spark_dot.png")
const GOLD := Color("e8ba71")
const CREAM := Color("fff2bf")

var tone := GOLD
var feature := false
var button: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if size.x < 50 or size.y < 30:
		return
	if button != null:
		_button()
		return
	_wash(7, 8, size.x - 14, size.y - 16, Color(tone, 0.095), Color("0308198c"))
	var center := Vector2(size.x * 0.5, 2)
	var glow_size := Vector2(size.x * 0.89, minf(size.y, 90.0))
	draw_texture_rect(LIGHT, Rect2(center - glow_size * Vector2(0.5, 0.03), glow_size), false, Color(tone, 0.22))
	var rim := GOLD if feature else GOLD.lerp(tone, 0.57)
	for side: float in [-1.0, 1.0]:
		var reach := size.x * 0.18 * side
		draw_polygon(PackedVector2Array([center, center + Vector2(reach, 0), center + Vector2(0, 2)]),
				PackedColorArray([CREAM, Color(rim, 0.12), rim]))
		for vertical: float in [-1.0, 1.0]:
			var corner := Vector2(0.0 if side > 0 else size.x, 0.0 if vertical > 0 else size.y)
			draw_set_transform(corner, 0.0, Vector2(side, vertical))
			var arm := 48.0 if feature else 31.0
			draw_colored_polygon(PackedVector2Array([Vector2(1, arm), Vector2(1, 14), Vector2(14, 1), Vector2(arm, 1), Vector2(16, 5), Vector2(5, 16)]), rim.darkened(0.48))
			draw_polyline(PackedVector2Array([Vector2(1, arm), Vector2(1, 15), Vector2(15, 1), Vector2(arm, 1)]), rim, 2, true)
			draw_line(Vector2(6, 17), Vector2(17, 6), Color(rim, 0.7), 1, true)
			_jewel(Vector2(8, 8), 5.0 if feature else 3.5, rim)
			draw_set_transform(Vector2.ZERO)


func _button() -> void:
	if button.disabled:
		return
	var dark := button.button_pressed
	var accent := tone.lightened(0.68)
	var highlight := Color(accent, 0.12 if dark else 0.56)
	_wash(6, 3, size.x - 12, size.y * 0.32, highlight, Color(accent, 0.0))
	_wash(5, size.y * 0.63, size.x - 10, size.y * 0.34 - 3, Color(tone, 0.0), Color(tone, 0.54))
	for side: float in [-1.0, 1.0]:
		var x := 12.0 if side > 0 else size.x - 12
		_jewel(Vector2(x, size.y * 0.5), 4.5, tone)


func _wash(x: float, y: float, w: float, h: float, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]),
			PackedColorArray([top, top, bottom, bottom]))


func _jewel(at: Vector2, extent: float, color: Color) -> void:
	var dx := Vector2(extent, 0)
	var dy := Vector2(0, extent * 1.28)
	draw_polygon(PackedVector2Array([at - dx, at - dy, at + dx, at + dy]),
			PackedColorArray([color, color.lightened(0.65), color.darkened(0.26), color]))
