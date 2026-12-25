## 뒤집힌 면은 배치나 글자가 바뀔 때만 다시 그린다. 회전 · 반동은 노드 변환으로 처리한다.
extends Control

const Trim := preload("res://game/ui/side_trim.gd")
const DISC := preload("res://art/gacha/circle_outer.png")
const SkinArt := preload("res://game/app/pages/summon_skin.gd")
const BEAM := preload("res://art/gacha/rays_stage.png")
const BACK_RIM := preload("res://art/gacha/card_rim.png")
const BACK_RIM_PAD := 48.0
const BACK_CORNER := 0.2
const BACK_DISC := 0.23
## 앞면 틀의 빛 (9분할, 1 단위 = 2 점: 여백 18 · 모서리 16 단위, tools/art/bake_summon.py)
const FACE_RIM := preload("res://art/gacha/face_rim.png")
const INK := Color("070b1c")
const PEARL := Color("fff6ce")
const MARKS := preload("res://art/gacha/card_marks.svg")
const NEW_GOLD := Color("ffe092")
const OWNED := Color("d3e5ff")
const FEATURED := Color("ffb6a4")
const COLUMNS := 5
const CARD_GAP := 12.0
const SIDE := 22.0
enum Mark { NEW, OWNED_CARDS, PICKUP, NONE }
const RIMS := {
	"common": [Color("dfeaf6"), Color("92a4bf"), Color("374865"), Color("435575")],
	"rare": [Color("d4fdff"), Color("45c4ff"), Color("194791"), Color("15448b")],
	"epic": [Color("ffedff"), Color("d18aff"), Color("782ac4"), Color("582189")],
	"legend": [Color("fffac6"), Color("ffbf32"), Color("bd5214"), Color("963d18")],
}
const NAME_SIZES: Array[int] = [21, 19, 17, 16, 15, 14, 13, 12]
const SOLO_NAME_SIZES: Array[int] = [42, 36, 32, 28, 24, 20]

class Title:
	var rows: PackedStringArray
	var px: int


class Inscription:
	var text: String
	var color: Color
	var mark: Mark
	var span := 0.0

	func _init(word: String, tone: Color, icon := Mark.NONE) -> void:
		text = word
		color = tone
		mark = icon


static var _print: ShaderMaterial
static var _add: CanvasItemMaterial
static var _rim: StyleBoxTexture
var _light := Control.new()
var _icon := Sprite2D.new()
var _mount := preload("res://game/app/pages/summon_relics.gd").new()
var _ink := Control.new()
var _got: Dictionary
var _font: Font
var _slot: Rect2
var _solo := false
var _painting: Texture2D
var _line := 0.0
var _label: PackedStringArray
var _px := 0
var _marks: Array[Inscription] = []
var _mark_size := 0
var _mark_span := 0.0
var _mark_icon := 0.0
var _mark_gap := 0.0
var _rail := Rect2()
var _owned := 0


static func grid_slot(view: Vector2, center: Vector2, count: int, index: int) -> Rect2:
	var columns := mini(COLUMNS, count)
	var rows := ceili(float(count) / columns)
	## 가로 화면에서는 폭으로만 재면 카드가 키보다 넓어져 겹치고 잘린다 → 세로 화면과 같은 카드 비율(높이 한도 ÷ 1.61)까지만
	var w := minf((view.x - SIDE * 2.0 - CARD_GAP * (columns - 1)) / columns, view.y * 0.212 / 1.61)
	var card := Vector2(w, minf(view.y * 0.212, clampf(view.y * 0.187, w * 1.61, w * 1.86)))
	var block := Vector2(columns * w + (columns - 1) * CARD_GAP, rows * card.y + (rows - 1) * CARD_GAP)
	var middle := center + Vector2.DOWN * maxf(0, (view.y - 960) * 0.064)
	var origin := (middle - block * 0.5).round()
	@warning_ignore("integer_division")
	var cell := Vector2i(index % columns, index / columns)
	return Rect2(origin + Vector2(cell.x * (w + CARD_GAP), cell.y * (card.y + CARD_GAP)), card)


static func voice_baseline(box: Rect2, height: float) -> float:
	return box.end.y + clampf(height * 0.685 - box.end.y, 58.0, 94.0)


static func picture(box: Rect2, tex: Texture2D, divider: float, solo: bool) -> Rect2:
	var top := 92.0 if solo else 33.0
	var margin := 46.0 if solo else 24.0
	var room := Vector2(box.size.x * 0.833, box.size.y * divider - top - margin)
	var span := Vector2(tex.get_size()) * minf(room.x / tex.get_width(), room.y / tex.get_height())
	var center := Vector2(box.get_center().x, box.position.y + top + room.y * 0.5)
	return Rect2(center - span * 0.5, span)


static func fit_size(font: Font, text: String, room: float, sizes: Array[int]) -> int:
	for s: int in sizes:
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= room:
			return s
	return sizes[sizes.size() - 1]


static func measure(font: Font, title: String, room: float, solo: bool) -> Title:
	var result := Title.new()
	result.rows = PackedStringArray([title])
	for s: int in (SOLO_NAME_SIZES if solo else NAME_SIZES):
		result.px = s
		if font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= room:
			break
	if result.px < 15 and title.contains(" "):
		result.rows = _split_title(font, title)
		result.px = 17
	for row: String in result.rows:
		while result.px > 1 and font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, result.px).x > room:
			result.px -= 1
	return result


## 단어를 자르지 않고 더 긴 쪽의 폭이 가장 짧아지는 경계를 고른다.
static func _split_title(font: Font, title: String) -> PackedStringArray:
	var best := INF
	var split := 0
	for i: int in title.length():
		if title[i] != " ":
			continue
		var left := font.get_string_size(title.left(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var right := font.get_string_size(title.substr(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		if maxf(left, right) < best:
			best = maxf(left, right)
			split = i
	return PackedStringArray([title.left(split), title.substr(split + 1)])


## 뒷면은 모서리 장식과 가운데 별을 제 비율로 두고 그 사이의 곧은 띠만 늘린다 (gacha_foil.gdshader 와 같은 자리).
## margin = 카드 바깥으로 더 있는 여백(그림의 점): 외곽을 따라가는 빛(BACK_RIM)도 같은 방법으로 늘려 어긋나지 않는다
static func back(c: Control, box: Rect2, tex: Texture2D, margin := 0.0, tone := Color.WHITE) -> void:
	var full := tex.get_size()
	var tall := full.y - margin * 2.0
	var unit := box.size.x / (full.x - margin * 2.0)
	var half := box.size.y * 0.5
	var corner := half - tall * BACK_CORNER * unit
	var disc := tall * BACK_DISC * unit
	var from: Array[float] = [0.0, margin + tall * BACK_CORNER, margin + tall * (0.5 - BACK_DISC), margin + tall * (0.5 + BACK_DISC), full.y - margin - tall * BACK_CORNER, full.y]
	var to: Array[float] = [-half - margin * unit, -corner, -disc, disc, corner, half + margin * unit]
	var left := box.position.x - margin * unit
	var middle := box.get_center().y
	for i: int in 5:
		c.draw_texture_rect_region(tex, Rect2(left, middle + to[i], full.x * unit, to[i + 1] - to[i]), Rect2(0.0, from[i], full.x, from[i + 1] - from[i]), tone)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.draw.connect(_engrave)
	if _print == null:
		_print = ShaderMaterial.new()
		_print.shader = preload("res://game/app/pages/summon_item.gdshader")
		_add = CanvasItemMaterial.new()
		_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_rim = StyleBoxTexture.new()
		_rim.texture = FACE_RIM
		_rim.set_texture_margin_all(68.0)
		_rim.set_expand_margin_all(36.0)
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.material = _add
	_light.draw.connect(_draw_light)
	_light.hide()
	_icon.material = _print
	add_child(_icon)
	add_child(_mount)
	add_child(_ink)
	add_child(_light)
	hide()


func bind(got: Dictionary, extent: Vector2, divider: float, solo: bool, font: Font, rows: PackedStringArray, px: int, tex: Texture2D, image: Rect2, portrait: Texture2D) -> void:
	_got = got
	_slot = Rect2(-extent * 0.5, extent)
	_solo = solo
	_font = font
	_line = _slot.position.y + extent.y * divider
	_icon.texture = tex
	if tex != null:
		_icon.position = image.get_center()
		_icon.scale = image.size / tex.get_size()
	_painting = portrait
	_label = rows
	_px = px
	_mount.mount(_slot, _line, Gacha.rank(_got.rarity), solo)
	_owned = int(_got.get("count", 1))
	_set_marks()
	_ink.queue_redraw()
	_light.queue_redraw()
	queue_redraw()


func present(at: Vector2, stretch: Vector2, include_art: bool) -> void:
	position = at
	scale = stretch
	_icon.visible = include_art
	show()


## 틀을 따라 도는 빛의 세기. 카드에 붙어 있어 튀어 오를 때도 외곽과 어긋나지 않는다
func gleam(power: float) -> void:
	_light.visible = power > 0.01
	_light.modulate = Color(RIMS[str(_got.rarity)][1].lightened(0.3), power)


func _draw_light() -> void:
	var unit := (1.88 if _solo else 1.0) * 0.5
	_light.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * unit)
	_light.draw_style_box(_rim, Rect2(_slot.position / unit, _slot.size / unit))


func _draw() -> void:
	if _got.is_empty():
		return
	var grade := str(_got.rarity)
	var rank := Gacha.rank(grade)
	var colors: Array = RIMS[grade]
	var hi: Color = colors[0]
	var tint: Color = colors[1]
	var fill: Color = colors[3]
	var k := 1.88 if _solo else 1.0
	var r := _slot
	var inner := r.grow(-5.6 * k)
	var a := inner.position
	Trim._shadow(self, r.grow(-3.0 * k), roundi(6 * k), roundi(9 * k), 0.34)
	Trim.band(self, r.grow(-2.5 * k), 9 * k, INK, fill)
	var center := Vector2(0, lerpf(a.y, _line, 0.54))
	var w := inner.size.x
	var window := Rect2(a + Vector2(0, 12 * k), Vector2(w, _line - a.y - 12 * k))
	if _painting != null:
		_etch(window, tint, fill, 0.6 if rank == 3 else 0.36)
	else:
		draw_texture_rect(BEAM, window, false, Color(tint, 0.6 if rank > 1 else 0.38))
	Trim._halo(self, 0, center.y, w * 1.95, w * 1.78, Color(tint, 0.67 if rank == 3 else 0.52))
	var wheel := minf(w * 0.94, _line - a.y - 10 * k)
	draw_texture_rect(DISC, Rect2(center - Vector2.ONE * wheel * 0.5, Vector2.ONE * wheel), false, Color(hi, 0.54 if rank == 3 else 0.29))
	Trim._halo(self, 0, _line - k * 13, w, k * 28, Color(tint, 0.72))
	if rank == 3:
		Trim._halo(self, 0, a.y + k, w * 1.2, 24 * k, Color(PEARL, 0.68))
		Trim._halo(self, 0, _line - 5 * k, w * 1.62, 36 * k, Color(tint, 0.64))
	if _icon.texture == null:
		Trim.stone(self, center, Vector2(0.16, 0.23) * w, tint)
	elif _painting != null:
		var foot := _icon.position.y + _icon.scale.y * _icon.texture.get_height() * 0.47
		Trim._halo(self, 0, foot, w * 0.78, k * 15, Color(INK, 0.89))


func _engrave() -> void:
	if _got.is_empty():
		return
	var grade := str(_got.rarity)
	var rank := Gacha.rank(grade)
	var hi: Color = RIMS[grade][0]
	var tint: Color = RIMS[grade][1]
	var k := 1.88 if _solo else 1.0
	var inner := _slot.grow(-5.8 * k)
	var a := inner.position
	var b := inner.end
	var w := inner.size.x
	var emblem := Vector2(0, _line - (4.7 if rank == 3 else 2.7) * k)
	SkinArt.Plate.crest(_ink, emblem, rank, tint, k, w - 2 * k)
	var step := _px * 1.12
	var y := (_line + b.y) * 0.5 + 3.6 * k + _px * 0.34 - (_label.size() - 1) * step * 0.5
	for row: String in _label:
		var base := Vector2(a.x, roundf(y))
		_ink.draw_string_outline(_font, base, row, HORIZONTAL_ALIGNMENT_CENTER, w, _px, 5 if _solo else 3, INK)
		_ink.draw_string(_font, base, row, HORIZONTAL_ALIGNMENT_CENTER, w, _px, hi if rank == 3 else UiTheme.TEXT)
		y += step
	_draw_marks(tint)


## 도감 원화의 눈을 카드 위쪽에 맞추고 아래쪽은 등급 색에 녹인다.
func _etch(rect: Rect2, tint: Color, fill: Color, alpha: float) -> void:
	var tex := _painting.get_size()
	var crop := rect.size * minf(tex.x / rect.size.x, tex.y / rect.size.y) / 1.37
	var eye := SkinArt.eyes(_got.item)
	var start := (eye * tex - Vector2(0.5, 0.23) * crop).clamp(Vector2.ZERO, tex - crop)
	var uv := PackedVector2Array()
	var points := PackedVector2Array()
	for p: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		uv.append((start + crop * p) / tex)
		points.append(rect.position + rect.size * p)
	var high := Color(tint.lightened(0.66), alpha)
	var low := Color(fill, 0.06)
	draw_polygon(points, PackedColorArray([high, high, low, low]), uv, _painting)
	SkinArt.vignette(self, Rect2(rect.position, Vector2(rect.size.x, 13)), INK, Color(INK, 0.0))


func show_owned(amount: int) -> void:
	if _owned == amount or _got.get("new", false):
		return
	_owned = amount
	_set_marks()
	_ink.queue_redraw()


func _set_marks() -> void:
	_marks.clear()
	var edge := 21.0 if _solo else 7.0
	var top := 32.0 if _solo else 8.0
	var h := 43.0 if _solo else 24.0
	_rail = Rect2(_slot.position + Vector2(edge, top), Vector2(_slot.size.x - edge * 2, h))
	if _solo:
		_marks.append(Inscription.new(TowerPage.rarity_name(_got.rarity), RIMS[_got.rarity][0]))
	var fresh := bool(_got.get("new", false))
	var status := Inscription.new(T.t("gacha.new"), NEW_GOLD, Mark.NEW) if fresh else Inscription.new(T.t("gacha.owned", [_owned]), OWNED, Mark.OWNED_CARDS)
	_marks.append(status)
	if _got.get("pickup", false):
		_marks.append(Inscription.new(T.t("gacha.result.pickup"), FEATURED, Mark.PICKUP))
	var width := _rail.size.x - (18 if _solo else 6)
	_mark_size = 24 if _solo else 16
	_mark_gap = 24.0 if _solo else 10.0
	_measure_marks()
	while _mark_span > width and _mark_size > (18 if _solo else 14):
		_mark_size -= 1
		_measure_marks()
	if _mark_span > width and _marks.size() > 1:
		_marks.back().mark = Mark.NONE
		_measure_marks()
	if _mark_span > width and not fresh:
		status.text = str(_owned)
		_measure_marks()
	while _mark_span > width and _mark_size > 10:
		_mark_size -= 1
		_measure_marks()


func _measure_marks() -> void:
	_mark_span = _mark_gap * (_marks.size() - 1)
	_mark_icon = float(_mark_size + (4 if _solo else 1))
	for entry: Inscription in _marks:
		entry.span = _font.get_string_size(entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _mark_size).x
		if entry.mark != Mark.NONE:
			entry.span += _mark_icon + 3
		_mark_span += entry.span


func _draw_marks(tint: Color) -> void:
	var mid := _rail.get_center()
	var base := INK.lerp(tint, 0.13)
	var a := _rail.position
	var b := _rail.end
	var drop := 5.0 if _solo else 3.0
	var border := PackedVector2Array([Vector2(a.x, b.y - drop), Vector2(a.x + drop * 2, b.y),
			Vector2(b.x - drop * 2, b.y), Vector2(b.x, b.y - drop)])
	var strip := PackedVector2Array([a, Vector2(b.x, a.y), border[3], border[2], border[1], border[0]])
	_ink.draw_polygon(strip, PackedColorArray([INK, INK, base, base, base, base]))
	_ink.draw_polyline(border, Color(INK, 0.9), 2.0, true)
	_ink.draw_polyline(border, Color(tint.lightened(0.2), 0.69), 1.0, true)
	var x := mid.x - _mark_span * 0.5
	for i: int in _marks.size():
		var entry := _marks[i]
		if i > 0:
			if _solo or entry.mark == Mark.NONE:
				var at := Vector2(x + _mark_gap * 0.5, mid.y)
				var length := Vector2.DOWN * _mark_size * 0.4
				_ink.draw_line(at - length, at + length, Color(tint, 0.72), 1.25, true)
			x += _mark_gap
		var pen := x
		if entry.mark != Mark.NONE:
			var r := Rect2(Vector2(x, mid.y - _mark_icon * 0.5).round(), Vector2.ONE * _mark_icon)
			_ink.draw_texture_rect_region(MARKS, r, Rect2(96 * int(entry.mark), 0, 96, 96))
			pen += _mark_icon + 3
		var baseline := Vector2(pen, mid.y + _mark_size * 0.36).round()
		_ink.draw_string_outline(_font, baseline, entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _mark_size, 3, INK)
		_ink.draw_string(_font, baseline, entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _mark_size, entry.color)
		x += entry.span
