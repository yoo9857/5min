## 오로라 창의 한 줄 (용사 또는 무기): 불빛에 비친 얼굴 · 무기 그림과 단계 불씨, 지금 효과 → 다음 효과, 값과 올리기 단추
extends PanelContainer

const SideSkin := preload("res://game/ui/side_skin.gd")
const Opt := preload("res://game/ui/option_skin.gd")
const Artwork := preload("res://game/app/pages/collection_art.gd")
const GLOW := preload("res://art/gacha/spark_dot.png")
const NAMES := { "character": "aura.hero", "weapon": "aura.weapon" }
const TONES: Array[Color] = [Color("ff9a45"), Color("ffcf5c"), Color("ff6a3a")]
const BADGE := Vector2(94, 98)
const NAME_SIZES: Array[int] = [22, 20, 18, 16, 14]
const SHORT := Color("ff9a86")
const NEXT := Color("ffd977")

var button: Opt.Action
var step := 0
var _pool := ""
var _picture: Texture2D
var _badge := Control.new()
var _title := UiTheme.label("", 18, Color("c9b48d"))
var _name := UiTheme.label("", 22, Opt.IVORY)
var _now := UiTheme.label("", 25, Opt.IVORY)
var _next := UiTheme.label("", 29, NEXT)
var _arrow := Control.new()
var _stat := UiTheme.label("", 18, Color("c1d8f5"))
var _price := HBoxContainer.new()
var _scales := UiTheme.label("", 23, Color.WHITE)
var _coins := UiTheme.label("", 23, Color.WHITE)
var _beat := 1.0


func _init(pool: String, press: Callable) -> void:
	_pool = pool
	var margin := StyleBoxEmpty.new()
	margin.content_margin_left = 12
	margin.content_margin_right = 14
	margin.content_margin_top = 9
	margin.content_margin_bottom = 9
	add_theme_stylebox_override("panel", margin)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	add_child(line)
	_badge.custom_minimum_size = BADGE
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.draw.connect(_draw_badge)
	line.add_child(_badge)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 1)
	line.add_child(info)
	for label: Label in [_name, _title]:
		label.clip_text = true
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(label)
	info.move_child(_title, 0)
	var effect := HBoxContainer.new()
	effect.add_theme_constant_override("separation", 7)
	info.add_child(effect)
	_arrow.custom_minimum_size = Vector2(20, 20)
	_arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.draw.connect(func() -> void:
		_arrow.draw_colored_polygon(PackedVector2Array([Vector2(1, 7), Vector2(9, 7), Vector2(9, 1), Vector2(19, 10), Vector2(9, 19), Vector2(9, 13), Vector2(1, 13)]), NEXT))
	for part: Control in [_stat, _now, _arrow, _next]:
		effect.add_child(part)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 5)
	line.add_child(side)
	button = Opt.command("", 66, true)
	button.custom_minimum_size.x = 206
	button.pressed.connect(press)
	side.add_child(button)
	_price.alignment = BoxContainer.ALIGNMENT_CENTER
	_price.add_theme_constant_override("separation", 4)
	side.add_child(_price)
	for pair: Array in [["scale", _scales], ["coin", _coins]]:
		if pair[0] == "coin":
			var gap := Control.new()
			gap.custom_minimum_size.x = 6
			_price.add_child(gap)
		_price.add_child(SideSkin.icon(str(pair[0]), 28))
		_price.add_child(pair[1])


## 비늘이 떠나는 자리 (화면 좌표)
func purse_spot() -> Vector2:
	return (_price.get_child(0) as Control).get_global_rect().get_center()


func tell(id: String, busy: bool) -> void:
	step = Aura.step(_pool, id)
	var why := Aura.check(_pool, id)
	var top := why == Aura.ERR_MAX
	_picture = Artwork.avatar(id) if _pool == "character" else HeroLook.held_texture(HeroLook.held_meta(id))
	_title.text = T.t(NAMES[_pool])
	_name.text = Gacha.item_name(_pool, id)
	_stat.text = T.t("aura.stat")
	_now.text = "+%d%%" % Aura.percent(step)
	_next.text = "+%d%%" % Aura.percent(step + 1)
	_arrow.visible = not top
	_next.visible = not top
	_now.add_theme_color_override("font_color", NEXT if top else Opt.IVORY)
	_price.modulate.a = 0.0 if top else 1.0
	var need := Aura.scales(_pool, id)
	var coins := Aura.coins(_pool, id)
	_scales.text = str(need)
	_coins.text = ShopPage.grouped(coins)
	_scales.add_theme_color_override("font_color", SHORT if Profile.currency("scales") < need else Color.WHITE)
	_coins.add_theme_color_override("font_color", SHORT if Profile.currency("coins") < coins else Color.WHITE)
	button.text = T.t("aura.locked" if why == Aura.ERR_LOCKED else "aura.max") if top or why == Aura.ERR_LOCKED else T.t("aura.raise", [step + 1])
	button.disabled = busy or top or why == Aura.ERR_LOCKED
	button.accessibility_name = "%s %s, %s %s, %s" % [_title.text, _name.text, _stat.text, _now.text, button.text]
	button.queue_redraw()
	BattlePage.fit_font(_name, NAME_SIZES, Vector2(_name.size.x, 0.0))
	queue_redraw()
	_badge.queue_redraw()


## 한 단계 올랐다: 숫자가 튀고 얼굴 둘레의 불빛이 커진다
func beat() -> void:
	_beat = 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _beat < 1.0:
		_beat = minf(1.0, _beat + delta / 0.7)
		_now.pivot_offset = _now.size * 0.5
		_now.scale = Vector2.ONE * (1.0 + 0.55 * pow(1.0 - _beat, 2.0))
		queue_redraw()
	if step > 0 or _beat < 1.0:
		_badge.queue_redraw()


func _draw() -> void:
	SideSkin.Trim.panel(self, "navy")
	if _beat < 1.0:
		SideSkin.Trim._halo(self, size.x * 0.42, size.y * 0.5, size.x * 1.1, size.y * 2.0, Color(NEXT, 0.55 * pow(1.0 - _beat, 2.0)))


func _draw_badge() -> void:
	var tone := TONES[clampi(step, 1, TONES.size()) - 1] if step > 0 else Color("7f93bd")
	var at := Vector2(BADGE.x * 0.5, 43.0)
	var now := Time.get_ticks_msec() * 0.001
	var breath := 1.0 + (0.05 * sin(now * 2.7) + 0.03 * sin(now * 7.1)) * signf(step)
	if step > 0:
		var wide := (118.0 + 14.0 * step) * breath * (1.0 + 0.5 * pow(1.0 - _beat, 2.0))
		_badge.draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false, Color(tone, 0.75))
	for ring: Array in [[41.0, Color(0.0, 0.0, 0.04, 0.6)], [39.0, Color("5c3512")], [37.0, tone.lerp(Color("e8b45c"), 0.55)], [34.0, Color("0b1430")]]:
		_badge.draw_circle(at, ring[0], ring[1], true, -1.0, true)
	if step > 0:
		_badge.draw_texture_rect(GLOW, Rect2(at - Vector2(34, 22), Vector2(68, 62)), false, Color(tone, 0.5))
	if _picture != null:
		if _pool == "character":
			disc(_badge, _picture, at, 33.0)
		else:
			var full := _picture.get_size()
			var k := 78.0 / full.length()
			_badge.draw_set_transform(at, PI * 0.25, Vector2.ONE * k)
			_badge.draw_texture(_picture, -full * 0.5)
			_badge.draw_set_transform(Vector2.ZERO)
	for i: int in Aura.max_step():
		var seat := Vector2(at.x + (i - (Aura.max_step() - 1) * 0.5) * 23.0, 86.0)
		var on := i < step
		if on:
			_badge.draw_texture_rect(GLOW, Rect2(seat - Vector2.ONE * 17.0, Vector2.ONE * 34.0), false, Color(TONES[mini(i, 2)], 0.9))
		for gem: Array in [[8.5, Color("2a1608")], [7.0, Color("e8b45c") if on else Color("62708f")], [5.0, TONES[mini(i, 2)].lightened(0.35) if on else Color("0b1430")]]:
			var r: float = gem[0]
			_badge.draw_colored_polygon(PackedVector2Array([seat + Vector2(0, -r), seat + Vector2(r, 0), seat + Vector2(0, r), seat + Vector2(-r, 0)]), gem[1])


## 둥글게 오려 그린 얼굴 (잘라 쓰는 그림이면 그 자리만). 창의 「지금」 메달도 같이 쓴다
static func disc(c: Control, picture: Texture2D, at: Vector2, radius: float, tint := Color.WHITE) -> void:
	var ring := PackedVector2Array()
	var uv := PackedVector2Array()
	var atlas := picture as AtlasTexture
	var region := atlas.region if atlas != null else Rect2(Vector2.ZERO, picture.get_size())
	var sheet: Texture2D = atlas.atlas if atlas != null else picture
	for i: int in 48:
		var way := Vector2.from_angle(TAU * i / 48.0)
		ring.append(at + way * radius)
		uv.append((region.position + region.size * (Vector2(0.5, 0.5) + way * 0.5)) / sheet.get_size())
	c.draw_colored_polygon(ring, tint, uv, sheet)
