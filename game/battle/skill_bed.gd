## 솟은 물체가 딛고 선 땅: 서리 · 갈라진 흙 · 뿌리가 뒤집은 흙 · 공허의 타르 · 먹 웅덩이 (skill_bed.gdshader).
## 물체마다 제 발밑에 하나씩 깔리고 무늬를 월드 좌표로 읽어, 이웃한 자리끼리 이음매 없이 한 바닥이 된다. 피해와 판정에는 관여하지 않는다.
extends RefCounted

const GROUND := preload("res://game/entities/tower_ground.gd")
const LAYER := preload("res://game/battle/fx_layer.gd")
const SHADER := preload("res://game/battle/skill_bed.gdshader")
const CAP := 84
## 갈라진 땅(-4) 위, 마법진(-2) 아래
const PRIORITY := -3
const LIFT := 0.05
const SPREAD_SEC := 0.16
## 이보다 가파르게 기울이지 않고, 이보다 높이 띄우지 않는다
const STEEP := 0.7
const BUMP := 0.3
## 물체가 부서진 뒤 땅이 제 모습으로 돌아오는 초
const HEAL_SEC := 0.75
const KINDS := { "ice": 0, "rock": 1, "thorn": 2, "void": 3, "ink": 4, "water": 5 }

## 보스전에서 옅게 하는 정도 (1 = 그대로). 어두운 전장에서 바닥의 예고선보다 튀지 않게 한다
var veil := 1.0
## 땅의 높이 (BattleFx.use_ground). 있으면 비탈에서는 자리가 비탈을 따라 기운다
var layout: MapLayout
var _mesh: MultiMesh
var _root: Node3D
var _mat: ShaderMaterial
var _patches: Array[Dictionary] = []
## 자리와 넓이마다 만들어 둔 땅의 판
var _surfaces: Dictionary[Vector4, Mesh] = {}


func setup(root: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = PRIORITY
	mat.set_shader_parameter("lattice", NoiseLattice.texture())
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0
	plane.material = mat
	var batch := LAYER.new()
	batch.attach(root, plane, CAP)
	_mesh = batch
	_root = root
	_mat = mat


## set = 무엇으로 바뀌나, size = 반지름(월드), stay = 그대로 있는 초, lag = 늦게 시작하는 초, power = 짙기,
## drape = 땅의 굴곡을 그대로 따르는 제 판을 쓴다 (한 비탈로 볼 수 없게 넓은 자리). 깔린 자리를 돌려준다 (hold 에 쓴다)
func lay(at: Vector3, matter: String, size: float, stay: float, hue: Color, lag := 0.0, power := 1.0, drape := false) -> Dictionary:
	if _patches.size() >= CAP:
		_lift_off(_patches.pop_front())
	var patch := { "at": at, "kind": int(KINDS.get(matter, 0)), "size": size, "stay": maxf(0.05, stay), "hue": hue, "age": -lag, "power": power }
	if layout != null and drape and _root != null:
		patch["own"] = _spread_over(_surface(at, size))
	elif layout != null:
		_lean(patch)
	_patches.append(patch)
	return patch


## 아직 그대로인 땅을 sec 초 더 붙들어 둔다. 이미 돌아오는 중이면 false (새로 깔아야 한다)
func hold(patch: Dictionary, sec: float) -> bool:
	if patch.is_empty() or float(patch["age"]) >= float(patch["stay"]):
		return false
	patch["stay"] = maxf(float(patch["stay"]), float(patch["age"]) + sec)
	return true


## 둘레 네 곳의 높이로 비탈을 재고, 그 비탈보다 솟은 곳이 있으면 그만큼 띄운다
func _lean(patch: Dictionary) -> void:
	var at: Vector3 = patch["at"]
	var reach := float(patch["size"]) * 0.75
	var center := Vector2(at.x, at.z)
	var side := Vector2(reach, 0.0)
	var fore := Vector2(0.0, reach)
	var heights := [layout.height_at(center + side), layout.height_at(center - side), layout.height_at(center + fore), layout.height_at(center - fore)]
	var slope := Vector2(float(heights[0]) - float(heights[1]), float(heights[2]) - float(heights[3])) * 0.5 / reach
	var bump := maxf(maxf(float(heights[0]) + float(heights[1]), float(heights[2]) + float(heights[3])) * 0.5 - at.y, 0.0)
	patch["slope"] = slope.limit_length(STEEP)
	patch["rise"] = minf(bump, BUMP)


func _surface(at: Vector3, size: float) -> Mesh:
	var key := Vector4(at.x, at.y, at.z, size)
	if not _surfaces.has(key):
		_surfaces[key] = GROUND.surface(at, layout, size)
	return _surfaces[key]


## 전부 거의 안 보이게 하고 곧 걷는다 (리허설이 끝난 뒤)
func hush() -> void:
	for patch: Dictionary in _patches:
		patch["stay"] = 0.05
		patch["power"] = 0.02


## 넓은 자리 하나만 그리는 판 (칸마다 높이가 달라 다른 자리와 한 묶음이 될 수 없다)
func _spread_over(drape: Mesh) -> MultiMeshInstance3D:
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_colors = true
	one.use_custom_data = true
	one.mesh = drape
	one.instance_count = 1
	var node := MultiMeshInstance3D.new()
	node.multimesh = one
	node.material_override = _mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	_root.add_child(node)
	return node


func _lift_off(patch: Dictionary) -> void:
	if patch.has("own") and is_instance_valid(patch["own"]):
		(patch["own"] as Node).queue_free()


func shown() -> int:
	return _patches.size()


func clear() -> void:
	for patch: Dictionary in _patches:
		_lift_off(patch)
	_patches.clear()
	_mesh.visible_instance_count = 0


func tick(delta: float) -> void:
	if _patches.is_empty():
		if _mesh.visible_instance_count > 0:
			_mesh.visible_instance_count = 0
		return
	var slot := 0
	for i: int in range(_patches.size() - 1, -1, -1):
		var one := _patches[i]
		one["age"] = float(one["age"]) + delta
		var t := float(one["age"])
		if t >= float(one["stay"]) + HEAL_SEC:
			_lift_off(one)
			_patches.remove_at(i)
			continue
		if t <= 0.0:
			continue
		var size := float(one["size"])
		var hue: Color = one["hue"]
		var slope: Vector2 = one.get("slope", Vector2.ZERO)
		var sheet := _mesh
		var index := slot
		if one.has("own"):
			var node: MultiMeshInstance3D = one["own"]
			node.show()
			sheet = node.multimesh
			index = 0
		else:
			slot += 1
		sheet.set_instance_transform(index, Transform3D(Basis(Vector3(size, slope.x * size, 0.0), Vector3.UP, Vector3(0.0, slope.y * size, size)),
				(one["at"] as Vector3) + Vector3.UP * (LIFT + float(one.get("rise", 0.0)))))
		sheet.set_instance_custom_data(index, Color(float(one["kind"]), 1.0 - pow(1.0 - minf(1.0, t / SPREAD_SEC), 3.0), clampf((t - float(one["stay"])) / HEAL_SEC, 0.0, 1.0), veil * float(one["power"])))
		sheet.set_instance_color(index, Color(hue.r, hue.g, hue.b, exp(-3.4 * t)))
	_mesh.visible_instance_count = slot
