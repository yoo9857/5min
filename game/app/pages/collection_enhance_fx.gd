## 용사 초상화나 무기 전시대 안에서만 재생하는 강화 결과: 그림에 칠한 물감 띠.
extends Control

const Glyph := preload("res://game/app/pages/collection_glyph.gd")
const Album := preload("res://game/app/pages/collection_album.gd")
const BAND := preload("res://art/collection/album/dye_band.png")
const BAND_SHORT := preload("res://art/collection/album/dye_band_red.png")
const STAR := preload("res://art/gacha/spark_star.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const GOLD := Color("ffdc79")
const TOP := Rect2(0, 0, 1, 0)
const HOLD := 1.85

## 그림 맨 아래에서 띄우는 높이 · 띠의 양옆 · 글의 양옆 (좁은 그림에서는 줄인다)
const FOOT := 34.0
const SIDE := 26.0
const SIDE_NARROW := 8.0
const TEXT := 58.0
const TEXT_NARROW := 40.0
const NARROW := 330.0

var _panel: Control
var _title: Label
var _gains: HBoxContainer
var _values: Array[Label] = []
var _extra: Label
var _success := false
var _clock := 0.0
var _motion: Tween


func _seat() -> void:
	var side := SIDE_NARROW if size.x < NARROW else SIDE
	var text := TEXT_NARROW if size.x < NARROW else TEXT
	_panel.offset_left = side
	_panel.offset_right = -side
	for label: Label in [_title, _extra]:
		label.offset_left = text
		label.offset_right = -text


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_panel = Control.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(self, _panel, SIDE, -FOOT - 100, -SIDE, -FOOT, Rect2(0, 1, 1, 0))
	_title = _line(29, GOLD, 9, 51)
	_gains = HBoxContainer.new()
	_gains.alignment = BoxContainer.ALIGNMENT_CENTER
	_gains.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gains.add_theme_constant_override("separation", 5)
	ShopSkin.place(_panel, _gains, 4, 44, -4, 82, TOP)
	for stat: String in ["max_hp", "damage"]:
		if not _values.is_empty():
			var spacing := Control.new()
			spacing.mouse_filter = Control.MOUSE_FILTER_IGNORE
			spacing.custom_minimum_size.x = 6
			_gains.add_child(spacing)
		var icon := Glyph.new()
		icon.key = stat
		icon.custom_minimum_size = Vector2(26, 26)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_gains.add_child(icon)
		var amount := UiTheme.label("", 21, ShopSkin.IVORY)
		amount.add_theme_constant_override("outline_size", 2)
		_gains.add_child(amount)
		_values.append(amount)
	_extra = _line(21, ShopSkin.MINT, 75, 107)
	resized.connect(_seat)
	hide()


func _line(px: int, tone: Color, top: float, bottom: float) -> Label:
	var label := ShopSkin.text("", px, tone, HORIZONTAL_ALIGNMENT_CENTER)
	label.add_theme_constant_override("outline_size", 0)
	ShopSkin.place(_panel, label, TEXT, top, -TEXT, bottom, TOP)
	return label


## 무기 강화는 공격력만 오른다. 체력 아이콘·수치와 간격을 함께 숨긴다.
func success(level: int, health: String, attack: String, skill: String) -> void:
	_success = true
	for i: int in 3:
		(_gains.get_child(i) as Control).visible = not health.is_empty()
	_title.text = T.t("enhance.done", [level])
	_title.add_theme_color_override("font_color", GOLD)
	_values[0].text = T.t("collection.health") + " " + health
	_values[1].text = T.t("tower.stat.damage") + " " + attack
	_extra.text = T.t("collection.unlocked", [skill]) if skill != "" else ""
	_play()


func shortage(message: String) -> void:
	_success = false
	_title.text = message
	_title.add_theme_color_override("font_color", Color("ffdcba"))
	_extra.text = ""
	_play()


func _play() -> void:
	stop()
	_gains.visible = _success
	var px_gain := 21
	while _success and px_gain > 15:
		for value: Label in _values:
			value.add_theme_font_size_override("font_size", px_gain)
		if _gains.get_combined_minimum_size().x <= _panel.size.x - _title.offset_left * 2.0 + 4.0:
			break
		px_gain -= 1
	_extra.visible = not _extra.text.is_empty()
	_panel.offset_top = _panel.offset_bottom - (121 if _extra.visible else 96 if _success else 60)
	var font := _title.get_theme_font("font")
	for label: Label in [_title, _extra]:
		var px := 21 if label == _extra else 29 if _success else 24
		px = FitText.size(font, label.text, px, 15, label.size.x - 2)
		label.add_theme_font_size_override("font_size", px)
	show()
	_tick(0)
	_motion = create_tween()
	_motion.tween_method(_tick, 0.0, HOLD, HOLD)
	_motion.tween_callback(hide)


func stop() -> void:
	if _motion != null:
		_motion.kill()
		_motion = null
	hide()
	position.y = 0


func _tick(t: float) -> void:
	_clock = t
	var entry := 1.0 - pow(1.0 - minf(1.0, t / 0.24), 3.0)
	position.y = roundf(18.0 * (1.0 - entry) - 9.0 * smoothstep(HOLD - 0.24, HOLD, t))
	modulate.a = minf(t / 0.1, 1.0 - smoothstep(HOLD - 0.28, HOLD, t))
	queue_redraw()


func _draw() -> void:
	var r := _panel.get_rect()
	if _success:
		_sparks(r)
	var tex := BAND if _success else BAND_SHORT
	Album.piece(self, tex, r, Vector2(76, 68), r.size.y / tex.get_height())
	if not _success:
		return
	var shine := sin(PI * clampf((_clock - 0.1) / 0.74, 0, 1))
	var x := lerpf(r.position.x + 25, r.end.x - 25, clampf((_clock - 0.1) / 0.74, 0, 1))
	var p := Vector2(x, r.position.y + 6.0)
	_light(GLOW, p, Vector2(117, 18), Color(GOLD, shine))
	_light(STAR, p, Vector2.ONE * 61, Color(Color.WHITE, shine))
	for sign_x: float in [-1.0, 1.0]:
		var jewel := Vector2(r.get_center().x + sign_x * (_title_half() + 26.0), r.position.y + 29)
		_light(GLOW, jewel, Vector2(52, 36), Color(GOLD, 0.42))
		_light(STAR, jewel, Vector2.ONE * (32 + 8 * shine), GOLD)
		_light(STAR, jewel + Vector2(sign_x * 13.0, 7), Vector2.ONE * 17, Color.WHITE)


func _title_half() -> float:
	return _title.get_theme_font("font").get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _title.get_theme_font_size("font_size")).x * 0.5


func _sparks(r: Rect2) -> void:
	var flash := 1.0 - smoothstep(0.06, 0.75, _clock)
	_light(GLOW, r.get_center(), Vector2(520, 380), Color(Color("ffbd4e"), flash * 0.8))
	for i: int in 22:
		var t := (_clock - (i % 6) * 0.06) / (0.79 + (i % 5) * 0.11)
		if t < 0.0 or t >= 1.0:
			continue
		var side := 1.0 if i % 2 == 0 else -1.0
		var x := r.get_center().x + side * (69 + ((i * 43) % 80) + sin(t * PI) * 12)
		var y := r.position.y + (i * 37) % 104 - (1.0 - pow(1.0 - t, 2)) * (125 + (i * 67) % 163)
		var p := Vector2(x, y)
		var a := sin(t * PI)
		var d := 48.0 if i % 3 == 0 else 19.0
		_light(GLOW, p, Vector2.ONE * d * 1.8, Color(GOLD, a * 0.72))
		_light(STAR, p, Vector2.ONE * d * a, Color(Color("fffbd7"), a))


func _light(texture: Texture2D, p: Vector2, extent: Vector2, tone: Color) -> void:
	draw_texture_rect(texture, Rect2(p - extent * 0.5, extent), false, tone)
