## 가진 용의 발톱 · 비늘을 늘 보여 주는 작은 판 (용사 · 무기 탭, 오로라 · 잿불룡 창). 숫자가 바뀌면 그 칸이 빛난다.
## 잿불룡이 아직 잠겨 있고 하나도 없으면 숨는다. 누르면 어디서 얻는지(잿불룡 창)로 간다
class_name DragonPurse
extends Button

const StoryShortcut := preload("res://game/app/pages/story_shortcut.gd")

enum Look { TALL, FLAT, BOOK }

const ART: Dictionary[String, Texture2D] = { "claws": preload("res://art/ui/icons/claw.png"), "scales": preload("res://art/ui/icons/scale.png") }
const GLOW := preload("res://art/gacha/spark_dot.png")
const NAMES := { "claws": "item.claw", "scales": "item.scale" }
const EDGE := Color("dcbc82")
const EMBER := Color("ff9a45")
const INK := Color("4a2a12")
const SHINE_SEC := 0.9

var look := Look.FLAT:
	set(value):
		look = value
		_measure()
var _had: Dictionary[String, int] = {}
var _shine: Dictionary[String, float] = {}


func _init(p_look := Look.FLAT) -> void:
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	look = p_look


func _ready() -> void:
	Profile.currency_changed.connect(func(_key: String, _amount: int) -> void: refresh())
	Profile.server_state_applied.connect(refresh)
	set_process(false)
	refresh()


func refresh() -> void:
	var total := 0
	var said: Array[String] = []
	for key: String in ART:
		var amount := Profile.currency(key)
		total += amount
		if _had.has(key) and amount > _had[key] and is_visible_in_tree():
			_shine[key] = 1.0
			set_process(true)
		_had[key] = amount
		said.append("%s %d" % [T.t(NAMES[key]), amount])
	accessibility_name = ", ".join(said)
	tooltip_text = accessibility_name
	visible = total > 0 or StoryShortcut.boss_unlocked()
	_measure()
	queue_redraw()


func _measure() -> void:
	match look:
		Look.TALL:
			custom_minimum_size = Vector2(74, 70)
		Look.FLAT:
			custom_minimum_size = Vector2(2.0 * _cell() + 16.0, 46)
		Look.BOOK:
			custom_minimum_size = Vector2(2.0 * _cell() + 4.0, 38)


func _px() -> int:
	return 23 if look == Look.FLAT else 21


## 아이콘 + 숫자 한 칸의 폭 (두 칸이 같아 숫자가 바뀌어도 자리가 움직이지 않는다)
func _cell() -> float:
	var digits := 2
	for key: String in _had:
		digits = maxi(digits, str(_had[key]).length())
	return 36.0 + 8.0 + get_theme_font("font").get_string_size("8".repeat(digits), HORIZONTAL_ALIGNMENT_LEFT, -1, _px()).x


func _process(delta: float) -> void:
	var busy := false
	for key: String in _shine:
		_shine[key] = maxf(0.0, _shine[key] - delta / SHINE_SEC)
		busy = busy or _shine[key] > 0.0
	queue_redraw()
	if not busy:
		set_process(false)


func _draw() -> void:
	if look != Look.BOOK:
		var held := is_pressed()
		draw_style_box(UiTheme.box(Color("2b3d68") if held else Color("182342e8"), EDGE, 1, 0, 16 if look == Look.TALL else 14), Rect2(Vector2.ZERO, size))
	var i := 0
	for key: String in ART:
		var at := Vector2(6, 3 + i * 32.0) if look == Look.TALL else Vector2((8.0 if look == Look.FLAT else 0.0) + i * _cell(), 0)
		var high := 32.0 if look == Look.TALL else size.y
		var side := 28.0 if look == Look.TALL else 36.0
		var spot := at + Vector2(side * 0.5, high * 0.5)
		var glow := _shine.get(key, 0.0) as float
		if glow > 0.0:
			draw_texture_rect(GLOW, Rect2(spot - Vector2.ONE * side * 1.3, Vector2.ONE * side * 2.6), false, Color(EMBER, glow))
		var grown := side * (1.0 + 0.3 * sin(glow * PI))
		draw_texture_rect(ART[key], Rect2(spot - Vector2.ONE * grown * 0.5, Vector2.ONE * grown), false)
		_number(str(_had.get(key, 0)), Vector2(at.x + side + 4.0, high * 0.5 + at.y), glow)
		i += 1


func _number(words: String, at: Vector2, glow: float) -> void:
	var font := get_theme_font("font")
	var px := _px()
	if look == Look.TALL:
		while px > 12 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - at.x - 5.0:
			px -= 1
	var base := Vector2(at.x, roundf(at.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5))
	if look == Look.BOOK:
		draw_string(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)
		return
	draw_string_outline(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color("0a1024"))
	draw_string(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE.lerp(Color("ffd977"), glow))
