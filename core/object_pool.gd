## 오브젝트 풀
## 몬스터·투사체처럼 자주 생기고 사라지는 노드를 지우지 않고 재사용한다 (모바일 발열·끊김 방지).
## 사용법:
##   var pool := ObjectPool.new()
##   pool.setup("slime", func(): return Monster.new(), 150, 30, container)
##   var m := pool.acquire()          # 없으면 null (최대치 도달)
##   ObjectPool.release_self(m)       # 반납 (엔티티가 스스로 호출)
## 풀에 들어가는 노드는 선택적으로 on_spawn() / on_despawn() 을 구현할 수 있다.
class_name ObjectPool
extends Node

const TAG := "Pool"
const META_KEY := "_object_pool"

var pool_name: String = ""
var max_size: int = 0
var _factory: Callable
var _container: Node
var _free: Array[Node] = []
var _active: Dictionary = {}   # instance_id -> Node
var _total_created: int = 0


func setup(p_name: String, factory: Callable, p_max_size: int, prewarm: int = 0, container: Node = null) -> void:
	pool_name = p_name
	_factory = factory
	max_size = maxi(1, p_max_size)
	_container = container if container != null else self
	for i in mini(prewarm, max_size):
		var n := _create()
		if n == null:
			break
		_free.append(n)


## 사용 가능한 노드를 꺼낸다. 최대치면 null → 호출하는 쪽은 반드시 null 체크.
func acquire() -> Node:
	var node: Node = null
	while not _free.is_empty() and node == null:
		var candidate: Node = _free.pop_back()
		if is_instance_valid(candidate):
			node = candidate
		else:
			_total_created -= 1   # 누군가 queue_free 해버린 노드는 버린다
			GameLog.warn(TAG, "%s: 풀 밖에서 삭제된 노드 발견" % pool_name)
	if node == null:
		if _total_created >= max_size:
			GameLog.warn_once("exhausted:" + pool_name, TAG, "%s 풀 최대치(%d) 도달 — 생성 생략" % [pool_name, max_size])
			return null
		node = _create()
		if node == null:
			return null
	_active[node.get_instance_id()] = node
	_set_active(node, true)
	if node.has_method("on_spawn"):
		node.on_spawn()
	return node


## 노드를 풀에 돌려놓는다. 두 번 반납하거나 다른 풀의 노드면 무시하고 경고.
## 인자 타입을 비워 둔 이유: 이미 삭제된 객체가 들어와도 타입 오류 없이 false 로 처리하기 위해.
func release(node) -> bool:
	if not is_instance_valid(node):
		return false
	var id: int = node.get_instance_id()
	if not _active.has(id):
		GameLog.warn(TAG, "%s: 활성 상태가 아닌 노드 반납 시도 (중복 반납?)" % pool_name)
		return false
	_active.erase(id)
	if node.has_method("on_despawn"):
		node.on_despawn()
	_set_active(node, false)
	_free.append(node)
	return true


func release_all() -> void:
	for id in _active.keys():
		var node = _active[id]
		if is_instance_valid(node):
			release(node)
		else:
			_active.erase(id)       # 풀 밖에서 삭제된 노드는 장부에서만 지운다
			_total_created -= 1


func active_count() -> int:
	return _active.size()


func free_count() -> int:
	return _free.size()


## 엔티티가 자기 자신을 반납할 때. 풀 소속이 아니면 그냥 삭제.
static func release_self(node) -> void:
	if not is_instance_valid(node):
		return
	var pool: Variant = node.get_meta(META_KEY, null)
	if pool is ObjectPool and is_instance_valid(pool):
		(pool as ObjectPool).release(node)
	else:
		node.queue_free()


func _create() -> Node:
	if not _factory.is_valid():
		GameLog.error(TAG, "%s: factory 가 유효하지 않음" % pool_name)
		return null
	var node: Variant = _factory.call()
	if not (node is Node):
		GameLog.error(TAG, "%s: factory 가 Node 를 반환하지 않음" % pool_name)
		return null
	node.set_meta(META_KEY, self)
	_container.add_child(node)
	_set_active(node, false)
	_total_created += 1
	return node


func _set_active(node: Node, on: bool) -> void:
	node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if node is Node3D or node is CanvasItem:
		node.visible = on
