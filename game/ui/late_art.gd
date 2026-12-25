## 큰 원화를 뒤에서 읽는다: 화면은 축소본으로 먼저 그리고, take() 가 그림을 돌려주면 바꿔 끼운다 (탭을 바꿀 때 멈칫하지 않게).
extends RefCounted

const Background := preload("res://core/background.gd")

static var _jobs: Dictionary = {}
static var _dropped: Array[String] = []


## 다 읽었으면 그림, 아직이거나 없으면 null. 처음 부를 때 읽기 시작한다
static func take(path: String) -> Texture2D:
	_sweep()
	_dropped.erase(path)
	if not _jobs.has(path):
		if not ResourceLoader.exists(path) or Background.read(path, "Texture2D") != OK:
			return null
		_jobs[path] = true
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return null
	return _finish(path)


static func waiting(path: String) -> bool:
	return _jobs.has(path)


## 다 읽기 전에 다른 그림으로 넘어갔다 → 읽기가 끝나는 대로 버린다 (빨리 넘겨도 큰 그림이 쌓이지 않게)
static func drop(path: String) -> void:
	if _jobs.has(path) and not _dropped.has(path):
		_dropped.append(path)


static func _sweep() -> void:
	for path: String in _dropped.duplicate():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_dropped.erase(path)
			_finish(path)


static func _finish(path: String) -> Texture2D:
	_jobs.erase(path)
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_FAILED:
		return null
	return ResourceLoader.load_threaded_get(path) as Texture2D


## 화면을 떠날 때: 읽던 것을 모두 받아 버린다 (남겨 두면 종료 때 새는 것으로 남는다)
static func drain() -> void:
	for path: String in _jobs.keys():
		_finish(path)
	_dropped.clear()
