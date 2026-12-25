## 설치 칸 하나. 그림만 움직이며 조작 영역은 항상 제자리다.
extends Button

const COPY := preload("res://game/ui/hud/build_copy.gd")
const FRAME := preload("res://game/ui/hud/build_frame.gdshader")
const ICON := preload("res://game/ui/hud/build_icon.gdshader")
const TRIM := preload("res://art/ui/build_trim.png")
const FRAMES := preload("res://game/ui/hud/build_frames.gd")
const HEIGHT := float(FRAMES.HEIGHT)
const TITLE_SIZE := 21
const PRICE_SIZE := 25
const PRICE_LOW := Color("ff837a")
const PRICE_OK := Color("ffe287")
const TEXT := Color("fff4da")
const MEDAL_PX := 27.0
## 다음 적에게 잘 통하는가의 화살표: 배수가 이보다 벌어질 때만
const EDGE_STEP := 0.12
const EDGE_GOOD := Color("7dff8e")
const EDGE_BAD := Color("ff7c70")
## 원화에서 투명한 윗부분을 제외한 높이. 타워의 발은 명판에 맞춘다.
const TOP := { "arrow": 12, "cannon": 109, "laser": 4, "ice": 35, "heal": 88 }

var title: Label
var price: Label
var _face: Control
var _plate: TextureRect
var _rim: ShaderMaterial
var _art: Control
var _caption := ""
var _coin: TextureRect
var _medal: ElementMedal
var _arrow: Control
var _edge := 1.0
var _selected := false
var _lit := false
var _rise: Tween
var _flash: Tween
var _press: Tween
var _reveal: Tween
var _banner := false
var _affordable := false
var _initialized := false
static var _small_art: ShaderMaterial


func _init() -> void:
	custom_minimum_size = Vector2(0.0, HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_NONE
	set_meta(ClickFx.KEEP_SCALE, true)
	var clear := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, clear)
	button_down.connect(_press_down)
	button_up.connect(_release)
	_face = Control.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face)
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate = _picture(UiTheme.battle_texture("niche"), false)
	_plate.stretch_mode = TextureRect.STRETCH_SCALE
	_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rim = ShaderMaterial.new()
	_rim.shader = FRAME
	_rim.set_shader_parameter("trim", TRIM)
	_plate.material = _rim
	resized.connect(_layout)
	ready.connect(_layout)


func tower(def: Dictionary) -> void:
	var id := str(def["id"])
	_caption = COPY.title(def)
	FRAMES.select_frame(_rim, id if id in FRAMES.COLORS else "guardian")
	var path := HudKit.TOWER_ICON % id
	if ResourceLoader.exists(path):
		var raw := load(path) as Texture2D
		var crop := AtlasTexture.new()
		crop.atlas = raw
		var y := roundf(float(TOP.get(id, 0)) * raw.get_height() / 448.0)
		crop.region = Rect2(0.0, y, raw.get_width(), raw.get_height() - y)
		crop.filter_clip = true
		_art = _picture(crop)
	elif def.has("parts"):
		var assembly := TowerAssembly.new()
		var parts: Dictionary = def["parts"]
		assembly.ready.connect(_prepare_assembly.bind(assembly, parts))
		_face.add_child(assembly)
		_art = assembly
	title = _label(_caption, TITLE_SIZE)
	price = _label(str(int(def["cost"])), PRICE_SIZE)
	_coin = _picture(preload("res://art/ui/icons/coin.png"))
	_medal = ElementMedal.new(str(def.get("element", "")), MEDAL_PX)
	_face.add_child(_medal)
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.size = Vector2(22.0, 20.0)
	_arrow.draw.connect(_draw_arrow)
	_face.add_child(_arrow)


## 다음 적에게 잘 통하면 초록 위 화살표, 안 통하면 빨강 아래 화살표 (HudBuildBar.versus)
func versus(edge: float) -> void:
	if _arrow != null and not is_equal_approx(edge, _edge):
		_edge = edge
		_arrow.queue_redraw()


func has_arrow() -> bool:
	return absf(_edge - 1.0) >= EDGE_STEP


func _draw_arrow() -> void:
	if has_arrow():
		draw_edge(_arrow, _arrow.size * 0.5, _edge > 1.0)


## 초록 위 · 빨강 아래 화살표 (안내 그림 LessonScene 도 같은 것을 그린다)
static func draw_edge(canvas: CanvasItem, mid: Vector2, good: bool, zoom := 1.0) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -9), Vector2(10, 1), Vector2(4, 1), Vector2(4, 9), Vector2(-4, 9), Vector2(-4, 1), Vector2(-10, 1)]:
		points.append(mid + (p if good else -p) * zoom)
	var rim := points.duplicate()
	rim.append(points[0])
	canvas.draw_colored_polygon(points, EDGE_GOOD if good else EDGE_BAD)
	canvas.draw_polyline(rim, Color("1a1020"), 2.4 * zoom, true)


func _prepare_assembly(assembly: TowerAssembly, parts: Dictionary) -> void:
	assembly.show_parts(parts)
	for layer: TextureRect in assembly.find_children("*", "TextureRect", true, false):
		layer.material = _small_art


func empty_slot() -> void:
	disabled = true
	FRAMES.select_frame(_rim, "empty")
	_caption = COPY.empty()
	title = _label(_caption, TITLE_SIZE)
	title.add_theme_color_override("font_color", Color("aba6bc"))


func switcher(special: bool) -> void:
	if not _banner:
		_banner = true
		_plate.texture = UiTheme.battle_texture("gate")
		_rim.set_shader_parameter("banner", true)
		_art = _picture(preload("res://art/ui/icons/tower.png"))
		_face.show_behind_parent = true
		var pad := StyleBoxEmpty.new()
		pad.content_margin_top = 75.0
		pad.content_margin_bottom = 34.0
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(state, pad)
		for tone: String in ["font_color", "font_pressed_color", "font_hover_color"]:
			add_theme_color_override(tone, TEXT)
		add_theme_color_override("font_outline_color", Color("150d28"))
		add_theme_constant_override("outline_size", 4)
		add_theme_font_size_override("font_size", 21)
		clip_text = true
		draw.connect(_draw_exchange)
	text = COPY.swap(special)
	FRAMES.select_frame(_rim, "to_basic" if special else "to_special")
	_art.modulate = Color.WHITE if special else Color(1.16, 0.92, 1.24)


func _draw_exchange() -> void:
	var center := Vector2(roundf(size.x * 0.5), HEIGHT - 27.0)
	for direction: float in [1.0, -1.0]:
		var arrow := PackedVector2Array()
		for point: Vector2 in [Vector2(-16,-2), Vector2(-12,-6), Vector2(6,-6), Vector2(5,-11), Vector2(18,-2)]:
			arrow.append(center + point * direction)
		draw_polyline(arrow, Color("2d1d24"), 2.3, true)
		draw_colored_polygon(arrow, Color("ffe093"))
		draw_line(center + Vector2(-10,-5)*direction, center + Vector2(8,-5)*direction, Color("fff7cf"), 1.0, true)


func _picture(texture: Texture2D, small := true) -> TextureRect:
	var pic := TextureRect.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = texture
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if small:
		if _small_art == null:
			_small_art = ShaderMaterial.new()
			_small_art.shader = ICON
		pic.material = _small_art
	_face.add_child(pic)
	return pic


func _label(value: String, points: int) -> Label:
	var label := HudKit.label(value, points)
	label.add_theme_color_override("font_color", TEXT)
	label.add_theme_color_override("font_outline_color", Color("110c19"))
	label.add_theme_constant_override("outline_size", 4)
	label.clip_text = true
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_face.add_child(label)
	return label


func _layout() -> void:
	if size.x < 1.0:
		return
	_rim.set_shader_parameter("extent", size)
	_face.pivot_offset = size * Vector2(0.5, 0.70)
	if _art != null:
		var height := 73.0 if _banner else (118.0 if _art is TowerAssembly else 102.0)
		_art.position = Vector2(5.0, _art_y(_selected))
		_art.size = Vector2(maxf(1.0, size.x - 10.0), height + (TowerAssembly.BOTTOM_MARGIN if _art is TowerAssembly else 0.0))
		_art.pivot_offset = Vector2(_art.size.x * 0.5, height)
	if _banner:
		queue_redraw()
		return
	_fit_title()
	if _medal != null:
		_medal.position = Vector2(4.0, 5.0)
		_arrow.position = Vector2(size.x - _arrow.size.x - 5.0, 7.0)
	if price != null:
		var width := ceilf(HudKit.text_width(price)) + price.get_theme_constant("outline_size")
		var left := roundf((size.x - 25.0 - width) * 0.5)
		_coin.position = Vector2(left, 133.0)
		_coin.size = Vector2(22.0, 22.0)
		price.size = Vector2(width, 32.0)
		price.position = Vector2(left + 25.0, roundf(144.0 - price.size.y * 0.5))


func _art_y(selected: bool) -> float:
	var rest := -15.0 if _art is TowerAssembly else 1.0
	return rest - (5.0 if selected else 0.0)


func _fit_title() -> void:
	if title == null or size.x < 12.0:
		return
	var points := TITLE_SIZE
	title.add_theme_font_size_override("font_size", points)
	while points > HudKit.MIN_FONT and HudKit.text_width(title) > size.x - 14.0:
		points -= 1
		title.add_theme_font_size_override("font_size", points)
	title.size = Vector2(size.x - 10.0, 30.0)
	title.position = Vector2(5.0, roundf((115.0 if price != null else 122.0) - title.size.y * 0.5))


func refresh(short: bool, blocked: bool, chosen: bool) -> void:
	disabled = short or blocked
	var active := not disabled
	var selected := chosen and active
	if _initialized and selected == _selected and _lit == active and _affordable == (not short):
		return
	_initialized = true
	price.add_theme_color_override("font_color", PRICE_LOW if short else PRICE_OK)
	_coin.modulate = Color("bcb0aa") if short else Color.WHITE
	title.add_theme_color_override("font_color", Color("97ffd4") if selected else (TEXT if active else Color("dbd6cf")))
	if selected != _selected:
		_plate.texture = UiTheme.battle_texture("niche_lit" if selected else "niche")
		title.text = COPY.install() if selected else _caption
		_fit_title()
	if _art != null:
		_art.modulate = Color(1.13,1.10,1.04) if selected else (Color.WHITE if active else Color(0.79,0.80,0.88))
	_rim.set_shader_parameter("ready", 1.0 if active else 0.0)
	_rim.set_shader_parameter("picked", 1.0 if selected else 0.0)
	if _selected != selected:
		_raise(selected)
	if (selected and not _selected) or (not short and not _affordable and is_visible_in_tree()):
		glint()
	if disabled and _lit:
		_release()
	_selected = selected
	_lit = active
	_affordable = not short


func glint() -> void:
	if _flash != null:
		_flash.kill()
	_rim.set_shader_parameter("shine", 1.0)
	_flash = create_tween()
	_flash.tween_property(_rim, "shader_parameter/shine", 0.0, 0.38)


func _raise(picked: bool) -> void:
	if _art == null:
		return
	if _rise != null:
		_rise.kill()
	_rise = create_tween().set_parallel(true)
	_rise.set_trans(Tween.TRANS_BACK if picked else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_rise.tween_property(_art, "scale", Vector2.ONE * (1.09 if picked else 1.0), 0.20)
	_rise.tween_property(_art, "position:y", _art_y(picked), 0.18)


func _press_down() -> void:
	if _press != null:
		_press.kill()
	_press = create_tween().set_parallel(true)
	_press.tween_property(_face, "scale", Vector2.ONE * 0.955, 0.065)
	_press.tween_property(_face, "modulate", Color(0.84,0.84,0.91), 0.065)


func _release() -> void:
	if _press != null:
		_press.kill()
	_press = create_tween().set_parallel(true)
	_press.tween_property(_face, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_press.tween_property(_face, "modulate", Color.WHITE, 0.10)


func enter(delay: float) -> void:
	if _reveal != null:
		_reveal.kill()
	_face.position.y = 12.0
	modulate.a = 0.18
	_reveal = create_tween().set_parallel(true)
	_reveal.tween_property(_face, "position:y", 0.0, 0.23).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_reveal.tween_property(self, "modulate:a", 1.0, 0.15).set_delay(delay)
