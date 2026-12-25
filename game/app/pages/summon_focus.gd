## 한 장에 집중하는 장면: 봉인된 카드가 떨다 갈라지고(seal), 등진 빛 앞에 그림자가 서고(shadow), 정체가 드러난다(cutin). 시각과 배치는 host(GachaReveal)의 것을 쓴다.
## 층은 셋: spot(카드 · 용사 뒤의 어두운 무대) · glow(겹칠수록 밝아지는 빛) · front(이름 · 섬광). 용사와 장식틀이 그 사이에 낀다.
extends RefCounted

const Light := preload("res://game/app/pages/summon_light.gd")
const Signature := preload("res://game/app/pages/summon_signature.gd")
const Aura := preload("res://game/app/pages/summon_aura.gd")
const SummonSkin := preload("res://game/app/pages/summon_skin.gd")
const Strip := preload("res://game/app/pages/summon_strip.gd")
const Shatter := preload("res://game/app/pages/summon_shatter.gd")
const Card := preload("res://game/app/pages/summon_card.gd")
const Fx := preload("res://game/app/pages/summon_impact.gd")
const DIM := Color(0.03, 0.02, 0.08)
const HOT := Color(1.0, 0.97, 0.85)
const SHAPE := preload("res://art/gacha/card_shape.png")
const CARD_RATIO := 1.42
## 봉인의 이 지점부터 카드에 금이 간다 (SummonPlan 의 균열 소리와 같은 때)
const BREAK_AT := 0.70
const CUT_NAME_SIZES: Array[int] = [72, 64, 56, 48, 40, 32]
const LINE_SIZES: Array[int] = [32, 30, 28, 26, 24, 22]

var host: GachaReveal
var spot := Control.new()
var glow := Control.new()
var front := Control.new()
var _spot_light: Light
var _glow_light: Light
var _front_light: Light
## 봉인된 카드가 마지막으로 있던 자리 · 크기 (깨진 조각이 거기서 날아간다)
var _card_at := Vector2.ZERO
var _card_span := Vector2(367.0, 521.0)
var _plate := Shatter.new("card", 31)


func _init(reveal: GachaReveal, cfg: Dictionary) -> void:
	host = reveal
	_spot_light = Light.new(spot, cfg)
	_glow_light = Light.new(glow, cfg)
	_front_light = Light.new(front, cfg)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	front.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for layer: Control in [spot, glow, front]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spot.draw.connect(_draw_spot)
	glow.draw.connect(_draw_glow)
	front.draw.connect(_draw_front)


func fit(view: Vector2) -> void:
	for layer: Control in [spot, glow, front]:
		layer.size = view


## 봉인이 얼마나 지났나 0..1
func seal_phase(i: int) -> float:
	return 1.0 - (host.plan.reveal_at[i] - host._t) / host.plan.seals[i]


## 금이 가고 깨지는 카드. age < 0 = 아직 붙어 있다
func _draw_plate(i: int, k: float, age: float) -> void:
	if host._card_back == null:
		return
	var color := _seal_color(i, 1.0)
	if age < 0.0:
		var box := Rect2(_card_at - _card_span * 0.5, _card_span)
		_front_light.glow(_card_at, _card_span.x * (1.6 + 1.2 * k), Color(HOT, 0.75 * k))
		front.draw_texture_rect(SHAPE, box, false, color.lerp(HOT, 0.35 + 0.5 * k))
		Card.back(front, box, Card.BACK_RIM, Card.BACK_RIM_PAD, Color(color.lerp(HOT, 0.35 * k), 0.4 + 0.6 * k))
	_plate.plate(front, host._card_back, _card_at, _card_span, k, age, color, 1.0)


func redraw() -> void:
	spot.queue_redraw()
	glow.queue_redraw()
	front.queue_redraw()


func _draw_spot() -> void:
	if host._t < 0.0:
		return
	var seal := host.seal_index()
	var cut := host._spotlight()
	if seal >= 0:
		_draw_seal(seal)
	elif cut >= 0:
		if host._age(cut) < 0.0:
			_draw_shadow(cut)
		else:
			_draw_cutin(cut)
	elif host.is_done() and host._items.size() == 1 and host._pool == "character":
		_draw_voice(spot, 0, Card.voice_baseline(host._slot(0), host.size.y), smoothstep(0.0, 0.21, host._t - host.plan.done_at))


## 여러 장 가운데 나온 전설은 카드에서 한 번 더 불이 꺼진다
func blackout(i: int) -> float:
	if i < 0 or not host.plan.double_seal(i, host._rarities[i] == "legend"):
		return 0.0
	var k := seal_phase(i)
	return smoothstep(0.38, 0.43, k) * (1.0 - smoothstep(0.69, 0.71, k))


## 봉인된 카드의 빛깔: 전설도 갈라지기 전까지는 영웅의 빛이다
func _seal_color(i: int, k: float) -> Color:
	var color := host._rarity_color(host._rarities[i])
	if host.plan.double_seal(i, host._rarities[i] == "legend"):
		return host._rarity_color("epic").lerp(color, smoothstep(0.69, 0.73, k))
	return color


func _draw_seal(i: int) -> void:
	var k := seal_phase(i)
	var rise := smoothstep(0.0, 0.3, k)
	var power := smoothstep(0.12, 0.72, k)
	var split := smoothstep(0.8, 1.0, k)
	var dark := blackout(i)
	var lit := 1.0 - dark
	var slot := host._slot(i)
	var color := _seal_color(i, k)
	var shiver := Vector2(sin(host._clock * 67.0), sin(host._clock * 81.0)) * 7.0 * power * lit * Calm.shake()
	var at := slot.get_center().lerp(host._center(), rise) - Vector2(0, sin(rise * PI) * 56.0) + shiver
	var w := lerpf(slot.size.x, host._w * 0.51, rise) * (1.0 + power * 0.06)
	var span := Vector2(w, lerpf(slot.size.y, w * CARD_RATIO, rise))
	spot.draw_rect(Rect2(Vector2.ZERO, host.size), Color(DIM, 0.92 * rise))
	if lit > 0.0:
		_spot_light.rays(at, host._t * 2.2, host._w * 1.3, Color(color, rise * (1.0 - split) * lit))
		SummonCircle.draw(spot, at, host._w * (0.38 + 0.2 * power), host._t * 2.2, Color(color, 0.75 * rise * lit), power)
		_spot_light.column(at, 150.0 + 185.0 * power, Color(color, power * lit))
		_spot_light.glow(at, 1000.0, Color(color, 0.52 * power * lit))
		_spot_light.dust(host._t * 2.0, color, rise * lit)
	_card_at = at
	_card_span = span
	if host._card_back != null:
		host._foil.size = span
		host._foil.position = at - span * 0.5
		host._foil.modulate = Color.WHITE.darkened(0.93 * dark)
		host._metal.set_shader_parameter("card_size", span)
		host._metal.set_shader_parameter("phase", k)
		host._metal.set_shader_parameter("legendary", host._rarities[i] == "legend" and k > 0.7)
		host._metal.set_shader_parameter("tint", color)
	else:
		host._back.draw(spot.get_canvas_item(), Rect2(at - span * 0.5, span))
		_spot_light.gem(at, w * 0.24, UiTheme.GOLD)


## 컷인에서 그림이 서는 자리와 반지름
func _seat() -> Vector2:
	return Vector2(host.size.x * 0.5, host.size.y * 0.36)


func _reach(legend: bool) -> float:
	return minf(host._w * 0.51, host.size.y * (0.286 if legend else 0.31))


## 누구일까: 등진 빛 앞에 검은 그림자만 서 있다가 다가온다
func _draw_shadow(i: int) -> void:
	var sec := host.plan.teases[i]
	var k := clampf(1.0 + host._age(i) / maxf(0.01, sec), 0.0, 1.0)
	var legend := host._rarities[i] == "legend"
	var tint := host._rarity_color(host._rarities[i])
	var center := _seat()
	var radius := _reach(legend)
	var id := str(host._items[i]["item"])
	var rise := smoothstep(0.07, 0.3, k * sec)
	spot.draw_rect(Rect2(Vector2.ZERO, host.size), DIM)
	_spot_light.rays(center, host._t * 1.4, host._w * 1.1, Color(tint, 0.75), true)
	_spot_light.column(center, host._w * 0.55, Color(tint, 0.4))
	_spot_light.glow(center, radius * (3.4 + 0.7 * k), Color(tint.lightened(0.45), 0.95))
	_spot_light.dust(host._t, tint, 1.0)
	var tex: Texture2D = host._textures[id]
	if tex == null:
		return
	var span := Vector2(tex.get_size()) * minf(host._w * 0.78 / tex.get_width(), radius * 1.63 / tex.get_height())
	if host._pool == "character" and host._heroes[i].id != "":
		var actor := host._heroes[i]
		var close_up := span * ((2.06 if legend else 1.92) - 0.22 * (1.0 - k))
		var eyes := actor.eye_center() - Vector2.ONE * 0.5
		actor.pose(center - eyes * close_up + Vector2(-41.0, 43.0), close_up, host._t, tint, 0.0, 1.0 - 0.13 * k * k, 0.0)
		actor.opacity(rise)
	else:
		spot.draw_set_transform(center, -0.42 + 0.1 * (1.0 - k), Vector2.ONE * (1.0 + 0.16 * k))
		spot.draw_texture_rect(tex, Rect2(-span * 0.5, span), false, Color(tint.darkened(0.95), rise))
		spot.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func returning(i: int) -> float:
	if host._inspect >= 0:
		return 0.0
	var elapsed := host._t - host.plan.reveal_at[i]
	return smoothstep(host.plan.cuts[i] - host._n("return_sec"), host.plan.cuts[i], elapsed)


func _draw_cutin(i: int) -> void:
	var t := host._age(i)
	var go := returning(i)
	var alpha := 1.0 - go
	var got := host._items[i]
	var rarity := str(got["rarity"])
	var tint := host._rarity_color(rarity)
	var legend := rarity == "legend"
	var center := _seat() + (Fx.kick(t, host._n("shake_px") * Calm.shake()) if legend else Vector2.ZERO)
	var radius := _reach(legend)
	var id := str(got["item"])
	var hero := host._pool == "character" and host._heroes[i].id != ""
	var epic := rarity == "epic"
	var aura := tint.lerp(Signature.TINT.get(id, tint), 0.14 if epic else 0.46)
	var pull := 1.0 - smoothstep(0.22, 0.66 if legend else 0.53, t)
	spot.draw_rect(Rect2(Vector2.ZERO, host.size), Color(DIM, alpha))
	if legend:
		var painting: Texture2D = host._portraits.art.get(id)
		var frame := host._frame()
		var room := Rect2(frame.position, Vector2(frame.size.x, host.size.y * 0.66))
		if host._zoom > 1.0:
			room.size.x = host.size.y * 0.72
			room.position.x = frame.end.x - room.size.x
		Fx.panorama(spot, _spot_light, painting, id, center, t, alpha, room.grow_individual(-Fx.INSIDE, -Fx.INSIDE, -Fx.INSIDE, 0.0))
		if painting != null:
			center.x -= frame.size.x * (0.155 if host._zoom <= 1.0 else 0.235) * (1.0 - pull)
	_spot_light.rays(center, t * 1.75, host.size.length() * 0.66, Color(aura, (0.36 if legend else 0.58) * alpha), true)
	_spot_light.column(center, host._w * (0.72 + pull), Color(aura, (0.16 if legend else 0.3) * alpha))
	if epic:
		var lean := host._w * (0.2 if host._zoom <= 1.0 else 0.44)
		if not hero and host._textures[id] != null:
			var shape := Vector2(host._textures[id].get_size())
			lean = clampf(host.size.x * 0.5 - minf(host._w * 0.39, radius * 0.815 * shape.x / shape.y) - 24.0, 0.0, lean)
		center.x -= lean * (1.0 - pull)
		_draw_strip(i, t, alpha, tint, radius)
	SummonCircle.draw(spot, center, radius * (1.1 + pull * 0.45), t * 0.93, Color(tint.lightened(0.26), (0.24 if epic else 0.45) * alpha), 0.6)
	var ground := center + Vector2(0.0, radius * 0.8)
	SummonCircle.draw(spot, ground, radius * 0.85, -t * 1.7, Color(tint, alpha * 0.74), 0.75, 0.16)
	_spot_light.dust(t, aura, alpha)
	if hero:
		_spot_light.orbit(center, radius, t, aura, false)
	if t < 1.2:
		_spot_light.sparks(center, t, tint, legend)
	if Gacha.rank(rarity) > 1:
		Fx.snap(spot, _spot_light, center, tint, 1.0 - t / Fx.SNAP_SEC)
	var tex: Texture2D = host._textures[id]
	if tex == null:
		_spot_light.gem(center.lerp(host._slot(i).get_center(), go), radius * 0.38 * alpha, tint)
		return
	var art := host._art_rect(i, tex)
	var natural := Vector2(tex.get_size())
	var ratio := minf(host._w * 0.78 / natural.x, radius * 1.63 / natural.y)
	var span := natural * ratio
	var at := center + Vector2(0, 9.0 * sin(t * 3.6))
	if legend:
		at.y += Fx.landing(t) * radius
		span *= 1.0 + Fx.landing(t) * 0.4
	var impact := sin((t - 0.05) * 9.0) * exp(-t * 2.8)
	var shade := 1.0 - smoothstep(0.015, 0.14, t)
	var flash := sin(smoothstep(0.045, 0.21, t) * PI) * Calm.light()
	if hero:
		var actor := host._heroes[i]
		var close_up := span * (2.06 if legend else 1.92)
		var eyes := actor.eye_center() - Vector2.ONE * 0.5
		at = at.lerp(center - eyes * close_up + Vector2(-95.0 * pull + 54.0, 43.0), pull)
		span = span.lerp(close_up, pull)
		actor.pose(at.lerp(art.get_center(), go), span.lerp(art.size, go), t, tint, impact * 1.9, shade, flash, t)
		actor.opacity(1.0)
	else:
		span *= 1.0 + 0.35 * impact
		at = at.lerp(art.get_center(), go)
		span = span.lerp(art.size, go)
		spot.draw_set_transform(at, -0.42 * pull + 0.06 * impact, Vector2.ONE)
		spot.draw_texture_rect(tex, Rect2(-span * 0.5, span), false, Color.WHITE.lerp(tint.darkened(0.91), shade))
		spot.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 영웅의 띠: 용사는 원화의 눈, 무기 · 부품은 그 물건을 크게
func _draw_strip(i: int, t: float, alpha: float, tint: Color, radius: float) -> void:
	var id := str(host._items[i]["item"])
	var painting: Texture2D = host._portraits.art.get(id)
	var ghost := painting == null
	var at := _seat()
	var half := radius * 0.62
	var face := Vector2(host.size.x * 0.34, host.size.x + 40.0)
	if host._zoom > 1.0:
		face = Vector2(at.x - half * 0.7, at.x + half * 3.3)
	if ghost:
		face = Vector2(at.x - half * 1.4, at.x + half * 2.6)
	Strip.draw(spot, _spot_light, at, half, t, alpha, tint, host._textures[id] if ghost else painting, Vector2.ONE * 0.5 if ghost else SummonSkin.eyes(id), face, ghost)


## 겹칠수록 밝아지는 빛: 봉인된 별 · 카드 꼬리 · 새어 나오는 빛 · 갈라지는 금
func _draw_glow() -> void:
	if host._t < 0.0:
		return
	if host._rite.visible:
		host._rite.shine(glow, _glow_light)
	var seal := host.seal_index()
	var cut := host._spotlight()
	if seal >= 0:
		var k := seal_phase(seal)
		var color := _seal_color(seal, k)
		var lit := 1.0 - blackout(seal)
		_glow_light.glow(host._center(), host._w * (0.7 + 0.9 * k), Color(color, 0.5 * k * lit))
		if blackout(seal) > 0.0:
			_glow_light.flare(host._center(), 90.0 + 260.0 * host.plan.pulse(host._t), Color(HOT, blackout(seal)))
		return
	if cut >= 0 or host.is_done():
		return
	for i: int in host._items.size():
		var deal := (host._t - host.plan.deal_at - i * host._n("deal_gap")) / host._n("deal_sec")
		if deal > 0.0 and deal < 1.0:
			var path := PackedVector2Array()
			for step: int in Aura.TAIL:
				path.append(_flight(i, maxf(0.0, deal - step * 0.055)))
			Aura.trail(_glow_light, path, deal)
		var k := host._restless(i)
		if k > 0.0:
			var box := host._slot(i)
			Aura.leak(glow, _glow_light, Rect2(box.position + host._tremble(i), box.size), k, host._clock + i, host._rarity_color("epic"))


## 앞면이 지금 실제로 있는 자리 (튀어 오르는 중에도)
func _face_box(i: int) -> Rect2:
	var face := host._faces[i]
	var span := host._plain_slot(i).size * face.scale
	return Rect2(face.position - span * 0.5, span)


## 별에서 나와 제자리로 날아가는 카드의 자리. deal = 0 별 .. 1 제자리
func _flight(i: int, deal: float) -> Vector2:
	return host._center().lerp(host._slot(i).get_center(), 1.0 - pow(1.0 - deal, 3.0)) - Vector2(0, sin(PI * deal) * 84.0)


## 카드 및 용사보다 앞에서 보이는 장식. 이름과 대사는 얼굴을 충분히 본 뒤 들어온다.
func _draw_front() -> void:
	if host._t < 0.0:
		return
	var seal := host.seal_index()
	if seal >= 0:
		var k := seal_phase(seal)
		if k >= BREAK_AT:
			_draw_plate(seal, (k - BREAK_AT) / (1.0 - BREAK_AT), -1.0)
		var lit := 1.0 - blackout(seal)
		var strength := smoothstep(0.4, 0.96, k)
		var color := _seal_color(seal, k)
		_front_light.flare(host._center(), host._w * (0.38 + strength * 0.88), Color(color, strength * lit))
		return
	var cut := host._spotlight()
	if cut < 0:
		for i: int in host._items.size():
			var age := host._t - host.plan.reveal_at[i] - host.plan.cuts[i] - (0.0 if host.plan.cuts[i] > 0 else host._n("flip_sec") * 0.34)
			if host._is_up(i) and age >= 0:
				Fx.land(_front_light, _face_box(i), age, Gacha.rank(host._items[i].rarity), i, host._divider)
	if cut >= 0 and host._age(cut) < 0.0:
		var opened := host._age(cut) + host.plan.teases[cut]
		_draw_plate(cut, 1.0, opened)
		if opened < 0.3:
			_front_light.burst(host._center(), host._w * 1.1, opened / 0.3, host._rarity_color(host._rarities[cut]))
		return
	if host._pool == "character":
		for i: int in host._items.size():
			var actor := host._heroes[i]
			if not actor.visible:
				continue
			var t := host._age(i)
			var power := smoothstep(0.12, 0.35, t)
			if i == cut:
				var tint := host._rarity_color(str(host._items[i]["rarity"]))
				var color := tint.lerp(Signature.TINT.get(actor.id, tint), 0.46)
				_front_light.orbit(actor.position, minf(host._w * 0.51, host.size.y * 0.31), t, color, true)
				var cast := sin(clampf((t - 0.55) * 8.2, 0.0, PI))
				_front_light.flare(actor.glow_at(), actor.scale.y * 0.58, Color(color, cast))
			if host._items.size() > 1 and i != cut:
				power *= 0.58
			Signature.draw(front, _front_light, actor.id, actor.glow_at(), actor.scale.y, t, power)
	if cut < 0:
		return
	var elapsed := host._age(cut)
	var rarity := str(host._items[cut]["rarity"])
	var tint := host._rarity_color(rarity)
	var alpha := 1.0 - returning(cut)
	if rarity == "legend":
		Fx.break_seal(front, _front_light, elapsed, tint, alpha, host._w)
	elif elapsed > 0.045 and elapsed < 0.25:
		_front_light.burst(host._center(), host._w * 1.05, (elapsed - 0.045) / 0.205, tint)
	var stamp := 0.61 if rarity == "legend" else 0.42
	var caption := smoothstep(stamp, stamp + 0.16, elapsed) * smoothstep(0.46, 1.0, alpha)
	if caption <= 0.0:
		return
	var legend := rarity == "legend"
	var y := host.size.y * 0.715 if legend else host.size.y * 0.675 + 35.0 * (1.0 - caption)
	var mid := Vector2(host.size.x * 0.5, y)
	if not legend:
		_front_light.glow(mid, host._w * 1.05, Color(DIM, caption * 0.94))
	Fx.caption(front, _front_light, mid, elapsed, host._items[cut], caption)
	text(front, Fx.label(host._items[cut]), y - (11.0 if legend else 32.0), 32, Color(tint.lightened(0.38), caption))
	var font := host.get_theme_font("font", "Label")
	var title := Gacha.item_name(host._pool, str(host._items[cut]["item"]))
	var px := Card.fit_size(font, title, minf(host.size.x, host._w * 1.2) - 158 if legend else host._w * 0.9, CUT_NAME_SIZES)
	if legend:
		px = mini(px, 60)
	text(front, title, y + (27 + px * 0.42 if legend else 46.0), px, Color(HOT, caption))
	if host._pool == "character":
		_draw_voice(front, cut, y + (125.0 if legend else 112.0), smoothstep(stamp + 0.11, stamp + 0.29, elapsed) * caption)


func text(canvas: Control, word: String, y: float, px: int, color: Color) -> void:
	var font := host.get_theme_font("font", "Label")
	canvas.draw_string_outline(font, Vector2(0, y), word, HORIZONTAL_ALIGNMENT_CENTER, host.size.x, px, 9, Color(DIM, color.a))
	canvas.draw_string(font, Vector2(0, y), word, HORIZONTAL_ALIGNMENT_CENTER, host.size.x, px, color)


func _draw_voice(canvas: Control, i: int, y: float, alpha: float) -> void:
	var key := "gacha.voice." + str(host._items[i]["item"])
	if alpha > 0.0 and T.has(key):
		var word := T.t(key)
		var px := roundi(Card.fit_size(host.get_theme_font("font", "Label"), word, minf(host.size.x, host.size.y) * 0.88, LINE_SIZES) * host._zoom)
		text(canvas, word, y + (1.0 - alpha) * 12.0, px, Color(UiTheme.TEXT, alpha))
