## 타워 설치 자리 표시. 용사가 가까이 오면 밝아진다.
class_name TowerSite
extends Node3D

const COLOR_IDLE := Color(0.95, 0.85, 0.4, 0.35)
const COLOR_READY := Color(1.0, 0.95, 0.5, 0.9)

var _mesh: MeshInstance3D


func setup(radius: float) -> void:
	_mesh = Visuals.disc(radius * 0.6, COLOR_IDLE)
	_mesh.position.y = 0.02
	add_child(_mesh)


func set_highlight(on: bool) -> void:
	Visuals.set_color(_mesh, COLOR_READY if on else COLOR_IDLE)


func hide_marker() -> void:
	_mesh.visible = false


func is_marker_visible() -> bool:
	return _mesh.visible
