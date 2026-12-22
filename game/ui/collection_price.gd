## 도감 강화 단추. 재료가 늘어도 가격은 단계와 같은 줄에서 읽을 수 있게 한다.
extends Control

const Glyph := preload("res://game/app/pages/collection_glyph.gd")
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const BASE := Color("0e1932")
const SHORT := Color("84222c")

var title: Label
var cost: Label
var dupes: Label
var _coins: Panel
var _copies: Panel
var _resting := false
var _badge: TextureRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge = TextureRect.new()
	_badge.texture = preload("res://art/collection/trim/enhance.svg")
	_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ShopSkin.place(self, _badge, 0, -23, 46, 23, Rect2(0, 0.5, 0, 0))
	title = ShopSkin.text("", 28, ShopSkin.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_constant_override("outline_size", 4)
	title.clip_text = true
	ShopSkin.place(self, title, 0, 0, 0, 0)
	_coins = _capsule()
	var coin := IconView.create("coin", 30, Color.WHITE, false)
	ShopSkin.place(_coins, coin, 6, -15, 36, 15, Rect2(0, 0.5, 0, 0))
	cost = _amount(_coins, 37)
	_copies = _capsule()
	var cards := Glyph.new()
	cards.key = "copies"
	ShopSkin.place(_copies, cards, 5, -13, 31, 13, Rect2(0, 0.5, 0, 0))
	dupes = _amount(_copies, 31)
	resized.connect(_layout)


func _capsule() -> Panel:
	var panel := ShopSkin.panel(BASE, Color("bd7631"), 17, 2)
	ShopSkin.place(self, panel, 0, -21, 80, 21, Rect2(0, 0.5, 0, 0))
	return panel


func _amount(parent: Panel, x: int) -> Label:
	var value := UiTheme.label("", 23, ShopSkin.IVORY)
	value.clip_text = true
	value.add_theme_constant_override("outline_size", 0)
	ShopSkin.place(parent, value, x, 0, -8, 0)
	return value


func display(button: LobbyButton, id: String, level: int, pool: String) -> void:
	var locked := not Profile.has(pool, id)
	_resting = locked or level >= Enhance.max_level()
	var need := Enhance.dupes_needed(pool, id)
	_coins.visible = not _resting
	_copies.visible = not _resting and need > 0
	button.display(LobbyButton.Face.LOCKED if _resting else LobbyButton.Face.ENHANCE)
	_badge.visible = not _resting and not _copies.visible
	var current := T.t("enhance.level", [level])
	button.tooltip_text = ""
	dupes.text = ""
	if _resting:
		title.text = T.t("collection.unowned") if locked else "%s  %s" % [T.t("enhance.max"), current]
		cost.text = ""
		button.accessibility_name = title.text
	else:
		var next := T.t("enhance.level", [level + 1])
		var price := Enhance.cost(pool, id)
		title.text = "%s %s" % [T.t("enhance.button"), next if need > 0 else current + "→" + next]
		cost.text = str(price)
		button.accessibility_name = title.text + ", " + T.t("shop.coins", [cost.text])
		_color(_coins, Profile.currency("coins") < price)
		if need > 0:
			var have := Enhance.dupes_have(pool, id)
			dupes.text = "%d/%d" % [have, need]
			_color(_copies, have < need)
			button.tooltip_text = T.t("weapon.copies" if pool == "weapon" else "collection.copies", [have, need])
			button.accessibility_name += ", " + button.tooltip_text
	_layout()


func _color(panel: Panel, short: bool) -> void:
	var box := panel.get_theme_stylebox("panel") as StyleBoxFlat
	box.bg_color = SHORT if short else BASE
	box.border_color = Color("ff8060") if short else Color("86c5ea")


func _layout() -> void:
	if size.x < 100:
		return
	var right := size.x
	var left := 0.0
	if not _resting:
		left = 45.0 if _badge.visible else 0.0
		if _copies.visible:
			right = _place_cost(_copies, dupes, right, 78, 21) - 3
		right = _place_cost(_coins, cost, right, 96, 23) - 4
	title.offset_left = left
	title.offset_right = right - size.x
	_fit(title, 30, right - left)


func _place_cost(panel: Panel, label: Label, right: float, width: float, px: int) -> float:
	panel.offset_left = right - width
	panel.offset_right = right
	_fit(label, px, width - label.offset_left + label.offset_right)
	return panel.offset_left


func _fit(label: Label, px: int, width: float) -> void:
	var font := label.get_theme_font("font")
	while px > 14 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width - 2:
		px -= 1
	label.add_theme_font_size_override("font_size", px)
