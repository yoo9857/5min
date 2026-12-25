## 신의 축복 창의 타격 축복 맛보기: 용사 곁에 슬라임이 서 있고, 고른 단계의 불꽃이 규칙적으로 터진다 (세 번째마다 마무리 일격).
## 용사는 정면만 보고 서 있고 움직이지 않는다 → 맞는 쪽만 보여 준다
extends Control

const FOE := preload("res://art/sprites/slime/frame_00.png")
const SHADER := preload("res://game/ui/strike_bless_2d.gdshader")
const Bless := preload("res://game/entities/strike_bless.gd")
const GLOW := preload("res://art/gacha/spark_dot.png")
## 슬라임의 폭 · 1단계 불꽃 판의 한 변 (px)
const FOE_WIDE := 92.0
const PLATE := 250.0
const BEAT := 0.95
const COMBO := 3
const PUSH := 13.0

var step := 0
var _plate := ColorRect.new()
var _mat := ShaderMaterial.new()
var _count := 0
var _wait := 0.5
var _age := 1.0
var _heavy := false
var _come := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mat.shader = SHADER
	_plate.material = _mat
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate)
	hide()


## 이 단계의 불꽃을 보여 준다 (0 = 불꽃 없이 맞기만 한다). on = 타격 칸을 골랐나
func tell(on: bool, p_step: int) -> void:
	if on and not visible:
		_come = 0.0
		_wait = 0.55
		_age = 1.0
		_count = 0
	visible = on
	step = p_step
	_mat.set_shader_parameter("grade", float(maxi(step, 1)))


## 지금 크게 한 번 (단계가 오른 순간)
func burst() -> void:
	_count = COMBO - 1
	_wait = 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_come = minf(1.0, _come + delta / 0.35)
	_wait -= delta
	_age = minf(1.0, _age + delta / Bless.SEC)
	if _wait <= 0.0:
		_wait = BEAT
		_count += 1
		_heavy = _count % COMBO == 0
		_age = 0.0
		_mat.set_shader_parameter("blow_seed", fposmod(_count * 0.618034, 1.0))
		_mat.set_shader_parameter("blow_heavy", 1.0 if _heavy else 0.0)
	var side := PLATE * Bless.SIZE[clampi(step, 1, Bless.SIZE.size()) - 1] * (Bless.HEAVY if _heavy else 1.0)
	_plate.size = Vector2.ONE * side
	_plate.position = Vector2(-side * 0.5, -FOE_WIDE * 0.36 - side * 0.71)
	_mat.set_shader_parameter("blow_age", _age)
	_mat.set_shader_parameter("gain", (1.0 if step > 0 else 0.0) * lerpf(0.72, 1.0, Calm.light()))
	queue_redraw()


## 이 노드의 자리 = 슬라임의 발밑
func _draw() -> void:
	var tall := FOE_WIDE * FOE.get_height() / FOE.get_width()
	var hurt := pow(1.0 - _age, 2.0)
	var breath := 0.03 * sin(Time.get_ticks_msec() * 0.004)
	var squash := Vector2(1.0 + 0.22 * hurt - breath, 1.0 - 0.20 * hurt + breath) * (0.5 + 0.5 * _come)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, FOE_WIDE * 0.44, Color(0.0, 0.0, 0.03, 0.5 * _come), true, -1.0, true)
	draw_set_transform(Vector2(PUSH * hurt * (1.7 if _heavy else 1.0), 0.0), 0.0, Vector2(-squash.x, squash.y))
	var lit := Color.WHITE.lerp(Color(1.0, 0.90, 0.66), hurt if step > 0 else 0.0)
	draw_texture_rect(FOE, Rect2(-FOE_WIDE * 0.5, -tall, FOE_WIDE, tall), false, Color(lit * 0.92, _come))
	draw_set_transform(Vector2.ZERO)
