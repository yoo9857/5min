## 스페셜 스킬 (용사마다 하나인 필살기) 한 칸: 뒤의 둥근 빛 · 원으로 오린 스킬 그림 · 전설 테 · 쿨타임 숫자.
## 그림은 SkillArt.special (art/skills/special/, tools/art/gen_skills.py special-*). 준비되면 빛이 훑고 테 안쪽이 숨 쉬며 별빛이 돈다 —
## 움직임은 special_skill.gdshader 가 TIME 으로 하므로 스크립트는 쿨타임 숫자가 바뀔 때와 준비 완료 번쩍임 동안만 일한다.
class_name SpecialSkillView
extends Control

const SHADER := preload("res://game/ui/special_skill.gdshader")
## 뒤의 빛은 칸보다 이만큼 크게 · 그림은 테 구멍보다 이만큼 더 (테 밑으로 들어가 틈이 안 보이게)
const AURA_SCALE := 1.7
const UNDER_FRAME := 0.012
## 준비 완료 번쩍임이 사라지는 시간(초) · 쿨타임 숫자 크기(칸 크기 비율)
const FLASH_SEC := 0.45
const COUNT_SHARE := 0.32

var special_id := ""
var _aura: ColorRect
var _art: TextureRect
var _frame: TextureRect
var _count: Label
var _art_mat: ShaderMaterial
var _aura_mat: ShaderMaterial
var _flash := 0.0
var _shown_count := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aura_mat = ShaderMaterial.new()
	_aura_mat.shader = SHADER
	_aura_mat.set_shader_parameter("aura", true)
	_aura = ColorRect.new()
	_aura.material = _aura_mat
	_aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_aura)
	_art_mat = ShaderMaterial.new()
	_art_mat.shader = SHADER
	_art = _layer()
	_art.material = _art_mat
	_frame = _layer()
	_count = UiTheme.label("", 32, UiTheme.TEXT)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_count.visible = false
	add_child(_count)
	resized.connect(_place)
	set_process(false)


## 그림이 없으면 false (칸은 비어 있다)
func setup(p_special_id: String) -> bool:
	special_id = p_special_id
	var look := SkillArt.special(p_special_id)
	if look.is_empty():
		_art.texture = null
		_frame.texture = null
		_aura.visible = false
		return false
	_art.texture = look["art"]
	_frame.texture = look["frame"]
	_aura.visible = true
	var radius := float(look["hole"]) * 0.5 + UNDER_FRAME
	for mat: ShaderMaterial in [_art_mat, _aura_mat]:
		mat.set_shader_parameter("glow", look["glow"])
		mat.set_shader_parameter("radius", radius)
	set_cooldown(0.0, 0.0)
	return true


## remain 초 남음 / 전체 total 초. 0 이면 준비 완료 (빛이 돈다)
func set_cooldown(remain: float, total: float) -> void:
	var share := clampf(remain / total, 0.0, 1.0) if total > 0.0 else 0.0
	_art_mat.set_shader_parameter("remain", share)
	_aura_mat.set_shader_parameter("remain", share)
	var whole := ceili(remain) if remain > 0.0 else 0
	if whole != _shown_count:
		_shown_count = whole
		_count.text = str(whole)
		_count.visible = whole > 0


## 쿨타임이 끝난 순간 한 번 크게 번쩍
func flash_ready() -> void:
	_flash = 1.0
	set_process(true)


func is_ready() -> bool:
	return _shown_count <= 0


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta / FLASH_SEC)
	_art_mat.set_shader_parameter("flash", _flash)
	_aura_mat.set_shader_parameter("flash", _flash)
	if _flash <= 0.0:
		set_process(false)


func _layer() -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rect)
	return rect


func _place() -> void:
	var side := minf(size.x, size.y)
	var aura := side * AURA_SCALE
	_aura.position = (size - Vector2(aura, aura)) * 0.5
	_aura.size = Vector2(aura, aura)
	_count.add_theme_font_size_override("font_size", int(side * COUNT_SHARE))
