## 동의 창의 체크 줄: 네모 칸 + 글 (줄 전체가 누르는 자리, 글이 길면 두 줄). 고르면 칸이 금색으로 차고 체크가 보인다
class_name ConsentTick
extends Button

const Opt := preload("res://game/ui/option_skin.gd")
const Trim := preload("res://game/ui/side_trim.gd")
const BOX := 38.0
const GAP := 14.0
## 체크 표시의 꺾은선 (칸 크기 대비)
const MARK: PackedVector2Array = [Vector2(0.24, 0.52), Vector2(0.43, 0.70), Vector2(0.77, 0.31)]


func _init(caption: String, height: float, px: int, ink_color: Color) -> void:
	toggle_mode = true
	custom_minimum_size.y = height
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state: String in ["normal", "focus", "hover", "pressed", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var label := UiTheme.label(caption, px, ink_color)
	label.add_theme_constant_override("outline_size", 0)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = BOX + GAP
	add_child(label)


func _draw() -> void:
	var r := Rect2(0, roundf((size.y - BOX) * 0.5), BOX, BOX)
	var edge := Opt.GOLD if button_pressed else (Opt.SKY if is_hovered() or has_focus() else Opt.RIM.lightened(0.25))
	Trim.band(self, r, 9, edge.lightened(0.15), edge.darkened(0.3))
	Trim.band(self, r.grow(-2.5), 8, Opt.NIGHT, Opt.NIGHT)
	if not button_pressed:
		return
	Trim.band(self, r.grow(-4), 7, Color("fff0ab"), Color("ffb141"))
	var line := PackedVector2Array()
	for p: Vector2 in MARK:
		line.append(r.position + p * BOX)
	draw_polyline(line, Color("3c1a0a"), 5.0, true)
