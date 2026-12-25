## 시험 전투의 셈 (타워 책의 왼쪽 장, tower_draft): 한 마리를 쓰러뜨릴 때마다 종이에 잉크 막대를 긋고, 다섯째는 앞의 넷을 가로질러 묶는다.
## 위의 줄은 남은 시간만큼 짧아진다. 끝나면 마릿수와 바로 앞 조립과의 차이를 적는다.
extends Control

const Print := preload("res://game/app/pages/tower_print.gd")
const Album := preload("res://game/app/pages/collection_album.gd")
const STROKE := preload("res://art/collection/album/stroke.png")
const STROKE_SEC := 0.13
const DRY_SEC := 0.9
const SAY_SEC := 0.28
## 막대 하나의 키 · 막대 사이 · 묶음 사이 · 줄 사이 (px). 두 줄에 다 못 들어가면 함께 작아진다
const TALL := 25.0
const GAP := 8.0
const BUNDLE := 47.0
const ROW := 33.0
const ROWS := 2
const HEAD := 12.0
## 획 하나의 마디 수
const BENDS := 7

var _marks: Array[float] = []
var _tone := Color.WHITE
var _left := 0.0
var _sum := -1
var _gain := 0
var _said := 0.0
## 바로 앞 조립이 쓰러뜨린 수 (-1 = 아직 없다)
var _before := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func start(tone: Color) -> void:
	_marks.clear()
	_tone = tone.darkened(0.25)
	_left = 1.0
	_sum = -1
	queue_redraw()


func add() -> void:
	_marks.append(0.0)
	queue_redraw()


## 다 셌다. keep = 이 수를 다음 조립과 견준다
func close(count: int) -> void:
	_sum = count
	_gain = count - _before if _before >= 0 else 0
	_before = count
	_said = 0.0
	_left = 0.0
	queue_redraw()


func wipe() -> void:
	if _marks.is_empty() and _sum < 0 and _left <= 0.0:
		return
	_marks.clear()
	_sum = -1
	_left = 0.0
	queue_redraw()


func advance(delta: float, left: float) -> void:
	var stirring := not _marks.is_empty() and _marks[-1] < DRY_SEC
	for i: int in _marks.size():
		_marks[i] += delta
	if _sum >= 0 and _said < 1.0:
		_said = minf(1.0, _said + delta / SAY_SEC)
		stirring = true
	if _left > 0.0 and left != _left:
		_left = left
		stirring = true
	if stirring:
		queue_redraw()


## 그 수의 막대가 두 줄에 들어가는 크기
func _fit(count: int) -> float:
	var need := ceilf(count / 5.0)
	var shrink := 1.0
	while shrink > 0.5 and floorf(size.x / (BUNDLE * shrink)) * floorf(ROWS / shrink) < need:
		shrink -= 0.08
	return shrink


func _draw() -> void:
	if _left > 0.0:
		draw_texture_rect(STROKE, Rect2(0, 0, maxf(6.0, size.x * _left), 5.0), false, Color(_tone, 0.75))
	var shrink := _fit(maxi(_marks.size(), 10))
	var across := maxi(1, int(size.x / (BUNDLE * shrink)))
	for i: int in _marks.size():
		var bundle := i / 5
		var corner := Vector2((bundle % across) * BUNDLE, float(bundle / across) * ROW) * shrink + Vector2(2, HEAD)
		_mark(i, corner, shrink)
	if _sum >= 0:
		_say(shrink, across)


func _mark(i: int, corner: Vector2, shrink: float) -> void:
	var run := 1.0 - pow(1.0 - minf(1.0, _marks[i] / STROKE_SEC), 2.0)
	var wet := 1.0 - minf(1.0, _marks[i] / DRY_SEC)
	var lean := (float(hash(i * 7919 + 13) % 100) / 50.0 - 1.0)
	var from := corner + Vector2((i % 5) * GAP + 3.0 + lean * 0.9, lean * 1.4) * shrink
	var to := from + Vector2(lean * 1.8, TALL) * shrink
	if i % 5 == 4:
		from = corner + Vector2(-2.0, TALL * 0.74 + lean) * shrink
		to = corner + Vector2(4.0 * GAP + 1.0, TALL * 0.22 - lean) * shrink
	_pen(from, to, run, (2.0 + 0.7 * wet) * shrink, lean, Color(Album.INK.lerp(_tone, wet), 0.94))


## 펜으로 한 번 그은 획: 눌러 시작해 살짝 휘며 가늘게 빠진다
func _pen(from: Vector2, to: Vector2, run: float, half: float, lean: float, tone: Color) -> void:
	var across := (to - from).orthogonal().normalized()
	var near := PackedVector2Array()
	var far := PackedVector2Array()
	for k: int in BENDS + 1:
		var t := run * k / BENDS
		var at := from.lerp(to, t) + across * sin(t * PI) * (0.9 + lean) * half * 0.8
		var girth := half * (1.0 - 0.62 * t * t) * (0.94 + 0.12 * sin(t * 9.0 + lean * 5.0))
		near.append(at + across * girth)
		far.append(at - across * girth)
	far.reverse()
	draw_circle(from, half * 0.98, tone, true, -1.0, true)
	if run <= 0.05:
		return
	draw_colored_polygon(near + far, tone)
	draw_polyline(near, tone, 0.9, true)
	draw_polyline(far, tone, 0.9, true)
	draw_circle(near[BENDS].lerp(far[0], 0.5), half * 0.36, tone, true, -1.0, true)


func _say(shrink: float, across: int) -> void:
	var rows := ceili(ceilf(_marks.size() / 5.0) / across)
	var top := HEAD + rows * ROW * shrink + 1.0
	var grown := 1.0 + 0.5 * pow(1.0 - _said, 3.0)
	var font := get_theme_default_font()
	var words := T.t("tower.trial_count", [_sum])
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	draw_set_transform(Vector2(0, top + 15.0 * (1.0 - grown)), 0.0, Vector2.ONE * grown)
	Print.say(self, words, Rect2(2, 0, size.x - 2.0, 30), 25, Color(Album.INK, _said), HORIZONTAL_ALIGNMENT_LEFT)
	draw_set_transform(Vector2.ZERO)
	if _gain != 0:
		var sign_ := "+%d" % _gain if _gain > 0 else str(_gain)
		Print.say(self, sign_, Rect2(minf(wide, size.x - 40.0) + 12.0, top, 44, 30), 21, Color(Print.UP if _gain > 0 else Print.DOWN, _said), HORIZONTAL_ALIGNMENT_LEFT)
