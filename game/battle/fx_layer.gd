## 지면과 공중 효과의 좌표는 월드 기준이다. 스킬마다 장면 노드를 만들지 않고 묶음 하나를 렌더러에 올린다.
extends MultiMesh

var _instance := RID()
var _owner: Node3D


func attach(parent: Node3D, shape: Mesh, capacity: int) -> void:
	_owner = parent
	transform_format = MultiMesh.TRANSFORM_3D
	use_custom_data = true
	use_colors = true
	mesh = shape
	instance_count = capacity
	visible_instance_count = 0
	parent.tree_entered.connect(_enter)
	parent.visibility_changed.connect(_visibility)
	parent.tree_exiting.connect(_release)
	if parent.is_inside_tree():
		_enter()


func _enter() -> void:
	_instance = RenderingServer.instance_create2(get_rid(), _owner.get_world_3d().scenario)
	RenderingServer.instance_geometry_set_cast_shadows_setting(_instance, RenderingServer.SHADOW_CASTING_SETTING_OFF)
	RenderingServer.instance_set_extra_visibility_margin(_instance, 8.0)
	_visibility()


func _visibility() -> void:
	if _instance.is_valid():
		RenderingServer.instance_set_visible(_instance, _owner.is_visible_in_tree())


func _release() -> void:
	if _instance.is_valid():
		RenderingServer.free_rid(_instance)
		_instance = RID()
