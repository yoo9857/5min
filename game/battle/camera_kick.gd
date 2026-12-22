## 타격 순간의 화면 흔들림. 카메라 위치(용사 따라가기 · 레이드 연출)는 건드리지 않고 h_offset · v_offset 만 움직인다.
## 세기는 0~1 로 쌓이고 제곱해서 쓴다 → 잦은 약한 타격은 거의 안 보이고 큰 기술만 크게 흔들린다. 수치는 balance fx.shake.
extends RefCounted

var _cfg: Dictionary = {}
var _trauma := 0.0
var _punch := Vector2.ZERO
var _clock := 0.0
var _moved := false


func setup(cfg: Dictionary) -> void:
	_cfg = cfg


## amount = 0~1. toward = 화면에서 타격이 향한 쪽 (오른쪽 +x · 위 +y) — 주면 그쪽으로 한 번 밀렸다 돌아온다
func add(amount: float, toward := Vector2.ZERO) -> void:
	var k := clampf(amount * float(_cfg.get("scale", 1.0)), 0.0, 1.0)
	if k <= 0.0:
		return
	_trauma = minf(1.0, maxf(_trauma, k) + 0.2 * minf(_trauma, k))
	var distance := k * float(_cfg.get("punch", 0.15))
	if toward.length_squared() > 0.0001 and distance >= _punch.length():
		_punch = toward.normalized() * distance


func strength() -> float:
	return _trauma


func tick(delta: float, cam: Camera3D) -> void:
	if cam == null:
		return
	if _trauma <= 0.0 and _punch == Vector2.ZERO:
		if _moved:
			release(cam)
		return
	_clock += delta * float(_cfg.get("speed", 62.0))
	var reach := _trauma * _trauma * float(_cfg.get("reach", 0.34))
	var sway := Vector2(sin(_clock) + 0.6 * sin(_clock * 2.37 + 1.3), sin(_clock * 1.31 + 2.1) + 0.6 * sin(_clock * 2.83)) * 0.625
	cam.h_offset = sway.x * reach + _punch.x
	cam.v_offset = sway.y * reach + _punch.y
	_moved = true
	_trauma = maxf(0.0, _trauma - float(_cfg.get("decay", 2.7)) * delta)
	_punch = _punch.lerp(Vector2.ZERO, clampf(float(_cfg.get("punch_decay", 15.0)) * delta, 0.0, 1.0))
	if _punch.length_squared() < 0.000004:
		_punch = Vector2.ZERO


func release(cam: Camera3D) -> void:
	_trauma = 0.0
	_punch = Vector2.ZERO
	_moved = false
	if cam != null:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
