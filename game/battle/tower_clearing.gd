## 지은 타워를 숲이 가리지 않게 한다 (docs/DESIGN_TOWER_CRAFT.md 「숲과 타워」). 셰이더는 그대로 두고 소품의 크기만 바꾸므로 그리는 값이 늘지 않는다.
##   발치의 소품(돌 · 덤불)은 치우고, 타워를 덮는 앞쪽 나무는 타워 받침 높이까지만 남도록 줄인다. 뒤에 있는 나무는 건드리지 않는다.
##   줄일 수 없는 명소(큰 고목 · 종탑 …)에 묻히는 자리는 처음부터 지을 수 없다 (hides → MapLayout.Block.FOREST, 3장의 집 · 석상은 HOUSE).
## 가리는지는 화면에서 본 자리로 정한다: 카메라 축으로 잰 밑동 높이 · 가로 폭. 확인은 tools/verify/tower_cover
class_name TowerClearing
extends RefCounted

## 앞의 소품이 덮어도 되는 높이 (타워 키의 몫 — 받침까지)
const BASE_SHARE := 0.15
## 타워 몸통의 반폭 (타워 키의 몫) · 소품 그림에서 잎이 차지하는 반폭 (그림 너비의 몫)
const TOWER_HALF := 0.17
const PROP_HALF := 0.44
## 이보다 작게 남으면 아예 치운다
const LEAST := 0.3
const SEC := 0.4
## 명소가 특별 타워의 이만큼 (키의 몫) 넘게 덮으면 그 자리에는 짓지 못한다
const LANDMARK_SHARE := 0.25
## 소품을 심은 쪽이 묶음(MultiMesh)에 자리 목록 [Transform3D] 를 적어 두는 이름: 숲의 소품 · 발밑 그림자
const WOODS := &"woods"
const SHADES := &"shades"
## 줄일 수 없는 큰 그림(3장의 집 · 석상)이 스스로에게 다는 표
const MARK := &"mark"
const GONE := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

var _view: Node3D
var _cam: Camera3D
var _block: Callable
var _tall := 3.8
## 소품 묶음 [{ mm: MultiMesh, size: Vector2, at: [Transform3D] }] · 발밑 그림자의 모습과 자리 → 번호들
var _woods: Array[Dictionary] = []
var _shades: MultiMesh
var _shade_spots: Array[Transform3D] = []
var _shade_at := {}
## 명소 [{ foot: Vector3, half, top }]
var _marks: Array[Dictionary] = []
var _looked := false
## 명소가 숲이 아니라 집과 석상인 전장 (3장)
var _built := false


func _init(view: Node3D, cam: Camera3D, land: Callable) -> void:
	_view = view
	_cam = cam
	_block = land
	_tall = float(GameDB.bal("visual.hero_tower_height", _tall))


## 그 자리에 지을 수 없는 까닭 (MapLayout.Block). TowerBuilder 가 부른다
func block(p: Vector2) -> int:
	var why := int(_block.call(p))
	if why != MapLayout.Block.OK or not hides(p):
		return why
	return MapLayout.Block.HOUSE if _built else MapLayout.Block.FOREST


## 명소가 그 자리의 타워를 덮나
func hides(p: Vector2) -> bool:
	if not _looked:
		_find_marks()
	for mark: Dictionary in _marks:
		var foot: Vector3 = mark.foot
		var at := _seen_from(foot, Vector3(p.x, foot.y, p.y))
		if at.z < 0.0 and absf(at.x) < float(mark.half) and at.y + float(mark.top) > _tall * LANDMARK_SHARE:
			return true
	return false


## 타워 하나를 지었다: 앞을 연다 (SEC 초에 걸쳐 줄어든다)
func open(tower: Tower) -> void:
	if _woods.is_empty():
		_gather()
	var foot := tower.global_position
	var tall := tower._top
	var cuts: Array[Dictionary] = []
	for wood: Dictionary in _woods:
		var size: Vector2 = wood.size
		for i: int in (wood.at as Array).size():
			var now: Transform3D = wood.at[i]
			var share := _share_left(now, size, foot, tall)
			if share < 1.0:
				var then := Transform3D(now.basis * share if share > 0.0 else GONE, now.origin)
				wood.at[i] = then
				cuts.append({ "mm": wood.mm, "i": i, "from": now, "to": then })
				_shrink_shade(now.origin, share, cuts)
	if not cuts.is_empty():
		tower.create_tween().tween_method(_grow.bind(cuts), 0.0, 1.0, SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)


## 이 소품을 몇 배로 줄여야 타워가 보이나 (1 = 그대로, 0 = 치운다)
func _share_left(prop: Transform3D, size: Vector2, foot: Vector3, tall: float) -> float:
	if absf(prop.origin.x - foot.x) > tall or absf(prop.origin.z - foot.z) > tall * 1.6:
		return 1.0
	var at := _seen_from(prop.origin, foot)
	var width := prop.basis.x.length() * size.x * PROP_HALF
	var height := prop.basis.y.length() * size.y
	var room := tall * BASE_SHARE - at.y
	if height <= 0.0 or at.z >= 0.0 or height <= room or absf(at.x) >= width + tall * TOWER_HALF:
		return 1.0
	var share := room / height
	return share if share >= LEAST else 0.0


## from 의 밑동이 foot 에서 보아 화면 오른쪽 · 위 · 안쪽(+ = 더 멀다)으로 얼마나 떨어졌나
func _seen_from(from: Vector3, foot: Vector3) -> Vector3:
	var gap := from - foot
	return Vector3(gap.dot(_cam.global_basis.x), gap.dot(_cam.global_basis.y), -gap.dot(_cam.global_basis.z))


## 명소 그림 (FieldArt, 0번 = 관문은 뺀다 · MARK 를 단 3장의 집과 석상). 전장을 다 꾸민 뒤에 처음 물을 때 한 번 찾는다
func _find_marks() -> void:
	_looked = true
	for node: Node in _view.find_children("*", "MeshInstance3D", true, false):
		if not node.has_meta(MARK) and (node.name == &"FieldArt_0" or not node.name.begins_with("FieldArt_")):
			continue
		_built = _built or node.has_meta(MARK)
		var quad := (node as MeshInstance3D).mesh as QuadMesh
		_marks.append({ "foot": (node as MeshInstance3D).global_position, "half": quad.size.x * 0.4, "top": quad.center_offset.y + quad.size.y * 0.46 })


func _gather() -> void:
	for node: Node in _view.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm == null:
			continue
		if mm.has_meta(WOODS):
			_woods.append({ "mm": mm, "size": (mm.mesh as QuadMesh).size, "at": mm.get_meta(WOODS) })
		elif mm.has_meta(SHADES):
			_shades = mm
			_shade_spots = mm.get_meta(SHADES)
			for i: int in _shade_spots.size():
				_shade_at.get_or_add(_spot(_shade_spots[i].origin), []).append(i)


func _shrink_shade(foot: Vector3, share: float, cuts: Array[Dictionary]) -> void:
	for i: int in _shade_at.get(_spot(foot), []):
		var now := _shade_spots[i]
		_shade_spots[i] = Transform3D(now.basis * share if share > 0.0 else GONE, now.origin)
		cuts.append({ "mm": _shades, "i": i, "from": now, "to": _shade_spots[i] })


static func _spot(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x * 100.0), roundi(p.z * 100.0))


func _grow(t: float, cuts: Array[Dictionary]) -> void:
	for cut: Dictionary in cuts:
		var from: Transform3D = cut.from
		var to: Transform3D = cut.to
		(cut.mm as MultiMesh).set_instance_transform(cut.i, Transform3D(Basis(from.basis.x.lerp(to.basis.x, t), from.basis.y.lerp(to.basis.y, t), from.basis.z.lerp(to.basis.z, t)), from.origin))
