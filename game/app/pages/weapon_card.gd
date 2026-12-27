## 무기 도감 한 칸: 종이에 잉크로 그린 표본. 그림과 이름은 잠금 상태에서도 구분하고, 등급은 봉인, 고른 칸은 금박.
## 출전 용사와 같은 자동 스킬을 가진 무기(공명 필살기)는 왼쪽 아래에 금빛 겹고리 — 글자가 아니라 언어마다 폭이 같다 (자세한 건 상세 판의 「공명」 줄).
extends Button

const Album := preload("res://game/app/pages/collection_album.gd")
const LIGHT := Color("fff6c2")
const DARK := Color("0a0b1c")
## 책 위에서 장착 · 강화 표가 무기를 가리지 않게 그림이 비켜서는 폭
const ASIDE := 14.0
## 공명 표시: 없음 / 강화하면 공명 (흐린 고리) / 지금 공명 (금 고리 + 별)
enum Resonance { NONE, LATER, NOW }

var _art: Texture2D
var _caption: Label
var _tag: Label
var _rank: Label
var _damage: Label
var _locked := false
var _current := false
var _resonance := Resonance.NONE
var _grade := "common"


func setup(title: String, picture: Texture2D, grade: String) -> void:
	_art = picture
	_grade = grade
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_meta(ClickFx.KEEP_SCALE, true)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_caption = ShopSkin.text(title, 18, Album.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_caption.add_theme_constant_override("outline_size", 0)
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ShopSkin.place(self, _caption, 1, -29, -1, -1, Rect2(0, 1, 1, 0))
	ShopSkin.fit(_caption, 18, 12)
	_tag = ShopSkin.text(T.t("weapon.tag"), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_tag.add_theme_stylebox_override("normal", Album.label_box(Album.LABEL, 7, 7))
	ShopSkin.place(self, _tag, 9, 9, 60, 31, Rect2())
	_rank = ShopSkin.text("", 15, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	_rank.add_theme_constant_override("outline_size", 0)
	_rank.add_theme_stylebox_override("normal", Album.label_box(Album.TAG, 7, 7))
	ShopSkin.place(self, _rank, -50, 9, -9, 30, Rect2(1, 0, 0, 0))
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
	_ink()
	accessibility_name = _caption.text + " " + _rank.text
	if equipped or _locked:
		accessibility_name += " " + T.t("weapon.worn" if equipped else "collection.unowned")
	if _resonance != Resonance.NONE:
		accessibility_name += " " + T.t("hud.resonance_tag")
	queue_redraw()


func _ink() -> void:
	_caption.add_theme_color_override("font_color", Color("9a2020") if _current else Album.FAINT if _locked else Album.INK)


func _draw() -> void:
	if size.x < 30:
		return
	var room := Rect2(Album.PAD, Album.PAD, size.x - Album.PAD * 2.0, size.y - Album.PAD - Album.CAPTION)
	if _current:
		Album.gild(self, room)
	else:
		Album.specimen(self, room)
	if _art:
		var fit := room.grow(-5)
		var extent := _art.get_size() * minf(fit.size.x / _art.get_width(), fit.size.y / _art.get_height()) * (0.94 if button_pressed else 1.0)
		var aside := (ASIDE if _tag.visible else 0.0) - (ASIDE if _rank.visible else 0.0)
		var pic := Rect2(room.get_center() - extent * 0.5 + Vector2(aside, 0), extent)
		draw_texture_rect(_art, Rect2(pic.position + Vector2(1.5, 2.5), extent), false, Color("4a240e4d"))
		draw_texture_rect(_art, pic, false, Color("6a5540b0") if _locked else Color.WHITE)
	Album.seal(self, Rect2(room.end - Vector2(29, 29), Vector2.ONE * 25), _grade)
	if _resonance != Resonance.NONE:
		draw_texture_rect(Album.gilt("resonance"), Rect2(room.position.x + 3, room.end.y - 31, 30, 30), false, Color("d9a24a") if _resonance == Resonance.NOW else Color("a08a6c80"))
	if _locked:
		_draw_lock()


func _draw_lock() -> void:
	draw_arc(Vector2(21, 18), 5, PI, TAU, 12, DARK, 6, true)
	draw_rect(Rect2(11, 17, 20, 16), DARK)
	draw_arc(Vector2(21, 18), 5, PI, TAU, 12, Color("dfebff"), 2.5, true)
	draw_rect(Rect2(13, 19, 16, 12), Color("dfebff"))
	draw_rect(Rect2(20, 22, 3, 6), DARK)


## 그 용사가 이 무기를 끼우면 공명 필살기가 되나 (같은 자동 스킬): 지금 / 강화하면 / 없음 (카드의 금빛 겹고리)
static func resonance_of(cls: String, weapon: String) -> Resonance:
	if not GameDB.classes.has(cls) or not GameDB.weapons.has(weapon):
		return Resonance.NONE
	var mates := HeroSkills.shared(HeroSkills.of(GameDB.weapons[weapon], Profile.enhance_level("weapon", weapon)),
			HeroSkills.of(GameDB.classes[cls], Profile.enhance_level("character", cls)), ["auto"])
	if mates.is_empty():
		return Resonance.NONE
	return Resonance.NOW if mates.values().has(true) else Resonance.LATER
