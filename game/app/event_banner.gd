## 이벤트 배너 (이벤트 창 가운데): 이벤트 색의 밤하늘 위에 그림을 오른쪽에 붙이고(위아래 맞춤), 왼쪽으로 갈수록 색에 녹인다.
## 왼쪽 위에 작은 띠(진행 중 · D-n) · 큰 이름 · 기간 한 줄. 아래 테두리는 이벤트 색. 그림이 없으면 색 배너 + 큰 선물 그림.
## 반짝이는 빛 알갱이가 천천히 떠오른다 (시간 변수 + _process, 같은 자리 · 같은 속도라 매번 같은 모습).
class_name EventBanner
extends Control

const MOTES := 14
const MOTE_SPEED := 0.06
const FADE := 0.55
## 폭의 이 배수보다 높으면 세로로 긴 배너
const TALL := 0.75
## 그림에서 주인공이 있는 자리 (폭의 비율). 표에 없는 그림은 MIDDLE
const MIDDLE := 0.71
const FOCUS := { "season_storm": 0.62, "season_ember": 0.74, "season_harvest": 0.78 }
const TAG_HEIGHT := 34.0
const EDGE := preload("res://art/ui/kit_battle/map_frame.png")
## 떠오르는 빛: 가장자리가 부드러운 점이라 인물 위를 지나가도 티끌로 보이지 않는다
const MOTE := preload("res://art/gacha/spark_dot.png")

var _art: Texture2D
var _tone := UiTheme.GOLD
var _t := 0.0
var _kicker: Label
var _title: Label
var _period: Label
var _tag: PanelContainer


func _ready() -> void:
	clip_contents = true
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())
	_tag = PanelContainer.new()
	_tag.position = Vector2(22, 16)
	add_child(_tag)
	_kicker = UiTheme.label("", UiTheme.SMALL_SIZE - 1, UiTheme.INK)
	_kicker.add_theme_constant_override("outline_size", 0)
	_tag.add_child(_kicker)
	_title = UiTheme.label("", UiTheme.HEADING_SIZE + 6, Color("fff7db"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title.add_theme_constant_override("outline_size", 6)
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	add_child(_title)
	_period = UiTheme.label("", UiTheme.SMALL_SIZE, Color.WHITE)
	_period.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_period.add_theme_constant_override("outline_size", 6)
	_period.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	add_child(_period)
	resized.connect(_layout)


func show_card(art: Texture2D, tone: Color, kicker: String, title: String, period: String) -> void:
	_art = art
	_tone = tone
	_kicker.text = kicker
	_tag.visible = kicker != ""
	var tag_style := UiTheme.box(tone.lightened(0.25), tone.darkened(0.4), 2, 4, int(TAG_HEIGHT * 0.5))
	tag_style.content_margin_left = 14
	tag_style.content_margin_right = 14
	_tag.add_theme_stylebox_override("panel", tag_style)
	_tag.reset_size()
	_title.text = title
	_period.text = period
	_layout()
	queue_redraw()


## 가로 두 칸의 왼쪽: 그림이 칸을 채우고 글은 아래에 모인다
func _is_tall() -> bool:
	return size.y > size.x * TALL


func _layout() -> void:
	if _is_tall():
		_fit(_title, 46, size.x - 44.0)
		_fit(_period, 24, size.x - 44.0)
		_title.reset_size()
		_period.reset_size()
		_tag.position.y = 20
		_period.position = Vector2(22, size.y - _period.size.y - 20)
		_title.position = Vector2(22, _period.position.y - _title.size.y - 2)
		return
	var compact := size.y < 180.0
	_fit(_title, 35 if compact else 42, 400)
	_fit(_period, 22 if compact else 24, 390)
	_title.reset_size()
	_period.reset_size()
	_tag.position.y = 13 if compact else 17
	_period.position = Vector2(22, size.y - _period.size.y - (13 if compact else 22))
	_title.position = Vector2(22, roundf((_tag.position.y + _tag.size.y + _period.position.y - _title.size.y) * 0.5))


func _fit(label: Label, start: int, room: float) -> void:
	var font := label.get_theme_font("font")
	var px := start
	while px > 16 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	label.add_theme_font_size_override("font_size", px)


func title_text() -> String:
	return _title.text


func period_text() -> String:
	return _period.text


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	var whole := Rect2(Vector2.ZERO, size)
	var sky := Color("0d1230").lerp(_tone.darkened(0.72), 0.32)
	draw_rect(whole, sky)
	if _art != null:
		var full := _art.get_size()
		var width := minf(size.x, full.aspect() * size.y)
		var dst := Rect2(Vector2(size.x - width, 0), Vector2(width, size.y))
		var zoom := 1.01 + 0.01 * sin(_t * 0.8)
		var src := Rect2(Vector2.ZERO, dst.size * (full.y / size.y / zoom))
		src.position = (full - src.size) * Vector2(1.0, 0.5)
		if _is_tall():
			var focus: float = FOCUS.get(_art.resource_path.get_file().get_basename(), MIDDLE)
			src.position.x = clampf(full.x * focus - src.size.x * 0.5, 0.0, full.x - src.size.x)
		draw_texture_rect_region(_art, dst, src)
		if _is_tall():
			var top := size.y * 0.42
			var low := size.y * 0.86
			draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, low), Vector2(0, low)]),
					PackedColorArray([Color(sky, 0.0), Color(sky, 0.0), Color(sky, 0.94), Color(sky, 0.94)]))
			draw_rect(Rect2(0, low, size.x, size.y - low), Color(sky, 0.94))
		var edge := width * FADE if not _is_tall() else 0.0
		var left := dst.position.x - 1
		draw_polygon(PackedVector2Array([Vector2(left, 0), Vector2(left + edge, 0), Vector2(left + edge, size.y), Vector2(left, size.y)]),
				PackedColorArray([sky, Color(sky, 0.0), Color(sky, 0.0), sky]))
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
		var reach := 5.0 + 4.0 * glow
		draw_texture_rect(MOTE, Rect2(at - Vector2.ONE * reach, Vector2.ONE * reach * 2.0), false, Color(_tone.lightened(0.55), 0.8 * glow))
	## 접합부의 금속 장식은 배너 높이에 관계없이 같은 크기로 그린다.
	const SCALE := 0.42
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * SCALE)
	RenderingServer.canvas_item_add_nine_patch(get_canvas_item(), Rect2(Vector2.ZERO, size / SCALE),
			Rect2(Vector2.ZERO, EDGE.get_size()), EDGE.get_rid(), Vector2(31, 31), Vector2(31, 31), 0, 0, false)
	draw_set_transform(Vector2.ZERO)
