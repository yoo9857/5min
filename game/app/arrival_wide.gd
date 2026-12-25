## 가로 로딩 화면의 구도. 화면비마다 그림 · 로고 · 글 · 진행 막대의 자리를 정하고 그늘을 그린다 (좌표는 arrival 의 _span 단위, 높이 1180).
## 타이틀: 왼쪽이 빈 지도인 키아트 → 로고와 막대를 그 자리에. 출전 · 보스: 왼쪽 아래에 글과 막대, 오른쪽에 용사나 잿불룡.
extends RefCounted

const Trim := preload("res://game/ui/side_trim.gd")
const EDGE := 64.0
const TEXT_EDGE := 104.0
## 키아트(가로 1600 기준으로 잰 비율)에서 왼쪽 빈 지도가 끝나는 곳과, 막대 높이에서 지팡이가 시작하는 곳
const CLEAR := 0.37
const STAFF := 0.342
## 이보다 덜 길면(태블릿) 키아트를 위에 다 보이고 막대를 아래에 둔다
const STACK := 1.6
const GAUGE_HALF := 312.0
const GLINTS: Array[Vector2] = [Vector2(0.353, 0.62), Vector2(0.797, 0.245), Vector2(0.952, 0.41), Vector2(0.728, 0.057), Vector2(0.443, 0.612)]

var stacked := false
var badge := Vector2.ZERO
var gauge := Vector2.ZERO
var gauge_scale := 1.0
var column := 600.0
var words := Vector2.ZERO
var crest := Vector2.ZERO
var lair := Vector2.ZERO
var wingspan := 900.0
## 출전할 챕터의 지도 (뒤에서 읽히면 채워진다)
var scene: Texture2D
var _span := Vector2.ZERO
var _right := 0.0
var _room := 600.0


func fit(span: Vector2, left: float, right: float, home: bool) -> void:
	_span = span
	_right = right
	stacked = home and span.aspect() < STACK
	if home:
		_fit_title(left)
		return
	var x := left + TEXT_EDGE
	gauge_scale = clampf(span.x * 0.46 / (GAUGE_HALF * 2.0), 1.05, 1.62)
	column = span.x * 0.54 - x
	words = Vector2(x, span.y - 408)
	crest = Vector2(x + 62, words.y - 232)
	gauge = Vector2(x + GAUGE_HALF * gauge_scale - 8, span.y - 176)
	lair = Vector2(span.x * 0.71, span.y * 0.47)
	wingspan = minf(span.x * 0.54, span.y * 0.96)


func _fit_title(left: float) -> void:
	var art := picture(Vector2(1.919, 1))
	var from := maxf(left, art.position.x) + EDGE * (0.6 if stacked else 1.0)
	_room = art.position.x + art.size.x * CLEAR - from
	badge = Vector2(from + _room * 0.5, art.position.y + art.size.y * (0.36 if stacked else 0.345))
	if stacked:
		gauge = Vector2(_span.x * 0.5, lerpf(art.end.y, _span.y, 0.42))
		gauge_scale = clampf(_span.x * 0.7 / (GAUGE_HALF * 2.0), 1.0, 1.7)
		column = _span.x * 0.7
		return
	var bar := art.position.x + art.size.x * STAFF - from
	gauge_scale = clampf(bar / (GAUGE_HALF * 2.0), 0.7, 1.25)
	gauge = Vector2(from + bar * 0.5, 0)
	column = bar


## 키아트 자리: 화면을 덮고, 남는 폭은 왼쪽 빈 곳에서 더 자른다 (오른쪽 끝의 등불이 잘리지 않게)
func picture(shape: Vector2) -> Rect2:
	var aspect := shape.x / shape.y
	var width := _span.x if stacked else maxf(_span.x, _span.y * aspect)
	var extent := Vector2(width, width / aspect)
	return Rect2(Vector2((_span.x - width) * 0.78, 0.0 if stacked else (_span.y - extent.y) * 0.35), extent)


## 로고 너비. 언어마다 모양이 달라 높이로도 재고, 막대를 바로 아래에 붙인다
func logo_width(art: Vector2) -> float:
	var width := minf(minf(_room, 800.0), _span.y * 0.53 * art.x / art.y)
	if not stacked:
		gauge.y = badge.y + width * art.y / art.x * 0.5 + 74
	return width


## 용사 원화: 오른쪽 절반을 위아래로 가득 채우고 눈을 화면 위쪽 1/3 에 둔다
func figure(art: Vector2, focus: Vector2) -> Rect2:
	var width := maxf(clampf(_span.x * 0.56, 800.0, 1240.0), _span.y * art.x / art.y)
	var extent := Vector2(width, width * art.y / art.x)
	var top := clampf(_span.y * 0.36 - extent.y * focus.y, _span.y - extent.y, 0.0)
	return Rect2(Vector2(_span.x - width, top), extent)


func shade(c: Control, night: Color, home: bool, raid: bool, art: Rect2) -> void:
	var clear := Color(night, 0)
	if home:
		if stacked:
			var top := art.end.y - 250
			Trim.vignette(c, Rect2(0, top, _span.x, 250), clear, night)
			c.draw_rect(Rect2(0, art.end.y, _span.x, _span.y - art.end.y), night)
		else:
			Trim._halo(c, gauge.x, gauge.y + 22, column * 1.25, 250, Color("ffe8cdb8"))
		return
	Trim.vignette(c, Rect2(0, 0, _span.x * 0.36, _span.y), Color(night, 0.62), Color(night, 0.4), true)
	Trim.vignette(c, Rect2(_span.x * 0.36, 0, _span.x * 0.28, _span.y), Color(night, 0.4), clear, true)
	var low := _span.y * 0.36
	var corner := PackedVector2Array([Vector2(0, low), Vector2(_span.x * 0.6, low), Vector2(_span.x * 0.6, _span.y), Vector2(0, _span.y)])
	c.draw_polygon(corner, PackedColorArray([clear, clear, clear, Color(night, 0.95)]))
	Trim.vignette(c, Rect2(0, _span.y * 0.56, _span.x, _span.y * 0.44), clear, Color(night, 0.8))
	Trim.vignette(c, Rect2(0, 0, _span.x, 150), Color(night, 0.5), clear)
	if raid:
		Trim._halo(c, lair.x, lair.y, wingspan * 1.2, wingspan, Color("ec390070"))
