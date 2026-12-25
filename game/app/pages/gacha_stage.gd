## 뽑기 전 성소. 확률표 순서로 보여 주며 좌우 넘김과 중앙의 인사는 실제 뽑기와 독립이다.
## 같은 초상 리그와 손끝 효과를 소환 결과에서도 사용한다. 바닥과 배경은 시즌과 대상에 맞춰 물든다.
class_name GachaStage
extends Control

signal featured_changed(item: String)

const Light := preload("res://game/app/pages/summon_light.gd")
const Portrait := preload("res://game/app/pages/summon_portrait.gd")
const Signature := preload("res://game/app/pages/summon_signature.gd")
const SummonSkin := preload("res://game/app/pages/summon_skin.gd")
const SANCTUM := "res://art/gacha/summon_bg.jpg"
const NAV_ZONE := 0.18
const BASE := Color(0.025, 0.027, 0.1)
const FOOTER := 114.0
const POOL_COLORS := { "character": Color(1.0, 0.8, 0.36), "weapon": Color(1.0, 0.52, 0.3), "part": Color(0.42, 0.86, 1.0) }
const MOTIF_COLORS := { "snow": Color(0.92, 0.97, 1.0), "ember": Color(1.0, 0.62, 0.25), "storm": Color(0.75, 0.8, 1.0), "leaf": Color(1.0, 0.72, 0.3) }

var _pool := ""
var _items: Array[Dictionary] = []
var _index := 0
var _t := 0.0
var _since_swap := 0.0
var _since_pool := 99.0
var _prev := -1
var _cfg: Dictionary = {}
var _textures: Dictionary = {}
var _flakes: Array[Dictionary] = []
var _season: Dictionary = {}
var _actor := Portrait.new()
var _art_alpha := 1.0
var _front := Control.new()
var _light: Light
var _accent: Light
var _bg: Texture2D
var _painting: Texture2D
var _previous_art: Texture2D
var _previous_eyes: Vector2
var _eyes := Vector2.ZERO
var _span := Vector2.ZERO
var _react_t := -1.0
var _manual := false
var _direction := 1
var _holding := false
var _down := Vector2.ZERO
var _tip := ""
var _response := ""
var _plate := UiTheme.box(Color("0a1025e0"), Color("ddbc7e99"), 1, 0, 18)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_cfg = GameDB.bal("gacha.stage", {})
	_bg = load(SANCTUM) as Texture2D if ResourceLoader.exists(SANCTUM) else null
	_light = Light.new(self, GameDB.bal("gacha.reveal", {}))
	_accent = Light.new(_front, GameDB.bal("gacha.reveal", {}))
	add_child(_actor)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_front)
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.draw.connect(_draw_front)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in int(_n("motif_count")):
		_flakes.append({ "x": rng.randf(), "y": rng.randf(), "speed": rng.randf_range(0.06, 0.16), "sway": rng.randf() * TAU, "size": rng.randf_range(2.5, 6.5) })


func _n(key: String) -> float:
	return float(_cfg.get(key, 0.0))


func show_pool(id: String) -> void:
	_pool = id
	_items = Gacha.rates(id)
	_index = 0
	_prev = -1
	_since_swap = 0.0
	_since_pool = 0.0
	_season = Gacha.season()
	_textures.clear()
	_manual = false
	_holding = false
	_direction = 1
	_tip = T.t("gacha.preview.greet" if id == "character" else "gacha.preview.item")
	_focus()


func _focus() -> void:
	_since_swap = 0.0
	_react_t = -1.0
	_actor.hide()
	_previous_art = _painting if _prev >= 0 else null
	_previous_eyes = _eyes
	_painting = null
	if not _items.is_empty():
		if not _textures.has(featured()):
			_textures[featured()] = Gacha.item_texture(_pool, featured())
		if _pool == "character":
			_eyes = SummonSkin.eyes(featured())
			_painting = SummonSkin.portrait(featured())
			_actor.bind_hero(featured(), _textures[featured()], _index)
			var key := "gacha.voice." + featured()
			_response = T.t(key) if T.has(key) else Gacha.item_name(_pool, featured())
		else:
			_response = T.t("gacha.preview.rate", [Gacha.percent_text(float(_items[_index]["percent"]))])
	featured_changed.emit(featured())
	_redraw()


func pool() -> String:
	return _pool


## 지금 무대에 떠 있는 물건 id ("" = 빈 묶음)
func featured() -> String:
	return str(_items[_index]["item"]) if _index < _items.size() else ""


## 지금 떠 있는 물건이 이번 시즌 픽업인가
func featured_pickup() -> bool:
	return _index < _items.size() and bool(_items[_index].get("pickup", false))


func motif() -> String:
	return str(_season.get("motif", ""))


## 무대 분위기 색: 시즌이 있으면 시즌 색, 없으면 묶음 색
func mood_color() -> Color:
	return Gacha.season_color(_season, pool_color())


func featured_rarity() -> String:
	return str(_items[_index]["rarity"]) if _index < _items.size() else "common"


func feature_count() -> int:
	return _items.size()


func feature_index() -> int:
	return _index


func pool_color() -> Color:
	return POOL_COLORS.get(_pool, Color.WHITE)


func step(direction: int) -> void:
	if _items.size() < 2 or direction == 0:
		return
	_manual = true
	_advance(signi(direction))


func _advance(direction: int) -> void:
	_direction = direction
	_prev = _index
	_index = posmod(_index + direction, _items.size())
	_focus()


func react() -> void:
	if _items.is_empty():
		return
	_prev = -1
	_manual = true
	_since_swap = 0.0
	_react_t = 0.0
	Sfx.play("gacha_card")
	_redraw()


func is_reacting() -> bool:
	return _react_t >= 0.0


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_down = event.position
		_holding = _down.y > 62.0 and _down.y < size.y - FOOTER
	elif _holding:
		_holding = false
		var delta_x: float = event.position.x - _down.x
		if absf(delta_x) >= _n("swipe_px"):
			step(-1 if delta_x > 0.0 else 1)
		elif absf(event.position.y - _down.y) < _n("swipe_px") and Rect2(Vector2.ZERO, size).has_point(event.position):
			if _down.x < size.x * NAV_ZONE or _down.x > size.x * (1.0 - NAV_ZONE):
				step(-1 if _down.x < size.x * 0.5 else 1)
				Sfx.play("click")
			else:
				react()
	accept_event()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_holding = false
		return
	_t += delta
	_since_pool += delta
	if is_reacting():
		_react_t += delta
		if _react_t > _n("react_sec"):
			_react_t = -1.0
	if not _holding:
		_since_swap += delta
	if _items.size() > 1 and _since_swap >= _n("manual_sec" if _manual else "feature_sec"):
		_manual = false
		_advance(1)
	_redraw()


func _redraw() -> void:
	queue_redraw()
	_front.queue_redraw()


func _head() -> float:
	return clampf(size.y * 0.14, 70, 100)


func _floor_at() -> Vector2:
	var gap := clampf(size.y * 0.115, 48, 88)
	var x := size.x * 0.36 if _painting != null else size.x * 0.5
	return Vector2(x, size.y - FOOTER - gap)


func _center() -> Vector2:
	var foot := _floor_at()
	return Vector2(foot.x, (_head() + foot.y) * 0.5)


func preview_extent() -> Vector2:
	return _span


func _tint() -> Color:
	var grade: Color = TowerPage.RARITY_COLORS.get(featured_rarity(), UiTheme.GOLD)
	var hue: Color = Signature.TINT.get(featured(), pool_color())
	return grade.lerp(hue, 0.53)


func _draw() -> void:
	if size.x < 2.0 or size.y < FOOTER + 152.0 or _items.is_empty():
		return
	var foot := _floor_at()
	var center := _center()
	var color := _tint()
	var mood := mood_color().lerp(pool_color(), 0.28 if _pool == "character" else 0.79)
	var pulse := 0.5 + 0.5 * sin(_t * 1.85)
	var zoom := 1.04 + 0.022 * pulse
	draw_rect(Rect2(Vector2.ZERO, size), BASE)
	if _bg != null:
		var span := Vector2(_bg.get_size()) * maxf(size.x / _bg.get_width(), size.y / _bg.get_height()) * zoom
		var at := Vector2((size.x - span.x) * 0.5, clampf(foot.y - span.y * 0.76, size.y - span.y, 0))
		var shade := Color("6e6a80") if _pool == "character" else Color("9c5545") if _pool == "weapon" else Color("40869f")
		draw_texture_rect(_bg, Rect2(at, span), false, shade)
	_light.glow(center, size.x * 1.34, Color(mood, 0.22))
	_light.rays(center, _t * _n("ray_spin") * 3.0, size.x, Color(color, 0.26))
	var turn := _t * 0.58 + 0.7 * smoothstep(0.0, 0.62, _since_pool)
	var halo := minf(size.x * 0.385, (foot.y - _head()) * 0.6)
	SummonCircle.draw(self, center, halo, -turn, Color(color, 0.33 + 0.09 * pulse), pulse)
	var k := clampf(_since_swap / _n("swap_sec"), 0.0, 1.0) if _prev >= 0 else 1.0
	if _painting != null:
		var region := Rect2(size.x * 0.28, 0, size.x * 0.72, size.y - FOOTER + 3)
		var focus := Vector2(0.59, 0.43)
		var mix := smoothstep(0.0, 0.95, k)
		if _previous_art != null and mix < 1.0:
			SummonSkin.paint(self, _previous_art, region, _previous_eyes, focus, 1.04, 0.5, 1.0 - mix)
		SummonSkin.paint(self, _painting, region, _eyes, focus, 1.02 + 0.02 * pulse, 0.51, mix)
		SummonSkin.vignette(self, region, Color(BASE, 0), Color(BASE, 0.23), true)
	_light.dust(_t, mood, 0.75)
	_draw_motif()
	var floor_radius := minf(foot.x * 0.9, size.x * 0.42)
	SummonCircle.draw(self, foot, floor_radius, turn, Color(color.lightened(0.38), 0.79 + 0.15 * pulse), pulse, minf(0.23, size.y * 0.106 / floor_radius))
	_light.glow(foot, size.x * 0.45, Color(color, 0.43))
	_shade(0.0, _head() * 1.55, Color(BASE, 0.94), Color(BASE, 0.0))
	_shade(size.y - FOOTER - 72, size.y - FOOTER, Color(BASE, 0.0), Color(BASE, 0.94))
	_shade(size.y - FOOTER, size.y, Color(Color("172441").lerp(color, 0.09), 0.99), Color("0a1025"))
	_rule(size.y - FOOTER, color)
	if is_reacting():
		_light.orbit(center, halo, _react_t, color, false)
		if _react_t < 0.38:
			_light.burst(center, halo * 1.25, _react_t / 0.38, color)
	if k < 0.78:
		var out := smoothstep(0.0, 0.78, k)
		_draw_item(_prev, 1.0 - out, -out * _direction)
	var enter := smoothstep(0.09, 1.0, k)
	_draw_item(_index, enter, (1.0 - enter) * _direction)
	var flash := 1.0 - smoothstep(0.0, 0.46, minf(_since_swap, _since_pool))
	if flash > 0.0 and not is_reacting():
		_light.flare(foot, 480.0, Color(color, flash))


func _shade(top: float, bottom: float, first: Color, last: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, bottom), Vector2(0, bottom)]),
			PackedColorArray([first, first, last, last]))


func _rule(y: float, color: Color) -> void:
	var middle := Vector2(size.x * 0.5, y)
	for side: int in [-1, 1]:
		draw_line(middle + Vector2(side * 12, 0), middle + Vector2(side * size.x * 0.43, 0), Color(color.lightened(0.4), 0.55), 1.8, true)
	_light.gem(middle, 10.0, color)
	_light.flare(middle, 64.0, color)


## 시즌 분위기: 눈은 흔들리며 내리고, 불씨는 깜빡이며 오르고, 폭풍은 빗줄기 + 가끔 번쩍, 낙엽은 돌며 떨어진다
func _draw_motif() -> void:
	var kind := motif()
	if kind == "":
		return
	var color: Color = MOTIF_COLORS.get(kind, Color.WHITE)
	if kind == "storm" and fmod(_t, 3.7) < 0.12:
		draw_rect(Rect2(Vector2.ZERO, size), Color(color, 0.16))
	for flake: Dictionary in _flakes:
		var speed := float(flake["speed"])
		var fall := fposmod(float(flake["y"]) + _t * speed * (-1.0 if kind == "ember" else 3.2 if kind == "storm" else 1.0), 1.0)
		var sway := sin(_t * 1.3 + float(flake["sway"]))
		var at := Vector2(fposmod(float(flake["x"]) + sway * 0.02 + (fall * 0.18 if kind == "storm" else 0.0), 1.0), fall) * size
		var r := float(flake["size"])
		match kind:
			"snow":
				_light.glow(at, r * (2.2 + r * 0.25), Color(color, 0.35 + r * 0.08))
			"ember":
				_light.glow(at, r * 3.4, Color(color, (0.5 + 0.45 * sway) * (1.0 - fall * 0.2)))
				_light.glow(at, r * 1.2, Color(1.0, 0.95, 0.8, 0.7 + 0.3 * sway))
			"storm":
				draw_line(at, at + Vector2(-7.0, 30.0), Color(color, 0.4), 2.0)
			"leaf":
				var turn := _t * 2.0 + float(flake["sway"])
				draw_colored_polygon(PackedVector2Array([at + Vector2(r * 1.6, 0).rotated(turn), at + Vector2(0, r * 0.7).rotated(turn),
						at + Vector2(-r * 1.6, 0).rotated(turn), at + Vector2(0, -r * 0.7).rotated(turn)]), Color(color, 0.8))


func _draw_item(index: int, alpha: float, slide: float) -> void:
	var tex: Texture2D = _textures.get(_items[index]["item"])
	var color := _tint()
	var hero := _pool == "character"
	var room := Vector2(size.x * (0.54 if hero else 0.62), _floor_at().y - _head() - (4.0 if hero else 14.0))
	var sway := sin(_t * TAU / _n("bob_sec"))
	var bounce := sin(maxf(0.0, _react_t) * 9.2) * exp(-maxf(0.0, _react_t) * 2.6)
	var center := _center() + Vector2(slide * 134.0, (2.0 if hero else _n("bob_px")) * sway - 13.0 * bounce)
	if tex == null:
		_light.gem(center, room.y * 0.23, Color(color, alpha))
		return
	var natural := Vector2(tex.get_size())
	var span := natural * minf(room.x / natural.x, room.y / natural.y)
	span *= 1.0 - 0.22 * absf(slide) + 0.055 * bounce
	if index == _index:
		_span = span
	if hero:
		var floor_y := _floor_at().y - 5.0
		center.y = floor_y - span.y * 0.48 - 12.0 * bounce + absf(slide) * 11.0
		draw_set_transform(Vector2(center.x, floor_y), 0.0, Vector2(1.0, 0.16))
		_light.glow(Vector2.ZERO, span.x * 0.67, Color(0.08, 0.03, 0.09, 0.82 * alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if hero and index == _index and _actor.id != "":
		_actor.pose(center, span, _t, color, bounce * 1.25, 0.0, 0.0, _react_t)
		_art_alpha = alpha
		_actor.opacity(alpha)
		return
	var tilt := 0.0 if hero else 0.046 * sway + 0.23 * bounce
	draw_set_transform(center, tilt, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-span * 0.5, span), false, Color(Color.WHITE, alpha))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if not hero:
		var angle := _t * 1.85
		var glint := center + Vector2(cos(angle), sin(angle)) * span * 0.32
		_light.flare(glint, 124, Color(color, alpha * (0.5 + 0.5 * sin(_t * 3.6))))


func _draw_front() -> void:
	if size.x < 2.0 or size.y < FOOTER + 152.0 or _items.is_empty():
		return
	var tint := _tint()
	var center := _center()
	if _actor.visible:
		Signature.draw(_front, _accent, featured(), _actor.glow_at(), _actor.scale.y, _t, _art_alpha)
	if is_reacting():
		_accent.orbit(center, minf(size.x * 0.385, (_floor_at().y - _head()) * 0.6), _react_t, tint, true)
		if _actor.visible:
			_accent.flare(_actor.glow_at(), _actor.scale.y * 0.62, Color(tint, sin(clampf((_react_t - 0.53) * 7.0, 0.0, PI))))
	if _items.size() > 1:
		for side: int in [-1, 1]:
			var c := Vector2(size.x * 0.5 + side * (size.x * 0.5 - 41.0), center.y)
			var outer := Rect2(c - Vector2(24, 33), Vector2(48, 66))
			SummonSkin.Trim.band(_front, outer, 16, Color("ffedab"), Color("95552c"))
			SummonSkin.Trim.band(_front, outer.grow(-2), 15, Color("29466c"), Color("0c142c"))
			var tip := c + Vector2(side * (8.0 + 1.5 * sin(_t * 3.1)), 0)
			var back := c - Vector2(side * 7.0, 0)
			_front.draw_polyline(PackedVector2Array([back - Vector2(0, 16), tip, back + Vector2(0, 16)]), UiTheme.GOLD, 5.0, true)
	_draw_bubble()


func _draw_bubble() -> void:
	var line := _response if is_reacting() else _tip
	var font := get_theme_font("font", "Label")
	var px := 22 if is_reacting() else 18
	var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while width > size.x - 68.0 and px > 14:
		px -= 1
		width = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var center := Vector2(size.x * 0.5, size.y - FOOTER - 24)
	var bg := Rect2(center - Vector2(width * 0.5 + 20.0, 17), Vector2(width + 40.0, 34))
	_plate.draw(_front.get_canvas_item(), bg)
	var ink := UiTheme.GOLD.lightened(0.48) if is_reacting() else UiTheme.TEXT
	_front.draw_string(font, Vector2(0.0, center.y + px * 0.35), line, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, ink)
