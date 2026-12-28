## 로비 창 안의 카드 · 빛 · 그림자 · 띠를 그리는 가벼운 도구 (창 틀과 단추 판은 gilt_frame.gd · gilt_plate.gd).
extends RefCounted

const NIGHT := Color("100e22")
const CREAM := Color("fff4b7")
const GOLD := Color("edac46")
const GLOW := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
const CARD := preload("res://art/ui/kit_battle/card.png")
const PALETTE := {
	"navy": Color("253f76"), "royal": Color("463179"), "gold": Color("853913"), "green": Color("105649"),
}

## 네 꼭짓점을 바로 그린다. draw_polygon 은 부를 때마다 그래픽 버퍼를 새로 만들어서, 매 프레임 그리는 로딩 막대가 뒤에서 큰 그림을 올리는 일과
## 겹치면 그 버퍼를 기다리느라 0.2초씩 멈췄다 (2026-12-28). 나누는 대각선은 draw_polygon 과 같게(1번 - 3번) 둔다 → 모양 · 색이 그대로다
static func quad(c: CanvasItem, at: PackedVector2Array, tint: PackedColorArray) -> void:
	c.draw_primitive(PackedVector2Array([at[1], at[2], at[3], at[0]]), PackedColorArray([tint[1], tint[2], tint[3], tint[0]]), PackedVector2Array())


static func band(c: Control, r: Rect2, cut: float, top: Color, bottom: Color) -> void:
	if r.size.x < 2 or r.size.y < 2:
		return
	var a := r.position
	var b := r.end
	var k := minf(cut, minf(r.size.x, r.size.y) * 0.49)
	var h := Vector2(k, 0)
	var v := Vector2(0, k)
	var rt := Vector2(b.x, a.y)
	var lb := Vector2(a.x, b.y)
	var share := k / r.size.y
	var high := top.lerp(bottom, share)
	var low := top.lerp(bottom, 1.0 - share)
	quad(c, PackedVector2Array([a + h, rt - h, rt + v, a + v]), PackedColorArray([top, top, high, high]))
	quad(c, PackedVector2Array([a + v, rt + v, b - v, lb - v]), PackedColorArray([high, high, low, low]))
	quad(c, PackedVector2Array([lb - v, b - v, b - h, lb + h]), PackedColorArray([low, low, bottom, bottom]))


static func stone(c: Control, center: Vector2, radius: Vector2, tone: Color) -> void:
	var h := Vector2(radius.x, 0)
	var v := Vector2(0, radius.y)
	var edge := Color("683411")
	quad(c, PackedVector2Array([center - v, center + h, center + v, center - h]), PackedColorArray([edge, edge, edge, edge]))
	h *= 0.8
	v *= 0.8
	quad(c, PackedVector2Array([center - v, center + h, center + v, center - h]),
			PackedColorArray([Color.WHITE, tone, tone.darkened(0.5), tone.lightened(0.35)]))


## 9분할의 모서리 크기만 맞춘다. 길이가 다른 번역에서도 보석과 나사 비율을 지킨다.
static func _skin(c: Control, tex: Texture2D, r: Rect2, margin: Vector2, factor: float, tint := Color.WHITE) -> void:
	factor = minf(factor, minf(r.size.y / (margin.y * 2.0), r.size.x / (margin.x * 2.0)))
	if factor <= 0.0:
		return
	c.draw_set_transform(r.position, 0.0, Vector2.ONE * factor)
	RenderingServer.canvas_item_add_nine_patch(c.get_canvas_item(), Rect2(Vector2.ZERO, r.size / factor),
			Rect2(Vector2.ZERO, tex.get_size()), tex.get_rid(), margin, margin, 0, 0, true, tint)
	c.draw_set_transform(Vector2.ZERO)


static func _halo(c: Control, x: float, y: float, w: float, h: float, color: Color) -> void:
	c.draw_texture_rect(GLOW, Rect2(x - w * 0.5, y - h * 0.5, w, h), false, color)


static func _shadow(c: Control, r: Rect2, radius: int, blur: int, opacity: float) -> void:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(radius)
	box.bg_color = Color(0.05, 0.02, 0.09, opacity)
	box.shadow_color = box.bg_color
	box.shadow_offset = Vector2(0, blur * 0.5)
	box.shadow_size = blur
	c.draw_style_box(box, r)


static func panel(c: Control, kind: String) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	if r.size.x < 24 or r.size.y < 24:
		return
	if kind in ["ready", "doing", "taken", "later", "milestone", "partner"]:
		_entry(c, r, kind)
		return
	var color: Color = PALETTE[kind]
	var scale := 0.65 if r.size.y >= 140 else 0.49
	_shadow(c, r.grow(-3), 14, 5, 0.45)
	_skin(c, CARD, r, Vector2(42, 42), scale)
	var inset := 12 * scale
	band(c, r.grow(-inset), 12 * scale, Color(color, 0.58), Color(color.darkened(0.68), 0.65))
	_halo(c, r.size.x * 0.35, r.size.y * 0.36, r.size.x * 0.62, r.size.y * 0.7, Color(color, 0.36))
	if kind == "gold":
		_halo(c, r.size.x * 0.48, inset, r.size.x * 0.78, 10, Color("ffcb72ad"))


## 원화의 재질만 둥근 면에 맞춘다. 외곽 금장은 큰 창과 주요 보상에 남긴다.
static func _surface(c: Control, r: Rect2, radius: float, tex: Texture2D, top: Color, bottom: Color) -> void:
	var contour := PackedVector2Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var core := r.grow(-radius)
	for i: int in 4:
		var center := core.position + Vector2(core.size.x if i in [0, 3] else 0.0, core.size.y if i <= 1 else 0.0)
		for j: int in 6:
			var pt := center + Vector2.from_angle(PI * 0.5 * (i + j * 0.2)) * radius
			var t := (pt - r.position) / r.size
			contour.append(pt)
			colors.append(top.lerp(bottom, t.y))
			uv.append(Vector2(0.16, 0.24) + t * Vector2(0.68, 0.5))
	c.draw_polygon(contour, colors, uv, tex)


static func _entry(c: Control, r: Rect2, kind: String) -> void:
	var base := Color("1a2945")
	var accent := Color("79b9eb")
	match kind:
		"ready", "milestone":
			base = Color("243452")
			accent = Color("ffcc70")
		"taken":
			base = Color("163740")
			accent = Color("60d3af")
		"partner":
			base = Color("292950")
			accent = Color("c5acf7")
	var inset := 8.0 if kind in ["doing", "ready", "waiting", "taken"] else 12.0
	var tile := UiTheme.box(base, Color(accent, 0.14), 1, 0, int(inset))
	c.draw_style_box(tile, r)
	var tone := Color("f7ad43") if kind == "ready" else accent
	_surface(c, r.grow(-1.0), inset - 1, CARD, Color(1.05, 1.1, 1.38, 0.35), Color(0.28, 0.32, 0.65, 0.5))
	var light_x := 49.0 if r.size.x > 420 else r.size.x * 0.5
	_halo(c, light_x, r.size.y * 0.5, 204, minf(154, r.size.y * 1.4), Color(tone, 0.28))
	if kind == "ready":
		band(c, r.grow(-1), 6, Color("f6ce7a0f"), Color("f6aa4e08"))
		c.draw_style_box(UiTheme.box(accent, accent, 0, 0, 2), Rect2(1, 13, 4, r.size.y - 26))
		_halo(c, 9, r.size.y * 0.5, 16, r.size.y - 28, Color("ffd867a6"))


## 단추의 글: 금 단추는 갈색 글에 밝은 그림자, 나머지는 상아색 글에 어두운 테두리
static func lettering(c: Control, font: Font, at: Vector2, line: String, px: int, on_gold: bool, off := false) -> void:
	var dim := 0.8 if off else 1.0
	if on_gold:
		c.draw_string(font, at + Vector2(0, 2), line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("fff0a8a0"))
		c.draw_string(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(Color("4a1d05"), dim))
		return
	c.draw_string_outline(font, at + Vector2(0, 2), line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color("03071cc0"))
	c.draw_string(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(Color("fff6dd"), dim))


## 양 끝이 둥근 띠 (스위치 · 소리 막대의 길)
static func pill(c: Control, r: Rect2, top: Color, bottom: Color) -> void:
	if r.size.x < 2 or r.size.y < 2:
		return
	var radius := minf(r.size.x, r.size.y) * 0.5
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i: int in 26:
		var right := i < 13
		var at := Vector2(r.end.x - radius if right else r.position.x + radius, r.position.y + radius)
		points.append(at + Vector2.from_angle(-PI * 0.5 + PI * (i if right else i - 1) / 12.0) * radius)
		colors.append(top.lerp(bottom, (points[i].y - r.position.y) / r.size.y))
	c.draw_polygon(points, colors)
	points.append(points[0])
	colors.append(colors[0])
	c.draw_polyline_colors(points, colors, 1.0, true)


## 사각형에 두 색을 잇는 그라데이션 (위 → 아래, horizontal 이면 왼쪽 → 오른쪽). 첫 실행 로딩 화면도 쓰는 가벼운 그리기라 여기에 둔다
static func vignette(c: Control, rect: Rect2, a: Color, b: Color, horizontal := false) -> void:
	var p := rect.position
	var q := rect.end
	quad(c, PackedVector2Array([p, Vector2(q.x, p.y), q, Vector2(p.x, q.y)]),
			PackedColorArray([a, b if horizontal else a, b, a if horizontal else b]))
