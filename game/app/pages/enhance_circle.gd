## 강화의 마법진: 바깥 고리 → 룬의 고리 → 가운데 별이 한 획씩 새겨진다. 획은 빠르게 돌다가 닫히기 직전에 머뭇거리고, 박동과 함께 딱 닫힌다 (stroke): 거의 다 된 것을 기다리게 하는 것이 이 연출의 맛이다.
## 바닥에 누운 진(ground)과 용사의 뒤에 선 진(stand)이 서로 거꾸로 돌며 함께 그려지고, 닫힌 고리는 떠올라 용사를 훑고 지나가며 (echo), 룬 글자들이 떠올라 맴돌다 가슴으로 빨려 든다 (runes). 그림은 소환의 룬 마법진 세 겹 (art/gacha/circle_*.png)
extends RefCounted

const Background := preload("res://core/background.gd")
const Omen := preload("res://game/app/radiance_omen.gd")
const Threads := preload("res://game/app/radiance_threads.gd")
const SHADER := preload("res://game/ui/enhance_circle.gdshader")
const PICS: Array[String] = ["res://art/gacha/circle_outer.png", "res://art/gacha/circle_mid.png", "res://art/gacha/circle_core.png"]
## 겹마다 펜이 도는 반지름 (그림 반 폭의 배수)
const PEN: Array[float] = [0.865, 0.735, 0.445]
const TILT := 0.30
## 그림 속 고리의 가운데 (너비의 몫): 그림의 한가운데와 조금 어긋나 있어, 맞추지 않으면 돌 때 비틀거린다
const HEART: Array[Vector2] = [Vector2(0.4941, 0.4805), Vector2(0.4961, 0.4863), Vector2(0.4990, 0.5000)]
## 겹마다의 크기: 그림대로 겹치면 가운데 고리가 바깥 고리의 룬을 덮는다 → 차례로 안에 들어앉게
const FIT: Array[float] = [1.0, 0.87, 0.80]
## 한 글자씩 오린 룬 (tools/art/cut_puppets.py)
const RUNES := preload("res://art/fx/rite_runes.png")
## 머뭇거리기 시작하는 때와 그때까지 그은 몫 · 닫히기 직전의 몫. 마지막 획은 더 일찍부터 오래 머뭇거린다
const SLOW := Vector2(0.42, 0.80)
const LAST_SLOW := Vector2(0.34, 0.76)
const BRINK := 0.965
## 떠오른 고리가 머리 위까지 오르는 초 · 룬이 떠오르는 초
const SCAN := 0.62
const FLOAT := 0.70


## 마법진 한 겹
class Ring extends Control:
	var tex: Texture2D
	var hub := Vector2.ZERO
	var wide := 1.0
	var tilt := 1.0
	var spin := 0.0
	var heart := Vector2(0.5, 0.5)


	## 크기가 0 이면 화면이 다가갈 때 엔진이 이 판을 통째로 빼먹는다 → 부모만큼 키운다
	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		material = ShaderMaterial.new()
		(material as ShaderMaterial).shader = SHADER
		show_behind_parent = true


	func _draw() -> void:
		if tex != null:
			draw_set_transform_matrix(Transform2D(Vector2(cos(spin), sin(spin) * tilt), Vector2(-sin(spin), cos(spin) * tilt), hub))
			draw_texture_rect(tex, Rect2(-heart * wide * 2.0, Vector2.ONE * wide * 2.0), false)


static var _shelf: Dictionary = {}

var ground: Array[Ring] = []
var stand: Array[Ring] = []
## 떠오른 고리의 뒤 반쪽 · 앞 반쪽
var echo_far: Array[Ring] = []
var echo_near: Array[Ring] = []
## 끝에 문처럼 열리는 고리 · 그 안이 열린 반지름 (px)
var gate := Ring.new()
var opened := 0.0
var _way_out := 0.0
var _far := 1000.0
var _tone := Color.WHITE
var _reach := Vector2.ONE


func _init() -> void:
	for row: Array[Ring] in [ground, stand, echo_far, echo_near]:
		for i: int in PICS.size():
			var ring := Ring.new()
			ring.tex = _pic(PICS[i])
			ring.heart = HEART[i]
			(ring.material as ShaderMaterial).set_shader_parameter("circle_heart", HEART[i])
			row.append(ring)
	gate.tex = ground[0].tex
	gate.heart = HEART[0]
	(gate.material as ShaderMaterial).set_shader_parameter("circle_heart", HEART[0])


## 용사 화면을 여는 동안 뒤에서 읽어 둔다: 의식을 시작한 뒤에 읽으면 진이 그려지는 동안 비어 있다
static func prefetch() -> void:
	for path: String in PICS:
		if not _shelf.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			Background.read(path, "Texture2D")


## 로비를 떠날 때: 읽어 둔 것 · 부탁해 놓고 쓰지 않은 것을 모두 놓는다 (안 놓으면 전투까지 들고 간다)
static func let_go() -> void:
	_shelf.clear()
	for path: String in PICS:
		Background.take(path)


static func _pic(path: String) -> Texture2D:
	if not _shelf.has(path):
		var reading := ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
		_shelf[path] = ResourceLoader.load_threaded_get(path) if reading else load(path)
	return _shelf[path] as Texture2D


## room = 화면의 너비 (px): 좁은 화면에서는 진이 화면을 넘지 않게 줄인다
func dress(tone: Color, standing: bool, room: float) -> void:
	_tone = tone
	_reach = Vector2(room * 0.53, room * 0.49)
	for row: Array[Ring] in [ground, stand, echo_far, echo_near]:
		for ring: Ring in row:
			ring.visible = standing or row != stand
			(ring.material as ShaderMaterial).set_shader_parameter("circle_tone", tone)
	(gate.material as ShaderMaterial).set_shader_parameter("circle_tone", tone)
	for i: int in PICS.size():
		(echo_far[i].material as ShaderMaterial).set_shader_parameter("circle_side", -1.0)
		(echo_near[i].material as ShaderMaterial).set_shader_parameter("circle_side", 1.0)


static func _way(layer: int, stands: bool) -> float:
	return (1.0 if layer != 1 else -1.0) * (-1.0 if stands else 1.0)


## 한 획의 진행 0 ~ 1: from 에 긋기 시작해 to 에 닫힌다
static func stroke(age: float, from: float, to: float, last: bool) -> float:
	var x := clampf((age - from) / maxf(0.01, to - from), 0.0, 1.0)
	var slow := LAST_SLOW if last else SLOW
	if x < slow.x:
		return slow.y * (1.0 - pow(1.0 - x / slow.x, 2.2))
	if x < 0.93:
		return lerpf(slow.y, BRINK, (x - slow.x) / (0.93 - slow.x))
	return lerpf(BRINK, 1.0, pow((x - 0.93) / 0.07, 2.0))


## 바닥의 진의 너비 (반, px)
func span(unit: float) -> float:
	return minf(1.72 * unit, _reach.x)


## 문이 열리는 동안: 뒤에 선 바깥 고리가 화면 밖까지 커지고, 그 안쪽이 열린다. from ~ to = 때 (초)
func unlock(from: float, to: float, age: float, room: float) -> void:
	_way_out = clampf((age - from) / maxf(0.01, to - from), 0.0, 1.0)
	_far = room


## drawn = 겹마다 그은 몫, closed = 겹마다 닫힌 뒤의 초, since = 터진 뒤의 초, spin = 돈 각, tight = 조여든 몫, gone = 스러진 몫
## yielding = 뒤에 선 진이 용에게 자리를 내주고 어두워진 몫
func paint(foot: Vector2, unit: float, drawn: Array[float], closed: Array[float], since: float, spin: float, tight: float, gone: float, yielding: float) -> void:
	var wide := Vector2(span(unit), minf(1.30 * unit, _reach.y))
	var blown := 1.0 - exp(-maxf(0.0, since) * 3.2)
	for layer: int in PICS.size():
		var flash := exp(-closed[layer] * 6.0) if closed[layer] >= 0.0 else 0.0
		if since >= 0.0:
			flash = exp(-since * 3.6)
		var turn := spin * ([0.55, 0.80, 1.25][layer] as float)
		_lay(ground[layer], foot, TILT, wide.x * FIT[layer] * (1.0 - 0.10 * tight + 0.10 * blown), turn * _way(layer, false), _way(layer, false), drawn[layer], flash, 1.0 + 0.5 * tight, 1.0 - gone)
		_lay(stand[layer], foot - Vector2(0.0, unit * 0.98), 1.0, wide.y * FIT[layer] * (1.0 - 0.08 * tight + 0.06 * blown), turn * _way(layer, true), _way(layer, true), drawn[layer], flash * (1.0 - yielding), 0.62 + 0.4 * tight, (1.0 - gone) * (1.0 - 0.62 * yielding))
		if layer == 0:
			_swing(foot - Vector2(0.0, unit * 0.98), wide.y, stand[0].spin)
		var up := closed[layer] / SCAN if since < 0.0 else (since - 0.09 * layer) / (SCAN * 1.25)
		for ring: Ring in [echo_far[layer], echo_near[layer]]:
			ring.visible = up > 0.0 and up < 1.0
			if ring.visible:
				var climb := 1.0 - pow(1.0 - up, 1.8)
				_lay(ring, foot - Vector2(0.0, unit * 1.75 * climb), TILT, wide.x * ([0.62, 0.72, 1.05][layer] as float) * (1.0 - 0.22 * climb if since < 0.0 else 1.0 + 0.35 * climb), turn * _way(layer, false) * 1.6, 1.0, 1.0, 0.5 * (1.0 - up), 1.0, pow(1.0 - up, 1.3) * 0.9)


## 고리 안쪽 (그림 너비의 0.32) 까지 열리고 나면 고리와 함께 커진다
func _swing(hub: Vector2, wide: float, spin: float) -> void:
	gate.visible = _way_out > 0.0 and _way_out < 1.0
	if not gate.visible:
		opened = 0.0
		return
	var corner := maxf(Vector2(maxf(hub.x, _far - hub.x), hub.y).length(), hub.y * 1.6)
	var grown := wide + (corner / 0.62 - wide) * pow(_way_out, 2.6)
	opened = 0.635 * grown * smoothstep(0.0, 0.42, _way_out)
	_lay(gate, hub, 1.0, grown, spin - 2.4 * _way_out * _way_out, -1.0, 1.0, 0.55 * sin(PI * _way_out), 1.0, smoothstep(0.0, 0.12, _way_out))


func _lay(ring: Ring, hub: Vector2, tilt: float, wide: float, spin: float, way: float, drawn: float, flash: float, glow: float, seen: float) -> void:
	ring.hub = hub
	ring.tilt = tilt
	ring.wide = wide
	ring.spin = spin
	for pair: Array in [["circle_drawn", drawn], ["circle_way", way], ["circle_spin", spin], ["circle_flash", flash * Calm.light()], ["circle_glow", glow], ["circle_seen", seen]]:
		(ring.material as ShaderMaterial).set_shader_parameter(pair[0], pair[1])
	ring.queue_redraw()


## 룬 글자들: 가운데 겹이 닫히면 바닥에서 하나씩 떠올라 용사의 둘레를 맴돌고, 정적에는 가슴으로 빨려 들고, 터지면 흩날린다
func runes(on: Control, unit: float, core: Vector2, closed: Array[float], hush: float, since: float, age: float, leave: float) -> void:
	for i: int in 12:
		var up := clampf((closed[1] - 0.045 * i) / FLOAT, 0.0, 1.0)
		if up <= 0.0:
			continue
		var turn := i * TAU / 12.0
		var walk := turn + ground[1].spin + 0.9 * up * age
		var rise := 1.0 - pow(1.0 - up, 2.4)
		var from := ground[1].hub + Vector2(sin(walk), -cos(walk) * TILT) * ground[1].wide * 0.62
		var float_at := ground[1].hub + Vector2(sin(walk) * 0.92, -cos(walk) * 0.92 * TILT - 0.42 - 0.75 * fmod(i * 0.618034, 1.0) + 0.04 * sin(age * 3.0 + i)) * unit
		var at := from.lerp(float_at, rise)
		var near := -cos(walk)
		var size := unit * lerpf(0.17, 0.27, rise) * (1.0 + 0.18 * near)
		var power := smoothstep(0.0, 0.25, up) * (0.72 + 0.28 * near) * leave
		if since < 0.0:
			var pulled := smoothstep(0.03 * i, 0.55 + 0.035 * i, hush)
			at = at.lerp(core, pulled * pulled)
			size *= 1.0 - 0.75 * pulled
			power *= 1.0 + 0.8 * pulled
		else:
			var fly := 1.0 - exp(-since * 3.0)
			var away := Vector2.from_angle(i * 2.39996 + 0.6)
			at = core + Vector2(away.x, away.y * (0.30 if away.y > 0.0 else 0.78)) * unit * lerpf(0.55, 1.75 + 0.5 * fmod(i * 0.754877, 1.0), fly) - Vector2(0.0, 0.28 * since * unit)
			size *= 1.15
			power *= pow(1.0 - clampf(since / 1.3, 0.0, 1.0), 1.4) * smoothstep(0.0, 0.10, since)
		Omen.light(on, Omen.GLOW, at, Vector2.ONE * size * 2.1, _tone, 0.42 * power)
		var ink := _tone.lerp(Color.WHITE, 0.45) * (1.35 * power)
		on.draw_set_transform(at, 0.16 * sin(age * 1.7 + i))
		on.draw_texture_rect_region(RUNES, Rect2(-Vector2.ONE * size * 0.5, Vector2.ONE * size), Rect2(i % 4 * 128.0, floorf(i / 4.0) * 128.0, 128.0, 128.0), Color(ink.r, ink.g, ink.b, 0.0))
		on.draw_set_transform(Vector2.ZERO)


## 획의 끝에서 달리는 빛의 펜: 지나온 획을 꼬리로 끌고 불똥을 흘린다
func pens(on: Control, threads: Threads, unit: float, drawn: Array[float], age: float) -> void:
	for i: int in PICS.size() * (2 if stand[0].visible else 1):
		var layer := i % PICS.size()
		var part := drawn[layer]
		if part <= 0.0 or part >= 1.0:
			continue
		var ring := ground[layer] if i < PICS.size() else stand[layer]
		var way := _way(layer, i >= PICS.size())
		var trail := PackedVector2Array()
		for j: int in 14:
			var turn := TAU * maxf(0.0, part - 0.13 * (1.0 - j / 13.0)) * way
			trail.append(ring.hub + Vector2(sin(turn), -cos(turn) * ring.tilt) * ring.wide * PEN[layer])
		var at := trail[-1]
		var power := 0.7 if i >= PICS.size() else 1.0
		threads.thread(trail, unit * 0.075, _tone, 1.5 * power)
		Omen.light(on, Omen.GLOW, at, Vector2.ONE * unit * 0.46, _tone, 0.8 * power)
		Omen.light(on, Omen.GLOW, at, Vector2.ONE * unit * 0.15, Color("fff4d6"), 1.4 * power)
		Omen.light(on, Omen.SPARK, at, Vector2.ONE * unit * (0.34 + 0.06 * sin(age * 40.0)), Color.WHITE, 0.8 * power, age * 2.0)
		var from := trail[-3]
		for k: int in 6:
			var own := fmod(k * 0.618034, 1.0)
			var life := fmod(age * lerpf(2.2, 3.4, own) + own * 7.0, 1.0)
			var fly := (at - from).normalized().rotated((own - 0.5) * 2.4 + PI) * unit * 0.34 * life
			var spot := at + fly + Vector2(0.0, unit * 0.22 * life * life)
			threads.thread(PackedVector2Array([spot - fly * 0.35, spot - fly * 0.15, spot]), unit * 0.020, _tone, 1.4 * power * (1.0 - life))
