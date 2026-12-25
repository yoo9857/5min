## 안전 영역 아래까지 이어지는 금속 받침. 버튼과 별개로 그려 홈 바 위치에 영향을 주지 않는다.
## 가로 화면에서는 양끝에 망루를 세워 한 채의 성벽으로 맺는다 (build_castle.gd).
extends Panel

const Castle := preload("res://game/ui/hud/build_castle.gd")
var _base := 0.0
var _special := false
var _castle := false
## 받침이 그려지기 시작하는 곳 (망루가 있으면 그 허리 안쪽부터)
var _inset := 0.0
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func set_base(depth: float) -> void:
	_base = depth
	queue_redraw()


func castle(enabled: bool) -> void:
	_castle = enabled
	_inset = Castle.SHOULDER * 0.5 if enabled else 0.0
	queue_redraw()


func special(enabled: bool) -> void:
	_special = enabled
	queue_redraw()


func _draw() -> void:
	var line := size.y - _base
	var top := 55.0
	var stone := UiTheme.battle_texture("rampart")
	var fill := Color("171728") if _special else Color("122030")
	draw_rect(Rect2(_inset, top, size.x - _inset * 2.0, size.y - top), fill)
	if stone != null:
		draw_texture_rect_region(stone, Rect2(_inset, top, size.x - _inset * 2.0, line - top + 6.0), Rect2(91, 99, 538, 91), Color("604f84") if _special else Color("364b70"))
	_points.clear()
	_colors.clear()
	_indices.clear()
	_strip(top - 13, 13, Color(0.04, 0.022, 0.05, 0.0), Color(0.04, 0.022, 0.05, 0.5))
	_strip(top, 7, Color("231826"), Color("1a1124"))
	_strip(top + 1, 3, Color("ffe2a0"), Color("65402c"))
	_strip(top + 5, 1, Color("c19255"), Color("c19255"))
	var mid := size.x * 0.5
	var y := line + 6.0
	_strip(line - 7, 10, Color(0.02, 0.018, 0.06, 0.0), Color(0.02, 0.018, 0.06, 0.68))
	_strip(y - 4, 11, Color("090914"), Color("090914"))
	_strip(y - 3, 8, Color("563431"), Color("4a2a33"))
	_strip(y - 2, 5, Color("f6d089"), Color("82481d"))
	_strip(y + 1, 3, Color("301d27"), Color("563431"))
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector2(mid + side * 11.0, y)
		var a := shoulder + Vector2(0, -5)
		var b := shoulder + Vector2(side * 56, -5)
		var c := shoulder + Vector2(side * 33, 1)
		var d := shoulder + Vector2(side * 40, 2)
		var e := shoulder + Vector2(side * 6, 7)
		_quad(a, b, c, e, Color("eeaf57"), Color("5e3428"))
		_quad(a, b, b + Vector2(0,1), a + Vector2(0,1), Color("fff2c1"), Color("ffdc96"))
		_quad(shoulder, c, d, e, Color("35212b"), Color("945620"))
		_quad(d, e, e + Vector2(0,1), d + Vector2(0,1), Color("ebae5e"), Color("ffde93"))
		_diamond(shoulder + Vector2(side*11, 0), Vector2(5,3), Color("fff4bc"))
	_diamond(Vector2(mid,y+1), Vector2(20,11), Color("201624"))
	_diamond(Vector2(mid,y), Vector2(18,10), Color("e9ae50"))
	_diamond(Vector2(mid,y-1), Vector2(15,8), Color("fff4b5"))
	_diamond(Vector2(mid,y), Vector2(13,7), Color("40202c"))
	_diamond(Vector2(mid,y), Vector2(10,6), Color("7534a6") if _special else Color("0f908d"))
	_diamond(Vector2(mid,y-1), Vector2(8,4), Color("d996ff") if _special else Color("57f5ed"))
	_diamond(Vector2(mid-1,y-2), Vector2(4,2), Color("f5fffb"))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices, _points, _colors)
	if _castle:
		Castle.paint(self, Color("d3c9ec") if _special else Color.WHITE)


func _diamond(p: Vector2, r: Vector2, color: Color) -> void:
	_quad(p - Vector2(r.x,0), p - Vector2(0,r.y), p + Vector2(r.x,0), p + Vector2(0,r.y), color, color)


func _strip(y: float, h: float, a: Color, b: Color) -> void:
	_quad(Vector2(_inset,y), Vector2(size.x-_inset,y), Vector2(size.x-_inset,y+h), Vector2(_inset,y+h), a, b)


## 받침선, 양쪽 날개와 중앙 보석을 단일 그리기 명령으로 묶는다.
func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, top: Color, bottom: Color) -> void:
	var i := _points.size()
	_points.append_array(PackedVector2Array([a, b, c, d]))
	_colors.append_array(PackedColorArray([top, top, bottom, bottom]))
	_indices.append_array(PackedInt32Array([i, i+1, i+2, i, i+2, i+3]))
