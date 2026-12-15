## 원화 위의 등급 표식. 어두운 띠와 금실, 등급별로 다른 보석의 세공을 함께 그린다.
extends Control

const SPARK := preload("res://art/gacha/spark_star.png")
const LIGHT := preload("res://art/gacha/spark_dot.png")
const RANK := {
	"common": [Color("8795aa"), 4], "rare": [Color("168eff"), 4],
	"epic": [Color("b048fe"), 6], "legend": [Color("ff9c18"), 8],
}
const GOLD := Color("f3b74d")
const PALE := Color("fff6bb")
const DARK := Color("532513")
var rarity := "rare"


func display(id: String) -> void:
	if rarity != id:
		rarity = id
		queue_redraw()


func _draw() -> void:
	var tone: Color = RANK[rarity][0]
	var sides: int = RANK[rarity][1]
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
	_gem(center, sides, 20, DARK)
	_gem(center, sides, 18.5, GOLD)
	_gem(center, sides, 15, Color("35162b"))
	_gem(center, sides, 13.5, tone)
	draw_texture_rect(SPARK, Rect2(center - Vector2(18, 23), Vector2(25, 25)), false, Color.WHITE)
	draw_texture_rect(SPARK, Rect2(x - 9, y - 23, 18, 18), false, PALE)


func _gem(center: Vector2, count: int, radius: float, tone: Color) -> void:
	for i: int in count:
		var a := Vector2.UP.rotated(TAU * i / count) * radius
		var b := Vector2.UP.rotated(TAU * (i + 1) / count) * radius
		var face := tone.lightened(0.6) if i == count - 1 or i == 0 else tone.darkened(0.5)
		draw_polygon(PackedVector2Array([center, center + a, center + b]),
				PackedColorArray([tone.lightened(0.25), face, tone.darkened(0.35)]))
