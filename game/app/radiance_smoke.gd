## 의식의 연기: 불숨이 끝난 입가 · 불이 부딪혀 번진 바닥 · 꺼지는 불기둥에서 뭉게뭉게 피어올라, 불이 뚝 끊기지 않고 연기로 풀리게 한다.
## 그림 한 장 = 한 뭉치의 일생 (art/fx/fire_smoke.png, tools/art/bake_smoke.py). 장면마다 begin() → ring · plume → finish()
extends RefCounted

const Blaze := preload("res://game/app/radiance_blaze.gd")
const SHADER := preload("res://game/ui/radiance_smoke.gdshader")
const PIC := "res://art/fx/fire_smoke.png"
const TILT := 0.30

var behind := Blaze.Sheet.new(load(PIC) as Texture2D)
var front := Blaze.Sheet.new(load(PIC) as Texture2D)
## 앞의 연기가 비켜 가는 자리 (x · y = 가운데, z = 반지름, px): 얼굴을 덮지 않게
var shy := Vector3.ZERO
## 뒤의 연기까지 비켜 가는 자리 (같은 꼴): 용의 얼굴
var bare := Vector3.ZERO
## 연기를 통째로 미는 힘: x · y = 가운데 (px), z = 밀려난 몫 (0 보다 작으면 가운데로 빨려 든다)
var blast := Vector3.ZERO
## 연기 전체가 보이는 몫
var veil := 1.0
var _mat := ShaderMaterial.new()


func _init() -> void:
	_mat.shader = SHADER
	for sheet: Blaze.Sheet in [behind, front]:
		sheet.material = _mat
		sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## lit = 밑에서 받는 빛의 세기 (마법진처럼 바닥이 빛나는 곳). 그 빛의 색을 머금어 둘레의 빛과 섞여도 탁해지지 않는다
func dress(tone: Color, lit := 0.0) -> void:
	_mat.set_shader_parameter("smoke_fire", tone)
	_mat.set_shader_parameter("smoke_lit", lit)
	if lit > 0.0:
		_mat.set_shader_parameter("smoke_dusk", Color(0.25, 0.20, 0.22).lerp(tone * 0.40, 0.30))
		_mat.set_shader_parameter("smoke_pale", tone.lerp(Color(0.96, 0.93, 0.95), 0.62) * 0.90)


func begin() -> void:
	behind.strips.clear()
	front.strips.clear()


func finish() -> void:
	behind.queue_redraw()
	front.queue_redraw()


## 보이지 않게 한 번 그려 둔다 (radiance_blaze.warm)
func warm() -> void:
	begin()
	for near: bool in [false, true]:
		_puff(Vector2.ONE * 4.0, 4.0, 0.5, 0.0, 0.0, near, 1.0)
	finish()


## 바닥을 훑고 간 불이 연기로 풀린다: 바깥으로 밀려 나가며 부풀고 천천히 뜬다. reach = 번지는 거리 (키의 배수), since = 터진 뒤의 초
func ring(hub: Vector2, unit: float, reach: float, since: float, count: int, thick: float) -> void:
	for i: int in count:
		var own := fmod(i * 0.618034, 1.0)
		var two := fmod(i * 0.754877 + 0.3, 1.0)
		var past := since - 0.10 - 0.26 * two
		var life := past / lerpf(1.1, 1.9, own)
		if life <= 0.0 or life >= 1.0:
			continue
		var turn := TAU * (i + 0.6 * own) / count
		var out := (0.30 + reach * lerpf(0.72, 1.10, two) * (1.0 - exp(-past * 3.4))) * unit
		var at := hub + Vector2(cos(turn) * out, sin(turn) * out * TILT - (0.10 + 0.42 * life) * unit)
		_puff(at, lerpf(0.85, 1.75, life) * lerpf(0.8, 1.2, own) * unit, life, exp(-past * 3.2), thick, sin(turn) > 0.0, 1.0 if i % 2 == 0 else -1.0)


## 한 자리에서 잇따라 피어오르는 연기. tall = 나오는 자리가 위로 이어진 길이, spread = 옆으로 흩어지는 폭 (키의 배수), size = 뭉치의 크기 (키의 배수), apart = 양옆으로 떨어져 나오는 거리 (입의 양 끝: 가운데서 나오면 얼굴을 덮는다)
func plume(from: Vector2, unit: float, since: float, count: int, tall: float, spread: float, size: float, thick: float, near: bool, apart := 0.0) -> void:
	for i: int in count:
		var own := fmod(i * 0.618034 + 0.2, 1.0)
		var past := since - 0.42 * i / count
		var life := past / lerpf(1.0, 1.6, own)
		if life <= 0.0 or life >= 1.0:
			continue
		var side := 1.0 if i % 2 == 0 else -1.0
		var drift := side * apart + side * spread * lerpf(0.35, 1.0, own) * (1.0 - exp(-past * 2.2)) + 0.05 * sin(past * 3.0 + i)
		var at := from + Vector2(drift, -tall * i / count - 0.55 * past * (1.0 - 0.25 * life)) * unit
		_puff(at, size * lerpf(0.65, 1.7, life) * lerpf(0.85, 1.15, own) * unit, life, 0.8 * exp(-past * 3.0), thick, near, side)


## 길을 따라 달리는 머리가 연기를 토하며 지나간다: 뭉치는 토한 자리에 남아 부풀고 삭는다. head(때) = 그때 머리의 자리 (x · y = px, z = 깊이), from ~ to = 토하는 동안 (초), wide = 다 부푼 크기 (px)
## 뭉치의 간격은 때가 아니라 거리로 잡는다: 때로 잡으면 빨리 달리는 데서 구슬처럼 끊긴다. 뭉치는 달리는 쪽으로 길게 늘여 흐르게 하고, 조금씩 돌려 놓아 같은 그림이 줄지어 보이지 않게 한다
func trail(head: Callable, age: float, from: float, to: float, wide: float, thick: float) -> void:
	const LIVE := 0.92
	const STEP := 1.0 / 120.0
	var gap := wide * 0.095
	var last: Vector3 = head.call(from)
	var walked := gap
	var i := 0
	var born := from
	while born <= minf(to, age):
		var spot: Vector3 = head.call(born)
		var step := Vector2(spot.x - last.x, spot.y - last.y)
		walked += step.length()
		last = spot
		if walked >= gap:
			walked = 0.0
			i += 1
			var life := (age - born) / LIVE
			if life > 0.0 and life < 1.0:
				var own := fmod(i * 0.618034, 1.0)
				var two := fmod(i * 0.754877, 1.0)
				var out := Vector2(spot.x, spot.y) + Vector2((own - 0.5) * 0.34, (two - 0.5) * 0.20 - 0.24 * life) * wide * (0.35 + life)
				_puff(out, wide * lerpf(0.55, 1.15, pow(life, 0.7)) * lerpf(0.82, 1.18, two), lerpf(0.26, 0.97, life), 0.85 * exp(-life * 3.2), thick, spot.z > 0.0, 1.0 if i % 2 == 0 else -1.0, step.angle() + (own - 0.5) * 1.1 + (PI if two > 0.5 else 0.0), lerpf(1.75, 1.15, life))
		born += STEP


## 입에서 뿜는 연기: 원뿔로 벌어지며 내려가 바닥에 부딪혀 옆으로 퍼진다. from ~ to = 뿜는 동안 (초), wide = 벌어진 폭 (px)
func breath(mouth: Vector2, floor_at: Vector2, age: float, from: float, to: float, wide: float, thick: float) -> void:
	const GAP := 0.026
	const LIVE := 1.25
	for i: int in int((to - from) / GAP) + 1:
		var past := age - from - i * GAP
		if past <= 0.0 or past >= LIVE:
			continue
		var own := fmod(i * 0.618034, 1.0) - 0.5
		var down := minf(1.0, past / 0.42)
		var fall := 1.0 - pow(1.0 - down, 1.6)
		var spread := own * wide * (0.12 + 0.88 * fall) + signf(own) * wide * 0.55 * maxf(0.0, past - 0.30)
		var at := mouth.lerp(floor_at, fall) + Vector2(spread, -absf(own) * wide * 0.16 * fall)
		_puff(at, wide * lerpf(0.16, 0.72, minf(1.0, past / 0.7)), lerpf(0.06, 0.96, past / LIVE), 1.4 * exp(-past * 3.4), thick, false, signf(own), own * 4.4)


func _puff(at: Vector2, side: float, life: float, glow: float, thick: float, near: bool, flip: float, roll := 0.0, stretch := 1.0) -> void:
	thick *= veil * (1.0 - smoothstep(0.66, 1.0, life))
	if blast.z != 0.0:
		at = Vector2(blast.x, blast.y) + (at - Vector2(blast.x, blast.y)) * (1.0 + blast.z)
		side *= 1.0 + 0.75 * maxf(0.0, blast.z)
		thick *= exp(-1.7 * maxf(0.0, blast.z))
	if bare.z > 0.0:
		thick *= smoothstep(0.55, 1.30, (at - Vector2(bare.x, bare.y)).length() / bare.z)
	if near and shy.z > 0.0:
		thick *= smoothstep(0.75, 1.35, (at - Vector2(shy.x, shy.y)).length() / shy.z)
	var x := Vector2.from_angle(roll) * side * 0.5
	var y := x.orthogonal() * -1.0
	x *= stretch
	var dose := Color(life, glow, 0.0, thick * smoothstep(0.0, 0.26, life) * (0.55 if near else 1.0))
	var left := 0.0 if flip > 0.0 else 1.0
	(front if near else behind).strips.append([at.y, PackedVector2Array([at - x - y, at + x - y, at - x + y, at + x + y]),
			PackedColorArray([dose, dose, dose, dose]), PackedVector2Array([Vector2(left, 0.0), Vector2(1.0 - left, 0.0), Vector2(left, 1.0), Vector2(1.0 - left, 1.0)]), 2])
