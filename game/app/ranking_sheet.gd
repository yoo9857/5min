## 랭킹 창 (로비 상단 트로피 단추): 모드 칩(이야기 · 무한 모드) + 내 기록 표 + 순위 자리.
## 온라인 순위는 아직 없다 → 순위 자리에 안내 한 줄만. 무한 모드는 만들기 전까지 "준비 중".
class_name RankingSheet
extends ColorRect

const MODES: Array[String] = ["story", "endless"]
const PANEL_WIDTH := 600.0
const ROW_HEIGHT := 58.0

var _mode := "story"
var _chips: Dictionary = {}
var _rows: VBoxContainer
var _board_note: Label


func _ready() -> void:
	color = Color(0, 0, 0, 0.6)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	head.add_child(IconView.create("trophy", 44, UiTheme.GOLD))
	head.add_child(UiTheme.panel_label(T.t("ranking.title"), UiTheme.HEADING_SIZE))
	box.add_child(head)
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 10)
	box.add_child(chips)
	for mode: String in MODES:
		var chip := UiTheme.button(T.t("ranking.mode." + mode), 56)
		chip.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
		chip.custom_minimum_size.x = 200
		chip.pressed.connect(show_mode.bind(mode))
		chips.add_child(chip)
		_chips[mode] = chip
	var mine := UiTheme.panel_label(T.t("ranking.mine"), UiTheme.SMALL_SIZE, "accent")
	mine.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(mine)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	box.add_child(_rows)
	var board := UiTheme.panel_label(T.t("ranking.board"), UiTheme.SMALL_SIZE, "accent")
	board.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(board)
	_board_note = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "dim")
	_board_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_board_note)
	var close := UiTheme.button(T.t("settings.close"), 76)
	close.pressed.connect(func() -> void: visible = false)
	box.add_child(close)


func open() -> void:
	visible = true
	show_mode(_mode)


func current_mode() -> String:
	return _mode


## 기록 한 줄씩: [이름, 값] (테스트 · verify 가 본다)
func rows() -> Array:
	var out := []
	for row: Node in _rows.get_children():
		out.append([(row.get_child(0) as Label).text, (row.get_child(1) as Label).text])
	return out


func show_mode(mode_id: String) -> void:
	_mode = mode_id
	for id: String in _chips:
		var on: bool = id == mode_id
		(_chips[id] as Button).modulate = Color.WHITE if on else Color(0.6, 0.6, 0.65)
	for child: Node in _rows.get_children():
		child.queue_free()
		_rows.remove_child(child)
	if mode_id == "story":
		_row(T.t("ranking.stars"), "%d" % Profile.total_stars())
		_row(T.t("ranking.best_time"), clock(Profile.stat("best_sec")))
		_row(T.t("ranking.wins"), "%d / %d" % [int(Profile.stat("wins")), int(Profile.stat("plays"))])
		_row(T.t("ranking.kills"), "%d" % int(Profile.stat("total_kills")))
		_board_note.text = T.t("ranking.board_offline")
	else:
		_row(T.t("ranking.endless_best"), "—")
		_board_note.text = T.t("ranking.endless_soon")


static func clock(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d" % [s / 60, s % 60]


func _row(caption: String, value: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = ROW_HEIGHT
	var name_label := UiTheme.panel_label(caption, UiTheme.FONT_SIZE - 2)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var value_label := UiTheme.panel_label(value, UiTheme.FONT_SIZE)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	_rows.add_child(row)
