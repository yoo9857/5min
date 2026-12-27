## 버전 관리 세이브 파일 (게임 내용을 모른다). 프로필·설정처럼 잃으면 안 되는 작은 데이터용.
## 쓰기: 임시 파일에 다 쓴 뒤 → 기존 파일을 .bak 으로 → 임시 파일을 본 파일로 (쓰다 꺼져도 둘 중 하나는 멀쩡).
## 읽기: 본 파일 → 임시 파일(바꿔 끼우기 직전에 꺼졌으면 가장 새것) → .bak → 기본값 순. 체크섬이 안 맞거나 JSON 이 깨졌으면 다음 후보로.
## 읽지 못한 본 파일(깨짐 · 더 새 버전)은 다음 저장 때 .kept 로 치워 둔다: 백업 자리로 옮기면 방금 살려 준 멀쩡한 백업을 덮는다.
## 버전: 파일 버전이 낮으면 migrations[버전] 을 차례로 적용, 높으면(새 버전 앱에서 쓴 파일) 읽지 않는다.
## 기본값과 합치기: 빠진 키는 기본값으로 채우고, 타입이 다른 값은 기본값으로 바꾼다 (새 항목이 늘어도 옛 세이브가 안 깨짐).
class_name SaveStore
extends RefCounted

const BACKUP_SUFFIX := ".bak"
const TEMP_SUFFIX := ".tmp"
const KEPT_SUFFIX := ".kept"
const SOURCE_MAIN := "main"
const SOURCE_TEMP := "temp"
const SOURCE_BACKUP := "backup"
const SOURCE_DEFAULT := "default"

var path := ""
var version := 1
## 마지막 load_data 가 어디서 읽었는지 (main / temp / backup / default)
var last_source := ""
## 마지막 load/save 에서 만난 문제 (없으면 빈 문자열). 기본값으로 시작한 첫 실행은 문제가 아니다.
var last_error := ""
var _defaults: Dictionary = {}
var _migrations: Dictionary = {}
## 본 파일이 있는데 읽지 못했다
var _spoiled := false


## migrations: { 옛 버전(int): Callable(data: Dictionary) -> Dictionary } — 버전 n 데이터를 n+1 로 바꾼다
func _init(p_path: String, p_version: int, defaults: Dictionary, migrations: Dictionary = {}) -> void:
	path = p_path
	version = maxi(1, p_version)
	_defaults = defaults.duplicate(true)
	_migrations = migrations


func load_data() -> Dictionary:
	last_error = ""
	_spoiled = false
	var problems: PackedStringArray = []
	for candidate: Array in [[path, SOURCE_MAIN], [path + TEMP_SUFFIX, SOURCE_TEMP], [path + BACKUP_SUFFIX, SOURCE_BACKUP]]:
		if not FileAccess.file_exists(candidate[0]):
			continue
		var read := _read(candidate[0])
		if read["error"] == "":
			last_source = candidate[1]
			if not problems.is_empty():
				last_error = "; ".join(problems)
			return merge_defaults(read["data"], _defaults)
		_spoiled = _spoiled or candidate[1] == SOURCE_MAIN
		problems.append("%s: %s" % [candidate[1], read["error"]])
	last_source = SOURCE_DEFAULT
	last_error = "; ".join(problems)
	return _defaults.duplicate(true)


func save_data(data: Dictionary) -> bool:
	last_error = ""
	var plain: Variant = JSON.parse_string(JSON.stringify(data))
	if not (plain is Dictionary):
		return _save_failed("JSON 으로 바꿀 수 없는 값이 있음")
	var envelope := { "version": version, "saved_at": int(Time.get_unix_time_from_system()), "checksum": checksum(plain), "data": plain }
	var tmp := path + TEMP_SUFFIX
	var dir_err := DirAccess.make_dir_recursive_absolute(_abs(path).get_base_dir())
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		return _save_failed("폴더 만들기 실패 (%s)" % error_string(dir_err))
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return _save_failed("임시 파일 열기 실패 (%s)" % error_string(FileAccess.get_open_error()))
	f.store_string(JSON.stringify(envelope, "\t"))
	f.flush()
	var write_err := f.get_error()
	f.close()
	if write_err != OK or _read(tmp)["error"] != "":
		DirAccess.remove_absolute(_abs(tmp))
		return _save_failed("임시 파일 쓰기 확인 실패 (%s)" % error_string(write_err))
	var aside := path + (KEPT_SUFFIX if _spoiled else BACKUP_SUFFIX)
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(aside):
			DirAccess.remove_absolute(_abs(aside))
		var moved := DirAccess.rename_absolute(_abs(path), _abs(aside))
		if moved != OK:
			return _save_failed("기존 파일을 옮기기 실패 (%s)" % error_string(moved))
	var to_main := DirAccess.rename_absolute(_abs(tmp), _abs(path))
	if to_main != OK:
		DirAccess.rename_absolute(_abs(aside), _abs(path))
		return _save_failed("새 파일로 바꾸기 실패 (%s) — 옮긴 것을 되돌림" % error_string(to_main))
	_spoiled = false
	return true


## 파일 하나를 읽어 { data, error }. 형식·체크섬·버전·마이그레이션까지 확인한다.
func _read(file_path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(file_path)
	if text.is_empty():
		return { "data": {}, "error": "비어 있거나 읽기 실패" }
	var env: Variant = JsonIO.parse(text, file_path)["data"]
	if not (env is Dictionary) or not ((env as Dictionary).get("data") is Dictionary):
		return { "data": {}, "error": "형식이 깨짐" }
	var data: Dictionary = env["data"]
	if str(env.get("checksum", "")) != checksum(data):
		return { "data": {}, "error": "체크섬 불일치 (손상되었거나 수정됨)" }
	var from := int(env.get("version", 0))
	if from > version:
		return { "data": {}, "error": "더 새 버전(%d)의 세이브 — 앱 업데이트 필요" % from }
	while from < version:
		if not _migrations.has(from):
			return { "data": {}, "error": "버전 %d → %d 변환 방법이 없음" % [from, from + 1] }
		var next: Variant = (_migrations[from] as Callable).call(data)
		if not (next is Dictionary):
			return { "data": {}, "error": "버전 %d 변환 실패" % from }
		data = next
		from += 1
	return { "data": data, "error": "" }


func _save_failed(msg: String) -> bool:
	last_error = msg
	GameLog.error("Save", "%s 저장 실패: %s" % [path, msg])
	return false


static func checksum(data: Variant) -> String:
	return JSON.stringify(data, "", true).sha256_text()


## 기본값의 모양을 기준으로 합친다: 빠진 키 → 기본값, 타입이 다르면 → 기본값, 기본값에 없는 키는 그대로 둔다(앞으로 쓸 수도 있으니).
static func merge_defaults(data: Dictionary, defaults: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	for key: Variant in defaults:
		var want: Variant = defaults[key]
		if not out.has(key):
			out[key] = want.duplicate(true) if (want is Dictionary or want is Array) else want
		elif want is Dictionary:
			out[key] = merge_defaults(out[key], want) if out[key] is Dictionary else (want as Dictionary).duplicate(true)
		elif not _same_kind(out[key], want):
			out[key] = want
	return out


static func _same_kind(a: Variant, b: Variant) -> bool:
	var numbers := [TYPE_INT, TYPE_FLOAT]
	return typeof(a) == typeof(b) or (typeof(a) in numbers and typeof(b) in numbers)


static func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p)
