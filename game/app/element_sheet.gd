## 「속성표」 창 (docs/DESIGN_ELEMENTS.md). 고리에 놓인 메달을 누르면 무엇에 강하고 약한지 화살표와 속성 카드로 보인다.
## 표(elements)를 읽어 그리므로 속성이 늘면 메달도 저절로 는다. 장갑 상성은 여기 적지 않는다 — 전투의 화살표와 「팅!」 이 알려 준다.
class_name ElementSheet
extends ColorRect

const Opt := preload("res://game/ui/option_skin.gd")
## 큰 그림 두 장(10MB)은 창을 열 때 읽는다: 상수로 두면 창을 안 열어도, 전투에서도 늘 메모리에 있다
const BOARD := "res://art/elements/board.jpg"
const CARD := "res://art/elements/card.png"
const LIST_HEIGHT := 1010.0
const CHART := 600.0
## 가로 화면: 창을 넓혀 속성표와 카드를 나란히
const WIDE_FRAME := 1130.0
const WIDE_CHART := 486.0
## 판 그림에서 메달이 앉는 띠의 반지름 (판 너비의 몫) · 메달 크기
const RING := 0.437
const MEDAL := 84.0
const SMALL := 40.0
const GOOD := Color("7dff8e")
const BAD := Color("ff7c70")
const FAINT := Color("ffe1a02e")
const CARD_SIZE := Vector2(228.0, 311.0)
## 카드 그림에서 둥근 자리의 가운데 높이와 메달 크기 (카드 크기의 몫)
const CARD_SEAT := 0.284
const CARD_MEDAL := 0.56
const LORE_PAD := 26.0
const FOE_PX := 50.0

var picked := ""
var _board := load(BOARD) as Texture2D
var _order: Array[String] = []
var _chart: Control
var _wide := false
var _list: VBoxContainer
var _space: Opt.SideSkin.Space
var _span := CHART
var _medals: Dictionary = {}
var _detail: HBoxContainer
var _page: Control


func _ready() -> void:
	var outer := Opt.mount(self, "elements", T.t("element.title"))
	_list = Opt.scroll(outer, LIST_HEIGHT)
	_order.assign(GameDB.elements.keys())
	_order.sort_custom(func(a: String, b: String) -> bool: return int(GameDB.elements[a]["order"]) < int(GameDB.elements[b]["order"]))
	picked = _order[0]
	_space = outer.get_meta("space")
	_space.fitted.connect(_fit)
	_build()
	_fit()


## 화면을 돌리면 그 모양에 맞춰 다시 짓는다 (고른 속성은 그대로)
func _fit() -> void:
	var on := ScreenMode.landscape(self) and _space.room.x >= WIDE_FRAME
	if on != _wide:
		_wide = on
		(get_meta("side_frame") as Control).custom_minimum_size.x = WIDE_FRAME if on else Opt.SideSkin.WIDTH
		_build()


func _build() -> void:
	if _page != null:
		_list.remove_child(_page)
		_page.queue_free()
	_span = WIDE_CHART if _wide else CHART
	_medals.clear()
	_chart = Control.new()
	_detail = HBoxContainer.new()
	_page = _element_page()
	_list.add_child(_page)
	pick(picked)


## 속성 하나를 고른다: 고리의 화살표와 아래 카드가 그 속성의 것으로 바뀐다
func pick(id: String) -> void:
	if not GameDB.elements.has(id):
		return
	picked = id
	for other: String in _medals:
		var medal: Button = _medals[other]
		var near := other == id or other in Affinity.beats(id) or id in Affinity.beats(other)
		medal.modulate = Color.WHITE if near else Color(0.62, 0.64, 0.74)
		medal.scale = Vector2.ONE * (1.16 if other == id else 1.0)
	_chart.queue_redraw()
	_fill_detail()


func _element_page() -> Control:
	var page := BoxContainer.new()
	page.vertical = not _wide
	page.add_theme_constant_override("separation", 12)
	_chart.custom_minimum_size = Vector2(_span, _span)
	_chart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chart.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_chart.draw.connect(_draw_chart)
	page.add_child(_chart)
	for id: String in _order:
		var medal := Button.new()
		medal.flat = true
		medal.focus_mode = Control.FOCUS_NONE
		medal.size = Vector2.ONE * MEDAL * _span / CHART
		medal.position = _seat(id) - medal.size * 0.5
		medal.pivot_offset = medal.size * 0.5
		medal.accessibility_name = Affinity.name_of(id)
		var art := ElementMedal.new(id)
		medal.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		medal.pressed.connect(func() -> void:
			Sfx.play("click")
			pick(id))
		_chart.add_child(medal)
		_medals[id] = medal
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 12)
	page.add_child(side)
	var plate := Opt.Plate.new(12)
	side.add_child(plate)
	_detail.custom_minimum_size.y = CARD_SIZE.y
	_detail.add_theme_constant_override("separation", 14)
	plate.add_child(_detail)
	var help := UiTheme.label(Guide.keep(T.t("element.help", ["%.1f" % float(GameDB.bal("elements.strong", 1.0))])), 21, Opt.ICE)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(help)
	return page


func _seat(id: String) -> Vector2:
	return Vector2.ONE * _span * 0.5 + Vector2.UP.rotated(TAU * _order.find(id) / _order.size()) * _span * RING


func _draw_chart() -> void:
	_chart.draw_texture_rect(_board, Rect2(Vector2.ZERO, Vector2.ONE * _span), false)
	for id: String in _order:
		for prey: String in Affinity.beats(id):
			if id != picked and prey != picked:
				_arrow(id, prey, FAINT, 2.5)
	for id: String in _order:
		if picked in Affinity.beats(id):
			_arrow(id, picked, BAD, 6.0)
	for prey: String in Affinity.beats(picked):
		_arrow(picked, prey, GOOD, 7.0)


## 이기는 쪽에서 지는 쪽으로 휘는 화살표. 이웃끼리는 곧게, 건너편으로 갈수록 가운데로 휜다
func _arrow(from: String, to: String, tint: Color, width: float) -> void:
	var a := _seat(from)
	var b := _seat(to)
	var mid := Vector2.ONE * _span * 0.5
	var bend := (a + b) * 0.5
	bend = bend.lerp(mid, clampf(a.distance_to(b) / _span, 0.0, 0.5))
	var line := PackedVector2Array()
	for i: int in 41:
		var t := i / 40.0
		var p := a.lerp(bend, t).lerp(bend.lerp(b, t), t)
		if p.distance_to(a) > MEDAL * 0.54 * _span / CHART and p.distance_to(b) > MEDAL * 0.62 * _span / CHART:
			line.append(p)
	if line.size() < 2:
		return
	var tip := line[line.size() - 1]
	var way := (tip - line[line.size() - 2]).normalized()
	_chart.draw_polyline(line, tint, width, true)
	var head := width * 1.9 + 5.0
	_chart.draw_colored_polygon(PackedVector2Array([tip + way * head, tip + way.orthogonal() * head * 0.72, tip - way.orthogonal() * head * 0.72]), tint)


func _fill_detail() -> void:
	for old: Node in _detail.get_children():
		_detail.remove_child(old)
		old.queue_free()
	_detail.add_child(card(picked))
	var says := VBoxContainer.new()
	says.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	says.alignment = BoxContainer.ALIGNMENT_CENTER
	says.add_theme_constant_override("separation", 5)
	_detail.add_child(says)
	says.add_child(_head("element.beats", GOOD))
	for prey: String in Affinity.beats(picked):
		says.add_child(_relation(prey, "element.%s.over.%s" % [picked, prey]))
	says.add_child(_head("element.loses", BAD))
	for foe: String in Affinity.losses(picked):
		says.add_child(_relation(foe, ""))
	var foes := HFlowContainer.new()
	for art: String in _foes_of(picked):
		foes.add_child(_picture(art, FOE_PX))
	if foes.get_child_count() > 0:
		says.add_child(_head("element.foes", Opt.ICE))
		says.add_child(foes)


## 속성 카드: 금테 카드 + 메달 + 이름 + 한 줄 이야기
static func card(id: String) -> Control:
	var face := Control.new()
	face.custom_minimum_size = CARD_SIZE
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frame := _picture_of(load(CARD) as Texture2D, 0.0)
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	face.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var px := CARD_SIZE.x * CARD_MEDAL
	var medal := ElementMedal.new(id, px)
	face.add_child(medal)
	medal.position = Vector2(CARD_SIZE.x * 0.5 - px * 0.5, CARD_SIZE.y * CARD_SEAT - px * 0.5)
	var title := UiTheme.label(Affinity.name_of(id), 32, Affinity.color(id).lightened(0.2))
	ShopSkin.place(face, title, 20, 150, -20, 192, Rect2(0, 0, 1, 0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lore := UiTheme.label(T.t("element.%s.lore" % id), 18, Opt.IVORY)
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lore.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ShopSkin.place(face, lore, LORE_PAD, 192, -LORE_PAD, 282, Rect2(0, 0, 1, 0))
	lore.text = _by_words(lore.text, UiTheme.font_for(TranslationServer.get_locale()), 18, CARD_SIZE.x - LORE_PAD * 2.0)
	return face


## 한글은 글자마다 줄이 끊기므로 띄어쓰기에서 줄을 나눈다 (띄어쓰기가 없는 언어는 이름표가 나눈다)
static func _by_words(text: String, font: Font, px: int, room: float) -> String:
	var out := ""
	var line := ""
	for word: String in text.split(" "):
		var longer := word if line == "" else line + " " + word
		if line != "" and font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			out += line + "\n"
			longer = word
		line = longer
	return out + line


func _head(key: String, tint: Color) -> Label:
	var label := UiTheme.label(T.t(key), 20, tint)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label


## 메달 · 이름 · 이기는 까닭 한 줄. 누르면 그 속성으로 간다
func _relation(id: String, why: String) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.add_child(ElementMedal.new(id, SMALL))
	var name_label := UiTheme.label(Affinity.name_of(id), 23, Opt.IVORY)
	line.add_child(name_label)
	if why != "":
		var reason := UiTheme.label(T.t(why), 19, Opt.ICE)
		reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reason.clip_text = true
		line.add_child(reason)
	return line


## 그 속성인 몬스터들의 그림
static func _foes_of(element: String) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in GameDB.monsters:
		if str(GameDB.monsters[id].get("element", "")) == element:
			out.append("res://art/sprites/%s/frame_00.png" % id)
	for id: String in GameDB.frost_foes:
		if str(GameDB.frost_foes[id].get("element", "")) == element:
			out.append("res://art/sprites/%s/frame_00.png" % GameDB.FROST.folder(id))
	return out


static func _picture(path: String, px: float) -> TextureRect:
	return _picture_of(load(path) as Texture2D if ResourceLoader.exists(path) else null, px)


static func _picture_of(art: Texture2D, px: float) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = art
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.custom_minimum_size = Vector2(px, px)
	return pic
