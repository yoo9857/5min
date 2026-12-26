## 처음 배우기: 수련원의 수업을 순서대로, 그 아래에 전투 요령. 움직이는 그림이 먼저, 글은 두 줄 (docs/ONBOARDING.md)
extends "res://game/app/guide/book/guide_leaf.gd"

signal tried(id: String)
signal restarted

## 전투에서 겪을 때 한 번 나오는 도움말도 여기서 다시 본다
const TIPS: Array[String] = ["gate", "match", "skill", "special", "hunted", "boss", "finish", "endless", "keys"]

var picked := ""
var cells: Dictionary = {}
var doors: Dictionary = {}
var scene: LessonScene
var body: Label
var title: Label
var state: Label
var try_button: Button
var again_button: Button


func _build() -> void:
	if picked == "":
		picked = first_open()
	var card := Kit.plate(Vector2(12, 12), Color("b08a45"), 0.14)
	add_child(card)
	var line := BoxContainer.new()
	line.vertical = not wide
	line.add_theme_constant_override("separation", 18 if wide else 10)
	card.add_child(line)
	scene = LessonScene.new(Vector2(560, 237) if wide else Vector2(564, 239))
	scene.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.add_child(scene)
	var words := Kit.column(6, line)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title = Kit.line("", 31, Kit.RED)
	words.add_child(title)
	state = Kit.line("", 18)
	words.add_child(state)
	body = Kit.text("", 21)
	body.custom_minimum_size.y = 108
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	words.add_child(body)
	try_button = Kit.go(T.t("guide.try"), func() -> void: tried.emit(picked), 52, 21)
	try_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	words.add_child(try_button)
	cells.clear()
	add_child(Kit.head(T.t("guidebook.lessons.head"), 23))
	add_child(_shelf(Guide.order(), 5 if wide else 3))
	add_child(Kit.head(T.t("guidebook.lessons.rooms"), 23))
	add_child(_doors())
	add_child(Kit.head(T.t("guidebook.lessons.tips"), 23))
	add_child(_shelf(TIPS, 5 if wide else 3))
	again_button = Kit.go(T.t("guide.again"), func() -> void:
		Guide.start_over()
		picked = ""
		rebuild()
		restarted.emit(), 42, 17)
	again_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(again_button)
	turn_to(picked)


## 다음에 배울 장 (다 배웠으면 첫 장)
static func first_open() -> String:
	var order := Guide.order()
	return str(order[maxi(order.find_custom(func(id: String) -> bool: return not Guide.learned(id)), 0)])


func _shelf(ids: Array, columns: int) -> Control:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	for id: String in ids:
		var b := _cell(id)
		grid.add_child(b)
		cells[id] = b
	return grid


## 방 둘러보기를 다시 보는 문: 누르면 책을 덮고 그 방에서 시작한다
func _doors() -> Control:
	var line := GridContainer.new()
	line.columns = 5 if wide else 3
	line.add_theme_constant_override("h_separation", 7)
	line.add_theme_constant_override("v_separation", 7)
	doors.clear()
	for id: String in RoomTour.rooms():
		var b := Kit.way(load("res://art/ui/icons/%s.png" % id) as Texture2D, T.t("guidebook.room.%s" % id), "", func() -> void: left.emit("room:" + id), "", true, 20, 58.0)
		line.add_child(b)
		doors[id] = b
	return line


static func title_of(id: String) -> String:
	return T.t("guidebook.tip.%s" % id) if id in TIPS else Guide.title(id)


func _cell(id: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 49 if wide else 56
	b.accessibility_name = title_of(id)
	b.set_meta(ClickFx.KEEP_SCALE, true)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ClickFx.sounds(b, "page_pick")
	for key: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
	var done := not id in TIPS and Guide.learned(id)
	b.draw.connect(func() -> void:
		var box := Rect2(Vector2.ZERO, b.size).grow(-2)
		if id == picked:
			Kit.Album.strip(b, Rect2(Vector2.ZERO, b.size), true, false)
		else:
			b.draw_style_box(UiTheme.box(Color(Kit.GREEN if done else Kit.FAINT, 0.16 if b.is_hovered() else 0.08), Color(Kit.GREEN if done else Kit.FAINT, 0.42), 1, 0, 8), box)
		var pad := 33.0 if done else 10.0
		Kit.Print.say(b, b.accessibility_name, Rect2(pad, 0, b.size.x - pad * 2.0, b.size.y), 19, Kit.BRIGHT if id == picked else Kit.INK, HORIZONTAL_ALIGNMENT_CENTER, 11)
		if done:
			var tick := Vector2(20, b.size.y * 0.5)
			b.draw_polyline(PackedVector2Array([tick + Vector2(-7, 0), tick + Vector2(-2, 5), tick + Vector2(8, -6)]), Kit.BRIGHT if id == picked else Kit.GREEN, 3.0, true))
	b.pressed.connect(turn_to.bind(id))
	return b


func turn_to(id: String) -> void:
	picked = id
	scene.play(id)
	title.text = title_of(id)
	if id in TIPS:
		state.text = T.t("guidebook.lessons.tip")
		state.add_theme_color_override("font_color", Kit.FAINT)
		body.text = Guide.keep(T.t("guide.tip.%s" % id))
	else:
		state.text = state_of(id)
		state.add_theme_color_override("font_color", Kit.GREEN if Guide.learned(id) else Kit.NAVY if Guide.reached(id) else Kit.FAINT)
		body.text = Guide.page(id)
	try_button.visible = not id in TIPS and Guide.battles_left(id) == 0 and Guide.number(id) > 1
	for key: String in cells:
		(cells[key] as Button).queue_redraw()


static func state_of(id: String) -> String:
	if Guide.learned(id):
		return T.t("guide.state.done")
	var wait := Guide.battles_left(id)
	if wait < 0:
		return T.t("guide.state.battle")
	return T.t("guide.state.soon", [wait]) if wait > 0 else T.t("guide.state.now") if Guide.reached(id) else T.t("guide.state.wait")
