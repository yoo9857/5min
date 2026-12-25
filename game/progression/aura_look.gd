## 오로라 빛의 모양 (전투 AuraLight 와 로비 AuraLight2D 가 같이 쓴다): 판의 크기 · 셰이더 값.
## 노드를 모르는 가벼운 클래스다: 로비가 전투 용사(HeroRig)를 읽지 않게 한다 (docs/PERFORMANCE.md 「첫 화면」)
class_name AuraLook
extends RefCounted

## 장막의 판 (용사 키의 배수) · 발밑 아래로 남기는 몫
const VEIL := Vector2(1.5, 1.6)
const FOOT := 0.12
## 무기 그림 둘레로 남기는 자리 (용사 키의 배수)
const MARGIN := 0.09
const LEAN := 0.34
## 빛나는 순간이 사그라지는 빠르기 · 달리는 쪽으로 눕는 빠르기 (1초에)
const FADE := 2.6
const FOLLOW := 5.0


static func material(shader: Shader, step: int, gain := 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("grade", float(step))
	mat.set_shader_parameter("gain", gain)
	mat.set_shader_parameter("area", VEIL)
	mat.set_shader_parameter("foot", FOOT)
	return mat


## whole = 무기 그림의 크기 (용사 키의 배수)
static func blade(shader: Shader, step: int, tex: Texture2D, whole: Vector2, gain := 1.0) -> ShaderMaterial:
	var mat := material(shader, step, gain)
	var cut := SpriteVisual.cut_of(tex)
	mat.set_shader_parameter("blade", true)
	mat.set_shader_parameter("sheet", cut["sheet"])
	mat.set_shader_parameter("cell", cut["cell"])
	mat.set_shader_parameter("area", whole + Vector2.ONE * MARGIN * 2.0)
	mat.set_shader_parameter("per", Vector2.ONE / whole)
	return mat


static func tune(mat: ShaderMaterial, t: float, flare: float, lean: float, alpha: float) -> void:
	mat.set_shader_parameter("clock", t)
	mat.set_shader_parameter("flare", flare * Calm.light())
	mat.set_shader_parameter("lean", lean)
	mat.set_shader_parameter("show", alpha)
