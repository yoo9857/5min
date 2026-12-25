## 로비의 용사 미리보기 (docs/DESIGN_HERO_EQUIP.md 6.2): 전투(HeroRig)와 같은 세 겹(몸 · 얼굴 · 무기)과 같은 계산(EquipPose)으로 그린다
## → 로비에서 본 모습 = 전투 모습. show_hero(직업, 무기) 로 바로 입어 보기, 누르면 공격 동작, play_equip_shot() 은 장착 연출
## (무기가 돌며 날아와 손에 꽂히고 착용 샷 자세 + 빛). 몸 세트가 없으면 카드 초상을 대신 보여 준다 (HeroLook.resolve 가 빈 사전).
## 층(z_index): EquipPose.LAYER_* × Z_STEPS (전투와 같은 순서)
class_name HeroPreview
extends Control

const AnimLength := preload("res://core/anim_length.gd")
const FILL := 0.9
## 프레임은 몸 둘레에 무기 자리까지 넓게 잡혀 있어서, 상자 너비보다 이만큼 넓게 맞춘다 (무기는 상자 밖으로 조금 나가도 된다)
const WIDE := 1.3
const DROP_PX := 320.0
const DROP_TURNS := 2.0
const LAND_SEC := 0.34
const BURST_SEC := 0.45
## EquipPose.LAYER_* 를 정수 z_index 로 (가장 잘게 나뉜 겹 0.25 가 1 칸)
const Z_STEPS := 4.0

signal equip_shot_finished

var class_id := ""
var weapon_id := ""
var look: Dictionary = {}
var _stage: Node2D
var _body: AnimatedSprite2D
var _head: Sprite2D
var _over: Sprite2D
var _head_tex: Dictionary = {}
var _over_tex: Dictionary = {}
var _weapon_root: Node2D
var _pieces: Dictionary = {}
var _arm: Array[Sprite2D] = []
## 손잡이를 감싼 손가락 (무기 앞)
var _fingers: Sprite2D
var _entry: Dictionary = {}
var _glow: Sprite2D
## 무기를 감싸는 빛의 겹 (보이는 날 바로 뒤)
var _wrap := EquipPose.LAYER_GLOW
var _burst: Sprite2D
var _indices: Dictionary = {}
var _frame_size := Vector2.ONE
var _content := Vector2.ONE
var _wscale := 0.0
var _flip := false
var _view := Vector2.ONE
var _once_t := 0.0
var _glow_color := Color.WHITE
var _glow_strength := 0.0
var _glow_speed := 2.0
var _shot_boost := 0.0
var _drop := 0.0
var _burst_grow := 0.0
var _t := 0.0
var _pose: Dictionary = {}
var _head_pose: Dictionary = {}


## 몸 세트가 아직 없는 용사: 카드 초상을 대신 보여 준다
var _portrait: TextureRect
## 여러 용사를 같은 크기 · 같은 자리로 비교하는 곳은 규격 초상만 쓴다.
var portrait_only := false
## 상세 설명 왼쪽에서는 뻗은 무기까지 들어갈 공간을 남긴다.
var detail_view := false
var _content_h := 1.0
var _wings: WingLight2D
## 보여 줄 몸 오로라 단계. -1 = 지금 단계 그대로 (AuraSheet 의 미리보기)
var aura_view := -1
var aura: AuraLight2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_stage = Node2D.new()
	add_child(_stage)
	_body = AnimatedSprite2D.new()
	_body.process_priority = process_priority - 1
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_body.centered = false
	_stage.add_child(_body)
	_head = Sprite2D.new()
	_head.z_index = _z(EquipPose.LAYER_HEAD)
	_head.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stage.add_child(_head)
	_over = Sprite2D.new()
	_over.centered = false
	_over.z_index = _z(EquipPose.LAYER_OVER)
	_stage.add_child(_over)
	_weapon_root = Node2D.new()
	_stage.add_child(_weapon_root)
	_portrait = TextureRect.new()
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.visible = false
	add_child(_portrait)
	_body.frame_changed.connect(_update_layers)
	_body.animation_changed.connect(_update_layers)
	resized.connect(_fit)
	Events.wings_changed.connect(_dress)
	Events.aura_changed.connect(_dress)
	if class_id != "":
		show_hero(class_id, weapon_id)


## 이 용사에게 이 무기를 쥐여 보여 준다 ("" = 그 직업의 기본 무기)
func show_hero(p_class_id: String, p_weapon_id: String) -> void:
	class_id = p_class_id
	weapon_id = p_weapon_id
	if _stage == null:
		return
	_clear_weapon()
	_dress()
	_once_t = 0.0
	_head_tex.clear()
	_over_tex.clear()
	look = {} if portrait_only else HeroLook.resolve(class_id, weapon_id)
	var data := {} if look.is_empty() else SpriteVisual.frames_of(str(look["body"]))
	_portrait.visible = portrait_only or look.is_empty() or data.is_empty()
	if _portrait.visible:
		_portrait.texture = HeroLook.portrait(class_id)
		_body.sprite_frames = null
		_head.visible = false
		_over.visible = false
		return
	_indices = data.get("indices", {})
	_flip = false
	_view = Vector2.ONE
	_frame_size = Vector2(float(data["frame_w"]), float(data["frame_h"]))
	var pad: Vector2 = data.get("pad", Vector2.ZERO)
	_content = _frame_size - Vector2(pad.x * 2.0, pad.y)
	_content_h = float(data["content_h"])
	_body.position = Vector2(_frame_size.x * 0.5, _frame_size.y)
	_body.offset = -_body.position
	_body.rotation = 0.0
	_body.sprite_frames = data["frames"]
	_body.flip_h = _flip
	_body.play(_rest_anim())
	if not (look["rig"] as Dictionary).get("arm", {}).is_empty():
		for name_part: String in HeroArm.LINKS:
			var link := Sprite2D.new()
			link.texture = HeroLook.body_texture(look, name_part + ".png")
			link.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_stage.add_child(link)
			_arm.append(link)
	var grasp: Dictionary = (look["rig"] as Dictionary).get("fingers", {})
	if not grasp.is_empty():
		_fingers = Sprite2D.new()
		_fingers.texture = HeroLook.body_texture(look, str(grasp["file"]))
		_fingers.scale = Vector2.ONE * float(grasp["scale"])
		_fingers.region_enabled = true
		_fingers.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_fingers.z_index = _z(EquipPose.LAYER_FINGERS)
		_stage.add_child(_fingers)
	var heads: Dictionary = (look["rig"] as Dictionary).get("heads", {})
	for variant: String in heads:
		var tex := HeroLook.body_texture(look, str((heads[variant] as Dictionary).get("file", "")))
		if tex != null:
			_head_tex[variant] = tex
	var held: Dictionary = look.get("held", {})
	if not held.is_empty():
		_wscale = EquipPose.scale_of(held, look["type"], look["weapon"], float(data.get("content_h", _frame_size.y)),
				float(GameDB.bal("equip.max_length", 0.9)))
		var tex := HeroLook.held_texture(held)
		for part: String in EquipPose.parts_of(held):
			var s := Sprite2D.new()
			s.texture = tex
			s.scale = Vector2(_wscale, _wscale)
			s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_weapon_root.add_child(s)
			_pieces[part] = s
		var g := HeroLook.glow_of(look["weapon"])
		_glow_color = g[0]
		_glow_strength = float(g[1])
		_glow_speed = float(GameDB.bal("equip.glow_pulse", 2.2))
		_glow = _additive_sprite(HeroLook.glow_texture(held))
		_weapon_root.add_child(_glow)
		_burst = _additive_sprite(HeroLook.glow_texture(held))
		_burst.visible = false
		_weapon_root.add_child(_burst)
	_fit()
	_update_layers()
	_dress()


## 날개를 접어 감춰 둔다 / 놓으면 터지듯 펼친다 (날개 창의 공개 연출)
func hold_wings(on: bool) -> void:
	if _wings != null:
		_wings.motion.hold(on)


## 등의 빛 날개 (HeroWings) 와 오로라 (Aura): 용사 · 날개 · 단계가 바뀌면 다시 단다
func _dress(_id := "") -> void:
	if aura != null:
		aura.drop()
	aura = null
	if not look.is_empty() and not _portrait.visible:
		var held := weapon_id if weapon_id != "" else Profile.worn_weapon(class_id)
		aura = AuraLight2D.attach(self, aura_view if aura_view >= 0 else Aura.step("character", class_id), held)
	if _wings != null:
		_wings.drop()
	_wings = WingLight2D.attach(self) if not look.is_empty() and not _portrait.visible else null


func has_weapon() -> bool:
	return not _pieces.is_empty()


## 캐릭터 상세에선 전신 원화를 보여 준다. 지도·전투에서는 같은 방향의 전용 대기 그림을 쓴다.
func _rest_anim() -> StringName:
	return &"pose" if detail_view and (look["rig"] as Dictionary).has("anchors") else &"idle"


## 지금 보이는 무기 모습 (EquipPose.solve 결과)
func pose() -> Dictionary:
	return _pose


## 지금 보이는 머리 자리 (EquipPose.head_place 결과)
func head_pose() -> Dictionary:
	return _head_pose


func set_facing_left(left: bool) -> void:
	_view = Vector2(-1.0 if left else 1.0, 1.0)
	travel(Vector2.ZERO)


## 지도에서도 전투와 같은 방향 세트를 쓴다. 굽은 길에서 방향만 바뀌면 발을 다시 굴리지 않는다.
func travel(dir: Vector2) -> void:
	if _body.sprite_frames == null or _once_t > 0.0:
		return
	var moving := dir.length_squared() > 0.001
	if moving:
		_view = dir
	var view := EquipPose.dir_anims(&"run" if moving else &"idle", _view)
	var direct := _body.sprite_frames.has_animation(view["anim"])
	var anim: StringName = view["anim"] if direct else view["alt"]
	if anim == &"idle":
		anim = _rest_anim()
	_flip = not direct and bool(view["alt_flip"])
	if not _body.sprite_frames.has_animation(anim):
		anim = &"idle"
	if _body.animation == anim and _body.flip_h == _flip:
		return
	var frame := _body.frame
	var progress := _body.frame_progress
	var keep := moving and EquipPose.same_motion(_body.animation, anim)
	_body.flip_h = _flip
	_body.play(anim)
	if keep:
		_body.set_frame_and_progress(frame % _body.sprite_frames.get_frame_count(anim), progress)
	_update_layers()


## 공격 동작 한 번
func play_attack() -> void:
	if _body.sprite_frames == null:
		return
	var view := EquipPose.dir_anims(&"attack", _view)
	var anim: StringName = view["anim"] if _body.sprite_frames.has_animation(view["anim"]) else view["alt"]
	_play_once(anim, AnimLength.of(_body.sprite_frames, anim))


## 장착 연출: 무기가 위에서 돌며 떨어져 손에 꽂히고, 착용 샷(pose, 없으면 attack) 자세 + 빛 번짐 + 살짝 출렁임
func play_equip_shot() -> void:
	var sec := float(GameDB.bal("equip.shot_sec", 1.1))
	var has_pose := _body.sprite_frames != null and _body.sprite_frames.has_animation(&"pose")
	_play_once(&"pose" if has_pose else &"attack", sec)
	_weapon_root.modulate.a = 0.0
	_drop = 1.0
	var tw := create_tween()
	tw.tween_method(_set_drop, 1.0, 0.0, LAND_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_weapon_root, "modulate:a", 1.0, LAND_SEC * 0.4)
	tw.tween_callback(_land)
	tw.tween_interval(maxf(0.0, sec - LAND_SEC))
	tw.tween_callback(func() -> void: equip_shot_finished.emit())


func _set_drop(k: float) -> void:
	_drop = k
	_update_layers()


func _land() -> void:
	_shot_boost = 1.0
	if _burst != null:
		var burst := _burst
		burst.visible = true
		burst.modulate = Color(_glow_color.r, _glow_color.g, _glow_color.b, 1.0)
		var tw := create_tween()
		tw.tween_property(burst, "modulate:a", 0.0, BURST_SEC)
		tw.parallel().tween_method(func(k: float) -> void: _burst_grow = k, 0.0, 1.0, BURST_SEC)
		tw.tween_callback(func() -> void:
			if is_instance_valid(burst):
				burst.visible = false)
	_stage.scale = _stage.scale * Vector2(1.06, 0.95)
	var base := _fit_scale()
	create_tween().tween_property(_stage, "scale", Vector2(base, base), 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _play_once(anim: StringName, sec: float) -> void:
	if _body.sprite_frames == null or not _body.sprite_frames.has_animation(anim):
		return
	_once_t = sec
	_entry = EquipPose.frame_at(look["rig"], _indices[String(_body.animation)], _body.frame, _body.frame_progress)
	_body.play(anim)
	_body.frame = 0
	_update_layers()


func _gui_input(event: InputEvent) -> void:
	var tap := event is InputEventMouseButton and (event as InputEventMouseButton).pressed
	if tap or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed):
		if _once_t <= 0.0:
			play_attack()
		accept_event()


func _clear_weapon() -> void:
	if _weapon_root == null:
		return
	for c: Node in _weapon_root.get_children():
		c.queue_free()
	for link: Sprite2D in _arm:
		link.hide()
		link.queue_free()
	_arm.clear()
	if _fingers != null:
		_fingers.hide()
		_fingers.queue_free()
		_fingers = null
	_entry = {}
	_pieces.clear()
	_glow = null
	_burst = null
	_pose = {}
	_wscale = 0.0
	_drop = 0.0
	_weapon_root.modulate.a = 1.0


static func _additive_sprite(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = mat
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return s


func _fit_scale() -> float:
	if _content.y <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return 1.0
	if detail_view:
		var fit := 0.92 if class_id == "lancer" else 1.02
		return minf(size.x * fit, size.y * FILL) / _content_h
	return minf(size.x * WIDE / _content.x, size.y / _content.y) * FILL


func _fit() -> void:
	if _stage == null:
		return
	var k := _fit_scale()
	_stage.scale = Vector2(k, k)
	_place_stage()


func _place_stage() -> void:
	var k := _stage.scale.x
	var foot := Vector2(size.x * 0.5, size.y - size.y * (1.0 - FILL) * 0.25)
	if detail_view:
		foot = Vector2(size.x * 0.41, size.y * 0.5 + _content_h * 0.5 * k)
	_stage.position = foot - (Vector2(_frame_size.x * 0.5, _frame_size.y) * _stage.scale).rotated(_stage.rotation)


static func _z(layer: float) -> int:
	return roundi(layer * Z_STEPS)


func _update_layers() -> void:
	if look.is_empty() or _body.sprite_frames == null or not _indices.has(String(_body.animation)):
		return
	var resume := _entry if detail_view and _rest_anim() == &"pose" else {}
	var frame := EquipPose.frame_at(look["rig"], _indices[String(_body.animation)], _body.frame, _body.frame_progress, _entry, resume)
	var lean := float(frame.get("lean", 0.0)) * (-1.0 if _flip else 1.0)
	if _stage.rotation != lean:
		_stage.rotation = lean
		_place_stage()
	var tex := _body.sprite_frames.get_frame_texture(_body.animation, _body.frame)
	if tex == null:
		return
	_body.scale = _frame_size / tex.get_size()
	_body.offset = -Vector2(tex.get_width() * 0.5, tex.get_height())
	_body.position = Vector2(_frame_size.x * 0.5, _frame_size.y)
	_update_head(frame)
	_update_arm(frame)
	_update_weapon(frame)
	_update_fingers(frame)


func _update_head(frame: Dictionary) -> void:
	var hd: Dictionary = frame.get("head", {})
	var heads: Dictionary = (look["rig"] as Dictionary).get("heads", {})
	_head_pose = EquipPose.head_place(hd, heads.get(str(hd.get("variant", "")), {}), _frame_size, _flip)
	_head.visible = not _head_pose.is_empty() and _head_tex.has(_head_pose.get("variant", ""))
	if _head.visible:
		_head.texture = _head_tex[_head_pose["variant"]]
		_head.flip_h = _flip
		_head.position = _head_pose["center"]
		_head.rotation = deg_to_rad(float(_head_pose["deg"]))
		var s := float(_head_pose["scale"])
		_head.scale = Vector2(s, s)
	var over_file := str(hd.get("over", ""))
	_over.visible = over_file != ""
	if _over.visible:
		if not _over_tex.has(over_file):
			_over_tex[over_file] = HeroLook.body_texture(look, over_file)
		_over.texture = _over_tex[over_file]
		_over.flip_h = _flip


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
		sprite.z_index = _z(link["layer"])
		sprite.flip_v = link["flip_v"]
		sprite.position = link["center"]
		sprite.rotation = link["angle"]
		sprite.scale = Vector2(link["scale"], 1.0)


func _update_fingers(frame: Dictionary) -> void:
	if _fingers == null:
		return
	var grasp := EquipPose.fingers_of(look["rig"], frame, _frame_size, _flip)
	_fingers.visible = not grasp.is_empty() and has_weapon()
	if _fingers.visible:
		_fingers.region_rect = grasp["region"]
		_fingers.flip_h = _flip
		_fingers.position = grasp["center"]


func _update_weapon(frame: Dictionary) -> void:
	if _pieces.is_empty():
		return
	var rig: Dictionary = look["rig"]
	_pose = EquipPose.solve(frame, float(rig.get("fist", 0.0)), look["held"], _wscale, _frame_size, _flip)
	_weapon_root.visible = not _pose.is_empty()
	if _pose.is_empty():
		return
	var grip: Vector2 = _pose["grip"]
	var projection: Transform2D = _pose.get("projection", Transform2D.IDENTITY)
	var orientation := projection * Transform2D(deg_to_rad(float(_pose["deg"])), Vector2.ZERO)
	_weapon_root.position = grip + Vector2(0.0, -DROP_PX * _drop)
	_weapon_root.rotation = -TAU * DROP_TURNS * _drop
	var way := HeroWings.direction(String(_body.animation), _flip)
	_wrap = EquipPose.aura_layer(_pose, frame, way)
	for part: String in _pieces:
		(_pieces[part] as Sprite2D).visible = false
	for piece: Dictionary in _pose["pieces"]:
		var s: Sprite2D = _pieces[piece["part"]]
		s.visible = true
		s.region_enabled = piece["region"] != Rect2(Vector2.ZERO, s.texture.get_size())
		s.region_rect = piece["region"]
		s.flip_h = _pose["flip"]
		s.transform = orientation.scaled_local(Vector2.ONE * _wscale)
		s.position = (piece["center"] as Vector2) - grip
		s.z_index = _z(EquipPose.layer_of(piece, frame, way))
	for glow: Sprite2D in [_glow, _burst]:
		if glow == null:
			continue
		var scale_factor := _wscale * (1.0 + 1.4 * _burst_grow if glow == _burst else 1.0)
		glow.transform = orientation.scaled_local(Vector2.ONE * scale_factor)
		glow.position = (_pose["center"] as Vector2) - grip
		glow.flip_h = _pose["flip"]
		glow.z_index = _z(EquipPose.LAYER_GLOW)


func _process(delta: float) -> void:
	_t += delta
	if _once_t > 0.0:
		_once_t -= delta
		if _once_t <= 0.0:
			travel(Vector2.ZERO)
	_shot_boost = maxf(0.0, _shot_boost - delta * 1.5)
	if _glow != null:
		var pulse := 0.8 + 0.2 * sin(_t * _glow_speed * TAU)
		_glow.modulate = Color(_glow_color.r, _glow_color.g, _glow_color.b, clampf(_glow_strength * pulse + _shot_boost * 0.8, 0.0, 1.0))
	_update_layers()
	if aura != null and is_visible_in_tree():
		aura.follow(self, delta)
	if _wings != null and is_visible_in_tree():
		_wings.follow(self, delta)
