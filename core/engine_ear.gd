## 엔진이 알린 오류(스크립트 오류 · 못 읽은 그림 · 셰이더 오류)를 받아 기록에 남긴다. 이것이 없으면 플레이어 기기에서 난 스크립트 오류는
## 어디에도 남지 않아 까닭을 찾을 수 없다. 다른 스레드에서도 불리므로 잠그고, 매 프레임 되풀이되는 오류가 기록을 덮지 않게 같은 말은 한 번만 넘긴다.
extends Logger

## 서로 다른 오류를 이만큼 넘긴 뒤에는 새것도 넘기지 않는다
const TOLD_MAX := 100

## 듣는 이: func(line: String). 늘 메인 스레드에서 불린다
var heard := Callable()
var _gate := Mutex.new()
var _told := {}


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	var words := rationale if not rationale.is_empty() else code
	if error_type == ERROR_TYPE_WARNING or words.begins_with("[ERROR]["):
		return
	var told := "%s (%s:%d %s)" % [words, file, line, function]
	_gate.lock()
	var fresh := not _told.has(told) and _told.size() < TOLD_MAX
	if fresh:
		_told[told] = true
	_gate.unlock()
	if fresh and heard.is_valid():
		heard.call_deferred(told)

