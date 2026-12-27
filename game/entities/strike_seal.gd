## 타격 축복이 땅에 새기는 황금 십자 문장 (2단계부터, StrikeBless 가 쓴다). 맞은 자리의 발밑에 새겨졌다가 가운데부터 타서 사라진다
extends "res://game/battle/fx_burst.gd"

const SHADER := preload("res://game/entities/strike_seal.gdshader")
const COUNT := 8
const SEC := 1.05
## 반지름 (m, 1 ~ 3단계: 1단계는 새기지 않는다). 마무리 일격은 HEAVY 배
const SIZE: Array[float] = [0.0, 1.30, 1.55]
const HEAVY := 1.45

var _reach := 1.0


func setup(parent: Node3D, step: int, gain: float) -> void:
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	quad.size = Vector2.ONE * 2.0
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = -1
	mat.set_shader_parameter("gain", gain)
	mat.set_shader_parameter("grade", float(step))
	quad.material = mat
	fill(parent, quad, COUNT)
	_reach = SIZE[clampi(step, 1, SIZE.size()) - 1]


## at = 땅 위의 자리
func press(at: Vector3, heavy: bool) -> void:
	light(Color(1.0 if heavy else 0.0, 0.0, 0.0, fposmod(_next * 0.618034, 1.0)),
			Transform3D(Basis.from_scale(Vector3.ONE * _reach * (HEAVY if heavy else 1.0)), at))


func burn_sec(_i: int) -> float:
	return SEC
