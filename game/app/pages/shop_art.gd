## 카드 안의 전시대. 실제 상품의 초상화와 장비 그림을 사용하며 크기는 칸에 맞춘다.
class_name ShopArt
extends Control

const GEM := preload("res://art/ui/icons/gem.png")
const COIN := preload("res://art/ui/icons/coin.png")
const CHEST := preload("res://art/story/chest_open.png")
const LOCKED := preload("res://art/ui/icons/gacha.png")
const STAR := preload("res://art/story/star_on.png")
const RING := preload("res://art/gacha/circle_outer.png")
const FLARE := preload("res://art/gacha/spark_star.png")
const LIGHT := preload("res://art/gacha/spark_dot.png")
const RAYS := preload("res://art/gacha/rays_wide.png")
const SEAL := {
	"character": preload("res://art/ui/icons/character.png"),
	"weapon": preload("res://art/ui/icons/weapon.png"),
	"part": preload("res://art/ui/icons/tower.png"),
}
const GOLD := Color("ffcf74")

var _subject: String
var _tone: Color
var _pieces: Array[Texture2D] = []
var _tier := 0


static func create(subject: String, tone: Color, tier: int = 0) -> ShopArt:
	var art := ShopArt.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art._subject = subject
	art._tone = tone
	art._tier = tier
	var row: Dictionary = GameDB.shop.get(subject, {})
	for pair: Array in GameDB.shop_items(row):
		art._pieces.append(Gacha.item_texture(str(pair[0]), str(pair[1])))
	if not GameDB.shop_tickets(row).is_empty():
		art._subject = str(GameDB.shop_tickets(row).keys()[0])
	return art


func _draw() -> void:
	var w := size.x
	var h := size.y
	if minf(w, h) < 2.0:
		return
	var mid := size * 0.5
	var span := minf(w, h)
	var ray := Vector2(minf(w, span * 1.65), h)
	draw_texture_rect(RAYS, Rect2(mid - ray * 0.5, ray), false, Color(_tone, 0.33))
	draw_texture_rect(LIGHT, Rect2(Vector2.ZERO, size), false, Color(_tone, 0.56))
	match _subject:
		"hero_bundle":
			for i: int in _pieces.size():
				var front := i % 2 == 1
				var x := [0.36, 0.2, 0.81, 0.63]
				_stamp(_pieces[i], Vector2(w * float(x[i % 4]), h * (0.565 if front else 0.42)), h * (0.84 if front else 0.79))
		"character", "weapon", "part":
			_ticket(mid, minf(w * 0.68, h * 1.18), SEAL[_subject])
		"vip":
			_medal(mid, minf(span, w * 0.78))
		"gems", "coins":
			var fit := 0.67 if _tier in [2, 5] else 0.91
			_pile(mid, minf(span, w * fit), GEM if _subject == "gems" else COIN)
		"daily":
			_stamp(LOCKED, mid, span * 0.94, -0.12)
			_stamp(STAR, mid + Vector2(0.31, 0.19) * span, span * 0.46, 0.16)
		"gold_chest", "ruby_chest":
			_stamp(CHEST, mid, span * 0.96)
			var token := GEM if _subject == "ruby_chest" else COIN
			_stamp(token, mid + Vector2(-0.42, 0.23) * span, span * 0.44, -0.26)
			_stamp(token, mid + Vector2(0.36, 0.31) * span, span * 0.33, 0.24)
		_:
			span = minf(span, w * (0.68 if _pieces.size() > 1 else 0.9))
			_stamp(RING, mid, span, 0.0, Color(_tone, 0.65))
			if _pieces.is_empty():
				_stamp(CHEST, mid, span * 0.8)
			else:
				_stamp(_pieces[0], mid, span * 1.13)
				for i: int in range(1, _pieces.size()):
					_stamp(_pieces[i], mid + Vector2(0.4 if i % 2 else -0.43, 0.17) * span, span * (0.74 if i % 2 else 0.39))
	for point: Vector2 in [Vector2(0.18, 0.32), Vector2(0.77, 0.21), Vector2(0.88, 0.62)]:
		_stamp(FLARE, point * size, span * (0.3 if point.x < 0.8 else 0.17))


func _stamp(tex: Texture2D, at: Vector2, side: float, angle: float = 0.0, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var extent := tex.get_size() * (side / maxf(tex.get_width(), tex.get_height()))
	draw_set_transform(at, angle)
	draw_texture_rect(tex, Rect2(-extent * 0.5, extent), false, tint)
	draw_set_transform(Vector2.ZERO)


## 큰 묶음일수록 한 알 → 한 줌 → 상자. 가장 큰 두 묶음에도 같은 통화의 문양을 쓴다.
func _pile(mid: Vector2, side: float, token: Texture2D) -> void:
	var count := mini(_tier, 5)
	if count == 0:
		_stamp(token, mid, side * 0.66, -0.08)
		return
	if count >= 3:
		_stamp(LOCKED if count == 3 else CHEST, mid + Vector2.UP * side * 0.07, side * (0.92 if count == 5 else 0.8))
		mid.y += side * 0.21
	for layer: int in (2 if count == 2 or count == 5 else 1):
		for sign_x: int in [-1, 1]:
			var x := sign_x * (0.29 + 0.22 * layer)
			_stamp(token, mid + Vector2(x, 0.03 + 0.11 * layer) * side, side * (0.5 - 0.12 * layer), sign_x * 0.27)
	_stamp(token, mid + Vector2(0, -0.14 if count < 3 else 0.01) * side, side * (0.58 if count < 3 else 0.45))


func _ticket(mid: Vector2, width: float, seal: Texture2D) -> void:
	for layer: int in 2:
		draw_set_transform(mid + Vector2(0, -0.055 if layer == 0 else 0.065) * width, 0.12 if layer == 0 else -0.16, Vector2.ONE * width / 140.0)
		var rect := Rect2(-70, -34, 140, 68)
		var color := _tone.darkened(0.56 if layer == 0 else 0.13)
		UiTheme.box(color, Color("704323"), 3, 0, 8).draw(get_canvas_item(), rect)
		UiTheme.box(Color.TRANSPARENT, GOLD, 3, 0, 6).draw(get_canvas_item(), rect.grow(-3))
		UiTheme.box(color.darkened(0.35), Color("fff0ad"), 1, 0, 4).draw(get_canvas_item(), rect.grow(-8))
		for x: int in [-43, 43]:
			draw_dashed_line(Vector2(x, -26), Vector2(x, 26), GOLD, 2, 4)
			draw_circle(Vector2(signi(x) * 70, 0), 7, ShopSkin.INK, true, -1.0, true)
		draw_texture_rect(seal, Rect2(-28, -28, 56, 56), false)
	draw_set_transform(Vector2.ZERO)


func _medal(mid: Vector2, side: float) -> void:
	_stamp(RING, mid, side, 0.0, Color(1.0, 0.8, 0.42, 0.76))
	draw_set_transform(mid, 0.0, Vector2.ONE * side / 180.0)
	for k: int in [-1, 1]:
		for i: int in 3:
			var top := -38.0 + i * 21.0
			var reach := k * (113.0 - 14.0 * i)
			draw_polygon(PackedVector2Array([Vector2(k * 37, top + 15), Vector2(reach, top - 15), Vector2(reach - k * 16, top + 14), Vector2(k * 36, top + 37)]),
					PackedColorArray([Color("c57929"), Color("fff7ca"), GOLD, Color("995918")]))
		draw_colored_polygon(PackedVector2Array([Vector2(k * 8, 38), Vector2(k * 39, 23), Vector2(k * 54, 78), Vector2(k * 32, 69), Vector2(k * 15, 85)]), Color("a02b42"))
	for ring: Array in [[58, "854927"], [55, "ffedba"], [51, "d69a38"], [46, "351d35"], [42, "9b2742"]]:
		draw_circle(Vector2.ZERO, float(ring[0]), Color(str(ring[1])), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	_stamp(STAR, mid, side * 0.43)
	_stamp(GEM, mid - Vector2(0, 0.31) * side, side * 0.18)
