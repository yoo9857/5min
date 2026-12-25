## 능력치 줄의 밑줄: 잉크가 찬 만큼 = 도감 전체에서 이 수치가 놓인 자리 (가장 낮은 것 → 가장 높은 것).
## 비교 상대보다 오른 몫은 초록, 모자란 몫은 옅은 붉은 물감으로 잇는다.
extends Control

const STROKE := preload("res://art/collection/album/stroke.png")
const TAIL := 26.0
const HIGH := 7.0
const LEAST := 0.07
const BASE := Color("8a5a2b")
const GAIN := Color("1f8a63")
const LOSS := Color("c2402f75")

var _now := 0.0
var _mine := 0.0
var _theirs := 0.0
var _from := Vector2.ZERO
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## mine · theirs = 0(도감에서 가장 낮음) ~ 1(가장 높음)
func show_value(mine: float, theirs: float) -> void:
	if is_equal_approx(mine, _mine) and is_equal_approx(theirs, _theirs):
		return
	_from = Vector2(_drawn_mine(), _drawn_theirs())
	_mine = mine
	_theirs = theirs
	if _tween != null:
		_tween.kill()
	_now = 1.0
	if is_visible_in_tree():
		_tween = create_tween()
		_tween.tween_method(_step, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _step(t: float) -> void:
	_now = t
	queue_redraw()


func _drawn_mine() -> float:
	return lerpf(_from.x, _mine, _now)


func _drawn_theirs() -> float:
	return lerpf(_from.y, _theirs, _now)


func _draw() -> void:
	var mine := _drawn_mine()
	var theirs := _drawn_theirs()
	if absf(mine - theirs) > 0.004:
		_stroke(maxf(mine, theirs), GAIN if mine > theirs else LOSS)
	_stroke(minf(mine, theirs), BASE)


func _stroke(part: float, tone: Color) -> void:
	var long := size.x * lerpf(LEAST, 1.0, part)
	var tail := minf(TAIL, long * 0.5)
	var from := STROKE.get_size()
	var cut := tail * from.y / HIGH
	var top := (size.y - HIGH) * 0.5
	var body := minf((long - tail) * from.y / HIGH, from.x - cut)
	draw_texture_rect_region(STROKE, Rect2(0, top, long - tail, HIGH), Rect2(0, 0, body, from.y), tone)
	draw_texture_rect_region(STROKE, Rect2(long - tail, top, tail, HIGH), Rect2(from.x - cut, 0, cut, from.y), tone)
