## 귀환 마법진: 맵 중앙의 방어 대상
class_name MagicCircle
extends Node3D

const COLOR_SAFE := Color(0.35, 0.9, 1.0)
const COLOR_DANGER := Color(1.0, 0.25, 0.25)

var max_hp: float = 1000.0
var hp: float = 1000.0
var hit_radius: float = 1.6
var danger_ratio: float = 0.3
var _destroyed := false
var _mesh: MeshInstance3D
var _pulse_t := 0.0


func setup(p_max_hp: float, p_hit_radius: float, p_danger_ratio: float) -> void:
	max_hp = maxf(1.0, p_max_hp)
	hp = max_hp
	hit_radius = maxf(0.1, p_hit_radius)
	danger_ratio = clampf(p_danger_ratio, 0.0, 1.0)
	add_to_group("circle")
	_mesh = Visuals.disc(hit_radius, COLOR_SAFE)
	add_child(_mesh)
	Events.circle_hp_changed.emit(hp, max_hp)


func is_targetable() -> bool:
	return not _destroyed


func take_damage(amount: float, _source: Node = null) -> void:
	if _destroyed or amount <= 0.0 or is_nan(amount):
		return
	hp = maxf(0.0, hp - amount)
	Events.circle_hp_changed.emit(hp, max_hp)
	if hp <= 0.0:
		_destroyed = true
		Events.circle_destroyed.emit()


func heal(amount: float) -> void:
	if _destroyed or amount <= 0.0:
		return
	hp = minf(max_hp, hp + amount)
	Events.circle_hp_changed.emit(hp, max_hp)


func _process(delta: float) -> void:
	var ratio := hp / max_hp
	var color := COLOR_SAFE.lerp(COLOR_DANGER, 1.0 - ratio)
	if ratio <= danger_ratio:   # 위험 경고: 깜빡임
		_pulse_t += delta * 8.0
		color = color.lerp(Color.WHITE, (sin(_pulse_t) + 1.0) * 0.25)
	Visuals.set_color(_mesh, color)
