## 바닥 · 공중의 마법진 (뽑기 무대 · 소환 연출이 같이 쓴다): 세 겹(바깥 고리 · 가운데 룬 고리 · 중심 별)을 서로 다른 방향 · 속도로 돌리고,
## 중심은 숨 쉬듯 밝아졌다 어두워진다. squash 로 눕히면 바닥에 깔린 모습. 그림은 art/gacha/circle_outer · circle_mid · circle_core.png
## (tools/art/gen_gacha.py glows — 흰 · 하늘빛으로 그려 여기서 색을 입힌다). 세 겹이 없으면 한 장짜리 circle.png, 그것도 없으면 고리 도형.
class_name SummonCircle
extends RefCounted

const LAYERS: Array[String] = ["circle_outer", "circle_mid", "circle_core"]
const SINGLE := "res://art/gacha/circle.png"
const ART := "res://art/gacha/%s.png"
## 겹마다 도는 속도(배수, 음수 = 반대로) · 크기 배수 · 밝기 배수
const SPIN: Array[float] = [0.35, -0.6, 1.1]
const SCALE: Array[float] = [1.0, 1.0, 1.0]
const SHINE: Array[float] = [0.9, 1.0, 1.15]
const HALO_RINGS := 6

static var _cache: Dictionary = {}


static func _tex(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[path]


## 세 겹 그림이 다 있나
static func layered() -> bool:
	return LAYERS.all(func(layer: String) -> bool: return _tex(ART % layer) != null)


## canvas 에 마법진을 그린다. turn = 도는 정도(시간 × 속도), pulse = 0..1 중심 밝기, squash = 세로 배율(1 = 정면, 0.3 = 바닥)
static func draw(canvas: CanvasItem, center: Vector2, radius: float, turn: float, color: Color, pulse: float, squash: float = 1.0) -> void:
	for i: int in HALO_RINGS:
		canvas.draw_set_transform(center, 0.0, Vector2(1.0, squash))
		canvas.draw_circle(Vector2.ZERO, radius * (1.1 - i * 0.16), Color(color, color.a * (0.04 + 0.03 * pulse)))
	if layered():
		for i: int in LAYERS.size():
			var shine := SHINE[i] * (1.0 + (0.35 * pulse if i == LAYERS.size() - 1 else 0.0))
			_layer(canvas, _tex(ART % LAYERS[i]), center, radius * SCALE[i], turn * SPIN[i], Color(color.lightened(0.15 * i), clampf(color.a * shine, 0.0, 1.0)), squash)
	elif _tex(SINGLE) != null:
		_layer(canvas, _tex(SINGLE), center, radius, turn * SPIN[0], color, squash)
	else:
		canvas.draw_set_transform(center, 0.0, Vector2(1.0, squash))
		canvas.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, color, 4.0, true)
		canvas.draw_arc(Vector2.ZERO, radius * 0.7, 0.0, TAU, 72, Color(color, color.a * 0.6), 2.0, true)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _layer(canvas: CanvasItem, tex: Texture2D, center: Vector2, radius: float, turn: float, color: Color, squash: float) -> void:
	canvas.draw_set_transform_matrix(Transform2D(0.0, Vector2(1.0, squash), 0.0, center) * Transform2D(turn, Vector2.ZERO))
	canvas.draw_texture_rect(tex, Rect2(Vector2(-radius, -radius), Vector2(radius, radius) * 2.0), false, color)
