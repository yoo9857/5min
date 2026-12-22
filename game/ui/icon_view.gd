## 메뉴 아이콘. art/ui/icons/<kind>.png 가 있으면 그 그림, 없으면 코드로 그린 벡터 아이콘 (그림이 생기면 코드 수정 없이 바뀜).
## 돌아가는 아이콘: art/ui/icons/<kind>_spin/ (frame_NN.png + spin.json, tools/art/gen_spin.py)이 있으면 그 프레임을 돌린다 (지금 coin).
##   create(kind, 크기, 색, spin = false) 로 멈춘 그림만 쓸 수도 있다. 화면에 안 보일 때는 돌리지 않는다.
## kind: character · tower · battle · weapon · gacha · coin · gem · 전투 HUD 의 코드 그림뿐인 것: pause · play · retry · home · sound · vibrate · rune(마법진 문양) · stats(전투 정보) · speed(전투 속도, 두 겹 화살)
class_name IconView
extends Control

const ICON_DIR := "res://art/ui/icons/%s.png"
const SPIN_DIR := "res://art/ui/icons/%s_spin/"
const SPIN_META := "spin.json"
const LINE := 0.075

## 종류 → { texture, fps, frames }. 처음 만들 때 한 번 읽어 붙들어 둔다: 매번 읽으면 spin.json 과 프레임 그림을 디스크에서 다시 풀어
## 돌아가는 금화 하나에 40~80ms 였다 (재화 칸 · 상점 · 보상 · 전투 골드 칩, docs/PERFORMANCE.md). 그림을 바꾸면 clear_cache
static var _kinds: Dictionary = {}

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
	var art := _art(p_kind)
	v._texture = art["texture"]
	if spin:
		v._fps = art["fps"]
		v._frames.assign(art["frames"])
	v.set_process(not v._frames.is_empty())
	return v


## 개발 중 아이콘 그림이 바뀌었을 때 (Boot._on_dev_reload)
static func clear_cache() -> void:
	_kinds.clear()


## 그림과 돌아가는 프레임 (없으면 멈춘 그림 그대로, 그림도 없으면 코드로 그린다)
static func _art(p_kind: String) -> Dictionary:
	if _kinds.has(p_kind):
		return _kinds[p_kind]
	var path := ICON_DIR % p_kind
	var art := { "texture": load(path) as Texture2D if ResourceLoader.exists(path) else null, "fps": 12.0, "frames": [] }
	var dir := SPIN_DIR % p_kind
	var meta_path := dir + SPIN_META
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path)) if FileAccess.file_exists(meta_path) else null
	if meta is Dictionary:
		art["fps"] = maxf(1.0, float((meta as Dictionary).get("fps", 12)))
		for i: int in int((meta as Dictionary).get("frames", 0)):
			var frame_path := "%sframe_%02d.png" % [dir, i]
			if ResourceLoader.exists(frame_path):
				(art["frames"] as Array).append(load(frame_path) as Texture2D)
	_kinds[p_kind] = art
	return art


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
		"attendance":
			draw_rect(Rect2(p.call(0.16, 0.22), Vector2(0.68, 0.62) * s), tint)
			draw_rect(Rect2(p.call(0.16, 0.22), Vector2(0.68, 0.16) * s), tint.darkened(0.35))
			draw_line(p.call(0.32, 0.12), p.call(0.32, 0.3), tint.darkened(0.35), w * 1.4, true)
			draw_line(p.call(0.68, 0.12), p.call(0.68, 0.3), tint.darkened(0.35), w * 1.4, true)
			draw_polyline(PackedVector2Array([p.call(0.33, 0.6), p.call(0.46, 0.72), p.call(0.7, 0.48)]), Color(0.15, 0.5, 0.2), w * 1.5, true)
		"invite":
			draw_circle(p.call(0.38, 0.34), s * 0.14, tint)
			draw_colored_polygon(PackedVector2Array([p.call(0.14, 0.82), p.call(0.2, 0.56), p.call(0.56, 0.56), p.call(0.62, 0.82)]), tint)
			draw_line(p.call(0.78, 0.36), p.call(0.78, 0.64), tint, w * 1.6, true)
			draw_line(p.call(0.64, 0.5), p.call(0.92, 0.5), tint, w * 1.6, true)
		"account":
			draw_circle(p.call(0.4, 0.3), s * 0.15, tint)
			draw_colored_polygon(PackedVector2Array([p.call(0.12, 0.84), p.call(0.18, 0.56), p.call(0.62, 0.56), p.call(0.68, 0.84)]), tint)
			draw_arc(p.call(0.78, 0.5), s * 0.09, 0.0, TAU, 16, tint.darkened(0.25), w * 1.4, true)
			draw_line(p.call(0.78, 0.59), p.call(0.78, 0.88), tint.darkened(0.25), w * 1.4, true)
			draw_line(p.call(0.78, 0.8), p.call(0.88, 0.8), tint.darkened(0.25), w * 1.4, true)
		"event", "gift":
			draw_rect(Rect2(p.call(0.18, 0.42), Vector2(0.64, 0.44) * s), tint)
			draw_rect(Rect2(p.call(0.12, 0.3), Vector2(0.76, 0.14) * s), tint.darkened(0.15))
			draw_rect(Rect2(p.call(0.45, 0.3), Vector2(0.1, 0.56) * s), Color(0.85, 0.2, 0.25))
			draw_arc(p.call(0.4, 0.24), s * 0.08, 0.0, TAU, 12, Color(0.85, 0.2, 0.25), w, true)
			draw_arc(p.call(0.6, 0.24), s * 0.08, 0.0, TAU, 12, Color(0.85, 0.2, 0.25), w, true)
		"daily":
			draw_arc(p.call(0.5, 0.52), s * 0.34, 0.0, TAU, 28, tint, w * 1.4, true)
			draw_line(p.call(0.5, 0.52), p.call(0.5, 0.3), tint, w * 1.4, true)
			draw_line(p.call(0.5, 0.52), p.call(0.66, 0.6), tint, w * 1.4, true)
			draw_colored_polygon(PackedVector2Array([p.call(0.42, 0.06), p.call(0.58, 0.06), p.call(0.5, 0.16)]), tint)
		"endless":
			draw_arc(p.call(0.32, 0.5), s * 0.17, 0.0, TAU, 24, tint, w * 1.6, true)
			draw_arc(p.call(0.68, 0.5), s * 0.17, 0.0, TAU, 24, tint, w * 1.6, true)
		"mail":
			draw_rect(Rect2(p.call(0.12, 0.26), Vector2(0.76, 0.5) * s), tint)
			draw_polyline(PackedVector2Array([p.call(0.12, 0.26), p.call(0.5, 0.56), p.call(0.88, 0.26)]), tint.darkened(0.45), w * 1.2, true)
		"check":
			draw_circle(p.call(0.5, 0.5), s * 0.46, Color(0.05, 0.2, 0.08, 0.85))
			draw_circle(p.call(0.5, 0.5), s * 0.4, tint)
			draw_polyline(PackedVector2Array([p.call(0.28, 0.52), p.call(0.44, 0.68), p.call(0.74, 0.34)]), Color.WHITE, w * 2.2, true)
		"vip":
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.2), p.call(0.82, 0.34), p.call(0.76, 0.72), p.call(0.5, 0.92), p.call(0.24, 0.72), p.call(0.18, 0.34)]), tint)
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.3), p.call(0.72, 0.4), p.call(0.68, 0.68), p.call(0.5, 0.82), p.call(0.32, 0.68), p.call(0.28, 0.4)]), Color(0.12, 0.08, 0.1))
			var star := PackedVector2Array()
			for i: int in 10:
				var r := 0.17 if i % 2 == 0 else 0.07
				var ang := -PI * 0.5 + i * PI / 5.0
				star.append(p.call(0.5 + cos(ang) * r, 0.56 + sin(ang) * r))
			draw_colored_polygon(star, tint)
			draw_colored_polygon(PackedVector2Array([p.call(0.3, 0.2), p.call(0.38, 0.04), p.call(0.5, 0.16), p.call(0.62, 0.04), p.call(0.7, 0.2)]), tint.lightened(0.2))
			draw_line(p.call(0.06, 0.42), p.call(0.18, 0.5), tint, w * 1.6, true)
			draw_line(p.call(0.94, 0.42), p.call(0.82, 0.5), tint, w * 1.6, true)
		"chest":
			draw_rect(Rect2(p.call(0.12, 0.44), Vector2(0.76, 0.42) * s), tint.darkened(0.25))
			draw_colored_polygon(PackedVector2Array([p.call(0.12, 0.44), p.call(0.2, 0.22), p.call(0.8, 0.22), p.call(0.88, 0.44)]), tint)
			draw_rect(Rect2(p.call(0.12, 0.42), Vector2(0.76, 0.08) * s), tint.lightened(0.25))
			draw_rect(Rect2(p.call(0.43, 0.44), Vector2(0.14, 0.18) * s), Color(1.0, 0.85, 0.3))
			for i: int in 3:
				draw_circle(p.call(0.3 + i * 0.2, 0.14 - (0.04 if i == 1 else 0.0)), s * 0.035, Color(1, 1, 0.8, 0.9))
		"trophy", "ranking":
			draw_colored_polygon(PackedVector2Array([p.call(0.24, 0.14), p.call(0.76, 0.14), p.call(0.7, 0.44), p.call(0.5, 0.58), p.call(0.3, 0.44)]), tint)
			draw_arc(p.call(0.24, 0.3), s * 0.12, PI * 0.5, PI * 1.5, 12, tint, w, true)
			draw_arc(p.call(0.76, 0.3), s * 0.12, -PI * 0.5, PI * 0.5, 12, tint, w, true)
			draw_rect(Rect2(p.call(0.44, 0.56), Vector2(0.12, 0.18) * s), tint.darkened(0.2))
			draw_rect(Rect2(p.call(0.3, 0.74), Vector2(0.4, 0.12) * s), tint)
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.2), p.call(0.54, 0.3), p.call(0.5, 0.4), p.call(0.46, 0.3)]), Color(1, 1, 1, 0.55))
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
		"speed":
			draw_colored_polygon(PackedVector2Array([p.call(0.08, 0.18), p.call(0.5, 0.5), p.call(0.08, 0.82)]), tint)
			draw_colored_polygon(PackedVector2Array([p.call(0.48, 0.18), p.call(0.9, 0.5), p.call(0.48, 0.82)]), tint)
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
		"timer":
			draw_arc(p.call(0.5, 0.56), s * 0.36, 0.0, TAU, 32, tint, w * 1.2, true)
			draw_line(p.call(0.4, 0.1), p.call(0.6, 0.1), tint, w * 1.2, true)
			draw_line(p.call(0.5, 0.1), p.call(0.5, 0.2), tint, w, true)
			draw_line(p.call(0.5, 0.56), p.call(0.5, 0.34), tint, w, true)
			draw_line(p.call(0.5, 0.56), p.call(0.66, 0.64), tint, w, true)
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
