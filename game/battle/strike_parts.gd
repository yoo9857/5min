## 한 번의 타격을 이루는 조각들: 칼날 · 불혀 · 흙먼지 · 부스러기 · 번개 · 빛기둥 · 도는 칼바람. 마물(FoeFx)과 용사 기술(HeroFx)이 같은 조각을 쓴다.
## 무엇을 언제 겹칠지는 설정 파일이 정하고 (data/config/foe_fx.json · skill_fx.json), 여기서는 지난 시간으로 자리를 구해 판을 올린다.
## 조각마다 lag = 늦게 시작하는 초, sec = 길이, tone = 제 색, fire = 불의 색(1)과 원소의 빛(0) 사이. 길이는 월드 단위다.
extends "res://game/battle/skill_plasma.gd"

## 번개가 1초에 모양을 바꾸는 횟수
const FLICKER := 22.0
enum { CHIP = 7, DUST = 8, LIGHTNING = 9, SWEEP = 20, BEAM = 21, ORB = 22, MOTE = 23, RAY_LIGHT = 24 }
enum { STRIKE = 100 }

var _now := 0.0
## 지금 그리는 조각의 불 정도
var _heat := 0.0


func tick(delta: float, cam: Camera3D, hero: Player) -> void:
	_now += delta
	super(delta, cam, hero)


func _draw(run: Dictionary, t: float) -> void:
	if int(run["recipe"]) == STRIKE:
		_draw_strike(run)
	else:
		super(run, t)


func _draw_strike(run: Dictionary) -> void:
	var def: Dictionary = run["def"]
	var way: Vector3 = run["way"]
	var foot: Vector3 = run["at"]
	var follow: Variant = run.get("follow")
	if is_instance_valid(follow) and (not follow is Monster or (follow as Monster).is_alive()):
		foot = (follow as Node3D).global_position
		run["at"] = foot
	var core := foot + _up * float(def.get("lift", 0.6))
	var life := float(run["life"])
	var seed0 := float(run["seed"])
	var aim := Vector2(way.dot(_right), way.dot(_up))
	aim = aim.normalized() if aim.length_squared() > 0.001 else Vector2.DOWN
	var index := 0
	for part: Dictionary in def.get("parts", []):
		index += 1
		var lag := float(part.get("lag", 0.0))
		var t := (float(run["age"]) - lag) / maxf(0.02, float(part.get("sec", life - lag)))
		if t <= 0.0 or t >= 1.0:
			continue
		var tone: Color = part.get("tone", run["hue"])
		var seed := fposmod(seed0 + index * 0.37, 1.0)
		_ink = bool(part.get("ink", false))
		_heat = float(part.get("fire", run["fire"]))
		match str(part["kind"]):
			"blade":
				_blade(core, aim, t, part, seed, tone)
			"arc":
				_arc(core, aim, t, part, seed, tone)
			"burst":
				_burst(core, aim, t, part, seed, tone)
			"jet":
				_jet(foot, t, part, seed, tone)
			"dust":
				_dust(foot, t, part, seed, tone)
			"haze":
				_haze(foot, t, part, seed, tone)
			"chips":
				_chips(core, aim, t, part, seed, tone)
			"sparks":
				_spray(core, t, int(part.get("n", 6)), seed * 37.0, float(part.get("unit", 0.7)), way * float(part.get("push", 1.4)), tone, _heat)
			"bolt":
				_bolt(core, aim, t, part, seed, tone)
			"crown":
				_crown(foot, t, part, tone, _heat, seed)
			"splash":
				_splash(foot, t, float(part.get("weight", 0.6)), tone, _heat, seed)
				_spray(foot + _up * 0.2, t, int(part.get("sparks", 12)), seed * 43.0, float(part.get("weight", 0.6)) * 1.5, Vector3.ZERO, tone, _heat)
			"pillar":
				_pillar(foot, t, float(part.get("weight", 0.5)), tone, _heat, seed)
			"aura":
				_aura(foot, t, float(part.get("radius", 1.35)), float(part.get("weight", 0.9)), tone, _heat, seed)
			"comet":
				_comet(part["from"], foot + _up * float(part.get("chest", 0.0)), t, float(part.get("weight", 0.5)), float(part.get("arc", 0.0)), tone, _heat, seed)
			"stroke":
				_ink_stroke(foot, t, float(run["age"]) - lag, float(part.get("radius", 3.0)), atan2(way.z, way.x), tone, seed)
			"sweep":
				_sweep(foot, t, part, seed, tone)
			"beam":
				_beam(foot, t, part, seed, tone)
			"sky":
				_sky(foot, t, part, seed, tone)
			"arcs":
				_arcs(foot, t, part, seed, tone)
			"orb":
				_orb(foot, t, part, seed, tone)
			"rise":
				_rise(foot, t, part, seed, tone)
			"shed":
				_shed(foot, t, part, seed, tone)
			"zap":
				_zap(run.get("tip", core), core, t, part, seed, tone)
			"rain":
				_rain(foot, t, part, seed, tone)
			"licks":
				_licks(foot, t, part, seed, tone)
			"suck":
				_suck(foot, t, part, seed, tone)


## 칼날 · 발톱 · 이빨 자국. turn = 때린 방향에서 튼 각, shift = 옆으로 비킨 거리(닫히는 이빨은 close 만큼 맞물린다)
func _blade(core: Vector3, aim: Vector2, t: float, part: Dictionary, seed: float, tone: Color) -> void:
	var base := aim.angle() + float(part.get("turn", 0.0)) * (1.0 if aim.x >= 0.0 else -1.0)
	var axis := _right * cos(base) + _up * sin(base)
	var across := _up * cos(base) - _right * sin(base)
	var shift := float(part.get("shift", 0.0)) - float(part.get("close", 0.0)) * smoothstep(0.0, 0.35, t)
	var half := axis * float(part.get("reach", 1.4)) * 0.5
	var mid := core + across * shift + axis * float(part.get("ahead", 0.0))
	var grow := 1.0 - pow(1.0 - minf(1.0, t / 0.35), 2.0)
	var fade := 1.0 - smoothstep(0.38, 1.0, t)
	_streak(mid - half, (mid - half).lerp(mid + half, grow), float(part.get("width", 0.6)), 0.1 + 0.7 * t, seed, fade, tone, _heat)


## 치켜든 자리에서 닿은 자리까지 무기가 지나온 길. 앞쪽 마디부터 사라진다
func _arc(core: Vector3, aim: Vector2, t: float, part: Dictionary, seed: float, tone: Color) -> void:
	var side := 1.0 if aim.x >= 0.0 else -1.0
	var start := core - _right * side * float(part.get("back", 0.8)) + _up * float(part.get("tall", 2.0))
	var bend := core + _right * side * float(part.get("bow", 0.7)) + _up * float(part.get("tall", 2.0)) * 0.8
	var count := 5
	for i: int in count:
		var u := float(i) / count
		var fade := 1.0 - smoothstep(0.1 + 0.5 * u, 0.4 + 0.6 * u, t)
		if fade <= 0.0:
			continue
		var from := start.lerp(bend, u).lerp(bend.lerp(core, u), u)
		var v := float(i + 1) / count
		var to := start.lerp(bend, v).lerp(bend.lerp(core, v), v)
		_streak(from - (to - from) * 0.3, to + (to - from) * 0.3, float(part.get("width", 0.8)) * (0.5 + 0.6 * v), 0.25 + 0.3 * t, fposmod(seed + i * 0.23, 1.0), fade * (0.45 + 0.55 * v), tone, _heat)


## 맞은 쪽으로 쏠린 불혀 부채. upright = 땅을 친 타격이라 위로 솟는 정도 (0 때린 방향 ~ 1 곧게 위로)
func _burst(core: Vector3, aim: Vector2, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var count := int(part.get("n", 4))
	var toward := atan2(aim.x, aim.y + 0.16) * (1.0 - float(part.get("upright", 0.0)))
	var spread := float(part.get("spread", 0.6))
	var swell := sin(PI * sqrt(t))
	var fade := 1.0 - smoothstep(0.2, 0.95, t)
	for i: int in count:
		var seed := fposmod(i * 0.618 + seed0, 1.0)
		var lean := toward + (i - (count - 1) * 0.5) * spread
		_tongue(core - _up * 0.12, Vector2(float(part.get("wide", 0.9)), float(part.get("tall", 1.3)) * (0.8 + 0.4 * seed) * swell), lean, t, seed, fade, tone, _heat)


## 땅을 따라 양옆으로 낮게 깔리는 불혀
func _jet(foot: Vector3, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var span := float(part.get("span", 1.2))
	var run := 1.0 - pow(1.0 - t, 3.0)
	var fade := 1.0 - smoothstep(0.25, 0.95, t)
	for i: int in int(part.get("n", 4)):
		var side := -1.0 if i % 2 == 0 else 1.0
		var seed := fposmod(i * 0.618 + seed0, 1.0)
		var at := foot + _right * (side * span * run * (0.35 + 0.65 * seed)) + _up * (0.1 + 0.3 * seed)
		_tongue(at, Vector2(float(part.get("wide", 1.0)), float(part.get("tall", 1.2)) * (0.75 + 0.5 * seed) * sin(PI * sqrt(t))), side * (1.05 - 0.6 * t), t, seed, fade, tone, _heat)


## 발밑에서 양옆으로 갈라져 굴러 나가는 흙먼지 · 눈가루. 닿은 자리와 유닛을 가리지 않게 가운데는 비운다
func _dust(foot: Vector3, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var count := int(part.get("n", 4))
	var span := float(part.get("span", 1.4))
	var size := float(part.get("size", 1.0))
	var run := 1.0 - pow(1.0 - t, 2.6)
	for i: int in count:
		var seed := fposmod(i * 0.618 + seed0, 1.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var out := span * (0.22 + 0.78 * run) * (0.5 + 0.5 * float(i / 2 + 1) / ceilf(count * 0.5))
		var at := foot + _right * (side * out) + _up * (size * (0.1 + 0.42 * t * seed) - span * 0.12 * (seed - 0.3))
		var girth := size * (0.55 + 0.5 * seed) * (0.45 + 0.7 * run)
		_quad(DUST, at, _right, _up, Vector2(girth * 1.3, girth * 0.85), t, seed, float(part.get("power", 0.8)) * smoothstep(0.0, 0.08, t), tone, 0.0)


## 둘레에서 피어올라 낮게 깔리는 흙먼지 · 눈안개 (radius = 끝에 닿는 거리). 먼 쪽은 옅다
func _haze(foot: Vector3, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var count := int(part.get("n", 14))
	var wide := float(part.get("radius", 2.0))
	var size := float(part.get("size", 1.0))
	var run := 1.0 - pow(1.0 - t, 2.4)
	for i: int in count:
		var seed := fposmod(i * 0.618034 + seed0, 1.0)
		var a := TAU * (i + 0.7 * seed) / count + seed0 * TAU
		var way := Vector3(cos(a), 0.0, sin(a))
		var far := wide * (0.5 + 0.5 * run) * (0.72 + 0.36 * fposmod(i * 0.754877 + seed0, 1.0))
		var at := foot + way * far + _up * (size * (0.12 + 0.5 * t * seed))
		var girth := size * (0.7 + 0.6 * seed) * (0.5 + 0.75 * run)
		_quad(DUST, at, _right, _up, Vector2(girth * 1.5, girth * 0.95), minf(1.0, t * (0.85 + 0.3 * seed)), seed,
				float(part.get("power", 0.6)) * smoothstep(0.0, 0.1, t) * (0.55 if way.z < -0.2 else 1.0), tone, 0.0)


## 튀어 오르는 부스러기. round 0 = 돌 · 얼음 조각, 1 = 젤리 방울
func _chips(core: Vector3, aim: Vector2, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var unit := float(part.get("unit", 1.0))
	var size := float(part.get("size", 0.16))
	var push := float(part.get("push", 0.5))
	for i: int in int(part.get("n", 5)):
		var seed := fposmod(i * 0.754877 + seed0, 1.0)
		var other := fposmod(i * 0.569840 + seed0 * 3.0, 1.0)
		var k := t / (0.72 + 0.28 * other)
		if k >= 1.0:
			continue
		var out := (seed * 2.0 - 1.0) + aim.x * push
		var up := 0.9 + 1.5 * other + aim.y * push * 0.4
		var fly := 1.0 - pow(1.0 - k, 1.7)
		var at := core + (_right * (out * (0.5 + 1.3 * fly)) + _up * (0.7 * (other - 0.5) + up * fly - 1.9 * k * k)) * unit
		var turn := (seed - 0.5) * 22.0 * k + seed * TAU
		var side := _right * cos(turn) + _up * sin(turn)
		var tall := size * (0.65 + 0.8 * other) * (1.0 - 0.45 * k)
		_quad(CHIP, at, side, _up * cos(turn) - _right * sin(turn), Vector2(tall, tall), k, seed, smoothstep(0.0, 0.05, k) * (1.0 - smoothstep(0.72, 1.0, k)), tone, float(part.get("round", 0.0)))


## 짧게 깜박이는 번개. 마디 넷이 매번 다른 자리로 꺾인다
func _bolt(core: Vector3, aim: Vector2, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var reach := float(part.get("reach", 1.3))
	var beat := floorf(_now * FLICKER)
	var fade := 1.0 - smoothstep(0.45, 1.0, t)
	for line: int in int(part.get("n", 2)):
		var turn := aim.angle() + (line - (int(part.get("n", 2)) - 1) * 0.5) * float(part.get("spread", 1.1))
		var axis := _right * cos(turn) + _up * sin(turn)
		var across := _up * cos(turn) - _right * sin(turn)
		var from := core - axis * reach * 0.35
		for i: int in 4:
			var bend := (fposmod(sin((i + 1) * 12.9898 + beat * 4.1 + (seed0 + line) * 78.233) * 43758.5453, 1.0) - 0.5) * 0.55 * reach
			var to := core + axis * reach * (-0.35 + 0.34 * (i + 1)) + across * (bend if i < 3 else 0.0)
			_streak(from, to + (to - from) * 0.16, float(part.get("width", 0.3)), 0.12, seed0 + i * 0.3, fade, tone, _heat)
			from = to


## 용사 둘레를 도는 칼바람: 바닥과 나란히 누운 고리 판이라 기울어진 카메라에서 앞뒤로 도는 것이 보인다. lift 높이 · climb 도는 동안 떠오르는
## 높이 · dir 도는 방향 · tilt 기울기
func _sweep(foot: Vector3, t: float, part: Dictionary, seed: float, tone: Color) -> void:
	var span := float(part.get("radius", 2.0)) * 2.3 * (0.86 + 0.14 * smoothstep(0.0, 0.3, t))
	var way := float(part.get("dir", 1.0))
	var tilt := float(part.get("tilt", 0.0))
	var side := Vector3(cos(tilt), sin(tilt), 0.0) * way
	var at := foot + Vector3.UP * (float(part.get("lift", 0.7)) + float(part.get("climb", 0.0)) * t)
	_quad(SWEEP, at, side, Vector3.FORWARD, Vector2(span, span), t, seed, float(part.get("power", 1.0)), tone, _heat)


## 하늘에서 내려와 땅에 서는 빛기둥. 가는 빛줄기가 안에서 흐른다
func _beam(foot: Vector3, t: float, part: Dictionary, seed: float, tone: Color) -> void:
	var tall := float(part.get("tall", 11.0))
	_quad(BEAM, foot + _up * (tall * 0.5 - 0.35), _right, _up, Vector2(float(part.get("wide", 3.0)), tall), t, seed, float(part.get("power", 1.0)) * Calm.light(), tone, _heat)


## 하늘에서 떨어지는 번개 한 줄기 (줄기와 잔가지를 셰이더가 화소마다 그린다). lean = 위 끝이 옆으로 비킨 거리, fat = 굵기 0~1
func _sky(foot: Vector3, t: float, part: Dictionary, seed: float, tone: Color) -> void:
	var span := _up * float(part.get("tall", 10.5)) + _right * float(part.get("lean", 0.0))
	var tall := span.length()
	var top := span / tall
	var side := _right * top.dot(_up) - _up * top.dot(_right)
	_quad(LIGHTNING, foot + span * 0.5, side, top, Vector2(float(part.get("wide", 5.0)), tall), t, seed, float(part.get("power", 1.0)) * Calm.light(), tone, float(part.get("fat", 0.3)))


## 포구에서 맞은 자리까지 한 번에 내리꽂히는 번개
func _zap(from: Vector3, to: Vector3, t: float, part: Dictionary, seed: float, tone: Color) -> void:
	var span := from - to
	var flat := Vector2(span.dot(_right), span.dot(_up))
	var tall := flat.length()
	if tall < 0.05:
		return
	flat /= tall
	_quad(LIGHTNING, (from + to) * 0.5 + (_right * flat.x + _up * flat.y) * tall * 0.05, _right * flat.y - _up * flat.x, _right * flat.x + _up * flat.y,
			Vector2(maxf(1.6, tall * 0.46), tall * 1.1), t, seed, float(part.get("power", 1.0)) * Calm.light(), tone, float(part.get("fat", 0.35)))


## 닿은 자리에서 땅을 타고 기어 나가는 전기 가닥. 가닥마다 제 박자로 켜졌다 꺼진다. lift = 몸을 타고 오르는 높이
func _arcs(foot: Vector3, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var count := int(part.get("n", 5))
	for i: int in count:
		var seed := fposmod(i * 0.618 + seed0, 1.0)
		var k := (t - 0.3 * seed) / 0.7
		if k <= 0.0 or k >= 1.0:
			continue
		var a := TAU * (i + 0.6 * seed) / count + seed0 * TAU
		var way := Vector3(cos(a), 0.0, sin(a))
		var flat := _right * way.dot(_right) + _up * (way.dot(_up) + 0.12)
		var reach := float(part.get("reach", 2.0)) * (0.65 + 0.5 * seed)
		var top := flat.normalized()
		var side := _right * top.dot(_up) - _up * top.dot(_right)
		var base := foot + _up * (0.12 + float(part.get("lift", 0.0)) * seed)
		_quad(LIGHTNING, base + top * reach * 0.5 * flat.length(), side, top, Vector2(reach * 0.62, reach * flat.length()), k, fposmod(seed * 3.7, 1.0),
				float(part.get("power", 1.0)), tone, float(part.get("fat", 0.75)))


## 둘레의 빛을 삼키는 검은 구. 커졌다가 끝에 한 점으로 오므라든다
func _orb(foot: Vector3, t: float, part: Dictionary, seed: float, tone: Color) -> void:
	var grown := 1.0 - pow(1.0 - minf(1.0, t / 0.45), 3.0)
	var size := float(part.get("size", 2.6)) * (0.25 + 0.75 * grown) * (1.0 - 0.9 * smoothstep(0.88, 1.0, t)) * (1.0 + 0.05 * sin(_now * 31.0))
	_quad(ORB, foot + _up * float(part.get("lift", 3.0)), _right, _up, Vector2(size, size) * 2.2, t, seed, 1.0, tone, 0.0)


## 천천히 흔들리며 떠오르는 빛알 (회복 · 축복)
func _rise(foot: Vector3, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var tall := float(part.get("tall", 2.8))
	var wide := float(part.get("radius", 1.3))
	for i: int in int(part.get("n", 14)):
		var seed := fposmod(i * 0.618034 + seed0, 1.0)
		var other := fposmod(i * 0.754877 + seed0 * 3.0, 1.0)
		var k := (t - 0.5 * other) / 0.5
		if k <= 0.0 or k >= 1.0:
			continue
		var a := i * 2.39996 + 1.6 * k
		var at := foot + Vector3(cos(a), 0.0, sin(a)) * wide * (0.45 + 0.6 * seed) * (1.0 - 0.35 * k) + Vector3.UP * (0.1 + tall * k * (0.6 + 0.5 * seed))
		var size := (0.16 + 0.16 * other) * (1.0 - 0.4 * k)
		_quad(MOTE, at + _right * 0.12 * sin(6.0 * k + i), _right, _up, Vector2(size, size) * 2.0, k, seed, sin(PI * k) * (0.75 + 0.25 * sin(k * 26.0 + i)), tone, _heat)


## 수호령의 몸에서 떨어져 나와 불길을 타고 오르는 불씨 (lift = 몸의 가운데 높이, wide = 몸의 절반 폭)
func _shed(foot: Vector3, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var middle := foot + _up * float(part.get("lift", 3.0))
	var wide := float(part.get("wide", 2.4))
	for i: int in int(part.get("n", 24)):
		var seed := fposmod(i * 0.618034 + seed0, 1.0)
		var other := fposmod(i * 0.754877 + seed0 * 3.0, 1.0)
		var k := (t - 0.62 * other) / 0.38
		if k <= 0.0 or k >= 1.0:
			continue
		var a := TAU * seed
		var out := _right * cos(a) + _up * (0.8 * sin(a))
		var sway := _right * 0.35 * sin(5.0 * k + i)
		var fly := out * 0.9 + _up * (1.6 + 2.2 * other)
		var at := middle + out * wide * (0.75 + 0.25 * other) + fly * k * (1.4 - 0.5 * k) + sway * k
		_spark(at, fly * (1.6 - k) * 2.2, smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.45, 1.0, k)), seed, tone, _heat)


## 하늘에서 쏟아지는 별똥별 n 개: 저마다 제 박자로 비스듬히 떨어지고, 닿은 자리에서 불혀가 짧게 튄다. high = 떨어지기 시작하는 높이, slant = 비스듬한 정도
func _rain(foot: Vector3, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var count := int(part.get("n", 9))
	var wide := float(part.get("radius", 3.0))
	var high := float(part.get("high", 9.0))
	var weight := float(part.get("weight", 0.4))
	for i: int in count:
		var seed := fposmod(i * 0.618034 + seed0, 1.0)
		var start := 0.62 * float(i) / count
		var k := (t - start) / 0.2
		if k <= 0.0 or t - start >= 0.38:
			continue
		var a := i * 2.39996 + seed0 * TAU
		var spot := foot + Vector3(cos(a), 0.0, sin(a)) * wide * sqrt(fposmod(i * 0.754877 + seed0, 1.0))
		if k < 1.0:
			var way := (_up + _right * float(part.get("slant", 0.42))).normalized()
			var head := spot + way * high * (1.0 - k * k)
			var size := Vector2(2.6, 7.5) * weight
			_quad(Kind.COMET, head + way * size.y * 0.34, _right * way.dot(_up) - _up * way.dot(_right), way, size, k, seed, smoothstep(0.0, 0.2, k), tone, _heat)
			continue
		var burst := (t - start - 0.2) / 0.18
		var fade := 1.0 - smoothstep(0.25, 1.0, burst)
		for j: int in 3:
			_tongue(spot - _up * 0.1, Vector2(1.9, 2.9 * sin(PI * sqrt(burst))) * weight, (j - 1) * 0.75, burst, fposmod(seed + j * 0.37, 1.0), fade, tone, _heat)
		for j: int in 4:
			var b := j * 1.7 + seed * TAU
			var fly := (_right * cos(b) + _up * (0.7 + 0.5 * sin(b))) * weight * 3.4
			_spark(spot + fly * burst - _up * 1.2 * burst * burst, fly * 2.4, fade, fposmod(seed + j * 0.29, 1.0), tone, _heat)


## 맞은 마물의 몸에 붙어 타는 작은 불혀 (tall = 그 마물의 키)
func _licks(foot: Vector3, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var tall := float(part.get("tall", 1.6))
	var power := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.55, 1.0, t))
	for i: int in int(part.get("n", 3)):
		var seed := fposmod(i * 0.618034 + seed0, 1.0)
		var k := fposmod(t * 1.7 + seed, 1.0)
		var at := foot + _right * ((seed - 0.5) * tall * 0.62) + _up * tall * (0.12 + 0.5 * fposmod(seed * 3.7, 1.0))
		_tongue(at, Vector2(0.5, 0.72) * tall * (0.7 + 0.5 * seed) * sin(PI * k), (seed - 0.5) * 0.7, k, seed, power * sin(PI * k), tone, _heat)


## 둘레에서 구로 빨려 드는 빛 가닥 (lift = 빨아들이는 높이)
func _suck(foot: Vector3, t: float, part: Dictionary, seed0: float, tone: Color) -> void:
	var goal := foot + _up * float(part.get("lift", 3.0))
	var wide := float(part.get("radius", 4.0))
	for i: int in int(part.get("n", 18)):
		var seed := fposmod(i * 0.618034 + seed0, 1.0)
		var k := (t - 0.55 * fposmod(i * 0.754877 + seed0, 1.0)) / 0.45
		if k <= 0.0 or k >= 1.0:
			continue
		var a := i * 2.39996 + seed0 * TAU
		var from := foot + Vector3(cos(a), 0.0, sin(a)) * wide * (0.6 + 0.5 * seed) + Vector3.UP * 0.3 * seed
		var bend := Vector3(-sin(a), 0.0, cos(a)) * wide * 0.45 * (1.0 - k)
		var pull := k * k
		var at := from.lerp(goal, pull) + bend * sin(PI * k)
		_spark(at, (goal - from) * (1.2 + 3.0 * k) - bend * 2.0, smoothstep(0.0, 0.25, k), seed, tone, 0.0)
