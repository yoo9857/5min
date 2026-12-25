## 오로라가 한 단계 오르는 순간의 연출: 쓴 만큼의 용의 비늘이 값 자리에서 튀어 올라 용사에게 스며들고(struck), 숨을 고른 뒤 빛이 터진다(bloomed).
## 입력을 막지 않고 규칙도 바꾸지 않는다 (재화는 이미 빠졌다). 창이 닫히면 사라진다
extends Control

signal struck(share: float)
signal bloomed

const SCALE := preload("res://art/ui/icons/scale.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const SPARK := preload("res://art/gacha/spark_star.png")
const RAYS := preload("res://art/gacha/rays_stage.png")
const WAVE := preload("res://art/gacha/shock_ring.png")
const EMBER := Color("ff9a4d")
const FLY := 0.62
const SPREAD_SEC := 0.52
const HUSH := 0.20
const AFTER := 1.7
const TAIL := 9
const SPARKS := 34

var tones: Array[Color] = [Color.WHITE]
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _count := 0
var _landed := 0
var _age := 0.0
var _bloom := -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mix := ShaderMaterial.new()
	mix.shader = preload("res://game/ui/light_mix.gdshader")
	material = mix


func _ready() -> void:
	set_process(false)


## from · to = 이 노드 안의 자리
func start(from: Vector2, to: Vector2, count: int, hues: Array[Color]) -> void:
	_from = from
	_to = to
	_count = maxi(1, count)
	tones = hues
	_landed = 0
	_age = 0.0
	_bloom = -1.0
	show()
	set_process(true)


func is_playing() -> bool:
	return is_processing()


## 터지는 순간으로 건너뛴다 (무대를 누르면)
func skip() -> void:
	if is_processing() and _bloom < 0.0:
		_age = maxf(_age, _length())


func stop() -> void:
	set_process(false)
	hide()


func _length() -> float:
	return SPREAD_SEC * (1.0 if _count > 1 else 0.0) + FLY + HUSH


func _launch(i: int) -> float:
	return SPREAD_SEC * i / maxf(1.0, _count - 1.0)


func _process(delta: float) -> void:
	_age += delta
	while _landed < _count and _age >= _launch(_landed) + FLY:
		_landed += 1
		struck.emit(float(_landed) / _count)
	if _bloom < 0.0 and _age >= _length():
		_bloom = 0.0
		bloomed.emit()
	elif _bloom >= 0.0:
		_bloom += delta
		if _bloom >= AFTER:
			stop()
	queue_redraw()


## 값 자리에서 위로 튀어 올랐다가 부채꼴로 휘어 용사에게
func _path(i: int, t: float) -> Vector2:
	var fan := (i - (_count - 1) * 0.5) / maxf(1.0, _count * 0.5)
	var side := Vector2(150.0 * fan + (46.0 if i % 2 == 0 else -46.0), -120.0 - 34.0 * (i % 3))
	var one := _from + side
	var two := _to + Vector2(190.0 * fan, 70.0 - 46.0 * (i % 2))
	var k := t * t * (3.0 - 2.0 * t)
	return _from.bezier_interpolate(one, two, _to, k)


## 더해지는 빛 (곱해 둔 투명도라 알파 0 = 더하기)
func _light(tex: Texture2D, at: Vector2, extent: Vector2, tone: Color, power: float) -> void:
	draw_texture_rect(tex, Rect2(at - extent * 0.5, extent), false, Color(tone.r * power, tone.g * power, tone.b * power, 0.0))


func _draw() -> void:
	for i: int in _count:
		var t := (_age - _launch(i)) / FLY
		if t <= 0.0:
			continue
		if t >= 1.0:
			_hit(i, (t - 1.0) * FLY)
			continue
		var at := _path(i, t)
		for j: int in range(1, TAIL):
			var back := maxf(0.0, t - j * 0.022)
			_light(GLOW, _path(i, back), Vector2.ONE * (46.0 - j * 4.0), EMBER, 0.34 * (1.0 - float(j) / TAIL))
		_light(GLOW, at, Vector2.ONE * 84.0, EMBER, 0.62)
		var side := lerpf(44.0, 26.0, t)
		var turn := cos(t * 11.0 + i)
		draw_set_transform(at, 0.5 * sin(t * 7.0 + i * 1.7), Vector2(signf(turn) * maxf(0.24, absf(turn)), 1.0))
		draw_texture_rect(SCALE, Rect2(-Vector2.ONE * side * 0.5, Vector2.ONE * side), false)
		draw_set_transform(Vector2.ZERO)
	if _bloom >= 0.0:
		_burst(_bloom)


func _hit(i: int, since: float) -> void:
	var t := since / 0.34
	if t >= 1.0 or _bloom >= 0.0:
		return
	_light(SPARK, _to, Vector2.ONE * lerpf(70.0, 190.0, t), Color("ffe2a8"), (1.0 - t) * 0.8 * Calm.light())
	for j: int in 5:
		var way := Vector2.from_angle(i * 2.1 + j * 1.257)
		_light(GLOW, _to + way * 74.0 * (1.0 - pow(1.0 - t, 2.4)), Vector2.ONE * 20.0 * (1.0 - t), EMBER, 1.0 - t)


func _burst(age: float) -> void:
	var t := age / AFTER
	var fade := pow(1.0 - t, 2.0)
	var grow := 1.0 - pow(1.0 - t, 4.0)
	var glare := Calm.light()
	draw_set_transform(_to, age * 0.35)
	_light(RAYS, Vector2.ZERO, Vector2.ONE * lerpf(260.0, 760.0, grow), tones[0].lerp(Color.WHITE, 0.35), fade * 0.75 * glare)
	draw_set_transform(Vector2.ZERO)
	_light(WAVE, _to, Vector2.ONE * lerpf(60.0, 820.0, grow), tones[1 % tones.size()], fade * 0.9 * glare)
	_light(GLOW, _to, Vector2.ONE * 520.0 * (1.0 - 0.4 * t), Color.WHITE, pow(1.0 - minf(1.0, age / 0.5), 2.0) * glare)
	for i: int in SPARKS:
		var own := fmod(i * 0.618, 1.0)
		var way := Vector2.from_angle(i * 2.39996)
		var at := _to + way * (90.0 + 250.0 * own) * grow + Vector2(sin(age * 3.0 + i) * 8.0, 70.0 * t * t - 40.0 * t)
		var life := clampf((1.0 - t) * 1.6 - own * 0.5, 0.0, 1.0)
		var twinkle := 0.65 + 0.35 * sin(age * 13.0 + i * 1.9)
		_light(SPARK if i % 3 == 0 else GLOW, at, Vector2.ONE * (54.0 if i % 3 == 0 else 20.0) * (0.5 + 0.5 * life), tones[i % tones.size()].lerp(Color.WHITE, 0.3), life * twinkle)
