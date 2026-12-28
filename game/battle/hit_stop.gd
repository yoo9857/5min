## 결정타의 멈춤: 실제 시간으로 아주 짧게 전장이 거의 멎었다 풀린다 (틈을 닫는 마지막 일격). 창이 떠서 판이 멈추면 바로 풀어 그 창의 움직임까지 느려지지 않게 한다.
## 설정 「흔들림 · 번쩍임 줄이기」 를 켜면 그만큼 짧아진다.
extends Node

const CREEP := 0.06

var _left := 0.0
var _resume: Callable


## resume = 원래 배속을 다시 거는 일 (Battle.apply_speed)
func _init(resume: Callable) -> void:
	name = "HitStop"
	_resume = resume
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	set_process(_left > 0.0)


func hold(sec: float) -> void:
	_left = maxf(_left, sec * Calm.shake())
	if _left <= 0.0:
		return
	Engine.time_scale = CREEP
	set_process(true)


func _process(delta: float) -> void:
	_left -= delta / maxf(Engine.time_scale, 0.01)
	if _left > 0.0 and not get_tree().paused:
		return
	_left = 0.0
	set_process(false)
	_resume.call()
