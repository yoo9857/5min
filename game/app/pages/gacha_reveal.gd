## 이미 지급된 결과를 연출한다. 별을 묶은 사슬 셋을 눌러 끊고(SummonRite), 카드를 받아 하나씩 연다. 화면 · 소리 · 멈칫 · 건너뛰기는 모두 play()에서 만든 시간표(SummonPlan)를 따른다.
## 누르면 다음 고비로 건너가고, 오른쪽 위 [건너뛰기]는 끝으로 간다 (아직 못 본 전설이 있으면 그 카드부터). 가로 화면은 늘리지 않고 한 폭의 무대(_w)에 크게(_zoom) 놓는다.
class_name GachaReveal
extends Control

signal closed
signal again_requested

const Light := preload("res://game/app/pages/summon_light.gd")
const Action := preload("res://game/app/pages/summon_action.gd")
const Portrait := preload("res://game/app/pages/summon_portrait.gd")
const Rite := preload("res://game/app/pages/summon_rite.gd")
const Hall := preload("res://game/app/pages/summon_hall.gd")
const Focus := preload("res://game/app/pages/summon_focus.gd")
const Lens := preload("res://game/app/pages/summon_camera.gd")
const FOIL := preload("res://game/app/pages/gacha_foil.gdshader")
const DIM := Color(0.03, 0.02, 0.08)
const HOT := Color(1.0, 0.97, 0.85)
const Card := preload("res://game/app/pages/summon_card.gd")
const Fx := preload("res://game/app/pages/summon_impact.gd")
const SummonSkin := preload("res://game/app/pages/summon_skin.gd")
const CARD_BACK := Color(0.1, 0.12, 0.26)
const CENTER_AT := Vector2(0.5, 0.42)
const CARD_RATIO := 1.42
const SOLO_WIDTH := 350.0
const BUTTON_WIDTH := 290.0
const BUTTON_HEIGHT := 110.0
const BUTTONS_AT := 0.84
const HINT_AT := 0.9
const BACK_ART := "res://art/gacha/card_back.png"
const BG_ART := "res://art/gacha/summon_bg.jpg"
## 별 아래 안내의 세로 자리 · 안내 세 가지(사슬이 하나씩 줄 때마다)
const CALL_AT := 0.62
const CALLS: Array[String] = ["gacha.tap", "gacha.strike", "gacha.last"]
## 가로 화면은 논리 높이가 세로와 같아 글과 카드가 절반으로 보인다 → 키운다
const WIDE_ZOOM := 1.35
## 가로 화면에서 전설 장식틀의 폭 (높이의 배수)
const WIDE_FRAME := 1.16
## 연출 동안 배경음악을 낮추는 정도 (데시벨): 기다림 · 봉인과 공개 · 암전 · 결과
const SOFT := { "wait": 5.0, "show": 11.0, "hush": 42.0, "done": 4.0 }
const SOFT_SPEED := 70.0

var _pool := ""
var _items: Array[Dictionary] = []
var _t := -1.0
var _opened := false
var _wait_t := 0.0
var _flipped := 0
var plan: SummonPlan
var _rarities: Array[String] = []
## 칸마다 몇 번째로 뒤집히나
var _place: Array[int] = []
var _cue := 0
var _hit := 0
var _beaten := 0
var _clock := 0.0
var _soft := 0.0
var _w := 720.0
var _zoom := 1.0
var _rite: Rite
var _lens := Lens.new()
var _cfg: Dictionary = {}
var _textures: Dictionary = {}
var _faces: Array[Card] = []
var _deck := Control.new()
var _portraits := Fx.new()
var _titles: Dictionary[String, Card.Title] = {}
var _divider := 0.812
var _back: StyleBox
var _card_back: Texture2D
var _bg: Texture2D
var _light: Light
var _foil := TextureRect.new()
var _metal := ShaderMaterial.new()
var _heroes: Array[Portrait] = []
var _regalia := preload("res://game/app/pages/summon_relics.gd").new()
var _focus: Focus
var _heading := Control.new()
var skip_button: Button
var _inspect := -1
var _inspect_t := 0.0
var _hint: Label
var _buttons := HBoxContainer.new()
var ok_button: Button
var again_button: Button
var _again_face: Action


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
	_focus = Focus.new(self, _cfg)
	_rite = Rite.new(_cfg)
	add_child(_rite)
	_deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_deck)
	add_child(_focus.spot)
	_metal.shader = FOIL
	_foil.material = _metal
	_foil.texture = _card_back
	_foil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foil.visible = false
	add_child(_foil)
	_regalia.hide()
	add_child(_regalia)
	add_child(_focus.glow)
	add_child(_focus.front)
	_hint = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT_DIM)
	_hint.add_theme_color_override("font_outline_color", SummonSkin.NIGHT)
	_hint.add_theme_constant_override("outline_size", 9)
	add_child(_hint)
	_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_heading.draw.connect(func() -> void: SummonSkin.results(_heading, _pool, _items, _slot(0).position.y / _zoom))
	add_child(_heading)
	skip_button = UiTheme.button(T.t("gacha.skip"), 54.0)
	skip_button.custom_minimum_size.x = 138.0
	skip_button.add_theme_font_size_override("font_size", 22)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		skip_button.add_theme_stylebox_override(state, UiTheme.box(Color(0.04, 0.05, 0.13, 0.82 if state == "pressed" else 0.62), Color(UiTheme.GOLD, 0.75), 2, 0, 27))
	skip_button.pressed.connect(leap_out)
	add_child(skip_button)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_buttons.add_theme_constant_override("separation", 18)
	add_child(_buttons)
	ok_button = _action_button(close, Action.Role.OK)
	again_button = _action_button(func() -> void:
		if _again_face.sure():
			again_requested.emit(), Action.Role.AGAIN)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _action_button(on_pressed: Callable, role: Action.Role) -> Button:
	var b := UiTheme.button("", BUTTON_HEIGHT)
	b.custom_minimum_size.x = BUTTON_WIDTH
	b.pressed.connect(on_pressed)
	_buttons.add_child(b)
	var face := Action.new(b, role)
	if role == Action.Role.AGAIN:
		_again_face = face
	ShopSkin.place(b, face, 0, 0, 0, 0)
	return b


func _n(key: String) -> float:
	return float(_cfg.get(key, 0.0))


func _fit() -> void:
	var view := get_viewport_rect().size
	_lens.rest()
	position = Vector2.ZERO
	scale = Vector2.ONE
	size = view
	_w = Hall.stage_width(view)
	_zoom = WIDE_ZOOM if ScreenMode.landscape(self) else 1.0
	_deck.size = view
	_focus.fit(view)
	_rite.fit(view, _center(), _w)
	_heading.size = view / _zoom
	_heading.scale = Vector2.ONE * _zoom
	_heading.queue_redraw()
	_hint.pivot_offset = Vector2(view.x * 0.5, 20)
	_hint.scale = Vector2.ONE * _zoom
	_hint.size = Vector2(view.x, 40)
	_seat_hint()
	_buttons.pivot_offset = Vector2(view.x * 0.5, 0)
	_buttons.scale = Vector2.ONE * _zoom
	_buttons.position = Vector2(0, view.y * BUTTONS_AT)
	_buttons.size = Vector2(view.x, BUTTON_HEIGHT)
	skip_button.reset_size()
	skip_button.scale = Vector2.ONE * _zoom
	var edge := SafeArea.margins(get_viewport())
	skip_button.position = Vector2(view.x - skip_button.size.x * _zoom - 18.0 - float(edge["right"]), 18.0 + float(edge["top"]))
	_layout_cards()


func _seat_hint() -> void:
	var at := CALL_AT if _t < _calls_until() else 0.76 if is_done() and _inspect < 0 else HINT_AT
	_hint.position = Vector2(0, size.y * at)


## 사슬이 다 끊길 때까지는 별 아래에서 부른다
func _calls_until() -> float:
	return plan.strikes[2] if plan != null else 0.0


## 결과가 나온 뒤의 잔액과 뽑기권으로 같은 횟수를 다시 뽑을 때의 값.
func refresh_again() -> void:
	_again_face.display(_pool, _items.size())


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
	_cue = 0
	_hit = 0
	_beaten = 0
	_lens.rest()
	_textures.clear()
	_portraits.clear()
	for face: Card in _faces:
		face.hide()
	_foil.hide()
	for hero: Portrait in _heroes:
		hero.hide()
	_rarities.clear()
	var voices: Array[String] = []
	for i: int in items.size():
		var item := str(items[i]["item"])
		var rarity := str(items[i]["rarity"])
		_rarities.append(rarity)
		voices.append("vo_skill_" + item if pool == "character" else "")
		_textures[item] = Gacha.item_texture(pool, item)
		if pool == "character":
			if _is_high(rarity):
				_portraits.prepare(item)
			if i >= _heroes.size():
				var hero := Portrait.new()
				add_child(hero)
				move_child(hero, _regalia.get_index())
				_heroes.append(hero)
			_heroes[i].bind_hero(item, _textures[item], i)
	plan = SummonPlan.new(_rarities, voices, _cfg, pool == "character" and items.size() == 1)
	_rite.bind(plan)
	_place.resize(items.size())
	for k: int in plan.order.size():
		_place[plan.order[k]] = k
	_layout_cards()
	visible = true
	_buttons.visible = false
	_heading.visible = false
	skip_button.visible = true
	_hint.visible = true
	_hint.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE + 6)
	_hint.add_theme_color_override("font_color", SummonSkin.PEARL)
	_fit()
	_redraw()


## 첫 사슬을 끊는다 (화면을 누르거나, ready_auto_sec 가 지나면)
func open() -> void:
	if _t < 0.0 or _opened:
		return
	_opened = true
	_t = 0.0


func is_waiting() -> bool:
	return _t >= 0.0 and not _opened


func is_playing() -> bool:
	return _t >= 0.0


## 모두 뒤집혀 단추가 나온 상태
func is_done() -> bool:
	return _t >= 0.0 and _opened and _t >= plan.done_at


## 처음부터 단추가 나올 때까지 (초)
func length() -> float:
	return plan.length() if plan != null else 0.0


func item_count() -> int:
	return _items.size()


func flipped_count() -> int:
	return _flipped


func best_rarity() -> String:
	return plan.best if plan != null else "common"


## 그 칸이 뒤집혔나
func _is_up(i: int) -> bool:
	return _place[i] < _flipped


## 공개 전의 뒷면 집중 구간. 카드가 열리기 전에는 이름도 소리도 먼저 나오지 않는다.
func seal_index() -> int:
	if not _opened or _t < 0.0 or _flipped >= _items.size():
		return -1
	var i := plan.order[_flipped]
	return i if plan.seals[i] > 0.0 and _t >= plan.reveal_at[i] - plan.seals[i] else -1


## 지금 크게 보여 주는 칸 (그림자로 서 있는 동안도 들어간다)
func cutin_index() -> int:
	if _flipped <= 0 or _t < 0.0 or not _opened or is_done():
		return -1
	var i := plan.order[_flipped - 1]
	return i if _t < plan.reveal_at[i] + plan.cuts[i] else -1


func _silence() -> void:
	for cue: String in ["gacha_charge", "gacha_burst", "gacha_seal", "gacha_card", "gacha_rare", "gacha_legend", "gacha_beat", "gacha_chain", "gacha_rise",
			"gacha_hush", "gacha_crack", "gacha_tense"]:
		Sfx.stop(cue)


## 끝 장면으로 (결과 단추까지)
func skip() -> void:
	if _t < 0.0 or is_done():
		return
	_silence()
	_opened = true
	_t = plan.done_at
	_pass_cues()
	_lens.rest()
	_foil.hide()
	_rite.hide()
	if _flipped < _items.size():
		_chime(plan.best)
	_flipped = _items.size()
	_sync_counts()
	_show_buttons()
	_redraw()


## [건너뛰기]: 아직 못 본 전설이 있으면 그 카드의 봉인부터 보여 준다
func leap_out() -> void:
	if _t < 0.0 or is_done():
		return
	var to := plan.leap_out(_t, _rarities)
	if to >= plan.done_at:
		skip()
		return
	_opened = true
	_jump(to)


## 화면을 눌렀다: 다음 고비로
func hurry() -> void:
	if not _opened:
		open()
		return
	var to := plan.leap(_t)
	if to > _t:
		_jump(to)


func _jump(to: float) -> void:
	_silence()
	_t = to
	_lens.rest()
	while _flipped < _items.size() and plan.reveal_at[plan.order[_flipped]] < to - 0.001:
		_flipped += 1
	_pass_cues()
	_sync_counts()
	_redraw()


## 건너뛴 구간의 소리와 충격은 내지 않는다 (지금 시각의 것은 다음 프레임에 난다)
func _pass_cues() -> void:
	while _cue < plan.cues.size() and float(plan.cues[_cue]["at"]) < _t - 0.001:
		_cue += 1
	while _hit < plan.hits.size() and float(plan.hits[_hit]["at"]) < _t - 0.001:
		_hit += 1


func close() -> void:
	if _t < 0.0:
		return
	_silence()
	_inspect = -1
	_t = -1.0
	visible = false
	_soften(0.0)
	_portraits.clear()
	closed.emit()


func _exit_tree() -> void:
	_soften(0.0)
	_portraits.clear()


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not is_done():
		hurry()
	elif _inspect >= 0:
		_inspect = -1
		_show_buttons()
		_redraw()
	else:
		for i: int in _items.size():
			if _slot(i).has_point(event.position):
				inspect_card(i)
				break
	accept_event()


## 지급된 카드 다시 보기. 연출 시간과 이미 받은 결과는 그대로 두고 누를 때까지 대기한다.
func inspect_card(index: int) -> void:
	if not is_done() or index < 0 or index >= _items.size():
		return
	_inspect = index
	_inspect_t = 0.0
	_buttons.hide()
	_heading.hide()
	_hint.text = T.t("gacha.return")
	_seat_hint()
	_hint.show()
	_chime(str(_items[index]["rarity"]))
	_redraw()


func _spotlight() -> int:
	return _inspect if _inspect >= 0 else cutin_index()


## 정체가 드러난 뒤 지난 시간 (그림자로 서 있는 동안은 음수)
func _age(i: int) -> float:
	return _inspect_t if i == _inspect else _t - plan.reveal_at[i] - plan.teases[i]


func _is_high(rarity: String) -> bool:
	return Gacha.rank(rarity) >= Gacha.rank(str(_cfg.get("hold_rarity", "epic")))


func _show_buttons() -> void:
	refresh_again()
	_buttons.show()
	_heading.queue_redraw()
	_heading.show()
	skip_button.hide()
	_hint.show()
	_hint.modulate.a = 1.0
	_hint.text = T.t("gacha.inspect")
	_seat_hint()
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
	_portraits.poll()
	_clock += delta
	_lens.apply(self, _center(), _n("shake_px"), delta)
	_soften(move_toward(_soft, _loudness(), SOFT_SPEED * delta))
	if not _opened:
		_wait_t += delta
		if floori(_wait_t / Rite.WAIT_BEAT) >= _beaten:
			_beaten += 1
			Sfx.play("gacha_beat")
		_call_out()
		if _wait_t >= _n("ready_auto_sec"):
			open()
		_rite.advance(delta, -1.0, _wait_t, _wait_t, smoothstep(0.0, _n("dim_sec"), _wait_t))
		_redraw()
		return
	var passed := _lens.flow(delta)
	_t += passed
	_rite.advance(passed, _t, _wait_t, _wait_t + _t, 1.0)
	if _inspect >= 0:
		_inspect_t += passed
		_redraw()
		return
	var previous := _flipped
	while _flipped < _items.size() and _t >= plan.reveal_at[plan.order[_flipped]]:
		_flipped += 1
	if previous < _flipped:
		_sync_counts()
	_play_cues()
	_call_out()
	var shown := cutin_index()
	skip_button.visible = not is_done() and (shown < 0 or _age(shown) < 0.0)
	if is_done() and not _buttons.visible:
		_show_buttons()
	_redraw()


## 시각이 된 소리 · 충격을 낸다
func _play_cues() -> void:
	while _cue < plan.cues.size() and float(plan.cues[_cue]["at"]) <= _t:
		var cue := plan.cues[_cue]
		_cue += 1
		var sound := str(cue["sound"])
		var pitch := float(cue["pitch"])
		if _t - float(cue["at"]) < SummonPlan.STALE_SEC and sound != "":
			Sfx.play(sound, Vector3.INF, pitch)
			if cue.has("buzz"):
				_buzz(float(cue["buzz"]))
	while _hit < plan.hits.size() and float(plan.hits[_hit]["at"]) <= _t:
		var hit := plan.hits[_hit]
		_hit += 1
		if _t - float(hit["at"]) < SummonPlan.STALE_SEC:
			_lens.hit(float(hit["hold"]), float(hit["punch"]))
			_buzz(float(hit["punch"]))


## 손에 오는 충격: 심장은 짧고 약하게, 폭발은 길고 세게
func _buzz(power: float) -> void:
	var span: Array = _cfg.get("buzz_ms", [18, 95])
	Buzz.play(roundi(lerpf(float(span[0]), float(span[1]), power)), power)


## 별 아래의 부름: 사슬이 줄 때마다 말이 바뀌고, 다 끊기면 사라진다
func _call_out() -> void:
	if is_done():
		return
	var broken := 0
	for at: float in plan.strikes:
		broken += int(_opened and _t >= at)
	_hint.visible = broken < CALLS.size()
	if not _hint.visible:
		return
	_hint.text = T.t(CALLS[broken])
	_hint.modulate.a = 0.88 + 0.12 * sin(_clock * 5.0)
	_seat_hint()


## 지금 배경음악을 얼마나 낮추나
func _loudness() -> float:
	if not _opened:
		return SOFT["wait"]
	if is_done():
		return SOFT["done"]
	return lerpf(SOFT["show"], SOFT["hush"], maxf(_rite.gloom(_t), _focus.blackout(seal_index())))


func _soften(db: float) -> void:
	if db != _soft:
		_soft = db
		Sfx.music.soften(db)


func _redraw() -> void:
	queue_redraw()
	_focus.redraw()


func _center() -> Vector2:
	return size * CENTER_AT


func _slot(index: int) -> Rect2:
	var box := _plain_slot(index)
	var middle := _center() + (Vector2.ZERO if _items.size() <= 1 else Vector2.DOWN * maxf(0.0, (size.y - 960.0) * 0.064))
	return Rect2(middle + (box.position - middle) * _zoom, box.size * _zoom)


## 키우기 전의 칸. 카드의 글자와 여백은 이 크기에 맞춰 그리고, 그릴 때 _zoom 만큼 키운다
func _plain_slot(index: int) -> Rect2:
	if _items.size() <= 1:
		var solo := Vector2(SOLO_WIDTH, SOLO_WIDTH * CARD_RATIO)
		var corner := _center() - solo * 0.5
		corner.y = minf(corner.y, size.y * 0.76 - solo.y - 106)
		if _zoom > 1.0:
			corner.y = _center().y - solo.y * 0.5 + 6.0
		return Rect2(corner.round(), solo)
	return Card.grid_slot(size, _center(), _items.size(), index)


## 그 칸에 들어간 그림의 자리 (화면 좌표)
func _art_rect(i: int, tex: Texture2D) -> Rect2:
	var plain := _plain_slot(i).size
	var art := Card.picture(Rect2(-plain * 0.5, plain), tex, _divider, _items.size() == 1)
	return Rect2(_slot(i).get_center() + art.position * _zoom, art.size * _zoom)


func _rarity_color(rarity: String) -> Color:
	return TowerPage.RARITY_COLORS.get(rarity, Color.WHITE)


func _draw() -> void:
	if _t < 0.0:
		return
	var after := _t - plan.burst_at if _opened else -1.0
	var fade := 1.0 if _opened else smoothstep(0.0, _n("dim_sec"), _wait_t)
	var t := _t if _opened else -1.0
	var tell := _rite.tint(t)
	var clock := _wait_t + _t
	var center := _center()
	var seal := seal_index()
	var cut := _spotlight()
	_foil.visible = seal >= 0 and _card_back != null and _focus.seal_phase(seal) < Focus.BREAK_AT
	if cut >= 0 and _items[cut].rarity == "legend" and _age(cut) >= 0.0:
		var frame := _frame()
		_regalia.position = frame.position
		_regalia.unveil(frame.size, _items[cut].item, _age(cut), _focus.returning(cut))
		_regalia.show()
	else:
		_regalia.hide()
	if _pool == "character" and (cut >= 0 or seal >= 0):
		for i: int in _items.size():
			if i != cut and _heroes[i].visible:
				_heroes[i].hide()
	Hall.draw(self, _light, _bg, clock, _rite.power(t), after, _rite.gloom(t), fade, tell)
	if after >= 0.0 and after < _n("burst_sec"):
		_light.burst(center, _w * 0.93, after / _n("burst_sec"), tell)
	if after >= 0.0 and after < 1.2:
		_light.sparks(center, after, tell, plan.best == "legend")
	var show_deck := smoothstep(plan.deal_at - 0.08, plan.deal_at + 0.62, _t)
	if show_deck > 0.0:
		Fx.stage(self, _light, center, tell, show_deck, _t - plan.done_at)
	_deck.modulate = Color.WHITE.darkened(0.58 * _waiting_dark())
	for i: int in _items.size():
		if i != seal:
			_draw_card(i, cut, seal)


## 높은 카드만 남았을 때 이미 연 카드를 어둡게 하는 정도
func _waiting_dark() -> float:
	if plan.gather_at < 0.0 or _flipped >= _items.size():
		return 0.0
	return smoothstep(0.0, 0.35, _t - plan.gather_at)


## 전설을 담는 틀. 가로 화면에서는 늘리지 않고 가운데에 세운다
func _frame() -> Rect2:
	var span := size.x if _zoom <= 1.0 else minf(size.x, size.y * WIDE_FRAME)
	return Rect2((size.x - span) * 0.5, 0.0, span, size.y)


## 아직 열리지 않은 높은 카드가 떨리는 정도 0..1
func _restless(i: int) -> float:
	if _is_up(i) or not _is_high(_rarities[i]):
		return 0.0
	var landed := plan.deal_at + i * _n("deal_gap") + _n("deal_sec")
	var last := plan.reveal_at[i] - plan.seals[i]
	return smoothstep(landed, maxf(last, landed + 0.01), _t)


func _tremble(i: int) -> Vector2:
	var k := _restless(i)
	return Vector2(sin(_clock * 61.0 + i * 2.3), sin(_clock * 73.0 + i * 1.1)) * (1.0 + 4.5 * k) * minf(1.0, k * 6.0) * _zoom


## 뽑거나 창 크기가 바뀔 때만 글꼴을 잰다. 두 줄이 필요하면 전체 카드의 구분선을 함께 올린다.
func _layout_cards() -> void:
	_titles.clear()
	_divider = 0.805 if _items.size() == 1 else 1.0 - 43.0 / _plain_slot(0).size.y
	if _items.is_empty():
		return
	var font := get_theme_font("font", "Label")
	var solo := _items.size() == 1
	var room := maxf(1.0, _plain_slot(0).size.x - (40.0 if solo else 26.0))
	for got: Dictionary in _items:
		var key := str(got["item"])
		if _titles.has(key):
			continue
		var title := Gacha.item_name(_pool, key)
		var caption := Card.measure(font, title, room, solo)
		if caption.rows.size() > 1:
			_divider = 1.0 - 62.0 / _plain_slot(0).size.y
		_titles[key] = caption
	for i: int in _items.size():
		if i >= _faces.size():
			var face := Card.new()
			_deck.add_child(face)
			_faces.append(face)
		var extent := _plain_slot(i).size
		var item := str(_items[i].item)
		var title := _titles[item]
		var tex: Texture2D = _textures[item]
		var image := Card.picture(Rect2(-extent * 0.5, extent), tex, _divider, solo) if tex != null else Rect2()
		_faces[i].bind(_items[i], extent, _divider, solo, font, title.rows, title.px, tex, image, SummonSkin.portrait(item) if _pool == "character" else null)
	_sync_counts()


func _sync_counts() -> void:
	var owned := {}
	for k: int in range(_flipped - 1, -1, -1):
		var i := plan.order[k]
		var id := str(_items[i].item)
		if not owned.has(id):
			owned[id] = int(_items[i].get("count", 1))
		_faces[i].show_owned(owned[id])


func _draw_card(i: int, cut: int, seal: int) -> void:
	var start := plan.deal_at + i * _n("deal_gap")
	if _t < start:
		return
	var deal := clampf((_t - start) / _n("deal_sec"), 0.0, 1.0)
	var ease_out := 1.0 - pow(1.0 - deal, 3.0)
	var slot := _slot(i)
	var since := _t - plan.reveal_at[i]
	var flip := clampf(0.5 + since / _n("flip_sec"), 0.0, 1.0) if plan.seals[i] == 0.0 else float(_is_up(i))
	var landed := since - plan.cuts[i] - (0.0 if plan.cuts[i] > 0 else _n("flip_sec") * 0.34)
	var strike := Fx.bounce(landed)
	var pop := 1.0 + 0.09 * sin(PI * flip) + 0.08 * sin(PI * deal) + strike * (0.98 if plan.cuts[i] > 0 else 0.5)
	var center := _center().lerp(slot.get_center(), ease_out) + _tremble(i) - Vector2(0, sin(PI * deal) * 84.0)
	var got := _items[i]
	var flight := sin(PI * deal) * (slot.get_center().x - _center().x)
	center += Vector2(flight * 0.22, -flight * 0.1 - strike * slot.size.y * 0.52)
	var tint := _rarity_color(str(got["rarity"]))
	var plain := _plain_slot(i).size
	var box := Rect2(-plain * 0.5, plain)
	var faced := _is_up(i)
	if faced and _is_high(str(got["rarity"])):
		_light.glow(center, slot.size.y * 2.1, Color(tint, 0.36))
	var zoom := (0.15 + 0.85 * ease_out) * pop * _zoom
	var stretch := Vector2(zoom * maxf(0.018, absf(cos(PI * flip))), zoom)
	draw_set_transform(center, (1.0 - ease_out) * 0.86 + flight * 0.00058, stretch)
	if not faced:
		if _card_back != null:
			Card.back(self, box, _card_back)
		else:
			_back.draw(get_canvas_item(), box)
			_light.gem(Vector2.ZERO, box.size.x * 0.23, UiTheme.GOLD)
	else:
		var live := _pool == "character" and cut < 0 and seal < 0 and _heroes[i].id != ""
		_faces[i].present(center, stretch, i != cut and not live)
		_faces[i].gleam(Fx.rim_light(landed, Gacha.rank(str(got["rarity"])), _clock + i * 0.7))
		if live:
			var art := Card.picture(box, _textures[got["item"]], _divider, _items.size() == 1)
			var motion := sin(since * 11.0) * exp(-since * 4.0) if plan.cuts[i] <= 0.0 else 0.0
			_heroes[i].pose(center + art.get_center() * stretch, art.size * stretch, since, tint, motion)
			_heroes[i].opacity(1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
