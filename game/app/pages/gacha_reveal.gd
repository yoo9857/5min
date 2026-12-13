## 이미 지급된 뽑기 결과만 연출한다. 바닥에서 별을 깨워 카드를 부르고, 높은 등급은 해당 카드가
## 앞으로 나와 봉인을 푼 뒤 정체를 드러낸다. 용사 초상은 클로즈업에서 결과 칸까지 같은 리그를 쓴다.
## 시간표는 play()에서 한 번 만들고 화면 · 소리 · 건너뛰기가 같은 공개 시각을 따른다.
class_name GachaReveal
extends Control

signal closed
signal again_requested

const Light := preload("res://game/app/pages/summon_light.gd")
const Portrait := preload("res://game/app/pages/summon_portrait.gd")
const Signature := preload("res://game/app/pages/summon_signature.gd")
const FOIL := preload("res://game/app/pages/gacha_foil.gdshader")
const DIM := Color(0.03, 0.02, 0.08)
const DIM_ALPHA := 0.94
const HOT := Color(1.0, 0.97, 0.85)
const CARD_FILL := Color(0.12, 0.11, 0.2)
const CARD_BACK := Color(0.1, 0.12, 0.26)
const CENTER_AT := Vector2(0.5, 0.42)
const COLUMNS := 5
const CARD_GAP := 12.0
const SIDE := 22.0
const CARD_RATIO := 1.42
const SOLO_WIDTH := 350.0
const CIRCLE_RADIUS := 182.0
const NAME_SIZES: Array[int] = [21, 19, 17, 16, 15, 14, 13, 12]
const SOLO_NAME_SIZES: Array[int] = [42, 36, 32, 28, 24, 20]
const CUT_NAME_SIZES: Array[int] = [72, 64, 56, 48, 40, 32]
const LINE_SIZES: Array[int] = [32, 30, 28, 26, 24, 22]
const BUTTON_WIDTH := 290.0
const BUTTON_HEIGHT := 110.0
const BUTTONS_AT := 0.84
const HINT_AT := 0.9
const BACK_ART := "res://art/gacha/card_back.png"
const BG_ART := "res://art/gacha/summon_bg.jpg"
const FLOOR_AT := 0.775
const FLOOR_SQUASH := 0.3
const CIRCLE_LIGHT := Color(0.55, 0.83, 1.0)

class CardTitle:
	var rows: PackedStringArray
	var px: int


var _pool := ""
var _items: Array[Dictionary] = []
var _t := -1.0
var _opened := false
var _wait_t := 0.0
var _flipped := 0
var _reveal_at: Array[float] = []
var _seals: Array[float] = []
var _cuts: Array[float] = []
var _done_at := 0.0
var _best := "common"
var _cfg: Dictionary = {}
var _textures: Dictionary = {}
var _faces: Dictionary = {}
var _titles: Dictionary[String, CardTitle] = {}
var _divider := 0.812
var _new_badge := UiTheme.box(UiTheme.GOLD, UiTheme.INK, 2, 0, 8)
var _pickup_badge := UiTheme.box(UiTheme.DANGER, UiTheme.INK, 2, 0, 8)
var _new_width := 0.0
var _pickup_width := 0.0
var _back: StyleBox
var _card_back: Texture2D
var _bg: Texture2D
var _light: Light
var _foil := TextureRect.new()
var _metal := ShaderMaterial.new()
var _heroes: Array[Portrait] = []
var _front := Control.new()
var _front_light: Light
var _inspect := -1
var _inspect_t := 0.0
var _hint: Label
var _buttons: HBoxContainer
var ok_button: Button
var again_button: Button
var _again_face: Dictionary = {}


func _ready() -> void:
	top_level = true
	z_index = int(GameDB.bal("gacha.reveal.z", 120))
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_cfg = GameDB.bal("gacha.reveal", {})
	_back = UiTheme.skin_or("tab_cell", UiTheme.box(CARD_BACK, UiTheme.GOLD_DARK, 4, 0, 12))
	_card_back = load(BACK_ART) as Texture2D if ResourceLoader.exists(BACK_ART) else null
	_bg = load(BG_ART) as Texture2D if ResourceLoader.exists(BG_ART) else null
	_light = Light.new(self, _cfg)
	_front_light = Light.new(_front, _cfg)
	_metal.shader = FOIL
	_foil.material = _metal
	_foil.texture = _card_back
	_foil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foil.visible = false
	add_child(_foil)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	add_child(_front)
	_hint = UiTheme.label(T.t("gacha.skip"), UiTheme.SMALL_SIZE, UiTheme.TEXT_DIM)
	add_child(_hint)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 18)
	add_child(_buttons)
	ok_button = UiTheme.button(T.t("gacha.result.ok"), BUTTON_HEIGHT)
	ok_button.custom_minimum_size.x = BUTTON_WIDTH
	ok_button.focus_mode = Control.FOCUS_NONE
	ok_button.pressed.connect(close)
	_buttons.add_child(ok_button)
	again_button = UiTheme.button("", BUTTON_HEIGHT)
	again_button.custom_minimum_size.x = BUTTON_WIDTH
	again_button.focus_mode = Control.FOCUS_NONE
	UiTheme.primary(again_button)
	again_button.pressed.connect(func() -> void: again_requested.emit())
	_buttons.add_child(again_button)
	_again_face = GachaPage.price_face(again_button, true)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _n(key: String) -> float:
	return float(_cfg.get(key, 0.0))


func _fit() -> void:
	var view := get_viewport_rect().size
	position = Vector2.ZERO
	size = view
	_front.size = view
	var at := 0.76 if is_done() and _inspect < 0 else HINT_AT
	_hint.position = Vector2(0, view.y * (0.62 if is_waiting() else at))
	_hint.size = Vector2(view.x, 40)
	_buttons.position = Vector2(0, view.y * BUTTONS_AT)
	_buttons.size = Vector2(view.x, BUTTON_HEIGHT)
	_layout_cards()


## [한 번 더] 단추의 글 · 값 (부르는 쪽이 지금 묶음 · 횟수 · 무료 여부로 정한다)
func set_again(title: String, cost_text: String, currency: String, affordable: bool) -> void:
	GachaPage.set_price(_again_face, title, cost_text, currency, UiTheme.INK if affordable else UiTheme.DANGER.darkened(0.4))


func play(pool: String, items: Array[Dictionary]) -> void:
	if is_playing():
		_silence()
	_pool = pool
	_inspect = -1
	_items = items
	_t = 0.0
	_flipped = 0
	_opened = false
	_wait_t = 0.0
	_best = "common"
	_textures.clear()
	_foil.hide()
	for hero: Portrait in _heroes:
		hero.hide()
	for i: int in items.size():
		var item := str(items[i]["item"])
		var rarity := str(items[i]["rarity"])
		if Gacha.rank(rarity) > Gacha.rank(_best):
			_best = rarity
		_textures[item] = Gacha.item_texture(pool, item)
		if pool == "character":
			if i >= _heroes.size():
				var hero := Portrait.new()
				add_child(hero)
				move_child(hero, _front.get_index())
				_heroes.append(hero)
			_heroes[i].bind_hero(item, _textures[item], i)
	_layout_cards()
	_schedule()
	visible = true
	_buttons.visible = false
	_hint.visible = true
	_hint.text = T.t("gacha.tap")
	_hint.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE + 4)
	_hint.add_theme_color_override("font_color", UiTheme.GOLD)
	_hint.position.y = size.y * 0.62
	_redraw()


func _schedule() -> void:
	_reveal_at.clear()
	_seals.clear()
	_cuts.clear()
	var start := _deal_start() + maxf(0.0, _items.size() - 1.0) * _n("deal_gap") + _n("deal_sec") + 0.08
	_done_at = 0.0
	for got: Dictionary in _items:
		var rarity := str(got["rarity"])
		var high := _is_high(rarity)
		var seal := _n("legend_seal_sec" if rarity == "legend" else "seal_sec") if high else 0.0
		var cut := _n("legend_cutin_sec" if rarity == "legend" else "cutin_sec") if high else 0.0
		if _pool == "character" and _items.size() == 1 and not high:
			cut = _n("solo_hero_sec")
		var at := start + (seal if high else _n("flip_sec") * 0.5)
		_seals.append(seal)
		_cuts.append(cut)
		_reveal_at.append(at)
		_done_at = at + maxf(_n("flip_sec") * 0.5, cut)
		start = _done_at + 0.04 if cut > 0.0 else start + _n("flip_gap")


## 기다리던 마법진을 연다 (화면을 누르거나, ready_auto_sec 가 지나면)
func open() -> void:
	if _t < 0.0 or _opened:
		return
	_opened = true
	_t = 0.0
	_hint.text = T.t("gacha.skip")
	_hint.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	_hint.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_hint.position.y = size.y * HINT_AT
	Sfx.play("gacha_charge")


func is_waiting() -> bool:
	return _t >= 0.0 and not _opened


func is_playing() -> bool:
	return _t >= 0.0


## 모두 뒤집혀 단추가 나온 상태
func is_done() -> bool:
	return _t >= 0.0 and _opened and _t >= _done_at


## 처음부터 단추가 나올 때까지 (초)
func length() -> float:
	return _done_at


func item_count() -> int:
	return _items.size()


func flipped_count() -> int:
	return _flipped


func best_rarity() -> String:
	return _best


## 공개 전의 뒷면 집중 구간. 카드가 열리기 전에는 이름도 소리도 먼저 나오지 않는다.
func seal_index() -> int:
	if not _opened or _t < 0.0 or _flipped >= _items.size() or _seals[_flipped] <= 0.0:
		return -1
	return _flipped if _t >= _reveal_at[_flipped] - _seals[_flipped] else -1


func cutin_index() -> int:
	var i := _flipped - 1
	if i < 0 or _t < 0.0 or not _opened or is_done():
		return -1
	return i if _t < _reveal_at[i] + _cuts[i] else -1


func _silence() -> void:
	for cue: String in ["gacha_charge", "gacha_burst", "gacha_seal", "gacha_card", "gacha_rare", "gacha_legend"]:
		Sfx.stop(cue)


func skip() -> void:
	if _t < 0.0 or is_done():
		return
	_silence()
	_opened = true
	_t = _done_at
	_foil.hide()
	if _flipped < _items.size():
		_chime(_best)
	_flipped = _items.size()
	_show_buttons()
	_redraw()


func close() -> void:
	if _t < 0.0:
		return
	_silence()
	_inspect = -1
	_t = -1.0
	visible = false
	closed.emit()


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not _opened:
		open()
	elif not is_done():
		skip()
	elif _inspect >= 0:
		_inspect = -1
		_show_buttons()
		_redraw()
	elif _pool == "character":
		for i: int in _items.size():
			if _slot(i).has_point(event.position):
				inspect_hero(i)
				break
	accept_event()


## 획득한 용사 다시 보기. 연출 시간과 이미 받은 결과는 그대로 두고 누를 때까지 대기한다.
func inspect_hero(index: int) -> void:
	if not is_done() or _pool != "character" or index < 0 or index >= _items.size():
		return
	_inspect = index
	_inspect_t = 0.0
	_buttons.hide()
	_hint.text = T.t("gacha.return")
	_hint.position.y = size.y * HINT_AT
	_hint.show()
	_chime(str(_items[index]["rarity"]))
	_redraw()


func _spotlight() -> int:
	return _inspect if _inspect >= 0 else cutin_index()


func _age(i: int) -> float:
	return _inspect_t if i == _inspect else _t - _reveal_at[i]


func _is_high(rarity: String) -> bool:
	return Gacha.rank(rarity) >= Gacha.rank(str(_cfg.get("hold_rarity", "epic")))


func _deal_start() -> float:
	return _n("charge_sec") + _n("burst_sec") * 0.35


func _show_buttons() -> void:
	_buttons.visible = true
	_hint.visible = _pool == "character"
	if _hint.visible:
		_hint.text = T.t("gacha.inspect")
		_hint.position.y = size.y * 0.76
		_hint.add_theme_font_size_override("font_size", 24)
		_hint.add_theme_color_override("font_color", UiTheme.TEXT)


func _chime(rarity: String) -> void:
	if rarity == "legend":
		Sfx.play("gacha_legend")
	elif _is_high(rarity):
		Sfx.play("gacha_rare")
	else:
		Sfx.play("gacha_card")


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	if not _opened:
		_wait_t += delta
		if _wait_t >= _n("ready_auto_sec"):
			open()
		_redraw()
		return
	var before := _t
	_t += delta
	if _inspect >= 0:
		_inspect_t += delta
		_redraw()
		return
	if before < _n("charge_sec") and _t >= _n("charge_sec") and _t < _deal_start():
		Sfx.play("gacha_burst")
	var previous := _flipped
	while _flipped < _items.size() and _t >= _reveal_at[_flipped]:
		_flipped += 1
	if previous < _flipped:
		_chime(str(_items[_flipped - 1]["rarity"]))
	var sealed := seal_index()
	if sealed >= 0 and before < _reveal_at[sealed] - _seals[sealed]:
		Sfx.play("gacha_seal")
	if is_done() and not _buttons.visible:
		_show_buttons()
	_redraw()


func _redraw() -> void:
	queue_redraw()
	_front.queue_redraw()


func _center() -> Vector2:
	return size * CENTER_AT


## 카드 i 가 놓일 자리 (한 장이면 가운데 크게, 여러 장이면 COLUMNS 칸씩 줄지어)
func _slot(index: int) -> Rect2:
	if _items.size() <= 1:
		var solo := Vector2(SOLO_WIDTH, SOLO_WIDTH * CARD_RATIO)
		return Rect2(_center() - solo * 0.5, solo)
	var columns := mini(COLUMNS, _items.size())
	var rows := ceili(float(_items.size()) / columns)
	var w := (size.x - SIDE * 2.0 - CARD_GAP * (columns - 1)) / columns
	var card := Vector2(w, w * CARD_RATIO)
	var block := Vector2(columns * w + (columns - 1) * CARD_GAP, rows * card.y + (rows - 1) * CARD_GAP)
	var origin := _center() - block * 0.5
	@warning_ignore("integer_division")
	var cell := Vector2i(index % columns, index / columns)
	return Rect2(origin + Vector2(cell.x * (w + CARD_GAP), cell.y * (card.y + CARD_GAP)), card)


func _shake(elapsed: float) -> Vector2:
	if elapsed < 0.0 or is_done():
		return Vector2.ZERO
	var k := 1.0 - smoothstep(0.0, _n("shake_sec"), elapsed)
	return Vector2(sin(elapsed * 90.0), sin(elapsed * 70.0)) * _n("shake_px") * k


func _rarity_color(rarity: String) -> Color:
	return TowerPage.RARITY_COLORS.get(rarity, Color.WHITE)


func _draw() -> void:
	if _t < 0.0:
		return
	var charge := clampf(_t / _n("charge_sec"), 0.0, 1.0)
	var after := _t - _n("charge_sec")
	var fade := 1.0 if _opened else smoothstep(0.0, _n("dim_sec"), _wait_t)
	var tell := CIRCLE_LIGHT.lerp(_rarity_color(_best), smoothstep(0.57, 0.94, charge))
	var clock := _wait_t + _t
	var center := _center() + _shake(after)
	var seal := seal_index()
	var cut := _spotlight()
	_foil.visible = seal >= 0 and _card_back != null
	if _pool == "character" and (cut >= 0 or seal >= 0):
		for i: int in _items.size():
			if i != cut and _heroes[i].visible:
				_heroes[i].hide()
	_draw_sanctum(clock, charge, after, fade, tell)
	if after < _n("burst_sec"):
		_draw_star(center, clock, charge, after, fade, tell)
	if after >= 0.0 and after < _n("burst_sec"):
		var k := after / _n("burst_sec")
		_light.burst(center, size.x * 0.93, k, tell)
	if after >= 0.0 and after < 1.2:
		_light.sparks(center, after, tell, false)
	if is_done():
		_light.rays(center, _t - _done_at, size.length() * 0.64, Color(tell, smoothstep(0.0, 0.48, _t - _done_at) * 0.75), true)
	for i: int in _items.size():
		if i != seal:
			_draw_card(i, _shake(after), cut, seal)
	if seal >= 0:
		_draw_seal(seal)
	if cut >= 0:
		_draw_cutin(cut)
	elif is_done() and _items.size() == 1 and _pool == "character":
		_draw_voice(self, 0, size.y * 0.685, smoothstep(0.0, 0.21, _t - _done_at))


func _draw_sanctum(clock: float, charge: float, after: float, fade: float, tint: Color) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(DIM, DIM_ALPHA * fade))
	var settle := smoothstep(0.0, 0.64, after)
	var zoom := 1.04 + 0.02 * sin(clock * 0.4) + 0.11 * charge * (1.0 - settle)
	if _bg != null:
		var box := Vector2(_bg.get_size()) * maxf(size.x / _bg.get_width(), size.y / _bg.get_height()) * zoom
		var light := 0.64 - 0.32 * charge + 0.18 * settle
		draw_texture_rect(_bg, Rect2(size * 0.5 - box * 0.5, box), false, Color(light, light, light, fade))
	var foot := Vector2(size.x * 0.5, size.y * FLOOR_AT)
	var shade := Color(DIM, fade * 0.78)
	draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.51), Vector2(size.x, size.y * 0.51), Vector2(size.x, foot.y), Vector2(0, foot.y)]),
			PackedColorArray([Color(DIM, 0), Color(DIM, 0), shade, shade]))
	draw_rect(Rect2(0, foot.y, size.x, size.y - foot.y), shade)
	var radius := size.x * (0.46 + 0.065 * charge * (1.0 - settle))
	var turn := clock * 0.32 + charge * charge * 3.2 + 0.78 * settle
	var pulse := 0.5 + 0.5 * sin(clock * 2.4)
	var color := Color(tint.lightened(0.18), (0.6 + pulse * 0.16 + charge * 0.24 - settle * 0.25) * fade)
	SummonCircle.draw(self, foot, radius, turn, color, pulse, FLOOR_SQUASH)
	_light.glow(foot, radius * 0.74, Color(tint, 0.45 * fade))
	_light.dust(clock, tint, (0.68 + charge * 0.28 - settle * 0.45) * fade)


func _draw_star(center: Vector2, clock: float, charge: float, after: float, fade: float, tint: Color) -> void:
	var alpha := fade * (1.0 - smoothstep(0.0, _n("burst_sec"), after))
	var breath := 0.5 + 0.5 * sin(clock * 3.2)
	var grow := smoothstep(0.0, 0.73, charge)
	var squeeze := smoothstep(0.8, 0.98, charge)
	var r := CIRCLE_RADIUS * (0.86 + 0.055 * breath + 0.54 * grow - 0.61 * squeeze)
	var turn := clock * 0.55 + charge * charge * 5.7
	_light.rays(center, turn * 0.45, size.x * (0.63 + grow * 0.64), Color(tint, (0.42 + 0.45 * grow) * alpha))
	_light.column(center, 100.0 + 180.0 * charge, Color(tint, 0.42 * charge * alpha))
	SummonCircle.draw(self, center, r, turn, Color(tint.lightened(0.15), alpha), breath)
	for i: int in 4:
		var pt := center + Vector2.RIGHT.rotated(PI * i * 0.5 + turn * 0.35) * r * 0.99
		_light.gem(pt, 10.0, Color(tint, alpha))
		_light.flare(pt, 84.0, Color(tint, alpha))
	_light.spiral(Vector2(size.x * 0.5, size.y * FLOOR_AT), center, size.x * 0.44, charge, tint, _best == "legend")
	var core := 48.0 + breath * 12.0 + grow * 72.0 - squeeze * 94.0
	_light.glow(center, core * 4.5, Color(tint, alpha))
	_light.flare(center, core * 3.7, Color(HOT, alpha))
	_light.gem(center, core * 0.71, Color(HOT, alpha))
	if not _opened:
		var mark := Vector2(size.x * 0.5, _hint.position.y + 20.0)
		var half := _hint.get_theme_font("font").get_string_size(_hint.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.FONT_SIZE + 4).x * 0.5
		for side: int in [-1, 1]:
			var star := mark + Vector2(side * (half + 30.0 + breath * 4.0), 0)
			_light.gem(star, 8.0, Color(UiTheme.GOLD, alpha))
			draw_line(star + Vector2(side * 12.0, 0), star + Vector2(side * 70.0, 0), Color(UiTheme.GOLD, 0.6 * alpha), 1.6, true)


func _draw_seal(i: int) -> void:
	var k := 1.0 - (_reveal_at[i] - _t) / _seals[i]
	var rise := smoothstep(0.0, 0.48, k)
	var power := smoothstep(0.12, 0.72, k)
	var split := smoothstep(0.74, 1.0, k)
	var slot := _slot(i)
	var at := slot.get_center().lerp(_center(), rise) - Vector2(0, sin(rise * PI) * 56.0)
	var rarity := str(_items[i]["rarity"])
	var color := _rarity_color(rarity)
	var w := lerpf(slot.size.x, size.x * 0.51, rise) * (1.0 + power * 0.06)
	var span := Vector2(w, w * CARD_RATIO)
	draw_rect(Rect2(Vector2.ZERO, size), Color(DIM, 0.92 * rise))
	_light.rays(at, _t * 2.2, size.x * 1.3, Color(color, rise * (1.0 - split)))
	SummonCircle.draw(self, at, size.x * (0.38 + 0.2 * power), _t * 2.2, Color(color, 0.75 * rise), power)
	_light.column(at, 150.0 + 185.0 * power, Color(color, power))
	_light.glow(at, 1000.0, Color(color, 0.52 * power))
	_light.dust(_t * 2.0, color, rise)
	if _card_back != null:
		_foil.size = span
		_foil.position = at - span * 0.5
		_metal.set_shader_parameter("card_size", span)
		_metal.set_shader_parameter("phase", k)
		_metal.set_shader_parameter("legendary", rarity == "legend")
		_metal.set_shader_parameter("tint", color)
	else:
		_back.draw(get_canvas_item(), Rect2(at - span * 0.5, span))
		_light.gem(at, w * 0.24, UiTheme.GOLD)


func _returning(i: int) -> float:
	if _inspect >= 0:
		return 0.0
	var elapsed := _t - _reveal_at[i]
	return smoothstep(_cuts[i] - _n("return_sec"), _cuts[i], elapsed)


func _draw_cutin(i: int) -> void:
	var t := _age(i)
	var go := _returning(i)
	var alpha := 1.0 - go
	var got := _items[i]
	var rarity := str(got["rarity"])
	var tint := _rarity_color(rarity)
	var legend := rarity == "legend"
	var center := size * Vector2(0.5, 0.36) + _shake(t)
	var radius := minf(size.x * 0.51, size.y * 0.31)
	var id := str(got["item"])
	var hero := _pool == "character" and _heroes[i].id != ""
	var aura := tint.lerp(Signature.TINT.get(id, tint), 0.46)
	var pull := 1.0 - smoothstep(0.24, 0.69 if legend else 0.53, t)
	draw_rect(Rect2(Vector2.ZERO, size), Color(DIM, alpha))
	_light.rays(center, t * 1.75, size.length() * 0.66, Color(aura, 0.74 * alpha), true)
	_light.column(center, size.x * (0.72 + pull), Color(aura, 0.3 * alpha))
	SummonCircle.draw(self, center, radius * (1.1 + pull * 0.45), t * 0.93, Color(tint.lightened(0.26), 0.45 * alpha), 0.6)
	var ground := center + Vector2(0.0, radius * 0.8)
	SummonCircle.draw(self, ground, radius * 0.85, -t * 1.7, Color(tint, alpha * 0.74), 0.75, 0.16)
	_light.dust(t, aura, alpha)
	if hero:
		_light.orbit(center, radius, t, aura, false)
	if t < 1.2:
		_light.sparks(center, t, tint, legend)
	var tex: Texture2D = _textures[id]
	if tex == null:
		_light.gem(center.lerp(_slot(i).get_center(), go), radius * 0.38 * alpha, tint)
		return
	var art := _picture(_slot(i), tex)
	var natural := Vector2(tex.get_size())
	var fit := minf(size.x * 0.78 / natural.x, radius * 1.63 / natural.y)
	var span := natural * fit
	var at := center + Vector2(0, 12.0 * sin(t * 3.6))
	var impact := sin((t - 0.05) * 9.0) * exp(-t * 2.8)
	var shade := 1.0 - smoothstep(0.015, 0.14, t)
	var flash := sin(smoothstep(0.045, 0.21, t) * PI)
	if hero:
		var actor := _heroes[i]
		var close_up := span * (2.38 if legend else 1.92)
		var eyes := actor.eye_center() - Vector2.ONE * 0.5
		at = at.lerp(center - eyes * close_up + Vector2(-95.0 * pull + 54.0, 43.0), pull)
		span = span.lerp(close_up, pull)
		actor.pose(at.lerp(art.get_center(), go), span.lerp(art.size, go), t, tint, impact * 1.9, shade, flash, t)
	else:
		span *= 1.0 + 0.35 * impact
		at = at.lerp(art.get_center(), go)
		span = span.lerp(art.size, go)
		draw_set_transform(at, -0.42 * pull + 0.06 * impact, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-span * 0.5, span), false, Color.WHITE.lerp(tint.darkened(0.91), shade))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 카드 및 용사보다 앞에서 보이는 장식. 이름과 대사는 얼굴을 충분히 본 뒤 들어온다.
func _draw_front() -> void:
	if _t < 0.0:
		return
	var seal := seal_index()
	if seal >= 0:
		var k := 1.0 - (_reveal_at[seal] - _t) / _seals[seal]
		var strength := smoothstep(0.4, 0.96, k)
		var color := _rarity_color(str(_items[seal]["rarity"]))
		_front_light.flare(_center(), size.x * (0.38 + strength * 0.88), Color(color, strength))
		return
	var cut := _spotlight()
	if _pool == "character":
		for i: int in _items.size():
			var actor := _heroes[i]
			if not actor.visible:
				continue
			var t := _age(i)
			var power := smoothstep(0.12, 0.35, t)
			if i == cut:
				var tint := _rarity_color(str(_items[i]["rarity"]))
				var color := tint.lerp(Signature.TINT.get(actor.id, tint), 0.46)
				_front_light.orbit(size * Vector2(0.5, 0.36), minf(size.x * 0.51, size.y * 0.31), t, color, true)
				var cast := sin(clampf((t - 0.55) * 8.2, 0.0, PI))
				_front_light.flare(actor.glow_at(), actor.scale.y * 0.58, Color(color, cast))
			if _items.size() > 1 and i != cut:
				power *= 0.58
			Signature.draw(_front, _front_light, actor.id, actor.glow_at(), actor.scale.y, t, power)
	if cut < 0:
		return
	var elapsed := _age(cut)
	var rarity := str(_items[cut]["rarity"])
	var tint := _rarity_color(rarity)
	if elapsed < 0.21:
		_front_light.burst(_center(), size.x * 1.05, elapsed / 0.21, tint)
	var alpha := 1.0 - _returning(cut)
	var stamp := 0.57 if rarity == "legend" else 0.42
	var caption := smoothstep(stamp, stamp + 0.16, elapsed) * smoothstep(0.46, 1.0, alpha)
	if caption <= 0.0:
		return
	var y := size.y * 0.675 + 35.0 * (1.0 - caption)
	var mid := Vector2(size.x * 0.5, y)
	_front_light.glow(mid, size.x * 1.05, Color(DIM, caption * 0.94))
	var label := TowerPage.rarity_name(rarity)
	if bool(_items[cut].get("pickup", false)):
		label += "   " + T.t("gacha.pickup")
	_text(_front, label, y - 32.0, 32, Color(tint.lightened(0.38), caption))
	var font := get_theme_font("font", "Label")
	var gap := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x * 0.5 + 30.0
	for side: int in [-1, 1]:
		var from := mid + Vector2(side * gap, -42.0)
		var to := mid + Vector2(side * (gap + (size.x * 0.37 - gap) * caption), -42.0)
		_front.draw_line(from, to, Color(tint, 0.92 * caption), 2.0, true)
		_front_light.gem(from, 10.0, Color(tint, caption))
		_front_light.flare(to, 90.0, Color(tint, caption))
	var title := Gacha.item_name(_pool, str(_items[cut]["item"]))
	_text(_front, title, y + 46.0, _fit_size(font, title, size.x * 0.9, CUT_NAME_SIZES), Color(HOT, caption))
	if _pool == "character":
		_draw_voice(_front, cut, y + 112.0, smoothstep(stamp + 0.11, stamp + 0.29, elapsed) * caption)


func _text(canvas: Control, word: String, y: float, px: int, color: Color) -> void:
	var font := get_theme_font("font", "Label")
	canvas.draw_string_outline(font, Vector2(0, y), word, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, 9, Color(DIM, color.a))
	canvas.draw_string(font, Vector2(0, y), word, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, color)


func _draw_voice(canvas: Control, i: int, y: float, alpha: float) -> void:
	var key := "gacha.voice." + str(_items[i]["item"])
	if alpha > 0.0 and T.has(key):
		var word := T.t(key)
		var px := _fit_size(get_theme_font("font", "Label"), word, size.x * 0.88, LINE_SIZES)
		_text(canvas, word, y + (1.0 - alpha) * 12.0, px, Color(UiTheme.TEXT, alpha))


## 뽑거나 창 크기가 바뀔 때만 글꼴을 잰다. 두 줄이 필요하면 전체 카드의 구분선을 함께 올린다.
func _layout_cards() -> void:
	_titles.clear()
	_faces.clear()
	_divider = 0.812
	if _items.is_empty():
		return
	var font := get_theme_font("font", "Label")
	var solo := _items.size() == 1
	var room := maxf(1.0, _slot(0).size.x - (40.0 if solo else 26.0))
	_new_width = font.get_string_size(T.t("gacha.new"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26 if solo else 15).x + 14.0
	_pickup_width = font.get_string_size(T.t("gacha.pickup"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20 if solo else 11).x + 12.0
	for got: Dictionary in _items:
		var key := str(got["item"])
		if _titles.has(key):
			continue
		var title := Gacha.item_name(_pool, key)
		var caption := CardTitle.new()
		caption.rows = PackedStringArray([title])
		caption.px = _fit_size(font, title, room, SOLO_NAME_SIZES if solo else NAME_SIZES)
		if caption.px < 15 and title.contains(" "):
			caption.rows = _split_title(font, title)
			caption.px = 17
			_divider = 0.704
		for row: String in caption.rows:
			while caption.px > 1 and font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.px).x > room:
				caption.px -= 1
		_titles[key] = caption


## 단어를 자르지 않고 더 긴 쪽의 폭이 가장 짧아지는 경계를 고른다.
static func _split_title(font: Font, title: String) -> PackedStringArray:
	var best := INF
	var split := 0
	for i: int in title.length():
		if title[i] != " ":
			continue
		var left := font.get_string_size(title.left(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var right := font.get_string_size(title.substr(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		if maxf(left, right) < best:
			best = maxf(left, right)
			split = i
	return PackedStringArray([title.left(split), title.substr(split + 1)])


func _picture(box: Rect2, tex: Texture2D) -> Rect2:
	var room := Vector2(box.size.x * 0.84, box.size.y * (_divider - 0.14))
	var span := Vector2(tex.get_size()) * minf(room.x / tex.get_width(), room.y / tex.get_height())
	var center := Vector2(box.get_center().x, box.position.y + box.size.y * 0.117 + room.y * 0.5)
	return Rect2(center - span * 0.5, span)


func _draw_card(i: int, shake: Vector2, cut: int, seal: int) -> void:
	var start := _deal_start() + i * _n("deal_gap")
	if _t < start:
		return
	var deal := clampf((_t - start) / _n("deal_sec"), 0.0, 1.0)
	var ease_out := 1.0 - pow(1.0 - deal, 3.0)
	var slot := _slot(i)
	var since := _t - _reveal_at[i]
	var flip := clampf(0.5 + since / _n("flip_sec"), 0.0, 1.0) if _seals[i] == 0.0 else float(i < _flipped)
	var pop := 1.0 + 0.12 * sin(PI * flip) + 0.08 * sin(PI * deal)
	var center := _center().lerp(slot.get_center(), ease_out) + shake - Vector2(0, sin(PI * deal) * 84.0)
	var got := _items[i]
	var tint := _rarity_color(str(got["rarity"]))
	var box := Rect2(-slot.size * 0.5, slot.size)
	var faced := i < _flipped
	if faced and _is_high(str(got["rarity"])):
		_light.glow(center, slot.size.y * 2.1, Color(tint, 0.36))
	var zoom := (0.15 + 0.85 * ease_out) * pop
	var stretch := Vector2(zoom * maxf(0.018, absf(cos(PI * flip))), zoom)
	draw_set_transform(center, (1.0 - ease_out) * 0.78, stretch)
	if not faced:
		if _card_back != null:
			draw_texture_rect(_card_back, box, false)
		else:
			_back.draw(get_canvas_item(), box)
			_light.gem(Vector2.ZERO, box.size.x * 0.23, UiTheme.GOLD)
	else:
		var live := _pool == "character" and cut < 0 and seal < 0 and _heroes[i].id != ""
		_draw_face(box, got, tint, i != cut and not live)
		if live:
			var art := _picture(box, _textures[got["item"]])
			var motion := sin(since * 11.0) * exp(-since * 4.0) if _cuts[i] <= 0.0 else 0.0
			_heroes[i].pose(center + art.get_center() * stretch, art.size * stretch, since, tint, motion)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if faced and _is_high(str(got["rarity"])) and i != cut:
		var shine := 0.5 + 0.5 * cos(3.0 * since)
		var glint_y := slot.size.y * 0.26 if bool(got.get("pickup", false)) else 8.0
		_light.flare(slot.position + Vector2(slot.size.x - 9, glint_y), slot.size.x * (0.36 + 0.35 * shine), Color(tint, 0.95))


## 전설은 금테 안쪽에만 밤하늘 색을 입히고 빛을 받은 윗면과 아래 명패를 구분한다.
func _legend_finish(inner: Rect2, line: float) -> void:
	var a := inner.position
	var b := inner.end
	draw_polygon(PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]),
			PackedColorArray([Color("28316a"), Color("633974"), Color("171c3b"), Color("10192e")]))
	var gleam := Color(0.92, 0.75, 1.0, 0.13)
	var clear := Color(gleam, 0.0)
	draw_polygon(PackedVector2Array([a, Vector2(b.x, a.y), Vector2(a.x, line)]), PackedColorArray([clear, gleam, clear]))
	_light.glow(Vector2(inner.get_center().x, lerpf(a.y, line, 0.48)), inner.size.x, Color(1.0, 0.64, 0.39, 0.46))
	draw_rect(Rect2(a.x, line, inner.size.x, b.y - line), Color(0.05, 0.045, 0.16, 0.65))
	for x: float in [a.x + 4.0, b.x - 4.0]:
		_light.gem(Vector2(x, line), inner.size.x * 0.023, UiTheme.GOLD)


func _draw_face(box: Rect2, got: Dictionary, color: Color, draw_item: bool) -> void:
	var solo := _items.size() <= 1
	var edge := 6 if solo else 4
	var rarity := str(got["rarity"])
	_face(rarity, color, edge).draw(get_canvas_item(), box)
	var inner := box.grow(-float(edge) - (8.0 if solo else 5.0))
	var line := box.position.y + box.size.y * _divider
	if rarity == "legend":
		_legend_finish(inner.grow(0.0 if solo else -3.0), line)
	else:
		var light := Color(color, 0.46)
		var clear := Color(color, 0.0)
		draw_polygon(PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]),
				PackedColorArray([light, light, clear, clear]))
	draw_line(Vector2(inner.position.x, line), Vector2(inner.end.x, line), Color(color, 0.68), 1.8, true)
	if solo:
		var grade := TowerPage.rarity_name(rarity)
		var pos := Vector2(inner.position.x, inner.position.y + 32.0)
		draw_string_outline(get_theme_font("font", "Label"), pos, grade, HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 27, 6, UiTheme.INK)
		draw_string(get_theme_font("font", "Label"), pos, grade, HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 27, color.lightened(0.48))
	if draw_item:
		var tex: Texture2D = _textures.get(got["item"])
		if tex != null:
			draw_texture_rect(tex, _picture(box, tex), false)
		else:
			_light.gem(box.get_center(), box.size.x * 0.23, color)
	var font := get_theme_font("font", "Label")
	var caption := _titles[str(got["item"])]
	var step := caption.px * 1.14
	var base := Vector2(inner.position.x, (line + inner.end.y) * 0.5 + caption.px * 0.32)
	base.y -= (caption.rows.size() - 1) * step * 0.5
	for row: String in caption.rows:
		draw_string_outline(font, base, row, HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, caption.px, 6 if solo else 3, UiTheme.INK)
		draw_string(font, base, row, HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, caption.px, UiTheme.TEXT)
		base.y += step
	if bool(got.get("pickup", false)):
		var up := T.t("gacha.pickup")
		var up_size := 20 if solo else 11
		var up_tag := Rect2(box.end.x - _pickup_width, box.position.y - 6.0, _pickup_width, up_size + 8.0)
		_pickup_badge.draw(get_canvas_item(), up_tag)
		draw_string(font, up_tag.position + Vector2(0, up_size + 1.0), up, HORIZONTAL_ALIGNMENT_CENTER, _pickup_width, up_size, Color.WHITE)
	var tag_size := 26 if solo else 15
	if bool(got.get("new", false)):
		var word := T.t("gacha.new")
		var tag := Rect2(box.position + Vector2(-4, -6), Vector2(_new_width, tag_size + 10.0))
		_new_badge.draw(get_canvas_item(), tag)
		draw_string(font, tag.position + Vector2(0, tag_size + 2.0), word, HORIZONTAL_ALIGNMENT_CENTER, _new_width, tag_size, UiTheme.INK)
	else:
		var count := "×%d" % int(got.get("count", 1))
		var at := Vector2(box.position.x + float(edge) + 4.0, box.position.y + tag_size + float(edge) + 2.0)
		draw_string_outline(font, at, count, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - float(edge) - 6.0, tag_size, 5, UiTheme.INK)
		draw_string(font, at, count, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - float(edge) - 6.0, tag_size, UiTheme.TEXT)


## 카드 앞면 판: UI 세트의 칸 그림을 등급 색으로 물들인 것 (없으면 등급 색 테두리 판). 등급마다 한 번 만들어 둔다
func _face(rarity: String, color: Color, edge: int) -> StyleBox:
	if not _faces.has(rarity):
		_faces[rarity] = UiTheme.skin_or("tab_cell", UiTheme.box(CARD_FILL, color, edge, 0, 14), color.lerp(Color.WHITE, 0.45))
	return _faces[rarity]


static func _fit_size(font: Font, text: String, room: float, sizes: Array[int]) -> int:
	for s: int in sizes:
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= room:
			return s
	return sizes[sizes.size() - 1]
