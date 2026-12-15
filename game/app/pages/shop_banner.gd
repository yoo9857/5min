## 스페셜과 올인원의 전면 원화. 글자와 입력은 ShopPage가 위에 얹는다.
extends Control


static func create(id: String) -> Control:
	var panel := KeyVisual.new()
	panel.offer = id
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	panel.clip_contents = true
	return panel


class KeyVisual:
	extends Control

	const Art := preload("res://game/app/pages/collection_art.gd")
	const INK := Color("080e24")
	const SUN := Color("ffce6a")
	const PEARL := Color("fffae0")
	const CARD := Vector2(408, 612)
	## 각 칸의 위·아래 경계, 눈높이와 배율. 비스듬한 경계와 별개로 얼굴 비율은 유지한다.
	const TOP := [0.0, 0.326, 0.556, 0.808, 1.0]
	const FOOT := [0.0, 0.156, 0.408, 0.665, 1.0]
	const EYES_Y := [0.365, 0.304, 0.349, 0.3]
	const ZOOM := [1.16, 1.03, 1.22, 1.04]

	var offer := ""
	var _faces: Array[Texture2D] = []
	var _eyes: Array[Vector2] = []
	var _blade: Texture2D
	var _rune: Texture2D
	var _star: Texture2D
	var _glow: Texture2D
	var _rays: Texture2D
	var _shine: TextureRect
	var _entrance: Tween


	func _ready() -> void:
		_shine = TextureRect.new()
		_shine.texture = preload("res://art/gacha/spark_star.png")
		_shine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shine.size = Vector2(116, 66)
		_shine.pivot_offset = _shine.size * 0.5
		add_child(_shine)
		visibility_changed.connect(_catch_light)
		_catch_light()


	func _catch_light() -> void:
		if _entrance != null:
			_entrance.kill()
		_shine.visible = is_visible_in_tree()
		if not _shine.visible:
			return
		_shine.scale = Vector2.ZERO
		_entrance = create_tween().set_trans(Tween.TRANS_SINE)
		_entrance.tween_interval(0.18)
		_entrance.tween_method(_spark, 0.0, 1.0, 0.8)


	func _spark(phase: float) -> void:
		var point := Vector2(0.87, 0.155)
		if offer == "hero_bundle":
			point.y = 0.05 + 0.59 * phase
			point.x = lerpf(TOP[2], FOOT[2], point.y)
		_shine.position = size * point - _shine.pivot_offset
		_shine.scale = Vector2.ONE * sin(PI * phase)
		_shine.rotation = phase * 0.44 - 0.22


	func _load_art() -> void:
		_star = load("res://art/gacha/spark_star.png") as Texture2D
		_glow = load("res://art/gacha/spark_dot.png") as Texture2D
		if offer == "all_in_one":
			_rays = load("res://art/gacha/rays_wide.png") as Texture2D
		for pair: Array in GameDB.shop_items(GameDB.shop[offer]):
			var id := str(pair[1])
			match str(pair[0]):
				"character":
					var path := Art.ROOT + "cards/" + id + ".jpg"
					if ResourceLoader.exists(path):
						_faces.append(load(path) as Texture2D)
						_eyes.append(Art.EYES.get(id, Vector2(204, 160)))
				"weapon":
					_blade = Gacha.item_texture("weapon", id)
				"part":
					_rune = Gacha.item_texture("part", id)


	func _draw() -> void:
		if size.x < 2 or size.y < 2:
			return
		if _star == null:
			_load_art()
		draw_rect(Rect2(Vector2.ZERO, size), INK)
		if offer == "hero_bundle":
			_company()
		else:
			_paladin()
		_frame()


	func _frame() -> void:
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), Color(SUN, 0.65), false, 1.5)
		for x: float in [-1, 1]:
			for y: float in [-1, 1]:
				var edge := Vector2(0.0 if x > 0 else size.x, 0.0 if y > 0 else size.y)
				draw_set_transform(edge, 0, Vector2(x, y))
				draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(24, 0), Vector2(0, 24)]), INK)
				draw_polyline(PackedVector2Array([Vector2(1, 58), Vector2(1, 19), Vector2(19, 1), Vector2(64, 1)]), SUN, 2, true)
				draw_line(Vector2(6, 21), Vector2(21, 6), PEARL, 1.4, true)
				draw_set_transform(Vector2.ZERO)


	## 동일한 도감 좌표에서 잘라낸다. 텍스처 해상도와 무관하게 UV를 눈에 맞춘다.
	func _paint(index: int, points: PackedVector2Array, target: Vector2, zoom: float) -> void:
		if index >= _faces.size():
			return
		var uv := PackedVector2Array()
		for point: Vector2 in points:
			uv.append((_eyes[index] + (point - target) / zoom) / CARD)
		draw_polygon(points, PackedColorArray([Color.WHITE]), uv, _faces[index])


	func _gradient(rect: Rect2, a: Color, b: Color, across: bool = false) -> void:
		var p := rect.position
		var q := rect.end
		draw_polygon(PackedVector2Array([p, Vector2(q.x, p.y), q, Vector2(p.x, q.y)]),
				PackedColorArray([a, b if across else a, b, a if across else b]))


	func _stamp(tex: Texture2D, at: Vector2, extent: Vector2, tint: Color) -> void:
		draw_texture_rect(tex, Rect2(at - extent * 0.5, extent), false, tint)


	func _flare(at: Vector2, span: float) -> void:
		_stamp(_glow, at, Vector2.ONE * span * 1.4, Color(SUN, 0.5))
		_stamp(_star, at, Vector2.ONE * span, PEARL)


	func _company() -> void:
		var w := size.x
		var h := size.y
		for i: int in 4:
			var a := Vector2(float(TOP[i]) * w, 0)
			var b := Vector2(float(TOP[i + 1]) * w, 0)
			var c := Vector2(float(FOOT[i + 1]) * w, h)
			var d := Vector2(float(FOOT[i]) * w, h)
			var y := float(EYES_Y[i])
			var center := (a.lerp(d, y) + b.lerp(c, y)) * 0.5
			var zoom := float(ZOOM[i]) * maxf(w / 676.0, h / 370.0)
			_paint(i, PackedVector2Array([a, b, c, d]), center, zoom)
		for i: int in range(1, 4):
			var a := Vector2(float(TOP[i]) * w, 0)
			var b := Vector2(float(FOOT[i]) * w, h)
			var edge := Vector2(27, 0)
			draw_polygon(PackedVector2Array([a - edge, a, b, b - edge]),
					PackedColorArray([Color(INK, 0), Color(INK, 0.54), Color(INK, 0.86), Color(INK, 0)]))
			draw_line(a, b, Color("321b37"), 7, true)
			draw_line(a, b, SUN, 3.2, true)
			draw_line(a + Vector2(1, 0), b + Vector2(1, 0), PEARL, 1.2, true)
			var where := 0.17 if i == 2 else 0.5 - i * 0.044
			_flare(a.lerp(b, where), 57 if i == 2 else 44)
		_gradient(Rect2(0, 0, w, 76), Color(INK, 0.48), Color(INK, 0))
		_gradient(Rect2(0, h - 164, w, 89), Color(INK, 0), Color(INK, 0.85))
		_gradient(Rect2(0, h - 75, w, 75), Color(INK, 0.85), INK)
		_stamp(_glow, Vector2(w * 0.2, h - 52), Vector2(355, 164), Color("2c68c04a"))


	func _paladin() -> void:
		var w := size.x
		var h := size.y
		var eye := Vector2(w * 0.747, h * 0.286)
		var scale_px := clampf(maxf(w / 566.0, h / 400.0), 1.0, w / 330.0)
		var start := maxf(1.0, eye.x - 200.0 * scale_px)
		var wine := Color("401b3e")
		_gradient(Rect2(Vector2.ZERO, size), wine, INK)
		_paint(0, PackedVector2Array([Vector2(start, 0), Vector2(w, 0), size, Vector2(start, h)]), eye, scale_px)
		var shade := Color("23152f")
		_gradient(Rect2(0, 0, start, h), Color("341936"), shade, true)
		_gradient(Rect2(start, 0, w * 0.52 - start, h), shade, Color(shade, 0.78), true)
		_gradient(Rect2(w * 0.52, 0, w * 0.16, h), Color(shade, 0.78), Color(shade, 0), true)
		_gradient(Rect2(0, 0, w * 0.6, h), Color(INK, 0.53), Color(INK, 0), true)
		_gradient(Rect2(0, h * 0.47, w, h * 0.53), Color(INK, 0), Color(INK, 0.97))
		_stamp(_glow, Vector2(w * 0.54, h * 0.19), Vector2(w * 0.48, h), Color("f967394a"))
		_stamp(_glow, Vector2(w * 0.95, 25), Vector2(310, 300), Color("fff0ac8c"))
		_flare(Vector2(w * 0.9, h * 0.15), 75)
		_equipment()


	func _equipment() -> void:
		var k := minf(size.x / 676.0, size.y / 418.0)
		var at := size - Vector2(154, 92) * k
		_stamp(_rays, at, Vector2(346, 255) * k, Color("ffb754ad"))
		_stamp(_glow, at, Vector2(319, 184) * k, Color("e5782ebb"))
		if _blade != null:
			var center := at + Vector2(42, -19) * k
			var cut := PackedVector2Array([Vector2(0.5, 0), Vector2(0.91, 0), Vector2(0.78, 0.6),
					Vector2(0.62, 1), Vector2(0, 1), Vector2(0, 0.41)])
			var dst := PackedVector2Array()
			for p: Vector2 in cut:
				dst.append(center + (p - Vector2.ONE * 0.5) * 204 * k)
			draw_polygon(dst, PackedColorArray([Color.WHITE]), cut, _blade)
			_flare(center + Vector2(56, -74) * k, 49 * k)
		if _rune != null:
			var point := at + Vector2(-44, 15) * k
			var span := _rune.get_size() * (121.0 * k / maxf(_rune.get_width(), _rune.get_height()))
			_stamp(_rune, point + Vector2(3, 6), span, Color(INK, 0.75))
			_stamp(_rune, point, span, Color.WHITE)
			_flare(point + Vector2(-36, -34) * k, 36 * k)
