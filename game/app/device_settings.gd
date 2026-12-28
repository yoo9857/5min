## 이 기기에만 맞는 설정 (화면 방향 · 전체 화면 · 그래픽 · 프레임). Profile 의 기록과 다른 파일(profile.device.json)에 둔다
## → 기록(profile.json)이 스팀 클라우드로 옮겨 가도 다른 PC · 스팀 덱의 화면 설정을 덮지 않는다 (docs/STEAM.md 5-1).
## 게임 안에서는 다른 설정과 똑같이 Profile.setting() 으로 읽고 쓴다: 나누는 것은 파일에 쓸 때, 합치는 것은 읽을 때뿐이다.
extends RefCounted

const KEYS: Array[String] = ["graphics", "fps", "fullscreen", "landscape", "screen_picked"]

## 기기 파일에 아직 쓰지 못한 것이 있다
var unsaved := false
var _store: SaveStore
## 기기 파일에 마지막으로 적은 값 (바뀐 때만 다시 쓴다)
var _saved: Dictionary = {}


static func path_for(profile_path: String) -> String:
	return profile_path.get_basename() + ".device.json"


## 기기 파일의 값을 settings 에 얹는다. 파일이 없으면 기록에 들어 있던 값(예전 세이브)이나 기본값 그대로
func load_into(settings: Dictionary, profile_path: String) -> void:
	_store = SaveStore.new(path_for(profile_path), 1, {})
	_saved = _store.load_data()
	unsaved = false
	if _store.last_error != "":
		GameLog.warn("Profile", "기기 설정 파일 문제 → %s 에서 시작: %s" % [_store.last_source, _store.last_error])
	for key: String in KEYS:
		if _saved.has(key):
			settings[key] = _saved[key]


## 기기 설정을 제 파일에 쓰고, 그것을 뺀 기록을 돌려준다 (data 는 그대로).
## 기록보다 먼저 쓴다: 예전 기록에서 처음 떼어 낼 때 중간에 꺼져도 둘 중 하나에는 남는다
func split(data: Dictionary) -> Dictionary:
	var settings: Dictionary = (data["settings"] as Dictionary).duplicate()
	var here := {}
	for key: String in KEYS:
		if settings.has(key):
			here[key] = settings[key]
			settings.erase(key)
	if here != _saved and _store.save_data(here):
		_saved = here
	unsaved = here != _saved
	var record := data.duplicate()
	record["settings"] = settings
	return record
