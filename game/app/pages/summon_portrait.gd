## 초상 원본을 공유하는 소환용 리그. 관절과 눈은 원화 픽셀 좌표, 시간은 공개 순간 기준이다.
extends MeshInstance2D

const PORTRAIT := preload("res://game/app/pages/summon_portrait.gdshader")
const POSES := "res://data/config/summon_poses.json"

static var _poses: Dictionary = {}
static var _surface: QuadMesh
var _ink := ShaderMaterial.new()
var _extent: Vector2
var _tip: Vector2
var _hand: Vector2
var _eyes: Vector2
var _offset := 0.0
var _lift := 0.0
var id := ""


func _init() -> void:
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _poses.is_empty():
		_poses = JsonIO.read(POSES).get("data", {})
	if _surface == null:
		_surface = QuadMesh.new()
		_surface.size = Vector2.ONE
		_surface.subdivide_width = 32
		_surface.subdivide_depth = 40
	mesh = _surface
	_ink.shader = PORTRAIT
	material = _ink


func bind_hero(hero: String, art: Texture2D, slot: int) -> void:
	id = hero
	texture = art
	_offset = fmod(float(slot) * 1.778 + float(hero.length()) * 0.38, TAU)
	var rig: Dictionary = _poses.get(hero, {})
	if art == null or rig.is_empty():
		id = ""
		return
	for key: String in ["neck", "hair", "hem", "hand", "focus", "size"]:
		var v: Array = rig[key]
		_ink.set_shader_parameter("extent" if key == "size" else key, Vector2(v[0], v[1]))
	_eyes = Vector2.ZERO
	for key: String in ["eye_l", "eye_r"]:
		var v: Array = rig[key]
		_ink.set_shader_parameter(key, Vector4(v[0], v[1], v[2], v[3]))
		_eyes += Vector2(v[0], v[1]) * 0.5
	_extent = _ink.get_shader_parameter("extent")
	_tip = _ink.get_shader_parameter("focus")
	_hand = _ink.get_shader_parameter("hand")


func eye_center() -> Vector2:
	return _eyes / _extent


func opacity(value: float) -> void:
	_ink.set_shader_parameter("opacity", value)


func glow_at() -> Vector2:
	var point := _hand + Vector2(0.0, -7.0 * _lift) + (_tip - _hand).rotated(-0.065 * _lift)
	return position + (point / _extent - Vector2.ONE * 0.5) * scale


func pose(center: Vector2, span: Vector2, t: float, tint: Color, entrance: float = 0.0, shade: float = 0.0, flash: float = 0.0, action_t: float = -1.0) -> void:
	visible = true
	position = center
	scale = span
	var beat := t * 3.2 + _offset
	var wind := sin(beat - 0.6) * 0.58 + sin(beat * 1.6 - 1.8) * 0.29
	var blink := 1.0 - smoothstep(0.02, 0.092, absf(fposmod(t + _offset * 0.3, 3.45) - 2.18))
	var nod := 0.027 * sin(beat - 0.72) - 0.07 * entrance
	_lift = sin(beat + 0.5) * 0.54 + entrance * 1.35
	if action_t >= 0.0:
		var cast := smoothstep(0.43, 0.71, action_t) - smoothstep(0.77, 1.3, action_t)
		var follow := sin(clampf((action_t - 0.59) * 5.5, 0.0, PI))
		if id in ["mage", "frost_witch", "warlock", "druid", "priest", "pyromancer", "bellkeeper", "archivist"]:
			_lift += 1.55 * cast
			nod -= 0.065 * cast
			wind += 1.05 * follow
		else:
			nod += 0.085 * cast - 0.045 * follow
			_lift += 0.96 * follow
			entrance -= 1.15 * cast
			wind += 0.7 * cast
	if id in ["paladin", "knight"]:
		wind *= 0.45
	_ink.set_shader_parameter("blink", blink)
	_ink.set_shader_parameter("breath", sin(beat) + entrance)
	_ink.set_shader_parameter("nod", nod)
	_ink.set_shader_parameter("wind", wind + 0.92 * entrance)
	_ink.set_shader_parameter("lift", _lift)
	_ink.set_shader_parameter("shade", shade)
	_ink.set_shader_parameter("flash", flash)
	_ink.set_shader_parameter("tint", tint)
