## 영웅 등급의 컷인: 어둠을 비스듬히 가르는 띠. 원화의 눈을 크게 비추고(무기 · 부품은 그 물건을 크게) 결이 빠르게 흐른다.
## 가는 빛줄기로 시작해 벌어지고, 자리로 돌아갈 때 다시 닫힌다. 새 그림 없이 도감 원화를 쓴다.
extends RefCounted

const Light := preload("res://game/app/pages/summon_light.gd")
const HOT := Color(1.0, 0.97, 0.88)
const SLANT := -0.15
const STREAKS := 26
## 원화에서 띠에 담는 높이 (그림 높이에 대한 비율)
const CLOSE := 0.36
## 원화가 띠의 바탕으로 녹아드는 자리와 진하기
const FADE_AT: Array[float] = [0.0, 0.3, 0.86, 1.0]
const FADE: Array[float] = [0.0, 1.0, 1.0, 0.0]
const GHOST_AT: Array[float] = [0.0, 0.42, 0.58, 1.0]


## 벌어진 정도: 0 → 살짝 넘쳤다가 1, alpha 가 줄면 다시 닫힌다
static func opening(t: float, alpha: float) -> float:
	var age := maxf(0.0, t - 0.05)
	return maxf(0.0, 1.0 - exp(-10.0 * age) * cos(12.0 * age)) * smoothstep(0.0, 0.7, alpha)


## at = 띠의 한가운데, half = 다 벌어졌을 때 높이의 반, focus = 그림에서 눈이 있는 자리(0..1), face = 그림을 놓을 왼쪽 · 오른쪽 끝
static func draw(c: Control, light: Light, at: Vector2, half: float, t: float, alpha: float, tint: Color, art: Texture2D, focus: Vector2, face: Vector2, ghost: bool) -> void:
	var wide := opening(t, alpha)
	if wide <= 0.01:
		return
	var tall := half * wide
	var right := c.size.x
	light.glow(at, maxf(right, half * 5.0), Color(tint, 0.55 * alpha))
	var deep := Color(tint.darkened(0.82), 0.97)
	var body := Color(tint.darkened(0.42), 0.97)
	_quad(c, at, 0.0, right, -tall, 0.0, deep, body)
	_quad(c, at, 0.0, right, 0.0, tall, body, deep)
	_streaks(light, at, tall, right, t, Color(tint.lightened(0.35), alpha), 0)
	if art != null:
		_portrait(c, at, tall, half, t, art, focus, face, Color(tint.lightened(0.5), 0.4) if ghost else Color.WHITE, GHOST_AT if ghost else FADE_AT)
	_streaks(light, at, tall, right, t, Color(HOT, 0.7 * alpha), 1)
	for side: int in [-1, 1]:
		var edge := side * tall
		c.draw_line(_on(at, -8.0, edge), _on(at, right + 8.0, edge), tint.darkened(0.2), 13.0, true)
		c.draw_line(_on(at, -8.0, edge), _on(at, right + 8.0, edge), tint.lightened(0.55), 5.0, true)
		c.draw_line(_on(at, -8.0, edge + side * 13.0), _on(at, right + 8.0, edge + side * 13.0), Color(tint.lightened(0.3), 0.55), 1.6, true)
		var run := clampf((t - 0.12) / 0.5, 0.0, 1.0)
		var x := right * (run if side < 0 else 1.0 - run)
		light.flare(_on(at, x, edge), 230.0 * sin(PI * run), Color(tint.lightened(0.4), alpha))


static func _on(at: Vector2, x: float, down: float) -> Vector2:
	return Vector2(x, at.y + (x - at.x) * SLANT + down)


static func _quad(c: Control, at: Vector2, left: float, right: float, top: float, bottom: float, a: Color, b: Color) -> void:
	c.draw_polygon(PackedVector2Array([_on(at, left, top), _on(at, right, top), _on(at, right, bottom), _on(at, left, bottom)]), PackedColorArray([a, a, b, b]))


## 띠를 따라 흐르는 결. 앞(layer 1)의 것은 굵고 빠르며 드물다
static func _streaks(light: Light, at: Vector2, tall: float, right: float, t: float, color: Color, layer: int) -> void:
	var way := Vector2(-1.0, -SLANT).normalized()
	for i: int in range(STREAKS if layer == 0 else 7):
		var seed := fposmod((i + layer * 31) * 0.618034, 1.0)
		var row := fposmod((i + layer * 17) * 0.381966 + 0.13, 1.0) * 1.8 - 0.9
		var length := right * (0.16 + 0.34 * seed) * (1.0 + layer)
		var x := right + length - fposmod(seed * 3.7 + t * (0.9 + 1.3 * seed) * (1.0 + 1.1 * layer), 1.0) * (right + length * 2.0)
		light.beam(_on(at, x, row * tall), way * -1.0, length, 4.0 + 7.0 * seed * (1.0 + layer), Color(color, color.a * (0.22 + 0.4 * seed)))


## 눈높이를 띠의 가운데에 맞춘다. 벌어지는 동안 그림을 누르지 않고 보이는 만큼만 드러낸다
static func _portrait(c: Control, at: Vector2, tall: float, half: float, t: float, art: Texture2D, focus: Vector2, face: Vector2, tone: Color, steps: Array[float]) -> void:
	var full := Vector2(art.get_size())
	var span := face.y - face.x
	var crop := Vector2(full.y * CLOSE * span / (half * 2.0), full.y * CLOSE)
	crop *= minf(1.0, full.x / crop.x)
	var drift := (1.0 - exp(-1.6 * t)) * 0.06
	var start := (focus * full - crop * Vector2(0.52 + drift, 0.5)).clamp(Vector2.ZERO, full - crop)
	var shown := minf(1.0, tall / half)
	for k: int in steps.size() - 1:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		for corner: Vector2i in [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(0, 1)]:
			var u := steps[k + corner.x]
			points.append(_on(at, face.x + span * u, corner.y * half * shown))
			uv.append((start + crop * Vector2(u, 0.5 + 0.5 * corner.y * shown)) / full)
			colors.append(Color(tone, tone.a * FADE[k + corner.x]))
		c.draw_polygon(points, colors, uv, art)
