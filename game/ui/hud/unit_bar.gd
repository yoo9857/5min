## 머리 장식의 날개 하나 (docs/HUD_LAYOUT.md 「머리줄」): 바깥 끝의 둥근 얼굴 자리 + 이름 · 남은 양 한 줄 + 가는 막대. 시계를 축으로 왼쪽(지킬 것)과 오른쪽(막을 것)이 같은 틀의 거울상이다.
## 그림은 시계와 한 원화에서 잘랐다 (tools/art/bake_hud.py). 안쪽 끝은 시계 밑으로 들어가 이음매가 보이지 않는다. 좁으면 "/ 전체" → 이름 순으로 줄인다.
## 이 컨트롤의 네모 = 막대 판의 몸 높이 × 얼굴 자리의 바깥 끝에서 시계까지 (얼굴 자리는 위아래로 나온다).
extends Control

const Life := preload("res://game/ui/hud/life_bar.gd")
enum Kind { ALLY, FOE, NEXT }
const SOCKETS: Array[Texture2D] = [preload("res://art/ui/battle/crest_ally.png"), preload("res://art/ui/battle/crest_foe.png"), preload("res://art/ui/battle/crest_next.png")]
const PLATE := preload("res://art/ui/battle/crest_bar.png")
## 얼굴 자리 원화 (px): 테의 바깥 반지름 · 얼굴이 앉는 에나멜의 반지름
const RING := 130.0
const ENAMEL := 104.0
## 막대 판 원화 (px): 위아래의 그림자 폭 · 늘이지 않는 금테
const SHADE := 24.0
const TRIM := 30.0
## 안쪽 끝이 시계 밑으로 들어가는 길이 · 글과 시계 · 글과 얼굴 자리 사이
const TUCK := 8.0
const PAD := 15.0
const BESIDE := 9.0
const IVORY := Color("fff5de")
const NAME_TONE := Color("ffe9bd")
const GLOW := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
## 나타날 때: 얼굴이 내려찍힌 뒤 판이 뻗는다 · 맞을 때 얼굴이 움찔 · 쓰러질 때 잿빛으로 식으며 사라진다 (초)
const ARRIVE_SEC := 0.55
const STAMP_SHARE := 0.38
const KICK_SEC := 0.18
const FALL_SEC := 0.9

var bar: Life
var title: Label
var amount: Label
## 남은 양 옆의 작은 글 (" / 2,000")
var limit: Label
## 남은 비율 (0 ~ 1)
var ratio := 1.0
## 얼굴 자리의 바깥 반지름 · 이름 줄의 글자 크기
var ring_px := 44.0
var font_px := 17.0
## 위험할 때 얼굴 둘레가 붉게 숨 쉬는 세기
var alarm := 0.0:
	set(v):
		if alarm != v:
			alarm = v
			_front.queue_redraw()
var _kind := Kind.ALLY
var _grow := 1.0
var _arrive := 1.0
var _kick := 0.0
var _fall := 0.0
var _face: Texture2D
var _front := Control.new()
var _medal := ElementMedal.new()
var _hub := Vector2.ZERO
var _plate := Rect2()


func _init(kind: Kind, tone: Color) -> void:
	_kind = kind
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bar = Life.new(tone, kind != Kind.ALLY)
	title = HudKit.plain("", 18, NAME_TONE)
	amount = HudKit.plain("", 20, IVORY)
	limit = HudKit.plain("", 15, Color(IVORY, 0.72))
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Control in [bar, title, amount, limit, _front, _medal]:
		add_child(part)
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.draw.connect(_draw_face)
	resized.connect(arrange)
	bar.struck.connect(func() -> void: _kick = 1.0)


## 얼굴 (grow = 그림 둘레의 빈자리만큼 키운다)
func show_face(picture: Texture2D, grow := 1.0) -> void:
	if picture != _face or grow != _grow:
		_face = picture
		_grow = grow
		_front.queue_redraw()


## 얼굴 아래 귀퉁이의 속성 메달 ("" = 없음)
func wear(element: String) -> void:
	_medal.of(element)


## 남은 양을 백분율로 적은 글
func percent() -> String:
	return "%d%%" % roundi(100.0 * ratio)


## 얼굴 한가운데
func hub() -> Vector2:
	return _hub


## 나타난다: 얼굴이 찍히고 거기서 시계 쪽으로 판이 뻗는다
func arrive() -> void:
	_fall = 0.0
	_arrive = 0.0
	modulate = Color.WHITE
	arrange()


## 쓰러졌다
func fall() -> void:
	if _fall <= 0.0:
		_fall = 0.001


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _arrive < 1.0:
		_arrive = minf(1.0, _arrive + delta / ARRIVE_SEC)
		arrange()
	if _kick > 0.0:
		_kick = maxf(0.0, _kick - delta / KICK_SEC)
		_front.queue_redraw()
	if _fall > 0.0 and _fall < 1.0:
		_fall = minf(1.0, _fall + delta / FALL_SEC)
		modulate = Color(1.0, 1.0, 1.0, 1.0 - smoothstep(0.55, 1.0, _fall))
		_front.queue_redraw()


func call_it(words: String) -> void:
	if words != title.text:
		title.text = words
		arrange()


func set_hp(current: float, maximum: float) -> void:
	HudKit.set_bar(bar, current, maximum)
	ratio = clampf(current / maxf(1.0, maximum), 0.0, 1.0)
	count(HudKit.comma(ceili(maxf(0.0, current))), " / " + HudKit.comma(roundi(maximum)))


## 이름 맞은편의 숫자와 그 옆의 작은 글
func count(now: String, small: String) -> void:
	if now == amount.text and small == limit.text:
		return
	var same := now.length() == amount.text.length() and small == limit.text
	amount.text = now
	limit.text = small
	if not same:
		arrange()


## 글 · 막대 · 얼굴을 지금 크기에 맞춘다
func arrange() -> void:
	if size.x < 90.0 or not is_instance_valid(bar):
		return
	var ally := _kind == Kind.ALLY
	var mid := size.y * 0.5
	_hub = Vector2(ring_px if ally else size.x - ring_px, mid)
	_medal.size = Vector2.ONE * ring_px * 0.52
	_medal.position = _hub + Vector2(-ring_px * 0.98, ring_px * 0.38)
	var reach := smoothstep(STAMP_SHARE, 1.0, _arrive)
	var from := _hub.x if ally else -TUCK
	var upto := size.x + TUCK if ally else _hub.x
	if ally:
		upto = lerpf(from, upto, reach)
	else:
		from = lerpf(upto, from, reach)
	_plate = Rect2(from, 0.0, upto - from, size.y)
	## 글과 막대가 쓰는 폭: 얼굴 자리의 바깥에서 시계 바로 앞까지
	var a := (_hub.x + ring_px + BESIDE) if ally else (from + TUCK + PAD)
	var b := (upto - TUCK - PAD) if ally else (_hub.x - ring_px - BESIDE)
	bar.visible = b - a > 20.0
	bar.position = Vector2(a - 1.0, size.y * 0.60)
	bar.size = Vector2(maxf(1.0, b - a + 2.0), size.y * 0.225)
	var open := smoothstep(0.75, 1.0, _arrive)
	for line: Label in [title, amount, limit]:
		line.modulate.a = open
	if open > 0.0:
		_letter(a, b)
	queue_redraw()
	_front.queue_redraw()


func _letter(a: float, b: float) -> void:
	var px := font_px * 1.12
	_size(amount, px)
	_size(limit, px * 0.74)
	var ally := _kind == Kind.ALLY
	var number := _wide(amount)
	var small := _wide(limit)
	for want: float in [px * 0.90, px * 0.78, px * 0.68]:
		_size(title, want)
		limit.visible = b - a - number - small - 12.0 >= _wide(title)
		if limit.visible:
			break
	if not limit.visible:
		small = 0.0
		for want: float in [px * 0.90, px * 0.80, px * 0.70, px * 0.62]:
			_size(title, want)
			if b - a - number - 10.0 >= _wide(title):
				break
	var called := minf(_wide(title), maxf(1.0, b - a - number - small - 8.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if ally else HORIZONTAL_ALIGNMENT_RIGHT
	_seat(title, a if ally else b - called, called)
	_seat(amount, b - number - small if ally else a, number)
	_seat(limit, b - small if ally else a + number, small)


static func _size(line: Label, px: float) -> void:
	if line.get_theme_font_size("font_size") != roundi(px):
		line.add_theme_font_size_override("font_size", maxi(HudKit.MIN_FONT, roundi(px)))


static func _wide(line: Label) -> float:
	return ceilf(line.get_theme_font("font").get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x) + 1.0


func _seat(line: Label, x: float, wide: float) -> void:
	line.position = Vector2(x, size.y * 0.355 - 16.0)
	line.size = Vector2(wide, 32.0)


func _draw() -> void:
	if _plate.size.x <= 4.0:
		return
	## 원화의 결이 늘어나 뭉개지지 않게 같은 토막을 번갈아 뒤집어 잇는다. 금테의 두께는 얼굴 자리와 같은 배율
	var s := ring_px / RING
	var full := PLATE.get_size()
	var rows: Array[Vector4] = [Vector4(0.0, SHADE + TRIM, -SHADE * s, (SHADE + TRIM) * s), Vector4(SHADE + TRIM, full.y - (SHADE + TRIM) * 2.0, TRIM * s, size.y - TRIM * 2.0 * s),
			Vector4(full.y - SHADE - TRIM, SHADE + TRIM, size.y - TRIM * s, (SHADE + TRIM) * s)]
	var step := full.x * s
	var x := _plate.position.x
	var flip := false
	while x < _plate.end.x - 0.1:
		var wide := minf(step, _plate.end.x - x)
		for row: Vector4 in rows:
			var src := Rect2(full.x - wide / s if flip else 0.0, row.x, wide / s, row.y)
			draw_texture_rect_region(PLATE, Rect2(x, row.z, -wide if flip else wide, row.w), src)
		x += wide
		flip = not flip


func _draw_face() -> void:
	var r := ring_px * ENAMEL / RING
	var stamp := clampf(_arrive / STAMP_SHARE, 0.0, 1.0)
	var k := lerpf(1.9, 1.0, 1.0 - pow(1.0 - stamp, 3.0)) if stamp < 1.0 else 1.0 + 0.12 * sin(PI * clampf((_arrive - STAMP_SHARE) / 0.3, 0.0, 1.0))
	if alarm > 0.0:
		_front.draw_texture_rect(GLOW, Rect2(_hub - Vector2.ONE * r * 2.5, Vector2.ONE * r * 5.0), false, Color(1.0, 0.16, 0.12, alarm))
	_front.draw_set_transform(_hub, 0.0, Vector2.ONE * k)
	var cold := 1.0 - smoothstep(0.05, 0.4, _fall)
	var disc := ring_px / RING * SOCKETS[_kind].get_width() * 0.5
	_front.draw_texture_rect(SOCKETS[_kind], Rect2(-Vector2.ONE * disc, Vector2.ONE * disc * 2.0), false, Color(0.45, 0.47, 0.55).lerp(Color.WHITE, cold))
	if _face != null:
		var lit := Color.WHITE.lerp(Color(1.7, 1.45, 1.35), _kick * Calm.light())
		_portrait(r, lit.lerp(Color(0.34, 0.36, 0.42), 1.0 - cold))
	_front.draw_set_transform(Vector2.ZERO)
	if _arrive < 1.0 and stamp >= 1.0:
		## 찍힌 순간 사방으로 번지는 빛
		var burst := (_arrive - STAMP_SHARE) / (1.0 - STAMP_SHARE)
		var wide := r * lerpf(2.6, 7.0, burst)
		_front.draw_texture_rect(STAR, Rect2(_hub - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false, Color(1.0, 0.86, 0.62, (1.0 - burst) * Calm.light()))


## 얼굴: 위쪽은 테 밖으로 머리가 살짝 나오고, 아래쪽은 자리에 담긴다
func _portrait(r: float, tone: Color) -> void:
	var px := r * 2.3 * _grow * (1.0 + 0.10 * _kick)
	var at := Vector2(sin(_kick * 19.0) * 2.4 * _kick * Calm.shake() - px * 0.5, -px * 0.5 - r * 0.10)
	var shape := PackedVector2Array([Vector2(-px * 0.5, at.y), Vector2(px * 0.5, at.y), Vector2(px * 0.5, 0.0), Vector2(r, 0.0)])
	for i: int in range(1, 24):
		shape.append(Vector2.from_angle(PI * i / 24.0) * r)
	shape.append_array([Vector2(-r, 0.0), Vector2(-px * 0.5, 0.0)])
	var uvs := PackedVector2Array()
	for p: Vector2 in shape:
		uvs.append((p - at) / px)
	_front.draw_colored_polygon(shape, tone, uvs, _face)
