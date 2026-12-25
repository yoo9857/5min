## 로비 용사(HeroPreview)의 오로라. 모양은 전투와 같다 (AuraLight)
class_name AuraLight2D
extends Node2D

const SHADER := preload("res://game/ui/aura_light_2d.gdshader")
const BEHIND := WingLight2D.BEHIND

var _veil: MeshInstance2D
var _edge: MeshInstance2D
var _t := 0.0
var _flare := 0.0
var _lean := 0.0


## hero · weapon = 보여 줄 단계 (둘 다 0 이면 null)
static func attach(preview: HeroPreview, hero: int, weapon: int) -> AuraLight2D:
	if preview._body.sprite_frames == null or (hero <= 0 and weapon <= 0):
		return null
	var aura := AuraLight2D.new()
	var tall := preview._content_h
	if hero > 0:
		aura._veil = _plate(AuraLook.VEIL * tall, AuraLook.material(SHADER, hero))
		aura._veil.position = Vector2(preview._frame_size.x * 0.5, preview._frame_size.y - (AuraLook.VEIL.y * 0.5 - AuraLook.FOOT) * tall)
		aura._veil.z_index = BEHIND
		aura.add_child(aura._veil)
	var held: Dictionary = preview.look.get("held", {})
	if weapon > 0 and not held.is_empty():
		var tex := HeroLook.held_texture(held)
		var whole := tex.get_size() * preview._wscale
		aura._edge = _plate(tex.get_size() + Vector2.ONE * AuraLook.MARGIN * 2.0 * tall / preview._wscale, AuraLook.blade(SHADER, weapon, tex, whole / tall))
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
func burst() -> void:
	_flare = 1.6


func follow(preview: HeroPreview, delta: float) -> void:
	_t += delta
	_flare = maxf(0.0, _flare - AuraLook.FADE * delta * 0.6)
	if preview._once_t > 0.0:
		_flare = maxf(_flare, 0.45)
	var way := HeroWings.direction(String(preview._body.animation), preview._flip)
	var running := EquipPose.same_motion(preview._body.animation, &"run")
	_lean = lerpf(_lean, -way.x * AuraLook.LEAN if running else 0.0, 1.0 - exp(-AuraLook.FOLLOW * delta))
	if _veil != null:
		AuraLook.tune(_veil.material as ShaderMaterial, _t, _flare, _lean, 1.0)
	if is_instance_valid(_edge) and preview._glow != null and not preview._pose.is_empty():
		_edge.transform = preview._glow.transform.scaled_local(Vector2(-1.0 if preview._pose["flip"] else 1.0, -1.0))
		_edge.z_index = preview._glow.z_index
		AuraLook.tune(_edge.material as ShaderMaterial, _t, _flare, 0.0, 1.0)
