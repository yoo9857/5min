## 「신의 축복」 의식에 나타나는 그림들: 황금 사자 · 황금 불사조 · 땅의 문장 · 바닥에 퍼지는 빛의 고리. 순서는 radiance_rite 가 정하고 여기서는 그리기만 한다.
## 그리는 곳(on)은 light_mix 재질: 색의 알파 0 = 더해지는 빛, 1 = 보통 그림
extends RefCounted

const LION := preload("res://art/fx/rite_lion.png")
const Puppet := preload("res://game/app/radiance_puppet.gd")
const PHOENIX := preload("res://art/fx/rite_phoenix.png")
const SEAL := preload("res://art/gacha/circle.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const SPARK := preload("res://art/gacha/spark_star.png")
## 사자의 두 눈과 입 (콧등에서, 너비의 배수)
const LION_EYES: Array[Vector2] = [Vector2(-0.075, -0.040), Vector2(0.072, -0.040)]
const LION_MOUTH := Vector2(-0.003, 0.118)
const HOLY := Color("ffd98a")
const TILT := 0.30


## 더해지는 빛 한 점. way = 돌린 각
static func light(on: Control, tex: Texture2D, at: Vector2, extent: Vector2, tone: Color, power: float, way := 0.0) -> void:
	if power <= 0.004:
		return
	on.draw_set_transform(at, way)
	on.draw_texture_rect(tex, Rect2(-extent * 0.5, extent), false, Color(tone.r * power, tone.g * power, tone.b * power, 0.0))
	on.draw_set_transform(Vector2.ZERO)


## 바닥에 누운 빛의 고리: 바깥 가장자리가 또렷하고 안으로 스며든다 (가는 선 하나는 임시 그림처럼 보인다). thick = 스며드는 폭, tilt = 1 이면 똑바로 선 고리
static func hoop(on: Control, at: Vector2, wide: float, thick: float, tone: Color, power: float, turn := 0.0, tilt := TILT) -> void:
	if power <= 0.004 or wide <= 1.0:
		return
	var ends := PackedVector2Array()
	var inks := PackedColorArray()
	var order := PackedInt32Array()
	for i: int in 49:
		var a := TAU * i / 48.0
		var force := power * (0.72 + 0.28 * sin(a * 3.0 + turn)) * (0.80 + 0.20 * sin(a * 7.0 - turn * 1.7)) * (0.72 + 0.28 * sin(a))
		for rung: Array in [[wide + thick * 0.10, 0.0], [wide, 1.0], [wide - thick * 0.16, 0.50], [wide - thick * 0.50, 0.14], [wide - thick, 0.0]]:
			ends.append(at + Vector2(cos(a), sin(a) * tilt) * maxf(0.0, rung[0]))
			var ink := tone.lerp(Color.WHITE, 0.55 * float(rung[1])) * (force * float(rung[1]))
			inks.append(Color(ink.r, ink.g, ink.b, 0.0))
		if i < 48:
			for k: int in 4:
				var b := i * 5 + k
				order.append_array([b, b + 1, b + 5, b + 1, b + 6, b + 5])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), order, ends, inks)


## 불숨이 나오는 입 안의 이글거림
static func maw(on: Control, at: Vector2, unit: float, tone: Color, power: float, beat: float) -> void:
	var lit := power * (0.90 + 0.10 * sin(beat * 31.0) * sin(beat * 19.0))
	light(on, GLOW, at, Vector2(1.05, 0.72) * unit, tone, 0.55 * lit)
	light(on, GLOW, at, Vector2(0.46, 0.30) * unit, Color("ffe2a0"), 0.85 * lit)


## 하늘에 나타나는 황금 사자: 눈이 먼저 켜지고, 불빛 속에서 갈기가 타오르며 드러났다가, 빛으로 풀려 사라진다.
## at = 콧등의 자리, side = 그림의 너비 (px), eyes · seen = 눈 · 몸, roar = 포효, gone = 풀려 사라진 몫
static func lion(on: Control, at: Vector2, side: float, beat: float, eyes: float, seen: float, roar: float, gone: float) -> void:
	var body := seen * (1.0 - smoothstep(0.0, 0.75, gone))
	var wide := side * (1.0 + 0.22 * gone)
	light(on, GLOW, at + Vector2(0.0, side * 0.10), Vector2(2.1, 1.7) * side, Color("ff9f38"), (0.34 * seen + 0.30 * roar) * (1.0 - gone))
	if seen > 0.0 and gone < 1.0:
		for i: int in range(3, 0, -1):
			Puppet.paint(on, LION, Puppet.lion(at - Vector2(0.0, side * 0.022 * i), wide * (1.0 + 0.035 * i), beat - 0.07 * i, roar), Color(1.0, 0.48, 0.12, 0.0) * (0.26 - 0.06 * i) * seen * (1.0 - gone))
		var mesh := Puppet.lion(at, wide, beat, roar)
		var dusk := Color(0.34, 0.22, 0.22).lerp(Color(0.66, 0.54, 0.50), smoothstep(0.35, 1.0, seen)).lerp(Color.WHITE, roar)
		Puppet.paint(on, LION, mesh, Color(dusk.r, dusk.g, dusk.b, 1.0) * body)
		Puppet.paint(on, LION, mesh, Color(1.0, 0.62, 0.24, 0.0) * (0.22 * roar + 0.8 * sin(PI * minf(1.0, gone)) + 0.5 * seen * (1.0 - seen)) * (1.0 - gone * gone))
	for i: int in 2:
		var eye := at + LION_EYES[i] * wide * (1.0 + 0.10 * roar)
		light(on, GLOW, eye, Vector2(0.34, 0.20) * side, Color("ffb648"), eyes * lerpf(0.9, 0.34 + 0.20 * roar, seen) * (1.0 - gone))
		light(on, SPARK, eye, Vector2(0.24, 0.13) * side, Color("fff6d8"), eyes * lerpf(1.0, 0.45 + 0.25 * roar, seen) * (1.0 - gone))


## 불길에서 솟아 날개를 치며 하늘로 오르는 불사조 (낮은 화면에서도 머리가 잘리지 않게 머문다). late = 솟은 뒤의 초, long = 머무는 초
static func phoenix(on: Control, from: Vector2, unit: float, late: float, long: float) -> void:
	if late <= 0.0 or late >= long:
		return
	var seat := _perch(from, unit, late / long)
	var seen := minf(1.0, late / 0.12) * (1.0 - smoothstep(0.80, 1.0, late / long))
	light(on, GLOW, Vector2(seat.x, seat.y), Vector2.ONE * seat.z * 1.7, Color("ff9a2e"), 0.40 * seen)
	for i: int in range(3, 0, -1):
		_bird(on, from, unit, late - 0.055 * i, long, Color(1.0, 0.55, 0.16, 0.0) * (0.30 - 0.07 * i) * seen)
	_bird(on, from, unit, late, long, Color.WHITE * seen)
	_bird(on, from, unit, late, long, Color(1.0, 0.60, 0.26, 0.0) * (0.10 + 1.0 * exp(-late * 7.0)) * seen)
	for i: int in 26:
		var own := fposmod(i * 0.618034, 1.0)
		var life := fposmod(late * 1.7 + own, 1.0)
		var born := late - life * 0.55
		if born <= 0.05:
			continue
		var past := _perch(from, unit, born / long)
		var side := (fposmod(i * 0.754877, 1.0) - 0.5) * 0.92
		var spot := Vector2(past.x + side * past.z + unit * 0.05 * sin(late * 7.0 + i), past.y + (0.08 - 0.30 * absf(side) * sin(_flap(born)) + 0.32 * (0.5 - absf(side))) * past.z + unit * (0.25 * life + 0.45 * life * life))
		light(on, GLOW, spot, Vector2(0.050, 0.075) * unit * (1.0 - 0.7 * life), Color("ffb54a"), 1.5 * (1.0 - life) * seen)


## 불사조의 가슴 자리 (px)와 날개 너비 (z)
static func _perch(from: Vector2, unit: float, t: float) -> Vector3:
	var open := 1.0 - pow(1.0 - clampf(t / 0.30, 0.0, 1.0), 3.0)
	var leave := smoothstep(0.58, 1.0, t)
	var side := unit * lerpf(0.50, 1.90 * clampf(from.y / unit / 1.68, 0.6, 1.0), open) * (1.0 - 0.12 * leave)
	var high := maxf(from.y - unit * (1.24 * open + 0.16 * t), side * 0.40)
	return Vector3(from.x, minf(from.y, high) - unit * 2.6 * leave * leave - 0.045 * side * cos(_flap(t * 1.55)), side)


## 날갯짓의 때: 솟으며 크게 한 번, 머물며 천천히, 떠날 때 다시 세차게
static func _flap(late: float) -> float:
	return -1.3 + late * 7.4 + 1.6 * smoothstep(0.85, 1.5, late)


static func _bird(on: Control, from: Vector2, unit: float, late: float, long: float, ink: Color) -> void:
	if late <= 0.0:
		return
	var seat := _perch(from, unit, late / long)
	var pull := clampf(1.0 - late / 0.35, 0.0, 1.0) + smoothstep(0.58, 0.85, late / long)
	Puppet.paint(on, PHOENIX, Puppet.phoenix(Vector2(seat.x, seat.y), seat.z, _flap(late), pull), ink)


## 땅의 황금 문장: drawn = 둘레를 따라 새겨진 몫 (불씨가 달리며 새긴다), glow = 밝기, seen = 보이는 몫
static func seal(on: Control, hub: Vector2, wide: float, unit: float, drawn: float, glow: float, seen: float) -> void:
	if drawn <= 0.0 or seen <= 0.0:
		return
	var ink := Color(glow, 0.86 * glow, 0.52 * glow, 0.35) * seen
	on.draw_set_transform(hub, 0.0, Vector2(1.0, TILT))
	if drawn > 0.995:
		on.draw_texture_rect(SEAL, Rect2(-Vector2.ONE * wide, Vector2.ONE * wide * 2.0), false, ink)
	elif drawn > 0.02:
		var ends := PackedVector2Array([Vector2.ZERO])
		var uvs := PackedVector2Array([Vector2(0.5, 0.5)])
		var last := maxi(3, roundi(80.0 * drawn))
		for i: int in last + 1:
			var way := Vector2.from_angle(-PI * 0.5 + TAU * drawn * i / last)
			ends.append(way * wide)
			uvs.append(Vector2(0.5, 0.5) + way * 0.5)
		on.draw_colored_polygon(ends, ink, uvs, SEAL)
	on.draw_set_transform(Vector2.ZERO)
	if drawn < 1.0:
		for j: int in 14:
			var turn := -PI * 0.5 + TAU * maxf(0.0, drawn - j * 0.012)
			var at := hub + Vector2(cos(turn), sin(turn) * TILT) * wide * 0.955
			light(on, GLOW, at - Vector2(0.0, unit * 0.012 * j), Vector2.ONE * unit * (0.24 - 0.014 * j), HOLY, 0.7 * (1.0 - j / 14.0))
		light(on, SPARK, hub + Vector2.from_angle(-PI * 0.5 + TAU * drawn) * Vector2(1.0, TILT) * wide * 0.955, Vector2.ONE * unit * 0.55, Color.WHITE, 1.0)
