## 용사 그림의 한 점에 붙는 빛. 크기와 궤적을 그림 높이에 맞춰 카드가 작아질 때도 같이 줄인다.
extends RefCounted

const Light := preload("res://game/app/pages/summon_light.gd")
const TINT := {
	"swordsman": Color("fff0b3"), "knight": Color("bfdcff"), "lancer": Color("69ffec"),
	"berserker": Color("ff592d"), "assassin": Color("b687ff"), "paladin": Color("ffcf53"),
	"mage": Color("47fff1"), "warlock": Color("b949ff"), "frost_witch": Color("86dfff"),
	"priest": Color("8efff5"), "druid": Color("beff56"), "pyromancer": Color("ff7319"),
	"bellkeeper": Color("ffd98a"), "archivist": Color("f4f1ea")
}


static func draw(canvas: Control, light: Light, id: String, at: Vector2, span: float, clock: float, alpha: float) -> void:
	if alpha <= 0.001 or span < 1.0 or not TINT.has(id):
		return
	var tint: Color = TINT[id]
	var pulse := 0.5 + 0.5 * sin(clock * 5.4)
	var shine := Color(tint, alpha * (0.48 + 0.48 * pulse))
	if id == "swordsman" or id == "knight":
		light.flare(at, span * (0.05 + 0.12 * pulse * pulse), shine)
		return
	light.glow(at, span * (0.22 + 0.07 * pulse), Color(tint, alpha * 0.55))
	match id:
		"pyromancer":
			_flames(light, at, span, clock, alpha)
			_embers(light, at, span, clock, Color(tint, alpha))
		"berserker":
			_embers(light, at, span * 0.68, clock, Color(tint, alpha))
		"mage":
			for i: int in 4:
				var angle := clock * 3.2 + i * PI * 0.5
				var depth := 0.5 + 0.5 * sin(angle)
				var offset := Vector2(cos(angle), sin(angle) * 0.43).rotated(-0.54) * span * 0.107
				var color := tint if i % 2 == 0 else Color("ffd977")
				light.flare(at + offset, span * (0.045 + 0.056 * depth), Color(color, alpha * (0.4 + 0.6 * depth)))
		"warlock":
			_vortex(canvas, light, at, span, clock, Color(tint, alpha))
		"bellkeeper":
			_chime(canvas, light, at, span, clock, Color(tint, alpha))
		_:
			_drift(canvas, light, id, at, span, clock, Color(tint, alpha))
	light.flare(at, span * (0.1 + 0.07 * pulse), shine)


## 세 갈래 불길의 끝이 서로 다른 높이로 흔들린다. 바닥의 밝은 심에서 위로 갈수록 붉고 가늘어진다.
static func _flames(light: Light, at: Vector2, span: float, clock: float, alpha: float) -> void:
	for branch: int in [-1, 1, 0]:
		var phase := clock * (11.0 + branch * 1.5) + branch * 2.5
		var height := (0.15 if branch == 0 else 0.093) + 0.022 * sin(phase) + 0.008 * sin(2.6 * phase)
		for j: int in range(9, -1, -1):
			var u := j / 9.0
			var bend := 0.018 * sin(phase - 5.4 * u) + 0.008 * sin(phase * 1.8 - 8.0 * u)
			var x := 0.036 * branch * sin(u * 2.1) + u * bend
			var pos := at + Vector2(x, -u * height) * span
			var width := (0.18 if branch == 0 else 0.115) * (1.0 - u * 0.78)
			var heat := Color("ffec74").lerp(Color("ff3609"), u)
			light.glow(pos, span * width, Color(heat, alpha * (0.84 - 0.33 * u)))


static func _embers(light: Light, at: Vector2, span: float, clock: float, tint: Color) -> void:
	for i: int in 10:
		var u := fposmod(clock * (1.3 + 0.37 * sin(i * 4.3)) + i * 0.618, 1.0)
		var x := (0.036 + 0.057 * u) * sin(i * 2.1 + u * 2.8) + 0.01 * sin(clock * 12.0 + i)
		var pos := at + Vector2(x, -0.2 * u) * span
		light.glow(pos, span * (0.042 - 0.026 * u), Color(tint.lightened(0.58), tint.a * sin(PI * u)))


static func _vortex(canvas: Control, light: Light, at: Vector2, span: float, clock: float, tint: Color) -> void:
	for i: int in 3:
		var path := PackedVector2Array()
		var band := PackedColorArray()
		for j: int in 16:
			var u := j / 15.0
			var angle := i * TAU / 3.0 + clock * 3.1 + 3.6 * u
			var pos := at + Vector2.RIGHT.rotated(angle) * span * (0.134 - 0.11 * u)
			path.append(pos)
			band.append(Color(tint, tint.a * sin(PI * u)))
			if j % 2 == 1:
				light.glow(pos, span * 0.108, Color(0.12, 0.03, 0.22, tint.a * 0.82 * sin(PI * u)))
		canvas.draw_polyline_colors(path, band, maxf(1.0, span * 0.003), true)
		light.glow(path[11], span * 0.038, tint.lightened(0.55))


## 종소리: 종에서 고리가 차례로 퍼지며 옅어진다. 고리마다 작은 눈빛 하나가 함께 돈다.
static func _chime(canvas: Control, light: Light, at: Vector2, span: float, clock: float, tint: Color) -> void:
	for i: int in 3:
		var u := fposmod(clock * 0.62 + i / 3.0, 1.0)
		var fade := tint.a * sin(PI * minf(1.0, u * 1.08)) * (1.0 - 0.55 * u)
		var radius := span * lerpf(0.035, 0.2, 1.0 - (1.0 - u) * (1.0 - u))
		canvas.draw_arc(at, radius, 0.0, TAU, 48, Color(tint.lightened(0.35), fade * 0.8), maxf(1.0, span * 0.0052 * (1.2 - u)), true)
		var mote := at + Vector2.RIGHT.rotated(clock * 2.1 + i * TAU / 3.0) * radius
		light.flare(mote, span * 0.05 * (1.1 - u), Color("eaf6ff", fade))


static func _drift(canvas: Control, light: Light, id: String, at: Vector2, span: float, clock: float, tint: Color) -> void:
	for i: int in 5:
		var u := fposmod(clock * (0.81 + 0.19 * sin(i * 2.3)) + 0.2 * i, 1.0)
		var offset := Vector2(0.073 * sin(u * 3.0 + i * 2.4), -u * 0.156)
		if id == "frost_witch":
			offset.y = u * 0.184 - 0.119
		var pos := at + offset * span
		var size := span * (0.009 + 0.01 * sin(u * PI))
		var color := Color(tint.lightened(0.45), tint.a * sin(u * PI))
		light.glow(pos, size * 4.5, Color(tint, color.a * 0.7))
		match id:
			"frost_witch":
				for j: int in 3:
					var arm := Vector2.RIGHT.rotated(i + clock + j * PI / 3.0) * size
					canvas.draw_line(pos - arm, pos + arm, color, maxf(1.0, size * 0.19), true)
			"druid":
				var tip := Vector2.UP.rotated(sin(clock * 4.0 + i) * 1.2) * size
				var side := tip.orthogonal() * 0.5
				canvas.draw_colored_polygon(PackedVector2Array([pos + tip, pos + side, pos - tip, pos - side]), color)
			"assassin", "lancer":
				var dir := Vector2(0.34, 1.0) if id == "lancer" else Vector2(-0.8, 1.0)
				canvas.draw_line(pos, pos + dir * size * 1.7, color, maxf(1.0, size * 0.22), true)
			"paladin":
				light.gem(pos, size * 0.93, color)
			"priest":
				light.flare(pos, size * 4.8, color)
