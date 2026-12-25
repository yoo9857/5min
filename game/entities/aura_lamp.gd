## 등불이 된 용사가 둘레를 비춘다 (AuraLight 가 쓴다). 나무 · 타워 · 조형물은 전역 값(hero_lamp.gdshaderinc)으로 제 셰이더가 받고,
## 마물은 닿는 거리 안의 가까운 몇 마리에만 빛을 덧씌운다 (foe_lamp.gdshader)
extends RefCounted

const SHADER := preload("res://game/entities/foe_lamp.gdshader")
const MAX_FOES := 24
## 단계마다 불빛의 색 (선형) · 세기
const HUES: Array[Color] = [Color(1.0, 0.42, 0.12), Color(1.0, 0.56, 0.16), Color(1.0, 0.34, 0.08)]
const FORCE: Array[float] = [0.8, 1.25, 1.7]
## 타격 축복이 터질 때 둘레를 물들이는 빛 (선형, 세기까지)
const HOLY := Color(1.70, 1.22, 0.48)
## 마물을 다시 고르는 사이 (초)
const PICK_SEC := 0.12
## 나타나거나 사라지는 동안(흐릿할 때)은 깊이를 쓰지 않아 뒤의 빛이 비친다 → 씌우지 않는다
const SOLID := 0.999

var _hue := Color.WHITE
var _reach := 1.0
var _lit: Array[SpriteVisual] = []
var _skins := {}
var _pick := 0.0


## step = 몸 오로라 단계, 0 = 타격 축복의 빛
func _init(step: int, reach: float) -> void:
	var i := clampi(step, 1, HUES.size()) - 1
	_hue = HUES[i] * FORCE[i] if step > 0 else HOLY
	_reach = reach


func follow(tree: SceneTree, delta: float, at: Vector3, power: float) -> void:
	var hue := _hue * power
	RenderingServer.global_shader_parameter_set(&"hero_lamp", Vector4(at.x, at.y, at.z, _reach if power > 0.01 else 0.0))
	RenderingServer.global_shader_parameter_set(&"hero_lamp_hue", Vector3(hue.r, hue.g, hue.b))
	_pick -= delta
	if _pick <= 0.0 or power <= 0.01:
		_pick = PICK_SEC
		_choose(tree, at if power > 0.01 else Vector3.INF)
	for skin: SpriteVisual in _lit:
		if is_instance_valid(skin):
			skin.material_overlay = _skin_for(skin) if skin.modulate.a >= SOLID else null


func _choose(tree: SceneTree, at: Vector3) -> void:
	var now: Array[SpriteVisual] = []
	if at.is_finite():
		for foe: Monster in Foes.all(tree):
			if foe._sprite != null and now.size() < MAX_FOES and foe.global_position.distance_squared_to(at) < _reach * _reach:
				now.append(foe._sprite)
	for skin: SpriteVisual in _lit:
		if is_instance_valid(skin) and not skin in now:
			skin.material_overlay = null
	_lit = now


func _skin_for(sprite: SpriteVisual) -> ShaderMaterial:
	var cel := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var sheet: Texture2D = (cel as AtlasTexture).atlas if cel is AtlasTexture else cel
	if not _skins.has(sheet):
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("pose", sheet)
		_skins[sheet] = mat
	return _skins[sheet]


func clear() -> void:
	RenderingServer.global_shader_parameter_set(&"hero_lamp", Vector4.ZERO)
	for skin: SpriteVisual in _lit:
		if is_instance_valid(skin):
			skin.material_overlay = null
	_lit.clear()
	_skins.clear()
