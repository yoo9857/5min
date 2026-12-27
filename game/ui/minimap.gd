## 미니맵: 전장마다 손으로 그린 작은 지도(art/ui/minimap, tools/art/gen_minimap.py) 위에 타워 · 관문 · 마물 · 용사 · 지금 보이는 화면을 겹친다.
## 그림의 길은 실제 길과 같은 자리다 (밑그림이 실제 전장을 찍은 것). 길이 바뀌는 보스 모드의 분지와 그림이 없는 전장은 배치에서 바로 그린다.
## 테두리는 머리줄과 같은 천 판이다 (hud_plate.gd 의 frame).
## 맵 배치는 setup 때 한 번 받고, 움직이는 것은 그룹("players", "monsters")에서 REFRESH_SEC 마다 읽는다.
## 네 겹으로 그린다 (아래에서 위로, 그리는 순서는 한 겹이던 때와 같다): 이 노드 = 바닥 지도(크기가 바뀔 때만) · _live = 타워 · 관문 · 몬스터 · 용사 · 화면 테두리(REFRESH_SEC 마다)
## · _top = 틀 + 경고 중인 관문 표시(표시가 바뀔 때만) · _pulse = 퍼지는 고리(경고가 있을 때만 매 프레임).
## 한 겹이던 때는 관문 경고가 뜨는 동안 지도 전체(길 · 강 곡선)를 매 프레임 다시 그려 프레임이 3배(2 → 6ms) 무거웠다.
## 둥근 도형은 다시 그릴 때마다 다시 쪼개므로 매 프레임 그리는 겹에는 바뀌는 고리만 둔다 (docs/PERFORMANCE.md).
class_name Minimap
extends Control

const REFRESH_SEC := 0.15
const VIEW_HALF := Vector2(12, 16)
const BG := Color(0.2, 0.42, 0.22, 0.85)
const FRAME := Color(0.05, 0.04, 0.1, 0.95)
const PICTURES := "res://art/ui/minimap/%s.jpg"
const BAKED := "res://art/ui/minimap/baked.json"
const GLOW := preload("res://art/gacha/spark_dot.png")
## 하얀 동그라미와 마름모 한 장. 표식마다 도형으로 그리면 마물 200마리가 그리기 호출 400번이 되지만, 같은 그림에서 떼면 모두 한 번에 나간다
const MARKS := preload("res://art/ui/minimap/marks.svg")
const DISC := Rect2(0, 0, 64, 64)
const GEM := Rect2(64, 0, 64, 64)
## 칸의 절반 ÷ 그 안에 그린 표식의 반지름
const CELL_REACH := 32.0 / 28.0
## 테가 지도 둘레로 나오는 폭 · 이보다 넓으면 펼친 지도
const RIM := 6.0
const BIG := 200.0
const ROAD := Color(0.9, 0.78, 0.55)
const WATER := Color(0.35, 0.65, 0.95)
const FOREST := Color(0.1, 0.3, 0.12, 0.9)
const HILL := Color(0.75, 0.75, 0.45, 0.8)
const GATE := Color(1.0, 0.3, 0.25)
## 긴 밤의 전장: 바탕 · 물 · 언덕 · 숲 · 큰길 · 샛길
const NIGHT := [Color("2d2530f6"), Color("7379a6"), Color("6b5550be"), Color("191420d0"), Color("e0b896"), Color("a98b78")]
const SITE := Color(1.0, 0.9, 0.4)
const PLAYER := Color(0.4, 0.8, 1.0)
const MONSTER := Color(1.0, 0.25, 0.2)
const PLAZA := Color(0.8, 0.85, 1.0)

var _layout: MapLayout
var _half := Vector2.ONE
var _t := 0.0
var _cam_back := 13.0
var _picture: Texture2D
var _marked: Dictionary = {}
var _hues: Dictionary[String, Color] = {}
var _pulse := 0.0
var _live := Control.new()
var _top := Control.new()
var _pulse_layer := Control.new()
var raid: RaidTimeline
var _boss_id := ""
var _shown_phase := 0


## 바탕을 구워 둔 전장들 (tools/art/bake_minimaps.gd). 보스 모드의 분지는 길이 바뀌므로 그 자리에서 그린다
static func painted_maps() -> Array[String]:
	var out: Array[String] = GameDB.stage_ids().duplicate()
	out.append("long_night")
	return out


## 구운 뒤에 전장이 바뀌었는지 알아보는 표 (배치 파일의 지문)
static func fingerprint(id: String) -> String:
	return FileAccess.get_file_as_string("res://data/config/maps/%s.json" % id).replace("\r", "").md5_text()


## cam_back: 카메라가 보는 지점보다 얼마나 남쪽(+z)에 있는지 (화면 테두리 위치 계산용)
func setup(layout: MapLayout, cam_back: float) -> void:
	_layout = layout
	_cam_back = cam_back
	_half = MapView.extent_of(layout)
	if layout.road_phase > 0:
		_half = layout.half_size + Vector2(3.5, 5.0)
	var path := PICTURES % layout.map_id
	_picture = load(path) as Texture2D if layout.road_phase == 0 and ResourceLoader.exists(path) else null
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer: Control in [_live, _top, _pulse_layer]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_live.draw.connect(_draw_live)
	_top.draw.connect(_draw_top)
	_pulse_layer.draw.connect(_draw_pulse)
	resized.connect(_redraw_all)
	_redraw_all()


func extent() -> Vector2:
	return _half


## 이 관문의 표시를 다른 빛깔로 (시공의 틈 = 그 시대의 빛)
func tint_gate(id: String, hue: Color) -> void:
	_hues[id] = hue


func field() -> MapLayout:
	return _layout


## 이 마물을 크게 찍는다 (싸우고 있는 보스)
func mark_boss(id: String) -> void:
	_boss_id = id


func mark_gate(id: String, enabled: bool) -> void:
	if enabled and _layout.gates.has(id):
		_marked[id] = true
	else:
		_marked.erase(id)
	_top.queue_redraw()
	_pulse_layer.queue_redraw()


func _redraw_all() -> void:
	queue_redraw()
	_live.queue_redraw()
	_top.queue_redraw()
	_pulse_layer.queue_redraw()


func _process(delta: float) -> void:
	if _layout != null and _layout.road_phase != _shown_phase:
		_shown_phase = _layout.road_phase
		queue_redraw()
	if not _marked.is_empty() and not get_tree().paused:
		_pulse = fmod(_pulse + delta * 1.35, 1.0)
		_pulse_layer.queue_redraw()
	_t -= delta
	if _t <= 0.0:
		_t = REFRESH_SEC
		_live.queue_redraw()


func _to_px(p: Vector2) -> Vector2:
	return (p + _half) / (_half * 2.0) * size


func _scale() -> float:
	return size.x / (_half.x * 2.0)


## 바닥 지도: 풀밭 · 언덕 · 숲 · 강 · 연못 · 길 · 마법진 (움직이지 않는다)
func _draw() -> void:
	if _layout == null:
		return
	if _picture != null:
		draw_texture_rect(_picture, Rect2(Vector2.ZERO, size), false)
		return
	var k := _scale()
	var hollow := _layout.road_phase > 0
	var snow := _layout.snowbound()
	var night := _layout.dial_radius != Vector2.ZERO
	var paper := Color("4b7296f9") if snow else NIGHT[0] if night else BG
	var stream := Color("7ae4fb") if snow else NIGHT[1] if night else WATER
	draw_rect(Rect2(Vector2.ZERO, size), Color("241b2bf9") if hollow else paper)
	for c: Vector4 in _layout.circles("hills"):
		if hollow:
			continue
		draw_circle(_to_px(Vector2(c.x, c.y)), c.z * k, Color("a8c9e1be") if snow else NIGHT[2] if night else HILL)
	for c: Vector4 in _layout.circles("forests"):
		if hollow:
			continue
		draw_circle(_to_px(Vector2(c.x, c.y)), c.z * k, Color("224965be") if snow else NIGHT[3] if night else FOREST)
	if hollow:
		_caldera(k)
	else:
		_polyline(_layout.river_path(), stream, maxf(2.0, _layout.river_width() * k))
		for c: Vector4 in _layout.circles("ponds"):
			draw_circle(_to_px(Vector2(c.x, c.y)), c.z * k, stream)
	for edge: Dictionary in _layout.edges:
		var tone := ROAD if _layout.road_open(edge) else Color("44536a")
		var width := maxf(1.5, _layout.road_width * k * (0.52 if hollow else 0.8))
		if hollow:
			_polyline(edge.points, Color("1c111f"), width+2.0)
		elif snow:
			_polyline(edge.points, Color("16314f"), width+1.9)
			tone = Color("ffe2a1") if edge.main else Color("dce3f6")
		elif night:
			tone = NIGHT[4] if edge.main else NIGHT[5]
		_polyline(edge.points, tone, width)
	if snow:
		for b: Dictionary in _layout.bridges():
			var at := _to_px(b.center)
			var half := Vector2(b.dir) * 3.2
			draw_line(at-half,at+half,Color("412a28"),5.3,true)
			draw_line(at-half,at+half,Color("f6a443"),3.2,true)
	var center := _to_px(_layout.nodes[_layout.core_node])
	var radius := clampf(3.6 * k, 4.0, 9.0)
	draw_circle(center, radius, FRAME, true, -1, true)
	draw_circle(center, radius - 1.0, Color("f8c55c"), true, -1, true)
	draw_colored_polygon(PackedVector2Array([center + Vector2.UP * radius, center + Vector2.RIGHT * radius * 0.66,
			center + Vector2.DOWN * radius, center + Vector2.LEFT * radius * 0.66]), PLAZA)


## 전투 중에는 단계나 지도 크기가 바뀔 때만 화산 분지와 활성 경로를 다시 그린다.
func _caldera(k: float) -> void:
	var width := _layout.river_width()*k
	var river := _layout.river_path()
	var rock := Color("4d3040")
	var crust := Color("932c20")
	var molten := Color("ee7732")
	_polyline(river, rock, width*1.36)
	_polyline(river, crust, width)
	_polyline(river, molten, width*0.42)
	for c: Vector4 in _layout.circles("ponds"):
		var pos := _to_px(Vector2(c.x, c.y))
		draw_circle(pos,c.z*k*1.13,rock,true,-1,true)
		draw_circle(pos,c.z*k,crust,true,-1,true)
		draw_circle(pos,c.z*k*0.77,molten,false,maxf(1.0,k*0.39),true)
	var hub := _to_px(Vector2(0.0,-1.72))
	draw_circle(hub,7.89*k,Color("373040"),true,-1,true)
	for r: float in [5.52,7.89]:
		draw_circle(hub,r*k,Color("936342"),false,maxf(1.0,k*0.15),true)
	for id: String in _layout.gates:
		draw_circle(_to_px(_layout.gate_position(id)), maxf(6.0,k*0.85),FRAME,true,-1,true)


## 움직이는 것: 지은 타워 · 관문 · 몬스터 · 용사 · 지금 보이는 화면
func _draw_live() -> void:
	if _layout == null:
		return
	var big := size.x > BIG
	for t: Node3D in get_tree().get_nodes_in_group("towers"):
		_tower(_to_px(Vector2(t.global_position.x, t.global_position.z)), 5.5 if big else 3.6)
	for id: String in _layout.gates:
		if _layout.outer(id):
			_dot(_live, _to_px(_layout.gate_position(id)), 6.0 if big else 3.6, GATE)
	for m: Monster in Foes.all(get_tree()):
		var at := _to_px(Vector2(m.global_position.x, m.global_position.z))
		var r := (3.4 if big else 2.2) * (1.9 if m.monster_id == _boss_id else 1.0)
		_mark(_live, DISC, at, r + 1.2, FRAME)
		_mark(_live, DISC, at, r, MONSTER)
	if raid != null:
		for i: int in 2:
			var p := _to_px(raid.pads[i])
			var tone := Color("86f4ff") if i == 0 else Color("ffdd76")
			if i in raid.locked and raid.time < float(raid.cfg.echo_sec):
				tone = GATE
			elif raid.target() != i:
				tone = tone.darkened(0.35)
			_live.draw_circle(p, 11 if big else 4, FRAME)
			_live.draw_circle(p, 9 if big else 3, tone)
			if big and raid.phase == 3 and raid.time < float(raid.cfg.lock_sec):
				_live.draw_string(ThemeDB.fallback_font, p + Vector2(-10, 6), "1" if i == raid.first else "2", HORIZONTAL_ALIGNMENT_CENTER, 20, 16, FRAME)
	for p: Node3D in get_tree().get_nodes_in_group("players"):
		_hero(_to_px(Vector2(p.global_position.x, p.global_position.z)), 1.5 if big else 1.0)
	var cam := get_viewport().get_camera_3d()
	if raid != null:
		var boss := _to_px(Vector2(raid.cfg.boss_at[0], raid.cfg.boss_at[1]))
		var r := 8.0 if size.x > 200 else 4.5
		var diamond := PackedVector2Array([boss + Vector2.UP * r, boss + Vector2.RIGHT * r, boss + Vector2.DOWN * r, boss + Vector2.LEFT * r])
		_live.draw_colored_polygon(diamond, Color("ffd973") if raid.open() else GATE)
	elif cam != null:
		var focus := Vector2(cam.global_position.x, cam.global_position.z - _cam_back)
		_view_marks(Rect2(_to_px(focus - VIEW_HALF), VIEW_HALF * 2.0 * _scale()).intersection(Rect2(Vector2.ZERO, size).grow(-3.0)))


func _mark(on: Control, cell: Rect2, at: Vector2, r: float, tone: Color) -> void:
	var half := Vector2.ONE * r * CELL_REACH
	on.draw_texture_rect_region(MARKS, Rect2(at - half, half * 2.0), cell, tone)


## 테두리와 반짝임이 있는 구슬
func _dot(on: Control, at: Vector2, r: float, tone: Color) -> void:
	_mark(on, DISC, at, r + 1.4, FRAME)
	_mark(on, DISC, at, r, tone)
	_mark(on, DISC, at - Vector2.ONE * r * 0.28, r * 0.34, Color(1.0, 1.0, 1.0, 0.75))


## 지은 타워: 금빛 마름모
func _tower(at: Vector2, r: float) -> void:
	for step: Array in [[r + 1.6, FRAME], [r, SITE], [r * 0.45, Color("fffbe0")]]:
		_mark(_live, GEM, at, float(step[0]), step[1])


## 용사: 숨은 곳에서도 눈에 띄게 푸른 빛을 두른 구슬
func _hero(at: Vector2, k: float) -> void:
	_live.draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * 14.0 * k, Vector2.ONE * 28.0 * k), false, Color(PLAYER, 0.9))
	_mark(_live, DISC, at, 5.6 * k, Color("fff3d2"))
	_dot(_live, at, 3.6 * k, Color("2f8fff"))


## 지금 보이는 화면: 네 모서리만 (지도를 덮지 않게)
func _view_marks(r: Rect2) -> void:
	if not r.has_area():
		return
	var arm := minf(r.size.x, r.size.y) * 0.24
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var at := r.position + r.size * corner
		var into := Vector2.ONE - corner * 2.0
		var line := PackedVector2Array([at + Vector2(into.x * arm, 0.0), at, at + Vector2(0.0, into.y * arm)])
		_live.draw_polyline(line, Color(0.05, 0.04, 0.1, 0.75), 4.0, true)
		_live.draw_polyline(line, Color("fff3d2"), 2.0, true)


## 틀 + 경고 중인 관문 표시 (표시가 바뀔 때만 다시 그린다)
func _draw_top() -> void:
	if _layout == null:
		return
	HudPlate.paint(_top, "frame", Rect2(Vector2.ZERO, size).grow(RIM), 0.85)
	var r := _mark_radius()
	for id: String in _marked:
		var at := _to_px(_layout.gate_position(id))
		_mark(_top, DISC, at, r + 2.0, FRAME)
		_mark(_top, DISC, at, r, _hues.get(id, GATE))
		_mark(_top, DISC, at, r * 0.55, Color("fff2a0"))


## 경고 중인 관문에서 퍼지며 흐려지는 고리 (경고가 있는 동안 매 프레임)
func _draw_pulse() -> void:
	if _layout == null:
		return
	var r := _mark_radius()
	for id: String in _marked:
		_pulse_layer.draw_circle(_to_px(_layout.gate_position(id)), r * (1.0 + 1.2 * _pulse), Color(_hues.get(id, Color(1.0, 0.78, 0.22)), 1.0 - _pulse), false, 3.0, true)


func _mark_radius() -> float:
	return clampf(size.x * 0.045, 6.0, 10.0)


func _polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var px := PackedVector2Array()
	for p: Vector2 in pts:
		px.append(_to_px(p.clamp(-_half, _half)))
	draw_polyline(px, color, width, true)
