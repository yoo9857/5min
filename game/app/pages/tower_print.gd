## 타워 책에 인쇄하는 것들: 탭 · 이름표 · 부품 카드 · 조합 카드. 모두 종이에 칠한 물감과 잉크 (docs/DESIGN.md 「가로 화면」).
extends RefCounted

const Album := preload("res://game/app/pages/collection_album.gd")
const Forge := preload("res://game/app/pages/tower_skin.gd")
const UP := Color("006253")
const DOWN := Color("b32922")
const BRIGHT := Color("ffe9b8")
const NAVY := Color("27406b")
const CAPTION := 25.0
## 작은 부품 그림 한 장 (tools/art/gen_album.py parts): 위 절반 = 채색, 아래 절반 = 도면의 잉크 그림. 칸의 차례 = parts.json
const BookArt := preload("res://game/app/pages/book_art.gd")
const PART := 144
const PART_COLUMNS := 8


## 잉크 선 탭. 켜면 남색 물감 (press)
static func tab(caption: String, px: int, sound: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.accessibility_name = caption
	b.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(b, sound)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var word := ShopSkin.text(caption, px, Album.INK, HORIZONTAL_ALIGNMENT_CENTER)
	word.add_theme_constant_override("outline_size", 0)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(b, word, 14, 0, -14, 0)
	ShopSkin.fit(word, px, 13)
	b.set_meta("word", word)
	b.set_meta("px", px)
	b.draw.connect(func() -> void:
		Album.strip(b, Rect2(Vector2.ZERO, b.size), b.get_meta("on", false), b.is_hovered() and not b.disabled))
	return b


static func press(b: Button, on: bool) -> void:
	b.set_meta("on", on)
	var word: Label = b.get_meta("word")
	word.add_theme_color_override("font_color", BRIGHT if on else Color(Album.FAINT, 0.55) if b.disabled else Album.INK)
	b.queue_redraw()


static func retitle(b: Button, caption: String) -> void:
	var label: Label = b.get_meta("word")
	label.text = caption
	b.accessibility_name = caption
	ShopSkin.fit_now(label, int(b.get_meta("px")), 13)


## 부품의 작은 그림 (plan = 아직 없는 부품의 잉크 그림)
static func part_picture(art_id: String, plan := false) -> AtlasTexture:
	var key := art_id + ("#" if plan else "")
	if not BookArt.cuts.has(key):
		var sheet := BookArt.tex(BookArt.PARTS)
		var i := TowerArt.meta().keys().find(art_id)
		var cut := AtlasTexture.new()
		cut.atlas = sheet
		cut.region = Rect2(i % PART_COLUMNS * PART, floorf(float(i) / PART_COLUMNS) * PART + (sheet.get_height() * 0.5 if plan else 0.0), PART, PART)
		BookArt.cuts[key] = cut
	return BookArt.cuts[key]


static func ink(caption: String, px: int, tone := Album.INK, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := ShopSkin.text(caption, px, tone, alignment)
	label.add_theme_constant_override("outline_size", 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## 글과 크기를 함께 바꾼다
static func write(label: Label, caption: String, px: int, least := 13) -> void:
	label.text = caption
	ShopSkin.fit_now(label, px, least)


## 어두운 판의 이름표들(Forge.tag)을 종이 위의 잉크 이름표로
static func reprint(box: Container) -> void:
	for node: Node in box.get_children():
		var tag := node as Label
		if tag == null or tag.has_meta("paper"):
			continue
		tag.set_meta("paper", true)
		var tone := tag.get_theme_color("font_color")
		var was := tag.get_theme_stylebox("normal")
		var plate := UiTheme.box(Color(Album.FAINT, 0.07), Color(Album.FAINT, 0.45), 1, 0, 7)
		for side: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			plate.set_content_margin(side, was.get_margin(side))
		plate.content_margin_left += 2.0
		plate.content_margin_right += 3.0
		tag.add_theme_stylebox_override("normal", plate)
		tag.add_theme_color_override("font_color", tone.lerp(Album.INK, 0.72) if tone.v > 0.6 else tone)
		tag.add_theme_constant_override("outline_size", 0)


## 이름표 줄이 자리보다 길면 (특성이 많은 조합 · 긴 영어) 두 줄로 꺾지 않고 통째로 줄인다
static func squeeze(row: HBoxContainer, room: float) -> void:
	var need := row.get_combined_minimum_size().x
	row.size.x = need
	row.pivot_offset = Vector2(0, row.size.y * 0.5)
	row.scale = Vector2.ONE * minf(1.0, room / maxf(1.0, need))


static func say(c: Control, value: String, box: Rect2, px: int, tone: Color, alignment := HORIZONTAL_ALIGNMENT_CENTER, least := 12) -> void:
	var font := c.get_theme_default_font()
	while px > least and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > box.size.x:
		px -= 1
	var line := box.get_center().y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	c.draw_string(font, Vector2(box.position.x, line).round(), value, alignment, box.size.x, px, tone)


## 부품 카드의 그림 자리: 왼쪽. 오른쪽은 증감 · 봉인이 쓴다 (겹치면 숫자가 안 읽힌다). 세로로 긴 카드(4:3)는 증감 아래를 넓게 쓴다
static func art_room(cell: Vector2) -> Rect2:
	if cell.y - CAPTION > cell.x:
		return Rect2(Album.PAD + 3.0, Album.PAD + 23.0, cell.x - Album.PAD * 2.0 - 25.0, cell.y - Album.PAD - CAPTION - 27.0)
	var side := clampf(cell.x * 0.36, 36.0, 52.0)
	return Rect2(Album.PAD + 4.0, Album.PAD + 2.0, cell.x - Album.PAD * 2.0 - side - 4.0, cell.y - Album.PAD - CAPTION - 4.0)


## 부품 카드: 가진 것은 채색, 아직 없는 것은 도면의 잉크 그림 (tower_draft 의 매달린 부품과 같은 말). 오른쪽 위 = 끼우면 바뀌는 초당 피해
static func part_card(cell: Button, item: Dictionary, chosen: bool) -> void:
	var w := cell.size.x
	var room := Rect2(Album.PAD, Album.PAD, w - Album.PAD * 2.0, cell.size.y - Album.PAD - CAPTION)
	var hover := cell.get_draw_mode() == BaseButton.DRAW_HOVER
	if chosen:
		Album.gild(cell, room)
	else:
		Album.specimen(cell, room)
		if hover:
			cell.draw_style_box(UiTheme.box(Color(Album.FAINT, 0.10), Color(Album.FAINT, 0.7), 1, 0, 7), room)
	Album.seal(cell, Rect2(room.end - Vector2(28, 28), Vector2.ONE * 24.0), str(item.rarity))
	if item.combo:
		Forge.medallion(cell, item.recipe, Vector2(room.end.x - 42.0, room.end.y - 16.0), 20.0)
	var tone := Color("9a2020") if chosen else Album.FAINT if item.locked else Album.INK
	say(cell, str(item.name), Rect2(4, cell.size.y - CAPTION, w - 8, CAPTION), 17, tone)
	if item.equipped:
		var word := TowerPage.T_ON
		var font := cell.get_theme_default_font()
		var wide := font.get_string_size(T.t(word), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14.0
		var flag := Rect2(Vector2(room.end.x - wide - 4.0, room.position.y + 4.0), Vector2(wide, 21))
		cell.draw_texture_rect(Album.LABEL, flag, false)
		say(cell, T.t(word), flag.grow_individual(-5, 0, -5, 0), 14, BRIGHT)
		return
	var change := snappedf(float(item.delta), 0.1)
	if not is_zero_approx(change):
		var tint := UP if change > 0.0 else DOWN
		say(cell, "%+.1f" % change, Rect2(room.position + Vector2(6, 3), Vector2(room.size.x - 12, 20)), 16, Color(tint, 0.6) if item.locked else tint, HORIZONTAL_ALIGNMENT_RIGHT)


## 조합 카드: 찾아낸 기술은 문장과 이름, 아직인 것은 빈 도면
static func recipe_card(cell: Button, recipe: Dictionary, chosen: bool) -> void:
	var known: bool = cell.get_meta("known", false)
	var room := Rect2(Album.PAD, Album.PAD, cell.size.x - Album.PAD * 2.0, cell.size.y - Album.PAD - CAPTION)
	var middle := room.get_center()
	if not known:
		cell.draw_style_box(UiTheme.box(Color(Album.FAINT, 0.05), Color(Album.FAINT, 0.30), 1, 0, 7), room)
		var side := room.size.y * 0.62
		for turn: float in [0.0, PI]:
			cell.draw_arc(middle, side * 0.5, turn + 0.3, turn + PI - 0.3, 20, Color(Album.FAINT, 0.35), 1.4, true)
		say(cell, "?", Rect2(middle - Vector2(20, 20), Vector2(40, 40)), 28, Color(Album.FAINT, 0.6))
		return
	if chosen:
		Album.gild(cell, room)
	else:
		Album.specimen(cell, room)
	Forge.medallion(cell, recipe.id, middle, room.size.y * 0.66)
	if cell.get_meta("worn", false):
		var tick := Vector2(room.end.x - 15, room.position.y + 14)
		cell.draw_polyline(PackedVector2Array([tick + Vector2(-7, 0), tick + Vector2(-2, 5), tick + Vector2(7, -6)]), UP, 3.0, true)
	say(cell, str(cell.get_meta("title", "")), Rect2(4, cell.size.y - CAPTION, cell.size.x - 8, CAPTION), 17, Color("9a2020") if chosen else Album.FAINT if cell.get_meta("missing", false) else Album.INK)
