## 흩날리는 꽃가루·불빛·나뭇잎·비·눈·전쟁터의 재와 불티(cinder)·재가 섞인 눈(ashfall). 바람은 월드 좌표로 흐르며 카메라 주위의 작은 영역만 재활용한다.
extends MultiMeshInstance3D

const FX := preload("res://game/battle/field_air.gdshader")
const MODES: Array[String] = ["pollen", "wisp", "leaf", "ember", "rain", "snow", "cinder", "ashfall"]


func setup(layout: MapLayout) -> void:
	var mode := maxi(0, MODES.find(str(layout.lighting.get("motes", "pollen"))))
	var mat := ShaderMaterial.new()
	mat.shader = FX
	mat.set_shader_parameter("kind", mode)
	mat.set_shader_parameter("paint", layout.tone("spark", Color("fff1ba")))
	var quad := QuadMesh.new()
	quad.material = mat
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.mesh = quad
	data.instance_count = [94, 124, 76, 108, 440, 385, 210, 385][mode]
	data.custom_aabb = AABB(Vector3(-96, -4, -108), Vector3(192, 22, 216))
	for i: int in data.instance_count:
		data.set_instance_transform(i, Transform3D.IDENTITY)
	multimesh = data
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
