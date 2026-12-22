## 주문 한 조각은 여러 높이의 수평 단면을 쌓은 메시다. 뒤쪽과 앞쪽 조각만 서로 다른 순서로 그린다.
extends RefCounted

const LAYER := preload("res://game/battle/fx_layer.gd")
const SURFACE := preload("res://game/battle/spell_stack.gdshader")
const SLICES := 32
const MAX_COLUMNS := 12
const COUNTS := [6, 9, 7, 11, 8, 12, 11, 6, 4, 5, 6, 7, 8, 6, 9, 5, 8]
var back: MultiMesh
var front: MultiMesh
var _rear := 0
var _near := 0


func setup(root: Node3D, max_casts: int) -> void:
	var vertices := PackedVector3Array()
	var coords := PackedVector2Array()
	var indices := PackedInt32Array()
	for i: int in SLICES:
		var h := float(i) / (SLICES - 1)
		for p: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			vertices.append(Vector3(p.x, h, p.y))
			coords.append(p)
		for j: int in [0,1,2,0,2,3]:
			indices.append(i * 4 + j)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_TEX_UV] = coords
	data[Mesh.ARRAY_INDEX] = indices
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	back = _layer(root, shape, max_casts, -1)
	front = _layer(root, shape.duplicate() as ArrayMesh, max_casts, 28)


func _layer(root: Node3D, mesh: ArrayMesh, max_casts: int, priority: int) -> MultiMesh:
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.render_priority = priority
	mesh.surface_set_material(0,material)
	var batch := LAYER.new()
	batch.attach(root, mesh, max_casts * MAX_COLUMNS)
	return batch


func begin() -> void:
	_rear = 0
	_near = 0


func draw(mode: int, at: Vector3, radius: float, t: float, seed: float, tint: Color, direction: float) -> void:
	if t >= 0.91:
		return
	var count: int = COUNTS[mode]
	var phase := seed * 1.38
	var sweep := smoothstep(0.0, 0.62, t)
	match mode:
		0, 15:
			phase = direction - 0.66 + 5.6 * (1.0 - pow(1.0-t, 2.7))
		4, 5:
			phase = -PI / 2.0
		8, 9, 10, 11, 12:
			phase += 1.62 * sweep
		16:
			phase -= 3.9 * sweep
	for j: int in count:
		var u := fposmod(seed*2.7 + j*0.618034, 1.0)
		var angle := phase + TAU*j/count
		var outward := Vector3(cos(angle),0,sin(angle))
		var close := outward.z > 0.12
		var batch := front if close else back
		var idx := _near if close else _rear
		var h := 0.74 + u * 0.53
		if close:
			_near += 1
			h *= 0.70
		else:
			_rear += 1
		var base := Basis(outward,Vector3.UP,outward.cross(Vector3.UP))
		batch.set_instance_transform(idx,Transform3D(base.scaled_local(Vector3(radius, h, 1.0)), at))
		batch.set_instance_color(idx,tint)
		batch.set_instance_custom_data(idx, Color(mode,t,u,float(j%2)))


func submit() -> void:
	back.visible_instance_count = _rear
	front.visible_instance_count = _near
