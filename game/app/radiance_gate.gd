## 신의 축복 화면에서 잿불룡으로 가는 줄: 비늘을 어디서 얻는지와 오늘 남은 번수. 비늘이 모자라면 은은히 부른다
extends Button

const Album := preload("res://game/app/pages/collection_album.gd")
const Ink := preload("res://game/app/radiance_ink.gd")
const FACES := preload("res://art/raid/seal.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const FACE := 128.0

## 비늘이 모자란다
var calling := false
var _left := 0
## 아랫줄: 오늘 남은 번수 또는 언제 열리는지
var _news := ""
var _t := 0.0


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_meta(ClickFx.KEEP_SCALE, true)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func tell(left: int, open: bool, short: bool) -> void:
	_left = left if open else 0
	_news = T.t("radiance.left", [left]) if open else DragonPurse.StoryShortcut.boss_lock()
	disabled = not open
	calling = short and open and left > 0
	accessibility_name = "%s, %s" % [T.t("radiance.earn"), _news]
	queue_redraw()


func _process(delta: float) -> void:
	if calling and is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var tone := Color(0.55, 0.58, 0.70, 0.85) if disabled else Color(0.82, 0.82, 0.82) if is_pressed() else Color(1.16, 1.16, 1.16) if is_hovered() else Color.WHITE
	if calling:
		var wide := size.y * 4.4
		var count := ceili(size.x / (size.y * 0.8))
		for i: int in count + 1:
			draw_texture_rect(GLOW, Rect2(size.x * i / count - wide * 0.5, (size.y - wide) * 0.5, wide, wide), false, Color("ff8a3c", 0.52 + 0.18 * sin(_t * 3.2)))
		tone *= Color.WHITE.lerp(Color(1.45, 1.25, 1.05), 0.5 + 0.5 * sin(_t * 3.2))
	Album.piece(self, Album.TAB, r, Vector2(108, 60), size.y / Album.TAB.get_height(), tone)
	var side := size.y * 1.06
	draw_texture_rect(GLOW, Rect2(10.0 - side * 0.15, size.y * 0.5 - side * 0.65, side * 1.3, side * 1.3), false, Color("ff6a2c", 0.5))
	draw_texture_rect_region(FACES, Rect2(12.0, size.y * 0.5 - side * 0.5, side, side), Rect2(0, 0, FACE, FACE), tone)
	var left := side + 18.0
	var room := size.x - left - 40.0
	var ink := Ink.DIM if disabled else Ink.IVORY
	if size.x > size.y * 6.0:
		var half := room * 0.5
		Ink.line(self, T.t("radiance.earn"), Rect2(left, 0, half, size.y), 23, ink)
		Ink.line(self, _news, Rect2(left + half, 0, half - 6.0, size.y), 20, Ink.GOLD if _left > 0 else Ink.DIM, 1.0)
	else:
		Ink.line(self, T.t("radiance.earn"), Rect2(left, size.y * 0.14, room, size.y * 0.36), 23, ink)
		Ink.line(self, _news, Rect2(left, size.y * 0.50, room, size.y * 0.34), 19, Ink.GOLD if _left > 0 else Ink.DIM)
	var tip := Vector2(size.x - 24.0, size.y * 0.5)
	draw_polyline(PackedVector2Array([tip + Vector2(-6, -9), tip + Vector2(3, 0), tip + Vector2(-6, 9)]), Ink.GOLD if not disabled else Ink.DIM, 4.0, true)
