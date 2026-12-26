## 신의 축복 판의 한 줄: 축복의 한 단계(월계관 안의 불구슬 · 이름 · 달라지는 모습 · 오르는 몫) 또는 날개 하나.
## 누르면 그 모습을 입어 본다. 칸이 넓으면 가로로, 좁으면(세로 화면의 세 칸 · 하나뿐인 날개) 위아래로 놓인다
extends Button

const Album := preload("res://game/app/pages/collection_album.gd")
const Ink := preload("res://game/app/radiance_ink.gd")
const FIRE := preload("res://game/ui/aura_orb.gdshader")
const FLAME := preload("res://art/fx/fire_wall.png")
const BEZEL := preload("res://art/skills/special/frame.png")
const CRESTS := [preload("res://art/ui/battle/crest_bronze.png"), preload("res://art/ui/battle/crest_silver.png"), preload("res://art/ui/battle/crest_gold.png")]
const GLOW := preload("res://art/gacha/spark_dot.png")
const TONES: Array[Color] = [Color("ff9a45"), Color("ffcf5c"), Color("ff6a3a")]
const HOLY := Color("ffe9a8")
## 그림 안에서 구슬의 가운데와 지름, 방패 숫자의 자리 (그림 한 변의 배수)
const EYE := Vector2(0.5, 0.455)
const EYE_WIDE := 0.63
const SHIELD := Vector2(0.5, 0.845)
## 판(dye_tab)의 모서리
const CORNER := Vector2(108, 60)

## 단계 (1 ~ 3). 0 = 날개
var step := 0
var title := ""
var note := ""
var gain := ""
## 「지금」 · 「미리보기」 · 「착용 중」
var tag := ""
var picture: Texture2D
## 이미 닿은 단계인가 · 지금 이 단계인가 · 무대가 이 모습을 보여 주나
var reached := false
var current := false
var chosen := false
var _bed := Control.new()
var _orb: ColorRect
var _fire: ShaderMaterial
var _tone := HOLY
var _lift := 0.0
var _stamp := 1.0


func _init(p_step: int, p_picture: Texture2D = null) -> void:
	step = p_step
	picture = p_picture
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_meta("no_click_fx", true)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_bed.show_behind_parent = true
	_bed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bed.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bed.draw.connect(_draw_plate)
	add_child(_bed)
	if step == 0:
		return
	_fire = ShaderMaterial.new()
	_fire.shader = FIRE
	_fire.set_shader_parameter("grade", float(step))
	_fire.set_shader_parameter("orb_fire", FLAME)
	_orb = ColorRect.new()
	_orb.material = _fire
	_orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_orb.show_behind_parent = true
	add_child(_orb)


## 어느 축복의 단계인가: 타격 축복의 구슬은 백금빛이다
func dress(holy: bool) -> void:
	_tone = HOLY if holy or step == 0 else TONES[(step - 1) % TONES.size()]
	if _fire != null:
		_fire.set_shader_parameter("orb_holy", 1.0 if holy else 0.0)


func tell(p_reached: bool, p_current: bool, p_chosen: bool, p_tag: String) -> void:
	reached = p_reached
	current = p_current
	chosen = p_chosen
	tag = p_tag
	accessibility_name = ", ".join([title, note, gain, tag].filter(func(words: String) -> bool: return words != ""))
	queue_redraw()


## 새로 닿은 순간: 도장처럼 내려앉는다
func stamp() -> void:
	_stamp = 0.0


func recede(left: float) -> void:
	if _fire != null:
		_fire.set_shader_parameter("orb_seen", left)


## 비늘 · 사슬이 이어지는 자리: 월계관의 가운데 (이 줄의 부모 안)
func heart() -> Vector2:
	return position + _seat().get_center()


func upright() -> bool:
	return size.x < size.y * 1.7


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_stamp = minf(1.0, _stamp + delta / 0.42)
	_lift = lerpf(_lift, 1.0 if chosen else 0.0, 1.0 - exp(-12.0 * delta))
	if _fire != null:
		_fire.set_shader_parameter("clock", Time.get_ticks_msec() * 0.001 + step * 7.0)
		_fire.set_shader_parameter("strength", (1.45 if reached else 0.85) + 0.45 * _lift)
	_bed.queue_redraw()
	queue_redraw()


## 월계관(날개는 금테)이 놓이는 네모. 옆에 글이 놓이는 줄은 너무 크지 않게
func _seat() -> Rect2:
	if upright():
		var share := 0.62 if step > 0 else 0.66
		var side := minf(size.x * 0.86, size.y * share)
		return Rect2((size.x - side) * 0.5, size.y * 0.03, side, side)
	var tall := minf(size.y * 0.90, 128.0)
	return Rect2(12.0, (size.y - tall) * 0.5, tall, tall)


func _draw() -> void:
	var box := _seat()
	var land := 1.0 + 0.55 * pow(1.0 - _stamp, 3.0) - 0.05 * sin(_stamp * PI) * (1.0 - _stamp)
	var side := box.size.x * (0.94 + 0.06 * _lift) * land * (0.95 if is_pressed() else 1.0)
	box = Rect2(box.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	if step == 0:
		_draw_wings(box, side)
	else:
		_draw_crest(box, side)
	if upright():
		_words_under(box)
	else:
		_words_beside(box)


## 구슬 뒤에 깔리는 판과 빛 (_bed 가 그린다)
func _draw_plate() -> void:
	var r := Rect2(Vector2.ZERO, size).grow(-2.0)
	var seat := _seat()
	var shine := maxf(_lift * 0.70, 0.32 if reached else 0.0)
	if upright():
		_halo(seat, 1.75, shine)
		return
	var tone := Color(0.42, 0.46, 0.60, 0.70).lerp(Color(1.16, 1.16, 1.16), _lift)
	if is_hovered() and not chosen:
		tone = tone.lightened(0.22)
	Album.piece(_bed, Album.TAB, r, CORNER, r.size.y / Album.TAB.get_height(), tone)
	_halo(seat, 1.6, shine)


func _halo(seat: Rect2, share: float, shine: float) -> void:
	var wide := seat.size.x * share
	_bed.draw_texture_rect(GLOW, Rect2(seat.get_center() - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false, Color(_tone, shine))


func _draw_crest(box: Rect2, side: float) -> void:
	var wide := side * EYE_WIDE
	_orb.position = box.position + EYE * side - Vector2.ONE * wide * 0.5
	_orb.size = Vector2.ONE * wide
	var dim := Color.WHITE if reached else Color(0.62, 0.66, 0.82).lerp(Color.WHITE, _lift * 0.85)
	draw_texture_rect(CRESTS[mini(step, CRESTS.size()) - 1], box, false, dim)
	var seat := box.position + SHIELD * side
	Ink.line(self, str(step), Rect2(seat - Vector2(30, 30), Vector2(60, 60)), roundi(side * 0.19), Color("fff4d2"), 0.5)


func _draw_wings(box: Rect2, side: float) -> void:
	var at := box.get_center() + Vector2(0.0, side * 0.012)
	draw_circle(at, side * 0.36, Color("0b1230"), true, -1.0, true)
	draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * side * 0.42, Vector2.ONE * side * 0.84), false, Color("ffb53d", 0.62 if reached else 0.22))
	if picture != null:
		draw_texture_rect(picture, Rect2(at - Vector2.ONE * side * 0.30, Vector2.ONE * side * 0.60), false, Color.WHITE if reached else Color(0.74, 0.78, 0.9))
	draw_texture_rect(BEZEL, box, false, Color.WHITE if reached or chosen else Color(0.70, 0.74, 0.88))


func _words_beside(box: Rect2) -> void:
	var left := box.end.x + 12.0
	var right := 112.0 if gain != "" else 30.0
	var bright := reached or chosen
	var room := size.x - left - right
	if note == "":
		var under := tag != "" and size.y >= 80.0
		Ink.line(self, title, Rect2(left, size.y * 0.5 - (36.0 if under else 20.0), room, 40), 27, Ink.IVORY if bright else Ink.DIM)
		if tag != "":
			_draw_tag(Vector2(left if under else size.x - 34.0, size.y * 0.5 + (20.0 if under else 0.0)), 0.0 if under else 1.0, 150.0)
		return
	if size.y < 96.0:
		Ink.line(self, title, Rect2(left, 0, room, size.y), 24, Ink.IVORY if bright else Ink.DIM)
	else:
		Ink.pair(self, title, note, Rect2(left, 0, room, size.y), Vector2i(27, 20), Ink.IVORY if bright else Color("c9d3ea"), Ink.ICE if bright else Ink.DIM)
	var column := Rect2(size.x - right, 0, right - 30.0, size.y)
	if gain != "":
		var high := size.y * (0.40 if tag != "" else 0.5)
		Ink.line(self, gain, Rect2(column.position.x, high - 22.0, column.size.x, 44), 33, Ink.GOLD if bright else Color("b9a67c"), 1.0)
	if tag != "":
		_draw_tag(Vector2(column.end.x + 4.0, size.y * 0.70), 1.0, column.size.x + 8.0)


func _words_under(box: Rect2) -> void:
	var bright := reached or chosen
	var top := box.end.y + size.y * 0.02
	var single := step == 0
	Ink.line(self, title, Rect2(4, top, size.x - 8, 30), 34 if single and size.y > 300.0 else 22, Ink.IVORY if bright else Color("c9d3ea"), 0.5)
	if gain != "":
		Ink.line(self, gain, Rect2(4, top + 30.0, size.x - 8, 34), 27, Ink.GOLD if bright else Color("b9a67c"), 0.5)
	if tag != "":
		_draw_tag(Vector2(size.x * 0.5, box.position.y + 13.0) if step > 0 else Vector2(size.x * 0.5, top + (56.0 if size.y > 300.0 else 48.0)), 0.5, size.x - 20.0)


## 작은 붉은 · 남색 알약: 지금 = 금, 미리보기 = 하늘
func _draw_tag(at: Vector2, side: float, room: float) -> void:
	var font := get_theme_font("font")
	var px := Ink.fitted(font, tag, 18, room - 22.0)
	var wide := Ink.wide(font, tag, px) + 24.0
	var r := Rect2(at.x - wide * side, at.y - 15.0, wide, 30)
	Album.piece(self, Album.PILL if current else Album.TAG, r, Vector2(70, 60), r.size.y / 146.0, Color(1.15, 1.12, 1.05) if current else Color(1.7, 1.7, 1.6))
	Ink.line(self, tag, r, px, Color("fff1c9"), 0.5, 3)
