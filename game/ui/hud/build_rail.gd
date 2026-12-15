## 안전 영역 아래까지 이어지는 금속 받침. 버튼과 별개로 그려 홈 바 위치에 영향을 주지 않는다.
extends Panel

var _base := 0.0
var _special := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func set_base(depth: float) -> void:
	_base = depth
	queue_redraw()


func special(enabled: bool) -> void:
	_special = enabled
	queue_redraw()


func _draw() -> void:
	var line := size.y - _base
	var top := 55.0
	var card := UiTheme.battle_texture("card")
	var fill := Color("171728") if _special else Color("122030")
	draw_rect(Rect2(0, top, size.x, size.y - top), fill)
	if card != null:
		draw_texture_rect_region(card, Rect2(0, top, size.x, size.y - top), Rect2(39, 23, 280, 104), Color("796797") if _special else Color("657d93"))
	for i: int in 13:
		draw_rect(Rect2(0, top - 13 + i, size.x, 1), Color(0.04, 0.022, 0.05, i * 0.041))
	var colors := ["231826","ffe2a0","c78039","65402c","331f20","c19255","1a1124"]
	for i: int in colors.size():
		draw_rect(Rect2(0, top + i, size.x, 1), Color(colors[i]))
	var mid := size.x * 0.5
	var y := line + 6.0
	for side: float in [-1.0, 1.0]:
		var p := Vector2(mid, y)
		draw_line(p, p + Vector2(mid*side,0), Color("080e19"), 4)
		draw_line(p, p + Vector2(mid*side,0), Color("99734a"), 1)
		for offset: float in [14.0, 22.0]:
			var start := Vector2(mid + offset*side, y)
			draw_line(start, start + Vector2(24.0 * side, -4), Color("ecc483"), 1.3, true)
			draw_line(start, start + Vector2(24.0 * side, 4), Color("946735"), 1.3, true)
	_diamond(Vector2(mid,y), Vector2(14,8), Color("462b27"))
	_diamond(Vector2(mid,y), Vector2(12,7), Color("e9ae50"))
	_diamond(Vector2(mid,y), Vector2(8,5), Color("4e185b") if _special else Color("0b484d"))
	_diamond(Vector2(mid,y-1), Vector2(6,3), Color("edb6ff") if _special else Color("77ffe1"))


func _diamond(p: Vector2, r: Vector2, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p - Vector2(r.x,0),p - Vector2(0,r.y),p + Vector2(r.x,0),p + Vector2(0,r.y)]), color)
