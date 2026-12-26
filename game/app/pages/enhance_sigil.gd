## 새 단계의 숫자: 마법진의 룬과 같은 손으로 새긴 글자 (art/fx/rite_digits.png, tools/art/bake_digits.py). 둥근 게임 글꼴은 마법진 앞에서 따로 논다 (사용자 2026-12-26).
## 빛의 펜이 한 글자씩 써 내려가고, 양옆으로 마름모를 단 가는 빛줄이 뻗는다
extends Control

const Omen := preload("res://game/app/radiance_omen.gd")
const SHEET := preload("res://art/fx/rite_digits.png")
const INK := preload("res://game/app/pages/enhance_number.gdshader")
const MIX := preload("res://game/ui/light_mix.gdshader")
const SIGNS := "+0123456789"
const CELL := Vector2(192.0, 264.0)
## 그림 속 글자의 키 (px) · 글자마다의 너비 (키의 몫) · 글자 사이
const CAP := 172.0
const WIDE: Array[float] = [0.689, 0.649, 0.589, 0.679, 0.647, 0.727, 0.659, 0.627, 0.670, 0.610, 0.627]
const GAP := 0.05

var _signs: Array[int] = []
var _cap := 100.0
var _tone := Color.WHITE
var _write := 0.3
var _next := 0.1
var _since := -1.0
var _seen := 1.0
var _rule := Control.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = INK
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rule.show_behind_parent = true
	_rule.material = ShaderMaterial.new()
	(_rule.material as ShaderMaterial).shader = MIX
	_rule.draw.connect(_draw_rule)
	add_child(_rule)


## 이 글자들로 쓸 수 있는 말인가 (표의 글이 바뀌어도 빈 칸이 뜨지 않게 시험이 본다)
static func knows(text: String) -> bool:
	for sign: String in text:
		if not SIGNS.contains(sign):
			return false
	return text != ""


## middle = 글줄의 가운데 (px), cap = 글자의 키 (px), write = 한 글자를 쓰는 초, next = 다음 글자가 뒤따르는 초
func engrave(text: String, middle: Vector2, cap: float, tone: Color, write: float, next: float) -> void:
	_signs.clear()
	for sign: String in text:
		if SIGNS.contains(sign):
			_signs.append(SIGNS.find(sign))
	_cap = cap
	_tone = tone
	_write = write
	_next = next
	size = Vector2(_span(), cap)
	position = middle - size * 0.5
	pivot_offset = size * 0.5
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("number_tone", tone)
	mat.set_shader_parameter("number_write", write)


func _span() -> float:
	var out := 0.0
	for sign: int in _signs:
		out += (WIDE[sign] + GAP) * _cap
	return maxf(1.0, out - GAP * _cap)


## 다 쓰는 데 걸리는 초
func written() -> float:
	return _write + _next * maxi(0, _signs.size() - 1)


## since = 쓰기 시작한 뒤의 초, seen = 보이는 몫
func paint(since: float, seen: float) -> void:
	_since = since
	_seen = seen
	var after := since - written()
	var pulse := exp(-after * 7.0) * Calm.light() if after >= 0.0 else 0.0
	scale = Vector2.ONE * (1.0 + 0.10 * pulse)
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("number_age", since)
	mat.set_shader_parameter("number_seen", seen)
	mat.set_shader_parameter("number_flash", 0.75 * pulse)
	mat.set_shader_parameter("number_sweep", lerpf(-0.6, 1.6, clampf((after - 0.12) / 0.55, 0.0, 1.0)))
	_rule.queue_redraw()


func _draw() -> void:
	var x := 0.0
	var grow := _cap / CAP
	for i: int in _signs.size():
		var sign := _signs[i]
		var wide := WIDE[sign] * _cap
		var middle := Vector2(x + wide * 0.5, _cap * 0.5)
		var cell := Rect2(Vector2(sign % 6, floorf(sign / 6.0)) * CELL, CELL)
		draw_texture_rect_region(SHEET, Rect2(middle - CELL * grow * 0.5, CELL * grow), cell, Color(i * _next, middle.x / size.x, 0.0, 1.0))
		x += wide + GAP * _cap


func _draw_rule() -> void:
	var grown := 1.0 - pow(1.0 - clampf((_since - written() * 0.6) / 0.42, 0.0, 1.0), 3.0)
	if grown <= 0.0:
		return
	var y := _cap * 0.52
	for side: float in [-1.0, 1.0]:
		var from := size.x * 0.5 + side * (size.x * 0.5 + _cap * 0.30)
		var long := _cap * 1.45 * grown
		Omen.light(_rule, Omen.GLOW, Vector2(from + side * long * 0.5, y), Vector2(long * 1.15, _cap * 0.17), _tone, 0.55 * _seen)
		Omen.light(_rule, Omen.GLOW, Vector2(from + side * long * 0.5, y), Vector2(long, _cap * 0.045), _tone.lerp(Color.WHITE, 0.65), 1.7 * _seen)
		_gem(Vector2(from, y), _cap * 0.085 * grown)
		_gem(Vector2(from + side * long * 0.93, y), _cap * 0.045 * grown)


func _gem(at: Vector2, reach: float) -> void:
	var tip := PackedVector2Array([at + Vector2(0, -reach * 1.35), at + Vector2(reach, 0), at + Vector2(0, reach * 1.35), at + Vector2(-reach, 0)])
	var pale := _tone.lerp(Color.WHITE, 0.80) * _seen
	var dusk := _tone * _tone * 0.55 * _seen
	Omen.light(_rule, Omen.GLOW, at, Vector2.ONE * reach * 5.0, _tone, 0.55 * _seen)
	for i: int in 4:
		var face := dusk.lerp(pale, [0.62, 0.0, 0.34, 1.0][i] as float)
		var ink := Color(face.r, face.g, face.b, _seen)
		_rule.draw_primitive(PackedVector2Array([at, tip[i], tip[(i + 1) % 4]]), PackedColorArray([ink, ink, ink]), PackedVector2Array())
