## 미니맵: 맵 전체(도로망·강·연못·숲·언덕·관문·지은 타워)를 축소해 그리고, 용사(파랑)·몬스터(빨강)·지금 보이는 화면(흰 테두리)을 겹친다.
## 테두리는 전투 HUD 세트의 안이 뚫린 틀 그림(map_frame)이 있으면 그것, 없으면 코드로 그린 두 줄.
## 맵 배치는 setup 때 한 번 받고, 움직이는 것은 그룹("players", "monsters")에서 REFRESH_SEC 마다 읽는다.
class_name Minimap
extends Control

const REFRESH_SEC := 0.15
const VIEW_HALF := Vector2(12, 16)
const BG := Color(0.2, 0.42, 0.22, 0.85)
const FRAME := Color(0.05, 0.04, 0.1, 0.95)
const FRAME_LINE := Color(0.62, 0.42, 0.08)
const FRAME_WIDTH := 5.0
const FRAME_OUTSET := 10.0
const ROAD := Color(0.9, 0.78, 0.55)
const WATER := Color(0.35, 0.65, 0.95)
const FOREST := Color(0.1, 0.3, 0.12, 0.9)
const HILL := Color(0.75, 0.75, 0.45, 0.8)
const GATE := Color(1.0, 0.3, 0.25)
const SITE := Color(1.0, 0.9, 0.4)
const PLAYER := Color(0.4, 0.8, 1.0)
const MONSTER := Color(1.0, 0.25, 0.2)
const PLAZA := Color(0.8, 0.85, 1.0)

var _layout: MapLayout
var _half := Vector2.ONE
var _t := 0.0
var _cam_back := 13.0
var _frame: StyleBox
var _marked: Dictionary = {}
var _pulse := 0.0


## cam_back: 카메라가 보는 지점보다 얼마나 남쪽(+z)에 있는지 (화면 테두리 위치 계산용)
func setup(layout: MapLayout, cam_back: float) -> void:
	_layout = layout
	_cam_back = cam_back
	_half = MapView.extent_of(layout)
	_frame = UiTheme.battle_skin("map_frame", null)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func extent() -> Vector2:
	return _half


func mark_gate(id: String, enabled: bool) -> void:
	if enabled and _layout.gates.has(id):
		_marked[id] = true
	else:
		_marked.erase(id)
	queue_redraw()


func _process(delta: float) -> void:
	if not _marked.is_empty() and not get_tree().paused:
		_pulse = fmod(_pulse + delta * 1.35, 1.0)
		queue_redraw()
	_t -= delta
	if _t <= 0.0:
		_t = REFRESH_SEC
		queue_redraw()


func _to_px(p: Vector2) -> Vector2:
	return (p + _half) / (_half * 2.0) * size


func _scale() -> float:
	return size.x / (_half.x * 2.0)


func _draw() -> void:
	if _layout == null:
		return
	var k := _scale()
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	for c: Vector4 in _layout.circles("hills"):
		draw_circle(_to_px(Vector2(c.x, c.y)), c.z * k, HILL)
	for c: Vector4 in _layout.circles("forests"):
		draw_circle(_to_px(Vector2(c.x, c.y)), c.z * k, FOREST)
	_polyline(_layout.river_path(), WATER, maxf(2.0, _layout.river_width() * k))
	for c: Vector4 in _layout.circles("ponds"):
		draw_circle(_to_px(Vector2(c.x, c.y)), c.z * k, WATER)
	for path: PackedVector2Array in _layout.road_polylines():
		_polyline(path, ROAD, maxf(1.5, _layout.road_width * k * 0.8))
	var center := _to_px(_layout.nodes[_layout.core_node])
	var radius := clampf(3.6 * k, 4.0, 9.0)
	draw_circle(center, radius, FRAME, true, -1, true)
	draw_circle(center, radius - 1.0, Color("f8c55c"), true, -1, true)
	draw_colored_polygon(PackedVector2Array([center + Vector2.UP * radius, center + Vector2.RIGHT * radius * 0.66,
			center + Vector2.DOWN * radius, center + Vector2.LEFT * radius * 0.66]), PLAZA)
	for t: Node3D in get_tree().get_nodes_in_group("towers"):
		draw_rect(Rect2(_to_px(Vector2(t.global_position.x, t.global_position.z)) - Vector2(2.5, 2.5), Vector2(5, 5)), SITE)
	for id: String in _layout.gates:
		draw_circle(_to_px(_layout.gate_position(id)), 4.0, GATE)
	for m: Node3D in get_tree().get_nodes_in_group("monsters"):
		draw_rect(Rect2(_to_px(Vector2(m.global_position.x, m.global_position.z)) - Vector2(1.5, 1.5), Vector2(3, 3)), MONSTER)
	for p: Node3D in get_tree().get_nodes_in_group("players"):
		draw_circle(_to_px(Vector2(p.global_position.x, p.global_position.z)), 4.0, PLAYER)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var focus := Vector2(cam.global_position.x, cam.global_position.z - _cam_back)
		draw_rect(Rect2(_to_px(focus - VIEW_HALF), VIEW_HALF * 2.0 * k), Color.WHITE, false, 1.5)
	if _frame != null:
		draw_style_box(_frame, Rect2(Vector2.ZERO, size).grow(FRAME_OUTSET))
	else:
		draw_rect(Rect2(Vector2.ZERO, size).grow(FRAME_WIDTH * 0.5), FRAME, false, FRAME_WIDTH)
		draw_rect(Rect2(Vector2.ZERO, size).grow(FRAME_WIDTH), FRAME_LINE, false, 2.0)
	for id: String in _marked:
		var at := _to_px(_layout.gate_position(id))
		var r := clampf(size.x * 0.045, 6.0, 10.0)
		draw_circle(at, r + 2.0, FRAME, true, -1, true)
		draw_circle(at, r, GATE, true, -1, true)
		draw_circle(at, r * 0.55, Color("fff2a0"), true, -1, true)
		draw_circle(at, r * (1.0 + 1.2 * _pulse), Color(1.0, 0.78, 0.22, 1.0 - _pulse), false, 3.0, true)


func _polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var px := PackedVector2Array()
	for p: Vector2 in pts:
		px.append(_to_px(p))
	draw_polyline(px, color, width, true)
