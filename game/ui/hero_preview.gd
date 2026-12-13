## 로비의 용사 미리보기 (docs/DESIGN_HERO_EQUIP.md 6.2): 전투(HeroRig)와 같은 세 겹(몸 · 얼굴 · 무기)과 같은 계산(EquipPose)으로 그린다
## → 로비에서 본 모습 = 전투 모습. show_hero(직업, 무기) 로 바로 입어 보기, 누르면 공격 동작, play_equip_shot() 은 장착 연출
## (무기가 돌며 날아와 손에 꽂히고 착용 샷 자세 + 빛). 몸 세트가 없으면 카드 초상을 대신 보여 준다 (HeroLook.resolve 가 빈 사전).
## 층(z_index): EquipPose.LAYER_* × Z_STEPS (전투와 같은 순서)
class_name HeroPreview
extends Control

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
var _glow: Sprite2D
var _burst: Sprite2D
var _indices: Dictionary = {}
var _frame_size := Vector2.ONE
var _content := Vector2.ONE
var _wscale := 0.0
var _flip := false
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
## 늘 규격 초상으로 (캐릭터 탭처럼 여러 용사를 같은 크기 · 같은 자리로 비교하는 곳). 몸 세트가 있어도 움직이는 그림 대신 초상
var portrait_only := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_stage = Node2D.new()
	add_child(_stage)
	_body = AnimatedSprite2D.new()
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
	resized.connect(_fit)
	if class_id != "":
		show_hero(class_id, weapon_id)


## 이 용사에게 이 무기를 쥐여 보여 준다 ("" = 그 직업의 기본 무기)
func show_hero(p_class_id: String, p_weapon_id: String) -> void:
	class_id = p_class_id
	weapon_id = p_weapon_id
	if _stage == null:
		return
	_clear_weapon()
	_head_tex.clear()
	_over_tex.clear()
	look = HeroLook.resolve(class_id, weapon_id)
	var data := {} if look.is_empty() or portrait_only else SpriteVisual.frames_of(str(look["body"]))
	_portrait.visible = portrait_only or look.is_empty() or data.is_empty()
	if _portrait.visible:
		_portrait.texture = HeroLook.portrait(class_id)
		_body.sprite_frames = null
		_head.visible = false
		_over.visible = false
		return
	_indices = data.get("indices", {})
	_frame_size = Vector2(float(data["frame_w"]), float(data["frame_h"]))
	var pad: Vector2 = data.get("pad", Vector2.ZERO)
	_content = _frame_size - Vector2(pad.x * 2.0, pad.y)
	_body.sprite_frames = data["frames"]
	_body.flip_h = _flip
	_body.play(&"idle")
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
		for part: String in EquipPose.PARTS:
			var s := Sprite2D.new()
			s.texture = tex
			s.region_enabled = true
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


func has_weapon() -> bool:
	return not _pieces.is_empty()


## 지금 보이는 무기 모습 (EquipPose.solve 결과)
func pose() -> Dictionary:
	return _pose


## 지금 보이는 머리 자리 (EquipPose.head_place 결과)
func head_pose() -> Dictionary:
	return _head_pose


func set_facing_left(left: bool) -> void:
	_flip = left
	_body.flip_h = left
	_update_layers()


## 공격 동작 한 번
func play_attack() -> void:
	if _body.sprite_frames == null:
		return
	_play_once(&"attack", _anim_length(&"attack"))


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
	_body.play(anim)
	_body.frame = 0
	_update_layers()


func _anim_length(anim: StringName) -> float:
	var frames := _body.sprite_frames
	if frames == null or not frames.has_animation(anim):
		return 0.0
	var total := 0.0
	for i: int in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, i)
	return total / maxf(0.01, frames.get_animation_speed(anim))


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
	return minf(size.x * WIDE / _content.x, size.y / _content.y) * FILL


func _fit() -> void:
	if _stage == null:
		return
	var k := _fit_scale()
	_stage.scale = Vector2(k, k)
	_stage.position = Vector2((size.x - _frame_size.x * k) * 0.5, size.y - _frame_size.y * k - size.y * (1.0 - FILL) * 0.25)


func _frame_number() -> int:
	var nums: Array = _indices.get(String(_body.animation), [])
	return int(nums[_body.frame]) if _body.frame < nums.size() else -1


static func _z(layer: float) -> int:
	return roundi(layer * Z_STEPS)


func _update_layers() -> void:
	if look.is_empty():
		return
	var frame: Dictionary = ((look["rig"] as Dictionary).get("frames", {}) as Dictionary).get(str(_frame_number()), {})
	_update_head(frame)
	_update_weapon(frame)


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


func _update_weapon(frame: Dictionary) -> void:
	if _pieces.is_empty():
		return
	var rig: Dictionary = look["rig"]
	_pose = EquipPose.solve(frame, float(rig.get("fist", 0.0)), look["held"], _wscale, _frame_size, _flip)
	_weapon_root.visible = not _pose.is_empty()
	if _pose.is_empty():
		return
	var grip: Vector2 = _pose["grip"]
	_weapon_root.position = grip + Vector2(0.0, -DROP_PX * _drop)
	_weapon_root.rotation = -TAU * DROP_TURNS * _drop
	for piece: Dictionary in _pose["pieces"]:
		var s: Sprite2D = _pieces[piece["part"]]
		s.region_rect = piece["region"]
		s.flip_h = _flip
		s.position = (piece["center"] as Vector2) - grip
		s.rotation = deg_to_rad(float(piece["deg"]))
		s.z_index = _z(EquipPose.layer_of(piece, frame))
	var weapon_deg := deg_to_rad(float(_pose["deg"]))
	for glow: Sprite2D in [_glow, _burst]:
		if glow == null:
			continue
		glow.position = (_pose["center"] as Vector2) - grip
		glow.rotation = weapon_deg
		glow.flip_h = _flip
		glow.z_index = _z(EquipPose.LAYER_GLOW)
	if _burst != null:
		_burst.scale = Vector2(_wscale, _wscale) * (1.0 + 1.4 * _burst_grow)
	if _glow != null:
		_glow.scale = Vector2(_wscale, _wscale)


func _process(delta: float) -> void:
	_t += delta
	if _once_t > 0.0:
		_once_t -= delta
		if _once_t <= 0.0:
			_body.play(&"idle")
	_shot_boost = maxf(0.0, _shot_boost - delta * 1.5)
	if _glow != null:
		var pulse := 0.8 + 0.2 * sin(_t * _glow_speed * TAU)
		_glow.modulate = Color(_glow_color.r, _glow_color.g, _glow_color.b, clampf(_glow_strength * pulse + _shot_boost * 0.8, 0.0, 1.0))
	_update_layers()
