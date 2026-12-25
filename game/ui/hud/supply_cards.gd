## 보급 카드 세 장 (HudUpgradeSheet 가 부른다): 가로 화면은 세워서 나란히(row), 세로 화면은 눕혀서 위아래로(stack).
## 한 장 = 카드 그림(대상 타워 색 빛 위에 크게) + 종류 · 대상 → 카드 이름 → 효과. 첫 장은 「자동 선택」 패를 위 테두리에 단다.
extends RefCounted

const Trim := preload("res://game/ui/side_trim.gd")
const CARD := Vector2(336, 424)
const GAP := 26
## 세로 화면의 눕힌 카드: 크기 · 사이 · 그림 창 · 그림 크기 · 글 자리
const FLAT := Vector2(620, 192)
const FLAT_GAP := 20
const FLAT_PANE := Rect2(26, 26, 176, 140)
const FLAT_ART := 158.0
const FLAT_TEXT := Rect2(224, 38, 362, 130)
const FLAT_CORNER := 18
const BAR := 640.0
const PAD := 30.0
const ART_TOP := 26.0
const ART_HEIGHT := 200.0
const ART_FOOT := 236.0
## 그림 뒤의 창: 카드 테 안쪽 여백 · 모서리 · 빛살
const INSET := 28.0
const CORNER := 26
const RAYS := preload("res://art/gacha/rays_stage.png")
const RAY_SHARE := 0.3
const TAG_FONTS: Array[int] = [20, 18, 16, 14]
const NAME_FONTS: Array[int] = [32, 29, 26, 23, 20]
const DESC_FONTS: Array[int] = [25, 23, 21, 19, 17]
const FLAT_NAMES: Array[int] = [36, 33, 30, 27, 24, 21]
const FLAT_DESCS: Array[int] = [28, 26, 24, 22, 20, 18]
const TAG_HEIGHT := 30.0
const NAME_HEIGHT := 44.0
const DESC_HEIGHT := 78.0
const RISE_SEC := 0.26
const STAGGER := 0.07
const TINT := 0.3


static func row(cards: Array, pick: Callable) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", GAP)
	for i: int in cards.size():
		line.add_child(_card(cards[i], i, pick, false))
	return line


static func stack(cards: Array, pick: Callable) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", FLAT_GAP)
	for i: int in cards.size():
		column.add_child(_card(cards[i], i, pick, true))
	return column


static func _card(card: Dictionary, index: int, pick: Callable, flat: bool) -> Button:
	var rune := str(card.get("kind", "")) == UpgradeSystem.RUNE
	var target := str(card.get("target", UpgradeSystem.ALL))
	var tower: Dictionary = GameDB.towers.get(target, {})
	var who := T.t("supply.all") if target == UpgradeSystem.ALL else T.data("tower", target, "name", str(tower.get("name", target)))
	var tone := HudUpgradeSheet.RUNE_CARD_COLOR if rune else Color.from_string(str(tower.get("color", "")), HudKit.GOLD_COLOR)
	var button := Button.new()
	button.custom_minimum_size = FLAT if flat else CARD
	button.focus_mode = Control.FOCUS_NONE
	button.accessibility_name = UpgradeSystem.card_name(card)
	button.pressed.connect(pick.bind(card))
	var wood := Color.WHITE.lerp(tone, TINT)
	for state: String in ["normal", "hover", "pressed"]:
		var light := UiTheme.PRESSED_TINT if state == "pressed" else (UiTheme.HOVER_TINT if state == "hover" else Color.WHITE)
		button.add_theme_stylebox_override(state, UiTheme.battle_skin("card", UiTheme.box(Color(0.08, 0.08, 0.12, 0.92), tone, 4, 14, 16), wood * light))
	button.draw.connect((_pane.bind(button, tone, _light(tone), FLAT_PANE, FLAT_CORNER)) if flat else _scene.bind(button, tone, _light(tone)))
	var art := Vector2.ONE * (FLAT_ART if flat else ART_HEIGHT)
	_picture(button, HudUpgradeSheet.picture_of(card), tone, Rect2(FLAT_PANE.get_center() - art * 0.5 if flat else Vector2((CARD.x - ART_HEIGHT) * 0.5, ART_TOP), art))
	var at := FLAT_TEXT if flat else Rect2(PAD, ART_FOOT + 8.0, CARD.x - PAD * 2.0, 0.0)
	var y := at.position.y
	var tag := _line(button, "%s · %s" % [T.t("supply.rune") if rune else T.t("supply.boost"), who], TAG_FONTS, Rect2(at.position.x, y, at.size.x, TAG_HEIGHT))
	tag.add_theme_color_override("font_color", tone.lightened(0.45))
	y += TAG_HEIGHT
	var title := _line(button, UpgradeSystem.card_name(card), FLAT_NAMES if flat else NAME_FONTS, Rect2(at.position.x, y, at.size.x, NAME_HEIGHT))
	y += NAME_HEIGHT + 4.0
	var desc := _line(button, UpgradeSystem.card_desc(card), FLAT_DESCS if flat else DESC_FONTS, Rect2(at.position.x, y, at.size.x, at.end.y - y if flat else DESC_HEIGHT), true)
	desc.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
	if flat:
		for line: Label in [tag, title, desc]:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if index == 0:
		_badge(button)
	button.ready.connect(_enter.bind(button, index))
	return button


## 그림 뒤의 창: 타워 색 빛과 빛살
static func _pane(card: Button, tone: Color, light: Texture2D, pane: Rect2, corner: int) -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = tone.darkened(0.72)
	back.set_corner_radius_all(corner)
	card.draw_style_box(back, pane)
	card.draw_texture_rect(light, pane, false)
	var rays := Vector2(RAYS.get_size())
	var cut := Vector2(rays.x, rays.x * pane.size.aspect() ** -1.0) * 0.72
	card.draw_texture_rect_region(RAYS, pane, Rect2((rays - cut) * 0.5, cut), Color(tone.lightened(0.55), RAY_SHARE))
	Trim._halo(card, pane.get_center().x, pane.end.y - 14.0, pane.size.x * 0.78, 44.0, Color(0.0, 0.0, 0.0, 0.7))


## 세운 카드: 그림 창과 그 아래 받침선
static func _scene(card: Button, tone: Color, light: Texture2D) -> void:
	var mid := CARD.x * 0.5
	_pane(card, tone, light, Rect2(INSET, INSET, CARD.x - INSET * 2.0, ART_FOOT + 4.0 - INSET), CORNER)
	for side: float in [-1.0, 1.0]:
		card.draw_line(Vector2(mid + side * 12.0, ART_FOOT + 4.0), Vector2(mid + side * 128.0, ART_FOOT + 4.0), Color(tone.lightened(0.3), 0.55), 2.0, true)
	Trim.stone(card, Vector2(mid, ART_FOOT + 4.0), Vector2(6, 7), tone.lightened(0.2))


## 가운데가 밝고 가장자리로 사라지는 타워 색 빛
static func _light(tone: Color) -> GradientTexture2D:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(tone.lightened(0.22), 0.95), Color(tone, 0.5), Color(tone, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var light := GradientTexture2D.new()
	light.gradient = fade
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.5)
	light.fill_to = Vector2(0.5, 1.08)
	light.width = 128
	light.height = 96
	return light


static func _picture(card: Button, texture: Texture2D, tone: Color, area: Rect2) -> void:
	var art: Control
	if texture != null:
		var picture := TextureRect.new()
		picture.texture = texture
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art = picture
	else:
		art = IconView.create("tower", area.size.x, tone)
	card.add_child(art)
	art.position = area.position
	art.size = area.size


static func _line(card: Button, text: String, sizes: Array[int], area: Rect2, wrap := false) -> Label:
	var line := HudKit.label(text, sizes[0])
	line.clip_text = true
	if wrap:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	card.add_child(line)
	line.position = area.position
	line.size = area.size
	line.ready.connect(func() -> void: BattlePage.fit_font(line, sizes, Vector2(area.size.x, area.size.y if wrap else 0.0)))
	return line


## 위 테두리에 걸친 「자동 선택」 패
static func _badge(card: Button) -> void:
	var badge := HudKit.label(T.t("supply.auto"), HudUpgradeSheet.CARD_TAG_FONT)
	var plate := UiTheme.box(HudKit.GOLD_COLOR, UiTheme.GOLD_DARK, 2, 4, 14)
	plate.content_margin_left = 16
	plate.content_margin_right = 16
	badge.add_theme_stylebox_override("normal", plate)
	badge.add_theme_color_override("font_color", UiTheme.INK)
	badge.add_theme_constant_override("outline_size", 0)
	card.add_child(badge)
	badge.set_anchors_preset(Control.PRESET_CENTER_TOP)
	badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	badge.offset_top = -14.0
	badge.offset_bottom = 18.0


## 왼쪽부터 차례로 떠오른다 (창이 전투를 멈춘 동안에도)
static func _enter(card: Button, index: int) -> void:
	card.modulate.a = 0.0
	card.pivot_offset = card.custom_minimum_size * 0.5
	card.scale = Vector2.ONE * 0.94
	var tween := card.create_tween().set_parallel().set_ignore_time_scale()
	tween.tween_property(card, "modulate:a", 1.0, RISE_SEC * 0.7).set_delay(index * STAGGER)
	tween.tween_property(card, "scale", Vector2.ONE, RISE_SEC).set_delay(index * STAGGER).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
