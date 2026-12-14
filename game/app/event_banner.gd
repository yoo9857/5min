## 이벤트 배너 (이벤트 창 가운데): 이벤트 색의 밤하늘 위에 그림을 오른쪽에 붙이고(위아래 맞춤), 왼쪽으로 갈수록 색에 녹인다.
## 왼쪽 위에 작은 띠(진행 중 · D-n) · 큰 이름 · 기간 한 줄. 아래 테두리는 이벤트 색. 그림이 없으면 색 배너 + 큰 선물 그림.
## 반짝이는 빛 알갱이가 천천히 떠오른다 (시간 변수 + _process, 같은 자리 · 같은 속도라 매번 같은 모습).
class_name EventBanner
extends Control

const RADIUS := 18
const MOTES := 14
const MOTE_SPEED := 0.06
const FADE := 0.55
const TAG_HEIGHT := 34.0

var _art: Texture2D
var _tone := UiTheme.GOLD
var _t := 0.0
var _kicker: Label
var _title: Label
var _period: Label
var _tag: PanelContainer


func _ready() -> void:
	clip_contents = true
	_tag = PanelContainer.new()
	_tag.position = Vector2(18, 16)
	add_child(_tag)
	_kicker = UiTheme.label("", UiTheme.SMALL_SIZE - 1, UiTheme.INK)
	_tag.add_child(_kicker)
	_title = UiTheme.label("", UiTheme.HEADING_SIZE + 6, Color.WHITE)
	_title.position = Vector2(20, 60)
	_title.add_theme_constant_override("outline_size", 10)
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	add_child(_title)
	_period = UiTheme.label("", UiTheme.SMALL_SIZE, Color.WHITE)
	_period.add_theme_constant_override("outline_size", 6)
	_period.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	add_child(_period)


func show_card(art: Texture2D, tone: Color, kicker: String, title: String, period: String) -> void:
	_art = art
	_tone = tone
	_kicker.text = kicker
	_tag.visible = kicker != ""
	var tag_style := UiTheme.box(tone.lightened(0.25), tone.darkened(0.4), 2, 4, int(TAG_HEIGHT * 0.5))
	tag_style.content_margin_left = 14
	tag_style.content_margin_right = 14
	_tag.add_theme_stylebox_override("panel", tag_style)
	_title.text = title
	_period.text = period
	queue_redraw()


func title_text() -> String:
	return _title.text


func period_text() -> String:
	return _period.text


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var whole := Rect2(Vector2.ZERO, size)
	var sky := _tone.darkened(0.78)
	draw_rect(whole, sky)
	if _art != null:
		var full := _art.get_size()
		var width := minf(size.x, full.aspect() * size.y)
		var dst := Rect2(Vector2(size.x - width, 0), Vector2(width, size.y))
		var zoom := 1.01 + 0.01 * sin(_t * 0.8)
		var src := Rect2(Vector2.ZERO, dst.size * (full.y / size.y / zoom))
		src.position = (full - src.size) * Vector2(1.0, 0.5)
		draw_texture_rect_region(_art, dst, src)
		var edge := dst.position.x + width * FADE
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(edge, 0), Vector2(edge, size.y), Vector2(0, size.y)]),
				PackedColorArray([Color(sky, 0.98), Color(sky, 0.0), Color(sky, 0.0), Color(sky, 0.98)]))
		draw_rect(Rect2(Vector2.ZERO, Vector2(maxf(0.0, dst.position.x), size.y)), sky)
	else:
		draw_rect(whole, Color(_tone, 0.25))
		var gift := Vector2(size.x - size.y * 0.75, size.y * 0.5)
		draw_circle(gift, size.y * 0.42, Color(_tone, 0.18))
	for i: int in MOTES:
		var seed := float(i) * 12.9898
		var x := fmod(abs(sin(seed) * 43758.5453), 1.0) * size.x
		var rise := fmod(_t * MOTE_SPEED + fmod(abs(cos(seed) * 9631.1), 1.0), 1.0)
		var at := Vector2(x, size.y * (1.0 - rise))
		var glow := sin(rise * PI)
		draw_circle(at, 2.0 + 2.0 * glow, Color(_tone.lightened(0.5), 0.55 * glow))
	draw_rect(Rect2(Vector2(0, size.y - 4.0), Vector2(size.x, 4.0)), Color(_tone, 0.9))
	_period.position = Vector2(20, size.y - 46.0)
