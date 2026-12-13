## 별 줄: 얻은 별은 금색, 못 얻은 별은 어둡게. 별 그림(StoryArt star_on · star_off)이 있으면 그것, 없으면 도형으로 그린다 (스테이지 기록 · 결과 화면)
class_name StarRow
extends Control

const POINTS := 5
const INNER := 0.46
const GAP := 0.16
const EDGE := Color(0.24, 0.14, 0.04)
## 별 그림(art/story/star_on · star_off)은 빛 번짐 여백이 있어 도형보다 이만큼 크게 그린다
const ART_GROW := 1.25
const EMPTY := Color(0.2, 0.18, 0.26, 0.85)

var stars := 0
var of := 3
var star_size := 28.0


func _init(p_stars: int = 0, p_size: float = 28.0, p_of: int = 3) -> void:
	stars = p_stars
	of = p_of
	star_size = p_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(star_size * of + star_size * GAP * (of - 1), star_size)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func set_stars(n: int) -> void:
	stars = n
	queue_redraw()


func _draw() -> void:
	var total := star_size * of + star_size * GAP * (of - 1)
	var left := (size.x - total) * 0.5
	for i: int in of:
		var centre := Vector2(left + star_size * 0.5 + i * star_size * (1.0 + GAP), size.y * 0.5)
		var art := StoryArt.tex("star_on" if i < stars else "star_off")
		if art != null:
			draw_texture_rect(art, Rect2(centre - Vector2(star_size, star_size) * ART_GROW * 0.5, Vector2(star_size, star_size) * ART_GROW), false)
			continue
		var shape := star_points(centre, star_size * 0.5)
		draw_colored_polygon(shape, UiTheme.GOLD if i < stars else EMPTY)
		shape.append(shape[0])
		draw_polyline(shape, EDGE, maxf(1.5, star_size * 0.07), true)


static func star_points(centre: Vector2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in POINTS * 2:
		var r := radius if k % 2 == 0 else radius * INNER
		out.append(centre + Vector2.UP.rotated(PI * k / POINTS) * r)
	return out
