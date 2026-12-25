## 게임 끝내기: 로비의 첫 화면에서 뒤로 가기(안드로이드) · Esc(PC)를 sec 초 안에 두 번 누르면 끝난다. 한 번 잘못 눌러 꺼지지 않게.
## iOS 에는 스스로 꺼지는 앱을 두지 않는다 (Apple 지침) → 아무 일도 하지 않는다.
extends RefCounted

## 끝내는 일 (테스트가 바꿔 끼운다)
var quit: Callable = _close
var _until := 0


## 눌렀다. 「한 번 더 누르면 끝」 안내를 보여야 하면 true
func again(sec: float) -> bool:
	if OS.has_feature("ios"):
		return false
	if Time.get_ticks_msec() < _until:
		quit.call()
		return false
	_until = Time.get_ticks_msec() + int(sec * 1000.0)
	return true


## 창의 닫기 단추와 같은 알림을 먼저 보낸다 (Profile 이 아직 못 쓴 저장을 마친다)
func _close() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	tree.quit()
