## 무기 전시대. 고정 배경 위에서만 광원과 무기를 그린다.
class_name WeaponArtView
extends Control

const RAYS := preload("res://art/gacha/rays_stage.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
const INK := preload("res://game/ui/weapon_ink.gdshader")
const EQUIP_SEC := 0.54
## 세워서 보일 때: 비스듬한 그림을 더 일으키는 각도, 방 그림(summon_bg)의 바닥 원이 있는 높이
const UPRIGHT := -0.42
const CIRCLE := 0.707

## 키 큰 전시대: 무기를 세워 방 한가운데 크게 띄운다 (가로 화면). 끄면 세로 화면의 낮은 전시대
var standing := false:
	set(value):
		standing = value
		material = null
		if value:
			var ink := ShaderMaterial.new()
			ink.shader = INK
			material = ink
## 세운 무기의 그림자가 떨어지는 높이 (배경 그림의 바닥)
var ground := CIRCLE
var _tex: Texture2D
var _glow := Color.WHITE
var _t := 0.0
var _equip_t := -1.0
var _entrance := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visibility_changed.connect(_sync)
	_sync()


func _sync() -> void:
	set_process(is_visible_in_tree())


func show_weapon(tex: Texture2D, glow: Color) -> void:
	if tex != _tex:
		_entrance = 0.0 if is_visible_in_tree() else 1.0
		_equip_t = -1.0
	_tex = tex
	_glow = glow.lightened(0.22)
	queue_redraw()


func texture() -> Texture2D:
	return _tex


func play_equip() -> void:
	_equip_t = 0.0


func _process(delta: float) -> void:
	_t += delta
	_entrance = minf(1.0, _entrance + delta / 0.18)
	if _equip_t >= 0.0:
		_equip_t += delta
		if _equip_t >= EQUIP_SEC:
			_equip_t = -1.0
	queue_redraw()


func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0 or _tex == null:
		return
	var floor_y := size.y * ground if standing else minf(size.y * 0.81, size.y - 98)
	var center := Vector2(size.x * (0.5 if standing else 0.48), (floor_y + 46) * 0.5)
	var span := minf(size.x, size.y) * 0.94
	var rays := minf(size.x * 0.5, center.y) if standing else span
	var pop := sin(PI * maxf(_equip_t, 0) / EQUIP_SEC)
	var start := pow(1.0 - _entrance, 3)
	var glow := _glow.lerp(Color("fff4c0"), pop)
	var floor_at := Vector2(center.x, floor_y)
	draw_texture_rect(GLOW, Rect2(floor_at - Vector2(92, 15), Vector2(184, 30)), false, Color("5a301299") if standing else Color("080624cb"))
	draw_texture_rect(GLOW, Rect2(floor_at - Vector2(110, 9), Vector2(220, 18)), false, Color(glow, 0.67))
	draw_set_transform(center, _t * 0.12)
	draw_texture_rect(RAYS, Rect2(-rays, -rays, rays * 2, rays * 2), false, Color(glow, 0.31 + pop * 0.35))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(GLOW, Rect2(center - Vector2.ONE * span * 0.5, Vector2.ONE * span), false, Color(glow, 0.65))
	for i: int in 17:
		var phase := fposmod(i * 0.34 + _t * (0.11 + (i % 4) * 0.017), 1.0)
		var at := floor_at + Vector2(sin(i * 9.9 + phase * 1.2) * span * 0.44, -phase * size.y * 0.76)
		var radius := 3.0 + 7.0 * sin(phase * PI)
		draw_texture_rect(STAR if i % 4 == 0 else GLOW, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, Color(glow, sin(phase * PI)))
	var fit := minf((size.x * 1.1 if standing else size.x - 49) / _tex.get_width(), (floor_y - 48) * (0.86 if standing else 1.0) / _tex.get_height())
	var tilt := UPRIGHT if standing else 0.0
	var pic := _tex.get_size() * fit * (1.0 + 0.095 * pop - 0.13 * start)
	draw_set_transform(center + Vector2(0, sin(_t * 2.15) * 5 + 10 * start), tilt + sin(_t * 1.3) * 0.027 - 0.08 * start)
	draw_texture_rect(_tex, Rect2(-pic * 0.5 + Vector2(0, 8), pic), false, Color("5a30124d") if standing else Color("0608228c"))
	draw_texture_rect(_tex, Rect2(-pic * 0.5, pic), false)
	if pop > 0.0:
		draw_texture_rect(_tex, Rect2(-pic * 0.5, pic), false, Color(2.5, 2.0, 1.6, 0.6 * pop))
		draw_set_transform(Vector2.ZERO)
		for i: int in 10:
			var pos := center + Vector2.from_angle(i * TAU / 10.0 + 0.18) * span * (0.21 + 0.33 * _equip_t / EQUIP_SEC)
			draw_texture_rect(STAR, Rect2(pos - Vector2(22, 22), Vector2(44, 44)), false, Color(1, 0.93, 0.62, pop))
