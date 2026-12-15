## 개발용 자동 갱신 (autoload DevReload). 디버그 실행 + 명령줄 --dev-reload 일 때만 켜진다 (출시 빌드에서는 아무것도 안 함).
## tools/dev_run.py 가 파일 변경을 감지해 FLAG_PATH 에 { stamp, paths, restart } 를 쓰면:
## - restart = true (항상 떠 있는 핵심 스크립트·프로젝트 설정이 바뀜) → 같은 명령줄로 게임을 다시 켠다.
## - 아니면 바뀐 스크립트를 다시 컴파일하고 리소스를 캐시에서 교체한 뒤, before_reenter(게임이 정함: 데이터 다시 읽기 등)를 부르고
##   Router 로 지금 장면에 같은 params 로 다시 들어간다 (창은 그대로).
## 다시 컴파일이 실패하면 안전하게 재시작한다. ALIVE_PATH 에 1초마다 표시를 남겨 dev_run.py 가 게임이 닫힌 걸 안다.
extends Node

signal reloaded(paths: PackedStringArray)

const FLAG_PATH := "res://.godot/dev_reload.json"
const ALIVE_PATH := "res://.godot/dev_alive"
const POLL_SEC := 0.4
const ALIVE_SEC := 1.0
const ARG := "--dev-reload"
## 재시작 직전에 ALIVE_PATH 에 남기는 표시 (tools/dev_run.py RESTART_MARK 와 같아야 한다): 다시 뜨는 동안 감시가 끝나지 않게
const RESTART_MARK := "restart"

var enabled := false
## 지금 장면에 다시 들어가기 직전에 부른다 (paths: 바뀐 res:// 경로들)
var before_reenter: Callable
var _poll_t := 0.0
var _alive_t := 0.0
var _stamp := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = OS.is_debug_build() and ARG in OS.get_cmdline_user_args()
	set_process(enabled)
	if enabled:
		_stamp = float(_read_flag().get("stamp", 0.0))
		GameLog.info("DevReload", "자동 갱신 켜짐 (tools/dev_run.py 가 알려 줌)")


func _process(delta: float) -> void:
	_alive_t -= delta
	if _alive_t <= 0.0:
		_alive_t = ALIVE_SEC
		var f := FileAccess.open(ALIVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(str(Time.get_unix_time_from_system()))
	_poll_t -= delta
	if _poll_t > 0.0:
		return
	_poll_t = POLL_SEC
	var flag := _read_flag()
	var stamp := float(flag.get("stamp", 0.0))
	if stamp <= _stamp:
		return
	_stamp = stamp
	var paths := PackedStringArray(flag.get("paths", []))
	if bool(flag.get("restart", false)):
		restart("핵심 파일 변경: %s" % ", ".join(paths))
	else:
		apply(paths)


## 바뀐 것만 새로 읽고 지금 장면에 다시 들어간다
func apply(paths: PackedStringArray) -> void:
	for p: String in paths:
		if p.ends_with(".gd"):
			var script := load(p) as GDScript
			if script == null:
				continue
			script.source_code = FileAccess.get_file_as_string(p)
			var err := script.reload(true)
			if err != OK:
				restart("%s 다시 컴파일 실패 (%s)" % [p, error_string(err)])
				return
		elif ResourceLoader.exists(p):
			ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_REPLACE)
	if before_reenter.is_valid():
		before_reenter.call(paths)
	GameLog.info("DevReload", "갱신 %d개 → '%s' 다시 들어감" % [paths.size(), Router.current_path])
	reloaded.emit(paths)
	if Router.current_path != "":
		Router.goto(Router.current_path, Router.current_params)


func restart(reason: String) -> void:
	GameLog.info("DevReload", "재시작: %s" % reason)
	var args := OS.get_cmdline_args()
	args.append("--")
	args.append_array(OS.get_cmdline_user_args())
	var f := FileAccess.open(ALIVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(RESTART_MARK)
	OS.set_restart_on_exit(true, args)
	get_tree().quit()


func _read_flag() -> Dictionary:
	if not FileAccess.file_exists(FLAG_PATH):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FLAG_PATH))
	return data if data is Dictionary else {}
