## 타워 설치 규칙 (자유 배치): 막힌 땅(길·물·광장·숲·맵 바깥)이 아니고, 이미 지은 타워와 min_gap 이상 떨어져 있고, 골드가 충분해야 한다.
## 막힌 땅 판정은 blocked(p: Vector2) -> int (MapLayout.placement_block) 를 받아 쓴다. 노드를 모르는 순수 규칙이라 테스트에서 그대로 검증한다.
class_name TowerBuilder
extends RefCounted

enum Result { OK, UNKNOWN_TOWER, BLOCKED, TOO_CLOSE, NOT_ENOUGH_GOLD }

const MESSAGES := {
	Result.UNKNOWN_TOWER: "build.unknown",
	Result.BLOCKED: "build.blocked",
	Result.TOO_CLOSE: "build.too_close",
	Result.NOT_ENOUGH_GOLD: "build.short_gold",
}
## 막힌 이유별 안내 (MapLayout.Block)
const BLOCK_MESSAGES := {
	MapLayout.Block.OUTSIDE: "build.block.outside",
	MapLayout.Block.ROAD: "build.block.road",
	MapLayout.Block.WATER: "build.block.water",
	MapLayout.Block.PLAZA: "build.block.plaza",
	MapLayout.Block.FOREST: "build.block.forest",
	MapLayout.Block.BELL: "boss.block",
	MapLayout.Block.LIMIT: "boss.limit",
	MapLayout.Block.HOUSE: "build.block.house",
}

var min_gap := 2.2
var placed: Array[Vector2] = []
var _blocked: Callable


func _init(blocked: Callable, p_min_gap: float) -> void:
	_blocked = blocked
	min_gap = maxf(0.1, p_min_gap)


## 땅과 간격만 본다 (미리보기 판 색, 버튼 보이기)
func can_place(p: Vector2) -> Result:
	if _blocked.is_valid() and int(_blocked.call(p)) != MapLayout.Block.OK:
		return Result.BLOCKED
	for q: Vector2 in placed:
		if q.distance_to(p) < min_gap:
			return Result.TOO_CLOSE
	return Result.OK


func check(tower: Dictionary, p: Vector2, gold: int) -> Result:
	if tower.is_empty():
		return Result.UNKNOWN_TOWER
	var place := can_place(p)
	if place != Result.OK:
		return place
	if gold < int(tower["cost"]):
		return Result.NOT_ENOUGH_GOLD
	return Result.OK


## 실패 안내 문구 (막힌 땅이면 무엇 때문인지까지)
func message(result: Result, p: Vector2) -> String:
	var key: String = MESSAGES.get(result, "")
	if result == Result.BLOCKED and _blocked.is_valid():
		key = BLOCK_MESSAGES.get(int(_blocked.call(p)), key)
	return T.t(key) if key != "" else ""


## check 가 OK 일 때만 호출
func occupy(p: Vector2) -> void:
	placed.append(p)
