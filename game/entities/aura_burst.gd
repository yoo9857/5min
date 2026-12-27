## 강화한 무기가 맞힌 자리에서 터지는 불꽃 (AuraLight 가 쓴다. 타격 축복을 받으면 그 불꽃이 대신한다). 크기는 무기 빛의 세기(AuraLook.power)를 따른다. 묶음 하나를 돌려 쓴다
extends "res://game/battle/fx_burst.gd"

const SHADER := preload("res://game/entities/aura_burst.gdshader")
const COUNT := 10
const SEC := 0.36
## 불꽃의 반지름 (m): 강화의 빛이 막 보일 때 · 끝까지 강화했을 때. 마무리 일격은 HEAVY 배
const SIZE := Vector2(0.70, 1.12)
const HEAVY := 1.35


func setup(parent: Node3D) -> void:
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = 14
	quad.material = mat
	fill(parent, quad, COUNT)


## side = 화면에서 튀는 쪽 (−1 ~ 1)
func strike(at: Vector3, side: float, tone: Color, force: float, heavy: bool) -> void:
	var i := light(Color(side, 0.0, 0.0, fposmod(_next * 0.618034 + COUNT * 0.1, 1.0)), Transform3D(Basis.IDENTITY, at))
	var ink := tone.srgb_to_linear()
	set_instance_color(i, Color(ink.r, ink.g, ink.b, lerpf(SIZE.x, SIZE.y, clampf(force, 0.0, 1.0)) * (HEAVY if heavy else 1.0) * 0.5))


func burn_sec(_i: int) -> float:
	return SEC
