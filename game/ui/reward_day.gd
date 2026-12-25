## 보상 칸. 수량과 보상은 고정하고 오늘의 그림과 수령 도장만 움직인다.
extends Button

const Trim := preload("res://game/ui/side_trim.gd")
const RIBBON := preload("res://art/ui/kit_battle/ribbon.png")
const RAYS := preload("res://art/gacha/rays_wide.png")
const TONES := { "coin": Color("ffbd43"), "gem": Color("ff6382"), "tower": Color("62e9cb"), "character": Color("af87ff"), "weapon": Color("7fcbff") }
const SUBJECT := { "coin": "coins", "gem": "gems", "tower": "part" }
const HEIGHT := 160.0
## 그림 자리는 칸 폭의 이 배수보다 높아지지 않는다 (높은 칸에서 빛살만 길어지고 물건은 바닥에 깔린다)
const ART_RISE := 1.12
const MINT := Color("73f6bf")

var _day: int
var _big: bool
var _details: String
var _state := ""
var _label: Label
var _items: HBoxContainer
var _stamp: Seal
var _frame: StyleBox
var _pulse: Tween
var _pop: Tween
var _top := 44.0


func setup(index: int, reward: Dictionary, on_claim: Callable) -> void:
	_day = index + 1
	_big = bool(reward.get("big", false))
	_details = RewardUi.text(reward)
	tooltip_text = _details
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size.y = HEIGHT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_meta(ClickFx.KEEP_SCALE, true)
	var empty := StyleBoxEmpty.new()
	for key: String in ["normal", "hover", "disabled", "pressed", "hover_pressed", "focus"]:
		add_theme_stylebox_override(key, empty)
	if on_claim.is_valid():
		pressed.connect(on_claim)
	_label = UiTheme.label("", 22)
	_label.add_theme_constant_override("outline_size", 3)
	add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_label.offset_top = 12
	_label.offset_bottom = 43
	_items = HBoxContainer.new()
	_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_items.alignment = BoxContainer.ALIGNMENT_CENTER
	_items.add_theme_constant_override("separation", 4)
	add_child(_items)
	resized.connect(_layout)
	for part: Array in RewardUi.parts(reward):
		_add_item(str(part[0]), str(part[2]))
	_stamp = Seal.new()
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.position = Vector2(20, 22)
	add_child(_stamp)
	visibility_changed.connect(_animate)


func _layout() -> void:
	var room := maxf(0, size.y - 60)
	var tall := minf(room, maxf(HEIGHT - 60, size.x * ART_RISE / (2.0 if _big else 1.0)))
	_top = 44.0 + floorf((room - tall) * 0.5)
	_items.position = Vector2(10, _top)
	_items.size = Vector2(maxf(0, size.x - 20), tall)


func _add_item(id: String, amount: String) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	_items.add_child(box)
	var art := ShopArt.create(str(SUBJECT.get(id, id)), TONES.get(id, Trim.GOLD), 1 if _big or amount.contains(",") else 0)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(art)
	var tag := UiTheme.label(amount, 24, Color("fff8d9"))
	tag.clip_text = true
	tag.add_theme_constant_override("outline_size", 4)
	box.add_child(tag)


func style(state: String) -> void:
	if _state == state:
		return
	_state = state
	var today := state == "today"
	var claimed := state == "claimed"
	disabled = not today
	_stamp.visible = claimed
	_label.offset_left = 14 if claimed and not _big else 0
	if today:
		_frame = UiTheme.skin("tab_cell_active")
	elif claimed:
		_frame = UiTheme.battle_skin("card", UiTheme.skin("tab_cell"), Color("b6ddd2"))
	else:
		_frame = UiTheme.skin("tab_cell", Color.WHITE if _big else Color("e4e6ef"))
	var day := T.t("attendance.day", [_day])
	_label.text = T.t("attendance.today") if today else (T.t("attendance.tomorrow") if state == "next" else day)
	var tint := MINT if claimed else (Trim.CREAM if today or _big else Color("d4e6ff"))
	_label.add_theme_color_override("font_color", tint)
	for slot: Control in _items.get_children():
		var art := slot.get_child(0) as Control
		art.modulate = Color("b4c5ca") if claimed else Color.WHITE
		var tag := slot.get_child(1) as Label
		tag.add_theme_color_override("font_color", Color("542507") if today else Color("cde6e3") if claimed else Color("fff8d9"))
		tag.add_theme_color_override("font_outline_color", Color("fff2a9") if today else Color("090f23"))
		tag.add_theme_constant_override("outline_size", 3 if today else 4)
	accessibility_name = " · ".join([day, _details, T.t("daily.done") if claimed else _label.text])
	_animate()
	queue_redraw()


func _animate() -> void:
	if _pulse != null:
		_pulse.kill()
	_layout()
	if _state == "today" and is_visible_in_tree():
		_pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pulse.tween_method(_bob, 0.0, -3.0, 0.75)
		_pulse.tween_method(_bob, -3.0, 0.0, 0.75)


func _bob(rise: float) -> void:
	_items.position.y = _top + rise


func stamp() -> void:
	if _pop != null:
		_pop.kill()
	_pop = create_tween()
	_pop.tween_property(_stamp, "scale", Vector2.ONE, 0.26).from(Vector2.ONE * 1.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop.parallel().tween_property(_stamp, "rotation", 0.0, 0.2).from(-0.5)


func _draw() -> void:
	if size.x < 42 or _frame == null:
		return
	var active := _state == "today"
	var mid := size.x * 0.5
	var claimed := _state == "claimed"
	var factor := 0.88 if active else 0.65 if claimed else 0.72
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * factor)
	draw_style_box(_frame, Rect2(Vector2.ZERO, size / factor))
	draw_set_transform(Vector2.ZERO)
	var lit := Rect2(9, 18, size.x - 18, size.y - 31)
	if active:
		draw_texture_rect(RAYS, lit, false, Color("fffbe7c2"))
		var w := minf(172.0, size.x - 14)
		draw_texture_rect(RIBBON, Rect2(mid - w * 0.5, 8, w, 40), false)
		draw_texture_rect(Trim.STAR, Rect2(size.x - 34, 14, 39, 39), false)
		draw_texture_rect(Trim.STAR, Rect2(5, size.y - 52, 32, 32), false)
		if get_draw_mode() == BaseButton.DRAW_PRESSED:
			Trim.band(self, Rect2(7, 7, size.x - 14, size.y - 14), 10, Color("180e276c"), Color("130e274c"))
		elif get_draw_mode() == BaseButton.DRAW_HOVER:
			draw_texture_rect(Trim.GLOW, lit, false, Color("ffffb68c"))
	else:
		var color := MINT if claimed else Trim.GOLD if _big else Color("bbcaff")
		draw_texture_rect(Trim.GLOW, Rect2(9, 39, size.x - 18, 6), false, Color(color, 0.78))
		if _big and not claimed:
			draw_texture_rect(Trim.GLOW, lit, false, Color("b281ff91"))
			for x: float in [mid - 56, mid + 56]:
				draw_texture_rect(Trim.STAR, Rect2(x - 14, 13, 28, 28), false, Trim.CREAM)


class Seal extends Control:
	func _draw() -> void:
		var tail := PackedVector2Array([Vector2(-11, 8), Vector2(11, 8), Vector2(11, 24), Vector2(0, 19), Vector2(-11, 24)])
		draw_colored_polygon(tail, Color("137867"))
		draw_circle(Vector2.DOWN * 2, 17, Color("120e23be"), true, -1, true)
		draw_circle(Vector2.ZERO, 17, Color("7c4617"), true, -1, true)
		draw_circle(Vector2.ZERO, 16, Color("ffcb5c"), true, -1, true)
		draw_arc(Vector2.ZERO, 15, PI, TAU, 24, Color("fff7bd"), 2, true)
		draw_circle(Vector2.ZERO, 13, Color("075652"), true, -1, true)
		draw_circle(Vector2.DOWN, 12, Color("129b72"), true, -1, true)
		draw_arc(Vector2.DOWN, 11, PI, TAU, 20, Color("67fdd6"), 2, true)
		draw_polyline(PackedVector2Array([Vector2(-7, 0), Vector2(-2, 5), Vector2(7, -5)]), Color("fffed5"), 4, true)
