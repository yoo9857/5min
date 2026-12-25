## 긴 밤 전쟁터의 배경 소리 (WarField 가 단다): 가까운 불일수록 크게 타고, 고리가 오를수록 바람이 거세지고, 돌풍이 불면 왼쪽에서 오른쪽으로 군기를 채며 지나간다.
## 불소리는 화면 왼쪽 · 오른쪽의 불이 저마다 한 줄씩 맡아 걸어가면 소리도 옮겨 간다. 파일은 ElevenLabs 로 만든 겹을 tools/audio/gen_ambience.py 가 쌓은 것이다 (docs/SOUND.md).
## 전투가 멈추면(일시 정지 · 보급 카드) 함께 멈추고, 끝나면 서서히 걷힌다. 크기는 설정의 소리 크기(Master)를 따른다.
extends Node

const FIRE := preload("res://art/audio/ambience/war_fire.ogg")
const WIND := preload("res://art/audio/ambience/war_wind.ogg")
## 돌풍 소리는 가장 센 순간이 1.85초에 온다 = 띠가 화면 한가운데를 지나는 때 (gen_ambience.py GUST_TOP). 방금 튼 것은 다시 고르지 않는다
const GUSTS: Array[AudioStream] = [preload("res://art/audio/ambience/war_gust_1.ogg"), preload("res://art/audio/ambience/war_gust_2.ogg"), preload("res://art/audio/ambience/war_gust_3.ogg")]
const SIDES: Array[StringName] = [&"Battle Left", &"Battle Right"]
const SILENT_DB := -60.0
const LOOK_SEC := 0.2
## 소리가 따라오는 빠르기 (초당 데시벨) · 전투가 끝난 뒤 걷히는 빠르기
const FOLLOW_DB := 24.0
const LEAVE_DB := 30.0

var heat := 0.0
## 화면 한가운데가 지금 맞는 돌풍 0 ~ 1 (WarWind.here)
var gust := 0.0
var _cfg: Dictionary = {}
var _fires: Array[Dictionary] = []
var _burning: Array[AudioStreamPlayer] = []
var _wind: AudioStreamPlayer
var _sweep: AudioStreamPlayer
var _turn := 0
var _goals := PackedFloat32Array([SILENT_DB, SILENT_DB])
var _wait := 0.0
var _over := false


func build(fires: Array[Dictionary], cfg: Dictionary) -> void:
	name = "WarAir"
	_cfg = cfg
	_fires = fires.filter(func(f: Dictionary) -> bool: return bool(f.get("flame", true)))
	for i: int in SIDES.size():
		_burning.append(_loop(FIRE, FIRE.get_length() * 0.47 * i, SIDES[i]))
	_wind = _loop(WIND, 0.0, &"Master")
	_sweep = AudioStreamPlayer.new()
	add_child(_sweep)
	Events.battle_ended.connect(func(_victory: bool, _reason: String, _summary: Dictionary) -> void: _over = true)


func _exit_tree() -> void:
	for voice: AudioStreamPlayer in _burning + [_wind, _sweep]:
		if voice != null:
			voice.stop()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK_SEC
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_goals = levels(Vector2(cam.global_position.x, cam.global_position.z - cam.global_position.y * 0.9))
	var pace := delta * (LEAVE_DB if _over else FOLLOW_DB)
	for i: int in _burning.size():
		_burning[i].volume_db = move_toward(_burning[i].volume_db, SILENT_DB if _over else _goals[i], pace)
	_wind.volume_db = move_toward(_wind.volume_db, SILENT_DB if _over else gale(), pace)
	_wind.pitch_scale = 1.0 + 0.04 * gust
	if _over:
		_sweep.volume_db = move_toward(_sweep.volume_db, SILENT_DB, pace)


## 돌풍이 불기 시작할 때 (WarWind.rose): power 0 ~ 1 만큼 크게
func sweep(power: float) -> void:
	if _over or _sweep == null:
		return
	_turn = (_turn + randi_range(1, GUSTS.size() - 1)) % GUSTS.size()
	_sweep.stream = GUSTS[_turn]
	_sweep.volume_db = sweep_db(power)
	_sweep.play()


func sweep_db(power: float) -> float:
	return _calm() + float(_cfg.get("sweep_db", 5.5)) + linear_to_db(clampf(power, 0.05, 1.0))


## 바람 소리의 크기 dB
func gale() -> float:
	return _calm() + float(_cfg.get("gust_db", 0.5)) * gust


func _calm() -> float:
	return lerpf(float(_cfg.get("wind_db", -16.5)), float(_cfg.get("wind_last_db", -12.5)), heat)


## 화면 한가운데(eye)에서 들리는 불소리의 크기 [왼쪽, 오른쪽] dB. 한가운데의 불은 양쪽에 고루 나뉜다
func levels(eye: Vector2) -> PackedFloat32Array:
	var hearing := maxf(0.5, float(_cfg.get("hearing", 9.0)))
	var power := Vector2.ZERO
	for fire: Dictionary in _fires:
		var off: Vector2 = (fire["at"] as Vector2) - eye
		var near := float(fire["size"]) / (1.0 + off.length_squared() / (hearing * hearing))
		var right := 0.5 + 0.5 * clampf(off.x / hearing, -1.0, 1.0)
		power += Vector2(1.0 - right, right) * near * near
	var top := float(_cfg.get("fire_db", -9.0))
	return PackedFloat32Array([_db(power.x, top), _db(power.y, top)])


static func _db(power: float, top: float) -> float:
	return clampf(top + linear_to_db(sqrt(power)), SILENT_DB, top + 3.0)


func _loop(stream: AudioStream, from: float, bus: StringName) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.bus = bus
	voice.volume_db = SILENT_DB
	add_child(voice)
	voice.play(from)
	return voice
