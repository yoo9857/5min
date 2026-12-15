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
const MEDAL := preload("res://art/shop/vip.svg")
const Artwork := preload("res://game/app/pages/collection_art.gd")
const SEAL := {
	"character": preload("res://art/ui/icons/character.png"),
	"weapon": preload("res://art/ui/icons/weapon.png"),
	"part": preload("res://art/ui/icons/tower.png"),
}
const GOLD := Color("ffd974")
const IVORY := Color("fff7ca")
const BRONZE := Color("b86318")
const INK := Color("180f26")

var _subject: String
var _tone: Color
var _pieces: Array[Texture2D] = []
var _tier := 0
var _items: Array = []


static func create(subject: String, tone: Color, tier: int = 0) -> ShopArt:
	var art := ShopArt.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art._subject = subject
	art._tone = tone
	art._tier = tier
	var row: Dictionary = GameDB.shop.get(subject, {})
	art._items = GameDB.shop_items(row)
	var tickets := GameDB.shop_tickets(row)
	if not tickets.is_empty():
		art._subject = str(tickets.keys()[0])
	return art


## 숨겨진 탭에 원화를 미리 올리지 않는다. 도감과 같은 축소본만 공유한다.
func _load_items() -> void:
	for pair: Array in _items:
		var pool := str(pair[0])
		var id := str(pair[1])
		var path := Artwork.ROOT + "cards/" + id + ".jpg"
		if pool == "character" and ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			var eyes: Vector2 = Artwork.EYES.get(id, Vector2(204, 160))
			var crop := AtlasTexture.new()
			crop.atlas = tex
			var extent := Vector2(249, 396)
			var start := (eyes - extent * Vector2(0.5, 0.355)).clamp(Vector2.ZERO, Vector2(408, 612) - extent)
			crop.region = Rect2(start * tex.get_size() / Vector2(408, 612), extent * tex.get_size() / Vector2(408, 612))
			_pieces.append(crop)
		else:
			_pieces.append(Gacha.item_texture(pool, id))


func _draw() -> void:
	var w := size.x
	var h := size.y
	if minf(w, h) < 2.0:
		return
	var mid := size * 0.5
	var span := minf(w, h)
	if _pieces.size() != _items.size():
		_load_items()
	var ray := Vector2(minf(w, span * 1.9), h)
	draw_texture_rect(RAYS, Rect2(mid - ray * 0.5, ray), false, Color(_tone, 0.48))
	draw_texture_rect(LIGHT, Rect2(Vector2.ZERO, size), false, Color(_tone, 0.65))
	match _subject:
		"hero_bundle":
			_bundle(mid, minf(w / 400.0, h / 226.0))
		"all_in_one":
			_all_in_one(mid, span)
		"starter":
			_starter(mid, span)
		"character", "weapon", "part":
			_ticket(mid, minf(w * 0.88, h * 1.32), SEAL[_subject])
		"vip":
			_stamp(RING, mid, span, 0.0, Color(GOLD, 0.63))
			_stamp(MEDAL, mid, minf(w, h * 1.17))
			_glint(mid + Vector2(-0.34, -0.22) * span, span * 0.33)
			_glint(mid + Vector2(0.25, -0.26) * span, span * 0.25)
		"gems", "coins":
			_pile(mid, minf(span, w / 1.8), GEM if _subject == "gems" else COIN)
		"daily":
			_stamp(LOCKED, mid, span * 0.94, -0.12)
			_stamp(STAR, mid + Vector2(0.31, 0.19) * span, span * 0.46, 0.16)
			_glint(mid + Vector2(0.24, -0.31) * span, span * 0.35)
		"gold_chest", "ruby_chest":
			_treasury(mid, minf(span, w / 1.66), GEM if _subject == "ruby_chest" else COIN, true)
		_:
			_stamp(CHEST if _pieces.is_empty() else _pieces[0], mid, span * 0.92)
			for i: int in range(1, _pieces.size()):
				_stamp(_pieces[i], mid + Vector2(0.3 if i % 2 else -0.3, 0.17) * span, span * 0.39)


func _stamp(tex: Texture2D, at: Vector2, side: float, angle: float = 0.0, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var extent := tex.get_size() * (side / maxf(tex.get_width(), tex.get_height()))
	draw_set_transform(at, angle)
	draw_texture_rect(tex, Rect2(-extent * 0.5, extent), false, tint)
	draw_set_transform(Vector2.ZERO)


func _glint(at: Vector2, side: float) -> void:
	_stamp(FLARE, at, side, 0, IVORY)


## 도감 카드와 같은 눈 위치를 기준으로 자른 원화를 금박 테두리에 끼운다.
func _portrait(tex: Texture2D, at: Vector2, height: float, angle: float) -> void:
	draw_set_transform(at, angle, Vector2.ONE * height / 168.0)
	var rect := Rect2(-50, -80, 100, 160)
	draw_rect(rect.grow(6), INK)
	draw_rect(rect.grow(4), BRONZE)
	draw_rect(rect.grow(3), GOLD)
	draw_rect(rect.grow(1), INK)
	if tex != null:
		draw_texture_rect(tex, rect, false)
	draw_polygon(PackedVector2Array([Vector2(-50, 26), Vector2(50, 26), rect.end, Vector2(-50, 80)]),
			PackedColorArray([Color(INK, 0), Color(INK, 0), Color(INK, 0.78), Color(INK, 0.78)]))
	for x: int in [-1, 1]:
		for y: int in [-1, 1]:
			var point := Vector2(52 * x, 82 * y)
			draw_polygon(PackedVector2Array([point, point - Vector2(x * 15, 0), point - Vector2(0, y * 15)]),
					PackedColorArray([IVORY, GOLD, BRONZE]))
	draw_set_transform(Vector2.ZERO)


## 바깥쪽 두 장을 먼저 놓고 중앙의 두 장을 살짝 올려 네 얼굴을 모두 드러낸다.
func _bundle(mid: Vector2, unit: float) -> void:
	for i: int in [0, 3, 1, 2]:
		if i >= _pieces.size():
			continue
		var offset := i - 1.5
		var at := mid + Vector2(86 * offset, 11 if absf(offset) > 1 else -9) * unit
		_portrait(_pieces[i], at, 168 * unit, offset * 0.092)
	_glint(mid + Vector2(-92, -90) * unit, 57 * unit)
	_glint(mid + Vector2(170, 87) * unit, 41 * unit)


func _starter(mid: Vector2, side: float) -> void:
	_stamp(RING, mid, side, 0, Color(_tone, 0.82))
	if not _pieces.is_empty():
		_stamp(_pieces[0], mid, side)
	_stamp(COIN, mid + Vector2(0.31, 0.23) * side, side * 0.33, 0.18)
	_stamp(GEM, mid + Vector2(0.12, 0.33) * side, side * 0.29, -0.15)
	_glint(mid + Vector2(0.22, -0.29) * side, side * 0.27)


func _all_in_one(mid: Vector2, side: float) -> void:
	_stamp(RING, mid, side, 0, Color(GOLD, 0.78))
	var unit := minf(size.x / 1.34, side)
	for pool: String in ["character", "weapon", "part"]:
		for i: int in _items.size():
			if _items[i][0] != pool:
				continue
			match pool:
				"character":
					_portrait(_pieces[i], mid - Vector2(0.14, 0.01) * unit, unit * 0.85, -0.09)
				"weapon":
					_stamp(_pieces[i], mid + Vector2(0.29, 0.04) * unit, unit * 0.79)
				"part":
					_stamp(_pieces[i], mid + Vector2(-0.4, 0.28) * unit, unit * 0.39)
	_glint(mid + Vector2(-0.42, -0.39) * unit, unit * 0.29)
	_glint(mid + Vector2(0.43, -0.23) * unit, unit * 0.24)


## 큰 묶음일수록 한 알 → 한 줌 → 닫힌 상자 → 열린 상자로 구분한다.
func _pile(mid: Vector2, side: float, token: Texture2D) -> void:
	if _tier >= 3:
		_treasury(mid, side, token, _tier >= 5)
		return
	for layer: int in range(_tier, 0, -1):
		for sign_x: int in [-1, 1]:
			var at := mid + Vector2(sign_x * 0.32, 0.1) * layer * side
			_stamp(token, at, side * (0.71 - 0.14 * layer), sign_x * 0.27)
	var center := mid if _tier == 0 else mid - Vector2(0, 0.1) * side
	_stamp(token, center, side * (0.75 if _tier == 0 else 0.65), -0.08)
	_glint(center + Vector2(-0.19, -0.22) * side, side * 0.34)


func _treasury(mid: Vector2, side: float, token: Texture2D, full: bool) -> void:
	var closed := _subject in ["coins", "gems"] and _tier == 3
	_stamp(LOCKED if closed else CHEST, mid - Vector2(0, 0.03) * side, side * (0.94 if full else 0.84))
	if full:
		_stamp(token, mid + Vector2(-0.61, 0.23) * side, side * 0.37, -0.25)
		_stamp(token, mid + Vector2(0.57, 0.23) * side, side * 0.38, 0.23)
		_glint(mid + Vector2(0.41, -0.31) * side, side * 0.33)
	_stamp(token, mid + Vector2(-0.34, 0.22) * side, side * 0.5, -0.15)
	_stamp(COIN if _subject == "ruby_chest" else token, mid + Vector2(0.37, 0.29) * side, side * 0.39, 0.12)
	_glint(mid + Vector2(-0.47, 0.08) * side, side * 0.3)


func _ticket(mid: Vector2, width: float, seal: Texture2D) -> void:
	var tilt := -0.045 if _subject == "part" else 0.0
	for layer: int in 2:
		var angle := (-0.17 if layer == 0 else 0.12) if _subject == "weapon" else (0.12 if layer == 0 else -0.16) + tilt
		draw_set_transform(mid + Vector2(0, -0.055 if layer == 0 else 0.065) * width, angle, Vector2.ONE * width / 140.0)
		var rect := Rect2(-70, -34, 140, 68)
		var color := _tone.darkened(0.56 if layer == 0 else 0.13)
		UiTheme.box(color, Color("704323"), 3, 0, 8).draw(get_canvas_item(), rect)
		UiTheme.box(Color.TRANSPARENT, GOLD, 3, 0, 6).draw(get_canvas_item(), rect.grow(-3))
		UiTheme.box(color.darkened(0.35), Color("fff0ad"), 1, 0, 4).draw(get_canvas_item(), rect.grow(-8))
		for x: int in [-43, 43]:
			draw_dashed_line(Vector2(x, -26), Vector2(x, 26), GOLD, 2, 4)
			draw_circle(Vector2(signi(x) * 70, 0), 7, ShopSkin.INK, true, -1.0, true)
			draw_texture_rect(STAR, Rect2(signi(x) * 51 - 6, -6, 12, 12), false, IVORY)
		draw_circle(Vector2.ZERO, 29, GOLD, true, -1, true)
		draw_circle(Vector2.ZERO, 27, INK, true, -1, true)
		draw_texture_rect(LIGHT, Rect2(-29, -29, 58, 58), false, _tone)
		draw_texture_rect(seal, Rect2(-24, -24, 48, 48), false)
	draw_set_transform(Vector2.ZERO)
	_glint(mid + Vector2(0.38, -0.22) * width, width * 0.23)
