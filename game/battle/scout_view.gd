## 전장을 조립하는 동안의 정찰 화면. 엔진은 새 물체의 파이프라인(그리는 방법)을 뒤 스레드에서 만들기 시작하지만, 그 물체를 바로 그리면 다 될 때까지 멈춘다:
## 로딩 화면 뒤에서 전장을 그리며 조립하자 아이폰의 첫 판이 0.05 ~ 0.65초씩 서른 번, 모두 3.8초 멈췄다 (2026-12-27).
## 그래서 진짜 화면의 3D 는 꺼 두고, 아무것도 비추지 않는 점 하나짜리 화면만 같은 세계를 그린다 — 준비는 시작되고 기다릴 것은 없다. 다 되면 걷는다.
extends SubViewport

const Background := preload("res://core/background.gd")
const FAR_AWAY := Vector3(0.0, 9000.0, 0.0)
## 맡긴 준비가 끝나기를 기다리는 가장 긴 시간, 줄 선 일이 모두 시작된 뒤 더 두는 프레임
const PATIENCE_MS := 4000
const REST := 6

var _view: Viewport
var _mark := -1
var _asked := 0
var _rest := REST


func _init(view: Viewport) -> void:
	_view = view
	size = Vector2i(2, 2)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var eye := Camera3D.new()
	eye.far = 0.1
	eye.position = FAR_AWAY
	add_child(eye)


func _enter_tree() -> void:
	_view.disable_3d = true


## 전투를 어떻게 떠나든 화면은 돌려놓는다
func _exit_tree() -> void:
	_view.disable_3d = false
	if _mark >= 0:
		Background.join(_mark)
		_mark = -1


## 지금까지 맡긴 준비가 끝났나: 맨 뒤에 빈 일을 하나 세워 그것이 끝나면 앞의 일은 모두 시작된 것이다
func settled() -> bool:
	if _mark < 0:
		_mark = Background.run(func() -> void: pass, "Scout")
		_asked = Time.get_ticks_msec()
		_rest = REST
		return false
	if not WorkerThreadPool.is_task_completed(_mark) and Time.get_ticks_msec() - _asked < PATIENCE_MS:
		return false
	_rest -= 1
	return _rest <= 0
