## 소환 단추와 배너가 공유하는 금속 테두리. 칠한 윗면 안에서만 글자와 장식이 움직인다.
extends RefCounted

enum Style { JADE, BLUE, GOLD, SPENT }

const INK := Color("100f23")
const LIGHT := Color("fff6bc")
const GLOW := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
## 윗빛 · 가운데 · 아래 그림자 · 반사광
const PALETTE := {
	Style.JADE: [Color("46edcf"), Color("07887e"), Color("043758"), Color("7affdc")],
	Style.BLUE: [Color("76c5ff"), Color("3061b8"), Color("191c58"), Color("9ceaff")],
	Style.GOLD: [Color("fff5a1"), Color("ffc43d"), Color("dc6914"), Color("fff291")],
	Style.SPENT: [Color("6a7993"), Color("34435c"), Color("192139"), Color("c2d3e7")],
}


static func _band(c: Control, r: Rect2, cut: float, high: Color, low: Color) -> void:
	var a := r.position
	var b := r.end
	var x := Vector2(cut, 0)
	var y := Vector2(0, cut)
	var top_right := Vector2(b.x, a.y)
	var bottom_left := Vector2(a.x, b.y)
	c.draw_polygon(PackedVector2Array([a + x, top_right - x, top_right + y, b - y, b - x, bottom_left + x, bottom_left - y, a + y]),
			PackedColorArray([high, high, high, low, low, low, low, high]))


static func plate(c: Control, bounds: Rect2, style: Style, down: bool, hover: bool) -> Rect2:
	var tall := bounds.size.y > 76
	var depth := 6.0 if tall else 4.0
	var cut := 19.0 if tall else 13.0
	var rim := 7.0 if tall else 5.0
	var spent := style == Style.SPENT
	var gold := Color("8b9bb0") if spent else Color("ffc454")
	var edge := Color("36405c") if spent else Color("71330c")
	var light := Color("c2cdd8") if spent else LIGHT
	var r := bounds.grow_individual(-1, -1, -1, -depth - 1)
	var base := Rect2(r.position + Vector2.DOWN * depth, r.size)
	_band(c, base, cut, INK, INK)
	_band(c, base.grow(-1.5), cut - 1, gold, edge)
	if down:
		r.position.y += depth - 1
	_band(c, r, cut, INK, INK)
	_band(c, r.grow(-1.5), cut - 1, light, gold.darkened(0.26))
	_band(c, r.grow(-rim + 2), cut - 3, edge, INK)
	var face := r.grow(-rim)
	var colors: Array = PALETTE[style]
	var bright: Color = colors[0]
	var mid: Color = colors[1]
	var low: Color = colors[2]
	var accent: Color = colors[3]
	var change := -0.26 if down else 0.12 if hover else 0.0
	_band(c, face, cut - rim, mid.lightened(0.16 + change), low.lightened(change))
	var shine := Rect2(face.position, Vector2(face.size.x, floorf(face.size.y * 0.49)))
	_band(c, shine, minf(cut - rim, shine.size.y * 0.45), bright.lightened(change), mid.lightened(change))
	var a := face.position
	var b := face.end
	c.draw_line(a + Vector2(cut, 0.5), Vector2(b.x - cut, a.y + 0.5), Color(Color.WHITE, 0.68), 1.3, true)
	c.draw_line(Vector2(a.x + cut, b.y - 1), b - Vector2(cut, 1), Color(accent, 0.54), 1.3, true)
	if not spent:
		var flare := Rect2(a.x + cut, b.y - face.size.y * 0.41, face.size.x - cut * 2, face.size.y * 0.6)
		c.draw_texture_rect(GLOW, flare, false, Color(accent, 0.38 if down else 0.88))
		for side: float in [-1.0, 1.0]:
			var origin := Vector2(a.x if side < 0 else b.x, face.get_center().y)
			var wing := Vector2(-side * face.size.y * 0.33, 0)
			var rise := Vector2(0, face.size.y * 0.5)
			c.draw_polygon(PackedVector2Array([origin, origin + wing * 1.25 - rise, origin + wing * 2.25 - rise, origin + wing * 0.72]),
					PackedColorArray([Color(accent, 0.02), Color(light, 0.33), Color(light, 0.03), Color(accent, 0.0)]))
	return face


## 무기와 재료는 원화가 좁다. 둘레 한 줄과 위쪽 반사광만 남긴다.
static func inset(c: Control, r: Rect2, style: Style, down: bool, hover: bool) -> Rect2:
	var free := style == Style.JADE
	var edge := Color("74ebd9") if free else Color("efc080")
	var high := Color("127673") if free else Color("273e73")
	var low := Color("082a3e") if free else Color("101830")
	_band(c, r, 11, INK, INK)
	var face := r.grow_individual(-1, -1, -1, -3)
	if down:
		face.position.y += 2
		high = high.darkened(0.32)
	elif hover:
		high = high.lightened(0.15)
	_band(c, face, 10, LIGHT if hover else edge, edge.darkened(0.55))
	_band(c, face.grow(-1.5), 9, high, low)
	c.draw_texture_rect(GLOW, Rect2(face.get_center().x - 78, face.position.y, 156, 8), false, Color(edge, 0.52))
	return face


static func arrow(c: Control, tip: Vector2, tint: Color, factor := 1.0) -> void:
	var points := PackedVector2Array([tip + Vector2(-8, -10) * factor, tip, tip + Vector2(-8, 10) * factor])
	c.draw_polyline(points, INK, 7 * factor, true)
	c.draw_polyline(points, tint, 4 * factor, true)


static func glint(c: Control, r: Rect2, phase: float) -> void:
	var p := smoothstep(0.0, 0.32, phase)
	if p <= 0.0 or p >= 1.0:
		return
	var at := Vector2(lerpf(r.position.x + 14.0, r.end.x - 14.0, p), r.position.y - 2.5)
	var k := sin(PI * p)
	c.draw_texture_rect(GLOW, Rect2(at - Vector2(44, 8), Vector2(88, 16)), false, Color(LIGHT, k))
	c.draw_texture_rect(STAR, Rect2(at - Vector2(24, 18), Vector2(48, 36)), false, Color(Color.WHITE, k))
