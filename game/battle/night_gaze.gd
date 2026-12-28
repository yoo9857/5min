## 틈의 큰 순간에 눈이 모인다 (NightWatch 가 부른다): 카메라가 조금 다가가고, 그 자리만 남기고 둘레가 어두워졌다 돌아온다.
## 화면 가장자리를 어둡게 하는 막(vignette.gdshader)을 그대로 쓰므로 화면을 덮는 판이 늘지 않는다.
extends RefCounted

## 다가가고 물러나는 빠르기 (초당), 어두워지고 밝아지는 빠르기
const STEP := Vector2(2.6, 1.1)
const DIM := Vector2(5.0, 2.4)

var _shade: ShaderMaterial
var _at := Vector3.ZERO
var _left := 0.0
var _want := Vector2.ZERO
## 지금 다가간 몫 · 어두운 몫
var _now := Vector2.ZERO


func _init(shade: ShaderMaterial) -> void:
	_shade = shade


## at 을 sec 초 동안 본다. close = 다가가는 몫 (0 ~ 1), dark = 둘레의 어둠 (0 ~ 1), at_once = 서서히가 아니라 그 순간에
func watch(at: Vector3, sec: float, close: float, dark: float, at_once := false) -> void:
	_at = at
	_left = sec
	_want = Vector2(close * Calm.shake(), dark)
	if at_once:
		_now.y = dark


func rest() -> void:
	_left = 0.0


## 카메라가 떨어져 있는 거리에 곱하는 배수
func distance() -> float:
	return 1.0 - _now.x


func tick(delta: float, cam: Camera3D) -> void:
	_left -= delta
	var goal := _want if _left > 0.0 else Vector2.ZERO
	if _now == Vector2.ZERO and goal == Vector2.ZERO:
		return
	_now.x = _step(_now.x, goal.x, STEP, delta)
	_now.y = _step(_now.y, goal.y, DIM, delta)
	if _shade == null or cam == null or not cam.is_inside_tree():
		return
	_shade.set_shader_parameter("hush", _now.y)
	if not cam.is_position_behind(_at):
		var screen := cam.get_viewport().get_visible_rect().size
		_shade.set_shader_parameter("focus", cam.unproject_position(_at) / screen)
		_shade.set_shader_parameter("wide", screen.x / screen.y)


static func _step(now: float, goal: float, speed: Vector2, delta: float) -> float:
	var next := lerpf(now, goal, 1.0 - exp(-(speed.x if goal > now else speed.y) * 2.0 * delta))
	return goal if absf(next - goal) < 0.002 else next
