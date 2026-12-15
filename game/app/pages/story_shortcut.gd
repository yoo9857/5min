## 지도 옆 바로 가기. 누르는 영역은 고정하고 그림만 반응한다.
extends Button

const ART := {
	"attendance": preload("res://art/ui/shortcuts/attendance.png"),
	"invite": preload("res://art/ui/shortcuts/invite.png"),
	"event": preload("res://art/ui/shortcuts/event.png"),
	"ranking": preload("res://art/ui/shortcuts/ranking.png"),
	"daily": preload("res://art/ui/shortcuts/daily.png"),
	"endless": preload("res://art/ui/shortcuts/endless.png"),
	"mail": preload("res://art/ui/shortcuts/mail.png"),
}
const SHADE := preload("res://art/gacha/spark_dot.png")
const INK := Color("100e20")
const LIGHT := Color("ffefaf")
const WIDTH := 92.0
const MAX_HEIGHT := 118.0

var has_reward := false:
	set(value):
		if has_reward != value:
			has_reward = value
			queue_redraw()
var _art: Texture2D
var _wide := false


func _init(id: String) -> void:
	_art = ART[id]
	_wide = id in ["invite", "endless", "mail"]
	tooltip_text = T.t("side." + id)
	accessibility_name = tooltip_text
	focus_mode = Control.FOCUS_NONE
	set_meta("no_click_fx", true)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, empty)


func _draw() -> void:
	if size.y < 40:
		return
	var down := get_draw_mode() == BaseButton.DRAW_PRESSED
	var hover := get_draw_mode() == BaseButton.DRAW_HOVER
	var mid := size.x * 0.5
	var label_height := clampf(roundf(size.y * 0.28), 24, 29)
	var edge := minf(size.y - label_height - 7, 75)
	var top := roundf((size.y - edge - label_height) * 0.5)
	var center := Vector2(mid, top + edge * 0.5)
	var extent := minf(edge * (1.14 if _wide else 1.0), WIDTH - 4)
	## 지도의 테두리와 뒤에 있는 삽화가 아이콘의 윤곽과 섞이지 않게 한다.
	var glow := Vector2(size.x + 110, edge + 100)
	draw_texture_rect(SHADE, Rect2(center - glow * 0.5, glow), false, Color("080b22ee"))
	if down:
		extent *= 0.90
		center.y += 3
	var rect := Rect2(center - Vector2.ONE * extent * 0.5, Vector2.ONE * extent)
	draw_texture_rect(_art, Rect2(rect.position + Vector2(0, 2), rect.size), false, Color("0a0716de"))
	draw_texture_rect(_art, rect, false, UiTheme.HOVER_TINT if hover or down else Color.WHITE)
	_name_plate(Rect2(0, top + edge, size.x, label_height), hover or down)
	if has_reward:
		_dot(Vector2(mid + minf(edge * 0.50 + 3, mid - 9), top + 8))


## 남색 이름표 위아래에 가느다란 금빛 테를 두고, 언어별 실제 글꼴 폭으로 맞춘다.
func _name_plate(r: Rect2, active: bool) -> void:
	var c := r.get_center()
	var cut := Vector2(8, 0)
	var a := r.position
	var b := r.end
	var points := PackedVector2Array([a + cut, Vector2(b.x, a.y) - cut, Vector2(b.x, c.y),
			b - cut, Vector2(a.x, b.y) + cut, Vector2(a.x, c.y)])
	var top := Color("345494") if active else Color("262947")
	draw_polygon(points, PackedColorArray([top, top, INK, INK, INK, INK]))
	points.append(points[0])
	draw_polyline(points, LIGHT if active else Color("bf904d"), 1.4, true)
	var font := get_theme_font("font")
	var px := 18
	while px > 12 and font.get_string_size(tooltip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 14:
		px -= 1
	var baseline := c.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	var origin := Vector2(0, roundf(baseline))
	draw_string_outline(font, origin, tooltip_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, 3, INK)
	draw_string(font, origin, tooltip_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, Color("fff8e3"))


func _dot(at: Vector2) -> void:
	draw_circle(at, 10, INK, true, -1, true)
	draw_circle(at, 8.5, LIGHT, true, -1, true)
	draw_circle(at, 7, Color("ab112c"), true, -1, true)
	draw_circle(at + Vector2.UP, 6, Color("ff3742"), true, -1, true)
	draw_circle(at - Vector2(2, 3), 2, Color("ffcdc2"), true, -1, true)
