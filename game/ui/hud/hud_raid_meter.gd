## 용의 세 겹 비늘은 오른쪽부터 소진된다. 겹을 깬 뒤 실제로 회차가 넘어갈 때 단계가 바뀐다.
## 안내 양쪽의 불빛은 판정 시각에 맞추어 가운데로 모인다. 별도 타이머를 돌리지 않는다.
extends GaugeBar

const GOLD := Color("ffe197")
const TEAL := Color("83ffe1")
const WARNING := Color("ffad84")
const MOON := Color("8feaff")
const SUN := Color("ffda72")
const GAP := 6.0
const TOP := 31.0
const SEAL := 46.0
const PORTRAIT := preload("res://art/raid/seal.png")
const FRAME := preload("res://art/ui/kit_battle/ring.png")
## seal.png 의 칸 순서 (tools/art/dragon_portrait.py 의 FACES). 정면 얼굴(WATCH · SNARL · ROAR)은 두 눈이 같은 자리에 있어 눈빛을 얹는다.
enum Face { WATCH, BROKEN, SNARL, ROAR, FIRE }
const FLARE := preload("res://art/gacha/spark_dot.png")
const SPARK := preload("res://art/gacha/spark_star.png")

var _title: Label
var _cue: Label
var _hp: Label
var _kind := ""
var _track := Rect2()
var _edges := PackedFloat64Array([0.0, 0.35, 0.70, 1.0])
var _cycle: RaidTimeline
var _cue_tint := Color.WHITE
var _rail_end := 0.0
var _cue_start := 0.0
var _cue_end := 0.0
var _phase := 1
## 가로 화면의 날개: 이름을 빼고 비늘 막대를 길게 (왼쪽 얼굴이 누구인지 말해 준다)
var _compact := false
var _state := ""


func sync(timeline: RaidTimeline) -> void:
	_cycle = timeline
	_phase = timeline.phase
	queue_redraw()


func setup(title_label: Label, cue_label: Label) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var shells: Array = GameDB.bal("boss.shell_hp", [])
	if shells.size() == 3:
		var total := float(shells[0]) + float(shells[1]) + float(shells[2])
		if total > 0.0:
			max_value = total
			value = total
			_edges[1] = float(shells[2]) / total
			_edges[2] = (float(shells[1]) + float(shells[2])) / total
	_title = title_label
	_title.text = T.t("boss.name")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title.add_theme_color_override("font_color", GOLD)
	_hp = HudKit.label("", 20)
	_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp.add_theme_color_override("font_color", Color("fff1db"))
	_cue = cue_label
	_cue.remove_theme_stylebox_override("normal")
	_cue.show()
	for line: Label in [_title, _hp, _cue]:
		add_child(line)
		line.clip_text = true
		line.add_theme_constant_override("outline_size", 3)
		line.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	resized.connect(_arrange)
	refresh_text()
	cue(T.t("boss.hud.wait"), "")
	_arrange()


func set_compact(on: bool) -> void:
	_compact = on
	_title.visible = not on
	_arrange()


func _arrange() -> void:
	if size.x <= SEAL + 80:
		_track = Rect2()
		return
	var width := _title.get_theme_font("font").get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var left := 0.0 if _compact else minf(ceilf(width) + 7, floorf(size.x * 0.33))
	var right := minf(76.0, floorf(size.x * 0.20))
	_place(_title, Rect2(SEAL, 0, left, TOP), 22)
	_place(_hp, Rect2(size.x - right, 0, right, TOP), 20)
	_track = Rect2(SEAL + left + 4, 5, size.x - SEAL - left - right - 10, 20)
	_arrange_cue()
	queue_redraw()


func _arrange_cue() -> void:
	var width := size.x - SEAL
	_place(_cue, Rect2(SEAL + 40, TOP, width - 80, size.y - TOP), 23)
	_rail_end = floorf((width - HudKit.text_width(_cue)) * 0.5) - 12


static func _place(line: Label, area: Rect2, px: int) -> void:
	var font := line.get_theme_font("font")
	while px > HudKit.MIN_FONT and (font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > area.size.x - 6.0 or font.get_height(px) > area.size.y + 1):
		px -= 1
	if line.get_theme_font_size("font_size") != px:
		line.add_theme_font_size_override("font_size", px)
	line.position = area.position
	line.size = area.size


func refresh_text() -> void:
	_hp.text = ShopPage.grouped(ceili(value))
	accessibility_description = T.t("boss.hud.hp", [ceili(value), roundi(max_value)])


func cue(text: String, kind: String) -> void:
	if text.is_empty():
		return
	if _cue.text != text:
		_cue.text = text
		if size.x > SEAL + 80:
			_arrange_cue()
	if _cycle == null:
		return
	_kind = kind
	var t := _cycle.time
	var cfg := _cycle.cfg
	var target := _cycle.target()
	var state := kind
	var end := float(cfg.cycle_sec)
	var tint := WARNING
	if kind == "salvo" and _cycle.salvo.current != null:
		end = _cycle.salvo.current.at
		tint = Color("ffac72")
	elif _cycle.broken:
		state = "broken"
		tint = GOLD
	elif target >= 0:
		var preview := t < float(cfg.activate_sec) and _phase != 3
		state = "preview" if preview else ("moon" if target == 0 else "sun")
		tint = MOON if target == 0 else SUN
		end = float(cfg.activate_sec if preview else cfg.lock_sec)
	elif kind == "evade":
		end = float(cfg.echo_sec)
	elif kind == "sweep":
		end = float(cfg.sweep_sec)
	elif t < float(cfg.fade_sec):
		end = float(cfg.fade_sec) if _cycle.reflected or _phase > 1 else end
		tint = TEAL if _cycle.reflected else WARNING
	elif kind == "open":
		state = "fade"
		tint = TEAL
	if state != _state or _cycle.elapsed < _cue_start or _cycle.elapsed >= _cue_end:
		_state = state
		_cue_start = _cycle.elapsed
		_cue_end = _cycle.elapsed - t + end
		_cue_tint = tint
		_cue.add_theme_color_override("font_color", tint)
	queue_redraw()


func _draw() -> void:
	if _track.size.x <= GAP * 3.0:
		return
	var ratio := value / max_value
	var flashing := _cycle != null and _cycle.open()
	_bevel(Rect2(9, 0, size.x - 4, size.y), Color("461621d0"), Color("100d20e8"))
	_draw_seal(Vector2(10, size.y * 0.5))
	_bevel(_track.grow(4.0), Color("160a1a"))
	_bevel(_track.grow(3.0), Color("ffc36b"), Color("ac6042"))
	_bevel(_track.grow(2.0), EDGE)
	for i: int in 3:
		var lo := _edges[i]
		var hi := _edges[i + 1]
		var start := _track.position.x + _track.size.x * lo
		var finish := _track.position.x + _track.size.x * hi
		var segment := Rect2(start, _track.position.y, finish - start, _track.size.y)
		if i > 0:
			segment = segment.grow_side(SIDE_LEFT, -GAP * 0.5)
		if i < 2:
			segment = segment.grow_side(SIDE_RIGHT, -GAP * 0.5)
		var active := i == 3 - _phase
		_bevel(segment, Color("190e1d"), Color("412033"))
		var trail := _fill_rect(segment, inverse_lerp(lo, hi, _trail / max_value))
		if trail.size.x > 0 and _trail > value and active:
			_bevel(trail, Color("ffe3a8"))
		var fill := _fill_rect(segment, inverse_lerp(lo, hi, ratio))
		if fill.size.x >= 1.0:
			_scales(fill, active)
			if active and flashing:
				var tip := Vector2(fill.end.x, fill.get_center().y)
				_glint(tip, Color("ffb252"), 1.0)
		if i > 0:
			var p := Vector2(start, _track.get_center().y)
			_gem(p, Vector2(8, 14), Color("3d1015"))
			_gem(p, Vector2(6.5, 12.5), GOLD if ratio > lo else Color("895347"))
			_gem(p, Vector2(4.5, 9), Color("8e2022") if ratio > lo else Color("412434"))
			if ratio > lo:
				_gem(p, Vector2(3, 6), Color("ff962d"))
				_gem(p + Vector2.UP, Vector2(1.5, 3.5), Color("fffada"))
	if _cycle != null:
		_draw_timer()


func _scales(fill: Rect2, active: bool) -> void:
	var top := Color("ff562b") if active else Color("d12a4a")
	var foot := Color("a30920") if active else Color("630e36")
	_bevel(fill, top, foot)
	var shine := Color("ffe6a9a8") if active else Color("ff928870")
	_bevel(Rect2(fill.position, Vector2(fill.size.x, 8)), shine, Color(shine, 0.0))
	if fill.size.x <= 10.0:
		return
	var width := fill.size.x - 8.0
	draw_rect(Rect2(fill.position + Vector2(4, 1), Vector2(width, 1)), shine)
	draw_rect(Rect2(fill.position + Vector2(4, 17), Vector2(width, 1)), Color(top, 0.8))
	var marks := PackedVector2Array()
	var x := 5.0
	while x + 12.0 < width + 4.0:
		var a := fill.position + Vector2(x, 10)
		var tip := a + Vector2(6, 5)
		marks.append_array(PackedVector2Array([a, tip, tip, a + Vector2(12, 0)]))
		x += 12.0
	if not marks.is_empty():
		draw_multiline(marks, Color("ffe1af45") if active else Color("ffb78632"), 1.5, true)
	if active:
		draw_line(fill.end - Vector2(2, 16), fill.end - Vector2(2, 4), Color("ffebb5"), 2.0)


func _bevel(r: Rect2, tone: Color, foot := Color.TRANSPARENT) -> void:
	if r.size.x < 1.0:
		return
	var hx := Vector2(minf(4, r.size.x * 0.33), 0)
	var vy := Vector2(0, minf(4, r.size.y * 0.33))
	var a := r.position
	var b := Vector2(r.end.x, a.y)
	var c := r.end
	var d := Vector2(a.x, c.y)
	var shape := PackedVector2Array([a + hx, b - hx, b + vy, c - vy, c - hx, d + hx, d - vy, a + vy])
	if foot == Color.TRANSPARENT:
		draw_colored_polygon(shape, tone)
	else:
		draw_polygon(shape, PackedColorArray([tone, tone, tone, foot, foot, foot, foot, tone]))


func _gem(p: Vector2, half: Vector2, tone: Color) -> void:
	var h := Vector2(half.x, 0)
	var v := Vector2(0, half.y)
	draw_colored_polygon(PackedVector2Array([p - v, p + h, p + v, p - h]), tone)


## 전투 자세 컷에서 오려 둔 얼굴 가운데 지금 상황의 표정을 골라 쓴다.
func _draw_seal(p: Vector2) -> void:
	var face := Face.WATCH
	if _cycle != null:
		if _cycle.broken:
			face = Face.BROKEN
		elif _kind in ["evade", "sweep", "salvo"]:
			face = Face.FIRE
		elif _cycle.open():
			face = Face.ROAR
		elif _phase > 1:
			face = Face.SNARL
	var cell := PORTRAIT.get_width() / float(Face.size())
	draw_circle(p + Vector2.DOWN * 2, 34, EDGE, true, -1.0, true)
	draw_texture_rect(FRAME, Rect2(p - Vector2.ONE * 34, Vector2.ONE * 68), false)
	draw_circle(p, 26, Color("62142e"), true, -1.0, true)
	draw_texture_rect_region(PORTRAIT, Rect2(p - Vector2.ONE * 31, Vector2.ONE * 62),
			Rect2(face * cell, 0, cell, PORTRAIT.get_height()), Color(1.3, 1.27, 1.1))
	if face in [Face.WATCH, Face.SNARL, Face.ROAR]:
		for side: float in [-1.0, 1.0]:
			var eye := p + Vector2(8.6 * side, -0.5)
			draw_texture_rect(FLARE, Rect2(eye - Vector2.ONE * 6, Vector2.ONE * 12), false, Color("ffc24c"))
	p += Vector2(20, 19)
	var badge := Rect2(p - Vector2(13, 11), Vector2(26, 22))
	_bevel(badge.grow(2), Color("270e1b"))
	_bevel(badge.grow(1), Color("ffeba3"), Color("c37540"))
	_bevel(badge.grow(-1), Color("b32930"), Color("50102b"))
	var h := 3 + (_phase - 1) * 3
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(p.x - h, p.y - 2 + side * 6, h * 2, 2), GOLD)
	for i: int in _phase:
		draw_rect(Rect2(p.x + (i - (_phase - 1) * 0.5) * 6 - 1.5, p.y - 7, 3, 12), Color("fff1ab"))


func _draw_timer() -> void:
	var remaining := maxf(_cue_end - _cycle.elapsed, 0.0)
	var fraction := clampf(remaining / maxf(0.01, _cue_end - _cue_start), 0, 1)
	var flash := 1.0 - smoothstep(0, 0.45, _cycle.elapsed - _cue_start)
	var pulse := 0.5 - 0.5 * cos(_cycle.elapsed * TAU)
	var target := _cycle.target()
	var y := (size.y + TOP) * 0.5
	var weight := 0.6 + 0.3 * pulse + 0.5 * flash
	if _kind == "miss":
		weight *= 0.4
	for i: int in 2:
		var dir := 1 if i == 0 else -1
		var base := Vector2(SEAL if i == 0 else size.x, y)
		var center := base + Vector2(dir * 14, 0)
		if target >= 0:
			_symbol(center, i, target, pulse)
		elif _kind == "evade" or _kind == "sweep":
			var sign_x := -dir if _kind == "evade" else (1 if _cycle.first == 0 else -1)
			for n: int in 2:
				var tip := center + Vector2(sign_x * (n * 10 - 3 + pulse * 3), 0)
				var left := tip - Vector2(sign_x * 6, 0)
				draw_polyline(PackedVector2Array([left + Vector2(0, -6), tip, left + Vector2(0, 6)]), _cue_tint, 3.0, true)
		else:
			_gem(center, Vector2(9, 11), _cue_tint.darkened(0.35))
			_gem(center, Vector2(7, 9), EDGE)
			_gem(center, Vector2(4, 6), _cue_tint)
		if _rail_end <= 38:
			continue
		var start := base + Vector2(dir * _rail_end, 0)
		var end := base + Vector2(dir * 33, 0)
		var light := start.lerp(end, fraction)
		draw_line(start, end, EDGE, 8.0)
		draw_line(start, end, Color(_cue_tint, 0.23), 4.0)
		draw_line(start, light, Color(_cue_tint, 0.8), 4.0)
		draw_line(start, light, _cue_tint.lightened(0.55), 1.0)
		_gem(start, Vector2(4, 5), _cue_tint)
		_glint(light, _cue_tint, weight)


## 3단계에서 먼저 밟은 발판은 확인 표시로 바뀐다.
func _symbol(p: Vector2, side: int, target: int, pulse: float) -> void:
	var tone := MOON if side == 0 else SUN
	var active := side == target
	if side in _cycle.locked:
		draw_polyline(PackedVector2Array([p + Vector2(-8, 0), p + Vector2(-2, 6), p + Vector2(8, -6)]), TEAL, 4.0, true)
		return
	if not active:
		tone = tone.darkened(0.5)
	else:
		draw_texture_rect(FLARE, Rect2(p - Vector2.ONE * 23, Vector2.ONE * 46), false, Color(tone, 0.45 + pulse * 0.35))
	draw_circle(p, 13, Color(tone, 0.65 + pulse * 0.35 if active else 0.6), false, 1.5, true)
	draw_circle(p, 11, EDGE, true, -1.0, true)
	if side == 0:
		draw_circle(p, 8, tone, true, -1.0, true)
		draw_circle(p + Vector2(3, -3), 6.5, EDGE, true, -1.0, true)
		_gem(p + Vector2(4, -4), Vector2(1.8, 3.0), tone)
	else:
		draw_circle(p, 5.2, tone, true, -1.0, true)
		for n: int in 8:
			var ray := Vector2.from_angle(TAU * n / 8)
			draw_line(p + ray * 6.5, p + ray * 10, tone, 2, true)
	if active and _cycle.hold > 0:
		var fill := _cycle.hold / float(_cycle.cfg.hold_sec)
		draw_arc(p, 13, -PI * 0.5, TAU * fill - PI * 0.5, 24, Color.WHITE, 3.0, true)


func _glint(p: Vector2, tone: Color, strength: float) -> void:
	draw_texture_rect(FLARE, Rect2(p - Vector2.ONE * 19, Vector2.ONE * 38), false, Color(tone, strength * 0.7))
	draw_texture_rect(SPARK, Rect2(p - Vector2.ONE * 10, Vector2.ONE * 20), false, Color(1, 1, 1, strength))
