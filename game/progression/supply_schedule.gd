## 보급 카드 일정: 정해진 시각(at_sec)마다, 그리고 보스를 쓰러뜨릴 때마다 보급 1회가 쌓인다.
## 쌓인 보급은 전투가 RUNNING 일 때 하나씩 카드 선택으로 풀린다. 노드를 모르는 순수 규칙이라 테스트에서 그대로 검증한다.
class_name SupplySchedule
extends RefCounted

var pending: int = 0
var _times: Array[float] = []
var _next := 0
var _on_boss_kill := true


func _init(at_sec: Array, on_boss_kill: bool) -> void:
	for t: Variant in at_sec:
		if (t is float or t is int) and float(t) > 0.0:
			_times.append(float(t))
	_times.sort()
	_on_boss_kill = on_boss_kill


## 전투 경과 시간이 지난 시각만큼 보급을 쌓는다. 새로 쌓인 수를 돌려준다.
func update(elapsed: float) -> int:
	var added := 0
	while _next < _times.size() and elapsed >= _times[_next]:
		_next += 1
		added += 1
	pending += added
	return added


func on_kill(monster_def: Dictionary) -> int:
	if _on_boss_kill and bool(monster_def.get("is_boss", false)):
		pending += 1
		return 1
	return 0


func take() -> bool:
	if pending <= 0:
		return false
	pending -= 1
	return true


func remaining_times() -> int:
	return _times.size() - _next
