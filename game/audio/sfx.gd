## 효과음 (autoload: Sfx). 목록은 data/config/sfx.json, 파일은 tools/audio/gen_sfx.py 가 합성한 art/audio/sfx/<이름>.wav.
## 전투 신호(Events)를 듣고 알아서 틀고, 화면 쪽은 Sfx.play("click") 처럼 이름으로 부른다. 크기는 설정의 소리 크기(Master 버스)를 따른다.
## 같은 소리는 min_gap_sec 안에 다시 틀지 않는다 (수십 마리가 한꺼번에 맞아도 한 번만). 파일이 없으면 경고 한 번 남기고 조용히 넘어간다.
extends Node

const TAG := "Sfx"
const SPEC_PATH := "res://data/config/sfx.json"

var _sounds: Dictionary = {}
var _streams: Dictionary = {}
var _last_ms: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _rng := RandomNumberGenerator.new()
var _circle_hp := -1.0
var _player_hp := -1.0
## 지금까지 실제로 튼 횟수 (이름 → 수). 테스트 · 검증용
var played: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var read := JsonIO.read(SPEC_PATH)
	if not (read["data"] is Dictionary):
		GameLog.error(TAG, "효과음 목록 읽기 실패: %s" % read.get("error", ""))
		return
	var spec: Dictionary = read["data"]
	_sounds = spec.get("sounds", {})
	for id: String in _sounds:
		var path := str(spec.get("dir", "")) + id + ".wav"
		if ResourceLoader.exists(path):
			_streams[id] = load(path)
	for i: int in int(spec.get("voices", 8)):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	Events.monster_hit.connect(func(_at: Vector3, _amount: float, crit: bool) -> void: play("crit" if crit else "hit"))
	Events.monster_killed.connect(func(_id: String, _at: Vector3, _gold: int) -> void: play("kill"))
	Events.tower_built.connect(func(_id: String, _index: int) -> void: play("build"))
	Events.build_failed.connect(func(_message: String) -> void: play("deny"))
	Events.gate_warning.connect(func(_warnings: Array[Dictionary], _lead: float) -> void: play("warn"))
	Events.boss_spawned.connect(func(_id: String) -> void: play("boss"))
	Events.battle_ended.connect(func(victory: bool, _reason: String, _summary: Dictionary) -> void: play("win" if victory else "lose"))
	Events.circle_hp_changed.connect(_on_circle_hp)
	Events.player_hp_changed.connect(_on_player_hp)


## 이름으로 한 번 튼다. 틀었으면 true (목록에 없거나, 파일이 없거나, 방금 튼 소리면 false).
func play(sound: String) -> bool:
	if not _sounds.has(sound):
		GameLog.warn_once("sfx:" + sound, TAG, "효과음 '%s' 이 목록(data/config/sfx.json)에 없음" % sound)
		return false
	var def: Dictionary = _sounds[sound]
	var now := Time.get_ticks_msec()
	if _last_ms.has(sound) and now - int(_last_ms[sound]) < int(float(def.get("min_gap_sec", 0.0)) * 1000.0):
		return false
	if not _streams.has(sound) or _voices.is_empty():
		GameLog.warn_once("sfx-file:" + sound, TAG, "효과음 파일 '%s.wav' 없음 → python tools/audio/gen_sfx.py" % sound)
		return false
	_last_ms[sound] = now
	played[sound] = int(played.get(sound, 0)) + 1
	var voice := _voices[_next_voice % _voices.size()]
	_next_voice += 1
	var jitter := float(def.get("pitch_jitter", 0.0))
	voice.stream = _streams[sound]
	voice.volume_db = float(def.get("volume_db", 0.0))
	voice.pitch_scale = 1.0 + _rng.randf_range(-jitter, jitter)
	voice.play()
	return true


## 소환을 건너뛸 때 아직 차오르는 소리가 결과로 넘어가지 않게 해당 음원만 멈춘다.
func stop(sound: String) -> void:
	if not _streams.has(sound):
		return
	for voice: AudioStreamPlayer in _voices:
		if voice.playing and voice.stream == _streams[sound]:
			voice.stop()
	_last_ms.erase(sound)


func _on_circle_hp(current: float, _maximum: float) -> void:
	if _circle_hp >= 0.0 and current < _circle_hp:
		play("circle_hit")
	_circle_hp = current


func _on_player_hp(current: float, _maximum: float) -> void:
	if _player_hp >= 0.0 and current < _player_hp:
		play("hurt")
	_player_hp = current
