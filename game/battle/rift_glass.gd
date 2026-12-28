## 깨진 허공의 유리판 (rift_pane.gdshader 가 움직인다): 조각마다 가운데를 중심으로 도는 얇은 판. 자리와 윤곽은 rift_cracks.json (tools/art/gen_rift.py cracks)
## 꼭짓점: VERTEX = 조각 안의 자리(칸), UV = 유리판에서의 자리, UV2 = 조각의 가운데(칸, 발밑이 0), COLOR = (난수, 난수, 번호, 갈라져 나오는 때)
extends RefCounted

const PANES := "res://art/fx/rift_cracks.json"

static var _panes: ArrayMesh


## 처음 부를 때 한 번 세우고 틈마다 함께 쓴다 (긴 밤을 떠날 때 release)
static func panes() -> ArrayMesh:
	if _panes == null:
		var sheet: Dictionary = JsonIO.read(PANES)["data"]
		var board := float(sheet["board"])
		var foot := float(sheet["foot"])
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var number := 0
		for piece: Dictionary in sheet["panes"]:
			number += 1
			var at := _pair(piece["at"])
			st.set_uv2(at)
			st.set_color(Color(rng.randf(), rng.randf(), number / 255.0, float(piece["born"])))
			var rim: Array = piece["rim"]
			for i: int in rim.size():
				for q: Vector2 in [at, _pair(rim[i]), _pair(rim[(i + 1) % rim.size()])]:
					st.set_uv(Vector2(q.x / board + 0.5, 1.0 - (q.y + foot) / board))
					st.add_vertex(Vector3(q.x - at.x, q.y - at.y, 0.0))
		_panes = st.commit()
	return _panes


static func release() -> void:
	_panes = null


static func _pair(v: Array) -> Vector2:
	return Vector2(float(v[0]), float(v[1]))
