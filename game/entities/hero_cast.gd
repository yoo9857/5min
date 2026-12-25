## 시전 중 용사의 자세와 윤곽광을 함께 움직인다. 노드나 기본 공격의 적중 신호를 추가하지 않는다.
extends RefCounted

var _spell_color := Color.WHITE
var _spell_time := 1.0
var _spell_force := 0.0
var _rim_strength := 0.0
var _hurt_time := 1.0
var _push := Vector3.ZERO
## 무기 강화의 세기 (AuraLook.power): 휘두른 빛이 넓고 짙어진다
var blaze := 0.0


func tint() -> Color:
	if _spell_time >= .42:
		return Color.TRANSPARENT
	var heat := .46 * smoothstep(-.18,.02,_spell_time) * (1.0-smoothstep(.03,.42,_spell_time))
	return Color(_spell_color.r,_spell_color.g,_spell_color.b,0.0)*heat


func trail(base: Color) -> Color:
	return _spell_color if _spell_time < .34 else base


## 기본 공격이 비는 구간에만 팔과 손목의 원래 동작을 활용한다.
func gesture(rig: HeroRig, aim: Vector2) -> void:
	if rig._once_t <= 0.0:
		rig.attack(.48, aim if aim.length_squared() > .01 else rig._facing)


func light(rig: HeroRig, hue: Color, lead: float, heavy := false) -> void:
	_spell_time = -minf(.18, lead)
	_spell_force = 1.0 if heavy else .66
	_spell_color = hue
	rig._rim_t = maxf(rig._rim_t, .55+lead)
	rig._rim_frame = -1


func recoil(rig: HeroRig, push: Vector3) -> void:
	_hurt_time = 0.0
	_push = push
	rig._rim_t = maxf(rig._rim_t, 0.31)
	rig._rim_frame = -1


## 카메라 정렬 뒤에 발을 축으로 손과 무기까지 함께 눌렀다 튕긴다. 공격 프레임은 계속 진행한다.
func _recoil_pose(rig: HeroRig, delta: float) -> void:
	var t := _hurt_time
	_hurt_time += delta
	var cam := rig.get_viewport().get_camera_3d()
	if cam == null:
		return
	var side := _push.dot(cam.global_basis.x)
	var snap := smoothstep(0.0, 0.064, t) - smoothstep(0.064, 0.20, t)
	var settle := smoothstep(0.14, 0.205, t) - smoothstep(0.205, 0.31, t)
	var squeeze := 0.11 * (1.0 - smoothstep(0.016, 0.085, t)) - 0.046 * snap + 0.024 * settle
	rig.rotate_object_local(Vector3.BACK, -side * (0.145 * snap - 0.036 * settle))
	rig.scale_object_local(Vector3(1.0 + 0.69 * squeeze, 1.0 - squeeze, 1.0))


## 발밑을 축으로 모으고 내지르는 동작을 더한다. 손, 무기, 궤적을 포함한 전체 리그에 함께 적용한다.
func motion(rig: HeroRig, delta: float) -> void:
	var recoiling := _hurt_time < 0.31
	if recoiling:
		_recoil_pose(rig, delta)
	if _spell_time > .44 and not recoiling:
		return
	var t := _spell_time
	_spell_time += delta
	var heat := smoothstep(-.18,.015,t) * (1.0 - smoothstep(.035,.42,_spell_time))
	var force := _spell_force * (.12*smoothstep(-.18,-.02,t)*(1.0-smoothstep(.0,.086,t)) - .091*sin(PI*clampf(t/.24,0,1)))
	if rig.get_viewport().get_camera_3d() != null:
		rig.rotate_object_local(Vector3.BACK, force*(-1. if rig._flip else 1.))
	var color := Color("adfbff").lerp(_spell_color.lightened(.25),heat)
	if recoiling:
		color = color.lerp(Color("ff4b24"), 1.0 - smoothstep(0.06, 0.25, _hurt_time))
	for mat: ShaderMaterial in [rig._body_rim, rig._head_rim]:
		if mat != null:
			mat.set_shader_parameter("edge_color", color)
	for mat: ShaderMaterial in rig._arm_rims:
		mat.set_shader_parameter("edge_color",color)
	rig._apply_tint()


## 교전 중에만 가장자리를 몸과 얼굴 뒤에 그린다.
func update_rim(rig: HeroRig, delta: float) -> void:
	if rig._rim_t <= 0.0:
		return
	rig._rim_t = maxf(0.0, rig._rim_t - delta)
	var strength := 0.82 * smoothstep(0.0, HeroRig.RIM_FADE, rig._rim_t) * rig._alpha
	if strength == _rim_strength:
		return
	if (strength > 0.0) != (_rim_strength > 0.0):
		rig._body.material_overlay = rig._body_rim if strength > 0.0 else null
		if rig._head != null:
			rig._head.material_overlay = rig._head_rim if strength > 0.0 else null
		for i: int in rig._arm.size():
			rig._arm[i].material_overlay = rig._arm_rims[i] if strength > 0.0 else null
	_rim_strength = strength
	rig._body_rim.set_shader_parameter("strength", strength)
	for rim: ShaderMaterial in rig._arm_rims:
		rim.set_shader_parameter("strength", strength)
	if rig._head != null:
		rig._head_rim.set_shader_parameter("strength", strength)
