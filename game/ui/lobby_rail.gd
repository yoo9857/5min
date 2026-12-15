## 초상과 재화가 한 금속 띠에 걸리도록 상단 배경과 아래쪽 장식을 연속해서 그린다.
extends Control

const GOLD := Color("e2b265")
const GLOW := preload("res://art/gacha/spark_dot.png")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var top := Color("242e4a")
	var base := Color("10152b")
	var bottom := size.y - 4
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
			PackedColorArray([top, top, base, base]))
	draw_texture_rect(GLOW, Rect2(-100, bottom - 124, 465, 165), false, Color("447cd048"))
	draw_rect(Rect2(0, bottom - 1, size.x, 5), Color("0c0b19"))
	draw_rect(Rect2(0, bottom, size.x, 2), GOLD.darkened(0.26))
	draw_line(Vector2(0, bottom - 3), Vector2(size.x, bottom - 3), Color("c7944d69"), 1.0)
	var mid := Vector2(size.x * 0.5, bottom)
	for side: float in [-1.0, 1.0]:
		var run := Vector2(side, 0)
		var start := mid + run * 6
		draw_colored_polygon(PackedVector2Array([start - Vector2(0, 4), start + run * 78, start + Vector2(0, 3)]), GOLD)
		for offset: int in [19, 29]:
			_facet(mid + run * offset, 4, GOLD, Color("946337"))
	_facet(mid, 10, Color("ffffcf"), Color("a96d27"))
	_facet(mid, 7, Color("122038"), Color("332a3b"))
	_facet(mid, 5, Color("a4fbff"), Color("0d80de"))


func _facet(p: Vector2, extent: int, light: Color, dark: Color) -> void:
	var h := Vector2(extent, 0)
	var v := Vector2(0, extent * 0.82)
	draw_polygon(PackedVector2Array([p - h, p - v, p + h, p + v]), PackedColorArray([dark, light, dark, dark]))
