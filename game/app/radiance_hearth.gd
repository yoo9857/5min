## 「신의 축복」 무대에서 몸 오로라의 단계가 발밑에 드러나는 불: 2단계 = 발밑을 도는 두 줄기의 낮은 불길, 3단계 = 허리까지 감아 오르는 두 줄기.
## 용사의 뒤와 앞에 한 장씩 놓여 (behind · front) 불이 몸을 정말로 돌아 나온다. 늘 켜져 있으므로 용사보다 눈에 띄지 않게 낮다
extends RefCounted

const Blaze := preload("res://game/app/radiance_blaze.gd")
## 두 줄기가 도는 빠르기 (라디안/초) · 반지름 (키의 배수)
const SPEED := 2.3
const WIDE := 0.54

var behind: Control
var front: Control
var _blaze := Blaze.new()
var _foot := Vector2.ZERO
var _unit := 280.0
var _step := 0
## 2단계 · 3단계의 불이 타오른 몫
var _lit := Vector2.ZERO
var _clock := 0.0


func _init() -> void:
	behind = _blaze.behind
	front = _blaze.front


## foot = 발밑 (부모 안의 자리), unit = 용사의 키 (px)
func aim(foot: Vector2, unit: float) -> void:
	_foot = foot
	_unit = unit


## step = 보이는 몸 오로라의 단계, on = 보여도 되는가 (어두울 때 · 의식 동안에는 꺼진다)
func burn(delta: float, step: int, on: bool) -> void:
	_clock += delta
	if step != _step and step > 0:
		_step = step
		_blaze.dress(step, false)
	_lit = _lit.lerp(Vector2(float(on and step == 2), float(on and step >= 3)), 1.0 - exp(-4.5 * delta))
	behind.visible = _lit.x + _lit.y > 0.02
	front.visible = behind.visible
	if not behind.visible:
		return
	_blaze.begin()
	if _lit.x > 0.02:
		_blaze.whirl(_foot, 0.52 * _unit, 0.30 * _unit * _lit.x, 2, 1.9, _clock * -SPEED * 0.75, 0.10 * _unit, _clock, 0.92, 0.10)
	if _lit.y > 0.02:
		_blaze.whirl(_foot, WIDE * _unit, 0.40 * _unit * _lit.y, 2, 2.7, _clock * -SPEED, 0.34 * _unit, _clock, 1.02, 0.04, 2)
	_blaze.finish()
