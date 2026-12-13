## 이야기 화면 그림 (art/story/<이름>.png|jpg, tools/art/gen_story.py 가 만든다). 없으면 null → 쓰는 쪽이 도형으로 그린다.
## 한 번 읽은 그림은 여기서 붙들고 있는다: _draw 안에서 잠깐 받아 그리기만 하면 그림이 바로 풀려 흰 네모로 나온다.
class_name StoryArt
extends RefCounted

const DIR := "res://art/story/"
const TRAILS_FILE := "trails.json"
const META_FILE := "meta.json"

static var _held: Dictionary = {}
static var _trails: Dictionary = {}
static var _meta: Dictionary = {}


static func tex(art_name: String) -> Texture2D:
	if art_name == "":
		return null
	if _held.has(art_name):
		return _held[art_name]
	var found: Texture2D = null
	for ext: String in [".jpg", ".png"]:
		var path := DIR + art_name + ext
		if found == null and ResourceLoader.exists(path):
			found = load(path) as Texture2D
	_held[art_name] = found
	return found


## 그 지도의 스테이지 사이 길 (tools/art/gen_story.py trails 가 그림 속 모래길에서 찾은 것): 구간마다 점들 (0~1). 없으면 빈 배열
static func trails(art_name: String) -> Array:
	if _trails.is_empty() and FileAccess.file_exists(DIR + TRAILS_FILE):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + TRAILS_FILE))
		if parsed is Dictionary:
			_trails = parsed
	var found: Variant = _trails.get(art_name, [])
	return found if found is Array else []


## 그림에 딸린 값 (art/story/meta.json — 테두리의 9분할 여백 등, gen_story.py process 가 쓴다). 없으면 빈 사전
static func meta(art_name: String) -> Dictionary:
	if _meta.is_empty() and FileAccess.file_exists(DIR + META_FILE):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + META_FILE))
		if parsed is Dictionary:
			_meta = parsed
	var found: Variant = _meta.get(art_name, {})
	return found if found is Dictionary else {}

