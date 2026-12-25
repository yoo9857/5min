## 등급 표식. 등급마다 색과 보석의 세공(각의 수)이 다르다. 두 모습이 있다:
## BANNER = 세로 화면의 원화 위에 거는 깃발, SEAL = 펼친 책에서 이름 앞에 크게 찍은 봉인.
extends Control

enum Look { BANNER, SEAL }

const SPARK := preload("res://art/gacha/spark_star.png")
const LIGHT := preload("res://art/gacha/spark_dot.png")
const Album := preload("res://game/app/pages/collection_album.gd")
## 등급 색 (깃발). 봉인은 그림 (tools/art/gen_album.py), 봉인의 순서 = Album.TONES 의 순서
const RANK := {
	"common": Color("8795aa"), "rare": Color("168eff"), "epic": Color("b048fe"), "legend": Color("ffb31f"),
}
const GOLD := Color("f3b74d")
const PALE := Color("fff6bb")
const DARK := Color("532513")
var rarity := "rare"
var look := Look.BANNER:
	set(value):
		look = value
		queue_redraw()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func display(id: String) -> void:
	if rarity != id:
		rarity = id
		queue_redraw()


func _draw() -> void:
	var tone: Color = RANK[rarity]
	if look == Look.SEAL:
		Album.seal(self, Rect2(Vector2.ZERO, size), rarity)
		return
	var x := size.x * 0.5
	var y := size.y
	for inset: float in [0, 1.6, 4.0, 7.0]:
		var a := Vector2(inset, -2)
		var b := Vector2(size.x - inset, y - 19 - inset)
		var colors := [Color("190f22ba"), Color("2b1119"), Color("180c1c")]
		if inset > 0:
			colors = [PALE, GOLD.darkened(0.36), GOLD] if inset < 3 else [tone.darkened(0.47), tone.darkened(0.74), tone.darkened(0.13)]
		var shape := PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(x, y - inset), Vector2(inset, b.y)])
		if inset < 6.0:
			draw_polygon(shape, PackedColorArray([colors[0], colors[0], colors[1], colors[2], colors[1]]))
		else:
			draw_polyline(shape, Color(GOLD, 0.8), 1.3, true)
	var center := Vector2(x, 27)
	draw_texture_rect(LIGHT, Rect2(center - Vector2(43, 26), Vector2(86, 52)), false, tone)
	for side: float in [-1.0, 1.0]:
		draw_set_transform(center, 0, Vector2(side, 1))
		for i: int in 3:
			var start := Vector2(11 - i * 2, -5 + i * 7)
			var edge := Vector2(32 - i * 4, -12 + 10 * i)
			draw_polygon(PackedVector2Array([start, edge, edge + Vector2(-4, 7), start + Vector2(0, 6)]),
					PackedColorArray([GOLD, PALE, GOLD, DARK]))
		draw_set_transform(Vector2.ZERO)
	_jewel(center, 24)
	draw_texture_rect(SPARK, Rect2(x - 9, y - 23, 18, 18), false, PALE)


## 깃발의 봉인 (radius = 반지름)
func _jewel(center: Vector2, radius: float) -> void:
	Album.seal(self, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), rarity)
