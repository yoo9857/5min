## 스크립트 오류를 센다. GDScript 는 실행 중 오류가 나면 그 함수만 조용히 끝내므로, 세지 않으면 시험이 중간에 멈춰도 통과로 보인다.
extends Logger

var _lock := Mutex.new()
var _hits: Array[String] = []


func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
		error_type: int, _traces: Array[ScriptBacktrace]) -> void:
	if error_type != ERROR_TYPE_SCRIPT:
		return
	_lock.lock()
	_hits.append("%s:%d %s %s" % [file, line, code, rationale])
	_lock.unlock()


## 지난번에 물은 뒤로 새로 난 오류
func take() -> Array[String]:
	_lock.lock()
	var out := _hits
	_hits = []
	_lock.unlock()
	return out
