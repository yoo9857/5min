## 전투의 용사 그림 (docs/DESIGN_HERO_EQUIP.md 6.1): 몸 · 얼굴 · 무기 세 겹.
##   몸   = 프레임 그림 (팔다리가 그려져 있음, 머리 · 무기 없음)
##   얼굴 = 대표 머리 한 장(표정 몇 개)을 프레임마다 목 자리에 (rig frames.N.head) — 모든 프레임에서 얼굴이 같다
##   무기 = 손 자리(rig frames.N main · deg)에 세 토막(EquipPose, 주먹 샌드위치) + 등급 빛 + 휘두르기 궤적 + 끝 번쩍
## 원래 그림에서 머리 앞에 있던 몸(치켜든 주먹 등)은 머리 위 덮개(frames.N.head.over)로 머리 위에 다시 그린다.
## 층(카메라 쪽 거리, equip.layer_gap 배수): 빛 −3 · 무기 뒤 토막 −2 · 손잡이 −1 · 몸 0 · 머리 1 · 덮개 1.5 · 무기 앞 토막 2.5 · 궤적 3 · 번쩍 3.5
## Godot 빌보드는 노드 회전을 버려 무기 · 머리를 기울일 수 없다 → 이 노드가 매 프레임 카메라 방향을 그대로 따르고(직접 빌보드),
## 자식은 빌보드를 끄고 화면 평면 안에서 위치 · 회전만 받는다. SpriteVisual 과 같은 함수(set_base_anim · play_once · face · set_tint · set_alpha)를 가진다.
class_name HeroRig
extends Node3D

const TRAIL_MAX := 48
## 공격 애니메이션을 공격 간격의 이 비율 안에 끝낸다 (공속이 빨라지면 애니메이션도 빨라진다)
const ATTACK_FIT := 0.9
## 프레임 사이를 궤적으로 메울 점 수 (그려진 두 프레임의 칼 사이를 호로 잇는다)
const ARC_STEPS := 7
const FLASH_SEC := 0.16
const Z_GLOW := -3.0
const Z_WEAPON_BACK := -2.0
const Z_GRIP := -1.0
const Z_HEAD := 1.0
const Z_OVER := 1.5
const Z_WEAPON_FRONT := 2.5
const Z_TRAIL := 3.0
const Z_FLASH := 3.5

var grade := Color.WHITE
## 카메라 쪽으로 당기는 거리 (SpriteVisual.pull 과 같은 이유: 경사면 앞쪽 땅이 발을 가리지 않게)
var pull := 0.0
## HeroLook.resolve 결과 (body · dir · rig · weapon_id · held · weapon · type)
var look: Dictionary = {}
var _body: AnimatedSprite3D
var _head: Sprite3D
var _over: Sprite3D
var _head_tex: Dictionary = {}
var _over_tex: Dictionary = {}
var _pieces: Dictionary = {}
var _glow: MeshInstance3D
var _glow_mat: StandardMaterial3D
var _glow_color := Color.WHITE
var _glow_strength := 0.0
var _glow_speed := 2.0
var _trail: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _trail_pts: Array[Dictionary] = []
var _trail_sec := 0.14
var _trail_alpha := 0.75
var _indices: Dictionary = {}
var _events: Dictionary = {}
var _frame_size := Vector2.ONE
var _ps := 0.01
var _wscale := 0.0
var _gap := 0.02
var _flip := false
var _base_anim := &"idle"
var _once_t := 0.0
var _once_anim := &""
var _tint := Color.WHITE
var _alpha := 1.0
var _t := 0.0
var _pose: Dictionary = {}
var _head_pose: Dictionary = {}
var _hit_index := -1
var _hit_done := true
var _trail_key := -1
var _trail_rig: Dictionary = {}
var _flash: MeshInstance3D
var _flash_mat: StandardMaterial3D
var _flash_t := 0.0


## 몸 그림이 없으면 null (호출하는 쪽은 도형으로 대신)
static func create(class_id: String, weapon_id: String, world_height: float) -> HeroRig:
	var l := HeroLook.resolve(class_id, weapon_id)
	if l.is_empty():
		return null
	var data := SpriteVisual.frames_of(str(l["body"]))
	if data.is_empty():
		return null
	var r := HeroRig.new()
	r._build(l, data, world_height)
	return r


func has_weapon() -> bool:
	return not _pieces.is_empty()


## 얼굴 겹이 있나 (머리를 따로 그리는가)
func has_head() -> bool:
	return _head != null


## 무기 종류의 muzzle 이 tip 이면 투사체가 무기 끝에서 나간다
func has_muzzle() -> bool:
	return has_weapon() and str((look.get("type", {}) as Dictionary).get("muzzle", "none")) == "tip"


## 지금 무기 끝의 월드 위치 (무기가 없으면 몸 가운데)
func muzzle_global() -> Vector3:
	var tip: Vector2 = _pose.get("tip", _frame_size * 0.5)
	return to_global(_local(tip, 0.0))


## 무기 끝에서 나가는 탄 색 = 무기 빛 색 (weapons.csv glow)
func muzzle_color() -> Color:
	return Color.from_string(str((look.get("weapon", {}) as Dictionary).get("glow", "")), Projectile.BALL_COLOR)


## 지금 보이는 무기 모습 (EquipPose.solve 결과, 테스트·검증용)
func pose() -> Dictionary:
	return _pose


## 지금 보이는 머리 자리 (EquipPose.head_place 결과, 테스트·검증용)
func head_pose() -> Dictionary:
	return _head_pose


## 공격: 공격 애니메이션 전체(예비 동작 → 휘두르기 → 타격 → 마무리)를 공격 간격 안에 맞춰 재생한다.
## 타격 순간(애니메이션 hit 프레임)은 take_hit() 으로 알린다.
func attack(interval: float) -> void:
	if not _body.sprite_frames.has_animation(&"attack"):
		return
	var length := anim_length(&"attack")
	var speed := maxf(1.0, length / maxf(0.05, interval * ATTACK_FIT))
	play_once(&"attack", length / speed)
	_body.speed_scale = speed
	_hit_index = int((_events.get("attack", {}) as Dictionary).get("hit", -1))
	_hit_done = _hit_index < 0


## 맞았을 때 움찔 (그림에 hit 애니메이션이 있을 때만, 공격 중에는 공격을 끊지 않는다)
func flinch() -> void:
	if _once_anim == &"attack" and _once_t > 0.0:
		return
	if _body.sprite_frames.has_animation(&"hit"):
		play_once(&"hit", maxf(0.15, anim_length(&"hit")))


## 공격 애니메이션에 타격 프레임이 있나 (있으면 투사체를 그때 쏜다)
func has_hit_event() -> bool:
	return (_events.get("attack", {}) as Dictionary).has("hit")


## 이번 공격의 타격 프레임에 막 닿았으면 한 번만 true (무기 끝이 있으면 그 자리에서 번쩍)
func take_hit() -> bool:
	if _hit_done or _body.animation != &"attack" or _body.frame < _hit_index:
		return false
	_hit_done = true
	if has_muzzle():
		_flash_t = FLASH_SEC
	return true


## 애니메이션 한 바퀴 길이 (초, speed_scale 1 기준)
func anim_length(anim: StringName) -> float:
	var frames := _body.sprite_frames
	if frames == null or not frames.has_animation(anim):
		return 0.0
	var total := 0.0
	for i: int in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, i)
	return total / maxf(0.01, frames.get_animation_speed(anim))


func set_base_anim(anim: StringName) -> void:
	if not _body.sprite_frames.has_animation(anim):
		anim = &"idle"
	_base_anim = anim
	if _once_t <= 0.0 and _body.animation != anim:
		_body.play(anim)


func play_once(anim: StringName, sec: float) -> void:
	if not _body.sprite_frames.has_animation(anim):
		return
	_once_t = sec
	_once_anim = anim
	_trail_pts.clear()
	_trail_key = -1
	_body.speed_scale = 1.0
	_body.play(anim)
	_body.frame = 0
	_update_layers()


func face(dir_x: float) -> void:
	if absf(dir_x) > 0.05:
		_flip = dir_x < 0.0
		_body.flip_h = _flip


func set_tint(c: Color) -> void:
	_tint = c
	_apply_tint()


func set_alpha(a: float) -> void:
	_alpha = a
	_apply_tint()


func _build(l: Dictionary, data: Dictionary, world_height: float) -> void:
	look = l
	_indices = data.get("indices", {})
	_events = data.get("events", {})
	_frame_size = Vector2(float(data["frame_w"]), float(data["frame_h"]))
	var content_h := float(data.get("content_h", _frame_size.y))
	_ps = world_height / content_h
	_gap = float(GameDB.bal("equip.layer_gap", 0.02))
	grade = SpriteVisual.world_grade()
	pull = maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0)))
	_body = AnimatedSprite3D.new()
	_body.sprite_frames = data["frames"]
	_body.pixel_size = _ps
	_body.offset = Vector2(0, _frame_size.y * 0.5)
	_flat(_body)
	add_child(_body)
	_body.play(&"idle")
	_build_head()
	var held: Dictionary = look.get("held", {})
	if not held.is_empty():
		_wscale = EquipPose.scale_of(held, look["type"], look["weapon"], content_h, float(GameDB.bal("equip.max_length", 0.9)))
		var tex := HeroLook.held_texture(held)
		for part: String in EquipPose.PARTS:
			var s := Sprite3D.new()
			s.texture = tex
			s.region_enabled = true
			s.pixel_size = _ps * _wscale
			_flat(s)
			add_child(s)
			_pieces[part] = s
		_build_glow(held)
		if bool((look["type"] as Dictionary).get("trail", false)):
			_build_trail()
		if str((look["type"] as Dictionary).get("muzzle", "none")) == "tip":
			_build_flash()
	_apply_tint()
	_update_layers()


func _build_head() -> void:
	var heads: Dictionary = (look["rig"] as Dictionary).get("heads", {})
	if heads.is_empty():
		return
	for variant: String in heads:
		var tex := HeroLook.body_texture(look, str((heads[variant] as Dictionary).get("file", "")))
		if tex != null:
			_head_tex[variant] = tex
	_head = Sprite3D.new()
	_head.pixel_size = _ps
	_flat(_head)
	add_child(_head)
	_over = Sprite3D.new()
	_over.pixel_size = _ps
	_over.offset = Vector2(0, _frame_size.y * 0.5)
	_flat(_over)
	add_child(_over)


static func _flat(s: SpriteBase3D) -> void:
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_glow(held: Dictionary) -> void:
	var g := HeroLook.glow_of(look["weapon"])
	_glow_color = g[0]
	_glow_strength = float(g[1])
	_glow_speed = float(GameDB.bal("equip.glow_pulse", 2.2))
	var tex := HeroLook.glow_texture(held)
	if _glow_strength <= 0.0 or tex == null:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(tex.get_width(), tex.get_height()) * _ps * _wscale
	_glow_mat = _additive()
	_glow_mat.albedo_texture = tex
	quad.material = _glow_mat
	_glow = MeshInstance3D.new()
	_glow.mesh = quad
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)


func _build_trail() -> void:
	_trail_sec = float(GameDB.bal("equip.trail_sec", 0.14))
	_trail_alpha = float(GameDB.bal("equip.trail_alpha", 0.75))
	_trail_mesh = ImmediateMesh.new()
	var mat := _additive()
	mat.vertex_color_use_as_albedo = true
	_trail = MeshInstance3D.new()
	_trail.mesh = _trail_mesh
	_trail.material_override = mat
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	if _glow_color.get_luminance() > 0.95 and _glow_strength <= 0.0:
		_glow_color = Color(1.0, 0.97, 0.85)


func _build_flash() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * _frame_size.y * 0.3 * _ps
	_flash_mat = _additive()
	_flash_mat.albedo_texture = Visuals.shadow_texture()
	quad.material = _flash_mat
	_flash = MeshInstance3D.new()
	_flash.mesh = quad
	_flash.visible = false
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash)


static func _additive() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


func _apply_tint() -> void:
	var m := Color(_tint.r * grade.r, _tint.g * grade.g, _tint.b * grade.b, _alpha)
	for s: SpriteBase3D in [_body, _head, _over]:
		if s != null:
			s.modulate = m
	for part: String in _pieces:
		(_pieces[part] as Sprite3D).modulate = m


## 몸 프레임 px → 이 노드의 화면 평면 좌표 (발밑 = 원점, 위 = +y, 카메라 쪽 = +z)
func _local(p: Vector2, z: float) -> Vector3:
	return Vector3((p.x - _frame_size.x * 0.5) * _ps, (_frame_size.y - p.y) * _ps, z * _gap)


func _frame_number() -> int:
	var nums: Array = _indices.get(String(_body.animation), [])
	return int(nums[_body.frame]) if _body.frame < nums.size() else -1


func _attacking() -> bool:
	return _once_t > 0.0 and _once_anim == &"attack"


func _rig_frame(key: int) -> Dictionary:
	return ((look["rig"] as Dictionary).get("frames", {}) as Dictionary).get(str(key), {})


func _update_layers() -> void:
	var frame := _rig_frame(_frame_number())
	_update_head(frame)
	_update_weapon(frame)


func _update_head(frame: Dictionary) -> void:
	if _head == null:
		return
	var hd: Dictionary = frame.get("head", {})
	var heads: Dictionary = (look["rig"] as Dictionary).get("heads", {})
	_head_pose = EquipPose.head_place(hd, heads.get(str(hd.get("variant", "")), {}), _frame_size, _flip)
	_head.visible = not _head_pose.is_empty() and _head_tex.has(_head_pose.get("variant", ""))
	if _head.visible:
		_head.texture = _head_tex[_head_pose["variant"]]
		_head.flip_h = _flip
		_head.position = _local(_head_pose["center"], Z_HEAD)
		_head.rotation = Vector3(0.0, 0.0, -deg_to_rad(float(_head_pose["deg"])))
		var s := float(_head_pose["scale"])
		_head.scale = Vector3(s, s, 1.0)
	var over_file := str(hd.get("over", ""))
	_over.visible = over_file != ""
	if _over.visible:
		if not _over_tex.has(over_file):
			_over_tex[over_file] = HeroLook.body_texture(look, over_file)
		_over.texture = _over_tex[over_file]
		_over.flip_h = _flip
		_over.position = Vector3(0.0, 0.0, Z_OVER * _gap)


func _update_weapon(frame: Dictionary) -> void:
	if _pieces.is_empty():
		return
	var rig: Dictionary = look["rig"]
	_pose = EquipPose.solve(frame, float(rig.get("fist", 0.0)), look["held"], _wscale, _frame_size, _flip)
	for part: String in _pieces:
		(_pieces[part] as Sprite3D).visible = false
	if _glow != null:
		_glow.visible = not _pose.is_empty()
	if _pose.is_empty():
		return
	for piece: Dictionary in _pose["pieces"]:
		var s: Sprite3D = _pieces[piece["part"]]
		s.visible = true
		s.region_rect = piece["region"]
		s.flip_h = _flip
		var z := Z_GRIP if piece["part"] == "grip" else (Z_WEAPON_BACK if bool(piece["behind"]) else Z_WEAPON_FRONT)
		s.position = _local(piece["center"], z)
		s.rotation = Vector3(0.0, 0.0, -deg_to_rad(float(piece["deg"])))
	if _glow != null:
		_glow.position = _local(_pose["center"], Z_GLOW)
		_glow.rotation = Vector3(0.0, 0.0, -deg_to_rad(float(_pose["deg"])))
		_glow.scale = Vector3(-1.0 if _flip else 1.0, 1.0, 1.0)


func _face_camera() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	global_basis = cam.global_basis.orthonormalized()
	var feet := global_position - position
	position = (cam.global_position - feet).normalized() * pull if pull > 0.0 else Vector3.ZERO


func _update_glow() -> void:
	if _glow_mat == null:
		return
	var pulse := 0.8 + 0.2 * sin(_t * _glow_speed * TAU)
	_glow_mat.albedo_color = Color(_glow_color.r, _glow_color.g, _glow_color.b, _glow_strength * pulse * _alpha)


func _update_trail(delta: float) -> void:
	if _trail == null:
		return
	for p: Dictionary in _trail_pts:
		p["age"] = float(p["age"]) + delta
	var life := _trail_sec
	_trail_pts = _trail_pts.filter(func(p: Dictionary) -> bool: return float(p["age"]) < life)
	if _attacking() and not _pose.is_empty():
		var key := _frame_number()
		if key != _trail_key:
			if _trail_key >= 0:
				_push_arc(_trail_rig, _rig_frame(key))
			_trail_key = key
			_trail_rig = _rig_frame(key)
	_draw_trail(life)


## 앞 프레임의 칼 → 지금 프레임의 칼 사이를 호로 메운다 (그려진 프레임은 몇 장뿐이라 궤적이 끊기지 않게)
func _push_arc(from: Dictionary, to: Dictionary) -> void:
	if from.is_empty() or to.is_empty():
		return
	var a := EquipPose.vec(from.get("main"), Vector2.ZERO)
	var b := EquipPose.vec(to.get("main"), Vector2.ZERO)
	var da := float(from.get("deg", 0.0))
	var turn := wrapf(float(to.get("deg", 0.0)) - da, -180.0, 180.0)
	var step_sec := 1.0 / maxf(1.0, _body.sprite_frames.get_animation_speed(&"attack") * _body.speed_scale)
	var fist := float((look["rig"] as Dictionary).get("fist", 0.0))
	for i: int in range(1, ARC_STEPS + 1):
		var k := float(i) / ARC_STEPS
		var mid := { "main": [lerpf(a.x, b.x, k), lerpf(a.y, b.y, k)], "deg": da + turn * k }
		var pose_k := EquipPose.solve(mid, fist, look["held"], _wscale, _frame_size, _flip)
		_push_sample(pose_k, (1.0 - k) * step_sec)


func _push_sample(p: Dictionary, age: float) -> void:
	if p.is_empty():
		return
	_trail_pts.append({ "a": _local(p["tip"], Z_TRAIL), "b": _local(p["blade"], Z_TRAIL), "age": age })
	if _trail_pts.size() > TRAIL_MAX:
		_trail_pts.pop_front()


func _draw_trail(life: float) -> void:
	_trail_mesh.clear_surfaces()
	if _trail_pts.size() < 2:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p: Dictionary in _trail_pts:
		var k := clampf(1.0 - float(p["age"]) / life, 0.0, 1.0)
		var c := Color(_glow_color.r, _glow_color.g, _glow_color.b, k * k * _trail_alpha * _alpha)
		_trail_mesh.surface_set_color(c)
		_trail_mesh.surface_add_vertex(p["a"])
		_trail_mesh.surface_set_color(Color(c.r, c.g, c.b, 0.0))
		_trail_mesh.surface_add_vertex(p["b"])
	_trail_mesh.surface_end()


func _update_flash(delta: float) -> void:
	if _flash == null:
		return
	_flash_t = maxf(0.0, _flash_t - delta)
	_flash.visible = _flash_t > 0.0 and not _pose.is_empty()
	if not _flash.visible:
		return
	var k := 1.0 - _flash_t / FLASH_SEC
	_flash.position = _local(_pose["tip"], Z_FLASH)
	_flash.scale = Vector3.ONE * lerpf(0.5, 1.5, k)
	_flash_mat.albedo_color = Color(_glow_color.r, _glow_color.g, _glow_color.b, (1.0 - k) * _alpha)


func _process(delta: float) -> void:
	_t += delta
	_face_camera()
	if _once_t > 0.0:
		_once_t -= delta
		if _once_t <= 0.0:
			_once_anim = &""
			_body.play(_base_anim)
	_update_layers()
	_update_glow()
	_update_trail(delta)
	_update_flash(delta)
