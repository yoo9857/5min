## 성장 카드: 무작위 N장 제시 → 선택 → 플레이어 능력치에 적용
class_name UpgradeSystem
extends RefCounted

var _cards: Array = []
var _stacks: Dictionary = {}   # card id -> 선택 횟수
var _rng := RandomNumberGenerator.new()


func _init(cards: Array, seed_value: int = -1) -> void:
	_cards = cards
	if seed_value >= 0:
		_rng.seed = seed_value   # 일일 도전 모드(동일 조건)용
	else:
		_rng.randomize()


func stack_of(id: String) -> int:
	return _stacks.get(id, 0)


## 아직 최대치가 아닌 카드 중 중복 없이 count 장. 남은 카드가 적으면 그만큼만.
func roll(count: int) -> Array:
	var pool := _cards.filter(func(c): return stack_of(c["id"]) < int(c["max_stack"]))
	var picked := []
	while picked.size() < count and not pool.is_empty():
		picked.append(pool.pop_at(_rng.randi_range(0, pool.size() - 1)))
	return picked


func apply(card: Dictionary, player: Player) -> bool:
	if player == null or not is_instance_valid(player):
		GameLog.error("Upgrade", "적용할 플레이어 없음")
		return false
	if stack_of(card.get("id", "")) >= int(card.get("max_stack", 0)):
		GameLog.warn("Upgrade", "'%s' 이미 최대치" % card.get("id", "?"))
		return false
	if not player.apply_modifier(card["stat"], card["op"], float(card["value"])):
		return false
	_stacks[card["id"]] = stack_of(card["id"]) + 1
	return true
