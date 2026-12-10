## 전투 중 재화(골드). 매 전투 0에서 시작하고 전투가 끝나면 사라진다 (기획서 09장: 성장 격차 없음).
class_name Wallet
extends RefCounted

var gold: int = 0
## 이번 판에 번 골드 합계 (쓴 것과 상관없이)
var earned: int = 0


func _init(start_gold: int = 0) -> void:
	gold = maxi(0, start_gold)


func add(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	earned += amount
	Events.gold_changed.emit(gold)


func try_spend(amount: int) -> bool:
	if amount < 0 or amount > gold:
		return false
	gold -= amount
	Events.gold_changed.emit(gold)
	return true
