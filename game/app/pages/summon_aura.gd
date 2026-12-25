## 카드 둘레의 더하는 빛: 날아오는 꼬리, 뒤집히기 전에 새어 나오는 빛, 봉인이 갈라지는 금.
extends RefCounted

const Light := preload("res://game/app/pages/summon_light.gd")
const Card := preload("res://game/app/pages/summon_card.gd")
const HOT := Color(1.0, 0.97, 0.85)
const SHAFTS := 11
## 꼬리의 마디 수
const TAIL := 7


## 별에서 나온 카드가 끄는 빛 꼬리 (path = 지금부터 거슬러 올라간 자리들). 등급을 알려 주지 않는 흰 금빛
static func trail(light: Light, path: PackedVector2Array, k: float) -> void:
	var fade := sin(PI * clampf(k, 0.0, 1.0))
	for j: int in path.size():
		var u := 1.0 - float(j) / path.size()
		light.glow(path[j], 40.0 + 170.0 * u, Color(1.0, 0.80, 0.46, 0.36 * u * fade))
		light.glow(path[j], 14.0 + 50.0 * u, Color(HOT, 0.5 * u * fade))


## 떨고 있는 카드: 빛은 카드의 실제 외곽에서만 나온다. k = 얼마나 참기 어려워졌나 0..1
static func leak(c: Control, light: Light, box: Rect2, k: float, clock: float, color: Color) -> void:
	var beat := 0.5 + 0.5 * sin(clock * (5.0 + 5.0 * k))
	var at := box.get_center()
	light.glow(at, box.size.y * (1.25 + 0.55 * k), Color(color, (0.16 + 0.2 * k) * (0.7 + 0.3 * beat)))
	for i: int in SHAFTS:
		var way := Vector2.from_angle(TAU * i / SHAFTS + clock * 0.35 + 0.5 * sin(clock * 1.3 + i * 2.0))
		var edge := minf(box.size.x * 0.5 / maxf(absf(way.x), 0.001), box.size.y * 0.5 / maxf(absf(way.y), 0.001))
		var reach := box.size.x * (0.22 + 0.62 * k * (0.6 + 0.4 * sin(clock * 7.0 + i * 1.7)))
		light.beam(at + way * edge * 0.96, way, reach, box.size.x * (0.14 + 0.16 * k), Color(color.lightened(0.25), 0.16 + 0.66 * k))
	Card.back(c, box, Card.BACK_RIM, Card.BACK_RIM_PAD, Color(color.lightened(0.35), (0.35 + 0.65 * k) * (0.68 + 0.32 * beat)))
