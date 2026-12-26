## 신의 축복 3단계의 잿불룡: 큰 원화 한 장을 관절처럼 휘어 (radiance_puppet) 몸을 일으키고, 머리를 내밀고, 날개를 치게 한다. 용사의 뒤에 놓는다
extends Control

const Background := preload("res://core/background.gd")
const Puppet := preload("res://game/app/radiance_puppet.gd")
const SHADER := preload("res://game/ui/radiance_beast.gdshader")
## 떠 있을 때만 메모리에 있다 (1536 × 868)
const ART := "res://art/fx/rite_dragon.png"
## 그림 속의 입 (머리에서, 너비의 배수)
const MOUTH := Vector2(0.0, 0.062)

var _tex: Texture2D
var _ends := PackedVector2Array()
var _mat := ShaderMaterial.new()
var _head := Vector2.ZERO
var _wide := 1.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mat.shader = SHADER
	_mat.set_shader_parameter("grade", 3.0)
	material = _mat


func wake() -> void:
	if _tex != null:
		return
	var ready_soon := ResourceLoader.load_threaded_get_status(ART) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	_tex = (ResourceLoader.load_threaded_get(ART) if ready_soon else load(ART)) as Texture2D


## 창을 여는 동안 뒤에서 그림을 읽어 두고, 다 읽으면 보이지 않게 한 번 그린다 (의식을 시작하는 순간 멈칫하지 않게)
func rehearse(first: bool) -> void:
	if first and _tex == null:
		Background.read(ART, "Texture2D")
	elif _tex == null and ResourceLoader.load_threaded_get_status(ART) == ResourceLoader.THREAD_LOAD_LOADED:
		wake()
	if _tex != null:
		pose(size * 0.5, size.x * 0.2, 0.0, 0.0, 0.004, 1.0, 0.0, 0.0, 0.0)
	visible = _tex != null


## head = 머리의 자리 (px), wide = 날개 끝에서 끝까지 (px), beat = 때 (초), eyes · seen · rear = 눈 · 몸 · 일으킨 몫, lunge = 덮침, roar = 불숨, fire = 아래의 불빛
func pose(head: Vector2, wide: float, beat: float, eyes: float, seen: float, rear: float, lunge: float, roar: float, fire: float) -> void:
	if _tex == null:
		return
	var ratio := float(_tex.get_height()) / _tex.get_width()
	_head = head + Vector2(0.0, (0.040 * lunge + 0.018 * roar) * wide)
	_wide = wide * (1.0 + 0.10 * lunge + 0.05 * roar)
	_ends = Puppet.dragon(head, _wide, ratio, beat, rear, lunge, roar)
	for pair: Array in [["clock", beat], ["beast_ratio", ratio], ["beast_eyes", eyes], ["beast_show", seen], ["beast_fire", fire], ["beast_glare", Calm.light()]]:
		_mat.set_shader_parameter(pair[0], pair[1])
	queue_redraw()


func mouth() -> Vector2:
	return _head + MOUTH * _wide


func _draw() -> void:
	if not _ends.is_empty():
		Puppet.paint(self, _tex, _ends, Color.WHITE)
