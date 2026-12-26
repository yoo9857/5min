## 로비 용사(HeroPreview)의 오로라와 무기 빛. 모양은 전투와 같다 (AuraLight)
class_name AuraLight2D
extends Node2D

const SHADER := preload("res://game/ui/aura_light_2d.gdshader")
const BEHIND := WingLight2D.BEHIND

var _fire: MeshInstance2D
var _edge: MeshInstance2D
## 불빛이 몸 · 머리에 닿은 겹 (발밑에서 올라온다)
var _warm: Dictionary[Node2D, WingKiss] = {}
var _t := 0.0
var _flare := 0.0
var _lean := 0.0
## 날개를 달면 몸 둘레의 불이 물러나 날개가 드러난다 (0 ~ 1)
var _yield := 0.0
## 축복 의식의 큰 불이 타는 동안 물러나는 몫 (0 ~ 1): 두 불이 더해지면 노랗게 뜬다
var bow := 0.0


## step = 보여 줄 몸 오로라 단계, weapon = 고른 무기 (빛의 색 · 강화 단계). 빛날 것이 없으면 null
static func attach(preview: HeroPreview, step: int, weapon: String) -> AuraLight2D:
	var held: Dictionary = preview.look.get("held", {})
	var force := 0.0 if held.is_empty() else AuraLook.power(Enhance.level("weapon", weapon))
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
		aura._edge = _plate((whole + Vector2.ONE * AuraLook.MARGIN * 2.0) * tall / preview._wscale, AuraLook.blade(SHADER, tex, whole, tone, force))
		AuraLook.cool_hand(aura._edge.material as ShaderMaterial, held, whole)
		preview._weapon_root.add_child(aura._edge)
	preview._stage.add_child(aura)
	if step > 0:
		var hue: Color = AuraLook.WARM[clampi(step, 1, AuraLook.WARM.size()) - 1]
		for skin: Node2D in [preview._body, preview._head]:
			var lit := Sprite2D.new()
			lit.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			aura._warm[skin] = WingKiss.new(skin, lit, hue, hue.lightened(0.35), WingLight2D.KISS, 1.0)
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
	for kiss: WingKiss in _warm.values():
		kiss._skin.queue_free()
	_warm.clear()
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
		var worn := 1.0 if preview._wings != null else 0.0
		_yield = lerpf(_yield, worn, 1.0 - exp(-AuraLook.FOLLOW * delta)) if delta > 0.0 else worn
		AuraLook.tune(_fire.material as ShaderMaterial, _t, _flare, _lean, (1.0 - AuraLook.GIVE_WAY * _yield) * (1.0 - 0.80 * bow))
	_shine(preview)
	if is_instance_valid(_edge) and preview._glow != null and not preview._pose.is_empty():
		_edge.transform = preview._glow.transform.scaled_local(Vector2(-1.0 if preview._pose["flip"] else 1.0, -1.0))
		var layer := preview._wrap
		_edge.z_index = HeroPreview._z(layer)
		var mat := _edge.material as ShaderMaterial
		AuraLook.tune(mat, _t, _flare, 0.0, AuraLook.OVER_BODY if layer > 0.0 else 1.0)
		AuraLook.rise(mat, _edge.transform.affine_inverse().basis_xform(Vector2(_lean * AuraLook.DRAG, -1.0)))


## 발밑의 불빛이 몸을 아래에서 비춘다: 불 속에 선 그림이 오려 붙인 것처럼 보이지 않게
func _shine(preview: HeroPreview) -> void:
	var tall := preview._content_h
	var foot := Vector2(preview._frame_size.x * 0.5, preview._frame_size.y)
	for skin: Node2D in _warm:
		if skin.visible:
			var lamps: Array[Vector2] = []
			for side: float in [-1.0, 1.0]:
				lamps.append(skin.transform.affine_inverse() * (foot + Vector2(side * 0.24, 0.02) * tall))
			_warm[skin].shine(lamps, tall / skin.scale.x, Vector2.ZERO, _flare, AuraLook.UPLIGHT * (0.90 + 0.07 * sin(_t * 9.1) + 0.05 * sin(_t * 23.0)))
