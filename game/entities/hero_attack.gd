## 기본 공격과 둘레 사격의 색·모양. 한 용사의 적중광을 하나의 멀티메시에서 돌려 쓴다.
extends "res://game/battle/fx_layer.gd"

enum Shape { ORB, SWORD, AXE, SPEAR, HAMMER, DAGGER, WAND, VOID_ORB, LEAF, EMBER, RING, STAR, FROST }

const FLIGHT := preload("res://game/entities/hero_attack.gdshader")
const IMPACT := preload("res://game/entities/hero_attack_hit.gdshader")
const IMPACT_COUNT := 12
const IMPACT_SEC := 0.27
const WEAPONS := { "sword": Shape.SWORD, "axe": Shape.AXE, "spear": Shape.SPEAR, "hammer": Shape.HAMMER,
	"dagger": Shape.DAGGER, "wand": Shape.WAND }
const STAFF := { "druid": Shape.LEAF, "warlock": Shape.VOID_ORB, "pyromancer": Shape.EMBER }
const LIGHT := [Color("43baff"), Color("ffbe48"), Color("ff572a"), Color("17eed0"), Color("ffd447"),
	Color("b065ff"), Color("6dfaff"), Color("bc50ff"), Color("65e345"), Color("ff5512"),
	Color("ffbd48"), Color("ab88ff"), Color("52ceff")]

static var _flight_mesh: QuadMesh
var _cursor := 0
var _seed := 0.0
var _left := PackedFloat32Array()
var _phase := PackedColorArray()


static func shape_for(weapon: String, hero: String) -> int:
	if weapon == "staff":
		return STAFF.get(hero, Shape.ORB)
	if weapon == "wand" and hero == "frost_witch":
		return Shape.FROST
	return WEAPONS.get(weapon, Shape.ORB)


static func tint(shape: int, glow: Color, hero: String) -> Color:
	var hue: Color = Color("50bcff") if hero == "knight" and shape == Shape.SWORD else LIGHT[shape]
	return hue.lerp(glow, 0.5) if glow.s > 0.07 else hue


static func flight_mesh() -> QuadMesh:
	if _flight_mesh == null:
		_flight_mesh = _mesh(FLIGHT, 8)
	return _flight_mesh


static func _mesh(shader: Shader, priority: int) -> QuadMesh:
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	quad.material = mat
	return quad


func setup(parent: Node3D) -> void:
	attach(parent, _mesh(IMPACT, 9), IMPACT_COUNT)
	_left.resize(IMPACT_COUNT)
	_phase.resize(IMPACT_COUNT)


func hit(at: Vector3, dir: Vector3, tint_color: Color) -> void:
	strike(at, dir, tint_color, Shape.ORB)


## 셰이더의 마지막 채널은 정수부에 탄종, 소수부에 파편 방향의 변화를 담는다. 색의 알파 = 크기 배율의 절반 (마무리 일격은 크게).
func strike(at: Vector3, dir: Vector3, tint_color: Color, shape: int, size := 1.0) -> void:
	var i := _cursor
	_cursor = (_cursor + 1) % IMPACT_COUNT
	_seed = fposmod(_seed + 0.618034, 1.0)
	_left[i] = IMPACT_SEC
	set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
	var ink := tint_color.srgb_to_linear()
	set_instance_color(i, Color(ink.r, ink.g, ink.b, clampf(size, 0.5, 2.0) * 0.5))
	_phase[i] = Color(dir.x, dir.z, 0.0, float(shape) + 0.02 + _seed * 0.96)
	set_instance_custom_data(i, _phase[i])
	visible_instance_count = maxi(visible_instance_count, i + 1)


func tick(delta: float) -> void:
	var visible_count := 0
	for i: int in visible_instance_count:
		if _left[i] <= 0.0:
			continue
		_left[i] = maxf(0.0, _left[i] - delta)
		_phase[i].b = 1.0 - _left[i] / IMPACT_SEC
		set_instance_custom_data(i, _phase[i])
		if _left[i] > 0.0:
			visible_count = i + 1
	visible_instance_count = visible_count
	if visible_count == 0:
		_cursor = 0
