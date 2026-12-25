## 귀환 마법진과 온빛 수호석이 공유하는 방어 목표. 체력은 피격에, 다섯 고리는 전투 시간에 반응한다.
class_name MagicCircle
extends Node3D

const COLOR_SAFE := Color(0.35, 0.9, 1.0)
const COLOR_DANGER := Color(1.0, 0.25, 0.25)
const ART := preload("res://game/battle/field_art.gd")
const CRYSTAL := Rect2(1209, 21, 146, 225)
const STONE_SHADER := preload("res://game/battle/guardian_stone.gdshader")
## 수호 나무를 두 번 그린다: 나무 전체(용사 아래) · 용사가 뒤에 있을 때 용사 둘레만 용사 위에 살짝 (guardian_stone.gdshaderinc)
const STONE_VEIL_SHADER := preload("res://game/battle/guardian_stone_veil.gdshader")
const WARD_SHADER := preload("res://game/battle/guardian_ward.gdshader")
const PASSAGE_SHADER := preload("res://game/battle/homeward_light.gdshader")
const GROVE := preload("res://game/battle/guardian_grove.gd")
const STONE_SIZE := 4.84
const TREE_LIFT := 0.39
const HEART := Vector2(0.486, 0.56)
const HEART_SPAN := Vector2(0.142, 0.205)
const WARD_SIZE := 8.16
const RINGS := 5

var max_hp: float = 1000.0
var hp: float = 1000.0
var hit_radius: float = 1.6
var danger_ratio: float = 0.3
var _destroyed := false
var _mesh: MeshInstance3D
var _seal: ShaderMaterial
var _stone: ShaderMaterial
var _stone_passes: Array[ShaderMaterial] = []
var _grove: GROVE
var _tree_foot := Vector4.ZERO
var _ward: ShaderMaterial
var _raid_core: ShaderMaterial
var _clock := 0.0
var _passage: MeshInstance3D
var _charge := 0.0
var _lit_rings := 0
## 보스가 남아 있으면 다섯째 고리가 켜져도 귀환문은 닫혀 있다 (Showdown)
var sealed := false
var _flare := 0.0
var _pulse_t := 0.0
var _impact := 0.0


static func heart_icon() -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = ART.texture(ART.ARCANA)
	icon.region = CRYSTAL.grow_individual(105, 14, 105, 21)
	icon.filter_clip = true
	return icon


func setup(p_max_hp: float, p_hit_radius: float, p_danger_ratio: float, layout: MapLayout = null) -> void:
	prepare_seal(p_max_hp, p_hit_radius, p_danger_ratio, layout)
	prepare_guardian(layout)


func prepare_seal(p_max_hp: float, p_hit_radius: float, p_danger_ratio: float, layout: MapLayout) -> void:
	max_hp = maxf(1.0, p_max_hp)
	hp = max_hp
	hit_radius = maxf(0.1, p_hit_radius)
	danger_ratio = clampf(p_danger_ratio, 0.0, 1.0)
	add_to_group("circle")
	var tex := ART.texture(ART.ARCANA)
	if layout == null or tex == null:
		_mesh = Visuals.disc(hit_radius, COLOR_SAFE)
	else:
		_mesh = _build_seal(layout, tex)
	add_child(_mesh)


func prepare_guardian(layout: MapLayout) -> void:
	var tex := ART.texture(ART.ARCANA)
	if layout != null and tex != null:
		var ground := layout.ground_height_at(Vector2.ZERO)
		var crown := float(layout.lighting.get("guardian_scale", 1.0))
		if layout.map_id == GameDB.bal("boss.map_id", ""):
			var core := _billboard("GuardianStone", preload("res://game/battle/raid_heart.gdshader"), ground, STONE_SIZE * crown, TREE_LIFT)
			core.mesh = preload("res://game/battle/raid_crown.gd").build(STONE_SIZE * crown, TREE_LIFT)
			_raid_core = core.material_override as ShaderMaterial
			_raid_core.set_shader_parameter("tree_size", STONE_SIZE * crown)
			_raid_core.render_priority = -5
			_raid_core.set_shader_parameter("tree", ART.texture(ART.VOLCANIC_GUARDIAN))
			_seal.set_shader_parameter("raid", true)
			Events.circle_hp_changed.emit(hp, max_hp)
			return
		var tree := _billboard("GuardianStone", STONE_SHADER, ground, STONE_SIZE * crown, TREE_LIFT)
		var foot := tree.global_position
		_tree_foot = Vector4(foot.x, foot.y, foot.z, crown)
		_stone = tree.material_override as ShaderMaterial
		_stone.render_priority = -5
		var veil := ShaderMaterial.new()
		veil.shader = STONE_VEIL_SHADER
		veil.render_priority = Visuals.HERO_VEIL_PRIORITY
		_stone.next_pass = veil
		_stone_passes = [_stone, veil]
		_stone_param("grove", tex)
		_stone_param("tree", ART.uv_rect(tex, ART.REGIONS[ART.ELDER]))
		_stone_param("crystal", ART.uv_rect(tex, CRYSTAL))
		_stone_param("heart", HEART)
		_stone_param("span", HEART_SPAN)
		_stone_param("sun", layout.tone("sun", Color.WHITE))
		_stone_param("shade", layout.tone("shade", Color("98b3cb")))
		_stone_param("power", float(layout.lighting.get("power", 1.0)))
		_stone_param("winter", layout.snowbound())
		_grove = GROVE.new()
		_grove.plant(tree, layout, tex, crown)
		var ward := _billboard("DimensionalWard", WARD_SHADER, ground, WARD_SIZE * crown, 0.208)
		_ward = ward.material_override as ShaderMaterial
		_ward.render_priority = -3
		_passage = _billboard("HomewardLight", PASSAGE_SHADER, ground, 12.0, 0.50)
		(_passage.material_override as ShaderMaterial).render_priority = -6
		_passage.visible = false
	Events.circle_hp_changed.emit(hp, max_hp)


## 전장 카메라는 평행 이동만 하므로 설치 시점에 밑동과 기단의 깊이를 비교한다.
func canopy_in_front(at: Vector3, camera: Camera3D) -> Vector4:
	if _tree_foot.w <= 0.0 or camera == null:
		return Vector4.ZERO
	var offset := at - Vector3(_tree_foot.x, _tree_foot.y, _tree_foot.z)
	var reach := WARD_SIZE * _tree_foot.w
	if offset.length_squared() > reach * reach or camera.global_basis.z.dot(offset) >= 0.0:
		return Vector4.ZERO
	return _tree_foot


func _billboard(label: String, shader: Shader, ground: float, size: float, lift: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.center_offset.y = size * lift
	var node := MeshInstance3D.new()
	node.name = label
	node.position.y = ground
	node.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = shader
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = size
	add_child(node)
	return node


## 수호 나무 두 재질(용사 아래 · 용사 위)에 같은 값을 넣는다
func _stone_param(key: String, value: Variant) -> void:
	for pass_mat: ShaderMaterial in _stone_passes:
		pass_mat.set_shader_parameter(key, value)


## 1분마다 바깥부터 한 겹씩 켜진다. 피해와 회복은 이미 밝힌 고리를 바꾸지 않는다.
func set_charge(progress: float) -> void:
	if _destroyed or not is_finite(progress):
		return
	_charge = clampf(progress, 0.0, 1.0)
	var rings := floori(_charge * RINGS)
	if rings > _lit_rings:
		_flare = 1.0
	_lit_rings = rings
	if _passage != null:
		_passage.visible = _lit_rings == RINGS and not sealed
	if _ward != null:
		_ward.set_shader_parameter("charge", _charge)
		_ward.set_shader_parameter("flare", _flare)
	if _seal != null:
		_seal.set_shader_parameter("charge", _charge)
	if _stone != null:
		_stone_param("charge", _charge)


## 원점 바닥도 굴곡이 있다. 바닥의 정점·삼각형에 맞춰 빛이 땅속에 묻히지 않게 한다.
func _build_seal(layout: MapLayout, tex: Texture2D) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	## 문양 크기와 별개로 수관의 그림자까지 바닥에 투영한다.
	var steps := ceili(hit_radius * 2.15 / MapLayout.HEIGHT_CELL) * 2
	for z: int in steps + 1:
		for x: int in steps + 1:
			var uv := Vector2(x, z) / float(steps)
			var p := (uv - Vector2.ONE * 0.5) * (steps * MapLayout.HEIGHT_CELL)
			st.set_uv(uv)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, layout.ground_height_at(p) - 0.018, p.y))
			if x < steps and z < steps:
				var k := z * (steps + 1) + x
				for index: int in [k, k+1, k+steps+1, k+1, k+steps+2, k+steps+1]:
					st.add_index(index)
	var result := MeshInstance3D.new()
	result.mesh = st.commit()
	_seal = ShaderMaterial.new()
	_seal.render_priority = -12
	_seal.shader = preload("res://game/battle/return_sigil.gdshader")
	_seal.set_shader_parameter("glyph", tex)
	_seal.set_shader_parameter("region", ART.uv_rect(tex, ART.SEAL))
	_seal.set_shader_parameter("canopy", ART.uv_rect(tex, ART.REGIONS[ART.ELDER]))
	_seal.set_shader_parameter("outer_scale", steps * MapLayout.HEIGHT_CELL * 0.5 / (hit_radius * 1.64))
	_seal.set_shader_parameter("magic", COLOR_SAFE)
	result.material_override = _seal
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return result


func is_targetable() -> bool:
	return not _destroyed


func passage_open() -> bool:
	return _passage != null and _passage.visible


func fade_flare(reveal: Tween) -> void:
	reveal.tween_property(_ward, "shader_parameter/flare", 0.0, 1.1)


func take_damage(amount: float, _source: Node = null) -> void:
	if _destroyed or amount <= 0.0 or is_nan(amount):
		return
	hp = maxf(0.0, hp - amount)
	_impact = 1.0
	Events.circle_hp_changed.emit(hp, max_hp)
	if hp <= 0.0:
		_destroyed = true
		if _passage != null:
			_passage.visible = false
		_sync_visuals(0.0)
		Events.circle_destroyed.emit()


func heal(amount: float) -> void:
	if _destroyed or amount <= 0.0:
		return
	hp = minf(max_hp, hp + amount)
	_impact = -1.0
	Events.circle_hp_changed.emit(hp, max_hp)


func _process(delta: float) -> void:
	_sync_visuals(delta)


func shake_canopy(age: float) -> void:
	if _raid_core != null:
		_raid_core.set_shader_parameter("strike_age", age)


func _sync_visuals(delta: float) -> void:
	var ratio := hp / max_hp
	var warning := Color("ffc354")
	var color := COLOR_SAFE.lerp(warning, smoothstep(0.15, 0.63, 1.0 - ratio))
	if ratio <= danger_ratio:
		_pulse_t += delta * 8.0
		color = COLOR_DANGER.lerp(Color.WHITE, (sin(_pulse_t) + 1.0) * 0.18)
	if _destroyed:
		color = Color("554949")
	_impact = move_toward(_impact, 0.0, delta * 2.0)
	_flare = move_toward(_flare, 0.0, delta * 0.85)
	if _raid_core != null:
		_clock += delta
		_raid_core.set_shader_parameter("state", Vector3(_clock, ratio, _impact))
		_raid_core.set_shader_parameter("magic", color)
	if _stone != null:
		_grove.update(ratio, _charge, _impact)
		_stone_param("health", ratio)
		_stone_param("impact", _impact)
		_stone_param("magic", color)
		_ward.set_shader_parameter("health", ratio)
		_ward.set_shader_parameter("impact", _impact)
		_ward.set_shader_parameter("magic", color)
		_ward.set_shader_parameter("flare", _flare)
	if _seal != null:
		_seal.set_shader_parameter("impact", _impact)
		_seal.set_shader_parameter("magic", color)
		_seal.set_shader_parameter("health", ratio)
	else:
		Visuals.set_color(_mesh, color)
