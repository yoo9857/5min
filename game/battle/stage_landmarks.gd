## 이야기 전장. 한 맵의 모든 입체 장식은 한 표면으로, 발밑 그림자는 지면을 따르는 별도 표면으로 굽는다.
## 로컬 +Z가 전면. 맨 앞 좌표가 주역이고 나머지는 같은 지역의 작은 장식으로 쓴다.
extends Node3D

const FINISH := preload("res://game/battle/stage_landmarks.gdshader")
const ART := preload("res://game/battle/field_art.gd")
const BARK := Color("683f2c")
const WOOD := Color("b8753e")
const HIDE := Color("ffe09e")
const IRON := Color("35334a")
const GOLD := Color("ffb841")
const ROCK := Color("736883")
const STONE := Color("b8ad97")
const MOSS := Color("88aa3b")
const RED := Color("c53332")
const JADE := Color("4effd6")

var _body := SurfaceTool.new()
var _shade := SurfaceTool.new()
var _frame := Transform3D.IDENTITY


func build(layout: MapLayout) -> void:
	var spots := MapLayout.points(layout.terrain.get("landmarks", []))
	var snow := layout.snowbound()
	var prefix := "pass_" if snow else "forest_"
	var stage := layout.map_id.trim_prefix(prefix).to_int() if layout.map_id.begins_with(prefix) else 0
	if layout.terrain.has("landmark_art"):
		_relics(layout, spots, layout.terrain["landmark_art"])
		return
	if spots.is_empty() or stage < 1 or stage > 10:
		return
	_body.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_solids := false
	for i: int in spots.size():
		var p := spots[i]
		var factor := 1.0 if i == 0 else (0.73 if i % 2 else 0.61)
		## 중앙 수호석과 같은 모양의 옛 수정 대신 첫 길에는 등불, 골렘 옆에는 옛 기둥을 둔다.
		var kind := 5 if stage == 1 else stage
		if i > 0:
			match stage:
				3: kind = 4
				5: factor = 0.93
				6: kind = 5 if i == 1 else 3
				10: kind = 9
		if snow:
			kind = ART.PASS_ART[stage - 1][i % 2]
			if stage == 7:
				kind = ART.REFUGE if i < 2 else ART.SIGN
				factor = 0.92 if i < 2 else 0.64
			elif i >= 2:
				kind = ART.WALL if stage == 10 else ART.SIGN
		var scale_factor := factor * lerpf(0.78, 1.0, _clearance(layout, p, factor))
		var sprite := ART.create(layout, kind, p, scale_factor, i % 2 == 1)
		if sprite != null:
			_shadow(layout, p, float(ART.WIDTHS[kind]) * scale_factor * 0.39, kind, i % 2 == 1)
			add_child(sprite)
			continue
		has_solids = true
		var yaw := clampf(-p.x * 0.045, -0.32, 0.32) + 0.12 * sin(i * 3.8 + stage)
		var axes := Basis(Vector3.UP, yaw).scaled(Vector3(1, _clearance(layout, p, factor), 1) * factor)
		_frame = Transform3D(axes, Vector3(p.x, layout.ground_height_at(p) - 0.06, p.y))
		_shadow(layout, p, factor, kind, false)
		match stage:
			1: _lantern(true)
			2: _marsh()
			3: _drum(i == 0)
			4: _lookout(i == 0)
			5: _lantern(i == 0)
			6: _camp(i == 0)
			7: _cavern()
			8: _elder()
			9: _ruins(i == 0)
			10: _altar(i == 0)
	if has_solids:
		var finish := ShaderMaterial.new()
		finish.shader = FINISH
		_attach(_body, finish)
	else:
		_body.clear()
	_lay_shade()


## 맵이 그림을 직접 고른 전장 (무한 모드): 자리마다 field_art.gd 의 번호 하나
func _relics(layout: MapLayout, spots: PackedVector2Array, kinds: Array) -> void:
	_shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in mini(spots.size(), kinds.size()):
		var kind := int(kinds[i])
		var factor := lerpf(0.72, 0.92, _clearance(layout, spots[i], 0.9))
		var sprite := ART.create(layout, kind, spots[i], factor, i % 2 == 1)
		if sprite != null:
			_shadow(layout, spots[i], float(ART.WIDTHS[kind]) * factor * 0.39, kind, i % 2 == 1)
			add_child(sprite)
	_lay_shade()


func _lay_shade() -> void:
	var shadow := ShaderMaterial.new()
	shadow.shader = preload("res://game/battle/landmark_light.gdshader")
	shadow.render_priority = -10
	_attach(_shade, shadow)


func _attach(surface: SurfaceTool, mat: Material) -> void:
	var part := MeshInstance3D.new()
	surface.index()
	part.mesh = surface.commit()
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	surface.clear()


## 높은 장식이 카메라에서 보았을 때 바로 뒤의 길과 겹치는 경우에만 높이를 줄인다.
func _clearance(layout: MapLayout, p: Vector2, factor: float) -> float:
	var probe := p + Vector2.UP * (2.55 * factor)
	var gap := INF
	for path: PackedVector2Array in layout.road_polylines():
		for j: int in path.size() - 1:
			gap = minf(gap, probe.distance_to(Geometry2D.get_closest_point_to_segment(probe, path[j], path[j + 1])))
	return lerpf(0.72, 1.0, smoothstep(0.25, layout.road_width * 0.8, gap))


func _shadow(layout: MapLayout, p: Vector2, factor: float, kind: int, flip: bool) -> void:
	var phase := p.x * 0.78 + p.y * 0.44
	for x: int in 5:
		for z: int in 5:
			for d: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var uv := (Vector2(x, z) + d) / 5.0
				var pos := p + (uv - Vector2.ONE * 0.5) * Vector2(5.5, 4.0) * factor
				_shade.set_uv(uv)
				_shade.set_uv2(Vector2(-kind if flip else kind, phase))
				_shade.add_vertex(Vector3(pos.x, layout.ground_height_at(pos) + 0.028, pos.y))


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color, glow := 0.0, sway := 0.0) -> void:
	_body.set_color(tint.srgb_to_linear())
	_body.set_uv(Vector2(glow, 0.0))
	_body.add_vertex(_frame * a)
	_body.add_vertex(_frame * b)
	_body.set_uv(Vector2(glow, sway))
	_body.add_vertex(_frame * c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, glow := 0.0) -> void:
	_tri(a, b, c, tint, glow)
	_tri(a, c, d, tint, glow)


## 양 끝의 반지름이 다른 다각 기둥. 위쪽 반지름이 0이면 꼭짓점 하나로 모인다.
func _rod(a: Vector3, b: Vector3, r: float, end_r: float, tint: Color, sides := 8, glow := 0.0, sway := 0.0) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.z) > 0.94 else Vector3.BACK).normalized()
	var v := u.cross(axis)
	var last := u
	for i: int in sides:
		var theta := TAU * (i + 1) / sides
		var next := u * cos(theta) + v * sin(theta)
		var base := a + last * r
		var rim := a + next * r
		var side := tint.darkened(0.045 if i % 2 else 0.0)
		if end_r == 0.0:
			_tri(base, rim, b, side, glow, sway)
		else:
			_quad(base, rim, b + next * end_r, b + last * end_r, side, glow)
			_tri(b, b + last * end_r, b + next * end_r, tint.lightened(0.1), glow)
		_tri(a, base, rim, tint.darkened(0.25), glow)
		last = next


func _tier(y: float, h: float, r: float, end_r: float, tint: Color, glow := 0.0) -> void:
	_rod(Vector3.UP * y, Vector3.UP * (y + h), r, end_r, tint, 8, glow)


func _box(center: Vector3, span: Vector3, tint: Color, turn := 0.0, glow := 0.0) -> void:
	var x := Vector3.RIGHT.rotated(Vector3.UP, turn) * span.x * 0.5
	var z := Vector3.BACK.rotated(Vector3.UP, turn) * span.z * 0.5
	var y := Vector3.UP * span.y * 0.5
	for s: float in [-1.0, 1.0]:
		var p := center + x * s
		_quad(p - y - z, p - y + z, p + y + z, p + y - z, tint, glow)
		p = center + y * s
		_quad(p - x - z, p + x - z, p + x + z, p - x + z, tint.lightened(0.09), glow)
		p = center + z * s
		_quad(p - x - y, p + x - y, p + x + y, p - x + y, tint, glow)


func _crystal(foot: Vector3, peak: Vector3, r: float, tint: Color) -> void:
	var mid := foot.lerp(peak, 0.7)
	_rod(foot, mid, r * 0.55, r, tint, 6, 0.35)
	_rod(mid, peak, r, 0.0, tint.lightened(0.28), 6, 0.64)


func _guardian() -> void:
	_tier(-0.18, 0.56, 1.24, 1.06, ROCK)
	_tier(0.37, 0.24, 1.06, 0.96, STONE)
	_tier(0.6, 0.17, 0.88, 0.91, GOLD)
	_tier(0.76, 0.29, 0.9, 0.68, IRON)
	_tier(1.045, 0.06, 0.68, 0.64, JADE, 0.8)
	for i: int in 4:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, i * PI * 0.5 + 0.46)
		_rod(arm * 0.9 + Vector3.UP * 0.36, arm * 0.99 + Vector3.UP * 1.46, 0.29, 0.17, STONE, 5)
		_rod(arm * 0.99 + Vector3.UP * 1.45, arm * 0.83 + Vector3.UP * 1.85, 0.18, 0.0, GOLD, 5)
	_rod(Vector3.UP * 1.77, Vector3.UP * 1.14, 0.58, 0.0, Color("159fbd"), 6, 0.5)
	_crystal(Vector3.UP * 1.52, Vector3.UP * 3.4, 0.63, JADE)


func _marsh() -> void:
	_mushroom(Vector3(0.0, 0.0, -0.2), 1.0, Color("df3c5a"))
	_mushroom(Vector3(-0.77, 0, 0.6), 0.51, Color("f68338"))
	_mushroom(Vector3(0.62, 0, 0.75), 0.34, Color("c34370"))


func _mushroom(p: Vector3, k: float, tint: Color) -> void:
	var neck := p + Vector3(0.17, 1.83, 0) * k
	_rod(p - Vector3.UP * 0.16, neck, 0.42 * k, 0.21 * k, Color("ffddac"))
	_rod(neck - Vector3.UP * 0.54 * k, neck, 0.44 * k, 0.18 * k, HIDE)
	_rod(neck - Vector3.UP * 0.26 * k, neck, 0.28 * k, 1.14 * k, Color("feba81"), 14)
	_rod(neck, neck + Vector3.UP * 0.63 * k, 1.16 * k, 0.75 * k, tint, 14)
	_rod(neck + Vector3.UP * 0.62 * k, neck + Vector3.UP * 0.89 * k, 0.76 * k, 0.29 * k, tint.lightened(0.16), 14)
	for i: int in 7:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 7.0 + 0.21)
		var c := neck + (dir * 0.9 + Vector3.UP * 0.38) * k
		var n := (dir + Vector3.UP * 0.65) * k
		var r := k * (0.13 if i % 2 else 0.19)
		_rod(c - n * 0.05, c + n * 0.025, r, r * 0.91, Color("fff7cd"), 7, 0.12)


func _pennant(p: Vector3, h: float) -> void:
	var tip := p + Vector3.UP * h
	_rod(p, tip, 0.12, 0.084, BARK)
	_rod(tip, tip + Vector3.UP * 0.36, 0.19, 0.0, GOLD)
	var a := tip - Vector3.UP * 0.14
	var b := a - Vector3.UP * 1.04
	_tri(a, b, a + Vector3(1.64, -0.26, 0), RED, 0.0, -0.24)
	_tri(a + Vector3(0.25, -0.16, 0.055), b + Vector3(0.25, 0.26, 0.055), a + Vector3(0.85, -0.35, 0.055), HIDE, 0.0, -0.1)


func _drum(main: bool) -> void:
	if main:
		_pennant(Vector3(-0.73, -0.12, -0.55), 3.35)
	_tier(-0.1, 0.43, 0.77, 0.65, BARK)
	_tier(0.3, 1.07, 0.86, 0.91, Color("972b24"))
	for y: float in [0.3, 1.33]:
		_tier(y, 0.16, 0.97, 0.98, IRON)
	_tier(1.47, 0.07, 0.91, 0.88, HIDE)
	for i: int in 12:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12.0) * 0.94
		var b := a.rotated(Vector3.UP, TAU / 12.0)
		_rod(a + Vector3.UP * (0.43 if i % 2 else 1.36), b + Vector3.UP * (1.36 if i % 2 else 0.43), 0.047, 0.047, GOLD, 5)
	for s: float in [-1.0, 1.0]:
		var head := Vector3(0.56 * s, 1.7, -0.46)
		_rod(Vector3(-0.52 * s, 1.57, 0.69), head, 0.054, 0.08, BARK)
		_rod(head, head + Vector3.UP * 0.16, 0.16, 0.12, RED)


func _lookout(main: bool) -> void:
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.69, 0.69]:
			var foot := Vector3(0.73 * s, -0.22, z)
			_rod(foot, Vector3(0.59 * s, 2.75 - 0.38 * s - z * 0.62, z), 0.19, 0.12, BARK)
			_rod(foot, foot + Vector3.UP * 0.65, 0.32, 0.28, STONE)
		_rod(Vector3(0.77 * s, 0.31, 0.82), Vector3(-0.68 * s, 1.79, 0.82), 0.093, 0.093, WOOD)
		_box(Vector3(0, 1.76, 0.7 * s), Vector3(2.08, 0.21, 0.22), BARK)
	for i: int in 5:
		_box(Vector3(i * 0.39 - 0.8, 1.92, -0.13 if i == 3 else 0.0), Vector3(0.37, 0.15, 1.21 if i == 3 else 2.0), WOOD, sin(i) * 0.042)
	_rod(Vector3(-0.74, 2.95, -0.66), Vector3(0.94, 2.48, -0.66), 0.11, 0.1, WOOD)
	if main:
		_pennant(Vector3(-0.63, 1.94, -0.71), 1.76)
	_box(Vector3(0.55, 0.1, 1.02), Vector3(1.28, 0.17, 0.31), WOOD, 0.29)


func _lantern(main: bool) -> void:
	_tier(-0.24, 0.66, 0.56, 0.39, ROCK)
	_tier(0.4, 0.12, 0.44, 0.42, GOLD)
	_tier(0.51, 2.47, 0.21, 0.17, BARK)
	_box(Vector3(0.42, 2.84, 0.0), Vector3(1.85, 0.17, 0.22), WOOD)
	_rod(Vector3(0.02, 2.22, 0), Vector3(0.57, 2.88, 0), 0.084, 0.084, BARK)
	var c := Vector3(0.91, 2.05, 0)
	_rod(c, c + Vector3.UP * 0.79, 0.042, 0.042, IRON)
	_rod(c - Vector3.UP * 0.36, c + Vector3.UP * 0.28, 0.3, 0.36, Color("ff941f"), 6, 1.25)
	for s: float in [-1.0, 1.0]:
		_rod(c + Vector3.UP * s * 0.3, c + Vector3.UP * s * 0.51, 0.46, 0.13, IRON, 6)
	if main:
		for s: float in [-1.0, 1.0]:
			var p := Vector3(-0.32, 1.52 + 0.25 * s, 0.25)
			_box(p, Vector3(1.46, 0.34, 0.12), WOOD if s > 0 else BARK)
			var end := p + Vector3.RIGHT * s * 0.72
			_tri(end + Vector3.UP * 0.29, end - Vector3.UP * 0.29, end + Vector3.RIGHT * s * 0.33, GOLD)


func _camp(main: bool) -> void:
	var peak := Vector3(-0.17, 2.03 if main else 1.7, 0.35)
	var ridge := peak + Vector3(0.13, -0.25, -1.32)
	var opening := peak + Vector3(0, -0.46, 0.11)
	var cloth := Color("9b3024") if main else Color("996338")
	_rod(peak + Vector3.BACK * 0.22, ridge, 0.095, 0.09, BARK)
	for s: float in [-1.0, 1.0]:
		var front := Vector3(-0.17 + 1.08 * s, -0.16, 0.63)
		var rear := Vector3(-0.04 + s * 1.01, -0.16, -1.13)
		var flap := Vector3(-0.17 + 0.46 * s, -0.16, 0.71)
		var a := front.lerp(peak, 0.67)
		var b := rear.lerp(ridge, 0.67)
		_quad(front, rear, b, a, cloth)
		_quad(a, b, b.lerp(ridge, 0.29), a.lerp(peak, 0.29), Color("d89b52"))
		_quad(a.lerp(peak, 0.29), b.lerp(ridge, 0.29), ridge, peak, cloth.lightened(0.06))
		_quad(front, flap, opening, peak, cloth.lightened(0.13))
		_tri(flap, Vector3(-0.17, -0.16, 0.71), opening, Color("211822"))
		_rod(front, front.lerp(peak, 1.14), 0.083, 0.064, BARK, 6)
		_rod(flap, opening, 0.064, 0.046, Color("eac181"), 5)
	_rod(peak, peak + Vector3.BACK * 0.14, 0.16, 0.16, Color("d39c53"))
	if not main:
		for x: float in [-0.87, -0.23]:
			var foot := Vector3(x, -0.09, 1.01)
			_rod(foot, foot + Vector3.UP * 0.78, 0.32, 0.3, WOOD)
			for h: float in [0.19, 0.62]:
				_rod(foot + Vector3.UP * h, foot + Vector3.UP * (h + 0.09), 0.33, 0.33, IRON)
	else:
		var pit := Vector3(0.6, 0.11, 0.96)
		for i: int in 8:
			var rim := pit + Vector3.RIGHT.rotated(Vector3.UP, i * PI * 0.25) * 0.41
			_rod(rim - Vector3.UP * 0.21, rim + Vector3.UP * 0.16, 0.19, 0.13, Color("584038"), 5)
		for i: int in 5:
			var ember := pit + Vector3.RIGHT.rotated(Vector3.UP, i * 1.26) * 0.19
			_rod(ember, ember + Vector3.UP * (0.58 + 0.23 * cos(i * 1.9)), 0.19, 0.0, Color("ff5e14"), 6, 1.25, 0.14)
		_rod(pit, pit + Vector3.UP * 1.04, 0.27, 0.0, Color("ffba2b"), 6, 1.46, 0.12)


## 가장자리와 윗면이 고르지 않은 바위. 반지름 비율을 바꿔 이끼 덩어리와 돌조각에도 쓴다.
func _crag(p: Vector3, extent: Vector3, tint: Color) -> void:
	var seed_angle := p.x * 4.6 + p.z * 2.3
	var base := p - Vector3.UP * extent.y
	var peak := p + Vector3(0.12, 1, -0.15) * extent
	var prev := Vector3.ZERO
	var lip := Vector3.ZERO
	for i: int in 8:
		var t := seed_angle + TAU * (i % 7) / 7.0
		var rim := Vector3(cos(t), 0, sin(t)) * (0.94 + 0.09 * sin(t * 3.0))
		var point := p + (rim + Vector3.UP * (0.19 * cos(t * 4.0) - 0.26)) * extent
		var top := p + (rim * 0.72 + Vector3.UP * (0.54 + 0.17 * sin(t * 2.0))) * extent
		if i > 0:
			_tri(base, prev, point, tint.darkened(0.43))
			_quad(prev, point, top, lip, tint.darkened(0.22 + 0.11 * sin(t * 5.0)))
			_tri(lip, top, peak, tint)
		prev = point
		lip = top


func _cavern() -> void:
	var slate := Color("405479")
	_crag(Vector3(0, 0.76, -0.43), Vector3(1.48, 1.75, 0.95), slate)
	_quad(Vector3(-0.87, 0, 1.06), Vector3(0.87, 0, 1.06), Vector3(0.69, 1.74, 0.32), Vector3(-0.69, 1.74, 0.32), Color("0e0c23"))
	for s: float in [-1.0, 1.0]:
		_crag(Vector3(s * 1.04, 0.51, 0.48), Vector3(0.52, 1.19, 0.71), slate)
		_crag(Vector3(s * 0.74, 1.45, 0.33), Vector3(0.64, 0.58, 0.53), Color("566281"))
		var eye := Vector3(s * 0.17, 0.89, 0.72)
		_rod(eye, eye + Vector3(0.12 * s, 0.06, 0), 0.046, 0.058, Color("ff493c"), 5, 0.86)
	_crag(Vector3(0, 1.95, 0.22), Vector3(0.65, 0.48, 0.53), slate)
	_crystal(Vector3(0, 1.56, -0.31), Vector3(-0.26, 3.64, -0.43), 0.45, Color("7645dd"))
	_crystal(Vector3(0.15, 1.06, -0.13), Vector3(1.12, 2.73, -0.28), 0.35, Color("9158e4"))
	_crystal(Vector3(-0.93, 0, 0.79), Vector3(-1.49, 1.74, 0.74), 0.27, Color("345de9"))
	_crystal(Vector3(0.89, 0.09, 0.91), Vector3(1.15, 1.29, 1.03), 0.26, Color("5996e6"))


func _elder() -> void:
	var bark := Color("523328")
	var knot := Color("885435")
	var fork := Vector3(-0.12, 1.87, -0.12)
	_rod(Vector3.DOWN * 0.23, fork, 1.01, 0.68, bark, 10)
	_rod(fork - Vector3.UP * 0.38, Vector3(0.33, 3.47, -0.55), 0.72, 0.36, knot)
	for i: int in 8:
		var radial := Vector3.BACK.rotated(Vector3.UP, (i + 0.5) * PI * 0.25)
		var knee := radial * 0.88 + Vector3.UP * (0.44 + sin(i * 2.1) * 0.13)
		var toe := radial.rotated(Vector3.UP, 0.29) * (1.42 + 0.16 * cos(i))
		var tint := bark.lerp(knot, 0.52 + 0.33 * sin(i * 4.0))
		_rod(fork + radial * 0.52, knee, 0.13, 0.31, tint, 6)
		_rod(knee, toe - Vector3.UP * 0.14, 0.3, 0.092, tint, 6)
		if i % 2 == 0:
			_crag(knee + Vector3.UP * 0.21, Vector3(0.32, 0.18, 0.29), Color("43834e"))
	for s: float in [-1.0, 1.0]:
		var elbow := Vector3(s * 1.16, 2.06 + s * 0.21, -0.03)
		_rod(fork - Vector3.UP * 0.38, elbow, 0.44, 0.25, bark)
		_rod(elbow, elbow + Vector3(s * 0.21, 0.98, -0.18), 0.26, 0.12, knot)
		var eye := Vector3(-0.08 + 0.32 * s, 1.53, 0.69)
		_crag(eye, Vector3(0.26, 0.23, 0.16), Color("201722"))
		_rod(eye + Vector3.BACK * 0.17, eye + Vector3(0.07 * s, 0.16, 0.17), 0.096, 0.072, Color("ffb22c"), 6, 0.8)
		_rod(eye + Vector3(0.36 * s, 0.18, -0.04), eye + Vector3(-0.15 * s, 0.32, 0.064), 0.078, 0.14, knot)
		var stem := elbow + Vector3(s * 0.27, 0.88, 0.31)
		var fruit := stem + Vector3(0.04, -1.24 + s * 0.25, 0.13)
		_rod(stem, fruit, 0.048, 0.032, Color("254c2f"), 5)
		_rod(fruit, fruit + Vector3.DOWN * 0.29, 0.11, 0.04, GOLD, 6, 0.62)
	_rod(Vector3(-0.09, 1.89, 0.65), Vector3(-0.05, 1.18, 1.02), 0.11, 0.18, knot, 6)
	_crown(Vector3(-1.07, 2.79, -0.28), 0.86, Color("338753"))
	_crown(Vector3(1.06, 2.97, -0.16), 0.79, Color("4a995a"))
	_crown(Vector3(0.37, 3.49, -0.59), 1.04, Color("56aa62"))
	_crown(Vector3(-0.54, 3.4, -0.14), 0.81, Color("63b174"))


func _crown(center: Vector3, r: float, tint: Color) -> void:
	_crag(center, Vector3(1, 0.69, 0.92) * r, tint.darkened(0.28))
	for i: int in 13:
		var t := 2.4 * i + center.x
		var dir := Vector3(cos(t), 0, sin(t))
		var h := i / 13.0
		var clump := center + (dir * (0.91 - 0.69 * h) + Vector3.UP * (0.93 * h - 0.22)) * r
		var leaves := tint.lerp(Color("a7d377"), h * 0.36).darkened(0.23 * (1.0 - h))
		_crag(clump, Vector3(0.45, 0.28, 0.43) * r, leaves)
		for side: float in [-1.0, 1.0]:
			var lateral := dir.cross(Vector3.UP) * r
			var tip := clump + ((dir + Vector3.DOWN * 0.46) * r + lateral * (side * 0.37)) * 0.57
			var vein := clump + (dir + Vector3.UP * 0.53) * (r * 0.33)
			_quad(clump, vein, tip, clump + lateral * (0.31 * side), leaves.darkened(0.09 if side < 0 else 0.0))


func _ruins(main: bool) -> void:
	var granite := Color("788179")
	var slate := Color("3d4753")
	var bronze := Color("b38b4e")
	var lichen := Color("607944")
	if main:
		var foot := Vector3(-0.43, -0.21, -0.36)
		var end := foot + Vector3(-0.43, 2.9, -0.16)
		var axis := (end - foot).normalized()
		_box(foot + Vector3.UP * 0.23, Vector3(1.44, 0.57, 1.33), slate, 0.08)
		_rod(foot + axis * 0.44, end, 0.61, 0.5, granite, 10)
		for fraction: float in [0.24, 0.73]:
			var collar := foot.lerp(end, fraction)
			_rod(collar, collar + axis * 0.21, 0.68, 0.62, slate, 10)
			_rod(collar + axis * 0.13, collar + axis * 0.19, 0.67, 0.65, bronze, 10)
		for i: int in 6:
			var dir := Vector3.RIGHT.rotated(Vector3.UP, i * PI / 3.0)
			var chip := end + dir * 0.26
			_crag(chip + axis * 0.035, Vector3(0.29, 0.39 - dir.x * 0.23, 0.28), granite)
		for i: int in 7:
			var t := i * 0.54
			var strand := foot.lerp(end, 0.97 - t * 0.15) + Vector3(cos(t), 0, sin(t)) * 0.55
			_crag(strand, Vector3(0.21, 0.24, 0.19), lichen)
	else:
		_crag(Vector3(-0.4, 0.09, -0.49), Vector3(0.95, 0.7, 0.77), slate)
		_crag(Vector3(-0.46, 0.55, -0.49), Vector3(0.77, 0.23, 0.6), lichen)
	var a := Vector3(-0.68 if main else -1.21, 0.37, 0.84)
	var b := Vector3(1.07, 0.48, -0.17 if main else -0.61)
	_rod(a, b, 0.48, 0.51, granite, 10)
	_rod(a.lerp(b, 0.76), b, 0.62, 0.64, slate, 10)
	_rod(a.lerp(b, 0.8), a.lerp(b, 0.86), 0.64, 0.65, bronze, 10)
	for i: int in 5:
		var chip := a.lerp(b, 0.52 + i * 0.046) + Vector3(0.14 * sin(i * 2.4), 0.44, 0.071 * i)
		_crag(chip, Vector3(0.21, 0.14, 0.26), lichen)
		_crag(Vector3(1.16 - 0.26 * i, 0.02, 0.8 + 0.38 * sin(i)), Vector3(0.27, 0.22 + 0.1 * sin(i), 0.24), granite)


func _altar(main: bool) -> void:
	var basalt := Color("453637")
	var clay := Color("795142")
	var copper := Color("bc8249")
	var rune := Color("27e2be")
	_tier(-0.17, 0.45, 1.39, 1.24, basalt)
	_tier(0.27, 0.14, 1.22, 1.21, copper)
	_tier(0.4, 0.076, 1.18, 1.18, rune, 0.53)
	_tier(0.47, 0.29, 1.17, 0.99, clay)
	_box(Vector3(0, 1.22, 0), Vector3(1.65, 1.06, 1.24), basalt)
	var center := Vector3(0, 1.25, 0.7)
	for i: int in 4:
		var corner := Vector3.UP.rotated(Vector3.BACK, i * PI * 0.5) * 0.37
		_rod(center + corner, center + corner.rotated(Vector3.BACK, PI * 0.5), 0.054, 0.054, rune, 5, 0.68)
	_box(center, Vector3(0.16, 0.16, 0.11), rune, 0.0, 0.88)
	if not main:
		_tier(1.7, 0.19, 1.11, 1.03, copper)
		_tier(1.89, 0.12, 1.02, 0.87, basalt)
		_crystal(Vector3.UP * 1.96, Vector3.UP * 3.54, 0.41, Color("1aa492"))
		for s: float in [-1.0, 1.0]:
			_rod(Vector3(0.77 * s, 1.9, 0), Vector3(0.6 * s, 2.95, 0), 0.23, 0.0, clay, 5)
		return
	_box(Vector3(0, 2.25, -0.09), Vector3(1.43, 1.27, 1.42), basalt)
	_crag(Vector3(0, 1.92, 0.71), Vector3(0.69, 0.31, 0.39), clay)
	_tier(2.79, 0.43, 1.01, 0.67, clay)
	_tier(2.85, 0.1, 1.05, 1.03, copper)
	_crag(Vector3(-0.25, 3.22, -0.08), Vector3(0.69, 0.23, 0.53), Color("757035"))
	for s: float in [-1.0, 1.0]:
		_rod(Vector3(s * 0.14, 2.36, 0.73), Vector3(s * 0.51, 2.52, 0.71), 0.09, 0.13, rune, 6, 1.2)
		_rod(Vector3(0.05 * s, 2.61, 0.77), Vector3(s * 0.79, 2.96, 0.53), 0.14, 0.23, copper, 6)
		_rod(Vector3(s * 0.66, 2.87, 0.23), Vector3(s * 1.13, 3.65, 0.07), 0.29, 0.072, clay, 6)
		var shoulder := Vector3(s * 1.06, 0.41, 0.04)
		_rod(shoulder, shoulder + Vector3.UP * 1.58, 0.47, 0.55, clay, 7)
		_rod(shoulder + Vector3.UP * 1.26, shoulder + Vector3.UP * 1.43, 0.61, 0.62, copper, 7)
		_crag(shoulder + Vector3.UP * 1.73, Vector3(0.69, 0.55, 0.71), Color("845a42"))
		_box(shoulder + Vector3(0, 0.91, 0.5), Vector3(0.12, 0.63, 0.08), rune, 0.0, 0.53)
		_crag(shoulder + Vector3(0, 0.24, 0.64), Vector3(0.58, 0.53, 0.56), basalt)
		_crag(shoulder + Vector3(0, 2.08, 0.17), Vector3(0.42, 0.18, 0.39), Color("716635"))
