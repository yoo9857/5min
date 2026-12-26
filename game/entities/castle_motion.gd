## 3장 성의 무리의 걸음과 공격: 해골은 삐걱이며 걷고, 사냥개와 상자와 말은 껑충 뛰고, 투구와 가고일과 책은 떠 있고, 갑옷은 한 걸음마다 무게가 내려앉는다.
extends "res://game/entities/monster_motion.gd"

const LOAD := [&"load_side",&"load_down",&"load_up"]
## 한 바퀴(두 걸음 · 한 번의 날갯짓)에 나아가는 거리 ÷ 키. 발이 미끄러지지 않게 그림의 보폭에 맞춘다
const STRIDE := {"skeleton":0.63,"candle":0.5,"topiary":0.42,"hound":0.94,"mimic":0.8,"rogue":0.8,"helm":1.77,"gargoyle":1.5,"tome":1.6,
		"bulwark":0.43,"rider":0.95,"jailer":0.36,"bishop":0.32,"captain":0.38,"knight":0.38}
## 1초에 이보다 빨리 돌지 않는다 (느린 발이 떨려 보이지 않게)
const RATE_MAX := 3.4
var _id: String
var _height: float
var _stride: float
var _flight := false
var _heavy := false
## 네 발로 껑충껑충 뛴다
var _leap := false
var _load := 0.16
var _contact := 0.12


func _init(key: String, height: float) -> void:
	_id = key
	_height = height
	_stride = STRIDE[key] * height
	_flight = key in ["helm","gargoyle","tome"]
	_leap = key in ["hound","mimic","rider"]
	_heavy = key in ["bulwark","jailer","bishop","captain","knight"]
	_recover = 0.31
	if key == "rider":
		_load = 0.3
		_recover = 0.44
	if _heavy:
		_load = 0.46 if key == "knight" else 0.36
		_contact = 0.24 if key == "knight" else 0.2
		_recover = 0.66 if key == "knight" else 0.54


func lead() -> float:
	return _load


func advance(sprite: SpriteVisual, delta: float, speed: float, since: float) -> Vector3:
	_age += delta
	if _side < 0:
		_side = 1
	var hit := since < _recover
	var load_up := 0.0 if hit else 1.0 - smoothstep(0.0, _load, _eta)
	var moving := _walking and not hit and load_up < 0.4
	_step = move_toward(_step, 1.0 if moving else 0.0, delta * (6.0 if _heavy else 9.0))
	if moving or _flight:
		_gait = fposmod(_gait + delta * (minf(RATE_MAX, speed / _stride) if moving else 1.1), 1.0)
	_show(sprite, hit, load_up, moving, since)
	var turn := TAU * _gait
	var lift := 0.0
	var sway := 0.0
	var spring := 0.0
	if _flight:
		lift = 0.24 + 0.05 * sin(TAU * _age * 0.62) if _id != "gargoyle" else 0.2 - 0.05 * cos(turn + 0.5)
		sway = 0.02 * sin(turn)
	elif _leap:
		lift = 0.05 * maxf(0.0, sin(turn - 0.9)) * _step
		spring = 0.03 * cos(turn) * _step
	elif _heavy:
		var beat := fposmod(_gait * 2.0, 1.0)
		var plant := 1.0 - smoothstep(0.0, 0.34, beat) + smoothstep(0.86, 1.0, beat)
		spring = (0.026 * plant - 0.008) * _step
		sway = 0.014 * cos(turn - 0.4) * _step
	else:
		lift = 0.028 * absf(sin(turn)) * _step
		sway = 0.026 * cos(turn) * _step
		spring = 0.016 * cos(turn * 2.0) * _step
	var breath := sin(_age * (2.1 if _heavy else 3.4) + turn * 0.2) * 0.011 * (1.0 - _step)
	var strike := 1.0 - smoothstep(_contact * 0.5, _recover * 0.86, since)
	var settle := smoothstep(0.0, 0.05, since) - smoothstep(0.05, 0.3, since)
	var drive := 0.05 if _heavy else (0.24 if _leap else 0.13)
	var push := _heading * drive * (strike - 0.45 * load_up) + Vector2(-_heading.y, _heading.x) * sway * (1.0 - strike)
	var body := push * _height
	var squash := spring * (1.0 - strike) + breath + (0.03 if _heavy else 0.05) * load_up + ((0.05 if _heavy else -0.03) * settle)
	return Vector3(body.x, _height * lift * (1.0 - 0.6 * strike * float(_flight)) - body.y * 0.64, squash)


## 지금 보일 칸: 내려치고 → 거두고 → 걷거나 선다
func _show(sprite: SpriteVisual, hit: bool, load_up: float, moving: bool, since: float) -> void:
	var mode: StringName = WALK[_side]
	var frame := floori(_gait * sprite.sprite_frames.get_frame_count(mode))
	if hit:
		mode = HIT[_side]
		frame = 0 if since < _contact else (1 if since < _recover * 0.7 else 2)
	elif load_up > 0.3:
		mode = LOAD[_side]
		frame = 0
	elif not moving and not _flight:
		mode = IDLE[_side]
		frame = 0
	if sprite.animation != mode:
		sprite.animation = mode
	if sprite.frame != frame:
		sprite.set_frame_and_progress(frame, 0.0)
	sprite.flip_h = _left
