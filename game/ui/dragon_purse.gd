## 쓰고 얻는 재화를 보여 주는 금테 판: 신의 축복(비늘 · 코인)과 잿불룡(발톱 · 비늘)에만 둔다. 다른 화면에서는 상단의 보물 상자(lobby_pouch)에 있다. 새 재화가 생겨도 여기에는 더하지 않는다. 숫자가 바뀌면 그 칸이 빛난다.
## 잿불룡이 아직 잠겨 있고 하나도 없으면 숨는다. 누르면 어디서 얻는지(잿불룡 창)로 간다
class_name DragonPurse
extends Button

const StoryShortcut := preload("res://game/app/pages/story_shortcut.gd")

const ART: Dictionary[String, Texture2D] = { "claws": preload("res://art/ui/icons/claw.png"), "scales": preload("res://art/ui/icons/scale.png"), "coins": preload("res://art/ui/icons/coin.png") }
const GLOW := preload("res://art/gacha/spark_dot.png")
const NAMES := { "claws": "item.claw", "scales": "item.scale", "coins": "item.coin" }
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const EMBER := Color("ff9a45")
const SHINE_SEC := 0.9
const PX := 24
const SIDE := 38.0
const PAD := 15.0
const GAP := 14.0

var _keys: Array[String] = []
var _had: Dictionary[String, int] = {}
var _shine: Dictionary[String, float] = {}


func _init(keys: Array[String] = ["claws", "scales"]) -> void:
	_keys = keys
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
	for key: String in _keys:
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
	return StoryShortcut.boss_unlocked() or ["claws", "scales"].any(func(key: String) -> bool: return Profile.currency(key) > 0)


func _measure() -> void:
	var wide := PAD * 2.0 + GAP * (_keys.size() - 1)
	for key: String in _keys:
		wide += _cell(key)
	custom_minimum_size = Vector2(wide, 54)


func _words(key: String) -> String:
	var amount := _had.get(key, 0) as int
	return Lobby._short_number(amount) if key == "coins" else str(amount)


## 그림 + 숫자 한 칸의 폭. 두 자리까지는 숫자가 바뀌어도 자리가 움직이지 않는다
func _cell(key: String) -> float:
	return SIDE + 6.0 + get_theme_font("font").get_string_size("8".repeat(maxi(2, _words(key).length())), HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x


func _process(delta: float) -> void:
	var busy := false
	for key: String in _shine:
		_shine[key] = maxf(0.0, _shine[key] - delta / SHINE_SEC)
		busy = busy or _shine[key] > 0.0
	queue_redraw()
	if not busy:
		set_process(false)


func _draw() -> void:
	LobbyButton.gilt(self, Rect2(Vector2.ZERO, size), "stat")
	var x := PAD
	for key: String in _keys:
		if x > PAD:
			LobbyButton.thread(self, Vector2(x - GAP * 0.5, 12), Vector2(x - GAP * 0.5, size.y - 12))
		var spot := Vector2(x + SIDE * 0.5, size.y * 0.5)
		var glow := _shine.get(key, 0.0) as float
		if glow > 0.0:
			draw_texture_rect(GLOW, Rect2(spot - Vector2.ONE * SIDE * 1.3, Vector2.ONE * SIDE * 2.6), false, Color(EMBER, glow))
		var grown := SIDE * (1.0 + 0.3 * sin(glow * PI))
		draw_texture_rect(ART[key], Rect2(spot - Vector2.ONE * grown * 0.5, Vector2.ONE * grown), false)
		_number(_words(key), Vector2(spot.x + SIDE * 0.5 + 6.0, spot.y), glow)
		x += _cell(key) + GAP


func _number(words: String, at: Vector2, glow: float) -> void:
	var font := get_theme_font("font")
	var base := Vector2(at.x, roundf(at.y + (font.get_ascent(PX) - font.get_descent(PX)) * 0.5))
	draw_string_outline(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, 5, Color("0a1024"))
	draw_string(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, Color.WHITE.lerp(Color("ffd977"), glow))
