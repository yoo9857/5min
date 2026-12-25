## 「오로라」 창: 용사 오로라와 무기 오로라를 용의 비늘로 한 단계씩 올린다 (Aura). 무대의 용사가 지금 모습 또는 고른 단계를 입어 보인다.
## 용사 탭 · 무기 탭의 오로라 단추가 연다. 처음 열 때 만든다
class_name AuraSheet
extends ColorRect

const Opt := preload("res://game/ui/option_skin.gd")
const SideSkin := preload("res://game/ui/side_skin.gd")
const SKY := preload("res://game/ui/wing_stage.gdshader")
const STAGE_HEIGHT := 440.0
const HERO := Vector2(320, 320)
const BUTTON := Vector2(214, 78)
const TOUR := [[Vector2(0, 1), false], [Vector2(-1, 0), true], [Vector2(1, 1), true]]
const TOUR_SEC := 2.4
const RING_SEC := 1.0
const NAMES := { "character": "aura.hero", "weapon": "aura.weapon" }

var hero := HeroPreview.new()
## 묶음 → 한 줄 (character · weapon)
var rows: Dictionary[String, Row] = {}
## 미리보기 단추: 지금 · 1 · 2 · 3단계
var looks: Array[Opt.Action] = []
var purse := Label.new()
var notice := Label.new()
var _sky := ShaderMaterial.new()
var _items: Dictionary[String, String] = {}
var _view := -1
var _waiting := false
var _clock := 0.0
var _burst := 1.0
var _turn := 0
var _t := 0.0


## 한 줄 = 이름 · 단계 표시 · 효과 · 값 + 올리기 단추
class Row extends PanelContainer:
	const DOT := 9.0
	const NAME_SIZES: Array[int] = [24, 22, 20, 18, 16, 14]
	const EFFECT_SIZES: Array[int] = [21, 19, 17, 15, 13]
	var button: Opt.Action
	var step := 0
	var _name := UiTheme.label("", 24, Opt.GOLD)
	var _effect := UiTheme.label("", 21, Opt.IVORY)
	var _dots := Control.new()
	var _price := HBoxContainer.new()
	var _scales := UiTheme.label("", 23, Color.WHITE)
	var _coins := UiTheme.label("", 23, Color.WHITE)

	func _init(press: Callable) -> void:
		add_theme_stylebox_override("panel", UiTheme.box(Color("101b38"), Color("a8793c"), 2, 14, 14))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		add_child(line)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		line.add_child(info)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 12)
		info.add_child(head)
		_dots.custom_minimum_size = Vector2(Aura.max_step() * DOT * 3.0, DOT * 3.0)
		_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dots.draw.connect(_draw_dots)
		head.add_child(_dots)
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name.clip_text = true
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.add_child(_name)
		_effect.clip_text = true
		info.add_child(_effect)
		_price.add_theme_constant_override("separation", 6)
		info.add_child(_price)
		for pair: Array in [["scale", _scales], ["coin", _coins]]:
			_price.add_child(SideSkin.icon(str(pair[0]), 30))
			_price.add_child(pair[1])
		button = Opt.command("", BUTTON.y, true)
		button.custom_minimum_size.x = BUTTON.x
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(press)
		line.add_child(button)

	func tell(pool: String, id: String, busy: bool) -> void:
		step = Aura.step(pool, id)
		var why := Aura.check(pool, id)
		_name.text = "%s · %s" % [T.t(NAMES[pool]), Gacha.item_name(pool, id)]
		var top := why == Aura.ERR_MAX
		_effect.text = T.t("aura.effect", [Aura.percent(step)]) if top else T.t("aura.effect_next", [Aura.percent(step), Aura.percent(step + 1)])
		_price.modulate.a = 0.0 if top else 1.0
		var need := Aura.scales(pool, id)
		var coins := Aura.coins(pool, id)
		_scales.text = "%d/%d" % [Profile.currency("scales"), need]
		_coins.text = ShopPage.grouped(coins)
		_scales.add_theme_color_override("font_color", Color("ff9a86") if Profile.currency("scales") < need else Color.WHITE)
		_coins.add_theme_color_override("font_color", Color("ff9a86") if Profile.currency("coins") < coins else Color.WHITE)
		button.text = T.t("aura.locked" if why == Aura.ERR_LOCKED else "aura.max") if top or why == Aura.ERR_LOCKED else T.t("aura.raise", [step + 1])
		button.disabled = busy or top or why == Aura.ERR_LOCKED
		button.accessibility_name = "%s, %s, %s" % [_name.text, _effect.text, button.text]
		button.queue_redraw()
		_dots.queue_redraw()
		BattlePage.fit_font(_name, NAME_SIZES, Vector2(_name.size.x, 0.0))
		BattlePage.fit_font(_effect, EFFECT_SIZES, Vector2(_effect.size.x, 0.0))

	func _draw_dots() -> void:
		for i: int in Aura.max_step():
			var at := Vector2(DOT * (1.4 + 2.9 * i), _dots.size.y * 0.5)
			var gem := PackedVector2Array([at + Vector2(0, -DOT), at + Vector2(DOT, 0), at + Vector2(0, DOT), at + Vector2(-DOT, 0)])
			_dots.draw_colored_polygon(gem, [Color("3df0b4"), Color("9d78ff"), Color("ffcf5c")][mini(i, 2)] if i < step else Color("0a1024"))
			gem.append(gem[0])
			_dots.draw_polyline(gem, Color("dcbc82"), 2.0, true)


func _ready() -> void:
	var box := Opt.mount(self, "aura", T.t("aura.title"))
	box.add_theme_constant_override("separation", 10)
	var stage := ColorRect.new()
	stage.custom_minimum_size.y = STAGE_HEIGHT
	stage.clip_contents = true
	stage.material = _sky
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.shader = SKY
	_sky.set_shader_parameter("gold", Color("2f8f9a"))
	_sky.set_shader_parameter("shine", 0.5)
	box.add_child(stage)
	hero.size = HERO
	hero.z_index = -AuraLight2D.BEHIND + 1
	stage.add_child(hero)
	stage.add_child(_bag())
	notice.z_index = hero.z_index + 20
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_font_size_override("font_size", 30)
	notice.add_theme_color_override("font_color", Color("ffe08a"))
	notice.add_theme_color_override("font_outline_color", Color("0a1024"))
	notice.add_theme_constant_override("outline_size", 8)
	notice.modulate.a = 0.0
	ShopSkin.place(stage, notice, 0, 70, 0, 110, Rect2(0, 0, 1, 0))
	stage.resized.connect(func() -> void:
		hero.position = Vector2((stage.size.x - HERO.x) * 0.5, stage.size.y - HERO.y - 26.0)
		_sky.set_shader_parameter("ratio", stage.size)
		_sky.set_shader_parameter("heart", hero.position + HERO * Vector2(0.5, 0.56)))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	box.add_child(tabs)
	for i: int in Aura.max_step() + 1:
		var b := Opt.action(T.t("aura.now") if i == 0 else T.t("aura.step", [i]), 56)
		b.pressed.connect(_look.bind(i - 1 if i == 0 else i))
		tabs.add_child(b)
		looks.append(b)
	looks[-1].resized.connect(func() -> void: Opt.even(looks))
	for pool: String in Aura.POOLS:
		rows[pool] = Row.new(_raise.bind(pool))
		box.add_child(rows[pool])
	var source := UiTheme.label(T.t("aura.source", [int(GameDB.bal("boss.clears_per_day", 0))]), 20, Opt.IVORY)
	source.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	source.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(source)
	Profile.currency_changed.connect(func(_key: String, _amount: int) -> void: _refresh())
	Profile.server_state_applied.connect(_refresh)


## 무대 위 왼쪽: 지금 가진 용의 비늘
func _bag() -> PanelContainer:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UiTheme.box(Color(0.05, 0.05, 0.14, 0.78), Opt.GOLD, 2, 12, 5))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.z_index = hero.z_index + 20
	plate.position = Vector2(12, 12)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	plate.add_child(line)
	line.add_child(SideSkin.icon("scale", 34))
	purse.add_theme_font_size_override("font_size", 25)
	purse.add_theme_color_override("font_color", Color.WHITE)
	line.add_child(purse)
	return plate


## 이 용사와 이 무기의 오로라를 보여 준다. 아직 하나도 없으면 끝 단계를 입혀 무엇이 되는지부터 보인다
func present(cls: String, weapon: String) -> void:
	_items = { "character": cls, "weapon": weapon }
	_waiting = false
	notice.modulate.a = 0.0
	hero.show_hero(cls, weapon)
	_refresh()
	_look(-1 if rows["character"].step + rows["weapon"].step > 0 else Aura.max_step())
	_refresh.call_deferred()


## step = 입혀 볼 단계 (-1 = 지금 그대로)
func _look(step: int) -> void:
	_view = step
	hero.aura_view = Vector2i(step, step)
	hero._dress()
	for i: int in looks.size():
		looks[i].primary = (i - 1 if i == 0 else i) == step
		looks[i].button_pressed = looks[i].primary
		looks[i].queue_redraw()


func _refresh() -> void:
	if _items.is_empty() or not is_visible_in_tree():
		return
	purse.text = str(Profile.currency("scales"))
	for pool: String in rows:
		rows[pool].tell(pool, _items[pool], _waiting)


func _raise(pool: String) -> void:
	if _waiting:
		return
	_waiting = true
	_refresh()
	Backend.raise_aura(pool, _items[pool], _on_raised.bind(pool, _items[pool]))


func _on_raised(result: Dictionary, pool: String, id: String) -> void:
	_waiting = false
	var why := str(result.get("error", ""))
	match why:
		Aura.OK:
			Events.aura_changed.emit()
			if is_visible_in_tree() and _items.get(pool) == id:
				_look(-1)
				_celebrate(T.t("aura.done", [Aura.step(pool, id)]))
		Aura.ERR_SCALES:
			_say(T.t("aura.short_scales", [maxi(1, Aura.scales(pool, id) - Profile.currency("scales"))]))
		Aura.ERR_COINS:
			_say(T.t("enhance.short_coins"))
		Aura.ERR_MAX, Aura.ERR_LOCKED:
			Sfx.play("deny")
		_:
			_say(NetText.error(why))
	_refresh()


func _celebrate(text: String) -> void:
	_burst = 0.0
	if hero.aura != null:
		hero.aura.burst()
	Sfx.play("gacha_legend")
	_show(text)


func _say(text: String) -> void:
	Sfx.play("deny")
	_show(text)


func _show(text: String) -> void:
	notice.text = text
	var fade := create_tween()
	fade.tween_property(notice, "modulate:a", 1.0, 0.15).from(0.0)
	fade.tween_property(notice, "modulate:a", 0.0, 0.5).set_delay(1.8)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	_burst = minf(1.0, _burst + delta / RING_SEC)
	_sky.set_shader_parameter("clock", _clock)
	_sky.set_shader_parameter("burst", _burst)
	_sky.set_shader_parameter("flash", maxf(0.0, 1.0 - _burst * 4.0) * 0.5 * Calm.light())
	_t -= delta
	if _t <= 0.0:
		_t = TOUR_SEC
		_turn = (_turn + 1) % TOUR.size()
		hero.travel(TOUR[_turn][0])
		if not bool(TOUR[_turn][1]):
			hero.travel(Vector2.ZERO)
