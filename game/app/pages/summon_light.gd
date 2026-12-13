## 소환 성소의 빛. 화면 시각으로 궤적을 계산해 프레임 속도, 건너뛰기, 다시 보기에 영향받지 않는다.
## 유성은 바닥의 원에서 출발해 높이와 깊이가 다른 나선을 그리며 한 점에 모인다.
extends RefCounted

const HOT := Color(1.0, 0.98, 0.85)
const ICE := Color(0.33, 0.76, 1.0)
const PRISM: Array[Color] = [Color(1.0, 0.39, 0.43), Color(1.0, 0.79, 0.24), Color(0.29, 1.0, 0.86), Color(0.51, 0.5, 1.0), Color(1.0, 0.48, 0.89)]
const TRAIL := 36
const DIR := "res://art/gacha/"

var _canvas: Control
var _dot := _texture("spark_dot")
var _star := _texture("spark_star")
var _thin := _texture("rays_thin")
var _wide := _texture("rays_wide")
var _result := _texture("rays_result")
var _motes: Array[Vector4] = []
var _sparks: Array[Vector4] = []
var _cfg: Dictionary


func _texture(id: String) -> Texture2D:
	var path := DIR + id + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _init(canvas: Control, cfg: Dictionary) -> void:
	_canvas = canvas
	_cfg = cfg
	var rng := RandomNumberGenerator.new()
	rng.seed = 235
	for i: int in int(cfg["motes"]):
		_motes.append(Vector4(rng.randf(), rng.randf(), rng.randf_range(0.5, 1.5), rng.randf_range(12.0, 40.0)))
	for i: int in int(cfg["sparks"]):
		_sparks.append(Vector4(rng.randf() * TAU, rng.randf_range(0.45, 1.3), rng.randf_range(0.55, 1.15), rng.randf_range(0.4, 1.0)))


func _light(tex: Texture2D, at: Vector2, span: Vector2, color: Color) -> void:
	if color.a <= 0.001:
		return
	if tex != null:
		_canvas.draw_texture_rect(tex, Rect2(at - span * 0.5, span), false, color)
	else:
		_canvas.draw_circle(at, minf(span.x, span.y) * 0.12, color)


func glow(at: Vector2, side: float, color: Color) -> void:
	_light(_dot, at, Vector2.ONE * side, color)


func flare(at: Vector2, side: float, color: Color) -> void:
	glow(at, side * 0.62, Color(color, 0.48 * color.a))
	_light(_star, at, Vector2.ONE * side, color.lightened(0.58))


func _spin(tex: Texture2D, at: Vector2, turn: float, radius: float, color: Color) -> void:
	if tex == null or color.a <= 0.001:
		return
	_canvas.draw_set_transform(at, turn, Vector2.ONE)
	_light(tex, Vector2.ZERO, Vector2.ONE * radius * 2.0, color)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func rays(at: Vector2, clock: float, radius: float, color: Color, result: bool = false) -> void:
	_spin(_result if result and _result != null else _wide, at, clock * 0.31, radius, Color(color, 0.69 * color.a))
	_spin(_thin, at, -clock * 0.4, radius, Color(color.lightened(0.55), 0.85 * color.a))
	glow(at, radius * 1.45, Color(color, color.a * 0.55))


## 마법진에서 위로 번지는 기둥. 중심은 가늘고 밝고 양옆은 부드럽게 사라진다.
func column(at: Vector2, width: float, color: Color) -> void:
	var height := _canvas.size.y * 1.9
	_light(_dot, at, Vector2(width * 3.0, height), Color(color, color.a * 0.56))
	_light(_dot, at, Vector2(width, height * 1.4), color.lightened(0.3))
	_light(_dot, at, Vector2(width * 0.14, height), Color(HOT, color.a))


func dust(clock: float, tint: Color, amount: float) -> void:
	for m: Vector4 in _motes:
		var p := fposmod(m.y + clock * 0.085 * m.z, 1.0)
		var at := Vector2(m.x + 0.035 * sin(clock * m.z + m.x * TAU), 0.84 - p * 0.72) * _canvas.size
		var pulse := 0.55 + 0.45 * cos(5.0 * clock * m.z + m.y * TAU)
		var color := Color(HOT if m.z > 1.0 else tint, sin(p * PI) * amount * (pulse * 0.7 + 0.3))
		if m.w > 32.0:
			flare(at, m.w * (1.0 + pulse), color)
		else:
			glow(at, m.w * 0.75, color)


## 서로 다른 깊이에서 같은 중심을 겨냥하는 빛줄기. 꼬리는 이전 시각의 위치를 다시 투영한다.
func spiral(origin: Vector2, target: Vector2, radius: float, progress: float, tint: Color, prism: bool) -> void:
	var strands := 5 if prism else 3
	for i: int in strands:
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		var color := PRISM[i] if prism else (ICE if i == 0 else tint)
		var alpha := smoothstep(0.0, 0.14, progress) * (1.0 - smoothstep(0.8, 1.0, progress))
		if alpha <= 0.0:
			return
		for j: int in TRAIL:
			var u := float(j) / (TRAIL - 1)
			var p := progress - 0.31 * (1.0 - u)
			var theta := TAU * (float(i) / strands + 1.32 * p + 0.24 * p * p)
			var height := smoothstep(0.0, 0.93, p)
			var r := radius * (1.0 - smoothstep(0.43, 0.96, p))
			var depth := sin(theta)
			var point := origin.lerp(target, height) + Vector2(cos(theta), 0.31 * depth) * r
			points.append(point)
			colors.append(Color(color, alpha * u * u * (0.7 + depth * 0.25)))
		for width: float in [30.0, 10.0, 3.0]:
			var band := colors.duplicate()
			for j: int in TRAIL:
				var c := band[j]
				band[j] = Color(c.lightened(0.83 if width < 4.0 else 0.12), c.a * 3.0 / width)
			_canvas.draw_polyline_colors(points, band, width, true)
		flare(points[TRAIL - 1], 152.0, Color(color, alpha))


## 시전 순간의 별 궤적. 깊이가 앞쪽인 구간만 용사 위에 그린다.
func orbit(at: Vector2, radius: float, elapsed: float, tint: Color, front: bool) -> void:
	var k := clampf((elapsed - 0.43) / 1.02, 0.0, 1.0)
	if k <= 0.0 or k >= 1.0:
		return
	var fade := smoothstep(0.0, 0.18, k) * (1.0 - smoothstep(0.55, 1.0, k))
	for arm: int in 2:
		var points := PackedVector2Array()
		var band := PackedColorArray()
		var core := PackedColorArray()
		for j: int in TRAIL:
			var f := float(j) / (TRAIL - 1)
			var p := k - (1.0 - f) * 0.45
			var theta := p * TAU * 0.92 + PI * arm
			var depth := sin(theta)
			var pos := Vector2(cos(theta), 0.32 * depth).rotated(-0.34)
			var r := radius * (0.64 + p * 0.42)
			points.append(at + pos * r + Vector2(0, radius * (0.55 - p * 0.86)))
			var facing := smoothstep(-0.04, 0.04, depth)
			var a := (facing if front else 1.0 - facing) * fade * f
			band.append(Color(tint, a * 0.28))
			core.append(Color(tint.lightened(0.7), a))
			if j % 4 == 0:
				glow(points[j], radius * 0.24, Color(tint, a * 0.48))
		_canvas.draw_polyline_colors(points, band, radius * 0.032, true)
		_canvas.draw_polyline_colors(points, core, radius * 0.006, true)
		flare(points[TRAIL - 1], radius * 0.49, Color(tint, core[TRAIL - 1].a))


## 충격 고리와 카메라 앞을 가로지르는 섬광
func burst(at: Vector2, radius: float, k: float, tint: Color) -> void:
	var fade := 1.0 - k
	var r := radius * (1.0 - fade * fade)
	if r > 2.0:
		_canvas.draw_arc(at, r, 0.0, TAU, 96, Color(tint, fade * 0.2), 24.0 * fade, true)
		_canvas.draw_arc(at, r, 0.0, TAU, 96, Color(HOT, fade * 0.88), 4.0 * fade, true)
		_canvas.draw_arc(at, r * 0.91, 0.0, TAU, 96, Color(tint, fade * 0.65), 1.4, true)
	var peak := fade * fade
	rays(at, k, radius * 1.4, Color(tint, fade))
	column(at, 40.0 + 420.0 * peak, Color(tint, peak))
	_light(_star, at, Vector2(2200.0, 900.0) * (0.5 + k), Color(HOT, peak))
	glow(at, 1250.0, Color(HOT, peak))
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color(tint.lightened(0.8), 0.38 * peak * peak))


func sparks(at: Vector2, elapsed: float, tint: Color, legend: bool) -> void:
	var speed := float(_cfg["spark_speed"])
	var gravity := float(_cfg["spark_gravity"])
	for s: Vector4 in _sparks:
		var t := elapsed / s.z
		if t >= 1.0:
			continue
		var dir := Vector2.RIGHT.rotated(s.x)
		var travel := (elapsed * speed * s.y + 72.0) * (1.12 if legend else 1.0)
		var pos := at + dir * travel + Vector2(0.0, gravity * elapsed * (0.5 * elapsed - 0.28))
		var fade := 1.0 - smoothstep(0.24, 1.0, t)
		var side := float(_cfg["spark_size"]) * s.w * fade
		var color := Color(tint.lightened(s.w * 0.66), fade)
		if t < 0.4:
			_canvas.draw_line(pos - dir * (0.4 - t) * travel * 0.62, pos, Color(color, 0.6), 2.2, true)
		if s.w > 0.74:
			flare(pos, side * 10.0, color)
		else:
			glow(pos, side * 4.0, color)


## 네 갈래 별의 금속 면을 밝은 쪽과 어두운 쪽으로 나눠 새긴다.
func gem(at: Vector2, radius: float, tint: Color) -> void:
	if radius < 0.5 or tint.a < 0.01:
		return
	var q := radius * 0.3
	for i: int in 4:
		var axis := Vector2.RIGHT.rotated(i * PI * 0.5)
		var tip := at + axis * radius
		for side: int in [-1, 1]:
			var point := at + (axis + axis.orthogonal() * side) * q
			_canvas.draw_colored_polygon(PackedVector2Array([at, tip, point]), tint.lightened(0.68) if side < 0 else tint.darkened(0.12))
