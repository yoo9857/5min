## 보스까지 쓰러뜨려야 이기는 판(stages.csv win = boss)의 마무리 (docs/DESIGN.md 「마지막 결전」, docs/STATE_CHART.md). 전투 상태는 RUNNING 그대로다.
##   QUIET → FIGHT : 5:00 에 보스가 살아 있으면 판이 끝나지 않는다. 수호석의 빛이 퍼지며 작은 마물을 쓸어 가고 보스와 정예만 남는다.
##   FIGHT → WON   : 보스가 쓰러지면 남은 마물도 빛에 사라지고, win_sec 뒤에 이긴다. 그동안은 지지 않는다.
##   오래 끌수록 보스의 타격이 세진다 (Monster.fury) — 회복 타워만으로 끝없이 버티지 못하게.
class_name Showdown
extends RefCounted

enum Step { QUIET, FIGHT, WON }

var step := Step.QUIET
## 5:00 이 지나고 흐른 시간
var sec := 0.0
var _host: Battle
var _left := 0.0
## 퍼지는 빛의 반지름. 마지막 빛은 정예까지 쓸어 간다
var _light := 0.0
var _cfg: Dictionary = GameDB.bal("showdown", {})


func _init(host: Battle) -> void:
	_host = host
	_host._circle.sealed = GameDB.must_beat_boss(host.stage_id)


## 시간이 다 된 뒤 매 프레임. true = 아직 끝나지 않았다
func holds(delta: float) -> bool:
	var boss := _boss()
	if step == Step.QUIET:
		if boss == null or not GameDB.must_beat_boss(_host.stage_id):
			return _open()
		step = Step.FIGHT
		Events.showdown_started.emit(boss.monster_id)
	sec += delta
	if step == Step.FIGHT:
		if boss == null:
			step = Step.WON
			_light = 0.0
			_left = float(_cfg.win_sec)
			Events.showdown_won.emit()
		else:
			boss.fury = 1.0 + float(_cfg.fury_per_sec) * sec
	_sweep(delta)
	if step == Step.WON:
		_left -= delta
		if _left <= 0.0:
			return _open()
	return true


## 다섯째 고리까지 다 찼다: 귀환문을 연다
func _open() -> bool:
	_host._circle.sealed = false
	_host._circle.set_charge(1.0)
	return false


func _boss() -> Monster:
	for foe: Monster in Foes.all(_host.get_tree()):
		if foe.is_alive() and foe.is_boss():
			return foe
	return null


func _sweep(delta: float) -> void:
	if _light > _host._layout.half_size.length():
		return
	_light += float(_cfg.light_speed) * delta
	var stone := _host._circle.global_position
	for foe: Monster in Foes.all(_host.get_tree()):
		if foe.is_alive() and (step == Step.WON or not foe.elite) and not foe.is_boss() and MapLayout.ground_distance_squared(foe.global_position, stone) <= _light * _light:
			foe.banish(stone)
