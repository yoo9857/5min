## 로비 용사(HeroPreview)의 오로라와 무기 빛. 모양은 전투와 같다 (AuraLight)
class_name AuraLight2D
extends Node2D

const SHADER := preload("res://game/ui/aura_light_2d.gdshader")
const BEHIND := WingLight2D.BEHIND

var _fire: MeshInstance2D
var _edge: MeshInstance2D
var _t := 0.0
var _flare := 0.0
var _lean := 0.0


## step · ember = 보여 줄 용사 · 무기 오로라 단계, weapon = 고른 무기 (빛의 색 · 강화 단계). 빛날 것이 없으면 null
static func attach(preview: HeroPreview, step: int, ember: int, weapon: String) -> AuraLight2D:
	var held: Dictionary = preview.look.get("held", {})
	var force := 0.0 if held.is_empty() else AuraLook.power(Enhance.level("weapon", weapon), ember)
	if preview._body.sprite_frames == null or (step <= 0 and force <= 0.0):
		return null
	var aura := AuraLight2D.new()
	var tall := preview._content_h
	if step > 0:
		aura._fire = _plate(AuraLook.BODY * tall, AuraLook.material(SHADER, AuraLook.Part.FIRE, step, AuraLook.BODY))
		aura._fire.position = Vector2(preview._frame_size.x * 0.5, preview._frame_size.y - (AuraLook.BODY.y * 0.5 - AuraLook.FOOT) * tall)
		aura._fire.z_index = BEHIND
		aura.add_child(aura._fire)
	if force > 0.0:
		var tex := HeroLook.held_texture(held)
		var whole := tex.get_size() * preview._wscale / tall
		var tone: Color = HeroLook.glow_of(GameDB.weapons.get(weapon, {}))[0]
		aura._edge = _plate((whole + Vector2.ONE * AuraLook.MARGIN * 2.0) * tall / preview._wscale, AuraLook.blade(SHADER, tex, whole, tone, force, ember))
		preview._weapon_root.add_child(aura._edge)
	preview._stage.add_child(aura)
	aura.follow(preview, 0.0)
	return aura


## 2D 는 아래가 +y 라 판을 뒤집어 전투와 같은 방향으로 둔다
static func _plate(area: Vector2, mat: ShaderMaterial) -> MeshInstance2D:
	var quad := QuadMesh.new()
	quad.size = area
	var plate := MeshInstance2D.new()
	plate.mesh = quad
	plate.material = mat
	plate.scale.y = -1.0
	return plate


## 무기에 겹친 빛은 무기 묶음의 자식이라 따로 지운다
func drop() -> void:
	if is_instance_valid(_edge):
		_edge.queue_free()
	_edge = null
	queue_free()


## 한 단계 오른 순간 크게 빛난다
func burst(power := 1.6) -> void:
	_flare = maxf(_flare, power)


func follow(preview: HeroPreview, delta: float) -> void:
	_t += delta
	_flare = maxf(0.0, _flare - AuraLook.FADE * delta * 0.6)
	if preview._once_t > 0.0:
		_flare = maxf(_flare, 0.45)
	var way := HeroWings.direction(String(preview._body.animation), preview._flip)
	var running := EquipPose.same_motion(preview._body.animation, &"run")
	_lean = lerpf(_lean, -way.x * AuraLook.LEAN if running else 0.0, 1.0 - exp(-AuraLook.FOLLOW * delta))
	if _fire != null:
		AuraLook.tune(_fire.material as ShaderMaterial, _t, _flare, _lean, 1.0)
	if is_instance_valid(_edge) and preview._glow != null and not preview._pose.is_empty():
		_edge.transform = preview._glow.transform.scaled_local(Vector2(-1.0 if preview._pose["flip"] else 1.0, -1.0))
		_edge.z_index = preview._glow.z_index
		var mat := _edge.material as ShaderMaterial
		AuraLook.tune(mat, _t, _flare, 0.0, 1.0)
		AuraLook.rise(mat, _edge.transform.affine_inverse().basis_xform(Vector2(_lean * AuraLook.DRAG, -1.0)))
