## 타격 순간의 화면 흔들림. 카메라 위치(용사 따라가기 · 레이드 연출)는 건드리지 않고 h_offset · v_offset 만 움직인다.
## 세기는 0~1 로 쌓이고 제곱해서 쓴다 → 잦은 약한 타격은 거의 안 보이고 큰 기술만 크게 흔들린다. 수치는 balance fx.shake.
extends RefCounted

var _cfg: Dictionary = {}
var _trauma := 0.0
var _punch := Vector2.ZERO
var _clock := 0.0
var _moved := false
## 결정타에 화면이 짧게 당겨진다 (시야각). 남은 세기 · 원래 시야각 · 마지막으로 넣은 값
var _zoom := 0.0
var _wait := Vector2.ZERO
var _home := 0.0
var _put := 0.0


func setup(cfg: Dictionary) -> void:
	_cfg = cfg


## amount = 0~1. toward = 화면에서 타격이 향한 쪽 (오른쪽 +x · 위 +y) — 주면 그쪽으로 한 번 밀렸다 돌아온다
func add(amount: float, toward := Vector2.ZERO) -> void:
	var k := clampf(amount * float(_cfg.get("scale", 1.0)) * Calm.shake(), 0.0, 1.0)
	if k <= 0.0:
		return
	_trauma = minf(1.0, maxf(_trauma, k) + 0.2 * minf(_trauma, k))
	var distance := k * float(_cfg.get("punch", 0.15))
	if toward.length_squared() > 0.0001 and distance >= _punch.length():
		_punch = toward.normalized() * distance


## 화면이 안쪽으로 한 번 당겨졌다 돌아온다. amount = 0~1 (shake.zoom 이 1 일 때의 몫), lag = 그만큼 뒤에
func draw_in(amount: float, lag := 0.0) -> void:
	if lag > 0.0:
		_wait = Vector2(lag, amount)
		return
	_zoom = maxf(_zoom, clampf(amount * Calm.shake(), 0.0, 1.0))


func strength() -> float:
	return _trauma


func tick(delta: float, cam: Camera3D) -> void:
	if cam == null:
		return
	_pull_in(delta, cam)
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


## 다른 곳에서 시야각을 바꾸면 (창 크기 · 레이드 연출) 그 값을 새 원래 값으로 삼는다
func _pull_in(delta: float, cam: Camera3D) -> void:
	if _wait.x > 0.0:
		_wait.x -= delta
		if _wait.x <= 0.0:
			draw_in(_wait.y)
	if _zoom <= 0.0:
		return
	if _put <= 0.0 or not is_equal_approx(cam.fov, _put):
		_home = cam.fov
	_zoom = maxf(0.0, _zoom - delta / maxf(0.05, float(_cfg.get("zoom_sec", 0.26))))
	_put = _home * (1.0 - float(_cfg.get("zoom", 0.0)) * _zoom * _zoom)
	cam.fov = _put
	if _zoom <= 0.0:
		cam.fov = _home
		_put = 0.0


func release(cam: Camera3D) -> void:
	if cam != null and _put > 0.0 and is_equal_approx(cam.fov, _put):
		cam.fov = _home
	_zoom = 0.0
	_wait = Vector2.ZERO
	_put = 0.0
	_trauma = 0.0
	_punch = Vector2.ZERO
	_moved = false
	if cam != null:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
