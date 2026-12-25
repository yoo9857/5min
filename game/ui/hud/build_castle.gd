## 가로 화면의 설치 판 받침 양끝에 세우는 망루 (tools/art/bake_turret.py 가 성벽 원화에서 오린 그림). 가운데 벽은 세로와 같은 금속 받침(build_rail.gd).
## 판이 화면 가운데에 떠 있는 검은 띠로 보이지 않게, 양끝을 건물로 맺는다. 오른쪽 망루는 왼쪽을 뒤집은 것.
extends RefCounted

const TURRET := preload("res://art/ui/battle/turret.png")
## 그림 1px 이 받침 안에서 차지하는 길이
const GROW := 0.615
## 판 양쪽으로 나오는 폭 · 화면 아래로 묻는 길이 (받침 안의 좌표)
const SHOULDER := 96.0
const FOOT := 6.0
## 망루가 안쪽 벽에 드리우는 그늘
const SHADE := Color(0.02, 0.015, 0.05, 0.5)
const SHADE_FROM := 84.0
const SHADE_UPTO := 142.0
const SHADE_TOP := 56.0


static func paint(rail: Control, tint: Color) -> void:
	var clear := Color(SHADE, 0.0)
	var px := TURRET.get_size() * GROW
	for side: float in [1.0, -1.0]:
		var edge := 0.0 if side > 0.0 else rail.size.x
		var from := edge + side * SHADE_FROM
		var upto := edge + side * SHADE_UPTO
		rail.draw_polygon([Vector2(from, SHADE_TOP), Vector2(upto, SHADE_TOP), Vector2(upto, rail.size.y), Vector2(from, rail.size.y)], [SHADE, clear, clear, SHADE])
		rail.draw_set_transform(Vector2(edge, 0.0), 0.0, Vector2(side, 1.0))
		rail.draw_texture_rect(TURRET, Rect2(Vector2(0.0, rail.size.y + FOOT - px.y), px), false, tint)
	rail.draw_set_transform(Vector2.ZERO)
