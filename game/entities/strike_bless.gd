## 타격 축복 (Aura.STRIKE): 어떤 용사가 어떤 무기로 때려도 맞은 자리에서 신성한 불꽃이 터진다 (AuraLight 가 쓴다). 묶음 하나를 돌려 쓴다
extends "res://game/battle/fx_layer.gd"

const SHADER := preload("res://game/entities/strike_bless.gdshader")
const COUNT := 12
const SEC := 0.50
## 판의 절반 (m, 1 ~ 3단계). 마무리 일격은 HEAVY 배
const SIZE: Array[float] = [1.00, 1.22, 1.46]
const HEAVY := 1.28

var _ages := PackedFloat32Array()
var _runs := PackedColorArray()
var _next := 0
var _half := SIZE[0]


func setup(parent: Node3D, step: int) -> void:
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = 14
	mat.set_shader_parameter("grade", float(step))
	mat.set_shader_parameter("gain", lerpf(0.72, 1.0, Calm.light()))
	quad.material = mat
	attach(parent, quad, COUNT)
	_half = SIZE[clampi(step, 1, SIZE.size()) - 1]
	_ages.resize(COUNT)
	_ages.fill(1.0)
	_runs.resize(COUNT)


## side = 화면에서 튀는 쪽 (−1 ~ 1), heavy = 마무리 일격
func strike(at: Vector3, side: float, heavy: bool) -> void:
	var i := _next
	_next = (_next + 1) % COUNT
	_ages[i] = 0.0
	_runs[i] = Color(side, 1.0 if heavy else 0.0, 0.0, fposmod(i * 0.618034, 1.0))
	set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
	set_instance_color(i, Color(1.0, 1.0, 1.0, _half * (HEAVY if heavy else 1.0) * 0.5))
	set_instance_custom_data(i, _runs[i])
	visible_instance_count = maxi(visible_instance_count, i + 1)


func tick(delta: float) -> void:
	var last := 0
	for i: int in visible_instance_count:
		if _ages[i] >= 1.0:
			continue
		_ages[i] = minf(1.0, _ages[i] + delta / SEC)
		_runs[i].b = _ages[i]
		set_instance_custom_data(i, _runs[i])
		if _ages[i] < 1.0:
			last = i + 1
	visible_instance_count = last
