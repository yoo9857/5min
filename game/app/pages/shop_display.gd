## 상품별 전시 배경. 장식은 입력을 받지 않으며 스크롤할 때 다시 그리지 않는다.
extends Control

const GLOW := preload("res://art/gacha/spark_dot.png")
const SPARK := preload("res://art/gacha/spark_star.png")
const RAYS := preload("res://art/gacha/rays_stage.png")
const INK := Color("070c20")
const LIGHT := Color("fff3bf")
const Trim := preload("res://game/ui/side_trim.gd")

## 막대("rail")를 나누는 칸 수
var parts := 4
var _id := ""
var _tint: Color


static func create(id: String, height: int, tone: Color) -> Control:
	var base := new()
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.custom_minimum_size.y = height
	base.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	base.size_flags_vertical = Control.SIZE_EXPAND_FILL
	base._id = id
	base._tint = tone
	base.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return base


func _draw() -> void:
	if size.x < 64 or size.y < 64:
		return
	var w := size.x
	var h := size.y
	var center := size * 0.5
	match _id:
		"rail":
			var area := Rect2(Vector2.ZERO, size)
			_panel(area, 14, Color("d7a864"), Color("704628"))
			_panel(area.grow(-2), 13, Color("1f3456"), INK)
			_panel(area.grow(-5), 11, Color("172441"), Color("0b1226"))
			var upright := h > w
			for index: int in range(1, parts):
				var mid := size * (Vector2(0.5, float(index) / parts) if upright else Vector2(float(index) / parts, 0.5))
				var reach := Vector2(38, 0) if upright else Vector2(0, 20)
				draw_line(mid - reach, mid + reach, Color("97734888"), 1.5)
				Trim.stone(self, mid, Vector2(7, 4) if upright else Vector2(4, 7), Color("b79262"))
		"active":
			var area := Rect2(Vector2.ZERO, size)
			_panel(area, 12, Color("fff4ba"), Color("ba7627"))
			_panel(area.grow(-2), 11, Color("754115"), Color("ffde78"))
			_panel(area.grow(-4), 9, Color("ffe698"), Color("ee9a33"))
			_light(center, Vector2(w - 11, h), Color("fff9a5c9"))
			draw_texture_rect(SPARK, Rect2(w - 43, -7, 37, 24), false, LIGHT)
			Trim.stone(self, Vector2(center.x, h - 1), Vector2(10, 6), Color("6de6ff"))
		"coins":
			var edge := Color("526899")
			_panel(Rect2(Vector2.ZERO, size), 13, edge, edge.darkened(0.5))
			_panel(Rect2(Vector2.ONE, size - Vector2.ONE * 2), 12, Color("1d3457"), INK)
			if h > 130:
				_light(Vector2(w * 0.22, center.y), Vector2(w * 0.52, h), Color("e089395c"))
				return
			_light(Vector2(89, center.y), Vector2(175, h), Color("e089395c"))
			var notch := Vector2(w - 276, center.y)
			for k: int in 2:
				var point := notch + Vector2(12 * k, 0)
				draw_polyline(PackedVector2Array([point + Vector2(10, -14), point, point + Vector2(10, 14)]),
						Color("8ec2ed66"), 3, true)
		"ticket":
			_slot(w, h, h - 106)
			_light(Vector2(center.x, (h - 105) * 0.5), Vector2(w, h - 36), Color(_tint, 0.32))
		"gems":
			var y := h - 151
			_slot(w, h, y)
			_light(Vector2(center.x, y * 0.55), Vector2(w, y * 1.8), Color(_tint, 0.44))
			for k: int in 2:
				var orbit := PackedVector2Array()
				for i: int in 65:
					orbit.append(Vector2(center.x, y - 8) + Vector2.from_angle(i * TAU / 64) * Vector2(w, 31) * (0.42 - k * 0.06))
				draw_polyline(orbit, Color("ffb98c99"), 1.2, true)
			_light(Vector2(center.x, y - 8), Vector2(w * 0.9, 28), Color("ff9974b8"))
		_:
			var top := Color("281733").lerp(_tint, 0.24)
			var metal := LIGHT.lerp(_tint, 0.42)
			var area := Rect2(Vector2.ZERO, size)
			_panel(area, 21, metal, metal.darkened(0.59))
			_panel(area.grow(-2), 20, INK, INK)
			_panel(area.grow(-5), 18, top, Color("0c132b"))
			var focus := Vector2(center.x, h * 0.32)
			var rays := Vector2(w - 12, h * 0.60)
			draw_texture_rect(RAYS, Rect2(focus - rays * 0.5, rays), false, Color(_tint, 0.28))
			_light(Vector2(center.x, h * 0.29), Vector2(w - 8, h * 0.68), Color(_tint, 0.4))
			for i: int in 18:
				var p := Vector2(fposmod(0.47 + i * 0.618, 1), fposmod(i * 0.314, 1))
				var at := Vector2(17 + (w - 34) * p.x, 26 + (h * 0.55 - 28) * p.y)
				var span := 16 if i % 6 == 0 else 7
				draw_texture_rect(SPARK, Rect2(at - Vector2.ONE * span * 0.5, Vector2.ONE * span), false, Color(metal, 0.72))
			for side: int in [-1, 1]:
				var anchor := Vector2(center.x, 2)
				draw_polygon(PackedVector2Array([anchor, anchor + Vector2(0, 3), anchor + Vector2(w * side * 0.39, 0)]),
						PackedColorArray([LIGHT, metal, Color(metal, 0)]))
			draw_texture_rect(SPARK, Rect2(center.x - 20, -7, 40, 24), false, LIGHT)


func _slot(w: float, h: float, shelf: float) -> void:
	var area := Rect2(0, 0, w, h)
	var metal := _tint.lerp(LIGHT, 0.45)
	_panel(area, 16, Color("080a20"), Color("070a12"))
	_panel(area.grow(-1), 15, metal, Color("3e4666"))
	_panel(area.grow(-3), 14, Color("131e39"), INK)
	_panel(area.grow(-6), 12, Color("232748").lerp(_tint, 0.22), Color("10182e"))
	var c := w * 0.5
	_light(Vector2(c, 6), Vector2(w - 20, 14), Color(metal, 0.74))
	var plinth := Rect2(6, shelf, w - 12, h - shelf - 6)
	_panel(plinth, 9, Color("12183065"), Color("080f21cf"))
	for side: float in [-1.0, 1.0]:
		var start := Vector2(c + (c - 12) * side, 17)
		draw_line(start, start + Vector2(-side * 12, -10), metal, 1, true)
		Trim.stone(self, start, Vector2(3.5, 4.5), metal)
		draw_texture_rect(SPARK, Rect2(c + side * w * 0.32 - 6, shelf * (0.46 + side * 0.18), 13, 13), false, LIGHT)


func _light(at: Vector2, span: Vector2, tint: Color) -> void:
	draw_texture_rect(GLOW, Rect2(at - span * 0.5, span), false, tint)


func _panel(rect: Rect2, cut: int, top: Color, bottom: Color) -> void:
	var a := rect.position
	var b := rect.end
	var x := Vector2(cut, 0)
	var y := Vector2(0, cut)
	var right := Vector2(b.x, a.y)
	var left := Vector2(a.x, b.y)
	draw_polygon(PackedVector2Array([a + x, right - x, right + y, b - y, b - x, left + x, left - y, a + y]),
			PackedColorArray([top, top, top, bottom, bottom, bottom, bottom, top]))
