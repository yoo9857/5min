## 지급이 확인된 보상만 원래 위치에서 수령 내역으로 보낸다. 입력을 막거나 프로필을 바꾸지 않는다.
extends Control

const COIN := preload("res://art/ui/icons/coin.png")
const GEM := preload("res://art/ui/icons/gem.png")
const DRAGON: Dictionary[String, Texture2D] = { "claws": preload("res://art/ui/icons/claw.png"), "scales": preload("res://art/ui/icons/scale.png") }
const GIFT := preload("res://art/ui/shortcuts/event.png")
const LETTER := preload("res://art/ui/shortcuts/mail.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const SPARK := preload("res://art/gacha/spark_star.png")
const GOLD := Color("ffcc59")
const ICE := Color("9cecff")
const DURATION := 1.18

var _age := 0.0
var _origin := Vector2.ZERO
var _target := Vector2.ZERO
var _grand := false
var _mail := false
var _pieces: Array[Texture2D] = []


func start(sheet: Control, source: Vector2, reward: Dictionary, grand: bool, letter: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 2
	var frame: Control = sheet.get_meta("side_frame", sheet)
	var bounds := frame.get_global_rect()
	var end: Control = sheet.get_meta("reward_end") if sheet.has_meta("reward_end") else null
	_target = (end.get_global_rect().get_center() if end != null else frame.get_global_transform() * Vector2(51, 58)) - sheet.global_position
	_origin = source - sheet.global_position
	if not bounds.has_point(source):
		_origin = bounds.get_center() - sheet.global_position
	_grand = grand
	_mail = letter
	if _mail:
		_pieces.append(LETTER)
	else:
		if int(reward.get("coins", 0)) > 0:
			_pieces.append(COIN)
		if int(reward.get("gems", 0)) > 0:
			_pieces.append(GEM)
		for key: String in DRAGON:
			if int(reward.get(key, 0)) > 0:
				_pieces.append(DRAGON[key])
		if _pieces.is_empty() or _has_tickets(reward.get("tickets", "")):
			_pieces.append(GIFT)
	sheet.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_cancel)


static func _has_tickets(value: Variant) -> bool:
	if value is Dictionary:
		for count: Variant in value.values():
			if int(count) > 0:
				return true
		return false
	return value is String and not value.is_empty()


func _cancel() -> void:
	if not is_visible_in_tree():
		queue_free()


func _process(delta: float) -> void:
	_age += delta
	if _age >= DURATION:
		queue_free()
	else:
		queue_redraw()


func _sprite(tex: Texture2D, at: Vector2, diameter: float, tint: Color) -> void:
	var side := Vector2.ONE * diameter
	draw_texture_rect(tex, Rect2(at - side * 0.5, side), false, tint)


func _burst(center: Vector2, t: float, radius: float, count: int) -> void:
	if t < 0.0 or t >= 1.0:
		return
	var spread := 1.0 - pow(1.0 - t, 3.0)
	var alpha := 1.0 - t
	_sprite(GLOW, center, radius * 2.0, Color("fff5b8", 0.8 * alpha))
	if t < 0.46:
		draw_arc(center, maxf(2, radius * 0.57 * spread), 0, TAU, 44, Color("fff6bd", 0.76 * (1 - t / 0.46)), 3.0, true)
	for i: int in count:
		var direction := Vector2.from_angle(i * 2.4 + 0.32)
		var offset := direction * radius * (0.5 + (i % 5) * 0.13)
		var at := center + spread * offset + Vector2.DOWN * t * t * 40.0
		var tone := ICE if i % 4 == 0 else GOLD
		if i % 3 == 0:
			_sprite(SPARK, at, 45 * alpha + 15, Color(tone.lightened(0.42), alpha))
		else:
			var tail := direction * (4.0 + 12.0 * alpha)
			draw_line(at - tail, at, Color(tone, alpha), 3 * alpha + 0.5, true)


func _draw() -> void:
	if _pieces.is_empty():
		return
	_burst(_origin, _age / 0.65, 140 if _grand else 86, 26 if _grand else 13)
	var short := absf(_origin.y - _target.y) < 300
	var count := 1 if _mail else 5 if _grand and not short else 3
	for i: int in count:
		var t := (_age - i * (0.075 if short else 0.050)) / 0.71
		if t <= 0.0 or t >= 1.0:
			continue
		var phase := t * t * (3.0 - 2.0 * t)
		var fan := (i - (count - 1) * 0.5) * (31.0 if short else 54.0)
		var pos := _origin.lerp(_target, phase)
		if short:
			pos.x += (fan - 40.0) * sin(PI * t)
		else:
			var side := _target.x - 45.0
			pos.x = lerpf(side, _origin.x, pow(1.0 - phase, 3.3)) + (_target.x - side) * pow(phase, 5.0)
			pos.x += fan * sin(PI * t) * (1 - phase)
		pos = pos.clamp(Vector2(30, 30), size - Vector2(30, 30))
		var alpha := clampf(minf(t * 10.0, (1.0 - t) * 6.0), 0, 1)
		var art := _pieces[i % _pieces.size()]
		var tone := Color("ff8c8b") if art == GEM else GOLD
		var trail := (_target - _origin).normalized()
		for j: int in 4:
			_sprite(GLOW, pos - trail * (16 + j * 8), 55 - 8 * j, Color(tone, alpha * (0.64 - 0.12 * j)))
		var diameter := (38.0 if _mail else 22.0 if short else 28.0) + 10.0 * sin(PI * t)
		_sprite(GLOW, pos, diameter * 2.2, Color("ffeaba", alpha))
		_sprite(art, pos, diameter, Color(Color.WHITE, alpha))
	_burst(_target, (_age - 0.6) / 0.58, 66, 14)
