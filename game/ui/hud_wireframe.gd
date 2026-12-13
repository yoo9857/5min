## 전투 HUD 와이어프레임: Hud.layout_zones() 가 준 구역을 상자 + 이름 + 치수로 그린다 (그림 없이 배치만 본다).
## OVERLAY = 게임 화면 위에 반투명으로 겹침 (실제 화면과 구역이 맞는지), BLUEPRINT = 설계도 바탕(격자) 위에 구역만 (문서 · 리뷰용).
## 전투 중 F3 으로 돌려 본다. tools/verify/hud_shots 가 wire_*.png 로 찍어 docs/HUD_LAYOUT.md 에 싣는다.
class_name HudWireframe
extends Control

enum Mode { OFF, OVERLAY, BLUEPRINT }

const PAPER := Color(0.06, 0.09, 0.16)
const GRID := Color(0.4, 0.6, 0.9, 0.12)
const GRID_STRONG := Color(0.4, 0.6, 0.9, 0.24)
const GRID_STEP := 40.0
const GRID_STRONG_EVERY := 4
const GROUP_COLORS := { "status": Color(0.35, 0.9, 1.0), "alert": Color(1.0, 0.72, 0.3), "action": Color(0.55, 1.0, 0.55), "area": Color(0.8, 0.8, 0.9) }
const GROUP_NAMES := { "status": "상태 표시", "alert": "알림", "action": "누르는 것", "area": "영역" }
const FILL_ALPHA := 0.16
const AREA_DASH := 10.0
const LINE := 2.0
const NAME_FONT := 17
const SIZE_FONT := 13
const TITLE_FONT := 22
const LEGEND_FONT := 15
const LEGEND_SWATCH := 14.0
const TEXT_PAD := 5.0

var mode := Mode.OFF
var _zones: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_zones(zones: Array[Dictionary]) -> void:
	_zones = zones
	queue_redraw()


func _draw() -> void:
	if mode == Mode.OFF:
		return
	var font := get_theme_default_font()
	if mode == Mode.BLUEPRINT:
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		var i := 0
		var x := 0.0
		while x <= size.x:
			draw_line(Vector2(x, 0), Vector2(x, size.y), GRID_STRONG if i % GRID_STRONG_EVERY == 0 else GRID, 1.0)
			x += GRID_STEP
			i += 1
		i = 0
		var y := 0.0
		while y <= size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), GRID_STRONG if i % GRID_STRONG_EVERY == 0 else GRID, 1.0)
			y += GRID_STEP
			i += 1
	var area_captions: Array[Vector2] = []
	for z: Dictionary in _zones:
		var rect: Rect2 = z["rect"]
		rect.position -= global_position
		var color: Color = GROUP_COLORS.get(str(z["group"]), Color.WHITE)
		if str(z["group"]) == "area":
			_dashed(rect, Color(color, 0.7))
			var at := rect.position + Vector2(TEXT_PAD, rect.size.y - TEXT_PAD)
			while area_captions.any(func(used: Vector2) -> bool: return absf(used.y - at.y) < SIZE_FONT + 2.0 and absf(used.x - at.x) < size.x * 0.5):
				at.y -= SIZE_FONT + 4.0
			area_captions.append(at)
			_caption(font, "%s  %d×%d" % [z["name"], roundi(rect.size.x), roundi(rect.size.y)], at, SIZE_FONT, Color(color, 0.85))
			continue
		draw_rect(rect, Color(color, FILL_ALPHA))
		draw_rect(rect, color, false, LINE)
		var name_size := font.get_string_size(str(z["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT)
		var fits := name_size.x + TEXT_PAD * 2.0 <= rect.size.x and rect.size.y >= NAME_FONT + SIZE_FONT + TEXT_PAD * 2.0
		var dims := "%d×%d" % [roundi(rect.size.x), roundi(rect.size.y)]
		if fits:
			_caption(font, str(z["name"]), rect.position + Vector2(TEXT_PAD, TEXT_PAD + NAME_FONT), NAME_FONT, color)
			_caption(font, dims, rect.position + Vector2(TEXT_PAD, TEXT_PAD + NAME_FONT + SIZE_FONT + 2.0), SIZE_FONT, Color(color, 0.8))
		else:
			_caption(font, _short(font, str(z["name"]), rect.size.x - TEXT_PAD * 2.0), rect.position + Vector2(TEXT_PAD, rect.size.y * 0.5 + SIZE_FONT * 0.4), SIZE_FONT, color)
	_legend(font)


func _short(font: Font, text: String, width: float) -> String:
	var out := text
	while out.length() > 1 and font.get_string_size(out, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE_FONT).x > width:
		out = out.left(out.length() - 1)
	return out


func _caption(font: Font, text: String, at: Vector2, font_size: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, PAPER)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _dashed(rect: Rect2, color: Color) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i: int in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], color, LINE, AREA_DASH)


## 설계도일 때만: 가운데에 제목 + 구역 종류 색 안내 (전투 화면 가운데는 비어 있다)
func _legend(font: Font) -> void:
	if mode != Mode.BLUEPRINT:
		return
	var at := Vector2(size.x * 0.5 - 150.0, size.y * 0.5 - 60.0)
	_caption(font, "전투 HUD 배치  %d×%d" % [roundi(size.x), roundi(size.y)], at, TITLE_FONT, Color.WHITE)
	var row := 0
	for group: String in GROUP_NAMES:
		row += 1
		var y := at.y + 14.0 + row * (LEGEND_FONT + 12.0)
		draw_rect(Rect2(at.x, y - LEGEND_SWATCH, LEGEND_SWATCH, LEGEND_SWATCH), GROUP_COLORS[group])
		_caption(font, str(GROUP_NAMES[group]), Vector2(at.x + LEGEND_SWATCH + 10.0, y), LEGEND_FONT, GROUP_COLORS[group])
