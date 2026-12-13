## 화면 밖에서 다가오는 웨이브의 출발 방향. 회전축이 중앙인 관문 메달.
extends Control

const ART := preload("res://game/battle/field_art.gd")
const RADIUS := 27.0
var _atlas: Texture2D
var _angle := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_atlas = ART.texture(ART.ARCANA)


func point_toward(dir: Vector2) -> void:
	var angle := dir.angle() + PI * 0.5
	if not is_equal_approx(_angle, angle):
		_angle = angle
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, _angle)
	var point := PackedVector2Array([Vector2(0, -39), Vector2(22, -16), Vector2(-22, -16)])
	draw_colored_polygon(point, Color("46202a"))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -35), Vector2(17, -16), Vector2(-17, -16)]), Color("ffd375"))
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2.ZERO, RADIUS, Color("391d30"), true, -1, true)
	draw_circle(Vector2.ZERO, 24.0, Color("f6bb56"), false, 2.0, true)
	if _atlas != null:
		draw_texture_rect_region(_atlas, Rect2(-22,-22,44,44), ART.REGIONS[ART.PORTAL])
	else:
		draw_circle(Vector2.ZERO, 16.0, Color("f5392d"))
