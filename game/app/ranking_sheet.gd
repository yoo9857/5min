## 랭킹 창 (로비 상단 트로피 단추): 모드 칩(이야기 · 무한 모드) + 내 기록 표 + 순위 자리.
## 순위: 서버가 있으면(Backend http) 위에서 BOARD_ROWS 명 + 내 순위, 없으면 안내 한 줄. 무한 모드는 만들기 전까지 "준비 중".
class_name RankingSheet
extends ColorRect

const MODES: Array[String] = ["story", "endless"]
const PANEL_WIDTH := 600.0
const ROW_HEIGHT := 58.0
const BOARD_ROWS := 10
const BOARD_ROW_HEIGHT := 40.0

var _mode := "story"
var _chips: Dictionary = {}
var _rows: VBoxContainer
var _board_note: Label
## 서버 순위 줄 (이야기 = 별 순위)
var _board: VBoxContainer
## 지금 기다리는 순위 요청 번호 (창을 다시 열면 앞의 응답은 버린다)
var _ask := 0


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
	_board = VBoxContainer.new()
	_board.add_theme_constant_override("separation", 2)
	box.add_child(_board)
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
		_load_board("stars")
	else:
		_row(T.t("ranking.endless_best"), EndlessPlan.clock(Profile.endless_best_sec()) if Profile.endless_best_sec() > 0.0 else "—")
		_row(T.t("ranking.endless_ring"), T.t("endless.ring", [Profile.endless_best_ring()]) if Profile.endless_best_ring() > 0 else "—")
		_load_board("endless_best")


## 순위 줄들 (테스트 · verify 가 본다): [왼쪽 글, 오른쪽 글]
func board_rows() -> Array:
	var out := []
	for row: Node in _board.get_children():
		out.append([(row.get_child(0) as Label).text, (row.get_child(1) as Label).text])
	return out


func _clear_board() -> void:
	for child: Node in _board.get_children():
		child.queue_free()
		_board.remove_child(child)


func _load_board(board: String) -> void:
	_clear_board()
	_ask += 1
	var ask := _ask
	_board_note.text = T.t("ranking.loading")
	Backend.ranking(board, func(result: Dictionary) -> void:
		if ask == _ask:
			_show_board(result))


func _show_board(result: Dictionary) -> void:
	_clear_board()
	if not bool(result["ok"]):
		_board_note.text = T.t("ranking.board_offline") if str(result.get("error", "")) == Backend.ERR_OFFLINE else NetText.error(str(result["error"]))
		return
	var top: Array = result.get("top", [])
	var me: Variant = result.get("me")
	_board_note.text = T.t("ranking.empty") if top.is_empty() else (T.t("ranking.me", [int((me as Dictionary)["rank"])]) if me is Dictionary else "")
	for raw: Variant in top.slice(0, BOARD_ROWS):
		var entry: Dictionary = raw
		var shown_name := str(entry.get("nickname", ""))
		var line := HBoxContainer.new()
		line.custom_minimum_size.y = BOARD_ROW_HEIGHT
		var who := UiTheme.panel_label(T.t("ranking.row", [int(entry["rank"]), shown_name if shown_name != "" else T.t("profile.default_name")]),
				UiTheme.SMALL_SIZE + 2, "accent" if bool(entry.get("me", false)) else "text")
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(who)
		var score := UiTheme.panel_label(EndlessPlan.clock(float(entry["score"])) if _mode == "endless" else "%d" % int(entry["score"]), UiTheme.SMALL_SIZE + 2)
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(score)
		_board.add_child(line)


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
