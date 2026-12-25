## 큰 기술에 전장이 반응하는 빛: 준비하는 동안 둘레가 어두워지고, 결정타에 기술의 빛깔이 땅과 마물을 물들인 뒤 돌아온다.
## 화면을 덮는 판 하나라 느린 기기(RenderScale.light)에서는 그리지 않는다. 얼마나 어두워질지는 data/config/skill_fx.json 의 dusk · glow, 잇달아 터질 때는 gap 초 안의 것을 약하게 한다.
extends RefCounted

const LAYER := preload("res://game/battle/fx_layer.gd")
const SHADER := preload("res://game/battle/skill_dusk.gdshader")
## 마물 · 나무 위, 기술의 그림(6)과 용사(16) 아래
const PRIORITY := 4
const FALL_SEC := 0.34
const GLOW_SEC := 0.42

var _mesh: MultiMesh
var _cfg: Dictionary = {}
var _at := Vector3.ZERO
var _hue := Color.WHITE
var _reach := 3.0
var _dark := 0.0
var _goal := 0.0
var _rise := 0.3
var _hold := 0.0
var _glow := 0.0
var _since := 99.0
## 조금 뒤에 물들일 빛 (남은 초, 세기)
var _late := Vector2.ZERO


func setup(root: Node3D, cfg: Dictionary) -> void:
	_cfg = cfg
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = PRIORITY
	var quad := QuadMesh.new()
	quad.material = mat
	var batch := LAYER.new()
	batch.attach(root, quad, 1)
	_mesh = batch


## 어두워지기 시작한다. amount 0~1, rise = 다 어두워지기까지, hold = 그대로 있는 시간 (결정타까지)
func fall(at: Vector3, reach: float, hue: Color, amount: float, rise: float, hold: float) -> void:
	if RenderScale.light:
		return
	var calm := Calm.light()
	var often := float(_cfg.get("again", 0.3)) if _since < float(_cfg.get("gap", 4.0)) else 1.0
	_since = 0.0
	_at = at
	_reach = maxf(1.6, reach)
	_hue = hue.srgb_to_linear()
	_goal = maxf(_goal if _hold > 0.0 else 0.0, clampf(amount * calm * often, 0.0, 0.8))
	_rise = maxf(0.05, rise)
	_hold = maxf(_hold, rise + hold)


## 결정타: 기술의 빛이 둘레를 물들인다
func wash(at: Vector3, reach: float, hue: Color, amount: float, lag := 0.0) -> void:
	if RenderScale.light:
		return
	_at = at
	_reach = maxf(1.6, reach)
	_hue = hue.srgb_to_linear()
	var light := clampf(amount * Calm.light(), 0.0, 1.0)
	if lag > 0.0:
		_late = Vector2(lag, light)
		return
	_glow = maxf(_glow, light)
	_hold = minf(_hold, 0.06)


## 리허설로 켠 것은 앞 기술로 세지 않는다
func rested() -> void:
	_since = 99.0


func level() -> Vector2:
	return Vector2(_dark, _glow)


func clear() -> void:
	_dark = 0.0
	_goal = 0.0
	_glow = 0.0
	_hold = 0.0
	_late = Vector2.ZERO
	_mesh.visible_instance_count = 0


func tick(delta: float) -> void:
	_since += delta
	if _late.x > 0.0:
		_late.x -= delta
		if _late.x <= 0.0:
			_glow = maxf(_glow, _late.y)
			_hold = minf(_hold, 0.06)
	if _hold > 0.0:
		_hold -= delta
		_dark = move_toward(_dark, _goal, delta * maxf(0.2, _goal) / _rise)
	else:
		_goal = 0.0
		_dark = move_toward(_dark, 0.0, delta * 0.6 / FALL_SEC)
	_glow = maxf(0.0, _glow - delta / GLOW_SEC)
	if _dark <= 0.002 and _glow <= 0.002:
		if _mesh.visible_instance_count > 0:
			_mesh.visible_instance_count = 0
		return
	_mesh.set_instance_transform(0, Transform3D(Basis(), _at))
	_mesh.set_instance_custom_data(0, Color(_dark, _glow * _glow, _reach, 0.0))
	_mesh.set_instance_color(0, _hue)
	_mesh.visible_instance_count = 1
