## 도감 · 타워 · 설정 · 가이드북이 놓이는 책 한 권 (그림 art/collection/album/book.png). 가로 = 화면 전체에 펼친 책 (collection_spread), 세로 = 그 책의 오른쪽 한 쪽 (lay_single, collection_leaf).
## 두 장의 너비가 달라도 접힌 자리가 fold 에 오도록, 장마다 가운데 빈 종이만 늘인다 (모서리 장식 · 책갈피는 제 비율).
extends Control

const BookArt := preload("res://game/app/pages/book_art.gd")
## 종이에 칠한 물감 · 금박 (tools/art/gen_album.py). 두께 · 검은 외곽선 · 그림자가 있는 것을 얹으면 종이와 따로 논다
const CRIMSON := preload("res://art/collection/album/dye_red.png")
const NAVY := preload("res://art/collection/album/dye_blue.png")
const SEPIA := preload("res://art/collection/album/dye_rest.png")
const TAB := preload("res://art/collection/album/dye_tab.png")
const TAB_OFF := preload("res://art/collection/album/dye_tab_off.png")
const LABEL := preload("res://art/collection/album/dye_label.png")
const SEALS := preload("res://art/collection/album/seals.png")
const PILL := preload("res://art/collection/album/dye_pill.png")
const TAG := preload("res://art/collection/album/dye_tag.png")
const TOKEN := preload("res://art/collection/album/dye_token.png")
const RAIL := preload("res://art/collection/album/dye_rail.png")
const THUMB := preload("res://art/collection/album/dye_thumb.png")
## 스크롤바가 차지하는 폭 · 홈과 손잡이의 굵기 · 손잡이의 가장 짧은 길이
const BAR := 18.0
const RAIL_WIDE := 5.0
const THUMB_WIDE := 13.0
const THUMB_LEAST := 40.0
const EMBLEM := preload("res://art/collection/album/dye_icons.png")
## 단추에 새기는 금니 문양
const GILT := preload("res://art/collection/album/dye_gilt.png")
const GILDED: Array[String] = ["enhance", "deploy", "gallery", "wings", "equip", "resonance", "chosen", "summon",
		"assemble", "recommend", "undo", "plan"]
const AURA := preload("res://art/ui/icons/aura.png")
const GILT_INK := preload("res://game/ui/gilt_ink.gdshader")
const PRINT := preload("res://game/app/pages/collection_print.gdshader")
const FIBRE := preload("res://art/collection/album/fibre.png")
const CELL := 128
const EMBLEMS: Array[String] = ["damage", "attack_interval", "attack_range", "pierce", "projectile_count", "projectile_speed",
		"max_hp", "move_speed", "collection.stats", "collection.skills", "collection.all", "collection.owned"]
## 책 그림에서 세로로 자르는 자리: 왼쪽 장(테 · 빈 종이 · 접힌 쪽) | 접힌 선 | 오른쪽 장
const CUTS: Array[float] = [0.0, 190.0, 560.0, 748.0, 936.0, 1306.0]
## 책 그림의 높이 (px). 파일은 VRAM 압축이 4의 배수를 원해 아래에 빈 두 줄을 더했다
const HIGH := 986.0
## 늘어나는 조각을 이보다 좁게 눌러 담지 않는다
const SQUEEZE := 0.45
## 책이 칸 밖으로 넘치는 폭: 표지 가장자리를 조금 잘라 종이를 넓게 쓴다
const BLEED := Vector2(10.0, 13.0)
## 글과 그림이 들어가는 자리: 위 · 아래 · 책 바깥쪽 · 접힌 쪽 여백
const TOP := 46.0
const BOTTOM := 60.0
const OUTER := 60.0
const RIGHT := 78.0
const INNER := 34.0
## 세로 화면 (한 쪽): 화면 왼쪽 밖으로 나가는 왼쪽 장의 폭 · 책을 칸에서 띄우는 만큼(왼쪽 · 위 · 오른쪽 · 아래)
const SPINE := 420.0
const SINGLE := Vector4(2.0, 14.0, 10.0, 14.0)
## 한 쪽의 여백 (왼쪽 · 위 · 오른쪽 · 아래) 과 그것을 잰 책의 높이. 책이 커지면 책장 두께와 금 모서리도 커지므로 함께 는다
const LEAF := Vector4(28.0, 45.0, 57.0, 62.0)
const LEAF_HIGH := 870.0
## 작은 삽화: 칸 둘레의 여백 · 아래 이름이 쓰는 높이
const PAD := 4.0
const CAPTION := 31.0
const INK := Color("4a2c17")
const FAINT := Color("8b6238")
const TONES := { "common": Color("7f8a99"), "rare": Color("2f7fd6"), "epic": Color("9546d8"), "legend": Color("ef8a17") }
const CREAM := Color("f8e6bf")

## 큰 그림을 인쇄한 자리 (테두리 없이 물감이 종이에 스민다)
var picture := Rect2()
## 오른쪽 장의 가름줄 (x = 왼쪽 끝, y = 높이, z = 오른쪽 끝). 위 = 고른 용사, 아래 = 모두
var divider := Vector3.ZERO
var fold := 0.0:
	set(value):
		fold = value
		queue_redraw()


## 세로 화면: 왼쪽 장은 화면 밖으로 나가고 책등이 왼쪽 가장자리에 걸린다 → 글과 그림이 들어가는 자리 (부모 좌표)
func lay_single(room: Vector2) -> Rect2:
	ShopSkin.pin(self, SINGLE.x - SPINE, SINGLE.y, -SINGLE.z, -SINGLE.w)
	fold = SPINE
	return single(room)


static func single(room: Vector2) -> Rect2:
	var k := room.y / LEAF_HIGH
	return Rect2(LEAF.x * k, LEAF.y * k, room.x - (LEAF.x + LEAF.z) * k, room.y - (LEAF.y + LEAF.w) * k)


## 가로 화면: 접힌 자리가 at 에 오는 펼친 책
func lay_open(at: float) -> void:
	ShopSkin.pin(self, 0, 0, 0, 0)
	fold = at


## 가름줄 (부모 좌표). 빈 값 = 없음
func rule(line: Vector3) -> void:
	divider = line - Vector3(offset_left, offset_top, offset_left) if line.y > 0.0 else Vector3.ZERO
	queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size).grow_individual(BLEED.x, BLEED.y, BLEED.x, BLEED.y)
	var book := BookArt.tex(BookArt.BOOK)
	var high := HIGH
	var k := area.size.y / high
	var ends := CUTS.duplicate()
	ends.append(float(book.get_width()))
	var spots: Array[float] = [area.position.x, area.position.x + CUTS[1] * k, fold - (CUTS[3] - CUTS[2]) * k, fold,
			fold + (CUTS[4] - CUTS[3]) * k, area.end.x - (float(ends[6]) - CUTS[5]) * k, area.end.x]
	for i: int in 6:
		var seat := Rect2(spots[i], area.position.y, spots[i + 1] - spots[i], area.size.y)
		var span := float(ends[i + 1]) - float(ends[i])
		if seat.size.x < span * k * SQUEEZE and i in [1, 4]:
			_melt(book, seat, float(ends[i]), float(ends[i + 1]), k)
		else:
			draw_texture_rect_region(book, seat, Rect2(float(ends[i]), 0, span, high))
	if divider.y > 0.0:
		_rule()


## 장이 좁아 눌러 담으면 종이 가장자리가 뭉개진다 → 왼쪽 조각을 이어 그리고 오른쪽 조각을 그 위에 서서히 겹친다
func _melt(book: Texture2D, seat: Rect2, from: float, to: float, k: float) -> void:
	var wide := seat.size.x / k
	var low := HIGH / book.get_height()
	draw_texture_rect_region(book, seat, Rect2(from, 0, wide, HIGH))
	var shape := PackedVector2Array([seat.position, Vector2(seat.end.x, seat.position.y), seat.end, Vector2(seat.position.x, seat.end.y)])
	var uv := PackedVector2Array([Vector2((to - wide) / book.get_width(), 0), Vector2(to / book.get_width(), 0), Vector2(to / book.get_width(), low), Vector2((to - wide) / book.get_width(), low)])
	draw_polygon(shape, PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)]), uv, book)


func _rule() -> void:
	var middle := (divider.x + divider.z) * 0.5
	for side: float in [-1.0, 1.0]:
		var near := Vector2(middle + side * 16.0, divider.y)
		var far := Vector2(divider.x if side < 0.0 else divider.z, divider.y)
		draw_polyline_colors(PackedVector2Array([near, far]), PackedColorArray([Color(FAINT, 0.9), Color(FAINT, 0.15)]), 1.6, true)
	for r: float in [6.5, 3.0]:
		var at := Vector2(middle, divider.y)
		draw_colored_polygon(PackedVector2Array([at - Vector2(0, r), at + Vector2(r, 0), at + Vector2(0, r), at - Vector2(r, 0)]), FAINT if r > 4.0 else CREAM)


## 책에 인쇄된 그림의 물감 (붓결 가장자리 · 종이결 · 접힌 그늘). soak = 스미는 폭, shade = 오른쪽 접힌 쪽의 그늘
static func ink_plate(soak: float, stray: float, shade_right := 0.0) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = PRINT
	paint.set_shader_parameter("fibre", FIBRE)
	paint.set_shader_parameter("soak", soak)
	paint.set_shader_parameter("stray", stray)
	paint.set_shader_parameter("fold_shade", shade_right)
	return paint


## 조각 그림을 칸에 맞춰 건다: 모서리는 제 비율(k)로 두고 가운데만 늘인다
static func piece(c: Control, tex: Texture2D, rect: Rect2, corner: Vector2, k: float, tone := Color.WHITE) -> void:
	var src := tex.get_size()
	var edge := (corner * k).min(rect.size * 0.5)
	var from_x: Array[float] = [0.0, corner.x, src.x - corner.x, src.x]
	var from_y: Array[float] = [0.0, corner.y, src.y - corner.y, src.y]
	var to_x: Array[float] = [rect.position.x, rect.position.x + edge.x, rect.end.x - edge.x, rect.end.x]
	var to_y: Array[float] = [rect.position.y, rect.position.y + edge.y, rect.end.y - edge.y, rect.end.y]
	for x: int in 3:
		for y: int in 3:
			var spot := Rect2(to_x[x], to_y[y], to_x[x + 1] - to_x[x], to_y[y + 1] - to_y[y])
			if spot.has_area():
				c.draw_texture_rect_region(tex, spot, Rect2(from_x[x], from_y[y], from_x[x + 1] - from_x[x], from_y[y + 1] - from_y[y]), tone)


static func seal(c: Control, rect: Rect2, grade: String) -> void:
	for i: int in 3:
		c.draw_circle(rect.get_center() + Vector2(0.5, 1.5), rect.size.x * (0.47 + i * 0.025), Color("2b14082a"), true, -1, true)
	c.draw_texture_rect_region(SEALS, rect, Rect2(TONES.keys().find(grade) * CELL, 0, CELL, CELL))


## 고른 칸: 가는 금색 선 하나와 종이에 번진 빛. 장식을 달면 작은 칸에서 인장 · 표와 부딪혀 지저분하다
static func gild(c: Control, rect: Rect2) -> void:
	for i: int in 4:
		c.draw_style_box(UiTheme.box(Color("e9a52a17"), Color.TRANSPARENT, 0, 0, 9 + i * 2), rect.grow(1.0 + i * 2.0))
	c.draw_style_box(UiTheme.box(Color("fff0bd66"), Color("c98a1d"), 2, 0, 8), rect)


## 탭 · 걸러 보기: 고른 것 = 남색 물감, 나머지 = 잉크 선만
static func strip(c: Control, rect: Rect2, on: bool, hover: bool) -> void:
	if hover and not on:
		c.draw_style_box(UiTheme.box(Color(FAINT, 0.12), Color.TRANSPARENT, 0, 0, 12), rect.grow(-3))
	piece(c, TAB if on else TAB_OFF, rect, Vector2(108, 60), rect.size.y / TAB.get_height(), Color(1.15, 1.15, 1.15) if hover and on else Color.WHITE)


## 펼치기 · 접기 단추: 꺾쇠 둘
static func arrow(c: Button, up: bool) -> void:
	strip(c, Rect2(Vector2.ZERO, c.size), not up, c.is_hovered())
	var at := c.size * 0.5
	var bend := -5.0 if up else 5.0
	for step: float in [-4.0, 4.0]:
		c.draw_polyline(PackedVector2Array([at + Vector2(-9, step - bend * 0.5), at + Vector2(0, step + bend * 0.5), at + Vector2(9, step - bend * 0.5)]), INK if up else Color("ffe9b8"), 3.0, true)


## 큰 단추: 물감 바탕에 금니 꽃줄. 쉬는 것(고른 용사 · 최대)은 갈색 잉크 선만
static func bar(c: Control, tex: Texture2D, rect: Rect2, down: bool, hover: bool) -> void:
	piece(c, tex, rect, Vector2(150, 62), rect.size.y / tex.get_height(),
			Color(0.82, 0.82, 0.82) if down else Color(1.13, 1.13, 1.13) if hover else Color.WHITE)


## 무기 표본: 잉크 선으로 그린 칸
static func specimen(c: Control, rect: Rect2) -> void:
	c.draw_style_box(UiTheme.box(Color(FAINT, 0.09), Color(FAINT, 0.4), 1, 0, 7), rect)


## 아직 비어 있는 칸: 옅은 잉크 자리와 책 문장
static func vacant(c: Control, rect: Rect2) -> void:
	c.draw_style_box(UiTheme.box(Color(FAINT, 0.05), Color(FAINT, 0.28), 1, 0, 7), rect.grow(-PAD))
	var side := rect.size.y * 0.42
	emblem(c, "collection.stats", Rect2(rect.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side), Color(0.85, 0.68, 0.48, 0.4))


## 알약 모양 조각의 판 (가격 · 비교 상대 · 이름판): 늘어나는 것은 가운데뿐
static func plate_box(tex: Texture2D, margin: Vector2, tone := Color.WHITE) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = tex
	box.texture_margin_left = margin.x
	box.texture_margin_right = margin.x
	box.texture_margin_top = margin.y
	box.texture_margin_bottom = margin.y
	box.modulate_color = tone
	return box


static func emblem(c: Control, id: String, rect: Rect2, tone := Color.WHITE) -> void:
	var i := EMBLEMS.find(id)
	if i >= 0:
		c.draw_texture_rect_region(EMBLEM, rect, Rect2(i % 4 * CELL, floorf(i / 4.0) * CELL, CELL, CELL), tone)


static func gilt(id: String) -> AtlasTexture:
	var i := GILDED.find(id)
	var cut := AtlasTexture.new()
	cut.atlas = GILT
	cut.region = Rect2(i % 4 * CELL, floorf(i / 4.0) * CELL, CELL, CELL)
	return cut


## 책의 스크롤바: 세피아 홈과 남색 물감 손잡이. 잡히는 자리는 엔진의 손잡이 계산 그대로다
static func dress_bar(rail: VScrollBar) -> void:
	rail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for key: String in ["scroll", "scroll_focus", "grabber", "grabber_highlight", "grabber_pressed"]:
		var empty := StyleBoxEmpty.new()
		if key.begins_with("grabber"):
			empty.content_margin_top = THUMB_LEAST * 0.5
			empty.content_margin_bottom = THUMB_LEAST * 0.5
		else:
			empty.content_margin_left = BAR
		rail.add_theme_stylebox_override(key, empty)
	rail.draw.connect(_draw_bar.bind(rail))


## 칸이 바뀌는 도중에 내용의 높이도 바뀌면 (화면을 돌리거나 창을 늘릴 때) 스크롤 길이가 옛 값으로 남는다: 끝까지 못 내려가거나 다 보이는데 막대가 남았다
## → 높이가 바뀔 때마다 다음 프레임에 한 번 더 잰다
static func keep_range(area: ScrollContainer, body: Control) -> void:
	body.minimum_size_changed.connect(func() -> void: area.queue_sort.call_deferred())


static func _draw_bar(rail: VScrollBar) -> void:
	var reach := rail.max_value - rail.min_value
	if reach <= 0.0 or rail.page >= reach:
		return
	var middle := rail.size.x - THUMB_WIDE * 0.5
	_upright(rail, RAIL, Rect2(middle - RAIL_WIDE * 0.5, 0, RAIL_WIDE, rail.size.y), Color.WHITE)
	var area := rail.size.y - THUMB_LEAST
	var thumb := Rect2(middle - THUMB_WIDE * 0.5, area * (rail.value - rail.min_value) / reach, THUMB_WIDE, area * rail.page / reach + THUMB_LEAST)
	var hover := Rect2(Vector2.ZERO, rail.size).has_point(rail.get_local_mouse_position())
	_upright(rail, THUMB, thumb, Color(1.2, 1.2, 1.2) if hover else Color.WHITE)


static func _upright(c: Control, tex: Texture2D, rect: Rect2, tone: Color) -> void:
	piece(c, tex, rect, Vector2(tex.get_width() * 0.5, tex.get_width() * 0.85), rect.size.x / tex.get_width(), tone)


## 문양만 있는 작은 단추 (날개)
static func token(b: Button, id: String) -> void:
	var mode := b.get_draw_mode()
	var tone := Color(0.8, 0.8, 0.8) if mode == BaseButton.DRAW_PRESSED else Color(1.15, 1.15, 1.15) if mode == BaseButton.DRAW_HOVER else Color.WHITE
	b.draw_texture_rect(TOKEN, Rect2(Vector2.ZERO, b.size), false, tone)
	var side := b.size.y * 0.78
	b.draw_texture_rect((AURA as Texture2D) if id == "aura" else (gilt(id) as Texture2D), Rect2((b.size - Vector2.ONE * side) * 0.5, Vector2.ONE * side), false, tone)


## 그림 위의 작은 표: 출전 · 장착 = 붉은 물감, 강화 단계 = 남색 물감
static func label_box(tex: Texture2D, side: float, tail: float) -> StyleBoxTexture:
	var box := plate_box(tex, Vector2.ZERO)
	box.content_margin_left = side
	box.content_margin_right = tail
	box.content_margin_top = 1.0
	box.content_margin_bottom = 1.0
	return box
