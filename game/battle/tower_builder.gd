## 타워 설치 규칙: 정해진 자리에만, 한 자리에 하나, 용사가 자리 근처에 있어야 하고, 골드가 충분해야 한다.
## 노드를 모르는 순수 규칙이라 테스트에서 그대로 검증한다.
class_name TowerBuilder
extends RefCounted

enum Result { OK, UNKNOWN_TOWER, NOT_NEAR_SITE, NOT_ENOUGH_GOLD }

const MESSAGES := {
	Result.UNKNOWN_TOWER: "알 수 없는 타워",
	Result.NOT_NEAR_SITE: "빈 설치 자리 가까이 가세요",
	Result.NOT_ENOUGH_GOLD: "골드가 부족해요",
}

var sites: Array[Vector2] = []
var site_radius: float = 1.6
var _occupied: Dictionary = {}


func _init(p_sites: Array[Vector2], p_site_radius: float) -> void:
	sites = p_sites
	site_radius = maxf(0.1, p_site_radius)


func is_occupied(index: int) -> bool:
	return _occupied.has(index)


## 용사 위치에서 가장 가까운 빈 자리 (반경 안), 없으면 -1
func free_site_near(pos: Vector2) -> int:
	var best := -1
	var best_d := site_radius
	for i: int in sites.size():
		var d := pos.distance_to(sites[i])
		if not is_occupied(i) and d <= best_d:
			best_d = d
			best = i
	return best


func check(tower: Dictionary, player_pos: Vector2, gold: int) -> Result:
	if tower.is_empty():
		return Result.UNKNOWN_TOWER
	if free_site_near(player_pos) < 0:
		return Result.NOT_NEAR_SITE
	if gold < int(tower["cost"]):
		return Result.NOT_ENOUGH_GOLD
	return Result.OK


## check 가 OK 일 때만 호출. 차지한 자리 번호를 돌려준다.
func occupy_near(player_pos: Vector2) -> int:
	var index := free_site_near(player_pos)
	if index >= 0:
		_occupied[index] = true
	return index
