## 로비 용사(HeroPreview) 등의 빛 날개. 움직임 · 모양은 전투와 같다 (HeroWings)
class_name WingLight2D
extends Node2D

const SHADER := preload("res://game/ui/wing_light_2d.gdshader")
const KISS := preload("res://game/ui/wing_kiss_2d.gdshader")
## 무기 빛보다도 뒤 / 머리 덮개 앞 · 앞에 든 무기 뒤 (HeroPreview 의 z_index)
const BEHIND := -13
const OVER := 8
const FOLLOW := 34.0

var motion: HeroWings.Motion
var _sides: Array[MeshInstance2D] = []
var _depth := -1.0
var _seats: Array[Vector2] = []
var _rests: Dictionary = {}
var _kisses: Dictionary = {}


func _init(id: String) -> void:
	motion = HeroWings.Motion.new(id, SHADER)
	for mat: ShaderMaterial in motion.materials:
		var half := MeshInstance2D.new()
		half.mesh = WingPlumage.mesh()
		half.material = mat
		add_child(half)
		_sides.append(half)


## 지금 단 날개를 미리보기 용사에게 단다 (없으면 null)
static func attach(hero: HeroPreview) -> WingLight2D:
	var id := HeroWings.worn()
	if id == "" or hero._body.sprite_frames == null:
		return null
	var wings := WingLight2D.new(id)
	hero._stage.add_child(wings)
	for skin: Node2D in [hero._body, hero._head]:
		var lit := Sprite2D.new()
		lit.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		wings._kisses[skin] = WingKiss.new(skin, lit, WingKiss.hues(id)[0], WingKiss.hues(id)[1], KISS, 1.0)
	wings.scale = Vector2.ONE * hero._content_h / HeroWings.TALL
	wings._depth = HeroWings.shoulder_depth(hero.class_id, hero.look["rig"], hero._body.sprite_frames, hero._frame_size)
	wings.motion.unfold(HeroWings.direction(String(hero._body.animation), hero._flip))
	wings.follow(hero, 0.0)
	return wings


## 떼어 낸다. 몸 · 머리에 얹은 빛(WingKiss)도 같이 지운다: 남기면 용사를 바꿀 때마다 앞 용사의 빛이 쌓인다
func drop() -> void:
	for kiss: WingKiss in _kisses.values():
		kiss._skin.queue_free()
	_kisses.clear()
	queue_free()


func follow(hero: HeroPreview, delta: float) -> void:
	var anim := hero._body.animation
	var dir := HeroWings.direction(String(anim), hero._flip)
	var goal := WingSeats.pair(hero.class_id, String(anim), hero._flip, dir, hero._body.frame)
	if not _rests.has(dir):
		_rests[dir] = HeroWings.rest(hero.class_id, hero.look["rig"], hero._body.sprite_frames, hero._indices, hero._frame_size, _depth, dir)
	var shoulder := Vector2(hero._frame_size.x * 0.5, _rests[dir])
	if _seats.is_empty() or delta <= 0.0:
		_seats = [shoulder + goal[0], shoulder + goal[1]]
	for i: int in _seats.size():
		_seats[i] = _seats[i].lerp(shoulder + goal[i], 1.0 - exp(-FOLLOW * delta))
	position = (_seats[0] + _seats[1]) * 0.5
	for i: int in _sides.size():
		_sides[i].position = (_seats[i] - position) / scale.x
	var running := EquipPose.same_motion(anim, &"run")
	motion.stride = HeroWings.Motion.stride_of(hero._body.sprite_frames, anim, hero._body.frame, hero._body.frame_progress, running)
	step(delta, dir, running, hero._once_t > 0.0, position)
	for skin: Node2D in _kisses:
		if skin.visible:
			var lamps: Array[Vector2] = []
			for side: MeshInstance2D in _sides:
				lamps.append(skin.transform.affine_inverse() * (transform * side.position))
			(_kisses[skin] as WingKiss).shine(lamps, hero._content_h / skin.scale.x, dir, motion._flare, motion.light())


func step(delta: float, dir: Vector2, running: bool, striking: bool, seat := Vector2.ZERO) -> void:
	var pace := HeroWings.Motion.LOBBY_PACE * delta if running else 0.0
	motion.step(delta, dir, running, striking, 1.0, seat, Vector2(dir.x, -dir.y * 0.7) * pace)
	for i: int in _sides.size():
		_sides[i].z_index = OVER if motion.over[i] else BEHIND
