## 판정 전용. 회차 안에서만 시각을 비교하고 보급·일시정지 중에는 진행하지 않는다.
class_name RaidTimeline
extends RefCounted

signal attuned(side: int)
signal impact(stone_damage: float, hero_damage: float)
signal sweep(damage: float)

const EPS := 0.000001
const Salvo := preload("res://game/battle/raid_salvo.gd")
var salvo := Salvo.new()
var cfg: Dictionary
var pads := PackedVector2Array()
var hp := 0.0
var total := 0.0
var floor_hp := 0.0
var phase := 1
var index := 0
var main_side := 0
var first := 0
var time := 0.0
var elapsed := 0.0
var hold := 0.0
var locked: Array[int] = []
var echoes := 0
var rounds: Array[Dictionary] = []
var reflected := false
var broken := false
var exhausted := false
var _start_side := 0
var _max_rounds := 0
var _marks: Array[int] = []
var _closed := false


func _init(rules: Dictionary, duration: float, right_first := false) -> void:
	cfg = rules
	pads = MapLayout.points(cfg.pads)
	for value: Variant in cfg.shell_hp:
		total += float(value)
	hp = total
	_max_rounds = roundi(duration / float(cfg.cycle_sec))
	_start_side = 1 if right_first else 0
	next_round()


func next_round() -> void:
	if index > 0 and (not complete() or exhausted or hp <= 0.0 or index >= _max_rounds):
		return
	if broken:
		phase += 1
	if index == 0 or broken:
		floor_hp = maxf(0.0, hp - float(cfg.shell_hp[phase - 1]))
	main_side = (_start_side + index) % 2
	first = 1 - main_side if phase == 2 else main_side
	index += 1
	time = 0.0
	hold = 0.0
	reflected = false
	broken = false
	_closed = false
	locked.clear()
	_marks.clear()
	salvo.begin(cfg, phase, first, index)


func required() -> int:
	return 2 if phase == 3 else 1


func blast_radius() -> float:
	return float(cfg.blast_radii[phase - 1])


func sweep_gap() -> float:
	return float(cfg.sweep_gaps[phase - 1])


func blast_hits(pos: Vector2) -> bool:
	var radius := blast_radius() + EPS
	for id: int in locked:
		if pos.distance_squared_to(pads[id]) <= radius * radius:
			return true
	return false


func sweep_hits(pos: Vector2) -> bool:
	return (pos.x if first == 1 else -pos.x) >= sweep_gap() - EPS


func target() -> int:
	if locked.size() == required() or time >= float(cfg.lock_sec):
		return -1
	return first if locked.is_empty() else 1 - first


func open() -> bool:
	return reflected and not broken and not _closed and hp > 0.0


func complete() -> bool:
	return time >= float(cfg.cycle_sec)


## 스킵된 프레임도 활성 구간과 실제로 겹친 시간만 인정한다. 경계 사건은 한 번만.
func advance(delta: float, pos: Vector2) -> void:
	if complete() or not is_finite(delta) or delta <= 0.0 or exhausted or _closed or hp <= 0.0:
		return
	var before := time
	var side := target()
	time = minf(before + delta, float(cfg.cycle_sec))
	for edge: float in [float(cfg.activate_sec), float(cfg.lock_sec), float(cfg.echo_sec),
			float(cfg.fade_sec), float(cfg.sweep_sec), float(cfg.cycle_sec)]:
		if absf(time - edge) < EPS:
			time = edge
	elapsed = (index - 1) * float(cfg.cycle_sec) + time
	var from := maxf(before, float(cfg.activate_sec))
	var until := minf(time, float(cfg.lock_sec))
	if side >= 0 and until > from:
		if pos.distance_squared_to(pads[side]) <= (float(cfg.pad_radius) + EPS) ** 2:
			var need := float(cfg.hold_sec) - hold
			hold += until - from
			if hold + EPS >= float(cfg.hold_sec):
				_marks.append(roundi((elapsed - time + from + need) * 1000.0))
				locked.append(side)
				hold = 0.0
				attuned.emit(side)
		else:
			hold = 0.0
	if time >= float(cfg.lock_sec):
		hold = 0.0
	if before < float(cfg.echo_sec) and time >= float(cfg.echo_sec):
		salvo.advance(float(cfg.echo_sec), pos)
		reflected = locked.size() == required()
		rounds.append({ "pads_ms": _marks.duplicate(), "success": reflected, "broken": false })
		var penalty := 0.0
		if reflected:
			echoes += 1
		else:
			if index > 1:
				penalty = float(cfg.stone_damage) * (0.5 if not locked.is_empty() else 1.0)
			exhausted = cfg.shell_hp.size() - phase + 1 > _max_rounds - index
		impact.emit(penalty, float(cfg.blast_damage) if blast_hits(pos) else 0.0)
		if exhausted:
			time = float(cfg.echo_sec)
			elapsed = (index - 1) * float(cfg.cycle_sec) + time
			return
	salvo.advance(time, pos)
	if phase > 1 and not broken and before < float(cfg.sweep_sec) and time >= float(cfg.sweep_sec):
		sweep.emit(float(cfg.sweep_damage) if sweep_hits(pos) else 0.0)
	if complete() and index < _max_rounds:
		exhausted = cfg.shell_hp.size() - phase + (0 if broken else 1) > _max_rounds - index


func hit(raw: float) -> float:
	if not open() or raw <= 0.0 or not is_finite(raw):
		return 0.0
	var mult := float(cfg.fade_mult if time >= float(cfg.fade_sec) else cfg.expose_mult)
	var dealt := minf(hp - floor_hp, raw * mult)
	hp = maxf(floor_hp, hp - dealt)
	if hp <= floor_hp + EPS:
		hp = floor_hp
		broken = true
		salvo.shatter(time, hp <= 0.0)
		rounds[-1]["broken"] = true
		if complete():
			exhausted = cfg.shell_hp.size() - phase > _max_rounds - index
	return dealt


## 물리 틱의 모든 타격 뒤 호출한다. +30초에 도착한 타격까지 받은 뒤 판정을 닫는다.
func verdict(stone_left: float, hero_left: float) -> String:
	if complete() or exhausted or stone_left <= 0.0 or hero_left <= 0.0 or hp <= 0.0:
		_closed = true
	if stone_left <= 0.0:
		return "stone"
	if hero_left <= 0.0:
		return "hero"
	if hp <= 0.0:
		return "victory"
	if complete() and index == _max_rounds:
		return "timeout"
	return "exhausted" if exhausted else ""


## [마물, 관문(0 주·1 반대), 시작 초, 묶음 수, 간격, 묶음당 수]
func entries() -> Array:
	var list := []
	var warnings := {}
	for row: Array in cfg.waves[phase - 1]:
		var start := (index - 1) * float(cfg.cycle_sec) + float(row[2])
		var interval := float(row[4])
		var gate := str(cfg.gates[int(row[1]) ^ main_side])
		var entry := { "monster": str(row[0]), "gate": gate, "silent": true,
			"start": start, "end": start + interval * float(row[3]), "interval": interval,
			"count": int(row[5]), "once": int(row[3]) == 1 }
		list.append(entry)
		if not warnings.has(gate) or start < float(warnings[gate]["start"]):
			warnings[gate] = entry
	for entry: Dictionary in warnings.values():
		entry["silent"] = false
	return list
