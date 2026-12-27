## 저장에 실패했을 때 (저장 공간이 모자람 · 백신이 파일을 잡고 있음) 뒤를 맡는다. Profile 의 자식.
## 조금 뒤 다시 저장해 보고, 그래도 안 되면 stuck 을 알린다 → 로비가 저장 공간을 확인하라고 말한다. 모르고 계속하다 진행을 잃지 않게.
## 앱이 뒤로 가거나 닫힐 때도 못 쓴 것을 마지막으로 한 번 더 쓴다.
extends Node

## 다시 저장해도 안 됐다 (이어서 실패하는 동안 한 번)
signal stuck

const FIRST_SEC := 3.0
const LAST_SEC := 60.0

## 지금 저장이 막혀 있나
var blocked := false
var _wait := FIRST_SEC
var _left := FIRST_SEC


func _process(delta: float) -> void:
	if not Profile.unsaved:
		blocked = false
		_wait = FIRST_SEC
		_left = FIRST_SEC
		return
	_left -= delta
	if _left > 0.0:
		return
	_wait = minf(_wait * 2.0, LAST_SEC)
	_left = _wait
	if not Profile.save_now() and not blocked:
		blocked = true
		stuck.emit()


func _notification(what: int) -> void:
	if (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST) and Profile.unsaved:
		Profile.save_now()
