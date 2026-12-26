## 60보다 높은 프레임(FrameRate 90 · 120)에서 움직임을 잇는다. 용사 · 마물 · 투사체는 초당 60번(물리 틱) 걷는다 → 화면이 더 자주 나와도 그 사이에는
## 같은 자리가 되풀이되어, 상한만 올리면 숫자만 120 이고 움직임은 60 그대로다. 그리는 동안만 지난 틱과 이번 틱 사이의 자리에 세우고, 다음 틱 전에 제자리로 되돌린다.
## 규칙 · 피해 · 기록은 어느 프레임에서나 같다 (판정은 늘 틱의 제자리로 한다). 60 이하를 고르면 이 노드는 없다.
class_name Glide
extends Node

## 한 틱에 이보다 멀리 갔으면 걸은 것이 아니라 새로 나타난 것이다 (풀에서 다시 나온 투사체 · 마물): 잇지 않는다
const LEAP := 0.6
const LAST := 1000

var _from := {}
var _to := {}
## 지금 사이 자리에 세워 둔 것들 { 유닛: 세운 자리 }
var _shown := {}
var _shots: ObjectPool
var _jitter := 0.0


static func attach(host: Node, shots: ObjectPool) -> void:
	if FrameRate.cap(str(Profile.setting("fps"))) > FrameRate.SMOOTH:
		var glide := Glide.new()
		glide._shots = shots
		host.add_child(glide)


func _ready() -> void:
	process_physics_priority = LAST
	_jitter = Engine.physics_jitter_fix
	Engine.physics_jitter_fix = 0.0
	get_tree().physics_frame.connect(_settle)
	get_tree().process_frame.connect(_spread)


func _exit_tree() -> void:
	Engine.physics_jitter_fix = _jitter
	_settle()


## 모두가 걸은 뒤: 이번 틱의 제자리를 적는다
func _physics_process(_delta: float) -> void:
	_from = _to
	_to = {}
	for unit: Node3D in _units():
		_to[unit] = unit.global_position


func _units() -> Array[Node3D]:
	var out: Array[Node3D] = []
	out.assign(get_tree().get_nodes_in_group("players"))
	for foe: Monster in Foes.all(get_tree()):
		if Foes.in_view(foe):
			out.append(foe)
	if is_instance_valid(_shots):
		for shot: Node3D in _shots.active():
			out.append(shot)
	return out


func _settle() -> void:
	for unit: Variant in _shown:
		if is_instance_valid(unit) and _to.has(unit) and (unit as Node3D).global_position == _shown[unit]:
			(unit as Node3D).global_position = _to[unit]
	_shown.clear()


func _spread() -> void:
	_settle()
	if get_tree().paused:
		return
	var part := Engine.get_physics_interpolation_fraction()
	for unit: Variant in _to:
		if not is_instance_valid(unit) or not _from.has(unit):
			continue
		var now: Vector3 = _to[unit]
		var was: Vector3 = _from[unit]
		if now == was or (unit as Node3D).global_position != now or was.distance_squared_to(now) > LEAP * LEAP:
			continue
		var at := was.lerp(now, part)
		(unit as Node3D).global_position = at
		_shown[unit] = (unit as Node3D).global_position
