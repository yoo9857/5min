## 전역 로그 (autoload: GameLog)
## 모든 모듈은 print/push_error 대신 이걸 쓴다. 나중에 서버 전송으로 바꿀 때 여기만 고치면 된다.
## - 콘솔 출력 + 파일(user://logs/game.log, 크기가 넘으면 game.1.log 로 밀어냄)
## - 최근 RECENT_MAX 줄을 메모리에 보관 → 오류 화면·문의하기에서 그대로 보여 주거나 보낼 수 있다.
## - 엔진이 알린 오류(스크립트 오류 등)도 같은 파일에 남긴다 (engine_ear.gd).
## - 켤 때 표시를 두고 제대로 꺼질 때 지운다 → 표시가 남아 있으면 지난번에 튕겼다 (broke_last). 앱이 뒤로 간 동안에는 표시를 지운다: 그때 끄는 것은 기기가 하는 정상적인 일이다.
extends Node

enum Level { DEBUG, INFO, WARN, ERROR }

const ScriptKind := preload("res://core/script_kind.gd")
const EngineEar := preload("res://core/engine_ear.gd")
const LOG_DIR := "user://logs/"
const LOG_FILE := "game.log"
const LOG_OLD := "game.1.log"
const RUNNING := "running"
const LOG_MAX_BYTES := 512 * 1024
const RECENT_MAX := 200

var min_level: Level = Level.DEBUG if OS.is_debug_build() else Level.WARN
## 파일에 남길 최소 수준 (콘솔보다 넓게: 배포판에서도 INFO 까지 남겨 원인을 추적)
var file_level: Level = Level.INFO
var error_count: int = 0
var warn_count: int = 0
## 같은 경고가 매 프레임 쏟아지지 않도록 key 단위로 1회만 출력
var _once_keys: Dictionary = {}
var _recent: PackedStringArray = []
var _file: FileAccess
var _file_broken := false
## 지난번에 튕겼나 (표시가 남아 있었다)
var broke_last := false
var _ear := EngineEar.new()
## 자동 로드가 시작된 때 (켠 뒤 ms). 그 앞은 엔진이 창과 묶음 파일을 여는 시간이다
var born_ms := Time.get_ticks_msec()


## 거의 가장 먼저 만들어지는 자동 로드라 여기서 등록한다: 다음 자동 로드부터 모든 스크립트가 빨리 읽힌다
func _init() -> void:
	ScriptKind.install()
	_ear.heard = _on_engine_error
	OS.add_logger(_ear)
	if _watched():
		broke_last = FileAccess.file_exists(LOG_DIR + RUNNING)
		if broke_last:
			warn("GameLog", "지난번에 제대로 꺼지지 않았다")
		_mark(true)


func _exit_tree() -> void:
	OS.remove_logger(_ear)
	_mark(false)


## 화면 없이 도는 시험 · 도구는 여럿이 함께 켜지므로 세지 않는다
static func _watched() -> bool:
	return DisplayServer.get_name() != "headless"


func _mark(running: bool) -> void:
	if not _watched():
		return
	if not running:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LOG_DIR + RUNNING))
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LOG_DIR))
	var f := FileAccess.open(LOG_DIR + RUNNING, FileAccess.WRITE)
	if f != null:
		f.close()


func _on_engine_error(line: String) -> void:
	var text := "[ERROR][Engine] " + line
	_remember("%s %s" % [Time.get_time_string_from_system(), text])
	_to_file(text, true)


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


## 최근의 경고 · 오류만 (오래된 것부터). 문의에 붙이는 글이라 기기 사용자의 이름이 든 폴더 길은 user:// 로 바꾼다
func troubles(count: int) -> PackedStringArray:
	var out := PackedStringArray()
	for line: String in _recent:
		if line.contains("[WARN]") or line.contains("[ERROR]"):
			out.append(line.replace(OS.get_user_data_dir(), "user:/").left(200))
	return out.slice(maxi(0, out.size() - count))


## 최근 로그 (오래된 것부터). 오류 화면에 붙이거나 문의 메일에 첨부할 때 쓴다.
func recent(count: int = RECENT_MAX) -> PackedStringArray:
	return _recent.slice(maxi(0, _recent.size() - count))


func log_path() -> String:
	return ProjectSettings.globalize_path(LOG_DIR + LOG_FILE)


func _write(level: Level, tag: String, msg: String) -> void:
	var line := "[%s][%s] %s" % [Level.keys()[level], tag, msg]
	if level >= file_level:
		_remember("%s %s" % [Time.get_time_string_from_system(), line])
		_to_file(line, level >= Level.WARN)
	if level < min_level:
		return
	match level:
		Level.ERROR:
			push_error(line)
			printerr(line)
		Level.WARN:
			push_warning(line)
			print(line)
		_:
			print(line)


func _remember(line: String) -> void:
	_recent.append(line)
	if _recent.size() > RECENT_MAX:
		_recent = _recent.slice(_recent.size() - RECENT_MAX)


## 파일 쓰기가 한 번 실패하면 더는 시도하지 않는다 (로그 때문에 게임이 느려지거나 오류가 쌓이지 않게).
func _to_file(line: String, flush_now: bool) -> void:
	if _file_broken:
		return
	if _file == null and not _open_file():
		return
	_file.store_line("%s %s" % [Time.get_datetime_string_from_system(), line])
	if flush_now:
		_file.flush()
	if _file.get_length() > LOG_MAX_BYTES:
		_rotate()


func _open_file() -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LOG_DIR))
	var p := LOG_DIR + LOG_FILE
	_file = FileAccess.open(p, FileAccess.READ_WRITE if FileAccess.file_exists(p) else FileAccess.WRITE)
	if _file == null:
		_file_broken = true
		push_warning("[GameLog] 로그 파일을 열 수 없음: %s" % error_string(FileAccess.get_open_error()))
		return false
	_file.seek_end()
	return true


func _rotate() -> void:
	_file.close()
	_file = null
	var dir := ProjectSettings.globalize_path(LOG_DIR)
	DirAccess.remove_absolute(dir + LOG_OLD)
	DirAccess.rename_absolute(dir + LOG_FILE, dir + LOG_OLD)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_mark(false)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_mark(true)
	elif what == NOTIFICATION_OS_MEMORY_WARNING:
		warn("GameLog", "기기의 메모리가 모자란다 (그래픽 %d MB)" % roundi(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0))
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_PREDELETE) and _file != null:
		_file.flush()
