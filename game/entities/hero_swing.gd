## 온몸으로 베는 근접 용사(HeroRig)의 손과 칼자국. 팔까지 한 장으로 그린 공격(tools/art/hero_motion/swings.cjs)에서
## 손잡이를 감싼 손가락 조각을 무기 앞에 덮고, 그려진 장 사이를 칼이 지난 길로 메운다.
class_name HeroSwing
extends RefCounted

const ARC_STEPS := 7
const TRAIL := preload("res://game/entities/hero_trail.gdshader")
## 빛이 칼끝보다 더 뻗는 만큼 (날 길이의 몫)
const OVER := 0.34
## 칼이 멈춘 뒤 앞쪽 끝이 뾰족하게 닫히는 길이 (지나온 길의 몫)
const CLOSE := 0.55
## 강화한 무기의 긴 궤적은 칼끝 쪽도 처음부터 이만큼 오므린다 (길이의 몫)
const HORN := 0.52
## 꼬리가 뾰족하게 시작해 다 벌어지기까지 (지나온 길의 몫)
const OPEN := 0.62


## 손가락 조각을 얹을 판. 손가락 그림이 없는 용사는 null
static func fingers(rig: HeroRig) -> Sprite3D:
	var sheet: Dictionary = (rig.look["rig"] as Dictionary).get("fingers", {})
	if sheet.is_empty():
		return null
	var sprite := Sprite3D.new()
	sprite.texture = HeroLook.body_texture(rig.look, str(sheet["file"]))
	sprite.pixel_size = rig._ps * float(sheet["scale"])
	sprite.region_enabled = true
	HeroRig._flat(sprite, EquipPose.LAYER_FINGERS)
	rig._stance.add_child(sprite)
	return sprite


## 손가락 조각은 몸 그림과 같은 점이므로 몸이 숨쉬며 늘어난 만큼 같이 늘인다.
static func grasp(rig: HeroRig, frame: Dictionary) -> void:
	var sprite := rig._fingers
	if sprite == null:
		return
	var spot := EquipPose.fingers_of(rig.look["rig"], frame, rig._frame_size, rig._flip)
	sprite.visible = not spot.is_empty() and rig.has_weapon()
	if not sprite.visible:
		return
	sprite.region_rect = spot["region"]
	sprite.flip_h = rig._flip
	sprite.position = rig._local(spot["center"], EquipPose.LAYER_FINGERS)
	sprite.scale = Vector3(1.0, rig._breath, 1.0)


## index 번 장으로 오기까지 칼이 지난 길: [무기 모습(EquipPose.solve), 지난 시간(초)] 목록.
## 그려진 장은 몇 장뿐이라 앞뒤 장까지 함께 지나는 매끈한 곡선으로 잇는다 (직선으로 이으면 궤적이 각진다).
static func arc(rig: HeroRig, index: int) -> Array[Array]:
	var body := rig._body
	var nums: Array = rig._indices[String(body.animation)]
	var hands: Array[Vector2] = []
	var angles: Array[float] = []
	for i: int in range(index - 2, index + 2):
		var key := rig._rig_frame(int(nums[clampi(i, 0, nums.size() - 1)]))
		var deg := float(key.get("deg", 0.0))
		hands.append(JsonIO.vec2(key.get("main"), Vector2.ZERO))
		angles.append(deg if angles.is_empty() else angles.back() + wrapf(deg - angles.back(), -180.0, 180.0))
	var flipped: bool = rig._rig_frame(int(nums[index])).get("weapon_flip", false)
	var fps := maxf(1.0, body.sprite_frames.get_animation_speed(body.animation) * body.speed_scale)
	var span := body.sprite_frames.get_frame_duration(body.animation, index - 1) / fps
	var fist := float((rig.look["rig"] as Dictionary).get("fist", 0.0))
	var out: Array[Array] = []
	for i: int in range(1, ARC_STEPS + 1):
		var k := float(i) / ARC_STEPS
		var hand := hands[1].cubic_interpolate(hands[2], hands[0], hands[3], k)
		var mid := { "main": [hand.x, hand.y], "deg": cubic_interpolate(angles[1], angles[2], angles[0], angles[3], k), "weapon_flip": flipped }
		out.append([EquipPose.solve(mid, fist, rig.look["held"], rig._wscale, rig._frame_size, rig._flip), (1.0 - k) * span])
	return out


## 칼끝 쪽이 밝고 손 쪽으로 사라지는 띠
static func draw(mesh: ImmediateMesh, points: Array[Dictionary], life: float, hue: Color, alpha: float, blaze := 0.0) -> void:
	var walked := PackedFloat32Array([0.0])
	for i: int in range(1, points.size()):
		walked.append(walked[i - 1] + (points[i]["a"] as Vector3).distance_to(points[i - 1]["a"]))
	var total: float = walked[-1]
	var shut := total * maxf(CLOSE * clampf(float(points[-1]["age"]) / life, 0.0, 1.0), HORN * blaze)
	var light := hue.srgb_to_linear()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	mesh.surface_set_color(Color(light.r, light.g, light.b, alpha))
	for i: int in points.size():
		var p := points[i]
		var age := clampf(float(p["age"]) / life, 0.0, 1.0)
		var tip: Vector3 = p["a"]
		var hand: Vector3 = p["b"]
		var full := smoothstep(0.0, total * OPEN, walked[i])
		if shut > 0.01:
			full = minf(full, (total - walked[i]) / shut)
		mesh.surface_set_uv2(Vector2(walked[i], full))
		mesh.surface_set_uv(Vector2(age, 1.0))
		mesh.surface_add_vertex(tip + (tip - hand) * (OVER + 0.30 * blaze))
		mesh.surface_set_uv(Vector2(age, 0.0))
		mesh.surface_add_vertex(hand)
	mesh.surface_end()


static func trail_material(priority: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TRAIL
	mat.render_priority = priority
	return mat


## 휘두르는 동안 칼과 손가락은 베는 적보다 앞에 그린다. 몸은 앞의 적에 비쳐 보이지만 칼은 통째로 가려져, 맞는 순간의 칼날이 사라졌다.
static func raise(rig: HeroRig) -> void:
	if rig._fingers == null:
		return
	var up := rig._attacking() and rig._body.frame >= rig._hit_index - 1
	if rig._fingers.no_depth_test == up:
		return
	rig._fingers.no_depth_test = up
	for part: String in rig._pieces:
		(rig._pieces[part] as Sprite3D).no_depth_test = up
