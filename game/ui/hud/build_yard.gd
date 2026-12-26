## 전투 화면 아래의 건설 터 (art/ui/battle/yard.png, tools/art/bake_hud.py): 타워 다섯 채가 서는 돌 받침, 왼쪽은 다른 묶음으로 가는 문, 오른쪽은 금화 상자.
## 그림과 그 안의 자리(원화 px)만 안다. 타워 · 이름 · 값은 build_slot.gd, 문은 build_gate.gd, 금액은 hud_build_bar.gd 가 이 자리에 올린다.
extends Control

const ART := preload("res://art/ui/battle/yard.png")
const LOOK := preload("res://game/ui/hud/build_yard.gdshader")
const GLOW := preload("res://art/gacha/spark_dot.png")
const SIZE := Vector2(1520, 352)
## 그림 위로 타워가 솟는 높이 (여기까지 누를 수 있다)
const HEAD := 96.0
## 받침의 가운데 · 타워의 발 · 받침 윗면(114 ~ 186)의 가운데 · 돌벽에 건 명판 (일곱 장이 모두 같은 크기, 두 줄)
const SEATS: Array[float] = [326.0, 545.0, 763.0, 979.0, 1196.0]
const FOOT := 175.0
const DISC := 150.0
const PLAQUE_Y := 281.0
const PLAQUE := Vector2(168, 90)
const GATE := Rect2(8, 0, 208, 326)
const GATE_PLAQUE := 126.0
## 명판의 두 줄: 이름과 값의 가운데 (명판 높이의 몫) · 글자 크기 (원화 px)
const LINES := Vector2(0.335, 0.665)
const TEXT := 25.0
const VALUE := 31.0
## 다음 적과의 상성 화살표: 받침 가운데에서 타워 오른쪽 어깨까지
const ARROW := Vector2(82, -62)
const CHEST := Rect2(1304, 10, 206, 316)
const CHEST_PLAQUE := 1394.0
const CHEST_HEART := Vector2(1398, 116)
## 칸 하나의 폭 · 아래 끝 (명판 밑)
const SPAN := 214.0
const REACH := 328.0
## 터 아래로 이어지는 흙의 색 (홈 바 자리)
const EARTH: Array[Color] = [Color("2b241d"), Color("120f16")]

var _ground := TextureRect.new()
var _veil := Control.new()
var _look := ShaderMaterial.new()
var _k := 0.5
var _spare := false
var _glints := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_look.shader = LOOK
	_ground.texture = ART
	_ground.material = _look
	_ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ground.stretch_mode = TextureRect.STRETCH_SCALE
	for layer: Control in [_ground, _veil]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	_veil.draw.connect(_draw_veil)


## k = 원화 1px 이 화면에서 차지하는 칸. 이 컨트롤의 왼쪽 위 = 그림의 왼쪽 위 (타워가 솟는 HEAD 는 그 위)
func fit(k: float) -> void:
	_k = k
	_ground.size = SIZE * k
	_veil.size = SIZE * k
	queue_redraw()
	_veil.queue_redraw()


## 특별 묶음: 문이 파랗게 바뀌고, 쓰지 않는 양끝의 명판은 불을 끈다
func special(on: bool) -> void:
	_spare = on
	_look.set_shader_parameter("turned", 1.0 if on else 0.0)
	_veil.queue_redraw()


## 문을 지났다 · 금화가 들어왔다: 잠깐 빛난다 ("opened" · "earned")
func glint(what: String, sec := 0.5) -> void:
	if _glints.has(what):
		(_glints[what] as Tween).kill()
	_look.set_shader_parameter(what, Calm.light())
	var fade := create_tween()
	fade.tween_property(_look, "shader_parameter/" + what, 0.0, sec)
	_glints[what] = fade


func _draw() -> void:
	var wide := SIZE.x * _k
	var tall := SIZE.y * _k
	draw_texture_rect(GLOW, Rect2(-wide * 0.10, tall * 0.34, wide * 1.20, tall * 1.10), false, Color(0.03, 0.05, 0.10, 0.62))
	if size.y > tall:
		var from := tall - 12.0 * _k
		var corners := PackedVector2Array([Vector2(0, from), Vector2(size.x, from), size, Vector2(0, size.y)])
		if size.x > wide + 8.0:
			corners = PackedVector2Array([Vector2(14 * _k, from), Vector2(wide - 14 * _k, from), Vector2(wide - 14 * _k, size.y), Vector2(14 * _k, size.y)])
		draw_polygon(corners, PackedColorArray([EARTH[0], EARTH[0], EARTH[1], EARTH[1]]))


func _draw_veil() -> void:
	if not _spare:
		return
	for i: int in [0, SEATS.size() - 1]:
		plate(_veil, Vector2(SEATS[i], PLAQUE_Y) * _k, _k, "navy", Color(0.62, 0.62, 0.70))


## 돌벽에 건 명판 한 장. mid = 가운데 (그 캔버스의 좌표), k = 원화 1px 의 크기
static func plate(canvas: CanvasItem, mid: Vector2, k: float, skin := "navy", tone := Color.WHITE) -> void:
	HudPlate.paint(canvas, skin, Rect2(mid - PLAQUE * k * 0.5, PLAQUE * k), k * 1.06, tone)
