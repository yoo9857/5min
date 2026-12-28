## 탑 부품의 그림을 뒤에서 읽어 붙들어 둔다 (tower_hoist.gd): 누르거나 탭을 여는 순간 디스크에서 읽으면 15 ~ 60ms 멈칫한다.
extends RefCounted

const LateArt := preload("res://game/ui/late_art.gd")

## 경로 → 그림. 책을 덮으면 놓는다
var _kept := {}
## 앞으로 쓸지 몰라 한 장씩 읽어 두는 것
var _ahead: Array[String] = []
## 지금 세우는 탑에 당장 필요한 것
var _wanted: Array[String] = []


func release() -> void:
	_kept.clear()
	_ahead.clear()


## 고를 수 있는 부품 모두를 한 장씩. 지금 펼친 부위부터
func warm(slot_first: String) -> void:
	_ahead.clear()
	for mine: bool in [true, false]:
		for id: String in GameDB.tower_parts:
			var slot := str((GameDB.tower_parts[id] as Dictionary).get("slot", ""))
			if (slot == slot_first) != mine:
				continue
			for path: String in [TowerArt.texture_path(id), TowerArt.front_path(id) if slot == "body" else ""]:
				if path != "" and not _kept.has(path) and not _ahead.has(path):
					_ahead.append(path)


func read_ahead() -> void:
	if not _ahead.is_empty() and _fetch(_ahead[0]):
		_ahead.pop_front()


## 이 부품들로 탑을 세우는 데 모자란 그림을 부탁한다. frame = 무기의 방향 칸
func send_for(parts: Dictionary, frame: int) -> void:
	_wanted.clear()
	for slot: String in TowerArt.SLOTS:
		var id := str(parts.get(slot, ""))
		for path: String in [TowerArt.texture_path(id, frame if slot == "weapon" else 0), TowerArt.front_path(id) if slot == "body" else ""]:
			if path != "" and not ResourceLoader.has_cached(path) and not _fetch(path):
				_wanted.append(path)


## 부탁한 그림이 아직 오는 중인가
func coming() -> bool:
	return not _wanted.is_empty()


## 방금 마지막 그림이 도착했으면 true
func arrived() -> bool:
	if _wanted.is_empty():
		return false
	_wanted.assign(_wanted.filter(func(path: String) -> bool: return not _fetch(path)))
	return _wanted.is_empty()


## 다 읽었거나 읽을 수 없으면 true
func _fetch(path: String) -> bool:
	var tex := LateArt.take(path)
	if tex != null:
		_kept[path] = tex
	return tex != null or not LateArt.waiting(path)
