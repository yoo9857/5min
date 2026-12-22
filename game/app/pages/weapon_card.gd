## 무기 도감 한 칸. 그림과 이름은 잠금 상태에서도 구분하고, 선택 외곽선은 등급 안쪽 선과 분리한다.
## 출전 용사와 같은 자동 스킬을 가진 무기(공명 필살기)는 왼쪽 아래에 금빛 겹고리 — 글자가 아니라 언어마다 폭이 같다 (자세한 건 상세 판의 「공명」 줄).
extends Button

const GLOW := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
const GOLD := Color("ffcf61")
const LIGHT := Color("fff6c2")
const DARK := Color("0a0b1c")
## 공명 표시: 없음 / 강화하면 공명 (흐린 고리) / 지금 공명 (금 고리 + 별)
enum Resonance { NONE, LATER, NOW }

var _art: Texture2D
var _tone: Color
var _caption: Label
var _tag: Label
var _rank: Label
var _damage: Label
var _locked := false
var _current := false
var _resonance := Resonance.NONE


func setup(title: String, picture: Texture2D, tone: Color) -> void:
	_art = picture
	_tone = tone
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size.y = 120
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_meta(ClickFx.KEEP_SCALE, true)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_caption = ShopSkin.text(title, 18, ShopSkin.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_caption.add_theme_constant_override("outline_size", 3)
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ShopSkin.place(self, _caption, 5, -33, -5, -4, Rect2(0, 1, 1, 0))
	ShopSkin.fit(_caption, 18, 14)
	_tag = ShopSkin.text(T.t("weapon.tag"), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_tag.add_theme_stylebox_override("normal", UiTheme.box(Color("a42328"), LIGHT, 1, 0, 5))
	ShopSkin.place(self, _tag, 5, 5, 58, 29, Rect2())
	_rank = ShopSkin.text("", 20, LIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	_rank.add_theme_constant_override("outline_size", 5)
	ShopSkin.place(self, _rank, -54, 4, -8, 29, Rect2(1, 0, 0, 0))
	_damage = ShopSkin.text("", 17, ShopSkin.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_damage.add_theme_stylebox_override("normal", UiTheme.box(Color("10182fe6"), Color("b9cdee"), 1, 0, 5))
	ShopSkin.place(self, _damage, -58, -59, -6, -35, Rect2(1, 1, 0, 0))
	_damage.hide()


func artwork() -> Texture2D:
	return _art


func minimum_caption_width() -> float:
	return _caption.get_theme_font("font").get_string_size(_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x


func show_damage(amount: String) -> void:
	_damage.text = amount
	_damage.visible = not amount.is_empty()


## 출전 용사와의 공명 (WeaponPage 가 update_state 앞에 부른다)
func set_resonance(state: Resonance) -> void:
	if state != _resonance:
		_resonance = state
		queue_redraw()


func resonance() -> Resonance:
	return _resonance


func update_state(current: bool, equipped: bool, owned: bool, level: int) -> void:
	_current = current
	_locked = not owned
	_tag.visible = equipped
	_rank.visible = owned and level > 0
	_rank.text = T.t("enhance.level", [level]) if _rank.visible else ""
	_caption.add_theme_color_override("font_color", Color("49230d") if current else ShopSkin.IVORY if owned else Color("c0cada"))
	_caption.add_theme_constant_override("outline_size", 0 if current else 3)
	accessibility_name = _caption.text + " " + _rank.text
	if equipped or _locked:
		accessibility_name += " " + T.t("weapon.worn" if equipped else "collection.unowned")
	if _resonance != Resonance.NONE:
		accessibility_name += " " + T.t("hud.resonance_tag")
	queue_redraw()


func _draw() -> void:
	if size.x < 30:
		return
	var box := Rect2(Vector2.ZERO, size)
	var hover := get_draw_mode() == BaseButton.DRAW_HOVER
	var color := _tone.darkened(0.26) if _locked else _tone
	_bevel(box, DARK, DARK, 10)
	if _current:
		_bevel(box.grow(-1), LIGHT, GOLD, 9)
		_bevel(box.grow(-4), Color("9e560e"), Color("7d4114"), 7)
	else:
		_bevel(box.grow(-1.5), color.lightened(0.38 if hover else 0.13), color.darkened(0.34), 9)
	_bevel(box.grow(-4.5), Color("44324a") if _current else Color("152340"), DARK, 6)
	var inner := box.grow(-6)
	_bevel(inner, color.lerp(Color("162441"), 0.52 if not _locked else 0.78), Color("0b142d"), 5)
	var center := Vector2(size.x * 0.5, (size.y - 26) * 0.5)
	draw_texture_rect(GLOW, inner, false, Color(color, 0.68 if _current or hover else 0.34))
	if _art:
		var fit := minf((size.x - 22) / _art.get_width(), (size.y - 43) / _art.get_height())
		var extent := _art.get_size() * fit * (0.92 if button_pressed else 1.0)
		var pic := Rect2(center - extent * 0.5, extent)
		draw_texture_rect(_art, Rect2(pic.position + Vector2(1, 4), extent), false, Color("080516a8"))
		draw_texture_rect(_art, pic, false, Color("99a5bf") if _locked else Color.WHITE)
	var rule := size.y - 33
	if _current:
		_bevel(Rect2(4, rule, size.x - 8, 29), Color("fff5b5"), Color("f7a834"), 5)
	else:
		draw_line(Vector2(8, rule), Vector2(size.x - 8, rule), Color(color, 0.45), 1.0)
	if _resonance != Resonance.NONE:
		_draw_resonance(Vector2(22, size.y - 47))
	if _locked:
		draw_arc(Vector2(21, 18), 5, PI, TAU, 12, DARK, 6, true)
		draw_rect(Rect2(11, 17, 20, 16), DARK)
		draw_arc(Vector2(21, 18), 5, PI, TAU, 12, Color("dfebff"), 2.5, true)
		draw_rect(Rect2(13, 19, 16, 12), Color("dfebff"))
		draw_rect(Rect2(20, 22, 3, 6), DARK)
	if _current:
		draw_line(Vector2(12, 2), Vector2(size.x - 12, 2), LIGHT, 2)
		draw_texture_rect(STAR, Rect2(size.x - 27, -6, 30, 30), false, LIGHT)
		draw_texture_rect(STAR, Rect2(-5, size.y - 24, 26, 26), false, GOLD)


## 겹고리: 두 고리가 맞물린 모양 (용사와 무기가 같은 스킬로 하나가 된다). 어두운 테두리를 먼저 깔아 어느 그림 위에서도 읽힌다.
## 지금 공명이면 금빛에 따뜻한 빛, 강화하면 공명이면 빛 없이 흐린 고리
func _draw_resonance(at: Vector2) -> void:
	var now := _resonance == Resonance.NOW
	var tone := GOLD if now else Color(0.84, 0.78, 0.64, 0.72)
	if now:
		draw_texture_rect(GLOW, Rect2(at - Vector2(24, 18), Vector2(48, 36)), false, Color(GOLD, 0.8))
	for side: float in [-5.5, 5.5]:
		draw_arc(at + Vector2(side, 0), 7.5, 0.0, TAU, 28, DARK, 6.0, true)
	for side: float in [-5.5, 5.5]:
		draw_arc(at + Vector2(side, 0), 7.5, 0.0, TAU, 28, tone, 2.8 if now else 2.2, true)
	if now:
		draw_arc(at + Vector2(-5.5, 0), 7.5, -2.4, -1.2, 8, LIGHT, 1.4, true)


func _bevel(box: Rect2, top: Color, bottom: Color, cut: float) -> void:
	var a := box.position
	var b := box.end
	draw_polygon(PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x - cut, a.y),
			Vector2(b.x, a.y + cut), b - Vector2(0, cut), b - Vector2(cut, 0),
			Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut), a + Vector2(0, cut)]),
			PackedColorArray([top, top, top, bottom, bottom, bottom, bottom, top]))
