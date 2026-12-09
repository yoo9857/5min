## 경험치·레벨. 필요 경험치 = base * growth^(레벨-1)
class_name LevelSystem
extends RefCounted

var level: int = 1
var xp: int = 0
var pending_level_ups: int = 0   # 아직 카드를 안 고른 레벨업 수
var _base: float = 5.0
var _growth: float = 1.25


func _init(base: float = 5.0, growth: float = 1.25) -> void:
	_base = maxf(1.0, base)
	_growth = maxf(1.0, growth)


func needed_for(lv: int) -> int:
	return maxi(1, int(round(_base * pow(_growth, maxi(0, lv - 1)))))


## 레벨업한 횟수를 돌려준다.
func add_xp(amount: int) -> int:
	if amount <= 0:
		return 0
	xp += amount
	var ups := 0
	while xp >= needed_for(level):
		xp -= needed_for(level)
		level += 1
		ups += 1
		if ups > 100:   # 데이터 실수로 인한 무한 루프 방지
			GameLog.error("LevelSystem", "레벨업 100회 초과 — 경험치 데이터 확인 필요")
			xp = 0
			break
	pending_level_ups += ups
	Events.xp_changed.emit(xp, needed_for(level), level)
	for i in ups:
		Events.level_up.emit(level - ups + i + 1)
	return ups
