## 소리 네 갈래의 크기와 켜고 끄기 (설정 책의 「소리」): 전체 = Master, 배경음악 · 효과음 · 용사 목소리 = 그 아래 갈래 (default_bus_layout.tres).
## 크기를 바꾸는 곳은 여기 하나다: 뽑기 연출이 음악을 낮추는 것(soften)도, 다른 창을 보는 동안 조용히 하는 것(away)도 고른 크기 위에 얹는다.
class_name SoundMix
extends RefCounted

const MUSIC := &"Music"
const EFFECTS := &"Effects"
const VOICE := &"Voice"
## 설정 이름 → 갈래. 켜고 끄기는 <이름>_on
const LEVELS := { "volume": &"Master", "music_volume": MUSIC, "effects_volume": EFFECTS, "voice_volume": VOICE }
const SILENT_DB := -80.0

static var _soft_db := 0.0
static var _gone := false


static func apply() -> void:
	for key: String in LEVELS:
		_set_level(key)


## 제 소리가 중요한 연출 동안 음악을 낮춘다. 0 = 고른 크기 그대로
static func soften(db: float) -> void:
	_soft_db = db
	_set_level("music_volume")


## 창을 떠났다 · 돌아왔다: 설정 「다른 창을 볼 때 소리 끄기」가 켜져 있으면 조용해진다.
## 켜는 동안에는 프로필을 읽기 전에도 불린다 (맥은 창을 만들며 떠남 · 돌아옴을 알린다) → 기억만 하고, 프로필이 열리며 apply 할 때 따른다
static func leave(gone: bool) -> void:
	_gone = gone
	if not Profile.data.is_empty():
		_set_level("volume")


static func _set_level(key: String) -> void:
	var bus := AudioServer.get_bus_index(LEVELS[key])
	var level := clampf(float(Profile.setting(key)), 0.0, 1.0) if bool(Profile.setting(key + "_on")) else 0.0
	if key == "volume" and _gone and bool(Profile.setting("mute_away")):
		level = 0.0
	AudioServer.set_bus_volume_db(bus, linear_to_db(level) - (_soft_db if key == "music_volume" else 0.0) if level > 0.0 else SILENT_DB)
	AudioServer.set_bus_mute(bus, level <= 0.0)
