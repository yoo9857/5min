## 전투 용사의 오로라 (Aura 의 단계) 와 무기의 빛 (강화 단계 + 무기 오로라): 용사가 등불처럼 땅을 비추고, 몸 둘레에 잔불과 불티가 오르고,
## 무기에서는 빛이 번져 나와 위로 흩어진다. HeroRig 에 얹혀 지금 자세를 읽고 스스로 따라간다. 로비 용사 = AuraLight2D (같은 식 aura_light.gdshaderinc)
class_name AuraLight
extends Node3D

const SHADER := preload("res://game/entities/aura_light.gdshader")
## 용사 겹의 순서로: 날개보다도 뒤
const BEHIND := -3.0
## 전투 화면에는 빛 번짐이 있어 로비보다 낮춘다
const GAIN := 0.78
## 땅의 불빛을 띄우는 높이 (월드)
const FLOOR := 0.05

var _rig: HeroRig
var _fire: MeshInstance3D
var _edge: MeshInstance3D
var _pool: MeshInstance3D
var _flare := 0.0
var _lean := 0.0
var _t := 0.0


## step = 용사 오로라 단계, weapon = 장착한 무기 (전투의 그림은 늘 그 용사의 기본 무기지만, 빛의 색과 세기는 장착한 무기를 따른다). 빛날 것이 없으면 달지 않는다
static func attach(rig: HeroRig, step: int, weapon: String) -> AuraLight:
	if rig == null:
		return null
	var ember := Aura.step("weapon", weapon)
	var force := AuraLook.power(Enhance.level("weapon", weapon), ember)
	var held: Dictionary = rig.look.get("held", {})
	if step <= 0 and (force <= 0.0 or held.is_empty()):
		return null
	var aura := AuraLight.new()
	aura._rig = rig
	var tall := rig._height
	if step > 0:
		aura._fire = _plate(AuraLook.BODY * tall, AuraLook.material(SHADER, AuraLook.Part.FIRE, step, AuraLook.BODY, GAIN), HeroRig._priority(BEHIND))
		aura._fire.position = Vector3(0.0, (AuraLook.BODY.y * 0.5 - AuraLook.FOOT) * tall, BEHIND * rig._gap)
		aura.add_child(aura._fire)
		var span := Vector2.ONE * AuraLook.reach(step) * 2.0
		aura._pool = _plate(span * tall, AuraLook.material(SHADER, AuraLook.Part.POOL, step, span, GAIN), -1)
		aura._pool.rotation.x = -PI * 0.5
	if force > 0.0 and not held.is_empty():
		var tex := HeroLook.held_texture(held)
		var whole := tex.get_size() * rig._ps * rig._wscale / tall
		var tone: Color = HeroLook.glow_of(GameDB.weapons.get(weapon, {}))[0]
		aura._edge = _plate((whole + Vector2.ONE * AuraLook.MARGIN * 2.0) * tall, AuraLook.blade(SHADER, tex, whole, tone, force, ember, GAIN), HeroRig._priority(EquipPose.LAYER_GLOW))
		aura.add_child(aura._edge)
	rig.add_child(aura)
	Events.hero_skill_fired.connect(aura._on_skill)
	aura._process(0.0)
	return aura


static func _plate(area: Vector2, mat: ShaderMaterial, order: int) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = area
	mat.render_priority = order
	quad.material = mat
	var plate := MeshInstance3D.new()
	plate.mesh = quad
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return plate


## 땅에 눕는 불빛. 용사 그림은 카메라를 보고 서 있어 함께 기울므로, 땅의 빛은 용사(월드에 선 노드)의 자식으로 붙인다
func pool() -> MeshInstance3D:
	if _pool != null:
		_pool.position.y = FLOOR
	return _pool


func _on_skill(_skill: String, _at: Vector3, _radius: float) -> void:
	_flare = 1.0


func _process(delta: float) -> void:
	_t += delta
	_flare = maxf(0.0, _flare - AuraLook.FADE * delta)
	if _rig._attacking():
		_flare = maxf(_flare, 0.45)
	var running := HeroRig._same_motion(_rig._body.animation, &"run")
	_lean = lerpf(_lean, -WingLight.way_of(_rig).x * AuraLook.LEAN if running else 0.0, 1.0 - exp(-AuraLook.FOLLOW * delta))
	if _fire != null:
		AuraLook.tune((_fire.mesh as QuadMesh).material, _t, _flare, _lean, _rig._alpha)
	if _pool != null:
		AuraLook.tune((_pool.mesh as QuadMesh).material, _t, _flare, 0.0, _rig._alpha)
	if _edge != null:
		_edge.visible = not _rig._pose.is_empty()
		if _edge.visible:
			_hold()
			AuraLook.tune((_edge.mesh as QuadMesh).material, _t, _flare, 0.0, _rig._alpha)


## 지금 쥔 무기 그림 위에 겹친다 (HeroRig._update_weapon 의 빛과 같은 자리)
func _hold() -> void:
	var pose := _rig._pose
	var p: Transform2D = pose.get("projection", Transform2D.IDENTITY)
	var project := Basis(Vector3(p.x.x, -p.x.y, 0.0), Vector3(-p.y.x, p.y.y, 0.0), Vector3.BACK)
	var turned := project * Basis(Vector3.BACK, -deg_to_rad(float(pose["deg"])))
	var seat := Transform3D(turned.scaled_local(Vector3(-1.0 if pose["flip"] else 1.0, 1.0, 1.0)), _rig._weapon_local(pose["center"], EquipPose.LAYER_GLOW))
	_edge.transform = _rig._stance.transform * seat
	var sky := _edge.transform.basis.inverse() * Vector3(_lean * AuraLook.DRAG, 1.0, 0.0)
	AuraLook.rise((_edge.mesh as QuadMesh).material, Vector2(sky.x, sky.y))
