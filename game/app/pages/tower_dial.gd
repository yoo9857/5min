## 조립대 원판과 빛점은 탑 뒤에서만 움직인다. 부위나 속성이 바뀌어도 회전 각도는 이어진다.
extends Control

const Forge := preload("res://game/app/pages/tower_skin.gd")
const SPEED := TAU / 31.
const IDLE := Color("ffdc83")

var _ring := Sprite2D.new()
var _stars: Array[Sprite2D] = []
var _tone := IDLE
var _target := IDLE
var _elapsed := 0.
var _radius := 0.


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.texture = Forge.DIAL
	add_child(_ring)
	for i: int in 4:
		var spark := Sprite2D.new()
		spark.texture = Forge.COMET
		add_child(spark)
		_stars.append(spark)
	resized.connect(_place)
	visibility_changed.connect(_visibility)
	_place()
	_visibility()


func _visibility() -> void:
	set_process(is_visible_in_tree())


func _place() -> void:
	_radius = maxf(0.,minf(size.y * 0.38,(size.x - 24.) * 0.5))
	_ring.position = Vector2(size.x*0.5,size.y*0.43)
	_ring.scale = Vector2.ONE * (_radius * 2.) / _ring.texture.get_size()


func attune(accent: Color, immediate: bool) -> void:
	_target = accent.lerp(Color("fff5cf"),0.32)
	if immediate:
		_tone = _target


func _process(delta: float) -> void:
	_elapsed = fmod(_elapsed + delta,31.)
	_tone = _tone.lerp(_target,1. - exp(-delta*6.))
	_ring.rotation = _elapsed * SPEED
	_ring.self_modulate = Color(_tone,0.43)
	for i: int in _stars.size():
		var spark := _stars[i]
		var phase := i * TAU * 0.25
		var light := 0.5+0.5*cos(_ring.rotation * 11. + phase)
		spark.position = _ring.position + Vector2.RIGHT.rotated(_ring.rotation+phase)*_radius*0.96
		spark.self_modulate = Color(_tone,0.36+0.58*light)
		spark.scale = Vector2.ONE * (13. + 20.*light) / spark.texture.get_width()
