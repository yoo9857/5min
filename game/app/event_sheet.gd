## 이벤트 창 (로비 지도 옆 [이벤트]): 양피지 판 위에
##   위 = 이벤트 칩들 (진행 중 → 지금 뽑기 시즌 → 곧 시작 "D-n", 넘치면 다음 줄로), 받을 것이 있는 칩에는 빨간 점
##   가운데 = 배너 (그 이벤트 그림 · 색 · 이름 · 기간 · 남은 날) + 설명
##   아래 = 이벤트 내용: 미션 이벤트 = 미션 줄들 (RewardUi.mission_row, 기간 누적) / 출석 이벤트 = 날짜 칸 + [오늘 보상 받기]
##          / 뽑기 시즌 = 픽업 셋 + [뽑으러 가기] / 곧 시작 = 같은 내용을 잠긴 채 미리 보기
## 표: data/source/events.csv · event_missions.csv · event_login.csv, 뽑기 시즌은 gacha_seasons.csv. 받기는 Backend.claim_event_mission · claim_event_login.
class_name EventSheet
extends ColorRect

signal notice_requested(text: String)
## 받았다 (로비가 지갑 · 빨간 점을 다시 그린다)
signal claimed
## [이동] · [뽑으러 가기] (action = missions.csv event 또는 pull)
signal go_requested(action: String)

const Opt := preload("res://game/ui/option_skin.gd")
const SideSkin := preload("res://game/ui/side_skin.gd")
const Halves := preload("res://game/ui/window_halves.gd")
const MissionRow := preload("res://game/ui/mission_row.gd")
const CHIP_HEIGHT := 58.0
const BANNER_HEIGHT := 200.0
const BODY_HEIGHT := 620.0
const FOOT_HEIGHT := 80.0
## 가로 두 칸의 높이 (미션 여섯 줄): 탭을 바꿔도 창 크기가 그대로다
const WIDE_HEIGHT := 676.0
const WIDE_COLUMNS := 4
## 미션이 이만큼 이하면 줄을 크게 (남는 자리를 채운다)
const FEW := 4
const DOT := 18.0
const DESC_PAD := 12.0
## 설명을 두 줄로 나눌 수 있는 자리 (이 글자 뒤)
const BREAKS := " 、，"
const STOPS := ".!。！"
const PICK_ART := 124.0
const PICK_HEIGHT := 112.0
## 칩 · 카드 id: 이벤트 id, 뽑기 시즌은 이 앞붙이 + 시즌 id
const SEASON_PREFIX := "season:"

## 지금 고른 카드 id
var selected := ""
## 카드 id → 칩 단추
var chips: Dictionary = {}
## 미션 이벤트: 미션 id → 줄 단추 (테스트 · verify 가 본다)
var buttons: Dictionary = {}
## 출석 이벤트의 [오늘 보상 받기]
var login_button: Button
var _chip_row: GridContainer
var _banner: EventBanner
var _desc: Label
var _about := ""
var _body: VBoxContainer
var _footer: Button
var _halves: Halves
var _list: SideSkin.Body
var _cells: Array[Control] = []
var _waiting := false
var _clock := 0.0
var _date := ""


func _ready() -> void:
	var box := Opt.mount(self, "event", T.t("event.title"))
	_chip_row = GridContainer.new()
	_chip_row.columns = 2
	_chip_row.add_theme_constant_override("h_separation", 8)
	_chip_row.add_theme_constant_override("v_separation", 8)
	box.add_child(_chip_row)
	_banner = EventBanner.new()
	_banner.custom_minimum_size = Vector2(0, BANNER_HEIGHT)
	box.add_child(_banner)
	_desc = Opt.ink("", UiTheme.SMALL_SIZE + 1)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = DESC_PAD
	pad.content_margin_right = DESC_PAD
	_desc.add_theme_stylebox_override("normal", pad)
	box.add_child(_desc)
	_body = Opt.scroll(box, BODY_HEIGHT)
	_list = _body.get_meta("scroll")
	_list.gutter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_footer = Opt.command("", FOOT_HEIGHT, true)
	_footer.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE)
	_footer.pressed.connect(_on_footer)
	box.add_child(_footer)
	_halves = Halves.new(self, box, _list, [_banner, _desc, _footer] as Array[Control])
	_halves.turned.connect(_arrange)
	_halves.follow()
	_desc.resized.connect(_balance)
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())
	resized.connect(_fit_banner)
	_fit_banner()
	if visible:
		refresh()


## 가로 두 칸: 탭은 위에 한 줄, 왼쪽에 큰 배너 · 설명 · 단추, 오른쪽에 내용
func _arrange(on: bool) -> void:
	_chip_row.columns = WIDE_COLUMNS if on else 2
	_banner.size_flags_vertical = Control.SIZE_EXPAND_FILL if on else Control.SIZE_FILL
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if on else HORIZONTAL_ALIGNMENT_LEFT
	_level()
	_fit_banner()


## 탭마다 내용의 길이가 달라도 창은 같은 크기로. 짧은 내용은 칸이 커져 자리를 채운다
func _level() -> void:
	var more := maxf(0.0, _desc.size.y - _desc.get_line_height()) if _desc.get_line_count() <= 2 else 0.0
	_list.least = WIDE_HEIGHT if _halves.wide else BODY_HEIGHT - more - (FOOT_HEIGHT + 12.0 if _footer.visible else 0.0)
	_list.target = _list.least
	_list.adjust.call_deferred()


func _fit_banner() -> void:
	_banner.custom_minimum_size.y = clampf(size.y - 1000.0, 156, BANNER_HEIGHT)
	for cell: Control in _cells:
		cell.custom_minimum_size.y = clampf(RewardUi.Day.HEIGHT - ceilf((1040.0 - size.y) * 0.32), 132, RewardUi.Day.HEIGHT)


func _on_footer() -> void:
	match card_kind(selected):
		"login":
			claim_login()
		"season":
			visible = false
			go_requested.emit("pull")


## 열면 받을 것이 있는 첫 카드 (없으면 맨 앞)
func open(card_id: String = "") -> void:
	visible = true
	var ids := cards()
	if card_id == "" or not ids.has(card_id):
		card_id = ""
		for id: String in ids:
			if card_claimable(id):
				card_id = id
				break
	select(card_id if card_id != "" else (ids[0] if not ids.is_empty() else ""))


## 보이는 카드들: 진행 중 이벤트 (order) → 지금 뽑기 시즌 → 곧 시작하는 이벤트
static func cards() -> Array[String]:
	var out: Array[String] = Profile.events_open()
	var season := Gacha.season()
	if not season.is_empty():
		out.append(SEASON_PREFIX + str(season["id"]))
	out.append_array(Profile.events_soon())
	return out


static func card_kind(card_id: String) -> String:
	if card_id.begins_with(SEASON_PREFIX):
		return "season"
	return str((GameDB.events.get(card_id, {}) as Dictionary).get("kind", ""))


static func card_soon(card_id: String) -> bool:
	return Profile.events_soon().has(card_id)


static func card_claimable(card_id: String) -> bool:
	return not card_id.begins_with(SEASON_PREFIX) and Profile.event_claimable(card_id)


static func card_name(card_id: String) -> String:
	if card_id.begins_with(SEASON_PREFIX):
		return Gacha.season_name(Gacha.season())
	return T.t("event.%s.name" % card_id)


## 미션 이벤트의 줄 상태: ready · doing · claimed · later(곧 시작)
static func mission_state(event_id: String, mission_id: String) -> String:
	if card_soon(event_id):
		return "later"
	if Profile.event_mission_claimed(event_id, mission_id):
		return "claimed"
	return "ready" if Profile.event_mission_done(event_id, mission_id) else "doing"


func select(card_id: String) -> void:
	selected = card_id
	(_body.get_meta("scroll") as ScrollContainer).scroll_vertical = 0
	refresh()


func refresh() -> void:
	_date = Gacha.today()
	var ids := cards()
	if not ids.has(selected):
		selected = ids[0] if not ids.is_empty() else ""
	_build_chips(ids)
	_chip_row.visible = ids.size() > 1
	_banner.visible = selected != ""
	_fill_banner()
	for child: Node in _body.get_children():
		child.queue_free()
		_body.remove_child(child)
	buttons.clear()
	_cells.clear()
	login_button = null
	_footer.visible = false
	if selected == "":
		_about = T.t("event.none")
		_desc.text = _about
		return
	match card_kind(selected):
		"missions":
			_fill_missions()
		"login":
			_fill_login()
		"season":
			_fill_season()
	_level()


## 미션 이벤트 [받기]
func claim_mission(mission_id: String) -> void:
	if _waiting or not Profile.event_is_open(selected) or mission_state(selected, mission_id) != "ready":
		return
	_waiting = true
	for button: Button in buttons.values():
		button.disabled = true
	if buttons.has(mission_id):
		(buttons[mission_id] as Button).text = T.t("daily.collecting")
	Backend.claim_event_mission(selected, mission_id, func(result: Dictionary) -> void:
		_waiting = false
		if bool(result["ok"]):
			SideSkin.celebrate(self, buttons.get(mission_id), result)
		_finish(result))


## 출석 이벤트 [오늘 보상 받기]
func claim_login() -> void:
	if _waiting or not Profile.event_login_ready(selected):
		return
	_waiting = true
	if login_button != null:
		login_button.disabled = true
		login_button.text = T.t("daily.collecting")
	var at := Profile.event_login_count(selected)
	if at < _cells.size():
		(_cells[at] as Button).disabled = true
	var requested := selected
	Backend.claim_event_login(selected, func(result: Dictionary) -> void:
		_waiting = false
		_finish(result)
		if bool(result["ok"]) and selected == requested:
			SideSkin.celebrate(self, _cells[at] if at < _cells.size() else _footer, result, at == _cells.size() - 1)
			RewardUi.stamp(_cells, at))


func _finish(result: Dictionary) -> void:
	if not bool(result["ok"]):
		Sfx.play("deny")
		var error := str(result.get("error", ""))
		var known := { Backend.ERR_NOT_DONE: "daily.not_done", Backend.ERR_ALREADY: "daily.already", Backend.ERR_CLOSED: "event.closed" }
		notice_requested.emit(T.t(known[error]) if known.has(error) else NetText.error(error))
		refresh()
		return
	Sfx.play("supply")
	notice_requested.emit(T.t("event.got", [RewardUi.text(result)]))
	refresh()
	claimed.emit()


func _build_chips(ids: Array[String]) -> void:
	for child: Node in _chip_row.get_children():
		child.queue_free()
		_chip_row.remove_child(child)
	chips.clear()
	for id: String in ids:
		var on := id == selected
		var soon := card_soon(id)
		var title := (T.t("event.soon_tag", [Gacha.days_until(_start(id))]) + "   " if soon else "") + card_name(id)
		var chip := Opt.action(title, CHIP_HEIGHT, on)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.accessibility_name = title
		chip.add_theme_font_size_override("font_size", 22)
		chip.pressed.connect(select.bind(id))
		var dot := Panel.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.DANGER, Color(0.4, 0.05, 0.05), 2, 0, int(DOT * 0.5)))
		dot.size = Vector2(DOT, DOT)
		dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left = -DOT
		dot.offset_bottom = DOT
		dot.visible = card_claimable(id)
		chip.add_child(dot)
		chip.set_meta("dot", dot)
		_chip_row.add_child(chip)
		chips[id] = chip


func chip_dot(card_id: String) -> bool:
	return chips.has(card_id) and ((chips[card_id] as Button).get_meta("dot") as Panel).visible


func _fill_banner() -> void:
	if selected == "":
		_banner.show_card(null, UiTheme.GOLD, "", T.t("event.title"), "")
		return
	var soon := card_soon(selected)
	var start := _start(selected)
	var end := _end(selected)
	var days := Gacha.days_until(end)
	var kicker := T.t("event.soon_tag", [Gacha.days_until(start)]) if soon else T.t("event.live")
	var period := T.t("event.period", [_md(start), _md(end)]) + "  ·  " + (T.t("event.starts", [_md(start)]) if soon else (T.t("event.left", [days]) if days > 0 else T.t("event.last")))
	_banner.show_card(_art(selected), _color(selected), kicker, card_name(selected), period)
	if card_kind(selected) == "season":
		var season := Gacha.season()
		_about = T.t("event.season_desc", [Gacha.season_sub(season), int(float(season.get("boost", 1.0)))])
	else:
		_about = T.t("event.%s.desc" % selected)
	_desc.text = _about
	_balance()


## 설명이 한 줄에 안 들어가면 두 줄로: 문장이 끝나는 자리, 없으면 두 줄의 길이가 비슷해지는 자리 (끝 낱말 하나만 떨어지지 않게)
func _balance() -> void:
	var room := _desc.size.x - DESC_PAD * 2.0
	if room <= 0.0:
		return
	var text := _about
	if _wide_as(_about) > room:
		text = _halve(STOPS, room)
		if text == "":
			text = _halve(BREAKS, room)
		if text == "":
			text = _about
	if _desc.text != text:
		_desc.text = text
	_level()


func _halve(marks: String, room: float) -> String:
	var out := ""
	var best := room + 1.0
	for i: int in range(1, _about.length()):
		var first := _about.left(i).strip_edges()
		var rest := _about.substr(i).strip_edges()
		if rest == "" or not marks.contains(_about[i - 1]):
			continue
		var longer := maxf(_wide_as(first), _wide_as(rest))
		if longer < best:
			best = longer
			out = first + "\n" + rest
	return out


func _wide_as(text: String) -> float:
	return _desc.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _desc.get_theme_font_size("font_size")).x


func _fill_missions() -> void:
	var rows: Array = GameDB.event_missions.get(selected, [])
	var order := { "ready": 0, "doing": 1, "claimed": 2, "later": 3 }
	var sorted: Array = []
	for row: Dictionary in rows:
		var state := mission_state(selected, str(row["id"]))
		sorted.append({ "row": row, "state": state, "index": sorted.size() })
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.index < b.index if a.state == b.state else order[a.state] < order[b.state])
	for entry: Dictionary in sorted:
		var row: Dictionary = entry.row
		var mission_id := str(row["id"])
		var action := str(row["event"])
		var goal := int(row["goal"])
		var line := RewardUi.mission_row(RewardUi.mission_title(mission_id, goal), action, Profile.event_progress(selected, action), goal, row, 0,
				entry.state, claim_mission.bind(mission_id), func() -> void:
					visible = false
					go_requested.emit(action))
		buttons[mission_id] = line.get_meta("button")
		if _waiting:
			(buttons[mission_id] as Button).disabled = true
		_body.add_child(line)
		if sorted.size() <= FEW:
			RewardUi.enlarge(line)


func _fill_login() -> void:
	var days: Array = GameDB.event_login.get(selected, [])
	var count := Profile.event_login_count(selected)
	var total := Opt.ink(T.t("event.login_count", [count, days.size()]), UiTheme.FONT_SIZE - 2, true)
	_body.add_child(total)
	var grid := RewardUi.day_grid(days, _cells, claim_login)
	_body.add_child(grid)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for week: Control in grid.get_children():
		week.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_fit_banner()
	var ready_today := Profile.event_login_ready(selected)
	var soon := card_soon(selected)
	var last_day := Gacha.days_until(_end(selected)) == 0
	for i: int in _cells.size():
		var state := "later" if soon else RewardUi.day_state(i, count, ready_today, ready_today or not last_day)
		RewardUi.style_day_cell(_cells[i], state)
		(_cells[i] as Button).disabled = _waiting or state != "today"
	login_button = _footer
	login_button.visible = true
	if soon:
		login_button.text = T.t("event.soon_button")
	elif count >= days.size():
		login_button.text = T.t("event.login_all")
	elif _waiting:
		login_button.text = T.t("daily.collecting")
	elif ready_today:
		login_button.text = T.t("attendance.claim")
	elif last_day:
		login_button.text = T.t("event.login_last")
	else:
		login_button.text = T.t("attendance.next", [GachaHome.clock_text(Gacha.seconds_to_next_day())])
	login_button.disabled = not ready_today or _waiting


## 뽑기 시즌: 종류마다 픽업 물건 (그림 · 이름 · 확률 n배) + [뽑으러 가기]
func _fill_season() -> void:
	var season := Gacha.season()
	for pool: String in Gacha.POOLS:
		var item := Gacha.pickup(pool)
		if item == "":
			continue
		var row := SideSkin.card("royal")
		row.custom_minimum_size = Vector2(0, PICK_HEIGHT)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		row.add_child(line)
		var art := TextureRect.new()
		art.texture = Gacha.item_texture(pool, item)
		art.custom_minimum_size.x = PICK_ART
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		line.add_child(art)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_child(col)
		var kind := UiTheme.label(T.t("gacha.pool." + pool), UiTheme.SMALL_SIZE - 2, UiTheme.TEXT_DIM)
		kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(kind)
		var item_name := UiTheme.label(Gacha.item_name(pool, item), UiTheme.FONT_SIZE + 4, Color.WHITE)
		item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		item_name.clip_text = true
		item_name.set_meta("px", UiTheme.FONT_SIZE + 4)
		item_name.resized.connect(MissionRow.fit_title.bind(item_name))
		col.add_child(item_name)
		var tone := Gacha.season_color(season, UiTheme.GOLD)
		var boost := UiTheme.label(T.t("event.pickup", [int(float(season.get("boost", 1.0)))]), UiTheme.FONT_SIZE - 2, tone.lightened(0.3))
		boost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		boost.add_theme_constant_override("outline_size", 4)
		var plate := UiTheme.box(Color(tone.darkened(0.72), 0.82), Color(tone, 0.6), 2, 6, 14)
		plate.content_margin_left = 18
		plate.content_margin_right = 18
		boost.add_theme_stylebox_override("normal", plate)
		line.add_child(boost)
		_body.add_child(row)
	_footer.visible = true
	_footer.disabled = false
	_footer.text = T.t("event.go_gacha")
	buttons["go_gacha"] = _footer


func _process(delta: float) -> void:
	_clock -= delta
	if _clock > 0.0:
		return
	_clock = 1.0
	if _date != Gacha.today():
		refresh()
	elif not _waiting and login_button != null and login_button.disabled and not card_soon(selected) \
			and Gacha.days_until(_end(selected)) > 0 and Profile.event_login_count(selected) < _cells.size():
		login_button.text = T.t("attendance.next", [GachaHome.clock_text(Gacha.seconds_to_next_day())])


static func _start(card_id: String) -> String:
	if card_id.begins_with(SEASON_PREFIX):
		return str(Gacha.season().get("start", ""))
	return str((GameDB.events.get(card_id, {}) as Dictionary).get("start", ""))


static func _end(card_id: String) -> String:
	if card_id.begins_with(SEASON_PREFIX):
		return str(Gacha.season().get("end", ""))
	return str((GameDB.events.get(card_id, {}) as Dictionary).get("end", ""))


static func _color(card_id: String) -> Color:
	if card_id.begins_with(SEASON_PREFIX):
		return Gacha.season_color(Gacha.season(), UiTheme.GOLD)
	var raw: Variant = (GameDB.events.get(card_id, {}) as Dictionary).get("color", UiTheme.GOLD)
	return raw if raw is Color else Color.from_string(str(raw), UiTheme.GOLD)


static func _art(card_id: String) -> Texture2D:
	var key := "season_" + card_id.trim_prefix(SEASON_PREFIX) if card_id.begins_with(SEASON_PREFIX) else str((GameDB.events.get(card_id, {}) as Dictionary).get("art", ""))
	return GachaHome.banner(key) if key != "" else null


## "2026-12-28" → "12/28"
static func _md(date: String) -> String:
	return "%s/%s" % [date.substr(5, 2), date.substr(8, 2)] if date.length() >= 10 else date
