## 배경음악 (Sfx.music). 목록은 data/config/music.json, 파일은 art/audio/music/<곡>.ogg — tools/audio/gen_music_eleven.py 로 만들고
## 반복 구간은 .import 의 loop · loop_offset 에 있다. 장면을 떠나기 시작하면 (출전 버튼) 하던 곡을 짧게 빼고, 새 장면이 보이고 start_delay_sec 뒤에
## (start_after_sfx 신호음이 울리는 중이면 끝날 때까지 기다렸다가) 그 장면의 곡을 처음(도입부)부터 튼다 → 출전 신호음 · 첫 북소리로 "시작한다" 는 느낌. 보스가 나오면 보스 곡으로 서서히 넘기고, 전투가 끝나면 서서히 멈춘다.
## 이야기 전투는 챕터마다 제 곡 (music.json chapters, 겨울 고개 = 겨울 곡 둘을 판마다 번갈아), 정한 스테이지의 보스는 제 보스 곡 (boss_stages), 레이드 · 무한 모드의 보스도 제 곡 (boss_modes).
## 이기면 승리 소리가 울린 뒤 (victory_delay_sec) 보상 화면 밑에 낮은 승리 곡이 깔린다.
## 곡이 목록에 없거나 파일이 없으면 조용히 멈춘다. 크기는 Music 버스 → Master (설정의 소리 크기 · 리미터).
class_name MusicPlayer
extends Node

const TAG := "Music"
const SPEC_PATH := "res://data/config/music.json"
const BUS := &"Music"
const SILENT_DB := -60.0

## 지금 트는 곡 ("" = 멈춤)
## 이번 판에 보스 곡 · 마지막 1분 곡으로 이미 넘어갔다
var _climax := false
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
var _held := false
## 장면 곡이 배열이면: 들어올 때마다 다음 곡 (처음은 무작위), 장면 곡이면 머무는 동안 rotate_sec 마다 다음 곡으로 서서히 넘긴다.
## 이야기 전투는 chapters[챕터] 가 있으면 장면 곡 대신 그것 (판마다 번갈아, 판 도중엔 안 바꾼다), 보스는 boss_stages[스테이지] 가 있으면 그것
var _list: Array = []
var _list_key := ""
var _turns: Dictionary = {}
var _rotate_left := 0.0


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
	var bosses: Dictionary = _spec.get("boss_stages", {})
	var modes: Dictionary = _spec.get("boss_modes", {})
	for track: String in events.values() + bosses.values() + modes.values():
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
	Events.time_changed.connect(_on_time)
	Events.battle_ended.connect(func(victory: bool, _reason: String, _summary: Dictionary) -> void: _on_battle_ended(victory))


## 장면을 떠나기 시작했다 (버튼을 누른 순간): 하던 곡을 짧게 뺀다
func leave() -> void:
	_pending = ""
	_list = []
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


## 제 소리가 있는 장면(보스 등장) 동안 곡을 미룬다: 하던 곡은 짧게 빼고, 그동안 청한 곡은 기억만 한다. 풀면 그 곡을 도입부부터 튼다.
func hold(on: bool) -> void:
	if on == _held:
		return
	if on:
		var resume := current
		play("", _sec("leave_fade_sec", 0.4))
		if _pending == "":
			_pending = resume
	_held = on
	if not on and _pending != "":
		set_process(true)


## 새 장면이 보였다: start_delay_sec 뒤에 그 장면의 곡을 도입부부터 (목록에 없으면 멈춘 채)
func on_scene(path: String) -> void:
	_climax = false
	var scenes: Dictionary = _spec.get("scenes", {})
	var entry: Variant = scenes.get(path, "")
	var chapter := str(GameDB.stages.get(_story_stage(), {}).get("chapter", "")) if scenes.has(path) else ""
	var chapters: Dictionary = _spec.get("chapters", {})
	if chapters.has(chapter):
		entry = chapters[chapter]
	_list = entry if entry is Array and not (entry as Array).is_empty() else []
	_list_key = path + "|" + chapter
	var track := _next_in_list() if not _list.is_empty() else str(entry)
	if chapters.has(chapter):
		_rotate_left = 0.0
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
	if track == "":
		_pending = ""
	if _held and track != "":
		_pending = track
		return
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


## 보스가 없는 판도 마지막 1분에는 결전의 곡으로 넘어간다 (보스 곡이 이미 흐르면 그대로)
func _on_time(remaining: float, _total: float) -> void:
	if _climax or remaining > _sec("climax_sec", 60.0) or remaining <= 0.0 or _story_stage() == "":
		return
	_climax = true
	_on_event("last_minute")


func _on_event(event: String) -> void:
	_climax = _climax or event == "boss_spawned"
	var events: Dictionary = _spec.get("events", {})
	var track := str(events.get(event, ""))
	var bosses: Dictionary = _spec.get("boss_stages", {})
	var modes: Dictionary = _spec.get("boss_modes", {})
	var mode := str(Router.current_params.get("mode", "story"))
	if event == "boss_spawned" and bosses.has(_story_stage()):
		track = str(bosses[_story_stage()])
	elif event == "boss_spawned" and modes.has(mode):
		track = str(modes[mode])
	if track != "":
		_pending = ""
		play(track)


## 하던 곡을 빼고, 이겼으면 승리 소리가 지나간 뒤에 승리 곡을 튼다 (그 전에 화면을 떠나면 틀지 않는다)
func _on_battle_ended(victory: bool) -> void:
	_list = []
	play("")
	var track := str((_spec.get("events", {}) as Dictionary).get("battle_won", ""))
	if not victory or track == "":
		return
	_pending = track
	_pending_left = _sec("victory_delay_sec", 0.0)
	set_process(true)


func _start_pending() -> void:
	var track := _pending
	_pending = ""
	_pending_left = 0.0
	if track != "":
		play(track, _sec("enter_fade_sec", 0.05))


func _next_in_list() -> String:
	var turn: int = (int(_turns[_list_key]) + 1) % _list.size() if _turns.has(_list_key) else randi() % _list.size()
	_turns[_list_key] = turn
	_rotate_left = _sec("rotate_sec", 0.0)
	return str(_list[turn])


## 지금 장면이 이야기 전투면 그 스테이지 id (Router 가 넘긴 stage_id), 아니면 ""
func _story_stage() -> String:
	var params: Dictionary = Router.current_params
	var id := str(params.get("stage_id", ""))
	return id if str(params.get("mode", "story")) == "story" and GameDB.stages.has(id) else ""


## 제 소리가 중요한 연출(뽑기) 동안 곡을 멈추지 않고 낮춘다. 0 = 제 크기
func soften(db: float) -> void:
	_ensure_bus()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS), -db)


func _sec(key: String, fallback: float) -> float:
	return float(_spec.get(key, fallback))


## 서서히 넘기기: 새 곡은 0 → 제 크기, 하던 곡은 제 크기 → 0 (소리 세기로 섞어 가운데서 꺼지지 않게) + 새 장면 곡 기다리기
func _process(delta: float) -> void:
	if _pending != "" and not _held:
		_pending_left -= delta
		if _pending_left <= 0.0 and not Sfx.is_playing(str(_spec.get("start_after_sfx", ""))):
			_start_pending()
	if not _list.is_empty() and _list.has(current) and not _held and _rotate_left > 0.0:
		_rotate_left -= delta
		if _rotate_left <= 0.0:
			play(_next_in_list())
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
	if _fade_left <= 0.0 and (_pending == "" or _held) and (_list.is_empty() or _rotate_left <= 0.0):
		set_process(false)


func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	var i := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, &"Master")
