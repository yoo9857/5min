## 골렘이 걸어온 발자국 (stories.json 의 steps): 관문에서 수호석 쪽으로 길을 따라 좌우로 번갈아 팬 큰 발자국. 수호석 가까이에서는 끊긴다. 흙길이 있는 전장에만 쓴다 (돌길에는 자국이 남지 않는다).
## 땅에 눕힌 판 한 묶음이라 그리기 호출은 한 번이고, 보이는 것뿐이다.
extends MultiMeshInstance3D

const FX := preload("res://game/battle/giant_steps.gdshader")
const PACE := 3.3
const ASIDE := 0.95
const SIZE := Vector2(2.1, 2.7)
const STOP := 7.5


func build(layout: MapLayout, gate: String) -> void:
	name = "GiantSteps"
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.map_id.hash()
	var spots := tracks(layout.route(gate, rng))
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = FX
	mat.render_priority = -9
	mat.set_shader_parameter("noise_lattice", NoiseLattice.texture())
	mat.set_shader_parameter("trail", layout.tone("trail", Color("d8b57f")))
	plane.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = plane
	multimesh.instance_count = spots.size()
	for i: int in spots.size():
		var at := Vector2(spots[i].x, spots[i].y)
		var way := Vector2.from_angle(spots[i].z)
		var side := Vector2(-way.y, way.x)
		var rise := layout.ground_height_at(at)
		var tilt := layout.ground_height_at(at + way) - layout.ground_height_at(at - way)
		var lean := layout.ground_height_at(at + side) - layout.ground_height_at(at - side)
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3(side.x, lean * 0.5, side.y) * SIZE.x, Vector3.UP, Vector3(-way.x, -tilt * 0.5, -way.y) * SIZE.y), Vector3(at.x, rise + 0.05, at.y)))
		multimesh.set_instance_custom_data(i, Color(1.0 if i % 2 == 0 else -1.0, fposmod(at.x * 0.37 + at.y * 0.11, 1.0), 0.0, 0.0))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 발자국의 자리와 걸어간 쪽 [Vector3(x, z, 각도)]
static func tracks(path: PackedVector2Array) -> Array[Vector3]:
	var found: Array[Vector3] = []
	var left := PACE
	for i: int in range(1, path.size()):
		var step := path[i] - path[i - 1]
		var run := step.length()
		var gone := 0.0
		while run > 0.0 and gone + left <= run:
			gone += left
			left = PACE
			var at := path[i - 1] + step / run * gone
			if at.length() < STOP:
				return found
			var side := Vector2(-step.y, step.x) / run * (ASIDE if found.size() % 2 == 0 else -ASIDE)
			found.append(Vector3(at.x + side.x, at.y + side.y, step.angle()))
		left -= run - gone
	return found
