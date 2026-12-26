## 타격 축복 (Aura.STRIKE): 어떤 용사가 어떤 무기로 때려도 맞은 자리에서 신성한 불꽃이 터진다 (AuraLight 가 쓴다). 묶음 하나를 돌려 쓴다.
## 때릴 때마다: 1단계 = 불꽃, 2단계 = 황금 십자와 땅의 문장 (StrikeSeal), 3단계 = 하늘에서 꽂히는 빛의 창. 3단계의 마무리 일격은 하늘까지 빛기둥이 선다
extends "res://game/battle/fx_layer.gd"

const SHADER := preload("res://game/entities/strike_bless.gdshader")
const Seal := preload("res://game/entities/strike_seal.gd")
const COUNT := 12
## 보통 타격 · 마무리 일격이 타는 시간 (초)
const SEC := 0.52
const HEAVY_SEC := 0.80
## 판의 절반 (m, 1 ~ 3단계). 마무리 일격은 HEAVY 배
const SIZE: Array[float] = [1.05, 1.30, 1.55]
const HEAVY := 1.25
## 판의 위쪽 끝 (절반의 배수): 보통 · 3단계의 빛의 창 · 3단계의 마무리 일격 (빛기둥)
const TOP := 1.0
const LANCE_TOP := 1.9
const PILLAR_TOP := 2.9
const SEAL_FROM := 2
const PILLAR_FROM := 3

var _ages := PackedFloat32Array()
var _runs := PackedColorArray()
var _next := 0
var _step := 1
var _seal: Seal
var _sealed := -1


func setup(parent: Node3D, step: int) -> void:
	var gain := lerpf(0.72, 1.0, Calm.light())
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = 14
	mat.set_shader_parameter("grade", float(step))
	mat.set_shader_parameter("gain", gain)
	quad.material = mat
	attach(parent, quad, COUNT)
	_step = clampi(step, 1, SIZE.size())
	_ages.resize(COUNT)
	_ages.fill(1.0)
	_runs.resize(COUNT)
	if step >= SEAL_FROM:
		_seal = Seal.new()
		_seal.setup(parent, step, gain)


## 판의 위쪽 끝
static func top_of(step: int, heavy: bool) -> float:
	if step < PILLAR_FROM:
		return TOP
	return PILLAR_TOP if heavy else LANCE_TOP


## side = 화면에서 튀는 쪽 (−1 ~ 1), heavy = 마무리 일격, ground = 그 자리 땅의 높이
func strike(at: Vector3, side: float, heavy: bool, ground: float) -> void:
	var i := _next
	_next = (_next + 1) % COUNT
	_ages[i] = 0.0
	_runs[i] = Color(side, 1.0 if heavy else 0.0, 0.0, fposmod(i * 0.618034, 1.0))
	set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
	set_instance_color(i, Color(top_of(_step, heavy) * 0.25, 1.0, 1.0, SIZE[_step - 1] * (HEAVY if heavy else 1.0) * 0.5))
	set_instance_custom_data(i, _runs[i])
	visible_instance_count = maxi(visible_instance_count, i + 1)
	var frame := Engine.get_process_frames()
	if _seal != null and frame != _sealed:
		_sealed = frame
		_seal.press(Vector3(at.x, ground, at.z), heavy)


func tick(delta: float) -> void:
	var last := 0
	for i: int in visible_instance_count:
		if _ages[i] >= 1.0:
			continue
		_ages[i] = minf(1.0, _ages[i] + delta / (HEAVY_SEC if _runs[i].g > 0.5 else SEC))
		_runs[i].b = _ages[i]
		set_instance_custom_data(i, _runs[i])
		if _ages[i] < 1.0:
			last = i + 1
	visible_instance_count = last
	if _seal != null:
		_seal.tick(delta)
