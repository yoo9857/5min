## 오로라 · 무기 빛의 모양 (전투 AuraLight 와 로비 AuraLight2D 가 같이 쓴다): 판의 크기 · 셰이더 값 · 무기 빛의 세기.
## 노드를 모르는 가벼운 클래스다: 로비가 전투 용사(HeroRig)를 읽지 않게 한다 (docs/PERFORMANCE.md 「첫 화면」)
class_name AuraLook
extends RefCounted

enum Part { FIRE, BLADE, POOL }

## 몸 둘레 불빛의 판 (용사 키의 배수) · 발밑 아래로 남기는 몫
const BODY := Vector2(1.5, 1.62)
const FOOT := 0.20
## 땅을 비추는 거리 (용사 키의 배수, 1 ~ 3단계)
const REACH: Array[float] = [1.25, 1.65, 2.1]
## 무기의 빛이 번질 자리 (용사 키의 배수)
const MARGIN := 0.26
const LEAN := 0.17
## 달리는 반대쪽으로 빛이 흘러 남는 만큼
const DRAG := 1.3
## 빛나는 순간이 사그라지는 빠르기 · 달리는 쪽으로 눕는 빠르기 (1초에)
const FADE := 2.6
const FOLLOW := 5.0


static func material(shader: Shader, part: Part, step: int, area: Vector2, gain := 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("part", part)
	mat.set_shader_parameter("grade", float(step))
	mat.set_shader_parameter("gain", gain)
	mat.set_shader_parameter("area", area)
	mat.set_shader_parameter("foot", FOOT)
	return mat


static func reach(step: int) -> float:
	return REACH[clampi(step, 1, REACH.size()) - 1]


## 무기 빛의 세기 0 ~ 1: 강화 단계(balance equip.enhance_glow)를 따라 짙어지고, 무기 오로라가 더해진다
static func power(level: int, aura: int) -> float:
	var rule: Dictionary = GameDB.bal("equip.enhance_glow", {})
	var from := int(rule.get("from", 5))
	var out := 0.0
	if level >= from:
		out = lerpf(float(rule.get("least", 0.2)), 1.0, clampf(float(level - from) / maxf(1.0, float(rule.get("full", 15)) - from), 0.0, 1.0))
	if aura > 0:
		out = maxf(out, float(rule.get("aura_least", 0.35))) + float(rule.get("aura_step", 0.08)) * aura
	return minf(out, 1.2)


## whole = 무기 그림의 크기 (용사 키의 배수), tone = 무기의 빛 색, force = power(), ember = 무기 오로라 단계
static func blade(shader: Shader, tex: Texture2D, whole: Vector2, tone: Color, force: float, ember: int, gain := 1.0) -> ShaderMaterial:
	var mat := material(shader, Part.BLADE, 1, whole + Vector2.ONE * MARGIN * 2.0, gain)
	var cut := SpriteVisual.cut_of(tex)
	mat.set_shader_parameter("sheet", cut["sheet"])
	mat.set_shader_parameter("cell", cut["cell"])
	mat.set_shader_parameter("blade_halo", WeaponHalo.of(tex, whole, MARGIN))
	mat.set_shader_parameter("blade_whole", whole)
	mat.set_shader_parameter("blade_tone", Vector3(tone.r, tone.g, tone.b))
	mat.set_shader_parameter("blade_power", force)
	mat.set_shader_parameter("blade_ember", float(ember))
	return mat


static func tune(mat: ShaderMaterial, t: float, flare: float, lean: float, alpha: float) -> void:
	mat.set_shader_parameter("clock", t)
	mat.set_shader_parameter("flare", flare * Calm.light())
	mat.set_shader_parameter("lean", lean)
	mat.set_shader_parameter("show", alpha)


## 무기에서 본 하늘 쪽 (그림은 아래가 +y). turned = 무기 판의 안쪽 좌표로 옮긴 하늘
static func rise(mat: ShaderMaterial, turned: Vector2) -> void:
	mat.set_shader_parameter("blade_rise", Vector2(turned.x, -turned.y).normalized())
