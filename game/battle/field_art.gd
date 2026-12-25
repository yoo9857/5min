## 숲과 얼어붙은 고개 환경 원화. 좌표는 원본의 투명 여백을 제외한 픽셀 단위이며 폭은 월드 단위다.
extends RefCounted

const PAINT := preload("res://game/battle/field_art.gdshader")
const GATE := preload("res://game/battle/portal.gdshader")
const ARCANA := "res://art/terrain/landmarks/arcana.png"
const VOLCANIC_GUARDIAN := "res://art/terrain/landmarks/volcanic_guardian.png"
const RELICS := "res://art/terrain/landmarks/relics.png"
const FROZEN := "res://art/terrain/landmarks/frozen_pass.png"
const WAR := "res://art/terrain/landmarks/war.png"
const WAR_TWO := "res://art/terrain/landmarks/war_two.png"
const SIGN := 11
const WALL := 12
const REFUGE := 13
const LAMP := 14
const BELFRY := 15
const SENTINEL := 16
## 전쟁터 (무한 모드): 부서진 투석기 · 무너진 망루 · 스러진 이들의 언덕 · 큰 쇠뇌 · 뚫린 성벽 · 봉화대
const TREBUCHET := 17
const TOWER_RUIN := 18
const MEMORIAL := 19
const BALLISTA := 20
const BREACH := 21
const BEACON := 22
## 반쯤 탄 공성탑 · 장군의 천막 · 공성추 · 쓰러진 기사상 · 큰 뿔나팔 · 전리품 더미
const SIEGE_TOWER := 23
const WAR_TENT := 24
const RAM := 25
const FALLEN_KNIGHT := 26
const WAR_HORN := 27
const SPOILS := 28
const PASS_ART := [
	[SIGN, WALL], [WALL, SIGN], [REFUGE, SIGN], [LAMP, REFUGE], [WALL, LAMP],
	[REFUGE, WALL], [SIGN, REFUGE], [BELFRY, SIGN], [LAMP, BELFRY], [SENTINEL, LAMP],
]
const PORTAL := 0
const ELDER := 8
const SEAL := Rect2(1045, 519, 465, 462)
const REGIONS := [
	Rect2(6, 3, 504, 488), Rect2(1053, 8, 472, 487), Rect2(520, 6, 501, 486),
	Rect2(7, 55, 488, 429), Rect2(581, 8, 380, 488), Rect2(1121, 12, 331, 486),
	Rect2(2, 550, 501, 443), Rect2(3, 532, 505, 436), Rect2(512, 508, 512, 482),
	Rect2(529, 519, 468, 486), Rect2(1027, 517, 504, 487),
	Rect2(70, 6, 356, 481), Rect2(507, 14, 496, 449), Rect2(1033, 5, 493, 484),
	Rect2(3, 497, 482, 507), Rect2(552, 464, 399, 548), Rect2(1001, 521, 530, 470),
	Rect2(28, 66, 465, 416), Rect2(556, 21, 423, 461), Rect2(1040, 8, 462, 484),
	Rect2(14, 556, 481, 415), Rect2(529, 539, 472, 434), Rect2(1071, 525, 401, 453),
	Rect2(22, 11, 469, 493), Rect2(518, 3, 493, 495), Rect2(1032, 89, 483, 404),
	Rect2(14, 565, 482, 431), Rect2(520, 532, 475, 465), Rect2(1026, 520, 499, 479)
]
const WIDTHS := [4.65, 3.15, 3.38, 3.05, 3.1, 2.25, 3.8, 4.4, 4.45, 3.45, 4.12,
	2.05, 3.55, 4.18, 3.26, 3.36, 4.45,
	4.5, 3.9, 4.1, 4.0, 4.7, 3.0,
	5.4, 5.2, 4.7, 4.8, 4.5, 4.3]


static func texture(path: String) -> Texture2D:
	return (load(path) as Texture2D) if ResourceLoader.exists(path) else null


static func uv_rect(tex: Texture2D, region: Rect2) -> Vector4:
	var pos := region.position / tex.get_size()
	var span := region.size / tex.get_size()
	return Vector4(pos.x, pos.y, span.x, span.y)


static func create(layout: MapLayout, kind: int, point: Vector2, factor := 1.0, flip := false) -> MeshInstance3D:
	var path := ARCANA if kind in [PORTAL, 1, 2, 7, ELDER] else RELICS
	var tex := texture(WAR_TWO if kind >= SIEGE_TOWER else WAR if kind >= TREBUCHET else FROZEN if kind >= SIGN else path)
	if tex == null:
		return null
	var rect: Rect2 = REGIONS[kind]
	var width := float(WIDTHS[kind]) * factor
	var quad := QuadMesh.new()
	quad.size = Vector2(width, width * rect.size.y / rect.size.x)
	if kind == ELDER:
		quad.size.x *= 0.79
	quad.center_offset.y = quad.size.y * 0.415
	var mat := ShaderMaterial.new()
	mat.shader = GATE if kind == PORTAL else PAINT
	mat.set_shader_parameter("atlas", tex)
	mat.set_shader_parameter("region", uv_rect(tex, rect))
	if kind == PORTAL:
		quad.subdivide_width = 12
		quad.subdivide_depth = 10
		mat.render_priority = -8
		mat.set_shader_parameter("portal_height", quad.size.y)
		mat.set_shader_parameter("scorched", layout.terrain.has("war") or layout.map_id == GameDB.bal("boss.map_id", ""))
		mat.set_shader_parameter("frozen", layout.snowbound())
		var center := layout.ground_height_at(point)
		var side := Vector2.RIGHT * width * 0.39
		mat.set_shader_parameter("rise", Vector2(layout.ground_height_at(point - side) - center, layout.ground_height_at(point + side) - center))
	else:
		mat.set_shader_parameter("kind", kind)
		mat.set_shader_parameter("flip", flip)
	mat.set_shader_parameter("sun", layout.tone("sun", Color.WHITE))
	mat.set_shader_parameter("shade", layout.tone("shade", Color("98b3cb")))
	mat.set_shader_parameter("power", float(layout.lighting.get("power", 1.0)))
	var sprite := MeshInstance3D.new()
	sprite.name = "FieldArt_%d" % kind
	sprite.position = Vector3(point.x, layout.ground_height_at(point), point.y)
	sprite.mesh = quad
	sprite.material_override = mat
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.extra_cull_margin = width
	return sprite
