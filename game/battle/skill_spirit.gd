## 기술이 불러내는 그림: 수호령(사자 · 늑대 · 불사조 · 사슴), 먹으로 그린 매와 용, 그림자 분신 (art/fx/spirit.png, 칸 4 × 3).
## 무엇을 언제 부를지는 data/config/skill_fx.json 의 spirit 조각이 정한다. 용사 뒤에 서서 용사와 앞의 마물을 가리지 않는다.
## 길이는 월드 단위다. 피해와 판정에는 관여하지 않는다.
extends RefCounted

const LAYER := preload("res://game/battle/fx_layer.gd")
const SHADER := preload("res://game/battle/skill_spirit.gdshader")
const ATLAS := preload("res://art/fx/spirit.png")
const CAP := 10
const GRID := Vector2(4, 3)
## 마법진(-2) 위, 불길(12) 아래
const PRIORITY := 6
const LOOKS := { "lion": [0], "wolf": [1], "phoenix": [2], "stag": [3], "hawk": [4, 5], "dragon": [6], "dragon_head": [7], "dash": [8], "leap": [9], "slash": [10] }
## 그림보다 이만큼 넓은 판에 그린다: 윤곽 밖으로 번지는 불길의 자리
const SPAN := 1.5
const FORM_SEC := 0.26
const GROW_SEC := 0.17
const FLAP := 9.0

## 보스전에서 줄이는 (크기, 짙기). 피할 자리를 알리는 예고선이 그림 뒤로 숨지 않게 한다
var veil := Vector2.ONE
var _mesh: MultiMesh
var _live: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func setup(root: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = PRIORITY
	mat.set_shader_parameter("atlas", ATLAS)
	mat.set_shader_parameter("grid", GRID)
	mat.set_shader_parameter("flow_field", RaidArena.flow_field())
	mat.set_shader_parameter("span", SPAN)
	mat.set_shader_parameter("pull", maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0))))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * SPAN
	quad.material = mat
	var batch := LAYER.new()
	batch.attach(root, quad, CAP)
	_mesh = batch


## at = 서는 자리(발밑), hero = 따라갈 용사 (없으면 그 자리에), lead = 날아가는 시간 (fly 일 때 tip 에서 at 까지)
func call_up(part: Dictionary, at: Vector3, hue: Color, hero: Node3D, tip: Vector3, lead: float, fire := 0.0) -> void:
	var look := str(part.get("look", ""))
	if not LOOKS.has(look):
		return
	if _live.size() >= CAP:
		_live.pop_front()
	var one := { "part": part, "cells": LOOKS[look], "at": at, "hue": hue, "fire": clampf(fire, 0.0, 1.0), "follow": hero, "age": -float(part.get("lag", 0.0)), "seed": _rng.randf() }
	if bool(part.get("fly", false)):
		one["from"] = tip
		one["lead"] = maxf(0.08, lead)
	_live.append(one)


func shown() -> int:
	return _live.size()


func clear() -> void:
	_live.clear()
	_mesh.visible_instance_count = 0


func tick(delta: float, right: Vector3, up: Vector3) -> void:
	if _live.is_empty():
		if _mesh.visible_instance_count > 0:
			_mesh.visible_instance_count = 0
		return
	var slot := 0
	for i: int in range(_live.size() - 1, -1, -1):
		var one := _live[i]
		one["age"] = float(one["age"]) + delta
		if float(one["age"]) >= float((one["part"] as Dictionary).get("sec", 0.9)):
			_live.remove_at(i)
	for one: Dictionary in _live:
		if float(one["age"]) >= 0.0:
			_place(one, slot, right, up)
			slot += 1
	_mesh.visible_instance_count = slot


func _place(one: Dictionary, slot: int, right: Vector3, up: Vector3) -> void:
	var part: Dictionary = one["part"]
	var age := float(one["age"])
	var sec := float(part.get("sec", 0.9))
	var tall := float(part.get("tall", 5.0)) * veil.x
	var cells: Array = one["cells"]
	var cell := int(cells[0])
	var gone := smoothstep(float(part.get("stay", 0.6)), 1.0, age / sec)
	var k := clampf(age / GROW_SEC, 0.0, 1.0)
	var grown := 1.0 + 2.4 * pow(k - 1.0, 3.0) + 1.4 * pow(k - 1.0, 2.0)
	var size := tall * (0.6 + 0.4 * grown)
	var at: Vector3 = one["at"]
	if is_instance_valid(one["follow"]):
		at = (one["follow"] as Node3D).global_position
	var flip := false
	var tilt := 0.0
	var shown_now := clampf(age / FORM_SEC, 0.0, 1.0)
	if one.has("from"):
		var lead := float(one["lead"])
		var from: Vector3 = one["from"]
		var goal: Vector3 = (one["at"] as Vector3) + up * float(part.get("lift", 0.8))
		var way := goal - from
		var fly := minf(1.0, age / lead)
		at = from.lerp(goal, fly * fly) + up * sin(PI * fly) * float(part.get("arc", 0.6)) + way * 0.35 * maxf(0.0, age / lead - 1.0)
		flip = way.dot(right) < 0.0
		tilt = clampf(atan2(way.dot(up), absf(way.dot(right))), -0.9, 0.9) * (-1.0 if flip else 1.0)
		size = tall * lerpf(0.55, 1.0, fly)
		cell = int(cells[int(age * FLAP) % cells.size()])
		shown_now = clampf(age / 0.07, 0.0, 1.0)
		gone = smoothstep(lead, sec, age)
	else:
		var roar := age - float(part.get("roar", 9.0))
		var bump := exp(-pow(roar / 0.075, 2.0)) if roar < 0.0 else exp(-roar * 5.5)
		size *= 1.0 + float(part.get("lunge", 0.14)) * bump
		at += Vector3.FORWARD * float(part.get("behind", 0.7))
		var dash := float(part.get("dash", 0.0))
		at += right * (float(part.get("side", 0.0)) + dash * (1.0 - pow(1.0 - minf(1.0, age / sec), 3.0)))
		at += up * (float(part.get("lift", 2.6)) * veil.x - 0.5 * (1.0 - k) + 0.45 * gone)
		at += (right * sin(age * 71.0) + up * sin(age * 93.0)) * 0.07 * bump * Calm.shake() * float(roar > 0.0)
		flip = dash < 0.0 or bool(part.get("flip", false))
	var c := cos(tilt)
	var s := sin(tilt)
	_mesh.set_instance_transform(slot, Transform3D(Basis(Vector3(c, s, 0.0) * size * (-1.0 if flip else 1.0), Vector3(-s, c, 0.0) * size, Vector3.BACK), at))
	_mesh.set_instance_custom_data(slot, Color(cell + 0.9 * float(one["fire"]), shown_now, gone, age + float(one["seed"]) * 3.0))
	var hue: Color = one["hue"]
	_mesh.set_instance_color(slot, Color(hue.r, hue.g, hue.b, float(part.get("power", 1.0)) * veil.y))
