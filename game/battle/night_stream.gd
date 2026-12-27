## 긴 밤의 스무 종 그림을 전투 중에 뒤에서 조금씩 읽는다: 첫 고리들에 나오는 종만 로딩 화면에서 읽고, 나머지는 나올 차례대로 (docs/PERFORMANCE.md).
## 다 읽은 종은 그림판까지 묶어 두어 처음 나오는 순간에 프레임이 튀지 않는다.
extends Node

const Background := preload("res://core/background.gd")
const SHARP := preload("res://game/entities/sharp_sheet.gd")

## 남은 종 (SpriteVisual 의 그림 이름), 지금 읽는 종의 파일들
var _queue: Array[String] = []
var _files: PackedStringArray = []
var _now := ""
var _held: Array[Resource] = []


func want(sprites: Array[String]) -> void:
	_queue.append_array(sprites)
	set_process(true)


func waiting() -> int:
	return _queue.size() + int(_now != "")


## 읽는 도중에 전투를 떠나면 맡긴 그림을 받아 놓아준다 (받지 않으면 엔진이 앱을 끌 때까지 들고 있다)
func _exit_tree() -> void:
	for path: String in _files:
		ResourceLoader.load_threaded_get(path)
	_files.clear()


func _process(_delta: float) -> void:
	if _now == "":
		if _queue.is_empty():
			set_process(false)
			return
		_now = _queue.pop_front()
		for path: String in SHARP.pictures(SpriteVisual.SPRITE_DIR + _now + "/", _now.get_file()):
			if not ResourceLoader.has_cached(path) and Background.read(path, "Texture2D") == OK:
				_files.append(path)
		return
	for i: int in range(_files.size() - 1, -1, -1):
		var status := ResourceLoader.load_threaded_get_status(_files[i])
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_held.append(ResourceLoader.load_threaded_get(_files[i]))
		_files.remove_at(i)
	SpriteVisual.frames_of(_now)
	_held.clear()
	_now = ""
