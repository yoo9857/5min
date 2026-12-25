## 소환 성소: 배경 그림 · 바닥 마법진 · 떠다니는 빛. 그림은 세로 한 폭이라, 가로 화면에서는 늘리지 않고 좌우로 뒤집어 이어 붙인다 (기둥이 늘어선 회랑이 된다).
extends RefCounted

const Light := preload("res://game/app/pages/summon_light.gd")
const NIGHT := Color(0.03, 0.02, 0.08)
const FLOOR_AT := 0.775
const FLOOR_SQUASH := 0.3


## 연출이 쓰는 무대 폭: 세로 화면은 화면 폭, 가로 화면은 높이에 맞춘 한 폭
static func stage_width(view: Vector2) -> float:
	return minf(view.x, view.y * 0.62)


## wake = 별이 깨어난 정도, after = 터진 뒤 지난 시간, gloom = 암전
static func draw(c: Control, light: Light, art: Texture2D, clock: float, wake: float, after: float, gloom: float, fade: float, tint: Color) -> void:
	var view := c.size
	var width := stage_width(view)
	c.draw_rect(Rect2(Vector2.ZERO, view), Color(NIGHT, 0.94 * fade))
	var settle := smoothstep(0.0, 0.64, after)
	var lit := 1.0 - gloom
	if art != null:
		_walls(c, art, 1.04 + 0.02 * sin(clock * 0.4) + 0.09 * wake * (1.0 - settle), (0.64 - 0.24 * wake + 0.12 * settle) * lit, fade)
	var foot := Vector2(view.x * 0.5, view.y * FLOOR_AT)
	var shade := Color(NIGHT, fade * 0.78)
	c.draw_polygon(PackedVector2Array([Vector2(0, view.y * 0.51), Vector2(view.x, view.y * 0.51), Vector2(view.x, foot.y), Vector2(0, foot.y)]),
			PackedColorArray([Color(NIGHT, 0), Color(NIGHT, 0), shade, shade]))
	c.draw_rect(Rect2(0, foot.y, view.x, view.y - foot.y), shade)
	if lit <= 0.02:
		return
	var radius := width * (0.46 + 0.065 * wake * (1.0 - settle))
	var turn := clock * 0.32 + wake * wake * 3.0 + 0.78 * settle
	var pulse := 0.5 + 0.5 * sin(clock * 2.4)
	SummonCircle.draw(c, foot, radius, turn, Color(tint.lightened(0.18), (0.6 + pulse * 0.16 + wake * 0.24 - settle * 0.25) * fade * lit), pulse, FLOOR_SQUASH)
	light.glow(foot, radius * 0.74, Color(tint, 0.45 * fade * lit))
	light.dust(clock, tint, (0.68 + wake * 0.28 - settle * 0.45) * fade * lit)


static func _walls(c: Control, art: Texture2D, zoom: float, level: float, fade: float) -> void:
	var view := c.size
	var natural := Vector2(art.get_size())
	var box := natural * maxf(view.y / natural.y, minf(view.x, view.y) / natural.x) * zoom
	var tone := Color(level, level, level, fade)
	var corner := (view - box) * 0.5
	c.draw_texture_rect(art, Rect2(corner, box), false, tone)
	var step := 0
	while box.x * step < corner.x - 0.5:
		var near := box.x * step
		var far := minf(near + box.x, corner.x)
		var u := (far - near) / box.x
		for side: int in [-1, 1]:
			var seam := corner.x if side < 0 else corner.x + box.x
			var forward := (step % 2 == 0) == (side < 0)
			var from := 0.0 if forward else 1.0
			var to := from + (u if forward else -u)
			var a := _shade(level, near / corner.x, fade)
			var b := _shade(level, far / corner.x, fade)
			c.draw_polygon(PackedVector2Array([Vector2(seam + side * near, corner.y), Vector2(seam + side * far, corner.y), Vector2(seam + side * far, corner.y + box.y), Vector2(seam + side * near, corner.y + box.y)]),
					PackedColorArray([a, b, b, a]), PackedVector2Array([Vector2(from, 0.0), Vector2(to, 0.0), Vector2(to, 1.0), Vector2(from, 1.0)]), art)
		step += 1


## 옆으로 갈수록 어두워지는 정도. 이음매(far = 0)에서 가운데 그림과 밝기가 같아야 경계선이 보이지 않는다
static func _shade(level: float, far: float, fade: float) -> Color:
	var tone := level * lerpf(1.0, 0.2, far)
	return Color(tone, tone, tone, fade)
