## 메뉴 아이콘. art/ui/icons/<kind>.png 가 있으면 그 그림, 없으면 코드로 그린 벡터 아이콘 (그림이 생기면 코드 수정 없이 바뀜).
## 돌아가는 아이콘: art/ui/icons/<kind>_spin/ (frame_NN.png + spin.json, tools/art/gen_spin.py)이 있으면 그 프레임을 돌린다 (지금 coin).
##   create(kind, 크기, 색, spin = false) 로 멈춘 그림만 쓸 수도 있다. 화면에 안 보일 때는 돌리지 않는다.
## 그림 없이 코드로 그리는 것은 check(완료 표시) · home(오류 창의 로비로) 둘뿐이다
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
		"check":
			draw_circle(p.call(0.5, 0.5), s * 0.46, Color(0.05, 0.2, 0.08, 0.85))
			draw_circle(p.call(0.5, 0.5), s * 0.4, tint)
			draw_polyline(PackedVector2Array([p.call(0.28, 0.52), p.call(0.44, 0.68), p.call(0.74, 0.34)]), Color.WHITE, w * 2.2, true)
		"home":
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.1), p.call(0.92, 0.5), p.call(0.08, 0.5)]), tint)
			draw_rect(Rect2(p.call(0.22, 0.5), Vector2(0.56, 0.38) * s), tint)
			draw_rect(Rect2(p.call(0.43, 0.62), Vector2(0.14, 0.26) * s), Color(0, 0, 0, 0.45))
		_:
			draw_circle(p.call(0.5, 0.5), s * 0.3, tint)
