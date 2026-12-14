## 전투의 용사 그림 (docs/DESIGN_HERO_EQUIP.md 6.1): 몸 · 얼굴 · 무기 세 겹.
##   몸   = 프레임 그림 (팔다리가 그려져 있음, 머리 · 무기 없음)
##   얼굴 = 대표 머리 한 장(표정 몇 개)을 프레임마다 목 자리에 (rig frames.N.head) — 모든 프레임에서 얼굴이 같다
##   무기 = 손을 축으로 회전하는 한 장. 주먹 앞뒤 가림이 필요한 원화만 EquipPose에서 영역을 나눈다.
## 원래 그림에서 머리 앞에 있던 몸(치켜든 주먹 등)은 머리 위 덮개(frames.N.head.over)로 머리 위에 다시 그린다.
## 층은 EquipPose.LAYER_* 순서다. 궤적은 얼굴 뒤에, 번쩍임은 맨 앞에 둔다.
## Godot 빌보드는 노드 회전을 버려 무기 · 머리를 기울일 수 없다 → 이 노드가 매 프레임 카메라 방향을 그대로 따르고(직접 빌보드),
## 자식은 빌보드를 끄고 화면 평면 안에서 위치 · 회전만 받는다. SpriteVisual 과 같은 함수(set_base_anim · play_once · face · set_tint · set_alpha)를 가진다.
class_name HeroRig
extends Node3D

const TRAIL_MAX := 48
## 공격 애니메이션을 공격 간격의 이 비율 안에 끝낸다 (공속이 빨라지면 애니메이션도 빨라진다)
const ATTACK_FIT := 0.9
const REDIRECT_SEC := 0.085
## 프레임 사이를 궤적으로 메울 점 수 (그려진 두 프레임의 칼 사이를 호로 잇는다)
const ARC_STEPS := 7
const FLASH_SEC := 0.16
const Z_FLASH := 3.5
## 전투 용사의 모든 겹이 전장과 설치 표시(우선순위 2) 앞에 오게 한다. 가장 뒤의 빛은 16 - 3 × 4 = 4.
const BODY_PRIORITY := 16
const LAYER_STEPS := 4
const RIM_FADE := 0.3

var grade := Color.WHITE
## 카메라 쪽으로 당기는 거리 (SpriteVisual.pull 과 같은 이유: 경사면 앞쪽 땅이 발을 가리지 않게)
var pull := 0.0
## HeroLook.resolve 결과 (body · dir · rig · weapon_id · held · weapon · type)
var look: Dictionary = {}
var _stance: Node3D
var _body: AnimatedSprite3D
var _body_texture: Texture2D
var _head: Sprite3D
var _over: Sprite3D
var _head_tex: Dictionary = {}
var _over_tex: Dictionary = {}
var _pieces: Dictionary = {}
var _arm: Array[Sprite3D] = []
var _arm_rims: Array[ShaderMaterial] = []
var _turn_body: Sprite3D
var _entry: Dictionary = {}
var _redirect_from: Dictionary = {}
var _redirect_duration := 0.0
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
var _fixed_art := false
var _current_frame: Dictionary = {}
## 그림 내용 높이 (월드)
var _height := 1.0
## 머리 위 체력 막대의 바닥 (월드, 발밑 기준): 대기 첫 프레임 머리 그림의 꼭대기
var _top := 1.0
var _ps := 0.01
## 대기 숨쉬기: 몸 세로 배율 (1 = 그대로). 대기 그림 한 장을 발밑 기준으로 늘였다 줄이고 머리 · 무기는 따라 올라간다
## (AI 로 숨쉬는 그림을 여러 장 뽑으면 옷 색 · 다리 크기가 장마다 흔들려서 그림 대신 이걸로)
var _breath := 1.0
var _breath_on := 0.0
var _breath_amp := 0.0
var _breath_sec := 2.4
var _wscale := 0.0
var _gap := 0.02
var _flip := false
## 마지막으로 바라본 화면 방향 (처음 = 오른쪽 아래, 원본 대기 그림 방향)
var _facing := Vector2(1.0, 1.0).normalized()
var _base_anim := &"idle"
var _base_flip := false
var _base_speed := 1.0
var _stride_speed := 0.0
var _resume_frame := -1
var _resume_progress := 0.0
var _once_t := 0.0
var _once_anim := &""
var _tint := Color.WHITE
var _alpha := 1.0
var _t := 0.0
var _pose: Dictionary = {}
var _head_pose: Dictionary = {}
var _hit_index := -1
var _hit_done := true
var _hit_tip := Vector3.INF
var _trail_key := -1
var _trail_rig: Dictionary = {}
var _trail_phase := 0.0
var _flash: MeshInstance3D
var _flash_mat: StandardMaterial3D
var _flash_t := 0.0
var _rim_t := 0.0
var _rim_strength := 0.0
var _rim_frame := -1
var _body_rim: ShaderMaterial
var _head_rim: ShaderMaterial
var _portrait := false
var _running := false
var _step := 0.0
var _recoil := 0.0
var _attack_flip := false


## 몸 세트가 없는 용사도 같은 전투용 겹에 전신 초상 한 장을 올린다. 둘 다 없을 때만 도형으로 대신한다.
static func create(class_id: String, weapon_id: String, world_height: float) -> HeroRig:
	var l := HeroLook.resolve(class_id, weapon_id)
	if l.is_empty():
		var portrait := HeroLook.portrait(class_id)
		if portrait == null:
			return null
		var single := HeroRig.new()
		single._build_portrait(portrait, world_height)
		return single
	var r := HeroRig.new()
	r._build(l, SpriteVisual.frames_of(str(l["body"])), world_height)
	return r


## 규격 초상은 발을 원점에 맞추고, 카드보다 작게 그리는 전장에서만 윤곽을 부드럽게 한다.
func _build_portrait(tex: Texture2D, world_height: float) -> void:
	_portrait = true
	var bounds := Rect2i(Vector2i.ZERO, Vector2i(tex.get_size()))
	var image := tex.get_image()
	if image != null and not image.is_empty():
		var ink := image.get_used_rect()
		if ink.has_area():
			bounds = ink
	var frames := SpriteFrames.new()
	frames.add_animation(&"idle")
	frames.add_frame(&"idle", tex)
	_build({ "rig": {} }, { "frames": frames, "indices": { "idle": [0] }, "frame_w": tex.get_width(),
			"frame_h": tex.get_height(), "content_h": (bounds.size.y + tex.get_height()) * 0.5,
			"baseline": bounds.end.y }, world_height)
	_top = bounds.size.y * _ps
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/entities/hero_portrait.gdshader")
	mat.render_priority = BODY_PRIORITY
	mat.set_shader_parameter("portrait", tex)
	_body.material_override = mat


func has_weapon() -> bool:
	return not _pieces.is_empty()


## 얼굴 겹이 있나 (머리를 따로 그리는가)
func has_head() -> bool:
	return _head != null


## 무기 종류의 muzzle 이 tip 이면 투사체가 무기 끝에서 나간다
func has_muzzle() -> bool:
	return has_weapon() and str((look.get("type", {}) as Dictionary).get("muzzle", "none")) == "tip"


## 지금 무기 끝의 월드 위치 (무기가 없으면 몸 가운데)
func muzzle_global(at_hit := false) -> Vector3:
	if at_hit and _hit_tip.is_finite():
		return to_global(_hit_tip)
	var tip: Vector2 = _pose.get("tip", _frame_size * 0.5)
	return _stance.to_global(_weapon_local(tip, 0.0))


## 무기 끝에서 나가는 탄 색 = 무기 빛 색 (weapons.csv glow)
func muzzle_color() -> Color:
	return Color.from_string(str((look.get("weapon", {}) as Dictionary).get("glow", "")), Projectile.BALL_COLOR)


## 그림 꼭대기에서 gap(월드)만큼 위 — 화면 평면 기준이라 카메라가 내려다봐도 머리 위에 온다
## (월드 위쪽으로 키만큼 올린 점은 기울어진 그림의 꼭대기보다 화면에서 낮아 체력 막대가 머리를 가로질렀다)
func top_global(gap: float) -> Vector3:
	return to_global(Vector3(0.0, _top + gap, 0.0))


## 지금 보이는 무기 모습 (EquipPose.solve 결과, 테스트·검증용)
func pose() -> Dictionary:
	return _pose


## 지금 보이는 머리 자리 (EquipPose.head_place 결과, 테스트·검증용)
func head_pose() -> Dictionary:
	return _head_pose


## 공격: 공격 애니메이션 전체(예비 동작 → 휘두르기 → 타격 → 마무리)를 공격 간격 안에 맞춰 재생한다.
## 타격 순간(애니메이션 hit 프레임)은 take_hit() 으로 알린다.
func attack(interval: float, aim := Vector2.ZERO) -> void:
	_rim_t = interval + RIM_FADE
	if _portrait:
		_attack_flip = aim.x < 0.0 if absf(aim.x) > 0.05 else _flip
		_recoil = minf(interval, FLASH_SEC)
		return
	var view := _resolve(&"attack", aim)
	var anim: StringName = view["anim"]
	if not _same_motion(anim, &"attack"):
		return
	var length := anim_length(anim)
	var speed := maxf(1.0, length / maxf(0.05, interval * ATTACK_FIT))
	_start_once(view, length / speed, speed)
	if _same_motion(_base_anim, &"idle") and aim.length() > 0.05:
		face_dir(aim)
		set_base_anim(&"idle")


## 맞았을 때 움찔 (그림에 hit 애니메이션이 있을 때만, 공격 중에는 공격을 끊지 않는다)
func flinch() -> void:
	if _attacking():
		return
	if _body.sprite_frames.has_animation(&"hit"):
		play_once(&"hit", maxf(0.15, anim_length(&"hit")))


## 공격 애니메이션에 타격 프레임이 있나 (있으면 투사체를 그때 쏜다)
func has_hit_event() -> bool:
	if _attacking():
		return _hit_index >= 0
	var anim: StringName = _resolve(&"attack")["anim"]
	return _same_motion(anim, &"attack") and (_events.get(String(anim), {}) as Dictionary).has("hit")


## 화면 갱신과 물리 틱 사이에 손이 돌아와도 발사 위치는 적중 키에 남겨 둔다.
func _remember_hit() -> void:
	if _hit_done or _hit_tip.is_finite() or not _same_motion(_body.animation, &"attack"):
		return
	var nums: Array = _indices[String(_body.animation)]
	var rig: Dictionary = look["rig"]
	var contact := EquipPose.frame_at(rig, nums, _hit_index, 0.0, _entry)
	var pose_at_hit := EquipPose.solve(contact, float(rig.get("fist", 0.0)), look.get("held", {}), _wscale, _frame_size, _flip)
	var hand: Vector2 = pose_at_hit.get("grip", _frame_size * 0.5)
	var tip: Vector2 = pose_at_hit.get("tip", hand)
	_hit_tip = _local(hand, 0.0) + Vector3(tip.x - hand.x, hand.y - tip.y, 0.0) * _ps


## 이번 공격의 타격 프레임에 막 닿았으면 한 번만 true (무기 끝이 있으면 그 자리에서 번쩍)
func take_hit() -> bool:
	if _hit_done:
		return false
	if _body.frame >= _hit_index:
		_remember_hit()
	if not _hit_tip.is_finite():
		return false
	_hit_done = true
	if _flash != null:
		_flash.position = _hit_tip + Vector3.BACK * Z_FLASH * _gap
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


## 방향마다 그림이 따로 있을 수 있는 동작 (↘ 방향 그림은 접미사 없이 그 이름 그대로, 나머지는 _<방향>)
const DIRECTIONAL: Array[StringName] = [&"idle", &"run", &"attack"]


## 화면 방향 v(x 오른쪽, y 아래 = 월드 x · z)의 동작 그림 이름. 돌려줌 { anim, flip, alt, alt_flip }:
## anim = 그 방향을 직접 그린 그림, alt = 없을 때 반대쪽 그림을 뒤집어 대신 (뒤집으면 무기 든 손이 바뀌므로 직접 그린 쪽이 먼저).
## 둘 다 없으면 호출하는 쪽이 기본 그림(↘, 접미사 없는 이름)으로
static func dir_anims(base: StringName, v: Vector2) -> Dictionary:
	var sector := posmod(roundi(atan2(v.y, v.x) / (PI / 4.0)), 8)
	var table: Array = [["right", "right", false], ["", "", false], ["down", "down", false], ["down_left", "", true],
			["left", "right", true], ["up_left", "up_right", true], ["up", "up", false], ["up_right", "up_right", false]]
	var row: Array = table[sector]
	return { "anim": _dir_name(base, row[0]), "flip": false, "alt": _dir_name(base, row[1]), "alt_flip": bool(row[2]) }


static func _dir_name(base: StringName, suffix: String) -> StringName:
	return base if suffix == "" else StringName("%s_%s" % [base, suffix])


## 이동 방향은 계속 기억하되 재생 중인 공격의 몸 · 얼굴 · 무기 방향은 바꾸지 않는다.
func face_dir(v: Vector2) -> void:
	if v.length() > 0.05:
		_facing = v.normalized()
		if _portrait and absf(v.x) > 0.05:
			_flip = v.x < 0.0


## 방향 그림과 뒤집기를 함께 고른다. 실제 적용은 그 동작을 시작할 때만 한다.
func _resolve(anim: StringName, aim := Vector2.ZERO) -> Dictionary:
	var flip := _flip
	if anim in DIRECTIONAL:
		var facing := aim.normalized() if aim.length() > 0.05 else _facing
		var d := dir_anims(anim, facing)
		if _body.sprite_frames.has_animation(d["anim"]):
			return d
		if _body.sprite_frames.has_animation(d["alt"]):
			return { "anim": d["alt"], "flip": d["alt_flip"] }
		flip = facing.x < -0.05
	return { "anim": anim if _body.sprite_frames.has_animation(anim) else &"idle", "flip": flip }


func _set_flip(flip: bool) -> void:
	var changed := _flip != flip
	_flip = flip
	_body.flip_h = flip
	if changed:
		_update_layers()


func set_base_anim(anim: StringName, travel_speed := -1.0) -> void:
	if _portrait:
		_running = anim == &"run"
		return
	var view := _resolve(anim)
	var recovering := _current_frame.has("recovery") and float(_current_frame.get("slash", 0.0)) == 0.0
	var releasing := _current_frame.has("joints") and not _current_frame.has("slash") and _body.frame >= _hit_index
	if _attacking() and _base_anim != view["anim"] and (recovering or releasing):
		if _redirect_from.is_empty():
			_once_t = maxf(_once_t, REDIRECT_SEC)
		_redirect_duration = _once_t
		_redirect_from = _current_frame
	if _resume_frame >= 0 and not _same_motion(_base_anim, view["anim"]):
		_resume_frame = -1
	_base_anim = view["anim"]
	_base_flip = view["flip"]
	_base_speed = 1.0
	if anim == &"run" and travel_speed >= 0.0 and _stride_speed > 0.0:
		_base_speed = clampf(travel_speed / _stride_speed, 0.45, 1.65)
	if _once_t > 0.0:
		return
	_body.speed_scale = _base_speed
	_set_flip(_base_flip)
	if _body.animation != _base_anim:
		_play_keep_phase(_base_anim)


## 같은 동작의 다른 방향(run → run_up 등)으로 바뀌면 걸음 위치를 이어 간다 — 처음부터 다시 틀면 방향이 바뀔 때마다 같은 장면이 되풀이된다
func _play_keep_phase(anim: StringName) -> void:
	var prev := _body.animation
	var keep := _same_motion(prev, anim) and _body.is_playing()
	var idx := _body.frame
	var prog := _body.frame_progress
	_body.play(anim)
	if keep:
		_body.set_frame_and_progress(idx % maxi(1, _body.sprite_frames.get_frame_count(anim)), prog)


static func _same_motion(a: StringName, b: StringName) -> bool:
	return str(a).get_slice("_", 0) == str(b).get_slice("_", 0)


func play_once(anim: StringName, sec: float) -> void:
	if not _body.sprite_frames.has_animation(anim):
		return
	_start_once(_resolve(anim), sec, 1.0)


func _start_once(view: Dictionary, sec: float, speed: float) -> void:
	_entry = _endpoint(_current_frame)
	_redirect_from = {}
	if _once_t <= 0.0 and _same_motion(_body.animation, &"run"):
		_resume_frame = _body.frame
		_resume_progress = _body.frame_progress
	_once_t = sec
	_once_anim = view["anim"]
	_set_flip(view["flip"])
	_hit_index = int((_events.get(String(_once_anim), {}) as Dictionary).get("hit", -1))
	_hit_done = _hit_index < 0
	_hit_tip = Vector3.INF
	_trail_pts.clear()
	_trail_key = -1
	_trail_phase = 0.0
	_trail_rig = {}
	_body.speed_scale = speed
	_body.play(_once_anim)
	_body.set_frame_and_progress(0, 0.0)
	_update_layers()


func face(dir_x: float) -> void:
	face_dir(Vector2(dir_x, 0.0))


func set_tint(c: Color) -> void:
	_tint = c
	_apply_tint()


func set_alpha(a: float) -> void:
	_alpha = a
	_apply_tint()


func _build(l: Dictionary, data: Dictionary, world_height: float) -> void:
	look = l
	_fixed_art = (look["rig"] as Dictionary).has("anchors")
	_indices = data.get("indices", {})
	_events = data.get("events", {})
	_frame_size = Vector2(float(data["frame_w"]), float(data["frame_h"]))
	var content_h := float(data.get("content_h", _frame_size.y))
	_height = world_height
	_top = world_height
	_ps = world_height / content_h
	_gap = float(GameDB.bal("equip.layer_gap", 0.02))
	_breath_amp = float(GameDB.bal("visual.hero_breath_amp", 0.0))
	_breath_sec = maxf(0.2, float(GameDB.bal("visual.hero_breath_sec", 2.4)))
	grade = SpriteVisual.world_grade()
	pull = maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0)))
	_stance = Node3D.new()
	add_child(_stance)
	_body = AnimatedSprite3D.new()
	_body.process_priority = process_priority - 1
	_body.sprite_frames = data["frames"]
	if _body.sprite_frames.has_animation(&"run"):
		_stride_speed = float(data.get("travel_px", 0.0)) * _ps * _body.sprite_frames.get_animation_speed(&"run")
	_body.pixel_size = _ps
	_body.offset = Vector2(0, float(data.get("baseline", _frame_size.y)) - _frame_size.y * 0.5)
	_flat(_body)
	_stance.add_child(_body)
	_body_rim = _rim(_body.offset.y * _ps)
	_body.frame_changed.connect(_update_layers)
	_body.animation_changed.connect(_update_layers)
	_body.play(&"idle")
	_build_head()
	if not (look["rig"] as Dictionary).get("arm", {}).is_empty():
		_turn_body = Sprite3D.new()
		_flat(_turn_body)
		_turn_body.hide()
		_stance.add_child(_turn_body)
		for name_part: String in HeroArm.LINKS:
			var link := Sprite3D.new()
			link.texture = HeroLook.body_texture(look, name_part + ".png")
			link.pixel_size = _ps
			_flat(link)
			var rim := _rim(0.0)
			rim.set_shader_parameter("frame", link.texture)
			_arm_rims.append(rim)
			_stance.add_child(link)
			_arm.append(link)
	var held: Dictionary = look.get("held", {})
	if not held.is_empty():
		_wscale = EquipPose.scale_of(held, look["type"], look["weapon"], content_h, float(GameDB.bal("equip.max_length", 0.9)))
		var tex := HeroLook.held_texture(held)
		for part: String in EquipPose.parts_of(held):
			var s := Sprite3D.new()
			s.texture = tex
			s.pixel_size = _ps * _wscale
			_flat(s)
			_stance.add_child(s)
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
	_flat(_head, EquipPose.LAYER_HEAD)
	_stance.add_child(_head)
	_head_rim = _rim(0.0)
	_over = Sprite3D.new()
	_over.pixel_size = _ps
	_over.offset = Vector2(0, _frame_size.y * 0.5)
	_flat(_over, EquipPose.LAYER_OVER)
	_stance.add_child(_over)
	_top = _idle_head_top(heads)


## 대기 첫 프레임 머리 그림의 꼭대기 (월드 높이). 시트 전체 높이는 칼을 치켜든 프레임까지 담아 막대가 붕 뜨고,
## 프레임마다 머리를 따라가면 막대가 출렁인다 → 대기 자세 한 장으로 고정
func _idle_head_top(heads: Dictionary) -> float:
	var nums: Array = _indices.get("idle", [])
	if nums.is_empty():
		return _height
	var hd: Dictionary = EquipPose.frame_at(look["rig"], nums, 0, 0.0).get("head", {})
	var meta: Dictionary = heads.get(str(hd.get("variant", "")), {})
	var place := EquipPose.head_place(hd, meta, _frame_size, false)
	if place.is_empty():
		return _height
	var half_h := EquipPose.vec(meta.get("size"), Vector2.ZERO).y * float(place["scale"]) * 0.5
	return _local((place["center"] as Vector2) - Vector2(0.0, half_h), 0.0).y


## 적 무리가 앞을 지나도 용사 한 명의 윤곽이 남도록, 거리 대신 로비와 같은 1/4 겹 단위로 정렬한다.
static func _priority(layer: float) -> int:
	return BODY_PRIORITY + roundi(layer * LAYER_STEPS)


static func _rim(center: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/entities/hero_rim.gdshader")
	mat.render_priority = _priority(EquipPose.LAYER_GLOW) - 1
	mat.set_shader_parameter("center", center)
	return mat


## 교전 중에만 청록빛 가장자리를 몸과 얼굴 뒤에 그린다. 머리가 바뀌는 프레임까지 같이 따른다.
func _update_rim(delta: float) -> void:
	if _rim_t <= 0.0:
		return
	_rim_t = maxf(0.0, _rim_t - delta)
	var strength := 0.82 * smoothstep(0.0, RIM_FADE, _rim_t) * _alpha
	if strength == _rim_strength:
		return
	if (strength > 0.0) != (_rim_strength > 0.0):
		_body.material_overlay = _body_rim if strength > 0.0 else null
		if _head != null:
			_head.material_overlay = _head_rim if strength > 0.0 else null
		for i: int in _arm.size():
			_arm[i].material_overlay = _arm_rims[i] if strength > 0.0 else null
	_rim_strength = strength
	_body_rim.set_shader_parameter("strength", strength)
	for rim: ShaderMaterial in _arm_rims:
		rim.set_shader_parameter("strength", strength)
	if _head != null:
		_head_rim.set_shader_parameter("strength", strength)


static func _flat(s: SpriteBase3D, layer := 0.0) -> void:
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.no_depth_test = true
	s.render_priority = _priority(layer)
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
	_glow_mat = _additive(EquipPose.LAYER_GLOW)
	_glow_mat.albedo_texture = tex
	quad.material = _glow_mat
	_glow = MeshInstance3D.new()
	_glow.mesh = quad
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stance.add_child(_glow)


func _build_trail() -> void:
	_trail_sec = float(GameDB.bal("equip.trail_sec", 0.14))
	_trail_alpha = float(GameDB.bal("equip.trail_alpha", 0.75))
	_trail_mesh = ImmediateMesh.new()
	var mat := _additive(EquipPose.LAYER_TRAIL)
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
	_flash_mat = _additive(Z_FLASH)
	_flash_mat.albedo_texture = Visuals.shadow_texture()
	quad.material = _flash_mat
	_flash = MeshInstance3D.new()
	_flash.mesh = quad
	_flash.visible = false
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash)


static func _additive(layer: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.no_depth_test = true
	m.render_priority = _priority(layer)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


func _apply_tint() -> void:
	var m := Color(_tint.r * grade.r, _tint.g * grade.g, _tint.b * grade.b, _alpha)
	for s: SpriteBase3D in [_body, _head, _over, _turn_body]:
		if s != null:
			s.modulate = m
	for part: String in _pieces:
		(_pieces[part] as Sprite3D).modulate = m
	for link: Sprite3D in _arm:
		link.modulate = m


## 몸 프레임 px → 이 노드의 화면 평면 좌표 (발밑 = 원점, 위 = +y, 카메라 쪽 = +z)
func _local(p: Vector2, z: float) -> Vector3:
	return Vector3((p.x - _frame_size.x * 0.5) * _ps, (_frame_size.y - p.y) * _ps * _breath, z * _gap)


## 호흡은 손 위치만 옮긴다. 장비 자체를 늘이지 않아야 분리된 영역과 발사광도 제자리에 남는다.
func _weapon_local(p: Vector2, z: float) -> Vector3:
	var hand: Vector2 = _pose.get("grip", p)
	return _local(hand, z) + Vector3(p.x - hand.x, hand.y - p.y, 0.0) * _ps


## 대기 중일 때만 숨쉰다 (달리기 · 공격으로 바뀌면 부드럽게 멈춤). 늘이기만 해서 발은 땅에 붙어 있다
func _update_breath(delta: float) -> void:
	var idle := String(_body.animation).begins_with("idle") and _once_t <= 0.0
	_breath_on = move_toward(_breath_on, 1.0 if idle else 0.0, delta * 4.0)
	_breath = 1.0 + _breath_amp * _breath_on * (0.5 - 0.5 * cos(TAU * _t / _breath_sec))
	_body.scale = Vector3(1.0, _breath, 1.0)
	if _over != null:
		_over.scale = Vector3(1.0, _breath, 1.0)


## 한 장 그림은 발을 축으로 조금만 기울인다. 이동과 발사 반동은 용사 위치와 공격 시각을 바꾸지 않는다.
func _update_portrait(delta: float) -> void:
	_recoil = maxf(0.0, _recoil - delta)
	_body.flip_h = _attack_flip if _recoil > 0.0 else _flip
	_step = fmod(_step + delta * 14.0, TAU) if _running else 0.0
	var stride := sin(_step)
	var side := -1.0 if _body.flip_h else 1.0
	_body.position.y = _height * 0.025 * absf(stride)
	_body.rotation.z = stride * 0.035 + side * 0.085 * smoothstep(0.0, FLASH_SEC, _recoil)


## 지금 숨쉬기 배율 (테스트·검증용)
func breath() -> float:
	return _breath


func _frame_number() -> int:
	var nums: Array = _indices.get(String(_body.animation), [])
	return int(nums[_body.frame]) if _body.frame < nums.size() else -1


func _attacking() -> bool:
	return _once_t > 0.0 and _same_motion(_once_anim, &"attack")


func _rig_frame(key: int) -> Dictionary:
	return ((look["rig"] as Dictionary).get("frames", {}) as Dictionary).get(str(key), {})


## 실제로 이어지는 걸음의 방향에서 팔을 떼어 그린 준비 자세와 어깨를 찾는다.
func _endpoint(frame: Dictionary) -> Dictionary:
	if _arm.is_empty() or frame.is_empty():
		return frame
	var name_base := String(_base_anim)
	var anim := "attack" + name_base.trim_prefix(name_base.get_slice("_", 0))
	var keys: Array = _indices.get(anim, [])
	if keys.is_empty():
		return frame
	var result := frame.duplicate()
	result["socket"] = _rig_frame(int(keys.front()))
	result["turn_anim"] = anim
	if _same_motion(_base_anim, &"run") and not frame.has("joints"):
		result["reference"] = _rig_frame(int(_indices[name_base][0]))
	return result


## 서로 반대인 두 방향과 그 사이에 거쳐 갈 방향. 회수 시에는 같은 길로 돌아간다.
const HALF_TURNS := [
	[&"attack_left", &"attack_right", &"attack_down"],
	[&"attack_up", &"attack_down", &"attack_right"],
	[&"attack_up_left", &"attack", &"attack_down_left"],
	[&"attack_up_right", &"attack_down_left", &"attack"],
]


## 재생 시계와 타격 이벤트는 원래 공격에 두고 옆모습·정면의 앞뒤 가림만 고른다.
func _turn(frame: Dictionary, resume: Dictionary, index: int) -> int:
	if _turn_body == null:
		return index
	var endpoint := _entry if frame.has("windup") else resume
	if not _redirect_from.is_empty() and _once_t > _redirect_duration * 0.5:
		endpoint = _redirect_from
	var turning := bool(frame.get("reverse", false)) and endpoint.has("turn_anim")
	var amount := float(frame.get("turn_amount", 1.0))
	var anim: StringName = endpoint.get("turn_anim", &"")
	if amount > 0.21 and amount < 0.59 and _redirect_from.is_empty():
		for path: Array in HALF_TURNS:
			if (anim == path[0] and _body.animation == path[1]) or (anim == path[1] and _body.animation == path[0]):
				anim = path[2]
				turning = true
				break
	_turn_body.visible = turning
	_body.visible = not turning
	if not turning:
		return index
	var tex := _body.sprite_frames.get_frame_texture(anim, 0)
	_turn_body.texture = tex
	_turn_body.scale = _body.scale
	_turn_body.pixel_size = _ps * _frame_size.y / tex.get_height()
	_turn_body.offset = Vector2(0.0, tex.get_height() * 0.5)
	var socket := _rig_frame(int(_indices[anim][0]))
	frame["turn_anim"] = anim
	frame["socket"] = socket
	frame["head"] = socket.get("head", {})
	frame["arm_back"] = socket.get("arm_back", false)
	frame["behind"] = socket.get("behind", false)
	frame["layer"] = socket.get("layer", "front")
	frame["tail_behind"] = socket.get("tail_behind", false)
	if frame.get("weapon_flip", false) != socket.get("weapon_flip", false):
		var bias := float(look["rig"]["arm"]["bias"])
		frame["deg"] += -2.0 * bias if frame["weapon_flip"] else 2.0 * bias
		frame["weapon_flip"] = socket.get("weapon_flip", false)
	return int(_indices[anim][0])


func _update_layers() -> void:
	var index := _frame_number()
	if not _portrait and index >= 0:
		var tex := _body.sprite_frames.get_frame_texture(_body.animation, _body.frame)
		if _body_texture != tex:
			_body_texture = tex
			_body.pixel_size = _ps * _frame_size.y / tex.get_height()
			_body.offset = Vector2(0.0, tex.get_height() * 0.5)
	var nums: Array = _indices.get(String(_body.animation), [])
	var resume := {}
	if _attacking() and _body.frame >= _hit_index:
		var base: Array = _indices.get(String(_base_anim), [])
		if not base.is_empty():
			resume = _endpoint(_rig_frame(int(base[maxi(0, _resume_frame) % base.size()])))
	_current_frame = EquipPose.frame_at(look["rig"], nums, _body.frame, _body.frame_progress, _entry, resume)
	if not _redirect_from.is_empty() and not resume.is_empty():
		var progress := 1.0 - _once_t / _redirect_duration
		_current_frame = EquipPose.redirect(look["rig"]["arm"], _current_frame, _redirect_from, resume, progress)
	var frame := _current_frame
	_stance.rotation.z = float(frame.get("lean", 0.0)) * (1.0 if _flip else -1.0)
	index = _turn(frame, resume, index)
	_update_head(frame)
	if _trail != null:
		var layer := EquipPose.LAYER_TRAIL if _head != null and _head.visible else EquipPose.LAYER_TRAIL_BACK
		_trail.material_override.render_priority = _priority(layer)
	_update_weapon(frame)
	_update_arm(frame)
	if _rim_t > 0.0 and index >= 0 and _rim_frame != index:
		_rim_frame = index
		var region := Vector4(0.0, 0.0, 1.0, 1.0)
		var source := _turn_body.texture if _turn_body != null and _turn_body.visible else _body_texture
		if source is AtlasTexture:
			var part := source as AtlasTexture
			source = part.atlas
			var start := part.region.position / source.get_size()
			var extent := part.region.size / source.get_size()
			region = Vector4(start.x, start.y, extent.x, extent.y)
		_body_rim.set_shader_parameter("frame", source)
		_body_rim.set_shader_parameter("cell", region)
		if _head != null and _head.visible:
			_head_rim.set_shader_parameter("frame", _head.texture)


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
		_head.position = _local(_head_pose["center"], EquipPose.LAYER_HEAD)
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
		_over.position = Vector3(0.0, 0.0, EquipPose.LAYER_OVER * _gap)


func _update_arm(frame: Dictionary) -> void:
	if _arm.is_empty():
		return
	var links := HeroArm.solve(look["rig"]["arm"], frame, _frame_size, _flip)
	for i: int in _arm.size():
		var sprite := _arm[i]
		sprite.visible = not links.is_empty()
		if not sprite.visible:
			continue
		var link := links[i]
		var layer := float(link["layer"])
		sprite.render_priority = _priority(layer)
		sprite.flip_v = link["flip_v"]
		sprite.position = _weapon_local(link["center"], layer)
		sprite.rotation.z = -float(link["angle"])
		sprite.scale = Vector3(float(link["scale"]), 1.0, 1.0)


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
	var p: Transform2D = _pose.get("projection", Transform2D.IDENTITY)
	var project := Basis(Vector3(p.x.x, -p.x.y, 0.0), Vector3(-p.y.x, p.y.y, 0.0), Vector3.BACK)
	var rotation_basis := project * Basis(Vector3.BACK, -deg_to_rad(float(_pose["deg"])))
	for piece: Dictionary in _pose["pieces"]:
		var s: Sprite3D = _pieces[piece["part"]]
		s.visible = true
		s.region_enabled = piece["region"] != Rect2(Vector2.ZERO, s.texture.get_size())
		s.region_rect = piece["region"]
		s.flip_h = _pose["flip"]
		var z := EquipPose.layer_of(piece, frame)
		s.render_priority = _priority(z)
		s.position = _weapon_local(piece["center"], z)
		s.basis = rotation_basis
	if _glow != null:
		_glow.position = _weapon_local(_pose["center"], EquipPose.LAYER_GLOW)
		_glow.basis = rotation_basis.scaled_local(Vector3(-1.0 if _pose["flip"] else 1.0, 1.0, 1.0))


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
		if _current_frame.has("shoulder"):
			_sample_swing()
		elif key != _trail_key:
			if _trail_key >= 0:
				_push_arc(_trail_rig, _rig_frame(key))
			_trail_key = key
			_trail_rig = _rig_frame(key)
	_draw_trail(life)


## 실제 관절 궤도에서 원화 키 사이도 다시 계산한다. 회수 중에는 새 점을 찍지 않는다.
## 빠른 공격이 한 번의 화면 갱신에서 적중점을 지나도 그 지점을 반드시 포함한다.
func _sample_swing() -> void:
	var phase := _body.frame + _body.frame_progress
	var limit := _hit_index + (1 if _current_frame.has("slash") else 0)
	var start := maxf(_trail_phase, _hit_index - 1)
	var end := minf(phase, limit)
	_trail_phase = phase
	if end <= start:
		return
	var nums: Array = _indices[String(_body.animation)]
	var frames := _body.sprite_frames
	var fps := maxf(0.01, frames.get_animation_speed(_body.animation) * _body.speed_scale)
	var rig: Dictionary = look["rig"]
	var fist := float(rig.get("fist", 0.0))
	var age := _body.frame_progress * frames.get_frame_duration(_body.animation, _body.frame) / fps
	for i: int in range(floori(start), _body.frame):
		age += frames.get_frame_duration(_body.animation, i) / fps
	for i: int in range(floori(start), ceili(end)):
		var duration := frames.get_frame_duration(_body.animation, i) / fps
		var hi := minf(end - i, 1.0)
		var lo := maxf(start - i, 0.0)
		var steps := ceili((hi - lo) * 12.0)
		for j: int in range(1, steps + 1):
			var u := lerpf(lo, hi, float(j) / steps)
			var key := EquipPose.frame_at(rig, nums, i, u, _entry)
			var sample := EquipPose.solve(key, fist, look["held"], _wscale, _frame_size, _flip)
			var lean := float(key.get("lean", 0.0)) * (1.0 if _flip else -1.0)
			_push_sample(sample, maxf(0.0, age - u * duration), lean)
		age -= duration


## 앞 프레임의 칼 → 지금 프레임의 칼 사이를 호로 메운다 (그려진 프레임은 몇 장뿐이라 궤적이 끊기지 않게)
func _push_arc(from: Dictionary, to: Dictionary) -> void:
	if from.is_empty() or to.is_empty():
		return
	var a := EquipPose.vec(from.get("main"), Vector2.ZERO)
	var b := EquipPose.vec(to.get("main"), Vector2.ZERO)
	var da := float(from.get("deg", 0.0))
	var turn := wrapf(float(to.get("deg", 0.0)) - da, -180.0, 180.0)
	var step_sec := 1.0 / maxf(1.0, _body.sprite_frames.get_animation_speed(_body.animation) * _body.speed_scale)
	var fist := float((look["rig"] as Dictionary).get("fist", 0.0))
	for i: int in range(1, ARC_STEPS + 1):
		var k := float(i) / ARC_STEPS
		var mid := { "main": [lerpf(a.x, b.x, k), lerpf(a.y, b.y, k)], "deg": da + turn * k,
				"weapon_flip": to.get("weapon_flip", false) }
		var pose_k := EquipPose.solve(mid, fist, look["held"], _wscale, _frame_size, _flip)
		_push_sample(pose_k, (1.0 - k) * step_sec)


func _push_sample(p: Dictionary, age: float, lean := 0.0) -> void:
	if p.is_empty():
		return
	var basis_at_sample := Basis(Vector3.BACK, lean)
	_trail_pts.append({ "a": basis_at_sample * _weapon_local(p["tip"], EquipPose.LAYER_TRAIL),
			"b": basis_at_sample * _weapon_local(p["blade"], EquipPose.LAYER_TRAIL), "age": age })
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
	_flash.scale = Vector3.ONE * lerpf(0.5, 1.5, k)
	_flash_mat.albedo_color = Color(_glow_color.r, _glow_color.g, _glow_color.b, (1.0 - k) * _alpha)


func _process(delta: float) -> void:
	_t += delta
	_face_camera()
	if _once_t > 0.0:
		_once_t -= delta
		if _body.frame >= _hit_index or _once_t <= 0.0:
			_remember_hit()
		if _once_t <= 0.0:
			_once_anim = &""
			_entry = {}
			_redirect_from = {}
			if not _arm.is_empty():
				_trail_pts.clear()
				_flash_t = 0.0
			_body.speed_scale = _base_speed
			_set_flip(_base_flip)
			_body.play(_base_anim)
			if _resume_frame >= 0:
				_body.set_frame_and_progress(_resume_frame % _body.sprite_frames.get_frame_count(_base_anim), _resume_progress)
				_resume_frame = -1
	if _portrait:
		_update_portrait(delta)
	else:
		_update_breath(delta)
	_update_layers()
	_update_rim(delta)
	if _turn_body != null and _turn_body.visible:
		_turn_body.material_overlay = _body.material_overlay
	_update_glow()
	_update_trail(delta)
	_update_flash(delta)
