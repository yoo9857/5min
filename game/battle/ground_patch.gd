## 지면을 따라 깔리는 빛의 판 (관문의 반사광 · 틈의 금 · 시계판). 실제 길과 같은 높이 격자를 써서 비탈에서도 떠 보이거나 묻히지 않는다.
extends RefCounted

const LIFT := 0.018


## 가운데가 at 인 네모 판. UV = 가운데에서 잰 자리 / 폭
static func square(layout: MapLayout, at: Vector2, width: float, mat: ShaderMaterial, lift := -LIFT) -> MeshInstance3D:
	var steps := ceili(width / MapLayout.HEIGHT_CELL) * 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: int in steps + 1:
		for x: int in steps + 1:
			var offset := (Vector2(x, z) - Vector2.ONE * steps * 0.5) * MapLayout.HEIGHT_CELL
			var p := at + offset
			st.set_uv(offset / width)
			st.add_vertex(Vector3(p.x, layout.ground_height_at(p) + lift, p.y))
			if x < steps and z < steps:
				_cell(st, z * (steps + 1) + x, steps + 1)
	return _lay(st, mat)


## 가운데(원점) 둘레의 고리 띠. UV.x = 위에서 시계 방향으로 한 바퀴, UV.y = 안 → 밖
static func ring(layout: MapLayout, radius: Vector2, width: float, slices: int, mat: ShaderMaterial, lift := LIFT) -> MeshInstance3D:
	var rows := ceili(width / MapLayout.HEIGHT_CELL) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in slices + 1:
		var turn := float(i) / slices
		var out := Vector2.from_angle(turn * TAU - PI * 0.5)
		for k: int in rows:
			var share := float(k) / (rows - 1)
			var p := out * (radius + Vector2.ONE * (share - 0.5) * width)
			st.set_uv(Vector2(turn, share))
			st.add_vertex(Vector3(p.x, layout.height_at(p) + lift, p.y))
			if i < slices and k < rows - 1:
				_cell(st, i * rows + k, rows)
	return _lay(st, mat)


static func _cell(st: SurfaceTool, k: int, row: int) -> void:
	for index: int in [k, k + 1, k + row, k + 1, k + row + 1, k + row]:
		st.add_index(index)


static func _lay(st: SurfaceTool, mat: ShaderMaterial) -> MeshInstance3D:
	var patch := MeshInstance3D.new()
	patch.mesh = st.commit()
	patch.material_override = mat
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return patch
