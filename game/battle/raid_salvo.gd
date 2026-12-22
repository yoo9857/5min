## 한 회차의 추가 공격. 예고하는 순간의 좌표와 방향을 고정하고 그 표식 한 개로 그림과 타격을 함께 판정한다.
extends RefCounted

signal warned
signal struck(kind: String, origin: Vector2, damage: float)

enum Shape { METEOR, RAKE, CROSS, NOVA, RING }
const SHAPES := { "meteor": Shape.METEOR, "cinder": Shape.METEOR, "rake": Shape.RAKE,
	"cross": Shape.CROSS, "nova": Shape.NOVA, "ring": Shape.RING }
const TAIL := 0.64
const EPS := 0.000001


class Strike:
	var kind: String
	var shape: int
	var at: float
	var lead: float
	var origin := Vector2.ZERO
	var axis := Vector2.RIGHT
	var width: float
	var spacing: float
	var damage: float
	var fired := false

	## 음수는 위험, 0은 경계(피격). raid_salvo.gdshader의 거리식과 같은 좌표계.
	func distance(p: Vector2) -> float:
		var delta := p - origin
		var x := absf(delta.dot(axis))
		var y := absf(delta.cross(axis))
		match shape:
			Shape.RAKE:
				return minf(x, absf(x - spacing)) - width
			Shape.CROSS:
				return minf(x, y) - width
			Shape.RING:
				var r := delta.length()
				return maxf(width - r, r - spacing)
			Shape.METEOR:
				if spacing > 0.0:
					return Vector2(minf(x, absf(x - spacing)), y).length() - width
		return delta.length() - width

	func contains(p: Vector2) -> bool:
		return distance(p) <= EPS

	func charge(t: float) -> float:
		return clampf(1.0 - (at - t) / lead, 0.0, 1.0)


var current: Strike
var _queue: Array[Strike] = []
var _next := 0
var _boss := Vector2.ZERO
var _cfg: Dictionary
var _level := 0
var _sweep := 0.0


func begin(rules: Dictionary, phase: int, first: int, index: int) -> void:
	_cfg = rules.salvo
	_level = phase - 1
	_boss = Vector2(rules.boss_at[0], rules.boss_at[1])
	_sweep = float(rules.sweep_sec)
	_next = 0
	current = null
	_queue.clear()
	var sign_x := -1.0 if first == 0 else 1.0
	var count := 0
	for row: Array in _cfg.rounds[_level]:
		var strike := _make(row[0], row[1], row[2])
		var angle := 0.0
		match strike.shape:
			Shape.RAKE:
				angle = sign_x * (0.42 if count % 2 == 0 else -0.62)
				count += 1
			Shape.CROSS:
				angle = sign_x * (PI * 0.25 if index % 2 == 1 else 0.12)
			Shape.METEOR:
				angle = sign_x * (0.32 if _queue.size() % 2 == 0 else -0.38)
		strike.axis = Vector2.from_angle(angle)
		_queue.append(strike)


func _make(kind: String, hit: float, lead: float) -> Strike:
	var s := Strike.new()
	s.kind = kind
	s.shape = SHAPES[kind]
	s.at = hit
	s.lead = lead
	var row: Array = _cfg.shapes[kind]
	s.width = float(row[0][_level])
	s.spacing = 0.0 if _level == 0 and kind == "meteor" else float(row[1])
	s.damage = float(row[2][_level])
	return s


## 비늘을 깨면 준비하던 공격을 끊는다. 용이 웅크린 동안에는 비늘 파편만 떨어진다.
func shatter(t: float, defeated: bool) -> void:
	if defeated or (current != null and not current.fired):
		current = null
	if defeated:
		_queue.clear()
		_next = 0
		return
	var hits: Array[float] = []
	for i: int in range(_next, _queue.size()):
		hits.append(_queue[i].at)
	if _level > 0:
		hits.append(_sweep)
	_queue.clear()
	_next = 0
	for hit: float in hits:
		var lead := float(_cfg.cinder_lead)
		if hit - lead >= t + float(_cfg.recovery_sec):
			_queue.append(_make("cinder", hit, lead))


## 긴 틱도 지나간 타격을 한 번씩, 발생 순서대로 처리한다. 피격 직후의 잔광에는 판정이 없다.
func advance(t: float, p: Vector2) -> void:
	while true:
		if current != null:
			if not current.fired and t + EPS >= current.at:
				current.fired = true
				struck.emit(current.kind, current.origin, current.damage if current.contains(p) else 0.0)
			if t < current.at + TAIL:
				return
			current = null
		if _next >= _queue.size():
			return
		var event := _queue[_next]
		if t + EPS < event.at - event.lead:
			return
		_next += 1
		current = event
		current.origin = _boss if event.shape in [Shape.NOVA, Shape.RING] else p
		if t < current.at:
			warned.emit()
