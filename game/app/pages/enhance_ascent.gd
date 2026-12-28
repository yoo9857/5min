## 용사 강화의 액션 (enhance_rite). 주인공은 마법진과 연기다 (불은 쓰지 않는다, 사용자 2026-12-26):
## 마법진이 한 획씩 새겨지고 (enhance_circle) → 획이 닫힐 때마다 그 고리가 떠올라 용사를 훑고 용사는 한 단씩 솟고 → 연기 두 줄기가 용처럼 감아 오르고 → 정적 → 마법진 한가운데로 내리꽂히며 착지한다.
## 무기를 한 번 휘두르게 하지 않는다: 로비의 공격 동작은 두 컷이라 가장 큰 순간이 가장 약해 보였다. 용사는 정면을 본 채 몸 전체로 움직인다.
## 단계마다 다르다: +5 까지 = 바닥의 진, +10 까지 = 뒤에 선 진과 바닥 밑을 돌다 솟아 용사를 감는 연기의 용 (enhance_serpent), 그 위 = 잿불룡이 뿜은 연기를 두르고 터짐.
## behind = 용사의 뒤, front = 용사의 앞. 길이의 단위 = 용사의 키
extends RefCounted

const Background := preload("res://core/background.gd")
const Smoke := preload("res://game/app/radiance_smoke.gd")
const Threads := preload("res://game/app/radiance_threads.gd")
const Omen := preload("res://game/app/radiance_omen.gd")
const Beast := preload("res://game/app/radiance_beast.gd")
const Circle := preload("res://game/app/pages/enhance_circle.gd")
const Serpent := preload("res://game/app/pages/enhance_serpent.gd")
const MIX := preload("res://game/ui/light_mix.gdshader")
## 내리꽂히는 초 · 솟는 높이 (단계마다) · 빛의 색: 은하수빛 → 황금 → 잿불
const FALL := 0.12
## 물러나는 초: 먼저 MELT 초에 모두 빛으로 풀려 고리의 가운데로 오르고, 남은 동안 마법진이 문처럼 열린다. 두 화면이 비쳐 겹치지 않는다
const CLOSE := 0.82
const MELT := 0.32
## 용이 떠나기 시작하는 때: 물러나기 이만큼 앞 · 포효하는 초
const DEPART := 0.32
const ROAR := 0.72
const PEAK: Array[float] = [0.30, 0.40, 0.46]
const TONE: Array[Color] = [Color("8fc6ff"), Color("ffbc52"), Color("ff8a48")]
## 숫자의 색: 마법진보다 밝은 은빛 · 금빛이라 겹쳐도 또렷하다
const NUMBER: Array[Color] = [Color("a9d6ff"), Color("ffcf66"), Color("ffb45e")]

var behind := Control.new()
var front := Control.new()
var _smoke := Smoke.new()
var _far := Threads.new()
var _near := Threads.new()
var _beast := Beast.new()
var _circle := Circle.new()
var _serpent := Serpent.new()
var _tier := 0
var _foot := Vector2.ZERO
var _unit := 200.0
var _room := 720.0
var _beats: Array[float] = []
var _start := 0.0
var _burst := 1.0
var _end := 2.0
var _age := 0.0
var _first := true


## 용사 화면이 열릴 때 부른다. level = 지금 단계 (다음이 +11 부터면 잿불룡도 읽어 둔다)
static func prefetch(level: int) -> void:
	Circle.prefetch()
	if level >= 5 and level < 10:
		Serpent.prefetch()
	if level >= 10 and not ResourceLoader.has_cached(Beast.ART) and ResourceLoader.load_threaded_get_status(Beast.ART) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		Background.read(Beast.ART, "Texture2D")


static func let_go() -> void:
	Circle.let_go()
	Serpent.let_go()
	Background.take(Beast.ART)


func _init() -> void:
	for layer: Control in [behind, front]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		layer.material = ShaderMaterial.new()
		(layer.material as ShaderMaterial).shader = MIX
	for ring: Control in _circle.stand:
		behind.add_child(ring)
	behind.add_child(_beast)
	behind.add_child(_serpent.under)
	for ring: Control in _circle.ground + _circle.echo_far:
		behind.add_child(ring)
	_beast.show_behind_parent = true
	_serpent.under.show_behind_parent = true
	behind.add_child(_smoke.behind)
	behind.add_child(_serpent.behind)
	front.add_child(_smoke.front)
	front.add_child(_serpent.front)
	_serpent.front.show_behind_parent = true
	for ring: Control in _circle.echo_near:
		front.add_child(ring)
	front.add_child(_circle.gate)
	_smoke.front.show_behind_parent = true
	behind.draw.connect(_draw_behind)
	front.draw.connect(_draw_front)


## foot = 발밑 (px), unit = 용사의 키 (px), room = 화면의 너비 (px), beats = 획이 닫히는 때, burst = 착지하는 때 (초)
func begin(tier: int, foot: Vector2, unit: float, room: float, start: float, beats: Array[float], burst: float, end: float) -> void:
	_tier = tier
	_foot = foot
	_unit = maxf(1.0, unit)
	_room = room
	_start = start
	_beats = beats
	_burst = burst
	_end = end
	_smoke.dress(TONE[tier], 0.30)
	_circle.dress(TONE[tier], tier > 0, room)
	_beast.visible = false
	if tier == 1:
		_serpent.dress(TONE[tier], foot, _unit, room)


## 발밑 (px)
func sole() -> Vector2:
	return _foot


func stature() -> float:
	return _unit


## 바깥 마법진의 테까지의 거리 (px)
func rim() -> float:
	return _circle.span(_unit) * Circle.PEN[0] * 1.04


func _since() -> float:
	return _age - _burst


## 모은 몫 0 ~ 1
func _gather() -> float:
	return clampf((_age - _start) / maxf(0.01, _beats[-1] - _start), 0.0, 1.0)


func _hush() -> float:
	return smoothstep(_beats[-1] + 0.16, _burst - FALL, _age) if _age < _burst else 0.0


func _leave() -> float:
	return 1.0 - smoothstep(_end - CLOSE, _end - CLOSE + MELT, _age)


## 용사가 빛으로 풀린 몫
func melt() -> float:
	return smoothstep(_end - CLOSE, _end - CLOSE + MELT * 0.9, _age)


## 마법진의 문: x · y = 가운데 (px), z = 열린 반지름 (px, 아직이면 음수)
func door() -> Vector3:
	var hub := _circle.stand[0].hub
	return Vector3(hub.x, hub.y, _circle.opened if _age >= _end - CLOSE + MELT else -1.0)


## 겹마다 그은 몫. 두 박동뿐인 낮은 단계는 둘째 획이 안쪽 두 겹을 함께 긋는다
func _drawn() -> Array[float]:
	var out: Array[float] = [0.0, 0.0, 0.0]
	for layer: int in 3:
		var i := mini(layer, _beats.size() - 1)
		var from := _start if i == 0 else _beats[i - 1] + 0.05
		out[layer] = 1.0 if _age >= _burst else Circle.stroke(_age, from, _beats[i], i == mini(2, _beats.size() - 1))
	return out


## 겹마다 획이 닫힌 뒤 지난 초 (아직이면 음수)
func _closed() -> Array[float]:
	var out: Array[float] = [0.0, 0.0, 0.0]
	for layer: int in 3:
		out[layer] = _age - _beats[mini(layer, _beats.size() - 1)]
	return out


## 떠 있는 높이 (px): 획이 닫힐 때마다 한 단씩 솟고, 마지막에는 돌처럼 떨어진다
func height() -> float:
	if _age >= _burst:
		return 0.0
	var share := 0.25 * smoothstep(_start, _beats[0], _age)
	for at: float in _beats:
		if _age > at:
			share += 0.75 / _beats.size() * (1.0 - exp(-(_age - at) * 12.0))
	share += 0.10 * _hush() + 0.02 * sin(_age * 7.0)
	var fall := clampf((_age - (_burst - FALL)) / FALL, 0.0, 1.0)
	return PEAK[_tier] * share * (1.0 - fall * fall) * _unit


## 몸의 눌림: 아주 조금만. 크게 누르면 넓은 화면에서 용사가 늘어져 보인다 (사용자 2026-12-26) → 충격은 화면 · 연기 · 빛이 보인다
func squash() -> Vector2:
	var since := _since()
	if since < 0.0:
		var fall := clampf(1.0 + since / FALL, 0.0, 1.0)
		return Vector2(1.0 - 0.025 * fall, 1.0 + 0.035 * fall)
	var spring := exp(-since * 9.0) * cos(since * 21.0)
	return Vector2(1.0 + 0.035 * spring, 1.0 - 0.045 * spring)


## 화면이 다가간 만큼: 획을 긋는 동안 슬금슬금, 마지막 획과 정적에서 바짝, 착지하면 튕겨 나온다
func zoom() -> float:
	if _age < _burst:
		var fall := clampf(1.0 + _since() / FALL, 0.0, 1.0)
		return 1.0 + 0.05 * smoothstep(_start, _beats[0], _age) + 0.10 * smoothstep(_beats[maxi(0, _beats.size() - 2)], _beats[-1], _age) + 0.07 * _hush() - 0.10 * fall
	return 1.0 + 0.12 * exp(-_since() * 5.5) * cos(_since() * 15.0) * Calm.shake() + 0.03 * smoothstep(0.3, 1.6, _since())


## 착지한 순간 시간이 멎듯 느려지는 몫
func pace() -> float:
	return 0.16 if _since() >= 0.0 and _since() < 0.045 else 1.0


## 머리칼과 망토를 치받는 바람
func gust() -> float:
	if _age < _burst:
		return (0.30 + 0.70 * _gather()) * smoothstep(0.0, 0.2, _age - _start) * (1.0 - 0.6 * _hush())
	return exp(-_since() * 1.5)


## 포효하는 몫 (용이 머리 위에 멈춘 뒤)
func cry() -> float:
	var since := _since() - Serpent.CLIMB
	return smoothstep(-0.14, 0.02, since) * (1.0 - smoothstep(ROAR, ROAR + 0.25, since)) if _tier == 1 else 0.0


## 마법진이 방을 비추는 세기: 획을 그을수록 환해지고, 정적에는 숨을 죽이고, 착지하면 가득 찬다
func radiance() -> float:
	if _age < _burst:
		return (0.10 * smoothstep(_start, _start + 0.3, _age) + 0.62 * _gather()) * (1.0 - 0.62 * _hush())
	return (0.80 + 0.75 * exp(-_since() * 2.2) + 0.35 * cry()) * _leave()


func tone() -> Color:
	return TONE[_tier]


func paint(age: float) -> void:
	_age = age
	var since := _since()
	if _tier == 2:
		_paint_beast()
	var spin := 0.42 * _age + 5.0 * pow(_hush(), 2.0) + (5.0 + 2.4 * (1.0 - exp(-since * 2.0)) if since > 0.0 else 0.0)
	_circle.unlock(_end - CLOSE + MELT, _end, _age, _room)
	_circle.paint(_foot, _unit, _drawn(), _closed(), since, spin, _hush(), 1.0 - _leave(), 0.55 * smoothstep(0.04, 0.35, since) if _tier == 1 else 0.0)
	if _tier == 1:
		_serpent.paint(since, _age, smoothstep(_beats[0], _beats[0] + 0.5, _age), cry(), _age - (_end - CLOSE - DEPART))
	var face := _at(Vector2(0.0, 0.70)) - Vector2(0.0, height())
	_smoke.shy = Vector3(face.x, face.y, 0.46 * _unit)
	var core := _at(Vector2(0.0, 0.52)) - Vector2(0.0, height())
	_smoke.blast = Vector3(core.x, core.y, -0.62 * pow(_hush(), 2.0) if since < 0.0 else 1.7 * (1.0 - exp(-since * 4.5)))
	if _tier == 2:
		var head := _beast.mouth()
		_smoke.bare = Vector3(head.x, head.y - 0.12 * _unit, 0.52 * _unit)
	_smoke.veil = _leave()
	_smoke.begin()
	_coil()
	_smoke.blast = Vector3.ZERO
	if _tier == 1 and since > 0.0:
		_smoke.trail(func(at: float) -> Vector3: return _serpent.spot(Serpent.reach(at - _burst, -1.0) - 0.35), _age, _burst, _burst + Serpent.CLIMB, 0.62 * _unit, 0.50)
	_settle(since)
	_smoke.finish()
	behind.queue_redraw()
	front.queue_redraw()


func _at(p: Vector2) -> Vector2:
	return _foot + Vector2(p.x, -p.y) * _unit


## 연기 두 줄기가 용처럼 서로 마주 보며 감아 오른다: 획 하나를 긋는 동안 바닥에서 머리 위까지 한 번씩
func _coil() -> void:
	for i: int in _beats.size():
		var from := (_start if i == 0 else _beats[i - 1]) + 0.10
		var to := _beats[i] + 0.06
		if _age < from or _age > to + 1.1:
			continue
		for side: int in 2:
			var head := func(at: float) -> Vector3:
				var k := clampf((at - from) / (to - from), 0.0, 1.0)
				var climb := k * k * (2.2 - 1.2 * k)
				var turn := PI * side + i * 1.9 + (1.0 if i % 2 == 0 else -1.0) * TAU * (0.35 + 1.15 * climb)
				var out := lerpf(0.98, 0.50, climb)
				var spot := _at(Vector2(cos(turn) * out, 0.02 + (1.35 + PEAK[_tier]) * climb - sin(turn) * out * 0.30))
				return Vector3(spot.x, spot.y, sin(turn))
			_smoke.trail(head, _age, from, to, 0.74 * _unit, 0.52)
	if _tier == 2:
		_smoke.breath(_beast.mouth(), _foot, _age, _beats[0] - 0.02, _beats[-1] - 0.25, 1.55 * _unit, 0.36)


## 착지: 연기가 두 겹의 파도로 밀려 나가고, 진 한가운데에서 천천히 피어오른다
func _settle(since: float) -> void:
	if since < 0.0:
		return
	_smoke.ring(_foot, _unit, [1.2, 1.7, 2.1][_tier], since + 0.06, 11 + 3 * _tier, 0.74)
	_smoke.ring(_foot, _unit, [0.6, 0.9, 1.1][_tier], since - 0.10, 7 + 2 * _tier, 0.60)
	_smoke.plume(_foot, _unit, since - 0.20, 5 + 2 * _tier, [0.3, 1.2, 1.4][_tier], 0.55, 0.85, 0.46, false, 0.20)


## 잿불룡: 눈이 먼저 켜지고, 몸을 일으켜 연기를 뿜고, 용사가 착지하면 날개를 펴고 포효하다 연기 속으로 사라진다
func _paint_beast() -> void:
	_beast.rehearse(_first)
	_first = false
	if not _beast.visible:
		return
	var seen := smoothstep(_start + 0.04, _start + 0.42, _age) * _leave()
	var since := _since()
	var roar := smoothstep(_beats[0] - 0.12, _beats[0] + 0.06, _age) * (1.0 - smoothstep(_beats[-1] - 0.2, _burst - FALL, _age)) if since < 0.0 else smoothstep(0.05, 0.22, since) * (1.0 - smoothstep(0.75, 1.15, since))
	var lunge := 0.0
	for at: float in _beats:
		if _age > at - 0.06:
			lunge = maxf(lunge, exp(-absf(_age - at) * 9.0))
	var room := _foot.y / _unit
	var high := minf(1.78, room - 0.26) + 0.10 * smoothstep(0.0, 0.4, since)
	_beast.pose(_at(Vector2(0.0, lerpf(high - 0.40, high, smoothstep(_start, _beats[0], _age)))), 4.3 * clampf(room / 2.28, 0.72, 1.0) * _unit, _age, smoothstep(_start - 0.06, _start + 0.12, _age) * _leave(), seen, smoothstep(_start, _beats[0], _age), lunge * 0.6, roar, minf(1.15, 0.18 + 0.70 * roar + 0.5 * exp(-maxf(0.0, since) * 1.2) * float(since >= 0.0)))


func _draw_behind() -> void:
	_far.begin()
	var since := _since()
	var glow := 0.55 * _gather() * (1.0 - _hush()) if since < 0.0 else exp(-since * 1.5)
	Omen.light(behind, Omen.GLOW, _at(Vector2(0.0, 0.70)), Vector2(3.4, 3.4) * _unit, tone(), 0.30 * glow)
	Omen.light(behind, Omen.GLOW, _foot, Vector2(4.4, 1.4) * _unit, tone(), 0.55 * glow)
	if since >= 0.0:
		_pillar(since)
	_circle.pens(behind, _far, _unit, _drawn(), _age)
	_far.paint(behind)


## 착지한 자리에서 하늘로 뻗는 빛의 기둥: 가장자리가 스미는 넓은 빛 속에 가는 결이 흘러오른다
func _pillar(since: float) -> void:
	var power := exp(-since * 2.6) * smoothstep(0.0, 0.05, since) * Calm.light()
	var wide := [0.9, 1.25, 1.5][_tier] * (0.75 + 0.5 * since) as float
	Omen.light(behind, Omen.GLOW, _at(Vector2(0.0, 1.3)), Vector2(wide * 1.5, 6.4) * _unit, tone(), 0.42 * power * (0.5 if _tier == 1 else 1.0))
	Omen.light(behind, Omen.GLOW, _at(Vector2(0.0, 1.0)), Vector2(wide * 0.6, 5.4) * _unit, Color("fff3d8"), 0.30 * power * (0.4 if _tier == 1 else 1.0))
	for i: int in 12 + 6 * _tier:
		var own := fmod(i * 0.618034, 1.0)
		var two := fmod(i * 0.754877, 1.0)
		var x := (own - 0.5) * wide * 1.15
		var low := fmod(since * lerpf(1.3, 2.6, two) + two * 1.8, 1.8) - 0.1
		_far.thread(PackedVector2Array([_at(Vector2(x, low)), _at(Vector2(x, low + 0.30)), _at(Vector2(x, low + 0.62))]), 0.030 * _unit, tone(), 1.1 * exp(-since * 1.9) * (1.0 - low / 1.9))


func _draw_front() -> void:
	_near.begin()
	var since := _since()
	var core := _at(Vector2(0.0, 0.52)) - Vector2(0.0, height())
	if since < 0.0:
		var force := smoothstep(0.05, 0.6, _gather()) * (1.0 - _hush())
		_near.gather(core, _unit, _age * 1.25, 18 + 12 * _tier, tone(), force)
		Omen.light(front, Omen.GLOW, core, Vector2.ONE * _unit * (0.40 + 0.75 * _hush()), tone(), 0.45 * force + 0.90 * _hush())
		Omen.light(front, Omen.GLOW, core, Vector2.ONE * _unit * (0.10 + 0.34 * _hush()), Color("fff2dc"), 1.1 * _hush())
		_streak()
	else:
		var flash := exp(-since * 13.0) * Calm.light()
		Omen.light(front, Omen.GLOW, _foot, Vector2(4.6, 1.2) * (0.7 + since * 2.4) * _unit, tone().lerp(Color.WHITE, 0.25), 0.55 * flash)
		_near.fan(_at(Vector2(0.0, 0.10)), _unit, since, 9 + 3 * _tier, 1.5 + 0.45 * _tier, tone(), 1.4 * Calm.light())
		_near.scatter(_at(Vector2(0.0, 0.08)), _unit, since, 34 + 24 * _tier, _tier + 1, tone())
	var gone := (_age - (_end - CLOSE)) / MELT
	if gone > 0.0 and gone < 1.5:
		_vanish(gone, core)
	_circle.runes(front, _unit, core, _closed(), _hush(), since, _age, _leave())
	_near.paint(front)


## 용사가 빛으로 풀려 고리의 가운데로 날아오르고, 거기서 문이 열린다. gone = 물러나기 시작한 뒤 (1 = 문이 열리기 시작)
func _vanish(gone: float, core: Vector2) -> void:
	var up := smoothstep(0.15, 1.0, gone)
	var at := core.lerp(_circle.stand[0].hub, up)
	var power := smoothstep(0.0, 0.45, gone) * (1.0 - smoothstep(1.0, 1.5, gone))
	Omen.light(front, Omen.GLOW, at, Vector2(lerpf(1.7, 0.9, up), lerpf(2.4, 0.9, up)) * _unit, tone(), 0.95 * power)
	Omen.light(front, Omen.GLOW, at, Vector2(0.55, lerpf(1.5, 0.55, up)) * _unit, Color("fff3dc"), 1.1 * power)
	Omen.light(front, Omen.SPARK, at, Vector2.ONE * _unit * lerpf(0.6, 1.5, up), Color("fff6e4"), 0.9 * power * up * Calm.light())
	_near.gather(at, _unit, _age * 1.6, 26 + 8 * _tier, tone(), smoothstep(0.0, 0.3, gone) * (1.0 - smoothstep(0.7, 1.0, gone)))


## 떨어지는 동안: 지나온 길에 남는 빛의 꼬리
func _streak() -> void:
	var fall := clampf(1.0 + _since() / FALL, 0.0, 1.0)
	if fall <= 0.0:
		return
	for i: int in 5:
		var x := (i - 2) * 0.15
		var low := _at(Vector2(x, 0.25 + 0.10 * absf(i - 2.0))) - Vector2(0.0, height())
		_near.thread(PackedVector2Array([low - Vector2(0.0, _unit * (1.1 + 0.5 * PEAK[_tier]) * fall), low - Vector2(0.0, _unit * 0.5 * fall), low]), 0.10 * _unit, tone(), 0.9 * fall)
