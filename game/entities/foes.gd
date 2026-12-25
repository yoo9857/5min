## 전장의 마물 찾기: 타워 · 용사 · 기술 · 투사체가 같은 목록 하나를 함께 쓴다 (전에는 쏠 때마다 저마다 그룹 전체를 새 목록으로 받아 걸렀다).
## 목록은 마물이 나오거나 쓰러질 때만 다시 만든다. 도는 중에 쓰러지면 새 목록이 생기고, 돌던 쪽은 옛 목록을 끝까지 돈다 → is_alive 는 저마다 본다.
## 거리는 한 층의 XZ 평면이다 (MapLayout.ground_distance_squared 와 같은 규칙: 다리 · 비탈의 높이는 뺀다).
class_name Foes
extends RefCounted

const GROUP := &"monsters"
## 레이드 표적은 거리와 상관없이 앞에 세운다
const LATER := 1.0e9

## 화면 끝에서 이만큼(월드) 더 넓게 본다: 키 큰 마물은 발이 화면 아래로 나가도 몸이 보이고, 언덕에서는 자리가 조금 밀린다
const VIEW_MARGIN := 4.5

static var _list: Array[Monster] = []
static var _view := Rect2()
static var _view_tick := -1
static var _view_known := false
static var _stale := true


## 마물이 그룹에 들어오거나 나갔다
static func changed() -> void:
	_stale = true


static func all(tree: SceneTree) -> Array[Monster]:
	if _stale or tree.get_node_count_in_group(GROUP) != _list.size():
		var now: Array[Monster] = []
		for node: Node in tree.get_nodes_in_group(GROUP):
			var foe := node as Monster
			if foe != null:
				now.append(foe)
		_list = now
		_stale = false
	return _list


## 카메라에 들어오는 땅인가. 몸짓처럼 보일 때만 필요한 계산을 건너뛰는 데 쓴다 (판정 · 걸음 · 공격 시각은 화면과 상관없이 돈다)
static func in_view(from: Node3D) -> bool:
	if _view_tick != Engine.get_physics_frames():
		_view_tick = Engine.get_physics_frames()
		_look(from.get_viewport())
	var at := from.global_position
	return not _view_known or _view.has_point(Vector2(at.x, at.z))


static func _look(viewport: Viewport) -> void:
	var cam := viewport.get_camera_3d()
	_view_known = cam != null
	if cam == null:
		return
	var screen := viewport.get_visible_rect().size
	for i: int in 4:
		var corner := Vector2(screen.x * (i % 2), screen.y * (i / 2))
		var way := cam.project_ray_normal(corner)
		if way.y > -0.05:
			_view_known = false
			return
		var from := cam.project_ray_origin(corner)
		var ground := from - way * (from.y / way.y)
		var spot := Vector2(ground.x, ground.z)
		_view = Rect2(spot, Vector2.ZERO) if i == 0 else _view.expand(spot)
	_view = _view.grow(VIEW_MARGIN)


## at 에서 reach 안의 살아 있는 마물 (except 는 뺀다)
static func within(tree: SceneTree, at: Vector3, reach: float, except: Monster = null) -> Array[Monster]:
	var out: Array[Monster] = []
	var most := reach * reach
	for foe: Monster in all(tree):
		var to := foe.global_position - at
		if absf(to.x) <= reach and to.x * to.x + to.z * to.z <= most and foe != except and foe.is_alive():
			out.append(foe)
	return out


## within 을 가까운 순으로. raid_first = 레이드 표적을 맨 앞에
static func ranked(tree: SceneTree, at: Vector3, reach: float, raid_first := true, except: Monster = null) -> Array[Monster]:
	var out: Array[Monster] = []
	var order := PackedFloat64Array()
	for foe: Monster in within(tree, at, reach, except):
		var to := foe.global_position - at
		var far := to.x * to.x + to.z * to.z + (LATER if raid_first and not foe.raid_priority else 0.0)
		var place := order.bsearch(far, false)
		order.insert(place, far)
		out.insert(place, foe)
	return out


## 가장 가까운 하나. 레이드 표적이 닿으면 그것
static func nearest(tree: SceneTree, at: Vector3, reach: float) -> Monster:
	var best: Monster = null
	var least := reach * reach
	for foe: Monster in all(tree):
		var to := foe.global_position - at
		if absf(to.x) > reach or not foe.is_alive():
			continue
		var far := to.x * to.x + to.z * to.z
		if foe.raid_priority and far <= reach * reach:
			return foe
		if far <= least:
			least = far
			best = foe
	return best
