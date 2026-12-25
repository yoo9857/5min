## 잿불룡을 이길 때마다 받는 재화 칸: 용의 발톱 · 용의 비늘 · 붉은 보석 (준비 창과 결과 창이 같이 쓴다). 받을 것이 없으면 숨는다.
## big = 결과 창의 큰 칸: 하나씩 도장처럼 내려앉고, 아래에 이제 몇 개인지 보인다
class_name RaidLoot
extends HBoxContainer

const KINDS := { "claws": "claw", "scales": "scale", "gems": "gem" }
const BIG := Vector2(124, 122)

var big := false
## 아직 무엇을 받을지 모른다 (빈 자리만)
var waiting := false


## 한 칸: 불빛 위의 재화 그림 · 받는 수 · 가진 수
class Tile extends Control:
	const GLOW := preload("res://art/gacha/spark_dot.png")
	const STAR := preload("res://art/gacha/spark_star.png")
	const TONES := { "claw": Color("ff8a4a"), "scale": Color("ffb04a"), "gem": Color("ff4a62") }
	const LAND := 0.34
	var kind := ""
	var amount := 0
	var held := 0
	var big := false
	var _picture: Texture2D
	var _age := -1.0

	func _init(p_kind: String, p_amount: int, p_held: int, p_big: bool) -> void:
		kind = p_kind
		amount = p_amount
		held = p_held
		big = p_big
		_picture = load("res://art/ui/icons/%s.png" % kind) as Texture2D
		custom_minimum_size = BIG if big else Vector2(80, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_age = LAND * 4.0

	func _ready() -> void:
		set_process(_age < LAND * 4.0)

	## wait 초 뒤에 내려앉는다
	func land(wait: float) -> void:
		_age = -wait
		set_process(true)

	func _process(delta: float) -> void:
		var before := _age
		_age += delta
		if before < LAND * 0.6 and _age >= LAND * 0.6 and is_visible_in_tree():
			Sfx.play("seal_stamp")
		if _age > LAND * 4.0:
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		if _age < 0.0 or amount <= 0:
			draw_style_box(UiTheme.box(Color(0.04, 0.05, 0.13, 0.5), Color(Color("c9964a"), 0.32), 2, 0, 13), Rect2(Vector2(2, 2), size - Vector2(4, 4)))
			return
		var t := minf(1.0, _age / LAND)
		var tone: Color = TONES[kind]
		var middle := Vector2(size.x * 0.5, 43.0) if big else Vector2(23.0, size.y * 0.5)
		var side := 66.0 if big else 38.0
		var card := Rect2(Vector2(2, 2), size - Vector2(4, 4)) if big else Rect2(Vector2(0, 2), size - Vector2(0, 4))
		draw_style_box(UiTheme.box(Color(0.04, 0.05, 0.13, 0.82 * t), Color(Color("c9964a"), t), 2 if big else 1, 0, 13), card)
		draw_texture_rect(GLOW, Rect2(middle - Vector2.ONE * side * 1.05, Vector2.ONE * side * 2.1), false, Color(tone, 0.55 * t))
		var flash := maxf(0.0, 1.0 - absf(_age - LAND) / (LAND * 1.6)) * Calm.light()
		if flash > 0.0 and big:
			draw_texture_rect(STAR, Rect2(middle - Vector2.ONE * side * (0.9 + flash), Vector2.ONE * side * 2.0 * (0.9 + flash)), false, Color(Color("fff0c4"), flash * 0.8))
		var grown := side * (1.0 + 0.9 * pow(1.0 - t, 3.0))
		var picture := _picture.get_size()
		var extent := picture * grown / maxf(picture.x, picture.y)
		draw_texture_rect(_picture, Rect2(middle - extent * 0.5, extent), false, Color(1, 1, 1, t))
		if big:
			_word("+%d" % amount, Vector2(size.x * 0.5, 88.0), 26, Color("fff1c9"), t)
			_word(T.t("item.held", [held]), Vector2(size.x * 0.5, 107.0), 15, Color("b9cbe8"), t)
		else:
			_word("+%d" % amount, Vector2(46.0 + (size.x - 50.0) * 0.5, size.y * 0.5), 22, Color("fff1c9"), t)

	func _word(words: String, middle: Vector2, px: int, ink: Color, alpha: float) -> void:
		var font := get_theme_font("font")
		var room := size.x - (10.0 if big else 48.0)
		while px > 11 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			px -= 1
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := Vector2(roundf(middle.x - wide * 0.5), roundf(middle.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5))
		draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0.05, 0.03, 0.08, 0.9 * alpha))
		draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(ink, alpha))


func _init(p_big := false) -> void:
	big = p_big
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 10 if big else 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


## 받을 자리만 비워 둔다 (영수증을 기다리는 동안)
func expect() -> void:
	tell({ "claws": -1, "scales": -1, "gems": -1 })
	waiting = true


## 보상 묶음 · 영수증의 claws · scales · gems 를 보여 준다
func tell(reward: Dictionary) -> void:
	var now: Array = []
	for key: String in KINDS:
		if int(reward.get(key, 0)) != 0:
			now.append([KINDS[key], int(reward[key]), Profile.currency(key)])
	var shown: Array = icons().map(func(tile: Tile) -> Array: return [tile.kind, tile.amount, tile.held])
	if now == shown and visible == not now.is_empty():
		return
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	var said: Array[String] = []
	for part: Array in now:
		add_child(Tile.new(part[0], part[1], part[2], big))
		said.append("%s %d" % [T.t("item." + str(part[0])) if part[0] != "gem" else T.t("shop.gems", [""]).strip_edges(), part[1]])
	accessibility_name = ", ".join(said)
	visible = not said.is_empty()
	waiting = false


## 하나씩 내려앉는다 (결과 창에서 처음 보일 때)
func land() -> void:
	for i: int in get_child_count():
		(get_child(i) as Tile).land(0.25 + 0.24 * i)


func icons() -> Array[Control]:
	var out: Array[Control] = []
	out.assign(get_children())
	return out
