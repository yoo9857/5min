## 전역 로그 (autoload: GameLog)
## 모든 모듈은 print/push_error 대신 이걸 쓴다. 나중에 파일 저장·서버 전송으로 바꿀 때 여기만 고치면 된다.
extends Node

enum Level { DEBUG, INFO, WARN, ERROR }

var min_level: Level = Level.DEBUG if OS.is_debug_build() else Level.WARN
var error_count: int = 0
var warn_count: int = 0
## 같은 경고가 매 프레임 쏟아지지 않도록 key 단위로 1회만 출력
var _once_keys: Dictionary = {}


func debug(tag: String, msg: String) -> void:
	_write(Level.DEBUG, tag, msg)


func info(tag: String, msg: String) -> void:
	_write(Level.INFO, tag, msg)


func warn(tag: String, msg: String) -> void:
	warn_count += 1
	_write(Level.WARN, tag, msg)


func error(tag: String, msg: String) -> void:
	error_count += 1
	_write(Level.ERROR, tag, msg)


## key당 한 번만 경고 (풀 고갈처럼 반복되는 상황용)
func warn_once(key: String, tag: String, msg: String) -> void:
	if _once_keys.has(key):
		return
	_once_keys[key] = true
	warn(tag, msg)


func _write(level: Level, tag: String, msg: String) -> void:
	if level < min_level:
		return
	var line := "[%s][%s] %s" % [Level.keys()[level], tag, msg]
	match level:
		Level.ERROR:
			push_error(line)
			printerr(line)
		Level.WARN:
			push_warning(line)
			print(line)
		_:
			print(line)
