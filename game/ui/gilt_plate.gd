## 결과 창의 손그림 판 (art/ui/battle · tools/art/gen_supply.py): 버튼 · 기록 칸 · 합계 칸 · 제목 띠 · 보상 머리글.
## name = 안쪽이 빈 테 (gilt_frame 가 결과 색 바탕을 깔고 얹는다). 원화의 양 끝(잎사귀)은 배율만 바꿔 그대로 두고 가운데만 늘인다. 버튼은 누르면 들어갔다 튀어 오르고, 주요 버튼에는 가끔 빛이 지나간다.
extends RefCounted

const Trim := preload("res://game/ui/side_trim.gd")
const FINISH := preload("res://game/ui/gilt_plate.gdshader")
const GEMS := preload("res://game/ui/gilt_rails.gdshader")
const FOOT := preload("res://art/ui/battle/result_foot.png")
const SKINS := {
	"gold": preload("res://art/ui/battle/btn_gold.png"), "blue": preload("res://art/ui/battle/btn_blue.png"),
	"teal": preload("res://art/ui/battle/btn_teal.png"), "ruby": preload("res://art/ui/battle/btn_ruby.png"),
	"stat": preload("res://art/ui/battle/plaque_stat.png"), "total": preload("res://art/ui/battle/plaque_total.png"),
	"key_gold": preload("res://art/ui/battle/key_gold.png"), "key_blue": preload("res://art/ui/battle/key_blue.png"),
	"key_ruby": preload("res://art/ui/battle/key_ruby.png"),
	"name": preload("res://art/ui/battle/plaque_name.png"), "head": preload("res://art/ui/battle/plaque_title.png"),
}
const ICONS := {
	"time": preload("res://art/ui/battle/icon_time.png"), "kills": preload("res://art/ui/battle/icon_kills.png"),
	"stone": preload("res://art/ui/battle/icon_stone.png"), "echo": preload("res://art/ui/battle/icon_echo.png"),
	"gold": preload("res://art/ui/icons/coin.png"), "tower": preload("res://art/ui/icons/tower.png"),
}
const MARKS := {
	"play": preload("res://art/ui/battle/mark_play.png"), "retry": preload("res://art/ui/battle/mark_retry.png"),
	"home": preload("res://art/ui/battle/mark_home.png"), "ad": preload("res://art/ui/battle/mark_ad.png"),
	"gift": preload("res://art/ui/battle/mark_gift.png"), "ready": preload("res://art/ui/battle/mark_ready.png"),
	"camp": preload("res://art/ui/battle/mark_camp.png"),
}
## 굽기의 MIDDLE(늘어날 가운데 폭)과 둘레 여백 중 잘라 낼 만큼
const MIDDLE := 24.0
const EDGE := 6.0
const STAT_SCALE := 0.29
## 작은 판의 모서리 잎사귀가 차지하는 폭 (높이의 배수)
const KEY_LEAF := 0.2
const GOLD := Color("ffdc86")
const IVORY := Color("fff6dd")
const PALE := Color("cbd9f2")
## 금 단추의 바탕을 잎사귀보다 밝게 띄우는 정도
const SUNNY := { "gold": 0.46, "key_gold": 0.5 }
const NIGHT := Color("060b1f")
const BROWN := Color("4a1d05")
const TILE_HEIGHT := 84.0
const TILE_ICON := 50.0
const TILE_PAD := 15.0
const TILE_GAP := 10
const HEAD_HEIGHT := 44.0
const HEAD_GAP := 6


## 판 하나를 r 에 그린다. scale = 0 이면 높이에 맞춘 배율(가로만 늘어남), 아니면 그 배율로 네 모서리를 지킨다(위아래로도 늘어남)
static func paint(c: Control, skin: String, r: Rect2, scale := 0.0) -> void:
	if skin.is_empty():
		return
	var tex: Texture2D = SKINS[skin]
	var source := Rect2(Vector2.ZERO, tex.get_size()).grow(-EDGE)
	var margin := Vector2((source.size.x - MIDDLE) * 0.5, source.size.y * 0.5 - 1.0)
	var k := scale if scale > 0.0 else r.size.y / source.size.y
	k = minf(k, minf(r.size.x / (margin.x * 2.0 + MIDDLE), r.size.y / source.size.y))
	if k <= 0.0:
		return
	c.draw_set_transform(r.position, 0.0, Vector2.ONE * k)
	RenderingServer.canvas_item_add_nine_patch(c.get_canvas_item(), Rect2(Vector2.ZERO, r.size / k), source, tex.get_rid(), margin, margin)
	c.draw_set_transform(Vector2.ZERO)


static func finish(sweep: float, phase: float) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = FINISH
	out.set_shader_parameter("sweep", sweep)
	out.set_shader_parameter("phase", phase)
	return out


static func _layer(parent: Control) -> Control:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.show_behind_parent = true
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return layer


## 단추에 손그림 판을 깐다: 가리키면 밝아지고, 누르면 들어갔다 튀어 오르고, 못 누르면 빛이 죽는다. sweep = 지나가는 빛, phase = 다른 단추와 엇갈리게.
## skin 은 이름이거나, 그릴 때마다 이름을 알려 주는 함수 (켜짐 · 꺼짐이 바뀌는 탭)
static func dress(b: Button, skin: Variant, sweep := 0.0, phase := 0.0) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var layer := _layer(b)
	var look := finish(sweep, phase)
	layer.material = look
	layer.draw.connect(func() -> void:
		var now := str((skin as Callable).call()) if skin is Callable else str(skin)
		paint(layer, now, Rect2(Vector2.ZERO, layer.size))
		look.set_shader_parameter("sunny", SUNNY.get(now, 0.0))
		look.set_shader_parameter("calm", 1.0 if now == "key_blue" else 0.0)
		look.set_shader_parameter("leaf", layer.size.y * (KEY_LEAF if now.begins_with("key_") else Press.LEAF) / maxf(1.0, layer.size.x)))
	b.draw.connect(func() -> void:
		layer.queue_redraw()
		look.set_shader_parameter("grey", 0.86 if b.disabled else 0.0)
		look.set_shader_parameter("lift", -1.4 if b.is_pressed() and not b.disabled else (0.8 if b.is_hovered() else 0.0)))
	b.button_down.connect(_spring.bind(b, 0.955, 0.05, Tween.TRANS_QUAD))
	b.button_up.connect(_spring.bind(b, 1.0, 0.26, Tween.TRANS_BACK))


static func _spring(b: Button, goal: float, sec: float, curve: Tween.TransitionType) -> void:
	b.pivot_offset = b.size * 0.5
	var old: Tween = b.get_meta("spring") if b.has_meta("spring") else null
	if old != null:
		old.kill()
	var tw := b.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
	tw.tween_property(b, "scale", Vector2.ONE * goal, sec).set_trans(curve).set_ease(Tween.EASE_OUT)
	b.set_meta("spring", tw)


## 결과 창의 단추: 그림(mark = MARKS, 없으면 "")과 글을 한 덩어리로 가운데에. 글은 그림자까지 직접 그린다
class Press extends Button:
	## 그림 크기 (글 크기의 배수) · 글과의 사이
	const ICON := 1.24
	const GAP := 7.0
	## 양 끝 잎사귀가 차지하는 폭 (높이의 배수)
	const LEAF := 0.71
	var gold := false
	var mark := ""
	## 좁아서 그림을 뺐는지 (even)
	var bare := false

	func _init(caption: String, bright: bool, symbol := "", height := 88.0) -> void:
		text = caption
		gold = bright
		mark = symbol
		clip_text = true
		focus_mode = Control.FOCUS_NONE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = height
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color", "font_outline_color"]:
			add_theme_color_override(state, Color.TRANSPARENT)
		pressed.connect(func() -> void: Sfx.play("click"))

	func skin() -> String:
		return "gold" if gold else "blue"

	## 열린 채로 글과 색을 바꾼다
	func say(caption: String, bright: bool) -> void:
		text = caption
		gold = bright
		queue_redraw()

	## 글이 들어갈 자리: 잎사귀 사이
	func room() -> float:
		return size.x - custom_minimum_size.y * LEAF * 2.0

	## 그림과 글이 px 크기로 들어가는지
	func holds(px: int, with_mark: bool) -> bool:
		return _wide(px) + (px * ICON + GAP if with_mark and mark != "" else 0.0) <= room()

	func _wide(px: int) -> float:
		return get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

	func _draw() -> void:
		var font := get_theme_font("font")
		var px := get_theme_font_size("font_size")
		var side := roundf(px * ICON)
		var lead := side + GAP if mark != "" and not bare else 0.0
		var x := roundf((size.x - _wide(px) - lead) * 0.5)
		var mid := size.y * 0.5 - 1.0
		var dim := 0.55 if disabled else 1.0
		if lead > 0.0:
			draw_texture_rect(MARKS[mark], Rect2(x, roundf(mid - side * 0.5), side, side), false, Color(dim, dim, dim))
		var base := Vector2(x + lead, roundf(mid + (font.get_ascent(px) - font.get_descent(px)) * 0.5))
		Trim.lettering(self, font, base, text, px, gold, disabled)


static func key(caption: String, bright: bool, mark := "", height := 88.0) -> Press:
	var b := Press.new(caption, bright, mark, height)
	dress(b, b.skin, 1.0 if bright else 0.0)
	return b


## 되돌릴 수 없는 일의 붉은 단추 (레이드에서 나가기)
static func warn(caption: String, height := 88.0) -> Press:
	var b := Press.new(caption, false, "", height)
	dress(b, "ruby")
	return b


## 나란한 단추들의 글 크기를 맞춘다: 모두 들어가는 가장 큰 크기. small 보다 작아져야 하면 그림을 함께 뺀다
static func even(keys: Array[Button], most: int, small: int, least: int) -> void:
	if keys.any(func(b: Press) -> bool: return b.room() <= 0.0):
		return
	for with_mark: bool in [true, false]:
		for px: int in range(most, (small if with_mark else least) - 1, -1):
			if keys.all(func(b: Press) -> bool: return b.holds(px, with_mark)) or (not with_mark and px == least):
				for b: Press in keys:
					b.bare = not with_mark
					b.add_theme_font_size_override("font_size", px)
				return


## 숫자 칸 판 (skin = stat · total). 안쪽 여백은 pad
static func board(skin: String, pad: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	var inner := StyleBoxEmpty.new()
	inner.content_margin_left = pad.x
	inner.content_margin_right = pad.x
	inner.content_margin_top = pad.y
	inner.content_margin_bottom = pad.y
	panel.add_theme_stylebox_override("panel", inner)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.draw.connect(func() -> void: paint(panel, skin, Rect2(Vector2.ZERO, panel.size), STAT_SCALE if skin == "stat" else 0.0))
	return panel


## 기록 칸: 칸마다 { icon, title, value, ink(값의 색, 없으면 상아색) }. width = 전체 폭 (글은 칸에 들어가는 크기로). stacked = 위아래로
static func tiles(width: float, cells: Array[Dictionary], stacked := false) -> BoxContainer:
	var row := BoxContainer.new()
	row.vertical = stacked
	row.add_theme_constant_override("separation", TILE_GAP)
	var room := (width if stacked else (width - TILE_GAP * (cells.size() - 1)) / cells.size()) - TILE_PAD * 2.0 - TILE_ICON - 8.0
	for i: int in cells.size():
		var cell := board("stat", Vector2(TILE_PAD, 6))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size.y = TILE_HEIGHT
		row.add_child(cell)
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 8)
		cell.add_child(line)
		var icon := picture(ICONS[str(cells[i]["icon"])], Vector2.ONE * TILE_ICON)
		line.add_child(icon)
		_arrive(icon, 0.12 + 0.09 * i)
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", -3)
		line.add_child(words)
		words.add_child(_word(str(cells[i]["value"]), 35, 26, room, cells[i].get("ink", IVORY)))
		words.add_child(_word(str(cells[i]["title"]), 20, 15, room, PALE))
	return row


static func _word(text: String, most: int, least: int, room: float, ink: Color) -> Label:
	var label := HudKit.label(text, most)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_outline_color", Color(NIGHT, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	label.ready.connect(func() -> void:
		var font := label.get_theme_font("font")
		var px := most
		while px > least and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			px -= 1
		label.add_theme_font_size_override("font_size", px))
	return label


static func picture(tex: Texture2D, box: Vector2) -> TextureRect:
	var view := TextureRect.new()
	view.texture = tex
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size = box
	view.pivot_offset = box * 0.5
	view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view


## 그림이 제자리에서 톡 튀어나온다
static func _arrive(view: Control, delay: float) -> void:
	view.ready.connect(func() -> void:
		var tw := view.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
		tw.tween_interval(delay)
		tw.tween_property(view, "scale", Vector2.ONE, 0.32).from(Vector2.ONE * 1.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


## 보상 머리글: 잎사귀 띠 안의 글과 양쪽으로 사라지는 금선 (선 · 글 · 선)
static func heading(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", HEAD_GAP)
	row.custom_minimum_size.y = HEAD_HEIGHT
	for side: int in [-1, 0, 1]:
		if side == 0:
			row.add_child(_caption(text))
			continue
		var line := Control.new()
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.draw.connect(_rail.bind(line, side))
		row.add_child(line)
	return row


static func _caption(text: String) -> Label:
	var label := HudKit.label(text, 22)
	label.add_theme_color_override("font_color", GOLD)
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = 94
	pad.content_margin_right = 94
	label.add_theme_stylebox_override("normal", pad)
	label.size_flags_vertical = Control.SIZE_FILL
	var layer := _layer(label)
	var tint := ShaderMaterial.new()
	tint.shader = GEMS
	tint.set_shader_parameter("accent", GOLD)
	layer.material = tint
	layer.draw.connect(func() -> void: paint(layer, "head", Rect2(0, (layer.size.y - HEAD_HEIGHT) * 0.5, layer.size.x, HEAD_HEIGHT)))
	return label


static func _rail(line: Control, side: int) -> void:
	var y := roundf(line.size.y * 0.5) + 1.0
	var near := line.size.x + HEAD_GAP + 2.0 if side < 0 else -HEAD_GAP - 2.0
	var far := 0.0 if side < 0 else line.size.x
	for step: int in 2:
		var ink := Color(GOLD, 0.75) if step == 0 else Color(NIGHT, 0.6)
		line.draw_polygon(PackedVector2Array([Vector2(near, y + step * 2), Vector2(far, y + step * 2), Vector2(far, y + 2 + step * 2), Vector2(near, y + 2 + step * 2)]),
				PackedColorArray([ink, Color(ink, 0), Color(ink, 0), ink]))


## 보상 한 줄의 바탕: 가운데만 살짝 어둡고 양 끝으로 사라진다 + 밑줄
static func strip(panel: PanelContainer) -> void:
	panel.draw.connect(func() -> void:
		var w := panel.size.x
		var h := panel.size.y
		fade(panel, Rect2(0, 0, w, h - 2), Color(NIGHT, 0.5))
		fade(panel, Rect2(0, h - 2, w, 1.5), Color(GOLD, 0.55)))


## 가운데에서 양 끝으로 사라지는 띠
static func fade(c: Control, r: Rect2, ink: Color) -> void:
	var clear := Color(ink, 0)
	var down := Vector2(0, r.size.y)
	var stops: Array[float] = [0.0, 0.25, 0.75, 1.0]
	for i: int in 3:
		var from := r.position + Vector2(r.size.x * stops[i], 0)
		var to := r.position + Vector2(r.size.x * stops[i + 1], 0)
		var a := clear if i == 0 else ink
		var b := clear if i == 2 else ink
		c.draw_polygon(PackedVector2Array([from, to, to + down, from + down]), PackedColorArray([a, b, b, a]))


## 보물 상자 뒤의 빛과 양옆으로 뻗는 잎사귀
static func pedestal(chest: Control) -> void:
	var layer := _layer(chest)
	layer.draw.connect(func() -> void:
		var mid := layer.size * 0.5
		Trim._halo(layer, mid.x, mid.y, 290, 126, Color("ffae366b"))
		var span := Vector2(FOOT.get_size()) * 0.6
		layer.draw_texture_rect(FOOT, Rect2(mid + Vector2(-span.x * 0.5, layer.size.y * 0.26 - span.y * 0.5), span), false))
