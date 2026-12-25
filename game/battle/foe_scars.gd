## 정예 · 보스가 내리쳐 갈라진 땅. 틈에서 그 마물의 빛이 새다가 식고 어두운 금만 잠깐 남는다 (broken_ground.gdshader).
## 용사의 마법진(SkillFx 의 바닥)과 달리 깊이를 보고 그려, 앞에 선 유닛과 풀이 자국을 가린다.
extends RefCounted

const LAYER := preload("res://game/battle/fx_layer.gd")
const SHADER := preload("res://game/battle/broken_ground.gdshader")
const CAP := 4
const LIFT := 0.06

var _mesh: MultiMesh
var _marks: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func setup(root: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = -4
	var plane := PlaneMesh.new()
	plane.material = mat
	var batch := LAYER.new()
	batch.attach(root, plane, CAP)
	_mesh = batch


## size = 자국의 반지름쯤 되는 길이(월드), life = 완전히 사라질 때까지의 초
func add(at: Vector3, hue: Color, size: float, life: float) -> void:
	if _marks.size() >= CAP:
		_marks.pop_front()
	_marks.append({ "at": at, "tint": hue.srgb_to_linear(), "size": size, "life": maxf(0.05, life), "age": 0.0, "seed": _rng.randf() })


func shown() -> int:
	return _marks.size()


func clear() -> void:
	_marks.clear()
	_mesh.visible_instance_count = 0


func tick(delta: float) -> void:
	if _marks.is_empty():
		if _mesh.visible_instance_count > 0:
			_mesh.visible_instance_count = 0
		return
	for i: int in range(_marks.size() - 1, -1, -1):
		_marks[i]["age"] += delta
		if float(_marks[i]["age"]) >= float(_marks[i]["life"]):
			_marks.remove_at(i)
	for i: int in _marks.size():
		var mark := _marks[i]
		var wide := float(mark["size"])
		_mesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wide, 1.0, wide)), (mark["at"] as Vector3) + Vector3.UP * LIFT))
		_mesh.set_instance_custom_data(i, Color(float(mark["age"]) / float(mark["life"]), mark["seed"], 0.0, 0.0))
		_mesh.set_instance_color(i, mark["tint"])
	_mesh.visible_instance_count = _marks.size()
