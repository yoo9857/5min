## 전투 용사의 몸 오로라 · 무기의 빛 (강화 단계) · 타격 축복: 용사가 등불처럼 땅을 비추고, 몸 둘레에 잔불과 불티가 오르고,
## 무기에서는 빛이 번져 나와 위로 흩어지고, 맞은 자리에서는 신성한 불꽃(StrikeBless)이 터진다. HeroRig 에 얹혀 지금 자세를 읽고 스스로 따라간다. 로비 용사 = AuraLight2D (같은 식 aura_light.gdshaderinc)
class_name AuraLight
extends Node3D

const SHADER := preload("res://game/entities/aura_light.gdshader")
## 용사 겹의 순서로: 날개보다도 뒤
const BEHIND := -3.0
## 전투 화면에는 빛 번짐이 있어 로비보다 낮춘다
const GAIN := 0.78
## 땅의 불빛을 띄우는 높이 (월드)
const FLOOR := 0.05
const Trail := preload("res://game/entities/aura_trail.gd")
const Lamp := preload("res://game/entities/aura_lamp.gd")
const Burst := preload("res://game/entities/aura_burst.gd")
const Bless := preload("res://game/entities/strike_bless.gd")
## 등불이 둘레의 물체까지 비추는 거리 (땅의 불빛이 닿는 거리의 배수)
const LAMP_REACH := 1.35
## 타격 축복이 터질 때 둘레를 물들이는 단계 · 거리 (용사 키의 배수) · 스러지는 시간 (초). 몸 오로라가 있으면 그 불빛이 대신 커진다
const FLASH_FROM := 2
const FLASH_REACH := 2.1
const FLASH_SEC := 0.34
## 마무리 일격이 흩뿌리는 불자락의 수
const SCATTER := 6
## 달린 자리에 불길이 남기 시작하는 단계
const TRAIL_FROM := 2
## 강화가 끝까지 되면 휘두른 자리의 빛이 이만큼 더 오래 남는다
const SWING_MORE := 0.75
## 칼을 몸 앞에 들었을 때 무기 빛의 몫 (전투는 작게 보여 로비보다 덜 줄인다)
const OVER_BODY := 0.85
## 이보다 옅은 빛(흰 칼날)은 휘두른 자리를 물들이지 않고 용사의 빛을 그대로 쓴다
const PALE := 0.14

var _rig: HeroRig
var _fire: MeshInstance3D
var _edge: MeshInstance3D
var _pool: MeshInstance3D
var _trail: Trail
var _lamp: Lamp
var _burst: Burst
var _bless: Bless
var _flash: Lamp
var _flash_left := 0.0
var _flash_at := Vector3.ZERO
var _tone := Color.WHITE
var _force := 0.0
var _flare := 0.0
var _lean := 0.0
var _t := 0.0


## step = 몸 오로라 단계, strike = 타격 축복 단계, weapon = 장착한 무기 (전투의 그림은 늘 그 용사의 기본 무기지만, 빛의 색과 세기는 장착한 무기를 따른다). 빛날 것이 없으면 달지 않는다
static func attach(rig: HeroRig, step: int, weapon: String, strike: int) -> AuraLight:
	if rig == null:
		return null
	var force := AuraLook.power(Enhance.level("weapon", weapon))
	var held: Dictionary = rig.look.get("held", {})
	if step <= 0 and strike <= 0 and (force <= 0.0 or held.is_empty()):
		return null
	var aura := AuraLight.new()
	aura._rig = rig
	var tall := rig._height
	if step > 0:
		aura._fire = _plate(AuraLook.BODY * tall, AuraLook.material(SHADER, AuraLook.Part.FIRE, step, AuraLook.BODY, GAIN), HeroRig._priority(BEHIND))
		aura._fire.position = Vector3(0.0, (AuraLook.BODY.y * 0.5 - AuraLook.FOOT) * tall, BEHIND * rig._gap)
		aura.add_child(aura._fire)
		var span := Vector2.ONE * AuraLook.reach(step) * 2.0 * AuraLook.SHADE
		aura._pool = _plate(span * tall, AuraLook.material(SHADER, AuraLook.Part.POOL, step, span, GAIN), -1)
		aura._pool.rotation.x = -PI * 0.5
		aura._lamp = Lamp.new(step, AuraLook.reach(step) * LAMP_REACH * tall)
		if step >= TRAIL_FROM:
			aura._trail = Trail.new()
			aura._trail.setup(tall, step, GAIN)
			aura.add_child(aura._trail)
	if force > 0.0 and not held.is_empty():
		var tex := HeroLook.held_texture(held)
		var whole := tex.get_size() * rig._ps * rig._wscale / tall
		var tone: Color = HeroLook.glow_of(GameDB.weapons.get(weapon, {}))[0]
		aura._edge = _plate((whole + Vector2.ONE * AuraLook.MARGIN * 2.0) * tall, AuraLook.blade(SHADER, tex, whole, tone, force, GAIN), HeroRig._priority(EquipPose.LAYER_GLOW))
		AuraLook.cool_hand((aura._edge.mesh as QuadMesh).material as ShaderMaterial, held, whole)
		aura.add_child(aura._edge)
		aura._tone = tone
		aura._force = force
		if tone.s > PALE:
			rig.swing_light = tone
		if rig._trail != null:
			(rig._trail.material_override as ShaderMaterial).set_shader_parameter("blaze", force)
		rig.cast_fx.blaze = force
		rig._trail_sec *= 1.0 + SWING_MORE * force
	rig.add_child(aura)
	if strike > 0:
		aura._bless = Bless.new()
		aura._bless.setup(aura, strike)
		if strike >= FLASH_FROM and step <= 0:
			aura._flash = Lamp.new(0, FLASH_REACH * tall)
	elif aura._edge != null:
		aura._burst = Burst.new()
		aura._burst.setup(aura)
	if strike > 0 or aura._edge != null:
		Events.hero_blow_landed.connect(aura._on_blow)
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


## 맞은 자리에서 터지는 불꽃: 타격 축복을 받았으면 신성한 불꽃, 아니면 강화한 무기의 색. 마무리 일격은 땅에 불을 흩뿌린다
func _on_blow(contact: Vector3, direction: Vector3, _hue: Color, power: float, _tip: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	var side := direction.dot(cam.global_basis.x) if cam != null else 0.0
	if _bless != null:
		_bless.strike(contact, side, power > 1.0, _rig.global_position.y + FLOOR)
		_flash_left = 1.0
		_flash_at = contact
		_flare = maxf(_flare, 0.6)
	else:
		_burst.strike(contact, side, _tone, _force, power > 1.0)
	if power > 1.0:
		if _bless != null:
			Sfx.play("fell_holy", contact)
		_flare = maxf(_flare, 0.8)
		if _trail != null:
			_trail.scatter(Vector3(contact.x, _rig.global_position.y, contact.z), SCATTER)


func _exit_tree() -> void:
	for lamp: Lamp in [_lamp, _flash]:
		if lamp != null:
			lamp.clear()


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
	if _burst != null:
		_burst.tick(delta)
	if _bless != null:
		_bless.tick(delta)
	if _flash != null and _flash_left > 0.0 and is_inside_tree():
		_flash_left = maxf(0.0, _flash_left - delta / FLASH_SEC)
		_flash.follow(get_tree(), delta, _flash_at, _flash_left * _flash_left * Calm.light())
	if _lamp != null and is_inside_tree():
		var flicker := 0.92 + 0.06 * sin(_t * 9.1) + 0.05 * sin(_t * 23.0 + 1.3)
		_lamp.follow(get_tree(), delta, _rig.global_position, flicker * (1.0 + 0.55 * _flare * Calm.light()) * _rig._alpha)
	if _trail != null:
		_trail.follow(delta, _rig.global_position, running, _rig._alpha > 0.5)
	if _edge != null:
		_edge.visible = not _rig._pose.is_empty()
		if _edge.visible:
			_hold()


## 지금 쥔 무기 그림 위에 겹친다 (HeroRig._update_weapon 의 빛과 같은 자리)
func _hold() -> void:
	var pose := _rig._pose
	var p: Transform2D = pose.get("projection", Transform2D.IDENTITY)
	var project := Basis(Vector3(p.x.x, -p.x.y, 0.0), Vector3(-p.y.x, p.y.y, 0.0), Vector3.BACK)
	var turned := project * Basis(Vector3.BACK, -deg_to_rad(float(pose["deg"])))
	var layer := EquipPose.aura_layer(pose, _rig._current_frame, WingLight.way_of(_rig))
	var order := HeroRig._priority(layer)
	var mat := (_edge.mesh as QuadMesh).material as ShaderMaterial
	if mat.render_priority != order:
		mat.render_priority = order
	var seat := Transform3D(turned.scaled_local(Vector3(-1.0 if pose["flip"] else 1.0, 1.0, 1.0)), _rig._weapon_local(pose["center"], layer))
	_edge.transform = _rig._stance.transform * seat
	var sky := _edge.transform.basis.inverse() * Vector3(_lean * AuraLook.DRAG, 1.0, 0.0)
	AuraLook.rise(mat, Vector2(sky.x, sky.y))
	var share := OVER_BODY if layer > 0.0 else 1.0
	AuraLook.tune(mat, _t, _flare, 0.0, _rig._alpha * share)
