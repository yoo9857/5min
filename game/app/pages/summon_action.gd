## 홈의 카드와 무료 안내, 실제 뽑기, 결과의 재시도가 같은 기준으로 비용을 표시한다.
## 입력은 원래 Button 하나만 받는다. 아래 그림은 눌릴 때 단추 영역 안에서만 내려간다.
extends Control

enum Role { CARD, PAIR, DAILY, PULL, AGAIN, OK }

const Trim := preload("res://game/app/pages/summon_trim.gd")
const Jewel := preload("res://game/app/pages/summon_jewel.gd")
const CREAM := Color("fff9de")
const INK := Color("10162f")
const MINT := Color("aaffdf")
const PEACH := Color("ff998e")
const GOLD_INK := Color("4d210c")
const GLINT_SEC := 3.8
## 한 번 더 묻는 얼굴이 남아 있는 시간
const SURE_SEC := 3.0

var caption := ""
var cost_text := ""
var owned_text := ""
var short := false
var _currency := ""
var _role: Role
var _style: Trim.Style
var _button: Button
var _phase := 0.0
var _elapsed := 0.0
var _flashed := 0.0
var _burst: Tween
var _shine: Control
var _face: Rect2
var _price_box := UiTheme.box(Color("0c142d"), Color("f9d692"), 1, 0, 12)


func _init(button: Button, role: Role) -> void:
	_button = button
	_role = role
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta("no_click_fx", true)
	button.button_down.connect(_on_down)
	var empty := StyleBoxEmpty.new()
	for key: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(key, empty)
	button.draw.connect(queue_redraw)
	if role == Role.PULL:
		_shine = Control.new()
		_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_shine)
		_shine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_shine.draw.connect(_draw_shine)
	if role == Role.OK:
		_style = Trim.Style.BLUE
		caption = T.t("gacha.result.ok")
		button.accessibility_name = caption


func _ready() -> void:
	set_process(_shine != null)


## 공통 탭 고리가 글자를 덮지 않도록 별과 테두리에만 빛을 준다.
func _on_down() -> void:
	if _burst != null:
		_burst.kill()
	_burst = create_tween()
	_burst.tween_method(_flash, 0.0, 1.0, 0.09)
	_burst.tween_method(_flash, 1.0, 0.0, 0.19)


func _flash(value: float) -> void:
	_flashed = value
	queue_redraw()


func daily(left: int, total: int) -> void:
	_button.disabled = left == 0
	_style = Trim.Style.JADE if left > 0 else Trim.Style.SPENT
	caption = T.t("gacha.event.free.go", [left, total]) if left > 0 else T.t("gacha.event.free.done")
	_button.accessibility_name = "%s · %s" % [T.t("gacha.event.free.title"), caption]
	queue_redraw()


func display(pool: String, count: int) -> void:
	var free := count == 1 and Gacha.free_ready(pool)
	if caption.is_empty():
		_phase = 0.44 if count > 1 else 0.0
	_style = Trim.Style.GOLD if count > 1 or _role == Role.AGAIN else Trim.Style.BLUE
	caption = T.t("gacha.pull.one") if count == 1 else T.t("gacha.pull.ten", [count])
	if _role == Role.AGAIN:
		caption = T.t("gacha.result.again") if count == 1 else T.t("gacha.result.again_many", [count])
	short = false
	_currency = ""
	cost_text = ""
	owned_text = ""
	if free:
		_style = Trim.Style.JADE
		caption = T.t("gacha.pull.free_action")
	elif Gacha.ticket_ready(pool, count):
		cost_text = T.t("gacha.pull.ticket", [count])
		owned_text = T.t("gacha.owned", [Profile.tickets(pool)])
	else:
		_currency = Gacha.currency(pool)
		var price := Gacha.cost(pool, count)
		cost_text = ShopPage.grouped(price)
		short = Profile.currency(_currency) < price
	var summary := caption
	if _role in [Role.CARD, Role.PAIR]:
		summary = "%s · %s" % [T.t("gacha.title." + pool), summary]
	if not cost_text.is_empty():
		var value := T.t("shop." + _currency, [cost_text]) if _currency != "" else cost_text
		summary += " · " + value
		if short or owned_text != "":
			summary += " · " + (T.t("gacha.pull.short") if short else owned_text)
	_button.accessibility_name = summary
	_price_box.bg_color = Color("401932") if short else Color("0c142d")
	_price_box.border_color = PEACH if short else Color("f9d692")
	set_process(_role == Role.PULL)
	queue_redraw()


## 설정 「보석 쓸 때 한 번 더 묻기」: 처음 누르면 얼굴만 바꾸고 false, 그 얼굴을 다시 누르면 true. 무료 · 뽑기권 · 모자랄 때는 묻지 않는다
func sure() -> bool:
	if not bool(Profile.setting("ask_gems")) or _currency != "gems" or short or caption == T.t("gacha.pull.sure"):
		return true
	var usual := caption
	caption = T.t("gacha.pull.sure")
	_button.accessibility_name = "%s · %s" % [caption, T.t("shop.gems", [cost_text])]
	queue_redraw()
	Sfx.play("click")
	var calm := create_tween()
	calm.tween_interval(SURE_SEC)
	calm.tween_callback(func() -> void:
		if caption == T.t("gacha.pull.sure"):
			caption = usual
			_button.accessibility_name = "%s · %s" % [caption, T.t("shop.gems", [cost_text])]
			queue_redraw())
	return false


func _process(delta: float) -> void:
	if _shine == null or not is_visible_in_tree():
		return
	_elapsed += delta
	if _elapsed < 1.0 / 24.0:
		return
	_phase = fposmod(_phase + _elapsed / GLINT_SEC, 1.0)
	_elapsed = 0.0
	_shine.queue_redraw()


func _draw_shine() -> void:
	if _face.size.x <= 0.0 or _button.get_draw_mode() == BaseButton.DRAW_PRESSED:
		return
	Trim.glint(_shine, _face, _phase)
	_seal(_shine, Vector2(_face.position.x + 39, _face.get_center().y), 24, false)


func _draw() -> void:
	if size.x < 100 or size.y < 40:
		return
	var down := _button.get_draw_mode() == BaseButton.DRAW_PRESSED
	var hover := _button.get_draw_mode() == BaseButton.DRAW_HOVER
	var bounds := Rect2(Vector2.ZERO, size)
	var face := Trim.plate(self, bounds, _style, down, hover)
	_face = face
	if _shine != null:
		_shine.queue_redraw()
	var mid := face.get_center()
	var font := get_theme_font("font", "Label")
	var gold := _style == Trim.Style.GOLD
	var free := _style == Trim.Style.JADE
	var ink := GOLD_INK if gold else CREAM
	if _flashed > 0:
		var upper := Rect2(mid.x - face.size.x * 0.44, face.position.y - 10, face.size.x * 0.88, 19)
		draw_texture_rect(Trim.GLOW, upper, false, Color(Trim.LIGHT, _flashed))
	if _role == Role.DAILY:
		if _button.disabled:
			_text(font, caption, mid, face.size.x - 12, 21, Color("d9e2f0"))
		else:
			_text(font, caption, mid - Vector2(9, 0), face.size.x - 46, 22, ink)
			Trim.arrow(self, Vector2(face.end.x - 15, mid.y), Trim.LIGHT, 0.82)
		return
	if _role == Role.OK:
		_text(font, caption, mid, face.size.x - 48, 30, CREAM)
		return
	if _role in [Role.CARD, Role.PAIR]:
		_draw_link(font, face, ink, free)
	else:
		_draw_pull(font, face, ink, free, down)


func _draw_link(font: Font, face: Rect2, ink: Color, free: bool) -> void:
	var mid := face.get_center()
	var tip := Vector2(face.end.x - 15, mid.y)
	Trim.arrow(self, tip, Trim.LIGHT, 0.82)
	if free:
		_text(font, caption, mid - Vector2(9, 0), face.size.x - 46, 23, ink)
		return
	var split := face.position.x + face.size.x * (0.32 if owned_text != "" or short else 0.4)
	var left := face.position.x + 12
	_text(font, caption, Vector2((left + split) * 0.5, mid.y), split - left - 5, 21, ink)
	_price(font, Rect2(split, mid.y - 14.0, tip.x - split - 17, 28), 20)


func _draw_pull(font: Font, face: Rect2, ink: Color, free: bool, down: bool) -> void:
	var mid := face.get_center()
	var left := face.position.x + 72
	var width := face.end.x - left - 21
	var center := Vector2(left + width * 0.5, mid.y)
	if down or _shine == null:
		_seal(self, Vector2(face.position.x + 39, mid.y), 24, down)
	_text(font, caption, center - Vector2(0, 17), width, 30, ink)
	var price := Rect2(left, mid.y + 3, width, 31)
	if free:
		_price_box.draw(get_canvas_item(), price)
		_text(font, T.t("gacha.pull.daily"), price.get_center(), width - 20, 20, MINT)
	else:
		_price(font, price, 22)


func _seal(canvas: Control, at: Vector2, radius: float, down: bool) -> void:
	var tint: Color = Trim.PALETTE[_style][3]
	if _style == Trim.Style.GOLD:
		tint = Color("ff5521")
	var glow := radius * 3.0
	canvas.draw_texture_rect(Trim.GLOW, Rect2(at - Vector2.ONE * glow * 0.5, Vector2.ONE * glow), false, Color(tint, 0.82))
	Jewel.draw(canvas, at, radius * (0.91 if down else 1.0), tint, _phase)
	if _flashed > 0:
		var flare := Vector2.ONE * radius * (1.3 + _flashed)
		canvas.draw_texture_rect(Trim.STAR, Rect2(at - flare * 0.5, flare), false, Color(CREAM, _flashed))
		canvas.draw_arc(at, radius * (0.93 + 0.23 * _flashed), 0, TAU, 48, Color(Trim.LIGHT, _flashed), 1.6, true)


## 이번에 쓸 양을 먼저, 보유량이나 부족 안내를 구분선 오른쪽에 놓는다.
func _price(font: Font, area: Rect2, px: int) -> void:
	var note := T.t("gacha.pull.short") if short else owned_text
	var small := _role in [Role.CARD, Role.PAIR]
	var icon := 0 if _currency.is_empty() else 20 if small else 24
	var room := area.size.x - (icon + 5 if icon > 0 else 0) - (18 if note != "" else 0) - 16
	while px > 13 and _width(font, cost_text, px) + _width(font, note, px - 3) > room:
		px -= 1
	var cost_width := _width(font, cost_text, px)
	var note_width := _width(font, note, px - 3)
	var span := cost_width + (icon + 5 if icon > 0 else 0) + (18 + note_width if note != "" else 0.0)
	var center := area.get_center().round()
	_price_box.draw(get_canvas_item(), area)
	var left := center.x - span * 0.5
	if icon > 0:
		var art := ShopArt.GEM if _currency == "gems" else ShopArt.COIN
		draw_texture_rect(art, Rect2(left, center.y - icon * 0.5, icon, icon), false)
		left += icon + 5
	var tint := PEACH if short else MINT if owned_text != "" else CREAM
	_text(font, cost_text, Vector2(left + cost_width * 0.5, center.y), cost_width + 1.0, px, tint)
	if note != "":
		left += cost_width + 9
		draw_line(Vector2(left, center.y - 8), Vector2(left, center.y + 8), Color(tint, 0.5), 1.0)
		_text(font, note, Vector2(left + 9 + note_width * 0.5, center.y), note_width + 1, px - 3, PEACH if short else ShopSkin.MUTED)


func _width(font: Font, value: String, px: int) -> float:
	return font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _text(font: Font, value: String, at: Vector2, room: float, px: int, tint: Color) -> void:
	while px > 12 and _width(font, value, px) > room:
		px -= 1
	var origin := (at + Vector2(-_width(font, value, px) * 0.5, (font.get_ascent(px) - font.get_descent(px)) * 0.5)).round()
	if tint == GOLD_INK:
		draw_string(font, origin + Vector2.DOWN, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Trim.LIGHT)
	else:
		draw_string_outline(font, origin + Vector2.DOWN, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4 if px >= 25 else 2, Color("09112aca"))
	draw_string(font, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
