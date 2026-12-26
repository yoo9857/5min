## 의식의 빛줄기: 모일 때는 소용돌이쳐 빨려 들고, 터질 때는 휘어지며 뻗는다. 짧은 막대를 흩뿌리면 임시 그림처럼 보인다 → 지나온 길을 그대로 꼬리로 남긴다.
## 한 판의 빛줄기를 묶음 하나로 그린다: begin() → gather · scatter · fan → paint()
extends RefCounted

## 둥근 빛 한 점: 가운데 줄을 길게 늘여 머리가 밝고 꼬리가 스미는 줄기가 된다
const GLOW := preload("res://art/gacha/spark_dot.png")
const HEAD := 0.78

var _ends := PackedVector2Array()
var _inks := PackedColorArray()
var _uvs := PackedVector2Array()
var _order := PackedInt32Array()


func begin() -> void:
	_ends.clear()
	_inks.clear()
	_uvs.clear()
	_order.clear()


## 더해지는 빛을 그리는 판(light_mix)에 그린다
func paint(on: Control) -> void:
	if not _order.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), _order, _ends, _inks, _uvs, PackedInt32Array(), PackedFloat32Array(), GLOW.get_rid())


func count() -> int:
	return _order.size() / 6


## path = 꼬리 끝부터 머리까지, wide = 머리의 굵기 (px)
func thread(path: PackedVector2Array, wide: float, tone: Color, power: float) -> void:
	var last := path.size() - 1
	if power <= 0.004 or last < 1:
		return
	var first := _ends.size()
	for i: int in last + 1:
		var k := float(i) / last
		var out := (path[mini(i + 1, last)] - path[maxi(i - 1, 0)]).normalized().orthogonal() * wide * lerpf(0.30, 1.0, k)
		var ink := tone.lerp(Color.WHITE, 0.62 * k * k) * power
		var u := 0.5 * k / HEAD if k < HEAD else 0.5 + 0.5 * (k - HEAD) / (1.0 - HEAD)
		for side: int in 2:
			_ends.append(path[i] + out * (side * 2.0 - 1.0))
			_inks.append(Color(ink.r, ink.g, ink.b, 0.0))
			_uvs.append(Vector2(u, side))
		if i < last:
			var a := first + i * 2
			_order.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])


## 둘레의 빛이 소용돌이쳐 한 점으로 빨려 든다: 가까울수록 빨라지고 꼬리가 길어진다
func gather(core: Vector2, unit: float, age: float, count_in: int, tone: Color, force: float) -> void:
	for i: int in count_in:
		var own := fmod(i * 0.618034, 1.0)
		var two := fmod(i * 0.754877, 1.0)
		var life := fmod(age * lerpf(0.55, 0.95, own) + two, 1.0)
		var turn := i * 2.39996
		var spin := lerpf(1.1, 2.3, own) * (1.0 if i % 4 != 0 else -1.0)
		var path := PackedVector2Array()
		for j: int in 10:
			var k := maxf(0.0, life - (0.05 + 0.20 * life) * (1.0 - j / 9.0))
			var out := lerpf(1.1, 2.5, two) * (1.0 - pow(k, 1.9)) * unit
			var way := turn + spin * k * k
			path.append(core + Vector2(cos(way) * out, sin(way) * out * 0.74))
		thread(path, unit * lerpf(0.016, 0.034, two), tone, 1.25 * force * smoothstep(0.0, 0.28, life) * (1.0 - smoothstep(0.90, 1.0, life)))


## 터진 불티: 튀어 나가 공기에 느려지고 떨어지며, 하얗게 달았다가 붉게 식는다
func scatter(hub: Vector2, unit: float, since: float, count_in: int, grade: int, tone: Color) -> void:
	for i: int in count_in:
		var own := fmod(i * 0.618034, 1.0)
		var two := fmod(i * 0.754877 + 0.2, 1.0)
		var life := since / lerpf(0.65, 1.3 + 0.35 * grade, two)
		if life >= 1.0:
			continue
		var way := Vector2.from_angle(-PI * 0.5 + (own - 0.5) * PI * 1.6)
		var speed := (1.6 + 0.85 * grade) * (0.40 + 0.95 * two)
		var path := PackedVector2Array()
		for j: int in 7:
			var t := maxf(0.0, since - lerpf(0.09, 0.17, own) * (1.0 - j / 6.0))
			var gone := (1.0 - exp(-2.6 * t)) / 2.6
			var curl := 0.055 * sin(t * 5.0 + i) * minf(1.0, t * 3.0)
			path.append(hub + (way * speed * gone + way.orthogonal() * curl + Vector2(0.0, 0.62 * t * t)) * unit)
		var flick := 0.72 + 0.28 * sin(since * 19.0 + i * 1.9)
		thread(path, unit * lerpf(0.013, 0.030, own) * (1.0 - 0.45 * life), tone.lerp(Color("c8380e"), smoothstep(0.35, 1.0, life)), 1.5 * pow(1.0 - life, 1.3) * flick)


## 터지는 순간 바깥으로 휘어 뻗는 굵은 빛줄기. 분수처럼 저마다 제 쪽으로 눕는다 (번갈아 휘면 서로 엇갈려 X 자가 된다)
func fan(hub: Vector2, unit: float, since: float, count_in: int, reach: float, tone: Color, power: float) -> void:
	for i: int in count_in:
		var own := fmod(i * 0.618034 + 0.1, 1.0)
		var t := since / lerpf(0.42, 0.72, own)
		if t >= 1.0:
			continue
		var turn := -PI * 0.5 + (float(i) + 0.5 * own - 0.5 * count_in) * PI * 1.25 / count_in
		var bend := lerpf(0.35, 0.75, own) * signf(cos(turn))
		var path := PackedVector2Array()
		for j: int in 14:
			var k := 1.0 - pow(1.0 - clampf(t * 1.15 - 0.50 * (1.0 - j / 13.0), 0.0, 1.0), 2.6)
			path.append(hub + Vector2.from_angle(turn + bend * k * k) * k * reach * lerpf(0.75, 1.15, own) * unit)
		thread(path, unit * lerpf(0.035, 0.075, own) * (1.0 - 0.5 * t), tone, power * pow(1.0 - t, 1.4))
