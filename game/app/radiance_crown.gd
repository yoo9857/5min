## 「신의 축복」을 올린 뒤: 새 단계의 월계관이 떨어져 박히고, 금빛 이름을 빛 한 줄기가 훑고 지나간다 (radiance_rite 가 때를 알려 준다)
extends Control

const Omen := preload("res://game/app/radiance_omen.gd")
const Rung := preload("res://game/app/radiance_rung.gd")
const Ink := preload("res://game/app/radiance_ink.gd")
const GOLD := preload("res://game/app/pages/enhance_number.gdshader")
const RAYS := preload("res://art/gacha/rays_stage.png")
const DROP := 0.22
const PX := 78

var step := 1
var title := ""
var tone := Color.WHITE
var _glory := Control.new()
var _bead := ColorRect.new()
var _orb := ShaderMaterial.new()
var _letters := Control.new()
var _gold := ShaderMaterial.new()
var _age := -1.0
var _seen := 0.0
var _clock := 0.0
## 큰 글자를 미리 한 번 찍어 두었는가: 처음 찍는 데 20 ~ 40ms 가 걸려, 이름이 뜨는 순간에 찍으면 화면이 멈칫한다
var _inked := false


func _init() -> void:
	var mix := ShaderMaterial.new()
	mix.shader = preload("res://game/ui/light_mix.gdshader")
	_glory.material = mix
	_orb.shader = Rung.FIRE
	_orb.set_shader_parameter("orb_fire", load(Rung.FLAME))
	_bead.material = _orb
	_gold.shader = GOLD
	_letters.material = _gold
	for part: Control in [self, _glory, _bead, _letters]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for part: Control in [_glory, _bead]:
		part.show_behind_parent = true
		add_child(part)
	add_child(_letters)
	_glory.draw.connect(_draw_glory)
	_letters.draw.connect(_draw_letters)


func wear(p_step: int, holy: bool, p_title: String, p_tone: Color) -> void:
	step = p_step
	_inked = _inked and title == p_title
	title = p_title
	tone = p_tone
	_orb.set_shader_parameter("grade", float(step))
	_orb.set_shader_parameter("orb_holy", float(holy))
	_orb.set_shader_parameter("strength", 1.5)


## 월계관이 놓이는 네모 (이 노드 안)
func crest() -> Rect2:
	var side := size.y * 0.64
	return Rect2((size.x - side) * 0.5, 0.0, side, side)


func seen() -> float:
	return _seen


## age = 떨어지기 시작한 뒤의 초 (음수면 아직), leave = 남은 몫
func play(age: float, leave: float) -> void:
	_age = age
	_clock = Time.get_ticks_msec() * 0.001
	_seen = clampf(age / 0.14, 0.0, 1.0) * leave
	visible = _seen > 0.0 or (not _inked and size.y > 100.0)
	if not visible:
		return
	_inked = true
	modulate.a = _seen
	var box := crest()
	var land := _land()
	var eye := box.size.x * Rung.EYE_WIDE * land
	_bead.size = Vector2.ONE * eye
	_bead.position = box.get_center() + (Rung.EYE - Vector2(0.5, 0.5)) * box.size.x * land - _bead.size * 0.5
	_orb.set_shader_parameter("clock", _clock)
	_orb.set_shader_parameter("orb_seen", _seen)
	_letters.position = Vector2(0.0, box.end.y - 4.0)
	_letters.size = Vector2(size.x, size.y - box.end.y + 4.0)
	_letters.pivot_offset = _letters.size * 0.5
	var rise := clampf((age - 0.16) / 0.26, 0.0, 1.0)
	_letters.modulate.a = minf(1.0, rise * 1.6)
	_letters.scale = Vector2.ONE * (1.0 + 0.55 * pow(1.0 - rise, 3.0))
	_gold.set_shader_parameter("sheet", _letters.size.y)
	_gold.set_shader_parameter("sweep", lerpf(size.x * 0.12, size.x * 0.95, clampf((age - 0.50) / 0.70, 0.0, 1.0)) if age < 1.2 else -200.0)
	for part: Control in [self, _glory, _letters]:
		part.queue_redraw()


## 떨어져 박히며 한 번 튀는 크기
func _land() -> float:
	var t := minf(1.0, _age / DROP)
	return lerpf(2.6, 1.0, t * t) + 0.10 * sin(PI * clampf((_age - DROP) / 0.18, 0.0, 1.0)) * (1.0 if t >= 1.0 else 0.0)


func _draw_glory() -> void:
	var hub := crest().get_center()
	var side := crest().size.x
	var hit := exp(-maxf(0.0, _age - DROP) * 6.0) * (1.0 if _age >= DROP else 0.0)
	var turn := _clock * 0.22
	Omen.light(_glory, RAYS, hub, Vector2.ONE * side * (2.6 + 0.8 * hit), tone, (0.34 + 0.06 * sin(_clock * 3.1) + 0.6 * hit) * _seen, turn)
	Omen.light(_glory, Omen.GLOW, hub, Vector2.ONE * side * 1.5, tone, (0.55 + 0.9 * hit * Calm.light()) * _seen)
	var run := clampf((_age - DROP) / 0.45, 0.0, 1.0)
	if run > 0.0 and run < 1.0:
		var wide := side * lerpf(0.9, 2.7, 1.0 - pow(1.0 - run, 2.5))
		Omen.hoop(_glory, hub, wide * 0.5, side * 0.42, tone, 1.2 * pow(1.0 - run, 2.0) * _seen, 0.0, 1.0)


func _draw() -> void:
	var box := crest()
	var side := box.size.x
	draw_set_transform(box.get_center(), 0.0, Vector2.ONE * _land())
	draw_texture_rect(Rung.CRESTS[step - 1], Rect2(-box.size * 0.5, box.size), false)
	draw_set_transform(Vector2.ZERO)
	if _age >= DROP:
		Ink.line(self, str(step), Rect2(box.position.x + side * 0.3, box.position.y + side * (Rung.SHIELD.y - 0.11), side * 0.4, side * 0.2), roundi(side * 0.17), Color("fff2d0"), 0.5)


func _draw_letters() -> void:
	if title.is_empty() or _letters.size.y < 20.0:
		return
	var font := get_theme_font("font")
	var px := Ink.fitted(font, title, mini(PX, roundi(_letters.size.y * 0.74)), _letters.size.x - 20.0)
	var at := Vector2((_letters.size.x - Ink.wide(font, title, px)) * 0.5, _letters.size.y * 0.5 + (font.get_ascent(px) - font.get_descent(px)) * 0.5)
	_letters.draw_string_outline(font, at + Vector2(0.0, 5.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 16, Color(0.04, 0.02, 0.07, 0.55))
	_letters.draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 13, Color("2a1206"))
	_letters.draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
