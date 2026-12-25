## 전투 용사 등의 빛 날개 (HeroWings): HeroRig 에 얹혀 지금 그림의 방향 · 달리기 · 공격을 읽고 스스로 따라간다. 용사 그림은 건드리지 않는다
class_name WingLight
extends Node3D

const SHADER := preload("res://game/entities/wing_light.gdshader")
const KISS := preload("res://game/entities/wing_kiss.gdshader")
## 용사 겹의 순서로: 무기 빛보다도 뒤 / 머리 덮개 앞 · 앞에 든 무기 뒤
const BEHIND := -2.75
const OVER := 2.0
## 몸의 흔들림을 따라가는 빠르기 (그림 장이 바뀌는 계단이 날개에 보이지 않게)
const FOLLOW := 34.0
## 심지를 이만큼 밝게 해 전투 화면의 빛 번짐(field_entry glow)에 걸리게 한다
const BLOOM := 1.7
const POOL := 0.20
## 공격 · 스킬 · 등장의 순간 발밑의 빛이 더 밝아지는 만큼
const POOL_FLASH := 2.2
## 한 번에 이보다 멀리 옮겨 가면(월드) 순간이동으로 본다
const LEAP := 1.5

var motion: HeroWings.Motion
var _rig: HeroRig
var _sides: Array[MeshInstance3D] = []
var _depth := -1.0
var _seats: Array[Vector2] = []
var _rests: Dictionary = {}
var _was := Vector3.INF
var _kisses: Dictionary = {}
var _class := ""
var _pool: MeshInstance3D
var _hue := Color.WHITE


## 날개를 단다 (전투에 나올 때 한 번. id 가 "" 이면 달지 않는다)
static func attach(rig: HeroRig, id: String) -> WingLight:
	if rig == null or not GameDB.wings.has(id):
		return null
	var wings := WingLight.new()
	wings._rig = rig
	wings._class = str(rig.look.get("body", "")).get_file().trim_suffix(HeroLook.BODY_SUFFIX)
	wings.motion = HeroWings.Motion.new(id, SHADER)
	for mat: ShaderMaterial in wings.motion.materials:
		mat.set_shader_parameter("bloom", BLOOM)
		var half := MeshInstance3D.new()
		half.mesh = WingPlumage.mesh()
		half.material_override = mat
		half.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wings.add_child(half)
		wings._sides.append(half)
	wings.scale = Vector3.ONE * rig._height / HeroWings.TALL
	rig._stance.add_child(wings)
	for skin: SpriteBase3D in [rig._body, rig._turn_body, rig._head]:
		if skin != null:
			var lit := Sprite3D.new()
			HeroRig._flat(lit)
			lit.position.z = rig._gap * 0.1
			var kiss := WingKiss.new(skin, lit, WingKiss.hues(id)[0], WingKiss.hues(id)[1], KISS, skin.pixel_size)
			kiss._mat.render_priority = HeroRig._priority(EquipPose.LAYER_HEAD if skin == rig._head else 0.0) + 1
			wings._kisses[skin] = kiss
	wings._depth = HeroWings.shoulder_depth(wings._class, rig.look.get("rig", {}), rig._body.sprite_frames, rig._frame_size)
	wings.motion.unfold(way_of(rig))
	wings._process(0.0)
	Events.hero_skill_fired.connect(wings._on_skill)
	return wings


## 이름 있는 메서드로 잇는다: static 함수 안의 람다는 날개가 사라져도 신호에 남는다
func _on_skill(_skill: String, _at: Vector3, _radius: float) -> void:
	motion.burst()


## 용사 그림이 지금 보고 있는 쪽 (화면 방향, 위가 -y). 날개와 무기의 앞뒤가 같은 값을 본다
static func way_of(rig: HeroRig) -> Vector2:
	var turning := rig._turn_body != null and rig._turn_body.visible
	return HeroWings.direction(str(rig._current_frame.get("turn_anim", "")) if turning else String(rig._body.animation), rig._flip)


## 이 방향으로 서 있을 때의 어깨 자리 (프레임 px)
func _shoulder(dir: Vector2) -> Vector2:
	if not _rests.has(dir):
		_rests[dir] = HeroWings.rest(_class, _rig.look.get("rig", {}), _rig._body.sprite_frames, _rig._indices, _rig._frame_size, _depth, dir)
	return Vector2(_rig._frame_size.x * 0.5, _rests[dir])


## 이번에 용사가 화면에서 옮겨 간 거리 (그림 px, 위가 +y). 순간이동은 치지 않는다
func _travel() -> Vector2:
	var now := _rig.global_position
	var moved := now - _was if _was != Vector3.INF else Vector3.ZERO
	_was = now
	var camera := get_viewport().get_camera_3d()
	if camera == null or moved.length() > LEAP:
		return Vector2.ZERO
	return Vector2(moved.dot(camera.global_basis.x), moved.dot(camera.global_basis.y)) / scale.x


func _process(delta: float) -> void:
	var dir := way_of(_rig)
	var anim := _rig._body.animation
	var goal := WingSeats.pair(_class, String(anim), _rig._flip, dir, _rig._body.frame)
	var shoulder := _shoulder(dir)
	if _seats.is_empty():
		_seats = [shoulder + goal[0], shoulder + goal[1]]
	for i: int in _seats.size():
		_seats[i] = _seats[i].lerp(shoulder + goal[i], 1.0 - exp(-FOLLOW * delta))
	var middle := (_seats[0] + _seats[1]) * 0.5
	var running := HeroRig._same_motion(anim, &"run")
	motion.stride = HeroWings.Motion.stride_of(_rig._body.sprite_frames, anim, _rig._body.frame, _rig._body.frame_progress, running)
	motion.step(delta, dir, running, _rig._attacking(), _rig._alpha, middle, _travel())
	position = _rig._local(middle, 0.0)
	for i: int in _sides.size():
		var layer := OVER if motion.over[i] else BEHIND
		var order := HeroRig._priority(layer)
		if motion.materials[i].render_priority != order:
			motion.materials[i].render_priority = order
		_sides[i].position = (_rig._local(_seats[i], 0.0) - position) / scale.x
		_sides[i].position.z = layer * _rig._gap / maxf(0.0001, scale.x)
	for skin: SpriteBase3D in _kisses:
		if skin.is_visible_in_tree():
			var lamps: Array[Vector2] = []
			for side: MeshInstance3D in _sides:
				var at := skin.to_local(side.global_position)
				lamps.append(Vector2(at.x, at.y))
			(_kisses[skin] as WingKiss).shine(lamps, _rig._height / skin.scale.x, dir, motion._flare, _rig._alpha * motion.light())
	if _pool != null:
		var glow := 1.0 + POOL_FLASH * motion._flare * Calm.light()
		(_pool.mesh as PlaneMesh).material.set("albedo_color", Color(_hue, POOL * glow * motion.light()))
		_pool.scale = Vector3.ONE * (1.0 + 0.30 * motion._flare)


## 용사 발밑에 번지는 날개의 빛: 날개가 번쩍이면 땅도 같이 밝아진다 (용사의 자식으로 붙인다)
func pool(id: String) -> MeshInstance3D:
	_pool = Visuals.blob_shadow(3.6, 2.5, 1.0, -1)
	var mat := (_pool.mesh as PlaneMesh).material as StandardMaterial3D
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_hue = Color.from_string(str(GameDB.wings[id]["tone"]), Color.WHITE)
	mat.albedo_color = Color(_hue, 0.0)
	return _pool
