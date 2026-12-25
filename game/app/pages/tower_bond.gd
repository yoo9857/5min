## 조합의 인쇄 (가로 타워 책의 왼쪽 장, tower_draft). 조합이 되는 두 부품을 매달면 그 조합의 그림이 탑 뒤에 잉크 선으로 비치고, 맞물리면 물감이 터지며 채색되어 조합을 쓰는 동안 종이에 남는다.
## 차례: 두 이름표에서 물감이 흘러 몸체와 무기로 → 컴퍼스가 탑을 두르고 → 물감이 터지며 그림이 찍히고 → 둘째 울림. 탑을 가리거나 책을 어둡게 하지 않고, 누르는 것도 막지 않는다.
## 터지는 꼴과 날리는 조각은 data/config/tower_fx.json 의 bonds, 색과 소리는 세로 화면의 조합 연출과 같은 것 (combo_effects.gd 의 SETS).
extends Control

const Effects := preload("res://game/app/pages/combo_effects.gd")
const Hoist := preload("res://game/ui/tower_hoist.gd")
const BookArt := preload("res://game/app/pages/book_art.gd")
const FIBRE := preload("res://art/collection/album/fibre.png")
const PRINT := preload("res://game/ui/bond_print.gdshader")
const BURST := preload("res://game/ui/bond_burst.gdshader")
const FX_PATH := "res://data/config/tower_fx.json"
const LINE := Color("4a2c17")
const COLUMNS := 4
const ROWS := 4
const WAYS: Array[String] = ["rise", "turn", "shards", "rings"]
## 차례의 시각 (초): 물감이 이름표에서 탑까지 · 컴퍼스가 돌기 시작 · 터지는 순간 · 끝
const FLOW_SEC := 0.30
const RING_AT := 0.20
const STRIKE_AT := 0.60
const LENGTH := 2.15
const GROW_SEC := 0.30
const STAY_SEC := 0.52
const DRY_SEC := 0.62
const DYE_SEC := 0.75
## 그림의 짙기: 터진 순간 · 조합을 쓰는 동안 · 먼저 것이 마르는 초
const FULL := 1.0
const QUIET := 0.44
const FADE_SEC := 0.26
## 날리는 조각의 꼴 (오른쪽을 보고, 길이 1)
const SHAPES := {
	"flame": [-0.50, 0.04, -0.40, 0.22, -0.14, 0.27, 0.12, 0.17, 0.50, -0.10, 0.22, -0.02, 0.02, -0.20, -0.26, -0.22, -0.46, -0.12],
	"shard": [-0.50, 0.00, -0.22, 0.15, 0.50, 0.00, -0.12, -0.17],
	"gust": [-0.50, 0.10, -0.10, 0.02, 0.20, -0.10, 0.50, -0.26, 0.28, 0.02, 0.02, 0.17, -0.24, 0.20],
	"claw": [-0.50, 0.05, -0.05, 0.11, 0.50, -0.04, -0.02, -0.07, -0.44, -0.05],
	"drop": [-0.50, 0.00, -0.10, 0.12, 0.16, 0.23, 0.38, 0.18, 0.48, 0.00, 0.38, -0.18, 0.16, -0.23, -0.10, -0.12],
	"crescent": [-0.40, 0.34, -0.05, 0.46, 0.30, 0.32, 0.44, 0.00, 0.30, -0.32, -0.05, -0.46, -0.40, -0.34, -0.08, -0.26, 0.08, 0.00, -0.08, 0.26],
	"leaf": [-0.50, 0.00, -0.22, 0.17, 0.10, 0.20, 0.50, 0.00, 0.10, -0.18, -0.22, -0.15],
	"ray": [-0.50, 0.03, 0.10, 0.09, 0.50, 0.00, 0.10, -0.09, -0.50, -0.03],
	"tick": [-0.42, 0.09, 0.42, 0.09, 0.42, -0.09, -0.42, -0.09],
	"ember": [-0.28, 0.00, 0.00, 0.28, 0.30, 0.00, 0.00, -0.28],
	"thorn": [-0.42, 0.24, 0.02, 0.10, 0.50, -0.20, -0.02, -0.14, -0.36, -0.10],
	"star": [0.50, 0.00, 0.11, 0.11, 0.00, 0.50, -0.11, 0.11, -0.50, 0.00, -0.11, -0.11, 0.00, -0.50, 0.11, -0.11]
}

## 지금 종이에 찍혀 있는 조합 ("" = 없음)
var recipe := ""
## 탑 앞에 그리는 것 (날리는 조각 · 이름표에서 흐르는 물감). tower_draft 가 탑 위에 올린다
var front := Control.new()
var accent := LINE
var edge := LINE
var _hoist: Hoist
var _specs := {}
var _spec := {}
var _heart := Vector2.ZERO
var _reach := 200.0
var _ground := 0.0
var _clear := 0.0
var _next := ""
var _hung := false
var _due := false
var _clock := -1.0
var _dye := 0.0
var _load := 0.0
var _outline := 0.0
var _leaders: Array[PackedVector2Array] = []
var _marks: Array[Dictionary] = []
var _drops: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _picture := ColorRect.new()
var _picture_paint := ShaderMaterial.new()
var _burst := ColorRect.new()
var _burst_paint := ShaderMaterial.new()
var _dial := Control.new()
var _heard: Array[String] = []
var _rng := RandomNumberGenerator.new()


func setup(hoist: Hoist) -> void:
	_hoist = hoist
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var read: Variant = JsonIO.read(FX_PATH)["data"]
	if read is Dictionary:
		_specs = (read as Dictionary).get("bonds", {})
	_picture_paint.shader = PRINT
	_burst_paint.shader = BURST
	for pair: Array in [[_picture, _picture_paint], [_burst, _burst_paint]]:
		var sheet: ColorRect = pair[0]
		var paint: ShaderMaterial = pair[1]
		paint.set_shader_parameter("fibre", FIBRE)
		sheet.material = paint
		sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheet.hide()
	add_child(_picture)
	add_child(_dial)
	add_child(_burst)
	for layer: Control in [_dial, front]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dial.draw.connect(_draw_dial)
	front.draw.connect(_draw_front)


## 책을 펼칠 때 (tower_draft.open): 조합 그림은 이때 읽는다
func dress() -> void:
	_picture_paint.set_shader_parameter("sheet", BookArt.tex(BookArt.BONDS))


## 탑의 가운데 · 컴퍼스의 반지름 · 땅의 높이 · 이름표가 시작하는 자리 (여기부터는 선을 옅게)
func lay(heart: Vector2, reach: float, ground: float, clear: float) -> void:
	_heart = heart
	_reach = reach
	_ground = ground
	_clear = clear
	var extent := Vector2.ONE * reach * 2.06
	_picture.position = heart - extent * 0.5
	_picture.size = extent
	extent = Vector2.ONE * reach * 3.0
	_burst.position = heart - extent * 0.5
	_burst.size = extent


## 도면의 탑이 이루는 조합. hung = 아직 매달려 있다 (잉크 선으로만 비친다)
func follow(id: String, hung: bool) -> void:
	_next = id if Effects.SETS.has(id) else ""
	_hung = hung
	if _next == "" or (hung and not _due):
		hush()


## 조합을 막 이루었다: 부품이 다 맞물리면 연출을 시작한다
func cue(id: String) -> void:
	follow(id, false)
	_due = _next != ""


func playing() -> bool:
	return _due or _clock >= 0.0


## 그만둔다 (다른 것을 골랐을 때). 찍힌 그림은 남는다
func hush() -> void:
	if not playing():
		return
	_due = false
	_clock = -1.0
	_burst.hide()
	_marks.clear()
	_bolts.clear()
	_hoist.shine(0.0, edge)
	for cue_name: String in _heard:
		Sfx.stop(cue_name)
	_heard.clear()
	front.queue_redraw()


## 이름이 종이에 적히는 만큼 (0..1.0, 터지는 순간부터). 연출이 없으면 1
func written() -> float:
	if _due:
		return 0.0
	return 1.0 if _clock < 0.0 else clampf((_clock - STRIKE_AT) / 0.30, 0.0, 1.0)


## 이름 아래 붓 자국이 그어진 만큼과 남은 짙기
func underline() -> Vector2:
	if _clock < STRIKE_AT:
		return Vector2.ZERO
	return Vector2(smoothstep(0.10, 0.42, _clock - STRIKE_AT), 1.0 - smoothstep(LENGTH - 0.35, LENGTH, _clock))


func advance(delta: float, leaders: Array[PackedVector2Array]) -> void:
	_leaders = leaders
	if recipe != _next:
		_load = maxf(0.0, _load - delta / FADE_SEC)
		if _load <= 0.0:
			_change()
	if _due and recipe == _next and _hoist.fitted():
		_due = false
		_clock = 0.0
	if _clock >= 0.0:
		_perform(delta)
	if recipe == _next and recipe != "":
		_settle(delta)
	_fly(delta)
	_dress()


func _change() -> void:
	recipe = _next
	_dye = 0.0
	_outline = 0.0
	if recipe == "":
		return
	var data: Array = Effects.SETS[recipe]
	var index := int(data[0])
	accent = data[1]
	edge = data[2]
	_spec = _specs.get(recipe, {})
	_picture_paint.set_shader_parameter("cell", Vector4(float(index % COLUMNS) / COLUMNS, floorf(float(index) / COLUMNS) / ROWS, 1.0 / COLUMNS, 1.0 / ROWS))
	_burst_paint.set_shader_parameter("deep", accent)
	_burst_paint.set_shader_parameter("bright", edge)
	_burst_paint.set_shader_parameter("way", maxi(0, WAYS.find(str(_spec.get("way", "rise")))))


## 매달린 동안은 선, 맞물리면 물감, 연출이 끝나면 옅게 남는다
func _settle(delta: float) -> void:
	var struck := _clock >= STRIKE_AT
	var waiting := playing() and not struck
	_outline = move_toward(_outline, 0.62, delta * 2.6)
	_load = move_toward(_load, FULL if struck and _clock < LENGTH - 0.5 else QUIET, delta * (6.0 if struck and _clock < 1.0 else 0.9))
	if _hung or waiting:
		_dye = move_toward(_dye, 0.0, delta * 3.0)
	else:
		_dye = move_toward(_dye, 1.0, delta / DYE_SEC)


func _perform(delta: float) -> void:
	var before := _clock
	_clock += delta
	_hoist.shine(clampf((_clock - FLOW_SEC * 0.72) / 0.42, 0.0, 1.0), edge)
	if before < STRIKE_AT and _clock >= STRIKE_AT:
		_strike()
	var second := STRIKE_AT + float(Effects.SETS[recipe][4])
	if before < second and _clock >= second:
		_say(str(Effects.SETS[recipe][5]))
		_scatter(0.6)
	if _clock >= LENGTH:
		_clock = -1.0
		_heard.clear()
		_burst.hide()


func _strike() -> void:
	_say(str(Effects.SETS[recipe][3]))
	_hoist.thump()
	Profile.vibrate_hit()
	_scatter(1.0)
	for i: int in 26:
		var turn := _rng.randf_range(-PI, 0.0)
		var way := Vector2(cos(turn), sin(turn))
		_drops.append({ "at": _heart + way * _reach * 0.42, "way": way * _rng.randf_range(130.0, 380.0) * Vector2(1.0, 1.25), "age": 0.0,
				"life": _rng.randf_range(0.5, 1.0), "size": _rng.randf_range(1.6, 5.2), "tone": accent.lerp(edge, _rng.randf() * 0.6), "floor": _ground + _rng.randf_range(-6.0, 14.0) })


func _say(cue_name: String) -> void:
	if cue_name != "" and Sfx.play(cue_name):
		_heard.append(cue_name)


## 조합마다 다른 조각을 날린다
func _scatter(share: float) -> void:
	var shape := str(_spec.get("mark", "ember"))
	var size_px := float(_spec.get("size", 26.0)) * _reach / 200.0
	if shape == "bolt":
		for i: int in int(5 * share) + 1:
			var turn := _rng.randf_range(-2.9, -0.2)
			_bolts.append({ "to": _heart + Vector2(cos(turn), sin(turn)) * _reach * _rng.randf_range(0.95, 1.18), "age": 0.0, "life": _rng.randf_range(0.20, 0.34), "seed": _rng.randi() })
		shape = "shard"
	for i: int in int(float(_spec.get("count", 22)) * share):
		var turn := TAU * (i + _rng.randf()) / maxf(1.0, float(_spec.get("count", 22)) * share)
		var way := Vector2(cos(turn), sin(turn))
		var mark := { "shape": shape, "move": str(_spec.get("move", "out")), "front": i % 3 == 0, "age": -_rng.randf_range(0.0, 0.16), "life": _rng.randf_range(0.65, 1.15),
				"size": size_px * _rng.randf_range(0.6, 1.25), "tone": accent.lerp(edge, _rng.randf_range(0.0, 0.75)), "spin": _rng.randf_range(-2.4, 2.4), "turn": turn, "phase": _rng.randf() * TAU }
		match str(mark["move"]):
			"rise":
				mark["at"] = Vector2(_heart.x + _rng.randf_range(-0.85, 0.85) * _reach, _ground - _rng.randf_range(0.0, 0.7) * _reach)
				mark["way"] = Vector2(_rng.randf_range(-24.0, 24.0), -_rng.randf_range(120.0, 330.0))
			"turn":
				mark["at"] = _heart
				mark["way"] = Vector2(_reach * _rng.randf_range(0.72, 1.12), _rng.randf_range(1.3, 2.6))
			_:
				mark["at"] = _heart + way * _reach * 0.35
				mark["way"] = way * _rng.randf_range(380.0, 760.0)
		_marks.append(mark)


func _fly(delta: float) -> void:
	if _marks.is_empty() and _drops.is_empty() and _bolts.is_empty():
		return
	for list: Array[Dictionary] in [_marks, _drops, _bolts]:
		for one: Dictionary in list.duplicate():
			one["age"] = float(one["age"]) + delta
			if float(one["age"]) >= float(one["life"]):
				list.erase(one)
	for drop: Dictionary in _drops:
		var at: Vector2 = drop["at"]
		if at.y < float(drop["floor"]):
			var way: Vector2 = drop["way"]
			drop["way"] = way + Vector2(0, 820.0 * delta)
			drop["at"] = at + way * delta
	for mark: Dictionary in _marks:
		var way: Vector2 = mark["way"]
		if float(mark["age"]) < 0.0 or mark["move"] == "turn":
			continue
		mark["at"] = (mark["at"] as Vector2) + way * delta
		if mark["move"] == "rise":
			mark["at"] = (mark["at"] as Vector2) + Vector2(sin(float(mark["age"]) * 5.0 + float(mark["phase"])) * 46.0 * delta, 0)
		else:
			mark["way"] = way * exp(-delta * 4.6)


func _dress() -> void:
	_picture.visible = _load > 0.004 and recipe != ""
	_picture_paint.set_shader_parameter("dye", _dye)
	_picture_paint.set_shader_parameter("power", _load)
	_picture_paint.set_shader_parameter("outline", _outline * minf(1.0, _load / QUIET))
	if _clock >= STRIKE_AT:
		var age := _clock - STRIKE_AT
		var grow := 1.0 - pow(1.0 - minf(1.0, age / GROW_SEC), 3.0)
		_burst.visible = age < STAY_SEC + DRY_SEC
		_burst_paint.set_shader_parameter("age", age)
		_burst_paint.set_shader_parameter("grow", grow * (1.0 + 0.10 * _echo()))
		_burst_paint.set_shader_parameter("left", 1.0 - smoothstep(0.0, DRY_SEC, age - STAY_SEC))
		_burst.modulate.a = lerpf(0.55, 1.0, Calm.light())
		_picture.pivot_offset = _picture.size * 0.5
		_picture.scale = Vector2.ONE * (1.0 + 0.05 * exp(-age * 7.0) * cos(age * 21.0))
	_dial.queue_redraw()
	front.queue_redraw()


## 둘째 울림의 세기
func _echo() -> float:
	return maxf(0.0, 1.0 - absf(_clock - STRIKE_AT - float(Effects.SETS[recipe][4])) / 0.16) if recipe != "" and _clock >= 0.0 else 0.0


## 컴퍼스: 무기에서 나온 붓과 몸체에서 나온 붓이 탑을 반 바퀴씩 두르고, 지나간 자리에 눈금이 남는다
func _draw_dial() -> void:
	if recipe == "" or _load <= 0.004:
		return
	var shown := minf(1.0, _load / QUIET)
	var round_ := 1.0
	var fresh := 0.0
	if playing():
		round_ = 0.0 if _due else smoothstep(RING_AT, STRIKE_AT - 0.03, _clock)
		fresh = 1.0 - smoothstep(STRIKE_AT + 0.5, LENGTH, _clock)
	var tight := 1.0 - 0.035 * smoothstep(STRIKE_AT - 0.14, STRIKE_AT, _clock) * (1.0 - smoothstep(STRIKE_AT, STRIKE_AT + 0.05, _clock)) + 0.03 * _echo()
	var radius := _reach * 1.05 * tight
	for i: int in 96:
		var part := fmod(i / 48.0, 1.0)
		if part > round_:
			continue
		var way := Vector2.from_angle(-PI * 0.5 + TAU * i / 96.0)
		var at := _heart + way * radius
		var tall := 11.0 if i % 8 == 0 else 5.0
		_dial.draw_line(at + way * 3.0, at + way * (3.0 + tall), Color(LINE, (0.30 + 0.35 * fresh) * shown * _open(at)), 1.6 if i % 8 == 0 else 1.0, true)
	for half: int in 2:
		var from := -PI * 0.5 + PI * half
		var tone := accent if half == 0 else accent.lerp(edge, 0.45)
		_ribbon(from, PI * round_, radius, lerpf(1.3, 7.5, fresh), tone.lerp(LINE, 0.55 * (1.0 - fresh)), shown * lerpf(0.42, 0.95, fresh))
		if round_ > 0.0 and round_ < 1.0:
			_dial.draw_circle(_heart + Vector2.from_angle(from + PI * round_) * radius, 7.5, tone, true, -1.0, true)
	var age := _clock - STRIKE_AT
	if age > 0.0 and age < 0.5:
		var out := 1.0 - pow(1.0 - age / 0.5, 2.6)
		_dial.draw_arc(_heart, radius * (1.0 + 0.42 * out), 0.0, TAU, 72, Color(accent, 0.7 * (1.0 - out)), 1.0 + 7.0 * (1.0 - out), true)


## 이름표가 있는 쪽은 선이 옅어진다 (글을 읽을 수 있게)
func _open(at: Vector2) -> float:
	return 1.0 - 0.86 * smoothstep(_clear - 26.0, _clear + 20.0, at.x)


## 붓 자국 같은 띠: 굵기가 고르지 않고 끝이 가늘다
func _ribbon(from: float, sweep: float, radius: float, wide: float, tone: Color, alpha: float) -> void:
	if sweep <= 0.02 or alpha <= 0.004:
		return
	var steps := maxi(3, int(sweep * 22.0))
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for i: int in steps + 1:
		var k := float(i) / steps
		var turn := from + sweep * k
		var way := Vector2.from_angle(turn)
		var girth := wide * (0.62 + 0.24 * sin(turn * 7.0 + from) + 0.14 * sin(turn * 17.0)) * minf(1.0, minf(k, 1.0 - k) * 9.0 + 0.18) * 0.5
		var at := _heart + way * radius
		points.append(at + way * girth)
		points.append(at - way * girth)
		var ink := Color(tone, alpha * _open(at))
		colors.append(ink)
		colors.append(ink)
		if i > 0:
			var n := i * 2
			order.append_array(PackedInt32Array([n - 2, n - 1, n, n - 1, n + 1, n]))
	RenderingServer.canvas_item_add_triangle_array(_dial.get_canvas_item(), order, points, colors)


func _draw_front() -> void:
	if _clock >= 0.0:
		for i: int in _leaders.size():
			_draw_flow(_leaders[i], accent if i == 0 else accent.lerp(edge, 0.45))
	for drop: Dictionary in _drops:
		var left := 1.0 - float(drop["age"]) / float(drop["life"])
		front.draw_circle(drop["at"], float(drop["size"]) * (0.5 + 0.5 * left), Color(drop["tone"], minf(1.0, left * 2.4)), true, -1.0, true)
	for mark: Dictionary in _marks:
		_draw_mark(mark)
	for bolt: Dictionary in _bolts:
		_draw_bolt(bolt)


## 이름표에서 탑까지 물감이 흐른다. 닿은 뒤에는 천천히 마른다
func _draw_flow(path: PackedVector2Array, tone: Color) -> void:
	var gone := smoothstep(STRIKE_AT, STRIKE_AT + 0.7, _clock)
	if gone >= 1.0 or path.size() < 2:
		return
	var total := 0.0
	for i: int in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var run := total * smoothstep(0.0, FLOW_SEC, _clock)
	var done := PackedVector2Array([path[0]])
	for i: int in path.size() - 1:
		var step := path[i].distance_to(path[i + 1])
		if run <= step:
			done.append(path[i].lerp(path[i + 1], run / maxf(0.01, step)))
			break
		done.append(path[i + 1])
		run -= step
	front.draw_polyline(done, Color(tone, 0.92 * (1.0 - gone)), 4.6 * (1.0 - 0.5 * gone), true)
	front.draw_circle(done[-1], 6.5 * (1.0 - gone), Color(tone, 1.0 - gone), true, -1.0, true)


func _draw_mark(mark: Dictionary) -> void:
	var age := float(mark["age"])
	if age <= 0.0:
		return
	var k := age / float(mark["life"])
	var fade := smoothstep(0.0, 0.10, k) * (1.0 - smoothstep(0.62, 1.0, k))
	var at: Vector2 = mark["at"]
	var way: Vector2 = mark["way"]
	var angle := way.angle()
	match str(mark["move"]):
		"turn":
			var swing := float(mark["turn"]) + way.y * (1.0 - pow(1.0 - k, 2.0))
			at = _heart + Vector2.from_angle(swing) * way.x * (0.72 + 0.34 * k)
			angle = swing + PI * 0.5
		"rise":
			angle += sin(age * 5.0 + float(mark["phase"])) * 0.5 + (float(mark["spin"]) * age if mark["shape"] == "leaf" else 0.0)
	if mark["shape"] == "star" or mark["shape"] == "ember":
		angle = float(mark["phase"]) + float(mark["spin"]) * age
	var long := float(mark["size"]) * (1.0 - 0.35 * k)
	var points := PackedVector2Array()
	var raw: Array = SHAPES[mark["shape"]]
	for i: int in range(0, raw.size(), 2):
		points.append(at + (Vector2(float(raw[i]), float(raw[i + 1])) * long).rotated(angle))
	var tone: Color = mark["tone"]
	front.draw_colored_polygon(points, Color(tone, fade * 0.95))
	points.append(points[0])
	front.draw_polyline(points, Color(accent.darkened(0.45), fade * 0.9), 1.5, true)


func _draw_bolt(bolt: Dictionary) -> void:
	var left := 1.0 - float(bolt["age"]) / float(bolt["life"])
	var to: Vector2 = bolt["to"]
	var from := _heart + (to - _heart) * 0.22
	var side := (to - from).normalized().orthogonal()
	var points := PackedVector2Array()
	for i: int in 11:
		var jag := 0.0 if i == 0 or i == 10 else (float(hash(int(bolt["seed"]) + i * 7919) % 100) / 50.0 - 1.0) * _reach * 0.09
		points.append(from.lerp(to, i / 10.0) + side * jag)
	front.draw_polyline(points, Color(accent, 0.40 * left), 13.0, true)
	front.draw_polyline(points, Color(accent.darkened(0.35), left), 4.4, true)
	front.draw_polyline(points, Color(edge.lerp(Color.WHITE, 0.6), left), 1.7, true)
