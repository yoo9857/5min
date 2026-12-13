## 메뉴 아이콘. art/ui/icons/<kind>.png 가 있으면 그 그림, 없으면 코드로 그린 벡터 아이콘 (그림이 생기면 코드 수정 없이 바뀜).
## 돌아가는 아이콘: art/ui/icons/<kind>_spin/ (frame_NN.png + spin.json, tools/art/gen_spin.py)이 있으면 그 프레임을 돌린다 (지금 coin).
##   create(kind, 크기, 색, spin = false) 로 멈춘 그림만 쓸 수도 있다. 화면에 안 보일 때는 돌리지 않는다.
## kind: character · tower · battle · weapon · gacha · coin · gem · 전투 HUD 의 코드 그림뿐인 것: pause · play · retry · home · sound · vibrate · rune(마법진 문양) · stats(전투 정보)
class_name IconView
extends Control

const ICON_DIR := "res://art/ui/icons/%s.png"
const SPIN_DIR := "res://art/ui/icons/%s_spin/"
const SPIN_META := "spin.json"
const LINE := 0.075

var kind := ""
var tint := Color.WHITE
var _texture: Texture2D
var _frames: Array[Texture2D] = []
var _fps := 12.0
var _clock := 0.0


static func create(p_kind: String, size_px: float, p_tint: Color = Color.WHITE, spin: bool = true) -> IconView:
	var v := IconView.new()
	v.kind = p_kind
	v.tint = p_tint
	v.custom_minimum_size = Vector2(size_px, size_px)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := ICON_DIR % p_kind
	if ResourceLoader.exists(path):
		v._texture = load(path) as Texture2D
	if spin:
		v._load_spin()
	v.set_process(not v._frames.is_empty())
	return v


## 돌아가는 프레임을 읽는다 (없으면 멈춘 그림 그대로)
func _load_spin() -> void:
	var dir := SPIN_DIR % kind
	var meta_path := dir + SPIN_META
	if not FileAccess.file_exists(meta_path):
		return
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if not (meta is Dictionary):
		return
	_fps = maxf(1.0, float((meta as Dictionary).get("fps", 12)))
	for i: int in int((meta as Dictionary).get("frames", 0)):
		var frame_path := "%sframe_%02d.png" % [dir, i]
		if ResourceLoader.exists(frame_path):
			_frames.append(load(frame_path) as Texture2D)


func spin_frames() -> int:
	return _frames.size()


func _process(delta: float) -> void:
	if _frames.is_empty() or not is_visible_in_tree():
		return
	var before := int(_clock * _fps)
	_clock = fmod(_clock + delta, _frames.size() / _fps)
	if int(_clock * _fps) != before:
		queue_redraw()


func set_tint(c: Color) -> void:
	tint = c
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) * 0.5
	if not _frames.is_empty():
		draw_texture_rect(_frames[int(_clock * _fps) % _frames.size()], Rect2(o, Vector2(s, s)), false)
		return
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
		"pause":
			draw_rect(Rect2(p.call(0.24, 0.18), Vector2(0.18, 0.64) * s), tint)
			draw_rect(Rect2(p.call(0.58, 0.18), Vector2(0.18, 0.64) * s), tint)
		"play":
			draw_colored_polygon(PackedVector2Array([p.call(0.28, 0.16), p.call(0.82, 0.5), p.call(0.28, 0.84)]), tint)
		"retry":
			draw_arc(p.call(0.5, 0.52), s * 0.3, -PI * 0.35, PI * 1.35, 24, tint, w * 1.6, true)
			draw_colored_polygon(PackedVector2Array([p.call(0.52, 0.04), p.call(0.8, 0.22), p.call(0.5, 0.4)]), tint)
		"home":
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.1), p.call(0.92, 0.5), p.call(0.08, 0.5)]), tint)
			draw_rect(Rect2(p.call(0.22, 0.5), Vector2(0.56, 0.38) * s), tint)
			draw_rect(Rect2(p.call(0.43, 0.62), Vector2(0.14, 0.26) * s), Color(0, 0, 0, 0.45))
		"sound":
			draw_colored_polygon(PackedVector2Array([p.call(0.1, 0.38), p.call(0.28, 0.38), p.call(0.5, 0.18), p.call(0.5, 0.82), p.call(0.28, 0.62), p.call(0.1, 0.62)]), tint)
			draw_arc(p.call(0.5, 0.5), s * 0.2, -PI * 0.28, PI * 0.28, 12, tint, w, true)
			draw_arc(p.call(0.5, 0.5), s * 0.36, -PI * 0.28, PI * 0.28, 16, tint, w, true)
		"vibrate":
			draw_rect(Rect2(p.call(0.34, 0.12), Vector2(0.32, 0.76) * s), tint, false, w * 1.4)
			draw_line(p.call(0.44, 0.76), p.call(0.56, 0.76), tint, w, true)
			draw_line(p.call(0.2, 0.3), p.call(0.2, 0.7), tint, w, true)
			draw_line(p.call(0.8, 0.3), p.call(0.8, 0.7), tint, w, true)
			draw_line(p.call(0.08, 0.4), p.call(0.08, 0.6), tint, w, true)
			draw_line(p.call(0.92, 0.4), p.call(0.92, 0.6), tint, w, true)
		"rune":
			draw_circle(p.call(0.5, 0.5), s * 0.5, Color(0.05, 0.04, 0.1, 0.9))
			draw_arc(p.call(0.5, 0.5), s * 0.42, 0.0, TAU, 32, tint, w, true)
			draw_arc(p.call(0.5, 0.5), s * 0.27, 0.0, TAU, 24, Color(tint, 0.7), w * 0.7, true)
			for i: int in 3:
				var a0 := TAU * i / 3.0 - PI * 0.5
				var a1 := a0 + TAU / 3.0
				draw_line(p.call(0.5, 0.5) + Vector2(cos(a0), sin(a0)) * s * 0.42, p.call(0.5, 0.5) + Vector2(cos(a1), sin(a1)) * s * 0.42, Color(tint, 0.85), w * 0.7, true)
			draw_circle(p.call(0.5, 0.5), s * 0.09, tint.lightened(0.4))
		"stats":
			draw_rect(Rect2(p.call(0.16, 0.56), Vector2(0.16, 0.28) * s), tint)
			draw_rect(Rect2(p.call(0.42, 0.36), Vector2(0.16, 0.48) * s), tint)
			draw_rect(Rect2(p.call(0.68, 0.16), Vector2(0.16, 0.68) * s), tint)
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
