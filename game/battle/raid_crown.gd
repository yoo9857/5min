## 수호나무의 가지와 잎 끝에서 떨어져 나오는 불씨. 한 표면으로 그리며 발원점은 수관 원화의 좌표다.
extends RefCounted

const COLS := 20
const ROWS := 24
const DRIFT := 12
const BURST := 30
const TIPS := [
	Vector2(0.12, 0.31), Vector2(0.21, 0.21), Vector2(0.34, 0.19),
	Vector2(0.40, 0.11), Vector2(0.51, 0.074), Vector2(0.61, 0.10),
	Vector2(0.70, 0.18), Vector2(0.82, 0.24), Vector2(0.91, 0.40),
	Vector2(0.72, 0.37), Vector2(0.10, 0.48), Vector2(0.29, 0.30)
]


static func build(size: float, lift: float) -> ArrayMesh:
	var origin := Vector2(-0.5, 0.5 + lift)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	st.set_uv2(Vector2.ZERO)
	for row: int in ROWS + 1:
		for col: int in COLS + 1:
			var uv := Vector2(float(col) / COLS, float(row) / ROWS)
			var p := (origin + Vector2(uv.x, -uv.y)) * size
			st.set_uv(uv)
			st.add_vertex(Vector3(p.x, p.y, 0.0))
			if col < COLS and row < ROWS:
				var k := row * (COLS + 1) + col
				for index: int in [k, k + COLS + 1, k + 1, k + 1, k + COLS + 1, k + COLS + 2]:
					st.add_index(index)
	for i: int in DRIFT + BURST:
		var tip: Vector2 = TIPS[i * 7 % TIPS.size()]
		var at := (origin + Vector2(tip.x, -tip.y)) * size
		st.set_uv2(Vector2(i + 1, 1 if i >= DRIFT else 0))
		var first := (COLS + 1) * (ROWS + 1) + 4 * i
		for corner: Vector2 in [Vector2.ZERO, Vector2.DOWN, Vector2.ONE, Vector2.RIGHT]:
			st.set_uv(corner)
			st.add_vertex(Vector3(at.x, at.y, 0.0))
		for index: int in [0, 1, 2, 0, 2, 3]:
			st.add_index(first + index)
	return st.commit()
