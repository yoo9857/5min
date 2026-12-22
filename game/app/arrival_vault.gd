## 바깥 필기체, 사방 인장, 안쪽 원소와 중심별은 한 장의 룬 원화에서 각각 다른 각속도로 회전한다.
extends ColorRect

const SCRIPT := preload("res://game/app/arrival_vault.gdshader")
const RUNES := preload("res://art/app/launch/astrolabe.svg")
var _surface := ShaderMaterial.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.shader = SCRIPT
	_surface.set_shader_parameter("glyphs",RUNES)
	material = _surface
	hide()


func sky(span: Vector2, age: float, opacity := 1.0) -> void:
	position = Vector2.ZERO
	size = span
	_surface.set_shader_parameter("display_mode",0)
	_surface.set_shader_parameter("age",age)
	_surface.set_shader_parameter("power",1.0)
	_surface.set_shader_parameter("frame_size",span)
	_surface.set_shader_parameter("side",minf(span.x,span.y*0.75)*0.965)
	_surface.set_shader_parameter("center",span*0.5)
	_surface.set_shader_parameter("curtain",opacity)
	show()


func orbit(at: Vector2, radius: float, age: float, tint: Color, intensity: float) -> void:
	var span := Vector2.ONE*radius*2.26
	position = at - span*0.5
	size = span
	_surface.set_shader_parameter("display_mode",1)
	_surface.set_shader_parameter("age",age)
	_surface.set_shader_parameter("frame_size",span)
	_surface.set_shader_parameter("center",span*0.5)
	_surface.set_shader_parameter("side",radius*2.0)
	_surface.set_shader_parameter("power",intensity)
	_surface.set_shader_parameter("accent",tint)
	show()
