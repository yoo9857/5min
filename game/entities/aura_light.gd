## 전투 용사의 오로라 (Aura 의 단계): 뒤에 선 빛의 장막과 무기를 감싼 빛. HeroRig 에 얹혀 지금 자세를 읽고 스스로 따라간다.
## 로비 용사 = AuraLight2D. 두 곳이 같은 식(aura_light.gdshaderinc)과 같은 판 크기를 쓴다
class_name AuraLight
extends Node3D

const SHADER := preload("res://game/entities/aura_light.gdshader")
## 용사 겹의 순서로: 날개보다도 뒤
const BEHIND := -3.0
## 전투 화면에는 빛 번짐이 있어 로비보다 낮춘다
const GAIN := 0.72

var _rig: HeroRig
var _veil: MeshInstance3D
var _edge: MeshInstance3D
var _flare := 0.0
var _lean := 0.0
var _t := 0.0


## hero · weapon = 오로라 단계 (둘 다 0 이면 달지 않는다)
static func attach(rig: HeroRig, hero: int, weapon: int) -> AuraLight:
	if rig == null or (hero <= 0 and weapon <= 0):
		return null
	var aura := AuraLight.new()
	aura._rig = rig
	if hero > 0:
		var tall := rig._height
		aura._veil = _plate(AuraLook.VEIL * tall, AuraLook.material(SHADER, hero, GAIN), HeroRig._priority(BEHIND))
		aura._veil.position = Vector3(0.0, (AuraLook.VEIL.y * 0.5 - AuraLook.FOOT) * tall, BEHIND * rig._gap)
		aura.add_child(aura._veil)
	var held: Dictionary = rig.look.get("held", {})
	if weapon > 0 and not held.is_empty():
		var tex := HeroLook.held_texture(held)
		var whole := tex.get_size() * rig._ps * rig._wscale
		aura._edge = _plate(whole + Vector2.ONE * AuraLook.MARGIN * 2.0 * rig._height, AuraLook.blade(SHADER, weapon, tex, whole / rig._height, GAIN), HeroRig._priority(EquipPose.LAYER_GLOW))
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


func _on_skill(_skill: String, _at: Vector3, _radius: float) -> void:
	_flare = 1.0


func _process(delta: float) -> void:
	_t += delta
	_flare = maxf(0.0, _flare - AuraLook.FADE * delta)
	if _rig._attacking():
		_flare = maxf(_flare, 0.45)
	var running := HeroRig._same_motion(_rig._body.animation, &"run")
	_lean = lerpf(_lean, -WingLight.way_of(_rig).x * AuraLook.LEAN if running else 0.0, 1.0 - exp(-AuraLook.FOLLOW * delta))
	if _veil != null:
		AuraLook.tune((_veil.mesh as QuadMesh).material, _t, _flare, _lean, _rig._alpha)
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
