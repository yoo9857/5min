## 무기 탭 상세 판의 큰 무기 그림: 등급 색 빛 위에 무기가 둥실 떠 있고 천천히 흔들린다. play_equip() = 장착 연출(번쩍 + 튀어 오름).
## 빛은 뽑기와 같은 부드러운 빛살 그림(art/gacha/rays_stage.png)을 천천히 돌린다 (없으면 번짐 원만).
class_name WeaponArtView
extends Control

const RAYS_ART := "res://art/gacha/rays_stage.png"
const BOB_PX := 8.0
const BOB_SEC := 2.4
const SWAY := 0.05
const FILL := 0.86
const EQUIP_SEC := 0.45

var _tex: Texture2D
var _glow := Color.WHITE
var _rays: Texture2D
var _t := 0.0
var _equip_t := -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays = load(RAYS_ART) as Texture2D if ResourceLoader.exists(RAYS_ART) else null


func show_weapon(tex: Texture2D, glow: Color) -> void:
	_tex = tex
	_glow = glow
	queue_redraw()


func texture() -> Texture2D:
	return _tex


func play_equip() -> void:
	_equip_t = 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	if _equip_t >= 0.0:
		_equip_t += delta
		if _equip_t >= EQUIP_SEC:
			_equip_t = -1.0
	queue_redraw()


func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var center := size * 0.5
	var reach := minf(size.x, size.y) * 0.62
	for i: int in 5:
		draw_circle(center, reach * (0.9 - i * 0.16), Color(_glow, 0.07))
	if _rays != null:
		draw_set_transform(center, _t * 0.25, Vector2.ONE)
		draw_texture_rect(_rays, Rect2(Vector2(-reach, -reach), Vector2(reach, reach) * 2.0), false, Color(_glow.lightened(0.3), 0.45))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _tex == null:
		return
	var pop := 0.0
	if _equip_t >= 0.0:
		pop = sin(PI * _equip_t / EQUIP_SEC)
	var fit := minf(size.x / _tex.get_width(), size.y / _tex.get_height()) * FILL * (1.0 + 0.12 * pop)
	var pic := Vector2(_tex.get_size()) * fit
	var bob := sin(_t * TAU / BOB_SEC) * BOB_PX
	draw_set_transform(center + Vector2(0, bob), sin(_t * 1.3) * SWAY, Vector2.ONE)
	draw_texture_rect(_tex, Rect2(-pic * 0.5, pic), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if pop > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.35 * pop))
