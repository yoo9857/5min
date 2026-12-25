## 전장의 돌풍 (긴 밤은 WarField, 이야기 전장은 FieldScenery 가 단다, docs/DESIGN_ENDLESS.md 「전장」): 왼쪽에서 오른쪽으로 훑고 지나가는 바람의 띠 하나.
## 풀 · 군기 · 불꽃 · 연기 · 불티 · 안개가 모두 같은 띠를 읽어(field_wind.gdshaderinc) 차례로 눕고, 바람 소리도 그때 커진다.
## 고리가 켜질 때 한 번 크게 불고, 그 사이에는 고리가 오를수록 잦아진다. 이야기 전장에서는 숲바람 · 눈보라로 더 약하게 분다 (gust_power). 보이는 것뿐이다.
extends Node

const PARAM := &"field_wind"
const ALONG := Vector2(0.95, 0.31)
## 띠가 지나가는 빠르기(칸/초) · 길이 · 화면 한가운데에서 이만큼 앞에서 불기 시작한다
const SPEED := 15.0
const LENGTH := 30.0
const LEAD := 20.0
## 돌풍 한가운데에서 불티가 날려 가는 빠르기 (칸/초)
const CARRY := 6.0

## 새 돌풍이 불기 시작했다 (power 0 ~ 1): 띠가 화면 한가운데에 닿기 LEAD / SPEED 초 전
signal rose(power: float)

var heat := 0.0
## 화면 한가운데가 지금 맞는 바람 0 ~ 1
var here := 0.0
var _cfg: Dictionary = {}
var _front := 0.0
var _power := 0.0
var _drift := 0.0
var _wait := 5.0
var _rng := RandomNumberGenerator.new()


func build(cfg: Dictionary) -> void:
	name = "WarWind"
	_cfg = cfg
	_rng.seed = 1225
	Events.ring_started.connect(func(_ring: int) -> void: blow(1.0))


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(PARAM, Vector4(0.0, 0.0, 1.0, 0.0))


func _process(delta: float) -> void:
	step(delta, _eye())
	RenderingServer.global_shader_parameter_set(PARAM, Vector4(_front, _power, LENGTH, _drift))


func step(delta: float, eye: Vector2) -> void:
	if _power > 0.0:
		_front += SPEED * delta
		if _front - eye.dot(ALONG) > LENGTH + LEAD:
			_power = 0.0
	else:
		_wait -= delta
		if _wait <= 0.0:
			blow(_rng.randf_range(0.55, 0.9), eye)
	here = felt(eye)
	_drift += CARRY * here * delta


## 이미 부는 바람은 끊지 않고 세기만 올린다
func blow(power: float, eye := _eye()) -> void:
	var fresh := _power <= 0.0
	if fresh:
		_front = eye.dot(ALONG) - LEAD
	_power = maxf(_power, power * float(_cfg.get("gust_power", 1.0)))
	if fresh:
		rose.emit(_power)
	_wait = lerpf(float(_cfg.get("gust_first", 13.0)), float(_cfg.get("gust_last", 6.5)), heat) * _rng.randf_range(0.7, 1.3)


func felt(at: Vector2) -> float:
	var past := _front - at.dot(ALONG)
	return _power * smoothstep(0.0, LENGTH * 0.16, past) * (1.0 - smoothstep(LENGTH * 0.35, LENGTH, past))


func _eye() -> Vector2:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return Vector2.ZERO if cam == null else Vector2(cam.global_position.x, cam.global_position.z - cam.global_position.y * 0.9)
