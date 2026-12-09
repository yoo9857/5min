## 방어 타워. damage 가 있으면 사거리 안 가장 가까운 몬스터를 치고, slow_ratio 가 있으면 사거리 안 전부를 느리게 한다.
class_name Tower
extends Node3D

var tower_id: String = ""
var _range: float = 4.0
var _damage: float = 0.0
var _interval: float = 1.0
var _slow_ratio: float = 0.0
var _slow_sec: float = 0.0
var _cd: float = 0.0
var _beam: MeshInstance3D
var _beam_t: float = 0.0


func setup(def: Dictionary) -> void:
	tower_id = def.get("id", "")
	_range = float(def.get("range", 4.0))
	_damage = float(def.get("damage", 0.0))
	_interval = maxf(0.05, float(def.get("interval", 1.0)))
	_slow_ratio = clampf(float(def.get("slow_ratio", 0.0)), 0.0, 0.9)
	_slow_sec = float(def.get("slow_sec", 0.0))
	var color := Visuals.parse_color(def.get("color"), Color.ORANGE)
	add_child(Visuals.capsule(0.45, 1.8, color))
	var aura := Visuals.disc(_range, Color(color, 0.12))
	aura.position.y = 0.03
	add_child(aura)
	_beam = Visuals.sphere(0.25, color.lightened(0.4))
	_beam.visible = false
	add_child(_beam)


func _physics_process(delta: float) -> void:
	_beam_t -= delta
	_beam.visible = _beam_t > 0.0
	_cd -= delta
	if _cd > 0.0:
		return
	_cd = _interval
	var in_range := _monsters_in_range()
	if in_range.is_empty():
		return
	if _slow_ratio > 0.0:
		for m: Monster in in_range:
			m.apply_slow(_slow_ratio, _slow_sec)
	if _damage > 0.0:
		var target := in_range[0]
		target.take_damage(_damage, self)
		_beam.global_position = target.global_position + Vector3.UP * 0.5
		_beam_t = 0.12


func _monsters_in_range() -> Array[Monster]:
	var out: Array[Monster] = []
	var r2 := _range * _range
	for node: Node in get_tree().get_nodes_in_group("monsters"):
		var m := node as Monster
		if m != null and global_position.distance_squared_to(m.global_position) <= r2:
			out.append(m)
	out.sort_custom(func(a: Monster, b: Monster) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position))
	return out
