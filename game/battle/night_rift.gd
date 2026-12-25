## 시공의 틈 하나의 모습 (NightWatch 가 세운다): 땅이 갈라지고(build) → 허공이 찢겨 다른 시대가 비치고(open) → 남은 시간만큼 고리가 타들어 가고(burn) → 오그라들며 닫힌다(collapse).
## 규칙은 모른다. 시간은 _process 로 흐르고 스스로 사라진다.
extends Node3D

const AIR := preload("res://game/battle/rift.gdshader")
const GROUND := preload("res://game/battle/rift_floor.gdshader")
const WORLDS := preload("res://art/fx/rift_worlds.png")
const PATCH := preload("res://game/battle/ground_patch.gd")
const SIZE := Vector2(7.6, 7.8)
## 풀 · 나무(0)를 그린 다음, 용사 · 필살기 앞. 앞에 선 나무는 깊이로 틈을 가린다
const AIR_PRIORITY := 1
const FLOOR_WIDTH := 11.5
const OPEN_SEC := 0.62
const SHUT_SEC := 0.36
const WAVE_SEC := 0.85
const FADE_SEC := 2.4
## 남은 시간이 이 몫보다 적으면 가장자리가 떨기 시작한다
const URGENT := 0.35

enum Stage { CRACKING, OPEN, SHUT }

var _stage := Stage.CRACKING
var _air: ShaderMaterial
var _floor: ShaderMaterial
var _t := 0.0
var _lead := 1.0
var _burst := 0.0
var _wave := 0.0
var _sealed := false


func build(layout: MapLayout, gate: String, world: Dictionary, lead: float) -> void:
	name = "Rift_" + gate
	_lead = maxf(0.1, lead)
	var at := layout.gate_position(gate)
	var hue := Color(str(world["color"]))
	_air = ShaderMaterial.new()
	_air.shader = AIR
	_air.render_priority = AIR_PRIORITY
	_air.set_shader_parameter("worlds", WORLDS)
	_air.set_shader_parameter("view", float(world["view"]))
	_air.set_shader_parameter("pull", maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0))))
	_floor = ShaderMaterial.new()
	_floor.shader = GROUND
	_floor.render_priority = -9
	for mat: ShaderMaterial in [_air, _floor]:
		mat.set_shader_parameter("hue", hue)
		mat.set_shader_parameter("seed", float(gate.hash() % 71))
	var quad := QuadMesh.new()
	quad.size = SIZE
	quad.center_offset.y = SIZE.y * 0.48
	var pane := MeshInstance3D.new()
	pane.mesh = quad
	pane.material_override = _air
	pane.position = Vector3(at.x, layout.ground_height_at(at), at.y)
	pane.extra_cull_margin = SIZE.y
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	add_child(PATCH.square(layout, at, FLOOR_WIDTH, _floor, PATCH.LIFT))
	_show()


func open() -> void:
	_stage = Stage.OPEN
	_t = 0.0
	_burst = 1.0
	_wave = 1.0


## left = 남은 시간의 몫 (1 → 0)
func burn(left: float) -> void:
	_floor.set_shader_parameter("left", left)
	var heat := smoothstep(URGENT, 0.0, left)
	_floor.set_shader_parameter("heat", heat)
	_air.set_shader_parameter("heat", heat)


## sealed = 문지기를 쓰러뜨려 닫았다 (빛나며 충격파), 아니면 상처를 남기고 스러진다
func collapse(sealed: bool) -> void:
	_stage = Stage.SHUT
	_sealed = sealed
	_t = 0.0
	_burst = 1.0
	_wave = 1.0 if sealed else 0.55
	_floor.set_shader_parameter("left", 0.0)


func _process(delta: float) -> void:
	_t += delta
	_burst = maxf(0.0, _burst - delta * 2.1)
	_wave = maxf(0.0, _wave - delta / WAVE_SEC)
	if _stage == Stage.SHUT and _t >= FADE_SEC:
		queue_free()
		return
	_show()


func _show() -> void:
	var spread := 0.0
	var crack := 1.0
	var glow := 1.0
	match _stage:
		Stage.CRACKING:
			var k := clampf(_t / _lead, 0.0, 1.0)
			crack = 0.18 + 0.82 * k * k
			spread = 0.03 * smoothstep(0.45, 1.0, k)
			glow = smoothstep(0.0, 0.25, k)
			_air.set_shader_parameter("heat", 0.4 * smoothstep(0.5, 1.0, k))
		Stage.OPEN:
			var k := clampf(_t / OPEN_SEC, 0.0, 1.0)
			spread = 1.0 - pow(1.0 - k, 3.0) * cos(k * 7.5) if k < 1.0 else 1.0 + 0.025 * sin(_t * 1.9)
		Stage.SHUT:
			var k := clampf(_t / SHUT_SEC, 0.0, 1.0)
			spread = (1.0 - k * k) + 0.02
			glow = 1.0 - smoothstep(0.35 if _sealed else 0.7, 1.0, _t / FADE_SEC)
			crack = 1.0 if _sealed else 0.8
			_air.set_shader_parameter("fade", 1.0 - smoothstep(SHUT_SEC, SHUT_SEC + 0.3, _t))
	_air.set_shader_parameter("spread", spread)
	_air.set_shader_parameter("burst", _burst * Calm.light())
	_floor.set_shader_parameter("crack", crack)
	_floor.set_shader_parameter("glow", glow)
	_floor.set_shader_parameter("wave", _wave)
