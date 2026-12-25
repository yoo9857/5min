## 전설의 봉인 · 개방 · 낙하를 공개 시각에서 계산한다. 다시 보기와 프레임 건너뛰기도 같은 장면으로 수렴한다.
extends RefCounted

const Light := preload("res://game/app/pages/summon_light.gd")
const Card := preload("res://game/app/pages/summon_card.gd")
const SummonSkin := preload("res://game/app/pages/summon_skin.gd")
const Trim := preload("res://game/ui/side_trim.gd")
const Background := preload("res://core/background.gd")
const GOLD := Color("ffbc42")
const HOT := Color("fff9cd")
const INK := Color("06091d")
const FIRE := Color("f16b14")
## 전설 틀의 금속 안쪽까지의 거리. 뒤의 그림은 이 안에만 그린다
const INSIDE := 24.0
## 찰나의 한 컷이 사라지는 시간 · 몰려드는 어둠의 갈래 수
const SNAP_SEC := 0.075
const WEDGES := 46


var art: Dictionary = {}
var _requests: Dictionary = {}


func prepare(id: String) -> void:
	if art.has(id):
		return
	art[id] = SummonSkin.portrait(id)
	var path := SummonSkin.Art.ROOT + id + ".png"
	if ResourceLoader.exists(path) and Background.read(path, "Texture2D") == OK:
		_requests[id] = path


func poll() -> void:
	if _requests.is_empty():
		return
	for id: String in _requests.keys():
		var path: String = _requests[id]
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var full := ResourceLoader.load_threaded_get(path) as Texture2D
		if full != null:
			art[id] = full
		_requests.erase(id)


func clear() -> void:
	for path: String in _requests.values():
		ResourceLoader.load_threaded_get(path)
	_requests.clear()
	art.clear()


static func stage(c: Control, light: Light, center: Vector2, tint: Color, show: float, age: float) -> void:
	var rect := Rect2(Vector2.ZERO, c.size)
	SummonSkin.vignette(c, rect, Color(INK, 0.34 * show), Color(INK, 0.69 * show))
	var ready := smoothstep(0.0, 0.4, age)
	if ready <= 0:
		return
	light.rays(center, age * 0.42, c.size.length() * 0.61, Color(tint, 0.29 * ready), true)
	var y := c.size.y * 0.76 + 20.0
	Trim._halo(c, center.x, y, 660, 112, Color(INK, 0.98 * ready))


static func kick(t: float, strength: float) -> Vector2:
	var shock := exp(-t * 11) * Vector2(sin(72 * t), -1.65 * sin(t * 53))
	var slam := maxf(0, t - 0.636)
	var after := exp(-slam * 12) * Vector2(0.42 * sin(67 * slam), 1.62 * sin(52 * slam))
	return (shock + after) * strength


static func landing(t: float) -> float:
	return bounce(t - 0.64)


static func bounce(t: float) -> float:
	var v := clampf(t, 0.0, 0.36)
	return 0.14 * sin(v * 32.0) * exp(-v * 10) * (1.0 - smoothstep(0.23, 0.36, v))


## 금속 파편은 폭발 좌표에서 초기 속도로 발사하고 중력으로 휘어진다. 중심부는 초상을 위해 비워 둔다.
static func _shards(c: Control, light: Light, origin: Vector2, t: float, alpha: float) -> void:
	if t < 0 or t > 1.6:
		return
	for i: int in 36:
		var seed := fposmod(i * 0.618033989, 1.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var direction := Vector2(side * (0.46 + 0.7 * seed), -1.15 + fposmod(i * 0.347, 1.0) * 1.86)
		var v := direction * (490.0 + 400.0 * seed)
		var p := origin + direction * 62 + t * v + Vector2.DOWN * 455 * t * t
		var fade := (1.0 - smoothstep(0.18, 1.4 - 0.38 * seed, t)) * alpha
		if fade < 0.01 or not Rect2(Vector2.ZERO, c.size).grow(55).has_point(p):
			continue
		var axis := (v + Vector2.DOWN * 910 * t).normalized().rotated(t * 6.0 * side)
		var h := axis * (6.0 + seed * 18) * fade
		var w := axis.orthogonal() * (1.4 + 4.4 * seed) * (0.2 + absf(cos(17 * t + i)))
		if h.length() * w.length() < 0.5:
			continue
		var gleam := Color(HOT, fade)
		var amber := Color(FIRE, fade)
		c.draw_polygon(PackedVector2Array([p - h, p + w, p + h * 0.6, p - w]), PackedColorArray([amber, gleam, gleam, amber]))
		if i % 4 == 0:
			light.flare(p, 80 * fade, Color(GOLD, fade))


## 정체가 드러나는 찰나의 한 컷: 배경이 등급의 빛으로 가득 차고 가장자리에서 어둠이 몰려든다 (주인공은 그 앞에 검은 그림자로 선다).
## 「흔들림 · 번쩍임 줄이기」면 그리지 않는다
static func snap(c: Control, light: Light, at: Vector2, tint: Color, k: float) -> void:
	if k <= 0.0 or Calm.light() < 1.0:
		return
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(tint.lerp(HOT, 0.12), k))
	light.glow(at, c.size.length() * 1.1, Color(HOT, k))
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var reach := c.size.length()
	var room := minf(c.size.x, c.size.y) * 0.36
	for i: int in WEDGES:
		var seed := fposmod(i * 0.618034, 1.0)
		var angle := TAU * (i + 0.7 * seed) / WEDGES
		var tip := room * (1.0 + 0.9 * fposmod(i * 0.381966, 1.0))
		var spread := TAU / WEDGES * (0.14 + 0.36 * seed)
		points.append_array(PackedVector2Array([at + Vector2.from_angle(angle) * tip, at + Vector2.from_angle(angle - spread) * reach, at + Vector2.from_angle(angle + spread) * reach]))
		for corner: int in 3:
			colors.append(Color(tint.darkened(0.88), k))
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), PackedInt32Array(range(points.size())), points, colors)


## width = 무대 폭
static func break_seal(c: Control, light: Light, t: float, tint: Color, alpha: float, width: float) -> void:
	var at := c.size * Vector2(0.5, 0.42)
	if t >= SNAP_SEC * 0.6 and t < 0.27:
		var phase := (t - SNAP_SEC * 0.6) / (0.27 - SNAP_SEC * 0.6)
		light.burst(at, width * 1.12, phase, tint)
		Trim._halo(c, at.x, at.y, 2200, 94, Color(HOT, 1.0 - phase))
	_shards(c, light, at, t - SNAP_SEC, alpha)
	var impact := t - 0.64
	if impact < 0.0 or impact >= 0.49:
		return
	var k := impact / 0.49
	var floor_at := Vector2(at.x, c.size.y * 0.36 + minf(width * 0.51, c.size.y * 0.286) * 0.8)
	var power := (1.0 - k) * alpha
	var r := (1.0 - pow(1 - k, 3)) * width * 0.76
	c.draw_set_transform(floor_at, 0.0, Vector2(1.0, 0.15))
	c.draw_arc(Vector2.ZERO, r, 0, TAU, 84, Color(GOLD, power * 0.42), 31 * power, true)
	c.draw_arc(Vector2.ZERO, r, 0, TAU, 84, Color(HOT, power), 6 * power, true)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	Trim._halo(c, floor_at.x, floor_at.y, 1100, 95, Color(GOLD, power * power))
	for side: int in [-1, 1]:
		light.flare(floor_at + Vector2(side * r, 0), 176, Color(HOT, power))


## 도감 원화(room 에)와 살아 있는 초상을 서로 다른 속도로 배치한다. 무기에는 중앙 후광만 남긴다.
static func panorama(c: Control, light: Light, tex: Texture2D, id: String, center: Vector2, t: float, alpha: float, room: Rect2) -> void:
	var k := smoothstep(0.21, 0.69, t) * smoothstep(0.38, 1.0, alpha)
	if k <= 0.0:
		return
	var extent := room.size
	light.glow(center, 1430, Color(FIRE, 0.65 * k))
	if tex != null:
		var drift := smoothstep(0.24, 2.24, t)
		var eyes := SummonSkin.eyes(id)
		var target := Vector2(0.73 - drift * 0.05, 0.394)
		var full := tex.get_size()
		var crop := extent * minf(full.x / extent.x, full.y / extent.y) / (1.49 + drift * 0.1)
		var start := (eyes * full - target * crop).clamp(Vector2.ZERO, full - crop)
		var u := [0.0, 0.61, 1.0]
		var v := [0.0, 0.26, 0.58, 1.0]
		for x: int in 2:
			for y: int in 3:
				var points := PackedVector2Array()
				var uv := PackedVector2Array()
				var colors := PackedColorArray()
				for d: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]:
					var p := Vector2(u[x + d.x], v[y + d.y])
					points.append(room.position + p * extent)
					uv.append((start + p * crop) / full)
					var fade := 0.0 if p.y == 1.0 else 0.12 if p.y == 0.0 else 0.94
					colors.append(Color(Color.WHITE, 0.0 if p.x == 0.0 else k * fade))
				c.draw_polygon(points, colors, uv, tex)


static func label(item: Dictionary) -> String:
	var title := TowerPage.rarity_name(str(item.rarity))
	if bool(item.get("pickup", false)):
		title += "  ·  " + T.t("gacha.result.pickup")
	return title


static func caption(c: Control, light: Light, mid: Vector2, elapsed: float, item: Dictionary, alpha: float) -> void:
	var type := str(item.rarity)
	var tint: Color = TowerPage.RARITY_COLORS[type]
	if type == "legend":
		var tone := preload("res://game/app/pages/summon_relics.gd").accent(str(item.item))
		var t := elapsed - 0.57
		var gap := c.get_theme_font("font", "Label").get_string_size(label(item), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x * 0.5 + 19
		for edge: int in [-1, 1]:
			var at := mid + Vector2(edge * gap, -23)
			var end := mid + Vector2(edge * (gap + 81), -23)
			c.draw_line(at, end, Color(tone, alpha * 0.6), 1.7, true)
			light.gem(at, 8, Color(tone, alpha))
			light.flare(at, 58, Color(tone, alpha * (0.51 + 0.37 * cos(t * 5.5))))
		var seat := mid - Vector2(0, 68)
		var stamp := 1.0 + 0.13 * sin(t * 19) * exp(-t * 6)
		SummonSkin.Plate.crest(c, seat, 3, Color(GOLD, alpha), 1.62 * stamp, 233)
		var travel := clampf((t - 0.16) / 0.46, 0.0, 1.0)
		var power := alpha * sin(PI * travel)
		if power > 0.001:
			for side: int in [-1, 1]:
				var pt := seat + Vector2(side * (1 - travel) * 294, 5)
				light.flare(pt, 124 * power, Color(HOT, power))
		var pulse := maxf(0, 1 - absf(fposmod(t, 2.6) - 0.63) / 0.25)
		if pulse > 0:
			light.flare(seat, 140 * pulse, Color(GOLD, alpha * pulse))
		return
	var font := c.get_theme_font("font", "Label")
	var gap := font.get_string_size(label(item), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x * 0.5 + 30.0
	for side: int in [-1, 1]:
		var from := mid + Vector2(side * gap, -42.0)
		var to := mid + Vector2(side * (gap + (c.size.x * 0.37 - gap) * alpha), -42.0)
		c.draw_line(from, to, Color(tint, 0.92 * alpha), 2.0, true)
		light.gem(from, 10.0, Color(tint, alpha))
		light.flare(to, 90.0, Color(tint, alpha))


## 앞면 틀이 빛나는 세기: 열릴 때 번쩍하고, 영웅 · 전설은 그 뒤로도 은은하게 숨쉰다
static func rim_light(age: float, rank: int, clock: float) -> float:
	if age < 0.0:
		return 0.0
	var flash := pow(maxf(0.0, 1.0 - age / (0.75 if rank > 1 else 0.42)), 1.6)
	var rest: float = [0.0, 0.0, 0.3, 0.44][rank] * (0.74 + 0.26 * sin(clock * 2.1)) * smoothstep(0.0, 0.5, age)
	return maxf(flash, rest)


## 안착 당시의 에너지와 대기 중 테두리를 흐르는 빛은 분리한다.
static func land(light: Light, slot: Rect2, age: float, rank: int, index: int, divider: float) -> void:
	var color: Color = Card.RIMS[Gacha.RARITY_RANK[rank]][1]
	var high := rank > 1
	if rank == 3 and age < 0.56:
		light.glow(slot.get_center(), slot.size.y * 1.5, Color(GOLD, 0.45 * pow(1.0 - age / 0.56, 2.0)))
	if not high:
		return
	var interval := 3.6 if rank == 3 else 5.4
	var phase := age if age < 1.2 else fposmod(age + index * 0.16, interval)
	if phase >= 1.2:
		return
	var rim := slot.size.x * 0.49
	var spark := slot.size.x * 0.3
	var fall := smoothstep(0.02, 0.71, phase)
	var meet := smoothstep(0.63, 0.98, phase)
	var power := sin(PI * minf(1.0, phase)) * (0.86 if rank == 3 else 0.55)
	var gem := Vector2(slot.get_center().x, slot.position.y + slot.size.y * divider - slot.size.x * 0.032)
	if power > 0.001:
		for side: int in [-1, 1]:
			var p := Vector2(gem.x + side * rim * (1.0 - meet), lerpf(slot.position.y + 9, gem.y, fall))
			light.flare(p, spark, Color(color, power))
	var flash := 1.0 - smoothstep(0.0, 0.21, absf(phase - 0.955))
	if flash > 0.001:
		light.flare(gem, spark * (1.6 if rank == 3 else 1.1) * flash, Color(color, flash * 0.86))
