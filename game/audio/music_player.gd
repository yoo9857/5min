## 배경음악 (Sfx.music). 목록은 data/config/music.json, 파일은 art/audio/music/<곡>.ogg — tools/audio/gen_music_eleven.py 로 만들고
## 반복 구간은 .import 의 loop · loop_offset 에 있다. 장면을 떠나기 시작하면 (출전 버튼) 하던 곡을 짧게 빼고, 새 장면이 보이고 start_delay_sec 뒤에
## (start_after_sfx 신호음이 울리는 중이면 끝날 때까지 기다렸다가) 그 장면의 곡을 처음(도입부)부터 튼다 → 출전 신호음 · 첫 북소리로 "시작한다" 는 느낌. 보스가 나오면 보스 곡으로 서서히 넘기고, 전투가 끝나면 서서히 멈춘다.
## 곡이 목록에 없거나 파일이 없으면 조용히 멈춘다. 크기는 Music 버스 → Master (설정의 소리 크기 · 리미터).
class_name MusicPlayer
extends Node

const TAG := "Music"
const SPEC_PATH := "res://data/config/music.json"
const BUS := &"Music"
const SILENT_DB := -60.0

## 지금 트는 곡 ("" = 멈춤)
var current := ""
var _spec: Dictionary = {}
var _decks: Array[AudioStreamPlayer] = []
var _event_streams: Dictionary = {}
var _active := 0
var _fade_sec := 1.0
var _fade_left := 0.0
var _from_db := SILENT_DB
var _to_db := SILENT_DB
## 새 장면이 보인 뒤 틀 곡 · 남은 기다림
var _pending := ""
var _pending_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	var read := JsonIO.read(SPEC_PATH)
	if read["data"] is Dictionary:
		_spec = read["data"]
	else:
		GameLog.error(TAG, "배경음악 목록 읽기 실패: %s" % read.get("error", ""))
	_ensure_bus()
	var events: Dictionary = _spec.get("events", {})
	for track: String in events.values():
		var path := str(_spec.get("dir", "")) + track + ".ogg"
		if track != "" and ResourceLoader.exists(path):
			_event_streams[track] = load(path) as AudioStream
	for i: int in 2:
		var deck := AudioStreamPlayer.new()
		deck.bus = BUS
		add_child(deck)
		_decks.append(deck)
	Router.transition_started.connect(func(_path: String) -> void: leave())
	Router.transition_finished.connect(on_scene)
	Events.boss_spawned.connect(func(_id: String) -> void: _on_event("boss_spawned"))
	Events.battle_ended.connect(func(_victory: bool, _reason: String, _summary: Dictionary) -> void: play(""))


## 장면을 떠나기 시작했다 (버튼을 누른 순간): 하던 곡을 짧게 뺀다
func leave() -> void:
	_pending = ""
	play("", _sec("leave_fade_sec", 0.4))


## 게임 종료나 녹화 종료에는 다음 프레임이 보장되지 않으므로 양쪽 재생을 즉시 닫는다.
func stop_now() -> void:
	set_process(false)
	_pending = ""
	current = ""
	_fade_left = 0.0
	for deck: AudioStreamPlayer in _decks:
		deck.stop()
		deck.stream = null


## 새 장면이 보였다: start_delay_sec 뒤에 그 장면의 곡을 도입부부터 (목록에 없으면 멈춘 채)
func on_scene(path: String) -> void:
	var scenes: Dictionary = _spec.get("scenes", {})
	var track := str(scenes.get(path, ""))
	if track == current and track != "":
		return
	_pending = track
	_pending_left = _sec("start_delay_sec", 0.0)
	if _pending_left <= 0.0:
		_start_pending()
	else:
		set_process(true)


## 곡을 바꾼다 (fade 초 동안 섞어서, 음수면 fade_sec). "" 이면 서서히 멈춤. 이미 트는 곡이면 그대로.
func play(track: String, fade := -1.0) -> void:
	if track == current:
		return
	var tracks: Dictionary = _spec.get("tracks", {})
	var path := str(_spec.get("dir", "")) + track + ".ogg"
	if track != "" and (not tracks.has(track) or not ResourceLoader.exists(path)):
		GameLog.warn_once("music:" + track, TAG, "배경음악 '%s' 이 목록에 없거나 파일이 없음 → python tools/audio/gen_music_eleven.py" % track)
		track = ""
	if track == current:
		return
	var old := _decks[_active]
	_active = 1 - _active
	var deck := _decks[_active]
	current = track
	_from_db = old.volume_db if old.playing else SILENT_DB
	_to_db = SILENT_DB
	if track != "":
		var def: Dictionary = tracks[track]
		deck.stream = _event_streams[track] if _event_streams.has(track) else load(path) as AudioStream
		deck.volume_db = SILENT_DB
		deck.play()
		_to_db = float(def.get("volume_db", 0.0))
	_fade_sec = maxf(0.01, fade if fade >= 0.0 else _sec("fade_sec", 1.0))
	_fade_left = _fade_sec
	set_process(true)


func _on_event(event: String) -> void:
	var events: Dictionary = _spec.get("events", {})
	var track := str(events.get(event, ""))
	if track != "":
		_pending = ""
		play(track)


func _start_pending() -> void:
	var track := _pending
	_pending = ""
	_pending_left = 0.0
	if track != "":
		play(track, _sec("enter_fade_sec", 0.05))


func _sec(key: String, fallback: float) -> float:
	return float(_spec.get(key, fallback))


## 서서히 넘기기: 새 곡은 0 → 제 크기, 하던 곡은 제 크기 → 0 (소리 세기로 섞어 가운데서 꺼지지 않게) + 새 장면 곡 기다리기
func _process(delta: float) -> void:
	if _pending != "":
		_pending_left -= delta
		if _pending_left <= 0.0 and not Sfx.is_playing(str(_spec.get("start_after_sfx", ""))):
			_start_pending()
	if _fade_left > 0.0:
		_fade_left = maxf(0.0, _fade_left - delta)
		var k := 1.0 - _fade_left / _fade_sec
		var incoming := _decks[_active]
		var outgoing := _decks[1 - _active]
		if incoming.playing:
			incoming.volume_db = linear_to_db(maxf(1e-4, db_to_linear(_to_db) * k))
		if outgoing.playing:
			outgoing.volume_db = linear_to_db(maxf(1e-4, db_to_linear(_from_db) * (1.0 - k)))
		if _fade_left <= 0.0:
			outgoing.stop()
			if current == "":
				incoming.stop()
	if _fade_left <= 0.0 and _pending == "":
		set_process(false)


func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	var i := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, &"Master")
