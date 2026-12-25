## 무기 전시대. 고정 배경 위에서만 광원과 무기를 그린다.
class_name WeaponArtView
extends Control

const RAYS := preload("res://art/gacha/rays_stage.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
const INK := preload("res://game/ui/weapon_ink.gdshader")
const EQUIP_SEC := 0.54
const LIGHT := preload("res://game/ui/aura_light_2d.gdshader")
## 강화의 빛을 전투와 같은 결로 그리려고 무기의 긴 변을 용사 키의 이만큼으로 본다
const REACH := 0.72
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
		_front.use_parent_material = value
		if _light.material != null:
			(_light.material as ShaderMaterial).set_shader_parameter("cover", 1.0 if value else 0.0)
## 세운 무기의 그림자가 떨어지는 높이 (배경 그림의 바닥)
var ground := CIRCLE
var _tex: Texture2D
var _glow := Color.WHITE
var _t := 0.0
var _equip_t := -1.0
var _entrance := 1.0
## 무기에서 번져 나오는 빛 (강화 단계) 과 그 위의 무기
var _light := MeshInstance2D.new()
var _front := Control.new()
var _whole := Vector2.ONE
var _power := 0.0
var _flare := 0.0


func _init() -> void:
	_light.mesh = QuadMesh.new()
	_light.hide()
	add_child(_light)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_front.draw.connect(_draw_weapon)
	add_child(_front)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visibility_changed.connect(_sync)
	_sync()


func _sync() -> void:
	set_process(is_visible_in_tree())


## glow = 전시대의 등급 빛, tone · power = 무기에서 번져 나오는 빛의 색 · 세기 (AuraLook.power)
func show_weapon(tex: Texture2D, glow: Color, tone := Color.WHITE, power := 0.0) -> void:
	if power > 0.0 and (tex != _tex or power != _power or _light.material == null):
		_whole = tex.get_size() * REACH / maxf(tex.get_width(), tex.get_height())
		_light.material = AuraLook.blade(LIGHT, tex, _whole, tone, power)
		(_light.material as ShaderMaterial).set_shader_parameter("cover", 1.0 if standing else 0.0)
	_power = power
	_light.visible = power > 0.0
	if tex != _tex:
		_entrance = 0.0 if is_visible_in_tree() else 1.0
		_equip_t = -1.0
	_tex = tex
	_glow = glow.lightened(0.22)
	queue_redraw()


## 무기가 지금 놓인 자리 (전역) 와 기울기. 강화 의식(enhance_rite)이 여기서 무기를 집어 간다
func seat() -> Rect2:
	if _tex == null:
		return Rect2()
	var pose := _pose()
	var pic: Vector2 = pose[2]
	return Rect2(global_position + (pose[0] as Vector2) - pic * 0.5, pic)


func tilt() -> float:
	return float(_pose()[1])


## 의식이 도는 동안 전시대를 비운다
func lend(out: bool) -> void:
	_front.visible = not out
	_light.visible = not out and _power > 0.0
	_entrance = 1.0


func texture() -> Texture2D:
	return _tex


func play_equip() -> void:
	_equip_t = 0.0


## 강화에 성공한 순간: 빛이 크게 번졌다가 가라앉는다
func bloom() -> void:
	_flare = 1.6


func _process(delta: float) -> void:
	_t += delta
	_entrance = minf(1.0, _entrance + delta / 0.18)
	if _equip_t >= 0.0:
		_equip_t += delta
		if _equip_t >= EQUIP_SEC:
			_equip_t = -1.0
	_flare = maxf(0.0, _flare - AuraLook.FADE * 0.5 * delta)
	queue_redraw()
	_front.queue_redraw()


func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0 or _tex == null:
		return
	var floor_y := size.y * ground if standing else minf(size.y * 0.81, size.y - 98)
	var center := Vector2(size.x * (0.5 if standing else 0.48), (floor_y + 46) * 0.5)
	var span := minf(size.x, size.y) * 0.94
	var rays := minf(size.x * 0.5, center.y) if standing else span
	var pop := sin(PI * maxf(_equip_t, 0) / EQUIP_SEC)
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


## 지금의 [자리, 기울기, 그림 크기] (이 노드 안)
func _pose() -> Array:
	var floor_y := size.y * ground if standing else minf(size.y * 0.81, size.y - 98)
	var pop := sin(PI * maxf(_equip_t, 0) / EQUIP_SEC)
	var start := pow(1.0 - _entrance, 3)
	var fit := minf((size.x * 1.1 if standing else size.x - 49) / _tex.get_width(), (floor_y - 48) * (0.86 if standing else 1.0) / _tex.get_height())
	return [Vector2(size.x * (0.5 if standing else 0.48), (floor_y + 46) * 0.5 + sin(_t * 2.15) * 5 + 10 * start),
			(UPRIGHT if standing else 0.0) + sin(_t * 1.3) * 0.027 - 0.08 * start, _tex.get_size() * fit * (1.0 + 0.095 * pop - 0.13 * start)]


## 무기와 그 둘레의 빛
func _draw_weapon() -> void:
	if size.x < 2.0 or size.y < 2.0 or _tex == null:
		return
	var floor_y := size.y * ground if standing else minf(size.y * 0.81, size.y - 98)
	var center := Vector2(size.x * (0.5 if standing else 0.48), (floor_y + 46) * 0.5)
	var span := minf(size.x, size.y) * 0.94
	var pop := sin(PI * maxf(_equip_t, 0) / EQUIP_SEC)
	var pose := _pose()
	var place: Vector2 = pose[0]
	var turn: float = pose[1]
	var pic: Vector2 = pose[2]
	_shine(place, turn, pic)
	_front.draw_set_transform(place, turn)
	if _power <= 0.0 or standing:
		_front.draw_texture_rect(_tex, Rect2(-pic * 0.5 + Vector2(0, 8), pic), false, Color("5a30124d") if standing else Color("0608228c"))
	_front.draw_texture_rect(_tex, Rect2(-pic * 0.5, pic), false)
	if pop > 0.0:
		_front.draw_texture_rect(_tex, Rect2(-pic * 0.5, pic), false, Color(2.5, 2.0, 1.6, 0.6 * pop))
		_front.draw_set_transform(Vector2.ZERO)
		for i: int in 10:
			var pos := center + Vector2.from_angle(i * TAU / 10.0 + 0.18) * span * (0.21 + 0.33 * _equip_t / EQUIP_SEC)
			_front.draw_texture_rect(STAR, Rect2(pos - Vector2(22, 22), Vector2(44, 44)), false, Color(1, 0.93, 0.62, pop))


## 빛의 판을 무기에 겹친다 (2D 는 아래가 +y 라 뒤집는다)
func _shine(at: Vector2, turn: float, pic: Vector2) -> void:
	if not _light.visible:
		return
	(_light.mesh as QuadMesh).size = (_whole + Vector2.ONE * AuraLook.MARGIN * 2.0) * pic.x / _whole.x
	_light.transform = Transform2D(turn, Vector2(1, -1), 0.0, at)
	var mat := _light.material as ShaderMaterial
	AuraLook.tune(mat, _t, _flare, 0.0, _entrance)
	AuraLook.rise(mat, _light.transform.affine_inverse().basis_xform(Vector2.UP))
