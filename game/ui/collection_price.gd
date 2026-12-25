## 도감 강화 단추. 재료가 늘어도 가격은 단계와 같은 줄에서 읽을 수 있게 한다.
extends Control

const Glyph := preload("res://game/app/pages/collection_glyph.gd")
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const Album := preload("res://game/app/pages/collection_album.gd")
const BADGE := preload("res://art/collection/trim/enhance.svg")
const BASE := Color("0e1932")
const SHORT := Color("84222c")
## 좁은 책(스팀 덱 16:10) · 긴 영어에서는 망치 그림보다 글자가 먼저다: 이 크기로 못 들어가면 망치를 뺀다
const READABLE := 21
## 알약 높이 (한 줄 · 두 줄로 쌓을 때) · 알약 안 그림의 크기: 둥근 금화는 크게, 네모난 재료는 둥근 끝을 넘지 않게
const HIGH := 42.0
const HIGH_STACKED := 25.0
const COPIES := 86.0
const COIN_SHARE := 0.72
const ITEM_SHARE := 0.58

var paper := false
var title: Label
var cost: Label
var dupes: Label
var _coins: Panel
## 두 번째 재료: +10 까지는 같은 물건, +11 부터는 용의 발톱
var _copies: Panel
var _cards := Glyph.new()
var _claw := IconView.create("claw", 26, Color.WHITE, false)
var _icons: Array[Control] = []
var _resting := false
## 좁은 단추: 두 값을 위아래로 쌓아 제목이 잘리지 않게 한다
var stacked := false
var _badge: TextureRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge = TextureRect.new()
	_badge.texture = BADGE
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
	_icons.append(coin)
	_coins.add_child(coin)
	cost = _amount(_coins, 37)
	_copies = _capsule()
	_cards.key = "copies"
	for picture: Control in [_cards, _claw]:
		_icons.append(picture)
		_copies.add_child(picture)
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
	var claws := Enhance.claws_needed(pool, id)
	var need := claws if claws > 0 else Enhance.dupes_needed(pool, id)
	_claw.visible = claws > 0
	_cards.visible = claws <= 0
	_coins.visible = not _resting
	_copies.visible = not _resting and need > 0
	button.display(LobbyButton.Face.LOCKED if _resting else LobbyButton.Face.ENHANCE)
	_badge.visible = not _resting and not _copies.visible
	var current := T.t("enhance.level", [level])
	button.tooltip_text = ""
	dupes.text = ""
	## 종이 띠로 바뀌는 쉬는 단추(최대 · 미보유)의 글은 잉크로
	var ink := paper and _resting
	title.add_theme_color_override("font_color", Album.INK if ink else ShopSkin.IVORY)
	title.add_theme_constant_override("outline_size", 0 if ink else 4)
	if _resting:
		title.text = T.t("collection.unowned") if locked else "%s  %s" % [T.t("enhance.max"), current]
		cost.text = ""
		button.accessibility_name = title.text
	else:
		var next := T.t("enhance.level", [level + 1])
		var price := Enhance.cost(pool, id)
		title.text = "%s %s" % [T.t("enhance.button"), next if need > 0 or paper else current + "→" + next]
		cost.text = str(price)
		button.accessibility_name = title.text + ", " + T.t("shop.coins", [cost.text])
		_color(_coins, Profile.currency("coins") < price)
		if need > 0:
			var have := Profile.currency("claws") if claws > 0 else Enhance.dupes_have(pool, id)
			dupes.text = "%d/%d" % [have, need]
			_color(_copies, have < need)
			button.tooltip_text = "%s %s" % [T.t("item.claw"), dupes.text] if claws > 0 else T.t("weapon.copies" if pool == "weapon" else "collection.copies", [have, need])
			button.accessibility_name += ", " + button.tooltip_text
	_layout()


## 책 위(가로 도감): 붉은 물감 가격표. 모자라면 글자를 붉게 — 판 색은 그대로라 단추가 차분하다
func print_on(on: bool) -> void:
	paper = on
	_badge.texture = BADGE
	if on:
		_badge.texture = Album.gilt("enhance")
	_badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if on else CanvasItem.TEXTURE_FILTER_LINEAR
	offset_left = 46.0 if on else 16.0
	offset_right = -48.0 if on else -17.0
	for panel: Panel in [_coins, _copies]:
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if on else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		var box: StyleBox = Album.plate_box(Album.PILL, Vector2.ZERO)
		if not on:
			box = UiTheme.box(BASE, Color("bd7631"), 2, 0, 17)
		panel.add_theme_stylebox_override("panel", box)
	cost.add_theme_color_override("font_color", ShopSkin.IVORY)
	dupes.add_theme_color_override("font_color", ShopSkin.IVORY)


func _color(panel: Panel, short: bool) -> void:
	if paper:
		(cost if panel == _coins else dupes).add_theme_color_override("font_color", Color("ffb09a") if short else ShopSkin.IVORY)
		return
	var box := panel.get_theme_stylebox("panel") as StyleBoxFlat
	box.bg_color = SHORT if short else BASE
	box.border_color = Color("ff8060") if short else Color("86c5ea")


func _layout() -> void:
	if size.x < 100:
		return
	var right := size.x
	var left := 0.0
	if not _resting:
		stacked = _copies.visible and size.x - 96.0 - COPIES - 7.0 < _need(READABLE)
		if stacked:
			_place_cost(_coins, cost, right, 96, 18, -HIGH_STACKED * 0.5 - 0.5)
			right = _place_cost(_copies, dupes, right, 96, 18, HIGH_STACKED * 0.5 + 0.5) - 6
		else:
			if _copies.visible:
				right = _place_cost(_copies, dupes, right, COPIES, 21) - 3
			right = _place_cost(_coins, cost, right, 96, 23) - 4
		_badge.visible = not _copies.visible and (not paper or right - 45.0 > _need(READABLE))
		left = 45.0 if _badge.visible else 0.0
	title.offset_left = left
	title.offset_right = right - size.x
	_fit(title, 30, right - left)


func _need(px: int) -> float:
	return title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 2.0


## 알약 하나를 놓고 왼쪽 끝을 돌려준다. down = 가운데에서 내려간 만큼 (두 줄로 쌓을 때)
func _place_cost(panel: Panel, label: Label, right: float, width: float, px: int, down := 0.0) -> float:
	var high := HIGH_STACKED if stacked else HIGH
	ShopSkin.pin(panel, right - width, down - high * 0.5, right, down + high * 0.5, Rect2(0, 0.5, 0, 0))
	for picture: Control in _icons:
		if panel.get_children().has(picture):
			var side := high * (COIN_SHARE if panel == _coins else ITEM_SHARE)
			picture.custom_minimum_size = Vector2.ONE * side
			ShopSkin.pin(picture, high * 0.5 - side * 0.5, -side * 0.5, high * 0.5 + side * 0.5, side * 0.5, Rect2(0, 0.5, 0, 0))
			label.offset_left = high * 0.5 + side * 0.5 + 2.0
	_fit(label, px, width - label.offset_left + label.offset_right)
	return right - width


func _fit(label: Label, px: int, width: float) -> void:
	var font := label.get_theme_font("font")
	while px > 14 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width - 2:
		px -= 1
	label.add_theme_font_size_override("font_size", px)
