## 소환 화면 공통 금속 세공과 원화 배치. 탭과 배너는 같은 도감의 눈 좌표를 기준으로 한다.
extends RefCounted

const Art := preload("res://game/app/pages/collection_art.gd")
const Trim := preload("res://game/ui/side_trim.gd")
const Plate := preload("res://game/app/pages/summon_trim.gd")
const NIGHT := Color("080d23")
const GOLD := Color("ffc561")
const PEARL := Color("fff5c1")
const STAR := preload("res://art/gacha/spark_star.png")
const GLOW := preload("res://art/gacha/spark_dot.png")


static func portrait(hero: String) -> Texture2D:
	var path := Art.ROOT + "cards/" + hero + ".jpg"
	return load(path) as Texture2D if not hero.is_empty() and ResourceLoader.exists(path) else null


static func vignette(c: Control, rect: Rect2, a: Color, b: Color, horizontal := false) -> void:
	Trim.vignette(c, rect, a, b, horizontal)


## 왼쪽은 바탕에 섞고 오른쪽은 원화의 명암을 유지한다.
static func paint(c: Control, tex: Texture2D, r: Rect2, focus: Vector2, target: Vector2, zoom: float, fade: float, opacity := 1.0) -> void:
	if tex == null or minf(r.size.x, r.size.y) < 2.0:
		return
	var full := tex.get_size()
	var extent := r.size * minf(full.x / r.size.x, full.y / r.size.y) / zoom
	var start := (focus * full - target * extent).clamp(Vector2.ZERO, full - extent)
	var edge := clampf(fade, 0.01, 0.97)
	for i: int in 2:
		var l := 0.0 if i == 0 else edge
		var h := edge if i == 0 else 1.0
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		for at: Vector2 in [Vector2(l, 0), Vector2(h, 0), Vector2(h, 1), Vector2(l, 1)]:
			points.append(r.position + r.size * at)
			uv.append((start + extent * at) / full)
		var solid := Color(Color.WHITE, opacity)
		var left := Color(Color.WHITE, 0.0) if i == 0 else solid
		c.draw_polygon(points, PackedColorArray([left, solid, solid, left]), uv, tex)


static func eyes(hero: String) -> Vector2:
	var point: Vector2 = Art.EYES.get(hero, Vector2(204, 170))
	return point / Vector2(408, 612)


static func clear_button(b: Button) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta(ClickFx.KEEP_SCALE, true)
	var empty := StyleBoxEmpty.new()
	for key: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(key, empty)


static func tab(b: Button, art: Texture2D, focus: Vector2, tone: Color) -> void:
	if b.size.x < 40 or b.size.y < 30:
		return
	var selected := b.button_pressed
	var down := b.get_draw_mode() == BaseButton.DRAW_PRESSED
	var over := b.get_draw_mode() == BaseButton.DRAW_HOVER
	var r := Rect2(1, 3 if down else 1, b.size.x - 2, b.size.y - 6)
	var edge := PEARL if selected else GOLD if over else Color("8795b8")
	Trim.band(b, r.grow(1), 12, NIGHT, NIGHT)
	Trim.band(b, r, 11, edge, GOLD if selected else Color("34466b"))
	Trim.band(b, r.grow(-2), 10, Color("283653"), NIGHT)
	var fill := r.grow(-4)
	paint(b, art, fill, focus, Vector2(0.53, 0.35), 1.22, 0.01, 1.0 if selected else 0.86)
	vignette(b, fill, Color(NIGHT, 0.02), Color(NIGHT, 0.97))
	var bottom := Rect2(fill.position.x, fill.end.y - 37, fill.size.x, 37)
	vignette(b, bottom, Color(tone, 0.0), Color(tone, 0.5 if selected else 0.04))
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			var corner := fill.get_center() + fill.size * Vector2(x, y) * 0.5
			b.draw_colored_polygon(PackedVector2Array([corner, corner - Vector2(x * 7, 0), corner - Vector2(0, y * 7)]), NIGHT)
			var tip := corner + Vector2(x * 3, y * 3)
			b.draw_line(tip - Vector2(x * 10, 0), tip - Vector2(0, y * 10), edge, 1.6, true)
	if selected:
		var pos := Vector2(r.get_center().x, r.end.y - 1)
		Trim._halo(b, pos.x, pos.y, r.size.x - 9, 18, GOLD)
		Trim.stone(b, pos, Vector2(12, 6), tone.lightened(0.25))
		b.draw_texture_rect(STAR, Rect2(r.end.x - 65, -9, 49, 26), false, PEARL)


static func small_button(b: Button, back: bool, primary := false) -> void:
	if b.size.x < 40 or b.size.y < 40:
		return
	var down := b.get_draw_mode() == BaseButton.DRAW_PRESSED
	var style := Plate.Style.GOLD if primary else Plate.Style.NAVY
	var r := Plate.plate(b, Rect2(Vector2.ZERO, b.size), style, down, b.get_draw_mode() == BaseButton.DRAW_HOVER)
	if back:
		var mid := r.get_center() - Vector2(0, 11)
		var line := PackedVector2Array([mid + Vector2(7, -11), mid - Vector2(5, 0), mid + Vector2(7, 11)])
		b.draw_polyline(line, NIGHT, 10, true)
		b.draw_polyline(line, PEARL, 5, true)
	var font := b.get_theme_font("font")
	var px := 26 if primary else 19 if back else 21
	var caption := b.accessibility_name
	while px > 14 and font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r.size.x - 12:
		px -= 1
	var y := r.get_center().y + (15 if back else 0) + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	var at := Vector2(r.position.x, roundf(y))
	if not primary:
		b.draw_string_outline(font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, 3, NIGHT)
	b.draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, Color("4d210c") if primary else ShopSkin.IVORY)


static func border(c: Control) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	Trim.band(c, r, 17, PEARL, Color("915327"))
	Trim.band(c, r.grow(-2), 16, Color("6b351f"), GOLD)
	Trim.band(c, r.grow(-4), 14, NIGHT, NIGHT)


static func corners(c: Control) -> void:
	for x: float in [-1, 1]:
		for y: float in [-1, 1]:
			var p := c.size * Vector2(0.0 if x > 0 else 1.0, 0.0 if y > 0 else 1.0)
			c.draw_set_transform(p, 0, Vector2(x, y))
			c.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(17, 0), Vector2(0, 17)]), NIGHT)
			c.draw_polyline(PackedVector2Array([Vector2(0, 52), Vector2(0, 16), Vector2(16, 0), Vector2(62, 0)]), GOLD, 2.2, true)
			c.draw_line(Vector2(3, 18), Vector2(18, 3), PEARL, 1.3, true)
			Trim.stone(c, Vector2(10, 10), Vector2(4, 4), Color("6fe7ff"))
			c.draw_set_transform(Vector2.ZERO)


static func progress(c: Control, value: int, limit: int, tone: Color) -> void:
	var w := c.size.x
	var at := c.size.y * 0.5
	if w < 40 or limit <= 0:
		return
	var fill := (w - 16) * clampf(float(value) / limit, 0, 1)
	Trim.band(c, Rect2(0, at - 6, w, 12), 5, Color("5a5078"), Color("cfad6c"))
	Trim.band(c, Rect2(1, at - 5, w - 2, 10), 4, Color("07081a"), Color("243151"))
	if fill > 1:
		Trim.band(c, Rect2(5, at - 4, fill + 5, 8), 4, tone.lightened(0.59), tone.darkened(0.24))
		Trim._halo(c, fill + 8, at, 52, 18, Color(tone, 0.75))
	for i: int in range(5, limit, 5):
		var x := 8 + (w - 16) * i / limit
		c.draw_line(Vector2(x, at - 4), Vector2(x, at + 4), Color("0c162898"), 2)
	Trim.stone(c, Vector2(8 + fill, at), Vector2(6, 7), tone)
	Trim.stone(c, Vector2(w - 8, at), Vector2(9, 9), GOLD)


## 실제 지급된 여러 장의 등급을 합산한다. 확인 단추가 보일 때와 화면 크기가 바뀔 때만 그린다.
static func results(c: Control, pool: String, items: Array[Dictionary], top: float) -> void:
	if items.size() < 2 or top < 116:
		return
	var font := c.get_theme_font("font", "Label")
	var count := {}
	for item: Dictionary in items:
		var rarity := str(item["rarity"])
		count[rarity] = int(count.get(rarity, 0)) + 1
	var mid := Vector2(c.size.x * 0.5, minf(top * 0.595 - 26, top - 101) - c.position.y)
	var title := T.t("gacha.result.heading", [T.t("gacha.title." + pool), items.size()])
	var px := 40
	var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while w > minf(c.size.x - 104, 514) and px > 22:
		px -= 1
		w = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var origin := (mid + Vector2(-w * 0.5, 10)).round()
	Trim._halo(c, mid.x, mid.y, c.size.x, 165, Color("100b26dd"))
	c.draw_string_outline(font, origin, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, NIGHT)
	c.draw_string(font, origin, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, PEARL)
	for side: float in [-1, 1]:
		var at := mid + Vector2(side * (w * 0.5 + 22), -3)
		c.draw_line(at, mid + Vector2(side * 291, -3), GOLD, 1.7, true)
		Trim.stone(c, at, Vector2(9, 7), GOLD)
		c.draw_texture_rect(STAR, Rect2(at - Vector2(18, 15), Vector2(36, 30)), false, PEARL)
	var slot := minf(187, (c.size.x - 76.0) / count.size())
	var center := mid + Vector2(0, 58)
	var half := slot * count.size() * 0.5
	var ribbon := Rect2(center - Vector2(half + 15, 27), Vector2(half * 2 + 30, 54))
	Trim.band(c, ribbon.grow(2), 17, NIGHT, NIGHT)
	Trim.band(c, ribbon, 15, Color("f1cb83"), Color("875127"))
	Trim.band(c, ribbon.grow(-1.6), 14, Color("213051"), Color("080e22"))
	for side: int in [-1, 1]:
		var pin := center + Vector2(side * (half + 9), 0)
		Trim.stone(c, pin, Vector2(6, 9), GOLD)
		c.draw_line(center + Vector2(0, 25), pin + Vector2(-side * 12, 25), Color("e5b76990"), 1.0, true)
	var x := center.x - half
	for key: String in ["legend", "epic", "rare", "common"]:
		if not count.has(key):
			continue
		if x > center.x - half:
			var p := Vector2(x, center.y)
			c.draw_line(p - Vector2(0, 15), p + Vector2(0, 15), Color("ffdb9755"), 1.4, true)
			Trim.stone(c, p, Vector2(3.0, 4.5), Color("ddba79"))
		_total(c, font, Vector2(x + slot * 0.5, center.y), slot - 24, key, count[key])
		x += slot


static func _total(c: Control, font: Font, mid: Vector2, width: float, key: String, amount: int) -> void:
	var rank := Gacha.rank(key)
	var text := TowerPage.rarity_name(key)
	var quantity := str(amount)
	var tone: Color = TowerPage.RARITY_COLORS[key]
	var crest_width := Plate.SIGILS[rank].get_width() * 0.25
	var k := 0.85 if width > 160 else 0.74
	var px := 22
	var n := font.get_string_size(quantity, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while w + n + crest_width * k + 14 > width and px > 13:
		px -= 1
		k = maxf(k - 0.035, 0.54)
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var start := mid - Vector2((w + n + crest_width * k + 14) * 0.5, 0)
	var baseline := (start + Vector2(crest_width * k + 6, px * 0.36)).round()
	Trim._halo(c, mid.x, mid.y, width, 49, Color(tone, 0.25))
	Plate.crest(c, start + Vector2(crest_width * k * 0.5, 0), rank, tone, k)
	c.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, NIGHT)
	c.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tone.lightened(0.66))
	var at := Vector2(baseline.x + w + 8, roundf(mid.y + 9))
	c.draw_string_outline(font, at, quantity, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 4, NIGHT)
	c.draw_string(font, at, quantity, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
