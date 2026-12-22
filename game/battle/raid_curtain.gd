## 용 등장 장면의 화면 띠: 위아래 검은 띠 · 보스 이름 · 건너뛰기 안내. 화면 어디든 누르면 건너뛴다 (RaidCinema 가 듣는다).
## 띠 밑에는 장면의 화면 효과(fx: 비행 실루엣 · 돌 조각 · 한 컷 정지)가 깔린다.
class_name RaidCurtain
extends CanvasLayer

signal skip_requested

const BAR := 0.082
const FLARE := preload("res://art/gacha/spark_dot.png")
const GLINT := preload("res://art/gacha/spark_star.png")
const GOLD := Color("ffe39a")
const INK := Color("100b17")
const NAME_SIZE := 76

var bars := 0.0
var curtain_fade := 0.0
var title := 0.0
## 이름이 찍히듯 나올 때의 배율 (1 = 제 크기)
var punch := 1.0
var hint := false
var clock := 0.0
var fx := RaidEntryFx.new()
var _root := Control.new()
var _name: Label
var _place: Label
var _skip: Label
var _seen := 0.0
var _reveal_at := 0.0
var _opacity := 0.0
var _name_width := 0.0
var _place_width := 0.0


func _init() -> void:
	layer = 6
	_root.theme = Theme.new()
	_root.theme.default_font = UiTheme.font_for(TranslationServer.get_locale())
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_input)
	_root.draw.connect(_paint)
	add_child(_root)
	fx.show_behind_parent = true
	_root.add_child(fx)
	_place = _line(T.t("boss.map"), 28, GOLD)
	_name = _line(T.t("boss.name"), NAME_SIZE, Color("fff2bc"))
	_name.add_theme_color_override("font_shadow_color", Color("ad4924"))
	_name.add_theme_constant_override("shadow_offset_x", 0)
	_name.add_theme_constant_override("shadow_offset_y", 4)
	_name.add_theme_constant_override("shadow_outline_size", 3)
	_skip = _line(T.t("boss.intro.skip"), 22, Color("d5c7be"))
	_root.resized.connect(_layout)


func _line(text: String, px: int, tint: Color) -> Label:
	var label := UiTheme.label(text, px, tint)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", maxi(4, int(px / 8.0)))
	label.clip_text = true
	label.modulate.a = 0.0
	_root.add_child(label)
	return label


func _on_input(event: InputEvent) -> void:
	var pressed := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	pressed = pressed or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if pressed:
		skip_requested.emit()


func _layout() -> void:
	var size := _root.size
	if size.x < 1:
		return
	var px := NAME_SIZE
	var font := _name.get_theme_font("font")
	while px > 24 and font.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_CENTER, -1, px).x > size.x * 0.56:
		px -= 2
	_name.add_theme_font_size_override("font_size", px)
	_name_width = HudKit.text_width(_name)
	_place_width = HudKit.text_width(_place)
	_name.size = Vector2(size.x, 112)
	_name.pivot_offset = _name.size * 0.5
	_place.size = Vector2(size.x, 50)
	_skip.size = Vector2(size.x, 40)


func refresh() -> void:
	var size := _root.size
	if _name_width <= 0.0:
		_layout()
	if _seen == 0.0 and title > 0.0:
		_reveal_at = clock
	_seen = maxf(_seen, title)
	_opacity = _seen * smoothstep(0.60, 1.0, bars)
	var top := size.y * 0.683 + 23.0 * (1.0 - smoothstep(960.0, 1230.0, size.y))
	_place.position = Vector2(0, top + (1.0 - _seen) * 13.0)
	_name.position = Vector2(0, top + 34.0 + (1.0 - _seen) * 21.0)
	_place.modulate.a = _opacity
	_name.modulate.a = _opacity
	_name.scale = Vector2.ONE * punch
	_skip.position = Vector2(0, size.y * (1.0 - BAR * 0.56) - 20.0)
	_skip.modulate.a = smoothstep(0.8, 1.0, bars) if hint else 0.0
	_root.queue_redraw()


func _paint() -> void:
	var size := _root.size
	var tall := size.y * BAR * smoothstep(0.0, 1.0, bars)
	if _opacity > 0.0:
		_insignia(size, size.y - tall)
	_root.draw_rect(Rect2(0, 0, size.x, tall), INK)
	_root.draw_rect(Rect2(0, size.y - tall, size.x, tall), INK)
	if curtain_fade > 0.0:
		_root.draw_rect(Rect2(Vector2.ZERO, size), Color(INK, curtain_fade))


## 용의 양 날개와 가슴의 역린을 제목 양옆과 밑의 금속 문장으로 반복한다.
func _insignia(size: Vector2, bottom: float) -> void:
	var middle := Vector2(size.x * 0.5, _name.position.y + _name.size.y * 0.5)
	var place := Vector2(middle.x, _place.position.y + _place.size.y * 0.5)
	var ruby := middle + Vector2(0, 60)
	var fade := Color(INK, 0)
	var dark := Color(INK, 0.92 * _opacity)
	var shade := Color(INK, 0.62 * _opacity)
	_band(size.x, place.y - 74, place.y, fade, shade)
	_band(size.x, place.y, middle.y, shade, dark)
	_band(size.x, middle.y, bottom, dark, shade)
	var bright := Color(GOLD, _opacity)
	var copper := Color("c37449", _opacity)
	var reach := minf(142, size.x * 0.45 - _name_width * 0.5 - 18)
	var sweep := smoothstep(0.23, 0.91, clock - _reveal_at)
	for side: float in [-1.0, 1.0]:
		var dir := Vector2(side, 0)
		var point := place + dir * (_place_width * 0.5 + 17)
		_jewel(point, Vector2(6, 4), bright)
		_root.draw_line(point + dir * 8, point + dir * (8 + 56 * _seen), copper, 1.5, true)
		var base := middle + dir * (_name_width * 0.5 + 17)
		_wing(base, side * reach * _seen, bright, copper)
		var at := ruby + dir * 19
		var end := ruby + dir * (19 + size.x * 0.32 * _seen)
		_root.draw_line(at, end, copper, 2.0, true)
		_root.draw_line(at, at.lerp(end, 0.6), bright, 1.0, true)
		_jewel(end + dir * 7, Vector2(5, 3), bright)
		if sweep > 0.0 and sweep < 1.0:
			var spot := at.lerp(end, sweep)
			var heat := sin(sweep * PI) * _opacity
			_root.draw_texture_rect(FLARE, Rect2(spot - Vector2(76, 15), Vector2(152, 30)), false, Color(1,0.6,0.18,heat))
			_root.draw_texture_rect(GLINT, Rect2(spot - Vector2(20, 16), Vector2(40, 32)), false, Color(1,1,0.9,heat))
	_root.draw_texture_rect(FLARE, Rect2(ruby - Vector2(128, 32), Vector2(256, 64)), false, Color(1,0.22,0.04,0.78 * _opacity))
	_jewel(ruby, Vector2(16, 14), bright)
	_jewel(ruby, Vector2(12, 11), Color("6f1523", _opacity))
	_jewel(ruby, Vector2(9, 8), Color("ff5935", _opacity))
	_jewel(ruby + Vector2.UP, Vector2(6, 4), Color("ffb23a", _opacity))
	var span := Vector2(60, 45) * (0.83 + 0.17 * sin(clock * 8))
	_root.draw_texture_rect(GLINT, Rect2(ruby - span * 0.5, span), false, Color(1,0.96,0.78,_opacity))


func _band(width: float, top: float, bottom: float, a: Color, b: Color) -> void:
	_root.draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(width, top),
			Vector2(width, bottom), Vector2(0, bottom)]), PackedColorArray([a,a,b,b]))


func _jewel(p: Vector2, radius: Vector2, tint: Color) -> void:
	var x := Vector2(radius.x, 0)
	var y := Vector2(0, radius.y)
	_root.draw_colored_polygon(PackedVector2Array([p - y, p + x, p + y, p - x]), tint)


func _wing(base: Vector2, width: float, bright: Color, copper: Color) -> void:
	if absf(width) < 2.0:
		return
	var tip := base + Vector2(width, -36)
	var bend := base + Vector2(width * 0.56, -31)
	var root := base + Vector2(0, 9)
	var ridge := base + Vector2(width * 0.62, -22)
	var gold := Color("ffbd54", _opacity)
	var red := Color("b12d2e", _opacity)
	var wine := Color("4b1125", _opacity)
	_root.draw_polygon(PackedVector2Array([root, bend, tip, ridge]), PackedColorArray([gold,bright,copper,copper]))
	_root.draw_polyline(PackedVector2Array([root, bend, tip]), bright, 2.0, true)
	for i: int in 3:
		var a := root + Vector2(0, 5 + 9 * i)
		var b := a + Vector2(width * (0.56 - i * 0.1), -28 + i * 10)
		var c := a + Vector2(width * (0.86 - i * 0.18), -36 + i * 13)
		var d := a + Vector2(width * (0.58 - i * 0.14), -13 + i * 7)
		_root.draw_polygon(PackedVector2Array([a,b,c,d]), PackedColorArray([red,gold,copper,wine]))
		_root.draw_polyline(PackedVector2Array([a,b,c]), copper, 1.5, true)
