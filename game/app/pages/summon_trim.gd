## 소환 단추와 배너가 공유하는 금속 테두리. 칠한 윗면 안에서만 글자와 장식이 움직인다.
extends RefCounted

enum Style { JADE, BLUE, GOLD, SPENT, NAVY }

const SIGILS: Array[Texture2D] = [
	preload("res://art/gacha/sigil_common.svg"), preload("res://art/gacha/sigil_rare.svg"),
	preload("res://art/gacha/sigil_epic.svg"), preload("res://art/gacha/sigil_legend.svg"),
]
const LINK_HEIGHT := 56
const LINK_WIDTH := 296
const HONEY := preload("res://art/ui/kit_battle/btn_primary.png")
const OCEAN := preload("res://art/ui/kit_battle/btn.png")

const Metal := preload("res://game/ui/side_trim.gd")
const INK := Color("100f23")
const LIGHT := Color("fff6bc")
const GLOW := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
## 금속 프레임은 모든 상태가 공유하고, 칠한 면과 인장의 빛만 용도에 따라 바뀐다.
const PALETTE := {
	Style.JADE: [Color("26d9bc"), Color("047871"), Color("024552"), Color("82ffe5")],
	Style.BLUE: [Color("61baff"), Color("255fb2"), Color("123476"), Color("93e9ff")],
	Style.GOLD: [Color("fff3ad"), Color("ffc34e"), Color("e77b15"), Color("fff59a")],
	Style.SPENT: [Color("73819c"), Color("364864"), Color("18243b"), Color("c2d3e7")],
	Style.NAVY: [Color("436494"), Color("1a345e"), Color("0b1934"), Color("8abcff")],
}


static func plate(c: Control, bounds: Rect2, style: Style, down: bool, hover: bool) -> Rect2:
	var depth := 4.0
	var rim := 6.0
	var cut := 13.0
	var plate_rect := bounds.grow_individual(-2, -1, -2, -depth - 1)
	var base := Rect2(plate_rect.position + Vector2.DOWN * depth, plate_rect.size)
	var muted := style == Style.SPENT
	var light := Color("c8d7e9") if muted else LIGHT
	var brass := Color("8490a2") if muted else Color("efaf4e")
	var bronze := Color("394158") if muted else Color("7b3f1a")
	Metal.band(c, base.grow(1), cut + 1, INK, INK)
	Metal.band(c, base, cut, bronze, bronze.darkened(0.46))
	Metal.band(c, base.grow(-1.5), cut - 1, brass, bronze)
	if down:
		plate_rect.position.y += depth - 1
	Metal.band(c, plate_rect.grow(1), cut + 1, INK, INK)
	Metal.band(c, plate_rect, cut, light, brass)
	Metal.band(c, plate_rect.grow(-2), cut - 1, bronze, light)
	Metal.band(c, plate_rect.grow(-3.5), cut - 2, INK, bronze.darkened(0.5))
	var face := plate_rect.grow(-rim)
	var tones: Array = PALETTE[style]
	var change := -0.23 if down else 0.08 if hover else 0.0
	var bright: Color = tones[0].lightened(change)
	var mid: Color = tones[1].lightened(change)
	var low: Color = tones[2].lightened(change)
	var accent: Color = tones[3]
	_surface(c, face, cut - 4, bright, mid, low, style)
	var center := face.get_center()
	var edge := face.size.x * 0.5 - 11
	c.draw_line(Vector2(center.x - edge, face.position.y + 1), Vector2(center.x + edge, face.position.y + 1), Color(Color.WHITE, 0.64), 1.3, true)
	c.draw_line(Vector2(center.x - edge, face.end.y - 1), Vector2(center.x + edge, face.end.y - 1), Color(accent, 0.52), 1.2, true)
	for side: float in [-1, 1]:
		var stud := center + Vector2(side * (face.size.x * 0.5 + 2), 0)
		Metal.stone(c, stud, Vector2(4.5, 8.5), light)
		if face.size.y > 58:
			for y: float in [-1, 1]:
				var corner := center + (face.size * 0.5 - Vector2(2, 2)) * Vector2(side, y)
				var a := corner - Vector2(0, 15 * y)
				var b := corner - Vector2(15 * side, 0)
				c.draw_line(a, b, Color(light, 0.65), 1.4, true)
				Metal.stone(c, (a + b) * 0.5, Vector2(3, 3), accent)
	if not down and not muted:
		Metal._halo(c, center.x, face.position.y + 2, face.size.x * 0.86, 15, Color(light, 0.55))
		Metal._halo(c, center.x, face.end.y - 1, face.size.x * 0.79, 21, Color(accent, 0.42))
	return face


## 중앙의 손그림 질감을 사용해 판의 길이가 달라도 같은 모서리와 광택을 보존한다.
static func _surface(c: Control, r: Rect2, cut: float, high: Color, mid: Color, low: Color, style: Style) -> void:
	var a := r.position
	var b := r.end
	var edge := r.get_center().y - 1
	var lt := Vector2(a.x, edge)
	var rt := Vector2(b.x, edge)
	var crown := PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut), rt, lt, a + Vector2(0, cut)])
	var lip := PackedVector2Array([lt, rt, b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut)])
	var bevel := high.lerp(mid, 0.37)
	c.draw_polygon(crown, PackedColorArray([high, high, bevel, mid, mid, bevel]))
	var base := mid.lerp(low, 0.69)
	c.draw_polygon(lip, PackedColorArray([mid, mid, base, low, low, base]))
	var tex := HONEY if style == Style.GOLD else OCEAN
	var mask := PackedVector2Array([crown[0], crown[1], crown[2], lip[2], lip[3], lip[4], lip[5], crown[5]])
	var uv := PackedVector2Array()
	for p: Vector2 in mask:
		uv.append(Vector2(0.15, 0.19) + (p - a) / r.size * Vector2(0.7, 0.57))
	c.draw_polygon(mask, PackedColorArray([Color(Color.WHITE, 0.18)]), uv, tex)


## 등급 하나마다 다른 세공과 보석 수를 가진 문장 원본. 명패와 등급 합계에서 같은 것을 쓴다.
static func crest(c: Control, at: Vector2, rank: int, tint: Color, k: float, span := 0.0) -> void:
	var tex := SIGILS[rank]
	var extent := tex.get_size() * (k * 0.25)
	if span > extent.x:
		_socket(c, at, extent, span, tint, k)
	Metal._halo(c, at.x, at.y, extent.x * 1.32, extent.y * 1.12, Color(tint, tint.a * 0.39))
	c.draw_texture_rect(tex, Rect2((at - extent * 0.5).round(), extent), false, Color(Color.WHITE, tint.a))


static func _socket(c: Control, at: Vector2, extent: Vector2, span: float, tint: Color, k: float) -> void:
	var light := Color(tint.lightened(0.66), tint.a)
	var shade := Color(tint.darkened(0.64), tint.a)
	for side: float in [-1, 1]:
		var axis := Vector2(side, 0)
		var root := at + axis * extent.x * 0.26
		var elbow := at + axis * extent.x * 0.45
		var tip := at + axis * span * 0.5
		var up := Vector2.UP * k
		var edge := PackedVector2Array([root + up * 5, elbow + up, tip, elbow - up * 2, root - up * 6])
		c.draw_polygon(edge, PackedColorArray([light, light, tint, shade, shade]))
		c.draw_line(edge[0], edge[1], light, k, true)
		c.draw_line(edge[1], tip, light, k * 0.75, true)
		c.draw_line(edge[4], edge[3], Color(INK, tint.a), k, true)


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
