## 가진 용의 발톱 · 비늘을 보여 주는 작은 판: 그것을 쓰고 얻는 창(신의 축복 · 잿불룡)에만 둔다. 다른 화면에서는 상단의 보물 상자(lobby_pouch)에 있다. 새 재화가 생겨도 여기에는 더하지 않는다. 숫자가 바뀌면 그 칸이 빛난다.
## 잿불룡이 아직 잠겨 있고 하나도 없으면 숨는다. 누르면 어디서 얻는지(잿불룡 창)로 간다
class_name DragonPurse
extends Button

const StoryShortcut := preload("res://game/app/pages/story_shortcut.gd")

const ART: Dictionary[String, Texture2D] = { "claws": preload("res://art/ui/icons/claw.png"), "scales": preload("res://art/ui/icons/scale.png") }
const GLOW := preload("res://art/gacha/spark_dot.png")
const NAMES := { "claws": "item.claw", "scales": "item.scale" }
const EDGE := Color("dcbc82")
const EMBER := Color("ff9a45")
const SHINE_SEC := 0.9
const PX := 23
const SIDE := 36.0

var _had: Dictionary[String, int] = {}
var _shine: Dictionary[String, float] = {}


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_measure()


func _ready() -> void:
	Profile.currency_changed.connect(func(_key: String, _amount: int) -> void: refresh())
	Profile.server_state_applied.connect(refresh)
	set_process(false)
	refresh()


func refresh() -> void:
	var said: Array[String] = []
	for key: String in ART:
		var amount := Profile.currency(key)
		if _had.has(key) and amount > _had[key] and is_visible_in_tree():
			_shine[key] = 1.0
			set_process(true)
		_had[key] = amount
		said.append("%s %d" % [T.t(NAMES[key]), amount])
	accessibility_name = ", ".join(said)
	tooltip_text = accessibility_name
	visible = known()
	_measure()
	queue_redraw()


## 이 재화를 아는 플레이어인가: 잿불룡이 열렸거나 하나라도 가졌다
static func known() -> bool:
	return StoryShortcut.boss_unlocked() or ART.keys().any(func(key: String) -> bool: return Profile.currency(key) > 0)


func _measure() -> void:
	custom_minimum_size = Vector2(2.0 * _cell() + 16.0, 46)


## 아이콘 + 숫자 한 칸의 폭 (두 칸이 같아 숫자가 바뀌어도 자리가 움직이지 않는다)
func _cell() -> float:
	var digits := 2
	for key: String in _had:
		digits = maxi(digits, str(_had[key]).length())
	return SIDE + 8.0 + get_theme_font("font").get_string_size("8".repeat(digits), HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x


func _process(delta: float) -> void:
	var busy := false
	for key: String in _shine:
		_shine[key] = maxf(0.0, _shine[key] - delta / SHINE_SEC)
		busy = busy or _shine[key] > 0.0
	queue_redraw()
	if not busy:
		set_process(false)


func _draw() -> void:
	draw_style_box(UiTheme.box(Color("2b3d68") if is_pressed() else Color("182342e8"), EDGE, 1, 0, 14), Rect2(Vector2.ZERO, size))
	var i := 0
	for key: String in ART:
		var spot := Vector2(8.0 + i * _cell() + SIDE * 0.5, size.y * 0.5)
		var glow := _shine.get(key, 0.0) as float
		if glow > 0.0:
			draw_texture_rect(GLOW, Rect2(spot - Vector2.ONE * SIDE * 1.3, Vector2.ONE * SIDE * 2.6), false, Color(EMBER, glow))
		var grown := SIDE * (1.0 + 0.3 * sin(glow * PI))
		draw_texture_rect(ART[key], Rect2(spot - Vector2.ONE * grown * 0.5, Vector2.ONE * grown), false)
		_number(str(_had.get(key, 0)), Vector2(spot.x + SIDE * 0.5 + 4.0, spot.y), glow)
		i += 1


func _number(words: String, at: Vector2, glow: float) -> void:
	var font := get_theme_font("font")
	var base := Vector2(at.x, roundf(at.y + (font.get_ascent(PX) - font.get_descent(PX)) * 0.5))
	draw_string_outline(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, 5, Color("0a1024"))
	draw_string(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, Color.WHITE.lerp(Color("ffd977"), glow))
