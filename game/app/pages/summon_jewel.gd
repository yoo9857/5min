## 소환 단추 왼쪽의 금장 별. 테두리와 별의 각 면, 유리 중심을 같은 광원으로 깎는다.
extends RefCounted

const INK := Color("0a0a20")
const BRONZE := Color("7d370e")
const AMBER := Color("e68118")
const GOLD := Color("ffcd50")
const CREAM := Color("fff4af")
const LIGHT := Color("fffff3")
const SOURCE := Vector2(-0.6, -0.8)


static func draw(canvas: Control, center: Vector2, radius: float, tint: Color, phase: float) -> void:
	if radius <= 0.0:
		return
	var angle := TAU * fposmod(phase, 1.0)
	var hue := Color(tint, 1).lerp(Color.WHITE, 0.08)
	var flash := pow(0.5 - 0.5 * cos(angle), 6.0)
	canvas.draw_set_transform(center)
	_medal(canvas, radius, hue, angle)
	_star(canvas, radius, angle)
	_crystal(canvas, radius, hue, flash)
	var apex := Vector2.from_angle(-2.28 + sin(angle) * 0.16) * radius * 0.91
	_glint(canvas, apex, radius * (0.08 + flash * 0.19), CREAM)
	_glint(canvas, Vector2(-0.085, -0.12) * radius, radius * (0.15 - flash * 0.08), LIGHT)
	canvas.draw_set_transform(Vector2.ZERO)


## 금속 테의 반사띠는 빛이 닿는 방향을 기준으로 두 번 꺾인다.
static func _medal(canvas: Control, r: float, hue: Color, angle: float) -> void:
	canvas.draw_circle(Vector2.ZERO, r, INK, true, -1, true)
	var rim := PackedVector2Array()
	var colors := PackedColorArray()
	for i: int in 48:
		var axis := Vector2.from_angle(TAU * i / 48.0)
		var d := axis.dot(SOURCE)
		var metal := BRONZE.lerp(GOLD, smoothstep(-0.54, 0.66, d))
		metal = metal.lerp(CREAM, smoothstep(0.35, 0.84, d))
		metal = metal.lerp(LIGHT, smoothstep(0.84, 1.0, d))
		metal = metal.lerp(GOLD, smoothstep(0.55, 1.0, -d))
		var reflection := 1.0 - smoothstep(0.0, 0.22, absf(d + 0.16 + 0.15 * sin(angle)))
		rim.append(axis * r * 0.945)
		colors.append(metal.lerp(CREAM, reflection))
	canvas.draw_polygon(rim, colors)
	rim.append(rim[0])
	canvas.draw_polyline(rim, Color(CREAM, 0.65), maxf(0.8, r * 0.03), true)
	canvas.draw_circle(Vector2.ZERO, r * 0.825, BRONZE, true, -1, true)
	canvas.draw_circle(Vector2.ZERO, r * 0.78, INK.lerp(hue, 0.19), true, -1, true)
	canvas.draw_arc(Vector2.ZERO, r * 0.8, 0.2, 1.96, 24, GOLD, maxf(0.85, r * 0.04), true)
	canvas.draw_arc(Vector2.ZERO, r * 0.88, -3.04, -1.68, 20, LIGHT, maxf(0.9, r * 0.036), true)
	canvas.draw_circle(Vector2.ZERO, r * 0.62, Color(hue, 0.15), true, -1, true)


## 길이가 다른 여덟 광선을 능선 양쪽의 밝은 면과 어두운 면으로 나눈다.
static func _star(canvas: Control, r: float, angle: float) -> void:
	var outline := PackedVector2Array()
	for i: int in 8:
		var axis := Vector2.from_angle(i * PI * 0.25)
		outline.append(axis * r * (0.9 if i % 2 == 0 else 0.635))
		outline.append(axis.rotated(PI * 0.125) * r * 0.355)
	outline.append(outline[0])
	canvas.draw_polyline(outline, INK, r * 0.11, true)
	for i: int in 8:
		var tip := outline[2 * i]
		var light := 0.5 + 0.5 * tip.normalized().orthogonal().dot(SOURCE)
		var sheen := pow(0.5 + 0.5 * cos(angle - i * PI * 0.25), 5.0)
		for sign_x: int in [-1, 1]:
			var valley := outline[(2 * i + sign_x + 16) % 16]
			var amount := light if sign_x < 0 else 1.0 - light
			var edge := BRONZE.lerp(GOLD, amount).lerp(CREAM, sheen * 0.32)
			var face := AMBER.lerp(LIGHT, amount).lerp(LIGHT, sheen * 0.65)
			canvas.draw_polygon(PackedVector2Array([Vector2.ZERO, tip, valley]),
					PackedColorArray([face, LIGHT, edge]))
	canvas.draw_polyline(outline, Color(CREAM, 0.78), maxf(0.8, r * 0.035), true)


## 중심의 채색 유리는 윗면의 흰 반사와 아랫면의 역광을 엇갈리게 놓는다.
static func _crystal(canvas: Control, r: float, hue: Color, flash: float) -> void:
	var top := Vector2.UP * r * 0.395
	var right := Vector2.RIGHT * r * 0.325
	var diamond := PackedVector2Array([top, right, -top, -right])
	canvas.draw_polygon(diamond, PackedColorArray([INK]))
	diamond.append(top)
	canvas.draw_polyline(diamond, BRONZE, r * 0.1, true)
	canvas.draw_polyline(diamond, CREAM, maxf(1.0, r * 0.05), true)
	var glimmer := hue.lerp(LIGHT, 0.52 + flash * 0.32)
	var shade := INK.lerp(hue, 0.38)
	var focus := Vector2(-0.055, -0.06) * r
	var colors := PackedColorArray([LIGHT, shade, glimmer, hue, LIGHT])
	for i: int in 4:
		canvas.draw_polygon(PackedVector2Array([diamond[i] * 0.91, diamond[i + 1] * 0.91, focus]),
				PackedColorArray([colors[i], colors[i + 1], glimmer if i == 3 else hue]))
	canvas.draw_polygon(PackedVector2Array([top * 0.61, right * 0.63, -top * 0.59, -right * 0.56]),
			PackedColorArray([glimmer, hue, shade, hue]))
	canvas.draw_line(-right * 0.54, top * 0.6, Color.WHITE, maxf(0.85, r * 0.033), true)


static func _glint(canvas: Control, at: Vector2, length_px: float, color: Color) -> void:
	var x := Vector2.RIGHT * length_px
	var y := Vector2.DOWN * length_px
	var tail := Color(color, 0.0)
	canvas.draw_polygon(PackedVector2Array([at - x * 0.18, at - y, at + x * 0.18, at + y]),
			PackedColorArray([LIGHT, tail, LIGHT, tail]))
	canvas.draw_polygon(PackedVector2Array([at - x, at - y * 0.18, at + x, at + y * 0.18]),
			PackedColorArray([tail, color, tail, color]))
