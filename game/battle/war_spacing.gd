## 전쟁터의 물건이 설 자리 (docs/DESIGN_ENDLESS.md 「전장」): 그림의 실제 폭만큼 서로 떨어지고, 나무가 물건 앞을 막지 않고, 비탈에는 돌과 그루터기만 구르고,
## 관문 뒤는 비우고, 같은 물건은 가까이 다시 서지 않는다. 이야기 전장에서는 장면(stage_scenes.gd)만 쓴다: 숲은 예전 자리 그대로라 MapView._spacing 이 비어 있다.
extends RefCounted

const ART := preload("res://game/battle/field_art.gd")
## 같은 물건 사이의 거리 · 자리를 찾는 칸
const TWIN_GAP := 6.5
const CELL := 6.0
## 두 폭의 합의 절반에서 이만큼까지 다가설 수 있다 · 앞뒤로 비우는 거리 · 나무가 물건 앞에 설 때 비우는 거리
const TOUCH := 0.80
const DEPTH := 2.3
const SHADE := 2.7
## 이보다 기울면 물건을 세우지 않는다: 폭 1칸마다의 높이 차 · 앞뒤 높이 차
const LEAN := Vector2(0.12, 0.48)
## 비탈에 굴러 있어도 되는 것 (돌무더기 · 그루터기)
const LOOSE: Array[int] = [6, 7]
const TREE := -1

## 지금 놓는 무리 (0 = 흩뿌린 것). 같은 무리끼리는 손으로 짠 배치라 서로 재지 않는다
var scene := 0
var _layout: MapLayout
var _spans: Array
var _extras: Array
var _gates: Array[Vector2] = []
## 칸 → [Vector4(x, z, 폭, 무리)]
var _feet: Dictionary[Vector2i, Array] = {}
## (칸, 물건 번호) → 자리들
var _twins: Dictionary[Vector3i, Array] = {}


## set_id = 물건의 폭을 읽을 지형 세트 (빈 값 = 그 전장의 세트)
func _init(layout: MapLayout, set_id := "") -> void:
	_layout = layout
	var scenery := MapView.SET.scenery(set_id if set_id != "" else str(layout.terrain.get("set", "")))
	_spans = scenery.get("spans", [])
	_extras = scenery.get("extras", [])
	for id: String in layout.gates:
		_gates.append(layout.gate_position(id))
	var spots := MapLayout.points(layout.terrain.get("landmarks", []))
	var kinds: Array = layout.terrain.get("landmark_art", [])
	for i: int in mini(spots.size(), kinds.size()):
		_note(spots[i], float(ART.WIDTHS[int(kinds[i])]), 0)


func span(frame: int) -> float:
	return float(_spans[frame]) if frame < _spans.size() else 3.0


func fits(p: Vector2, frame: int, size: float) -> bool:
	var tree := frame in MapView.TREES
	for gate: Vector2 in _gates:
		if behind(p, gate) or (tree and Rect2(gate - Vector2(3.55, 0.5), Vector2(7.1, 7.2)).has_point(p)):
			return false
	var wide := size * span(frame)
	return (tree or frame in LOOSE or level(p, wide)) and not _touches(p, wide, TREE if tree else scene)


## 언덕에 심으면 높이 때문에 관문 앞으로 튀어나오는 자리
func behind(p: Vector2, gate: Vector2) -> bool:
	return Rect2(gate - Vector2(4.8, 5.6), Vector2(9.6, 6.2)).has_point(p)


func level(p: Vector2, wide: float) -> bool:
	var across := Vector2(wide * 0.5, 0.0)
	var along := Vector2(0.0, 0.9)
	return absf(_layout.ground_height_at(p + across) - _layout.ground_height_at(p - across)) < wide * LEAN.x \
		and absf(_layout.ground_height_at(p + along) - _layout.ground_height_at(p - along)) < LEAN.y


func claim(p: Vector2, frame: int, size: float) -> void:
	var tree := frame in MapView.TREES
	_note(p, size * span(frame), TREE if tree else scene)
	if scene == 0 and not tree:
		(_twins.get_or_add(Vector3i(floori(p.x / TWIN_GAP), floori(p.y / TWIN_GAP), frame), []) as Array).append(p)


## 이 자리에 흩뿌릴 물건: 같은 것이 곁에 있거나 자리가 좁으면 extras 의 다음 것 (없으면 -1)
func fresh(p: Vector2, frame: int, size: float) -> int:
	if frame in MapView.TREES:
		return frame
	var at := _extras.find(frame)
	for i: int in _extras.size():
		var pick := int(_extras[(at + i) % _extras.size()])
		if not _twin_near(p, pick) and fits(p, pick, size):
			return pick
	return -1


func _note(p: Vector2, wide: float, owner: int) -> void:
	(_feet.get_or_add(Vector2i((p / CELL).floor()), []) as Array).append(Vector4(p.x, p.y, wide, owner))


func _touches(p: Vector2, wide: float, owner: int) -> bool:
	var cell := Vector2i((p / CELL).floor())
	for dx: int in [-1, 0, 1]:
		for dz: int in [-1, 0, 1]:
			for foot: Vector4 in _feet.get(cell + Vector2i(dx, dz), []):
				if int(foot.w) == owner and owner != 0:
					continue
				var gap := Vector2(p.x - foot.x, p.y - foot.y)
				var shading := (owner == TREE and gap.y > 0.0) or (foot.w < 0.0 and gap.y < 0.0)
				if Vector2(gap.x / (0.5 * TOUCH * (wide + foot.z)), gap.y / (SHADE if shading else DEPTH)).length_squared() < 1.0:
					return true
	return false


## 칸 하나가 TWIN_GAP 이라 둘레 아홉 칸만 보면 된다
func _twin_near(p: Vector2, frame: int) -> bool:
	var cell := Vector2i((p / TWIN_GAP).floor())
	for dx: int in [-1, 0, 1]:
		for dz: int in [-1, 0, 1]:
			for q: Vector2 in _twins.get(Vector3i(cell.x + dx, cell.y + dz, frame), []):
				if q.distance_squared_to(p) < TWIN_GAP * TWIN_GAP:
					return true
	return false
