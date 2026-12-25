## 소환 화면의 카메라: 충격을 받으면 화면 전체가 살짝 커지며 흔들리고, 잠깐 멈칫한다. 「흔들림 · 번쩍임 줄이기」면 흔들지 않는다.
extends RefCounted

const FADE := 2.7
const ZOOM := 0.075

var _shock := 0.0
var _clock := 0.0
var _hold := 0.0


func hit(hold: float, punch: float) -> void:
	_hold = maxf(_hold, hold)
	_shock = maxf(_shock, punch)


func rest() -> void:
	_shock = 0.0
	_hold = 0.0


## 멈칫하는 동안을 뺀, 실제로 흐른 시간
func flow(delta: float) -> float:
	var spent := minf(_hold, delta)
	_hold -= spent
	return delta - spent


## 넓힌 만큼 안에서만 움직여 화면 밖이 드러나지 않는다
func apply(screen: Control, pivot: Vector2, reach: float, delta: float) -> void:
	_clock += delta
	_shock = maxf(0.0, _shock - delta * FADE)
	var k := _shock * _shock * Calm.shake()
	screen.pivot_offset = pivot
	screen.scale = Vector2.ONE * (1.0 + ZOOM * k)
	screen.position = Vector2(sin(_clock * 83.0) + 0.5 * sin(_clock * 131.0), sin(_clock * 97.0) + 0.5 * cos(_clock * 149.0)) * reach * k
