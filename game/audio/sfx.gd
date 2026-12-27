## 효과음 (autoload: Sfx). 목록은 data/config/sfx.json, 파일은 art/audio/sfx/<이름>.wav — ElevenLabs 로 만든 소리(tools/audio/gen_sfx_eleven.py,
## docs/SOUND.md) 또는 합성음(tools/audio/gen_sfx.py). <이름>_2.wav · _3.wav 가 있으면 번갈아 튼다 (방금 튼 것은 건너뜀 — 자주 나는 소리의 반복 피로).
## 전투 신호(Events)를 듣고 알아서 틀고, 화면 쪽은 Sfx.play("click") 처럼 이름으로 부른다. 크기는 설정의 효과음 · 용사 목소리(SoundMix)를 따른다.
## 소리 파일 수백 개는 켠 뒤 다른 스레드에서 읽는다 (첫 화면이 그만큼 먼저 뜬다). 다 읽기 전에 부른 소리는 그것만 바로 읽는다.
## 같은 소리는 min_gap_sec 안에 다시 틀지 않는다 (수십 마리가 한꺼번에 맞아도 한 번만). 파일이 없으면 경고 한 번 남기고 조용히 넘어간다.
extends Node

const TAG := "Sfx"
const Background := preload("res://core/background.gd")
const SPEC_PATH := "res://data/config/sfx.json"
## tools/audio/render_skill_mix.py 에서 스킬 원음에 재질별 울림과 초기 반사를 합친다.
const SKILL_MIX := "res://art/audio/skill_mix/"
## 한 소리의 후보 파일 수 상한 (<이름>.wav, <이름>_2.wav … _N.wav)
const MAX_VARIANTS := 4
const PAN := 0.29
const CENTER_WIDTH := 0.23
const CROWD_GAP_MS := 105
const DUCK_DB := 3.8
const DUCK_HOLD := 0.12
const DUCK_RELEASE := 0.25

enum Layer { DETAIL, IMPACT, HERO, SKILL, ALERT }

class Voice extends AudioStreamPlayer:
	var layer := Layer.DETAIL
	var stamp := 0
	var gain := 0.0
	var duck_weight := 0.0

## 제 소리 없이 다른 속성의 소리로 쓰러지는 속성 (해 = 불)
var _fell_as: Dictionary = {}
var _sounds: Dictionary = {}
## 이름 → 후보 소리들 (Array[AudioStream]) · 이름 → 방금 튼 후보 번호
var _streams: Dictionary = {}
var _dir := ""
## 뒤에서 읽는 일의 번호 (-1 = 다 읽음)
var _reading := -1
var _last_pick: Dictionary = {}
var _last_ms: Dictionary = {}
var _voices: Array[Voice] = []
var _stamp := 0
var _crowd_until := 0
var _foe_layers: Dictionary = {}
## 지금 전투의 스테이지 (겨울 고개는 같은 역할도 종마다 소리가 다르다)
var stage_id := ""
var _duck_left := 0.0
var _duck_db := 0.0
var _left_bus: StringName
var _right_bus: StringName
var _rng := RandomNumberGenerator.new()
var _circle_hp := -1.0
var _player_hp := -1.0
## 지금 전투의 용사 (classes.csv id) — 목소리 vo_<줄>_<용사>
var _hero := ""
## 지금까지 실제로 튼 횟수 (이름 → 수). 테스트 · 검증용
var played: Dictionary = {}
## 배경음악 (장면 · 보스 · 전투 끝을 스스로 듣는다)
var music: MusicPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	var read := JsonIO.read(SPEC_PATH)
	if not (read["data"] is Dictionary):
		GameLog.error(TAG, "효과음 목록 읽기 실패: %s" % read.get("error", ""))
		return
	var spec: Dictionary = read["data"]
	_sounds = spec.get("sounds", {})
	_dir = str(spec.get("dir", ""))
	var got := {}
	_reading = Background.run(_read_all.bind(got), "Sfx")
	_fell_as = spec.get("fell_as", {})
	_left_bus = _pan_bus(&"Battle Left", -PAN)
	_right_bus = _pan_bus(&"Battle Right", PAN)
	music = MusicPlayer.new()
	add_child(music)
	for i: int in int(spec.get("voices", 8)):
		var voice := Voice.new()
		add_child(voice)
		_voices.append(voice)
	Events.monster_attacked.connect(_on_foe)
	Events.monster_winding.connect(_on_foe_winding)
	Events.monster_hit.connect(func(at: Vector3, _amount: float, crit: bool, _edge: float) -> void: play("crit" if crit else "hit", at))
	Events.monster_killed.connect(func(id: String, at: Vector3, _gold: int) -> void: play(_own("kill_" + GameDB.FROST.look(stage_id, id), "kill"), at))
	Events.monster_fell.connect(func(fate: StringName, at: Vector3, _height: float, _push: Vector3) -> void:
		var fall := "fell_" + str(_fell_as.get(str(fate), fate))
		if _sounds.has(fall):
			play(fall, at))
	Events.hero_skill_fired.connect(_on_skill)
	Events.hero_skill_pulsed.connect(_on_skill_landed)
	Events.showdown_started.connect(func(_id: String) -> void: play("skill_holy_light"))
	Events.showdown_won.connect(func() -> void: play("land_holy_light"))
	Events.hero_attacked.connect(func(weapon_type: String, at: Vector3) -> void:
		if _sounds.has("atk_" + weapon_type):
			play("atk_" + weapon_type, at))
	Router.transition_started.connect(func(path: String) -> void:
		if path == Routes.BATTLE:
			play("sortie"))
	Events.tower_built.connect(func(_id: String, _index: int) -> void: play("build"))
	Events.build_failed.connect(func(_message: String) -> void: play("deny"))
	Events.gate_warning.connect(func(_warnings: Array[Dictionary], _lead: float) -> void: play("warn"))
	Events.boss_spawned.connect(func(_id: String) -> void: play("boss"))
	Events.rift_stirred.connect(func(_world: Dictionary, _gate: String, _lead: float) -> void: play("raid_bell_low"))
	Events.rift_opened.connect(func(_world: Dictionary, _gate: String, _sec: float) -> void:
		play("gacha_crack")
		play("land_void_burst"))
	Events.rift_closed.connect(func(_world: Dictionary, _gate: String, sealed: bool) -> void: play("resonance" if sealed else "raid_toll"))
	Events.night_hardened.connect(func(_strike: String, _level: int) -> void: play("raid_echo"))
	Events.battle_ended.connect(func(victory: bool, _reason: String, _summary: Dictionary) -> void: play("win" if victory else "lose"))
	Events.circle_hp_changed.connect(_on_circle_hp)
	Events.player_hp_changed.connect(_on_player_hp)
	Events.hero_spawned.connect(_on_hero_spawned)
	Events.player_downed.connect(func(_player: Node) -> void: _voice("down"))


## 다른 스레드: 목록의 소리를 모두 읽어 got 에 담고, 담은 것은 메인 스레드가 가져간다
func _read_all(got: Dictionary) -> void:
	for id: String in _sounds:
		got[id] = _read(id)
	_take.call_deferred(got)


func _read(id: String) -> Array[AudioStream]:
	var takes: Array[AudioStream] = []
	for k: int in range(1, MAX_VARIANTS + 1):
		var path := _dir + id + (".wav" if k == 1 else "_%d.wav" % k)
		if id.begins_with("skill_") and ResourceLoader.exists(SKILL_MIX + path.get_file()):
			path = SKILL_MIX + path.get_file()
		if not ResourceLoader.exists(path):
			break
		takes.append(load(path) as AudioStream)
	return takes


func _take(got: Dictionary) -> void:
	Background.join(_reading)
	_reading = -1
	for id: String in got:
		if not (got[id] as Array).is_empty():
			_streams[id] = got[id]


## 소리가 있나 (아직 읽는 중이면 이것만 바로 읽는다)
func _has(sound: String) -> bool:
	if not _streams.has(sound) and _reading >= 0:
		var takes := _read(sound)
		if not takes.is_empty():
			_streams[sound] = takes
	return _streams.has(sound)


## 먼저 적중 위치에 스킬 본음을 확보한다. 기합과 시전음은 용사 쪽에서 들린다.
## 공명 필살기(용사 · 무기가 같은 스킬)면 금빛 화음을 위에 겹친다 — 스킬 소리가 간격에 막혀도 공명음은 난다
func _on_skill(skill_id: String, at: Vector3, _radius: float) -> void:
	if ResonanceCheck.firing(get_tree(), skill_id):
		play("resonance", at)
	var sound := "skill_" + skill_id
	if not _sounds.has(sound) or not play(sound, at):
		return
	var hero := get_tree().get_first_node_in_group("players") as Node3D
	var origin := hero.global_position if hero != null else at
	if _is_magic(skill_id):
		play("cast_magic", origin)
	_voice("skill", origin)


## 결정타가 늦게 떨어지는 기술(land_<스킬 id> 이 목록에 있는 것만)은 그 순간에 제 소리를 한 번 더 낸다. follow = 첫 타격이 결정타라 뒤따르는 타격에서 나는 소리
func _on_skill_landed(skill_id: String, at: Vector3, _radius: float, main: bool) -> void:
	var sound := "land_" + skill_id
	if _sounds.has(sound) and (main or bool((_sounds[sound] as Dictionary).get("follow", false))):
		play(sound, at)


## 이름으로 한 번 튼다. 틀었으면 true (목록에 없거나, 파일이 없거나, 방금 튼 소리면 false).
## pitch = 음높이 배수 (이어지는 소리가 한 음씩 오를 때)
func play(sound: String, at := Vector3.INF, pitch := 1.0) -> bool:
	if not _sounds.has(sound):
		GameLog.warn_once("sfx:" + sound, TAG, "효과음 '%s' 이 목록(data/config/sfx.json)에 없음" % sound)
		return false
	var def: Dictionary = _sounds[sound]
	var now := Time.get_ticks_msec()
	if _last_ms.has(sound) and now - int(_last_ms[sound]) < int(float(def.get("min_gap_sec", 0.0)) * 1000.0):
		return false
	if not _has(sound) or _voices.is_empty():
		GameLog.warn_once("sfx-file:" + sound, TAG, "효과음 파일 '%s.wav' 없음 → python tools/audio/gen_sfx.py" % sound)
		return false
	var layer := _layer(sound)
	var voice := _choose_voice(layer)
	if voice == null:
		return false
	_last_ms[sound] = now
	played[sound] = int(played.get(sound, 0)) + 1
	_stamp += 1
	voice.stamp = _stamp
	voice.layer = layer
	var jitter := float(def.get("pitch_jitter", 0.0))
	voice.stream = _pick(sound)
	voice.gain = float(def.get("volume_db", 0.0))
	voice.duck_weight = 1.0 if layer <= Layer.IMPACT or sound == "crit" else 0.0
	if sound == "cast_magic":
		voice.gain -= 6.0
	elif sound.begins_with("atk_"):
		voice.duck_weight = 0.45
	_position(voice, at, sound.begins_with("vo_"))
	if layer == Layer.SKILL or sound in ["boss", "warn", "win", "lose"] or _boss_moment(sound, layer):
		_duck_left = DUCK_HOLD + DUCK_RELEASE
		_duck_db = DUCK_DB
		_set_detail_level()
		set_process(true)
	voice.volume_db = voice.gain - _duck_db * voice.duck_weight
	voice.pitch_scale = pitch * (1.0 + _rng.randf_range(-jitter, jitter))
	voice.play()
	return true


## 휘두름과 실제 피해는 별개다. 짧은 잡몹 소리는 무리에서 한 번만 내고 정예와 보스에게는 고유한 박자를 남긴다.
func _on_foe(id: String, origin: Vector3, target: Vector3) -> void:
	var sound := "foe_" + GameDB.FROST.look(stage_id, id)
	var at := origin.lerp(target, 0.65)
	if _foe_layer(sound) != Layer.DETAIL:
		play(sound, at)
		return
	var now := Time.get_ticks_msec()
	if now >= _crowd_until and play(sound, at):
		_crowd_until = now + CROWD_GAP_MS


## 보스가 때리는 순간과 쓰러지는 순간에는 잔 타격 소리가 잠깐 물러난다
func _boss_moment(sound: String, layer: Layer) -> bool:
	return (sound.begins_with("foe_") and layer == Layer.HERO) or (sound.begins_with("kill_") and layer == Layer.ALERT)


## 보스가 팔을 들기 시작할 때의 낮은 예고음 (목록에 rise_<모습> 이 있는 마물만)
func _on_foe_winding(id: String, unit: Node3D, _way: Vector3, _sec: float) -> void:
	var sound := "rise_" + GameDB.FROST.look(stage_id, id)
	if _sounds.has(sound):
		play(sound, unit.global_position)


## 마물 소리의 무게: 작은 마물은 가장 먼저 양보하고, 정예 · 보스는 용사의 타격과 나란히 남는다
func _foe_layer(sound: String) -> Layer:
	if _foe_layers.has(sound):
		return _foe_layers[sound]
	var kill := sound.begins_with("kill_")
	var def: Dictionary = GameDB.monsters.get(GameDB.FROST.role_of(sound.substr(sound.find("_") + 1)), {})
	var layer := Layer.IMPACT if kill else Layer.DETAIL
	if bool(def.get("is_boss", false)):
		layer = Layer.ALERT if kill else Layer.HERO
	elif bool(def.get("is_elite", false)):
		layer = Layer.HERO if kill else Layer.IMPACT
	_foe_layers[sound] = layer
	return layer


## 짧고 잦은 소리부터 양보한다. 버튼과 보상 연출은 전투 소리와 겹쳐도 응답해야 한다.
func _layer(sound: String) -> Layer:
	if sound.begins_with("foe_") or sound.begins_with("kill_") or sound.begins_with("rise_"):
		return _foe_layer(sound)
	if sound.begins_with("skill_") or sound.begins_with("land_"):
		return Layer.SKILL
	if sound.begins_with("atk_") or sound.begins_with("vo_") or sound == "cast_magic" or sound in ["crit", "hurt", "circle_hit"]:
		return Layer.HERO
	if sound.begins_with("burst_") or sound in ["hit", "kill", "cannon_fire", "heal_chime"]:
		return Layer.IMPACT
	if sound.begins_with("tower_") or sound in ["arrow_whoosh", "laser_beam", "ice_pulse"]:
		return Layer.DETAIL
	return Layer.ALERT


func _choose_voice(layer: Layer) -> Voice:
	var oldest: Voice
	for voice: Voice in _voices:
		if not voice.playing:
			return voice
		if voice.layer > layer:
			continue
		if oldest == null or voice.layer < oldest.layer or (voice.layer == oldest.layer and voice.stamp < oldest.stamp):
			oldest = voice
	return oldest


## 큰 기술과 예고가 울릴 때만 일반 타격 배경을 살짝 줄였다가 부드럽게 되돌린다.
func _process(delta: float) -> void:
	var prev := _duck_left
	_duck_left = maxf(0.0, _duck_left - delta)
	if _duck_left < DUCK_RELEASE and prev > 0.0:
		_duck_db = DUCK_DB * smoothstep(0.0, DUCK_RELEASE, _duck_left)
		_set_detail_level()
	if _duck_left <= 0.0:
		set_process(false)


func _set_detail_level() -> void:
	for voice: Voice in _voices:
		if voice.playing and voice.duck_weight > 0.0:
			voice.volume_db = voice.gain - _duck_db * voice.duck_weight


## 카메라를 기준으로 양쪽에 살짝 펼친다. 화면 밖은 거리에 따라 최대 5 dB 줄이고 중앙·메뉴는 원음 그대로 둔다.
func _position(voice: Voice, at: Vector3, spoken: bool) -> void:
	voice.bus = SoundMix.VOICE if spoken else SoundMix.EFFECTS
	if not at.is_finite():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(at):
		return
	var view := get_viewport().get_visible_rect()
	if not view.has_area():
		return
	var p := (camera.unproject_position(at) - view.get_center()) * 2.0 / view.size
	if absf(p.x) > CENTER_WIDTH and not spoken:
		voice.bus = _left_bus if p.x < 0.0 else _right_bus
	voice.gain -= clampf(maxf(absf(p.x), absf(p.y)) - 1.0, 0.0, 1.0) * 5.0


func _pan_bus(bus: StringName, pan: float) -> StringName:
	if AudioServer.get_bus_index(bus) < 0:
		var i := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, SoundMix.EFFECTS)
		var effect := AudioEffectPanner.new()
		effect.pan = pan
		AudioServer.add_bus_effect(i, effect)
	return bus


## 그 몬스터 · 무기만의 소리가 목록에 있으면 그것, 없으면 공통 소리
func _own(sound: String, fallback: String) -> String:
	return sound if _sounds.has(sound) else fallback


## 후보가 여럿이면 방금 튼 것을 빼고 무작위
func _pick(sound: String) -> AudioStream:
	var takes: Array = _streams[sound]
	var i := 0
	if takes.size() > 1:
		i = _rng.randi_range(0, takes.size() - 2)
		if i >= int(_last_pick.get(sound, -1)):
			i += 1
	_last_pick[sound] = i
	return takes[i]


## 그 소리(후보 아무거나)가 아직 울리는 중인가 (배경음악이 출전 신호음 뒤에 시작하려고)
func is_playing(sound: String) -> bool:
	if not _streams.has(sound):
		return false
	for voice: AudioStreamPlayer in _voices:
		if voice.playing and (_streams[sound] as Array).has(voice.stream):
			return true
	return false


## 소환을 건너뛸 때 아직 차오르는 소리가 결과로 넘어가지 않게 해당 음원만 멈춘다.
func stop(sound: String) -> void:
	if not _streams.has(sound):
		return
	for voice: AudioStreamPlayer in _voices:
		if voice.playing and (_streams[sound] as Array).has(voice.stream):
			voice.stop()
	_last_ms.erase(sound)


func _on_circle_hp(current: float, _maximum: float) -> void:
	if _circle_hp >= 0.0 and current < _circle_hp:
		play("circle_hit")
	_circle_hp = current


func _on_player_hp(current: float, _maximum: float) -> void:
	if _player_hp >= 0.0 and current < _player_hp:
		play("hurt")
		if current > 0.0:
			_voice("hurt")
	_player_hp = current


## 새 전투의 용사: 목소리를 정하고, 지난 전투의 체력과 비교하지 않게 (시작하자마자 '아야' 방지)
func _on_hero_spawned(class_id: String) -> void:
	_hero = class_id
	_player_hp = -1.0


## 마법 스킬이면 공통 시전음을 스킬 소리 밑에 깐다 (어느 스킬이 마법인지는 sfx.json cast_magic.for)
func _is_magic(skill_id: String) -> bool:
	var cast: Dictionary = _sounds.get("cast_magic", {})
	var magic: Array = cast.get("for", [])
	return skill_id in magic


## 지금 용사의 목소리 한 줄 (그 용사의 목소리가 목록에 없으면 조용히)
func _voice(line: String, at := Vector3.INF) -> void:
	var sound := "vo_%s_%s" % [line, _hero]
	if _sounds.has(sound):
		play(sound, at)


## 다른 창을 보러 갔다 · 돌아왔다 (PC. 폰은 앱이 뒤로 가면 엔진이 소리를 멈춘다)
func _notification(what: int) -> void:
	if OS.has_feature("pc") and what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN]:
		SoundMix.leave(what == NOTIFICATION_APPLICATION_FOCUS_OUT)
