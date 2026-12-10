## 메뉴 아이콘. art/ui/icons/<kind>.png 가 있으면 그 그림, 없으면 코드로 그린 벡터 아이콘 (그림이 생기면 코드 수정 없이 바뀜).
## kind: character · tower · battle · weapon · gacha · coin · gem
class_name IconView
extends Control

const ICON_DIR := "res://art/ui/icons/%s.png"
const KINDS: Array[String] = ["character", "tower", "battle", "weapon", "gacha", "coin", "gem"]
const LINE := 0.075

var kind := ""
var tint := Color.WHITE
var _texture: Texture2D


static func create(p_kind: String, size_px: float, p_tint: Color = Color.WHITE) -> IconView:
	var v := IconView.new()
	v.kind = p_kind
	v.tint = p_tint
	v.custom_minimum_size = Vector2(size_px, size_px)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := ICON_DIR % p_kind
	if ResourceLoader.exists(path):
		v._texture = load(path) as Texture2D
	return v


func set_tint(c: Color) -> void:
	tint = c
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) * 0.5
	if _texture != null:
		draw_texture_rect(_texture, Rect2(o, Vector2(s, s)), false, tint)
		return
	var w := maxf(2.0, s * LINE)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match kind:
		"character":
			draw_circle(p.call(0.5, 0.52), s * 0.32, tint)
			draw_rect(Rect2(p.call(0.18, 0.5), Vector2(0.64, 0.12) * s), tint.darkened(0.25))
			draw_rect(Rect2(p.call(0.3, 0.62), Vector2(0.4, 0.14) * s), Color(0, 0, 0, 0.35))
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.06), p.call(0.62, 0.22), p.call(0.5, 0.3), p.call(0.44, 0.2)]), UiTheme.ACCENT)
		"tower":
			draw_rect(Rect2(p.call(0.28, 0.4), Vector2(0.44, 0.5) * s), tint)
			for i: int in 3:
				draw_rect(Rect2(p.call(0.24 + i * 0.19, 0.28), Vector2(0.14, 0.14) * s), tint)
			draw_rect(Rect2(p.call(0.44, 0.66), Vector2(0.12, 0.24) * s), Color(0, 0, 0, 0.35))
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.04), p.call(0.62, 0.22), p.call(0.38, 0.22)]), tint)
		"battle":
			draw_line(p.call(0.18, 0.18), p.call(0.82, 0.82), tint, w * 1.3, true)
			draw_line(p.call(0.82, 0.18), p.call(0.18, 0.82), tint, w * 1.3, true)
			draw_line(p.call(0.26, 0.62), p.call(0.38, 0.74), tint, w * 2.0, true)
			draw_line(p.call(0.74, 0.62), p.call(0.62, 0.74), tint, w * 2.0, true)
		"weapon":
			draw_line(p.call(0.24, 0.76), p.call(0.8, 0.2), tint, w * 1.8, true)
			draw_line(p.call(0.18, 0.58), p.call(0.42, 0.82), tint, w * 1.6, true)
			draw_circle(p.call(0.18, 0.82), s * 0.07, tint)
		"gacha":
			draw_circle(p.call(0.5, 0.56), s * 0.34, tint)
			draw_rect(Rect2(p.call(0.16, 0.54), Vector2(0.68, 0.06) * s), Color(0, 0, 0, 0.35))
			draw_circle(p.call(0.5, 0.57), s * 0.08, Color(0, 0, 0, 0.35))
			_star(p.call(0.8, 0.16), s * 0.11)
		"coin":
			draw_circle(p.call(0.5, 0.5), s * 0.42, tint)
			draw_arc(p.call(0.5, 0.5), s * 0.3, 0.0, TAU, 24, tint.darkened(0.3), w, true)
		"gem":
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.1), p.call(0.88, 0.4), p.call(0.5, 0.92), p.call(0.12, 0.4)]), tint)
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.1), p.call(0.88, 0.4), p.call(0.5, 0.4)]), tint.lightened(0.35))
		_:
			draw_circle(p.call(0.5, 0.5), s * 0.3, tint)


func _star(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i: int in 8:
		var a := TAU * i / 8.0 - PI * 0.5
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.35))
	draw_colored_polygon(pts, tint.lightened(0.4))
