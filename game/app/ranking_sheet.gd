## 서버가 확인한 상위권과 내 주변을 한 목록에 표시한다. 기기 기록은 별도 화면과 오프라인에서 제공한다.
class_name RankingSheet
extends ColorRect

const Art := preload("res://game/ui/ranking_art.gd")
const CLOCK := preload("res://art/ui/battle/icon_time.png")
const STAR := preload("res://art/story/star_on.png")
const SideSkin := preload("res://game/ui/side_skin.gd")
const Portrait := preload("res://game/app/pages/collection_art.gd")
const StoryShortcut := preload("res://game/app/pages/story_shortcut.gd")
const RaidRules := preload("res://game/net/raid_rules.gd")
const NameReport := preload("res://game/app/name_report.gd")
const MODES: Array[String] = ["boss", "endless", "story"]
const PERIODS: Array[String] = ["week", "all"]
## 창의 칸 → 서버 판 (Backend.ranking 의 board)
const BOARDS := { "boss": "boss", "endless": "endless", "story": "stars" }
const PILL_WIDTH := 137.0
const NOTE_PX := 21

var _mode := ""
var _period := "week"
var _chips: Dictionary = {}
var _pills: Dictionary = {}
var _note: Label
var _portrait: Portrait
var _nickname: Label
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _board_note: Label
var _rank: Label
## 이번 주 판 위 한 줄: 지난주 정산 순위 · 보상 우편 (서버 last_week, 없으면 숨김)
var _last_week: Label
var _board: Art.Table
var _around: VBoxContainer
var _scores: PanelContainer
var _retry: Button
var _stats: PanelContainer
var _heading: Label
var _records_button: Art.Selector
var _dock: PanelContainer
var _jump: Art.Selector
var _target: Control
var _mark: Label
var _user: Label
var _self_face: Control
var _deadline := 0
var _next_check := 0
var _compact := false
var _space: Control
var _column: VBoxContainer
var _body: VBoxContainer
var _avatars := {}
var report: NameReport
var _hint: Label
## 내 순위 칸이 있을 자리인가 (신고 줄이 열린 동안은 그 줄이 대신한다)
var _docked := false
## 이번 주가 끝날 때까지 남은 초 (서버 답, 없으면 이 기기 시계로 셈)
var _ends_in := 0
## 창을 다시 열거나 다른 칸 · 기간을 고르면 이전 응답은 버린다.
var _ask := 0


func _ready() -> void:
	var box := SideSkin.mount(self,"ranking",T.t("ranking.title"))
	_column = box
	_space = box.get_meta("space") as Control
	_space.resized.connect(_fit_window)
	_fit_window()
	box.add_theme_constant_override("separation",9)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation",8)
	box.add_child(chips)
	for mode: String in MODES:
		var chip := Art.Selector.new(T.t("ranking.mode."+mode),68.,mode)
		chip.pressed.connect(_select_mode.bind(mode))
		chips.add_child(chip)
		_chips[mode] = chip
	var periods := HBoxContainer.new()
	periods.custom_minimum_size.y = 50
	periods.add_theme_constant_override("separation",7)
	box.add_child(periods)
	for period: String in PERIODS:
		var pill := Art.Selector.new(T.t("ranking.period."+period),50.)
		pill.custom_minimum_size.x = PILL_WIDTH
		pill.size_flags_horizontal = Control.SIZE_FILL
		pill.pressed.connect(_select_period.bind(period))
		periods.add_child(pill)
		_pills[period] = pill
	_note = ShopSkin.text("",NOTE_PX,Art.GOLD)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	periods.add_child(_note)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",12)
	header.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(header)
	_heading = ShopSkin.text(T.t("ranking.board"),25,Art.WHITE)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_heading)
	_last_week = ShopSkin.text("",20,Art.GOLD)
	_last_week.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_last_week.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_last_week.hide()
	header.add_child(_last_week)
	_records_button = Art.Selector.new(T.t("ranking.mine"),50.)
	_records_button.custom_minimum_size.x = 166.
	_records_button.size_flags_horizontal = Control.SIZE_FILL
	_records_button.pressed.connect(_toggle_stats)
	header.add_child(_records_button)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_scroll.scroll_deadzone = 11
	box.add_child(_scroll)
	var bar := _scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x = 8.
	bar.add_theme_stylebox_override("scroll",UiTheme.box(Color("0e182f"),Color.TRANSPARENT,0,2,3))
	for key: String in ["grabber","grabber_highlight","grabber_pressed"]:
		bar.add_theme_stylebox_override(key,UiTheme.box(Color("c6a05e"),Color("866941"),1,3,4))
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",15)
	_scroll.add_child(body)
	_scroll.resized.connect(_fit_rows,CONNECT_DEFERRED)
	_body = body
	body.minimum_size_changed.connect(_fit_window,CONNECT_DEFERRED)
	box.minimum_size_changed.connect(_fit_window,CONNECT_DEFERRED)
	_stats = _records()
	body.add_child(_stats)
	_board_note = ShopSkin.text("",23,Art.ICE,HORIZONTAL_ALIGNMENT_CENTER)
	_board_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board_note.custom_minimum_size.y = 90.
	_board_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.add_child(_board_note)
	_scores = PanelContainer.new()
	var margin := StyleBoxEmpty.new()
	margin.content_margin_right = 6.
	_scores.add_theme_stylebox_override("panel",margin)
	body.add_child(_scores)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation",8)
	_scores.add_child(lines)
	_board = Art.Table.new()
	lines.add_child(_board)
	_around = VBoxContainer.new()
	_around.add_theme_constant_override("separation",5)
	lines.add_child(_around)
	_hint = ShopSkin.text(T.t("ranking.report.hint"),18,Art.ICE,HORIZONTAL_ALIGNMENT_CENTER)
	_hint.custom_minimum_size.y = 36.
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fit(_hint,560.,18,13)
	lines.add_child(_hint)
	_retry = Art.Selector.new(T.t("side.reload"),64.)
	_retry.pressed.connect(func() -> void: show_mode(_mode))
	body.add_child(_retry)
	box.add_child(_pinned())
	report = NameReport.new()
	report.reported.connect(_load_board)
	report.visibility_changed.connect(_swap_dock)
	box.add_child(report)
	bar.value_changed.connect(_update_jump,CONNECT_DEFERRED)
	bar.changed.connect(_refresh_jump,CONNECT_DEFERRED)
	_board.sort_children.connect(_refresh_jump,CONNECT_DEFERRED)
	visibility_changed.connect(_visibility)
	set_process(false)


func _swap_dock() -> void:
	_dock.visible = _docked and not report.visible


func _fit_window() -> void:
	var frame := get_meta("side_frame") as Control
	var ideal := 1240.
	if _compact and _body!=null:
		ideal = 168.+_column.get_combined_minimum_size().y+_body.get_combined_minimum_size().y
	frame.custom_minimum_size.y = clampf(_space.size.y-38.,600.,ideal)


func _fit_rows() -> void:
	_board.fit_height(_scroll.size.y)


func _visibility() -> void:
	if not visible:
		_ask += 1
		set_process(false)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now<_next_check:
		return
	_ends_in = ceili((_deadline-now)/1000.)
	if _ends_in<=0:
		show_mode(_mode)
		return
	_next_check = mini(_deadline,now+1000*(1+_ends_in%60))
	_update_note()


func _pinned() -> Control:
	_dock = PanelContainer.new()
	var pad := StyleBoxEmpty.new()
	pad.set_content_margin_all(13.)
	_dock.add_theme_stylebox_override("panel",pad)
	_dock.draw.connect(Art.inset.bind(_dock,Art.JADE))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",10)
	_dock.add_child(line)
	_self_face = Control.new()
	_self_face.custom_minimum_size = Vector2(66.,69.)
	line.add_child(_self_face)
	var labels := VBoxContainer.new()
	labels.add_theme_constant_override("separation",1)
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(labels)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation",5)
	labels.add_child(title)
	_user = ShopSkin.text("",23,Art.WHITE)
	_user.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_user.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_child(_user)
	_mark = UiTheme.label("",24,Art.WHITE)
	title.add_child(_mark)
	_rank = ShopSkin.text("",22,Art.JADE)
	labels.add_child(_rank)
	_jump = Art.Selector.new(T.t("ranking.around"),66.)
	_jump.size_flags_horizontal = Control.SIZE_FILL
	_jump.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_jump.custom_minimum_size.x = 188.
	_jump.pressed.connect(_jump_to_row)
	line.add_child(_jump)
	_dock.hide()
	return _dock


func _toggle_stats() -> void:
	var show_local := not _stats.visible
	_compact = show_local or _board.get_child_count()<3
	_records_button.select(show_local)
	_stats.visible = show_local
	_scores.visible = not show_local
	_dock.visible = not show_local
	_scroll.scroll_vertical = 0
	_heading.visible = not _last_week.visible and not show_local
	_heading.text = T.t("ranking.board")
	_records_button.text = T.t("ranking.to_board" if show_local else "ranking.mine")
	_records_button.accessibility_name = _records_button.text
	_update_jump(0.)
	_fit_window.call_deferred()


func _jump_to_row() -> void:
	if not is_instance_valid(_target):
		return
	if _jump.to_top:
		_scroll.scroll_vertical = 0
	else:
		_scroll.scroll_vertical += roundi(_target_at()-_scroll.size.y*0.5)
	_refresh_jump.call_deferred()


## 내 줄의 가운데가 목록 칸에서 얼마나 아래인가 (가로에서는 창이 커져 있어 목록의 좌표로 되돌린다)
func _target_at() -> float:
	return (_scroll.get_global_transform().affine_inverse()*_target.get_global_rect().get_center()).y


func _update_jump(value: float) -> void:
	if not is_instance_valid(_target) or not _dock.visible:
		return
	var center := _target_at()
	var inside := center>=Art.STEP*0.4 and center<_scroll.size.y-Art.STEP*0.4
	var up := value>0. and inside
	_jump.to_top = up
	_jump.visible = value>0. or not inside
	_jump.direction = -1 if up or center<0. else 1
	_jump.text = T.t("ranking.back_top" if up else "ranking.around")
	_jump.accessibility_name = _jump.text
	_jump.queue_redraw()


func _records() -> PanelContainer:
	var card := PanelContainer.new()
	var padding := StyleBoxEmpty.new()
	padding.set_content_margin_all(21.)
	card.add_theme_stylebox_override("panel",padding)
	card.draw.connect(Art.inset.bind(card,Art.GOLD))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 20)
	card.add_child(line)
	_portrait = Portrait.new()
	_portrait.thumbnail = true
	_portrait.custom_minimum_size = Vector2(181, 239)
	line.add_child(_portrait)
	_nickname = ShopSkin.text("", 22, ShopSkin.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_nickname.add_theme_color_override("font_color",Color("311804"))
	_nickname.add_theme_constant_override("outline_size",0)
	ShopSkin.place(_portrait, _nickname, 9, -37, -9, -4, Rect2(0, 1, 1, 0))
	var stats := VBoxContainer.new()
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 7)
	line.add_child(stats)
	stats.add_child(ShopSkin.header(T.t("ranking.mine")))
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 3)
	stats.add_child(_rows)
	return card


func open() -> void:
	visible = true
	if _mode == "":
		_mode = default_mode()
	show_mode(_mode)


## 처음 여는 칸: 보스가 열렸으면 보스 타임어택, 아니면 이야기 (아직 겨룰 기록이 없는 사람)
static func default_mode() -> String:
	return "boss" if StoryShortcut.boss_unlocked() else "story"


func current_mode() -> String:
	return _mode


func current_period() -> String:
	return "all" if _mode == "story" else _period


## 같은 탭을 다시 누르면 첫 기록으로 돌아간다. 겹치는 서버 요청과 목록 깜박임을 막는다.
func _select_mode(mode_id: String) -> void:
	if mode_id == _mode:
		(_chips[mode_id] as Art.Selector).select(true)
		_scroll.scroll_vertical = 0
	else:
		show_mode(mode_id)


func _select_period(period: String) -> void:
	if period == _period:
		(_pills[period] as Art.Selector).select(true)
		_scroll.scroll_vertical = 0
	else:
		_period = period
		show_mode(_mode)


## 기록 한 줄씩 [이름, 값]
func rows() -> Array:
	var out := []
	for row: Node in _rows.get_children():
		out.append([(row.get_child(0) as Label).text, (row.get_child(1) as Label).text])
	return out


func show_mode(mode_id: String) -> void:
	_mode = mode_id
	report.hide()
	_scroll.scroll_vertical = 0
	for id: String in _chips:
		(_chips[id] as Art.Selector).select(id==mode_id)
	var timed := mode_id!="story"
	for id: String in _pills:
		var pill: Art.Selector = _pills[id]
		pill.visible = timed
		pill.select(id==_period)
	set_process(false)
	_ends_in = week_left(ServerClock.now())
	_update_note()
	_portrait.display(Profile.selected_class())
	_portrait.mark(true, false)
	_nickname.text = Profile.nickname()
	_fit(_nickname, _portrait.custom_minimum_size.x - 18, 22, 16)
	for child: Node in _rows.get_children():
		child.queue_free()
		_rows.remove_child(child)
	match mode_id:
		"boss":
			var record := RaidRules.record(Profile.data.get("raid", {}) as Dictionary)
			var best := int(record.get("best_ms", 0))
			_row(T.t("ranking.endless_best"), boss_clock(best) if best > 0 else "—")
			_row(T.t("ranking.wins"), "%s / %s" % [T.number(int(record.get("wins", 0))), T.number(int(record.get("plays", 0)))])
			_row(T.t("ranking.kills"), T.number(int(record.get("kills", 0))))
		"endless":
			_row(T.t("ranking.endless_best"), EndlessPlan.clock(Profile.endless_best_sec()) if Profile.endless_best_sec() > 0.0 else "—")
			_row(T.t("ranking.endless_ring"), T.t("endless.ring", [Profile.endless_best_ring()]) if Profile.endless_best_ring() > 0 else "—")
		_:
			_row(T.t("ranking.stars"), "%d" % Profile.total_stars())
			_row(T.t("ranking.best_time"), clock(Profile.stat("best_sec")))
			_row(T.t("ranking.wins"), "%s / %s" % [T.number(int(Profile.stat("wins"))), T.number(int(Profile.stat("plays")))])
			_row(T.t("ranking.kills"), T.number(int(Profile.stat("total_kills"))))
	_load_board()


## 기간 줄의 오른쪽 한 줄: 이번 주 = 초기화까지 남은 시간, 역대 = 무엇으로 겨루는지, 이야기 = 별 순서 (알약이 없어 가운데)
func _update_note() -> void:
	var timed := _mode != "story"
	var text := T.t("ranking.story_note")
	if timed and _period == "week":
		text = T.t("ranking.resets", [time_left(_ends_in)])
	elif timed:
		text = T.t("ranking.boss_note" if _mode == "boss" else "ranking.endless_note")
	_note.text = text
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if timed else HORIZONTAL_ALIGNMENT_CENTER
	var room := SideSkin.WIDTH - SideSkin.INSET * 2.0 - (PILL_WIDTH * 2.0 + 24.0 if timed else 0.0)
	_fit(_note, room, NOTE_PX, 16)


## 한 줄 글이 칸을 넘으면 글자를 줄인다 (칸 크기는 언어와 상관없이 그대로)
static func _fit(label: Label, room: float, largest: int, smallest: int) -> void:
	var font := label.get_theme_font("font")
	var px := largest
	px = FitText.size(font, label.text, px, smallest, room)
	label.add_theme_font_size_override("font_size", px)


func _row(caption: String, value: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 40
	row.add_theme_constant_override("separation", 10)
	var label := ShopSkin.text(caption, 22, ShopSkin.MUTED)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	var score := UiTheme.label(value, 27, ShopSkin.IVORY)
	score.add_theme_constant_override("outline_size", 3)
	row.add_child(score)
	_rows.add_child(row)


## 순위 한 줄씩 [순위와 닉네임, 점수] (위 줄)
func board_rows() -> Array:
	return _lines(_board)


## 내 주변 줄 [순위와 닉네임, 점수] (위 줄 밖일 때만)
func around_rows() -> Array:
	return _lines(_around)


func _lines(box: Container) -> Array:
	var out := []
	for entry: Node in box.get_children():
		if entry.has_meta("score"):
			out.append([(entry as Control).accessibility_name,entry.get_meta("score")])
	return out


## 기간 줄의 글 (테스트 · 증거용)
func note_text() -> String:
	return _note.text


func rank_text() -> String:
	return _rank.text


## 지난주 줄 (숨겨져 있으면 "")
func last_week_text() -> String:
	return _last_week.text if _last_week.visible else ""


func _clear_board() -> void:
	_target = null
	_avatars.clear()
	_stats.show()
	_docked = false
	_dock.hide()
	_records_button.hide()
	_records_button.select(false)
	_records_button.text = T.t("ranking.mine")
	_records_button.accessibility_name = _records_button.text
	_heading.text = T.t("ranking.mine")
	_heading.hide()
	_board.podium = false
	for box: Control in [_board,_around,_self_face]:
		for child: Node in box.get_children():
			child.queue_free()
			box.remove_child(child)
	_scores.hide()
	_retry.hide()
	_rank.text = ""
	_last_week.text = ""
	_last_week.hide()
	_board_note.show()


func _load_board() -> void:
	_compact = false
	_clear_board()
	_ask += 1
	var ask := _ask
	_board_note.text = T.t("ranking.loading")
	Backend.ranking(str(BOARDS[_mode]), current_period(), func(result: Dictionary) -> void:
		if ask == _ask and is_visible_in_tree():
			_show_board(result))


func _show_board(result: Dictionary) -> void:
	_clear_board()
	_compact = not bool(result["ok"]) or (result.get("top",[]) as Array).size()<3
	_fit_window.call_deferred()
	if not bool(result["ok"]):
		var error := str(result.get("error",""))
		var local := not Backend.is_online() and error==Backend.ERR_OFFLINE
		if local:
			_board_note.text = T.t("ranking.connect")
		elif error=="unauthorized":
			_board_note.text = T.t("account.err.login_expired")
		else:
			_board_note.text = NetText.error(error)
		_retry.visible = not local
		return
	if int(result.get("ends_in",0))>0:
		_ends_in = int(result["ends_in"])
		_update_note()
	if current_period()=="week":
		_deadline = Time.get_ticks_msec()+_ends_in*1000
		_next_check = Time.get_ticks_msec()+1000
		set_process(true)
	_show_last_week(result.get("last_week"))
	var top: Array = result.get("top",[])
	if top.is_empty():
		_board_note.text = T.t("ranking.empty")
		return
	var me: Dictionary = result.me if result.get("me") is Dictionary else {}
	var place := int(me.get("rank",0))
	var ranked := place>0 and not bool(me.get("hidden",false))
	if bool(me.get("hidden",false)):
		_rank.text = T.t("ranking.hidden")
	elif ranked:
		_rank.text = T.t("ranking.me",[place])
		var pct := top_percent(place,int(result.get("total",0)))
		if pct>0:
			_rank.text += "  ·  " + T.t("ranking.top_pct",[pct])
	else:
		_rank.text = T.t("ranking.unranked")
	_mark.text = _score(me) if ranked else ""
	_user.text = str(me.get("nickname",""))
	if _user.text.is_empty():
		_user.text = Profile.nickname()
	_fit(_rank,309.,22,16)
	_fit(_user,181.,23,16)
	var cls := str(me.get("class_id",""))
	var face := _face(cls if not cls.is_empty() else Profile.selected_class(),true,62.)
	face.position = Vector2(2.,3.)
	face.size = face.custom_minimum_size
	_self_face.add_child(face)
	_stats.hide()
	_board_note.hide()
	_scores.show()
	_docked = true
	_swap_dock()
	_records_button.show()
	_jump.hide()
	_heading.text = T.t("ranking.board")
	_heading.visible = not _last_week.visible
	_board.podium = top.size()>=3 and int(top[0].rank)==1 and int(top[1].rank)==2 and int(top[2].rank)==3
	for entry: Dictionary in top:
		var row := _board_row(entry,_board.podium and _board.get_child_count()<3)
		_board.add_child(row)
		if ranked and (bool(entry.get("me",false)) or int(entry.rank)==place):
			_target = row
	var around: Array = result.get("around",[])
	if ranked and not around.is_empty():
		var caption := ShopSkin.text(T.t("ranking.around"),22,Art.JADE,HORIZONTAL_ALIGNMENT_CENTER)
		caption.custom_minimum_size.y = 48.
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_around.add_child(caption)
		for entry: Dictionary in around:
			var row := _board_row(entry,false)
			row.custom_minimum_size.y = Art.STEP
			_around.add_child(row)
			if bool(entry.get("me",false)) or int(entry.rank)==place:
				_target = row
	_hint.visible = top.any(func(entry: Dictionary) -> bool: return str(entry.get("ref","")) != "")
	_around.visible = _around.get_child_count()>0
	_fit_rows()
	_board.update_minimum_size()
	_board.queue_sort()
	_refresh_jump.call_deferred()


func _refresh_jump() -> void:
	_update_jump(_scroll.scroll_vertical)


## 이번 주 판에만: 지난주 정산 순위 (+ 보상 우편을 보냈으면 그 말). 월요일 아침 이번 주 판이 비어 있어도 보인다
func _show_last_week(last: Variant) -> void:
	if current_period() != "week" or not last is Dictionary or int((last as Dictionary).get("rank", 0)) <= 0:
		return
	var mailed := bool((last as Dictionary).get("mailed", false))
	_last_week.text = T.t("ranking.last_week" if mailed else "ranking.last_week_plain", [int((last as Dictionary)["rank"])])
	_heading.hide()
	_fit(_last_week,438.,20,15)
	_last_week.show()


func _board_row(entry: Dictionary,podium: bool) -> Control:
	var place := int(entry["rank"])
	var mine := bool(entry.get("me",false))
	var nickname := str(entry.get("nickname",""))
	if nickname.is_empty():
		nickname = T.t("profile.default_name")
	var strip := Control.new()
	strip.custom_minimum_size.y = 66. if not podium else Art.HEIGHT-28.
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.accessibility_name = T.t("ranking.row",[place,nickname])
	strip.set_meta("score",_score(entry))
	var text := T.t("ranking.row",[place,""]).strip_edges()
	var detail := _detail(entry)
	var tone := Art.JADE if mine else Art.WHITE
	if podium:
		var tint: Color = Art.MEDALS[place-1]
		strip.draw.connect(Art.podium.bind(strip,place,mine))
		var span: float = Art.CREST_SIZES[place-1]
		var face_width: float = Art.FACE_SIZES[place-1]
		var face := _face(str(entry.get("class_id","")),mine,face_width,place)
		var half := face_width*0.5
		var y: float = Art.FACE_AT[place-1]
		ShopSkin.place(strip,face,-half,y-half,half,y+half,Rect2(0.5,0,0,0))
		Art.insignia(strip,place)
		var medal := UiTheme.label(str(place),24 if place==1 else 22,Art.WHITE)
		medal.add_theme_constant_override("outline_size",4)
		var center: float = y+(Art.CREST_PLATE[place-1]-Art.CREST_HOLE[place-1])*span
		ShopSkin.place(strip,medal,-27.,center-16.,27.,center+16.,Rect2(0.5,0,0,0))
		var who := ShopSkin.text(nickname,23,tone,HORIZONTAL_ALIGNMENT_CENTER)
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_fit(who,163.,23,16)
		var shift := 1. if detail.is_empty() else -6.
		ShopSkin.place(strip,who,16.,-101.+shift,-16.,-69.+shift,Rect2(0,1,1,0))
		var value := ShopSkin.text(_score(entry),27,tint,HORIZONTAL_ALIGNMENT_CENTER)
		ShopSkin.place(strip,value,6.,-71.+shift,-6.,-36.+shift,Rect2(0,1,1,0))
		if detail.is_empty():
			ShopSkin.place(strip,_unit_icon(),-12.,-42.,12.,-18.,Rect2(0.5,1,0,0))
		if not detail.is_empty():
			var note := ShopSkin.text(detail,18,Art.ICE,HORIZONTAL_ALIGNMENT_CENTER)
			ShopSkin.place(strip,note,12.,-43.,-12.,-16.,Rect2(0,1,1,0))
	else:
		strip.draw.connect(Art.line.bind(strip,place,mine))
		var rank := ShopSkin.text(text,22,Art.JADE if mine else Art.ICE,HORIZONTAL_ALIGNMENT_CENTER)
		_fit(rank,72.,22,14)
		ShopSkin.place(strip,rank,6.,0.,80.,0.,Rect2(0,0,0,1))
		var face := _face(str(entry.get("class_id","")),mine,54.)
		ShopSkin.place(strip,face,100.,-27.,154.,27.,Rect2(0,0.5,0,0))
		var who := ShopSkin.text(nickname,24,tone)
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ShopSkin.place(strip,who,170.,-19. if detail.is_empty() else -33.,-198.,19. if detail.is_empty() else 4.,Rect2(0,0.5,1,0))
		if not detail.is_empty():
			var note := ShopSkin.text(detail,18,Art.ICE)
			ShopSkin.place(strip,note,170.,2.,-198.,31.,Rect2(0,0.5,1,0))
		var value := ShopSkin.text(_score(entry),26,tone,HORIZONTAL_ALIGNMENT_RIGHT)
		ShopSkin.place(strip,value,-190.,0.,-46.,0.,Rect2(1,0,0,1))
		ShopSkin.place(strip,_unit_icon(),-38.,-15.,-8.,15.,Rect2(1,0.5,0,0))
	if str(entry.get("ref","")) != "":
		ShopSkin.place(strip,_report_key(entry,nickname),0.,0.,0.,0.,Rect2(0,0,1,1))
	return strip


## 남의 줄 전체가 신고 단추다 (밀어서 넘기는 것은 목록이 받는다)
func _report_key(entry: Dictionary,nickname: String) -> Button:
	var key := Button.new()
	key.flat = true
	key.mouse_filter = Control.MOUSE_FILTER_PASS
	key.accessibility_name = T.t("ranking.report.ask",[nickname])
	for state: String in ["normal","focus","disabled","pressed","hover","hover_pressed"]:
		key.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var board: String = BOARDS[current_mode()]
	var period := current_period()
	key.pressed.connect(func() -> void:
		report.ask(nickname,func(done: Callable) -> void: Backend.report_name(board,period,str(entry["ref"]),done)))
	return key


## 줄 왼쪽 동그란 얼굴: 그 기록을 세운 용사 (서버가 모르면 처음 용사)
func _face(class_id: String,mine: bool,diameter: float,place := 0) -> Control:
	var hero := class_id if GameDB.classes.has(class_id) else str(GameDB.bal("gacha.starter_class", ""))
	var holder := Control.new()
	holder.custom_minimum_size = Vector2.ONE * diameter
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_meta("class_id", hero)
	if not _avatars.has(hero):
		_avatars[hero] = Art.face_texture(hero)
		if _avatars[hero]==null and GameDB.classes.has(hero):
			_avatars[hero] = Portrait.avatar(hero)
	holder.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	holder.draw.connect(Art.portrait.bind(holder,_avatars[hero],mine,place))
	return holder


## 닉네임 아래 작은 글: 보스 = 남은 수호석 (같은 시간이면 앞서는 값), 무한 모드 = 다다른 고리
func _detail(entry: Dictionary) -> String:
	match _mode:
		"boss":
			return T.t("ranking.stone", [roundi(float(entry.get("tiebreak", 0.0)) * 100.0)])
		"endless":
			return T.t("endless.ring", [EndlessPlan.ring_at(float(entry["score"]))])
	return ""


func _unit_icon() -> Control:
	var star := TextureRect.new()
	star.texture = CLOCK if _mode == "endless" or _mode == "boss" else STAR
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	star.custom_minimum_size = Vector2.ONE * 24
	return star


func _score(entry: Dictionary) -> String:
	match _mode:
		"boss":
			return boss_clock(float(entry["score"]))
		"endless":
			return EndlessPlan.clock(float(entry["score"]))
	return "%d" % int(entry["score"])


static func clock(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d" % [s / 60, s % 60]


## 보스 기록: 분:초.백분의 일초 (77000 ms → 1:17.00)
static func boss_clock(ms: float) -> String:
	var hundredths := maxi(0, roundi(ms / 10.0))
	return "%d:%02d.%02d" % [hundredths / 6000, (hundredths / 100) % 60, hundredths % 100]


## 내 순위가 전체의 상위 몇 % 안인지 (1 ~ 100, 모르면 0)
static func top_percent(place: int, total: int) -> int:
	if place <= 0 or total <= 0:
		return 0
	return clampi(ceili(place * 100.0 / total), 1, 100)


## 남은 시간 한 줄: 하루 넘게 = 일 · 시간, 한 시간 넘게 = 시간 · 분, 그 밑 = 분 (1분 아래는 1분)
static func time_left(sec: int) -> String:
	var s := maxi(sec, 60)
	if s >= 86400:
		return T.t("ranking.left_dh", [s / 86400, (s % 86400) / 3600])
	if s >= 3600:
		return T.t("ranking.left_hm", [s / 3600, (s % 3600) / 60])
	return T.t("ranking.left_m", [s / 60])


## 이번 주(서버 날짜 = UTC + backend.day_offset_hours 의 월요일 0시부터)가 끝날 때까지 남은 초. 서버 답이 오기 전 · 연결되지 않았을 때 쓴다
static func week_left(unix: int) -> int:
	var offset := int(float(GameDB.bal("backend.day_offset_hours", 9)) * 3600.0)
	var day := floori(float(unix + offset) / 86400.0)
	var weekday := posmod(day + 3, 7)
	return (day - weekday + 7) * 86400 - offset - unix
