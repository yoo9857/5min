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

const PANEL_WIDTH := 680.0
const CHIP_HEIGHT := 58.0
## 칩: 글자 길이에 맞추고 (최소 CHIP_MIN_WIDTH), 한 줄에 안 들어가면 다음 줄로
const CHIP_MIN_WIDTH := 120.0
const CHIP_PAD := 22.0
const BANNER_HEIGHT := 200.0
const BODY_HEIGHT := 470.0
const DOT := 18.0
const PICK_ART := 84.0
const PICK_HEIGHT := 112.0
const PULSE_SEC := 1.2
const POP_SEC := 0.45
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
var _chip_row: HFlowContainer
var _banner: EventBanner
var _desc: Label
var _body: VBoxContainer
var _cells: Array[Control] = []
var _waiting := false
var _t := 0.0
var _pop_at := -1
var _pop_t := 0.0


func _ready() -> void:
	color = Color(0, 0, 0, 0.62)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	head.add_child(IconView.create("event", 44, UiTheme.GOLD_DARK))
	head.add_child(UiTheme.panel_label(T.t("event.title"), UiTheme.HEADING_SIZE))
	box.add_child(head)
	_chip_row = HFlowContainer.new()
	_chip_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_chip_row.add_theme_constant_override("h_separation", 8)
	_chip_row.add_theme_constant_override("v_separation", 8)
	box.add_child(_chip_row)
	_banner = EventBanner.new()
	_banner.custom_minimum_size = Vector2(0, BANNER_HEIGHT)
	box.add_child(_banner)
	_desc = UiTheme.panel_label("", UiTheme.SMALL_SIZE + 1)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_desc)
	var body_scroll := ScrollContainer.new()
	body_scroll.custom_minimum_size = Vector2(0, BODY_HEIGHT)
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(body_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	body_scroll.add_child(_body)
	var close := UiTheme.button(T.t("settings.close"), 64)
	close.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	close.pressed.connect(func() -> void: visible = false)
	box.add_child(close)
	refresh()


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
	refresh()


func refresh() -> void:
	var ids := cards()
	if not ids.has(selected):
		selected = ids[0] if not ids.is_empty() else ""
	_build_chips(ids)
	_fill_banner()
	for child: Node in _body.get_children():
		child.queue_free()
		_body.remove_child(child)
	buttons.clear()
	_cells.clear()
	login_button = null
	if selected == "":
		_desc.text = T.t("event.none")
		return
	match card_kind(selected):
		"missions":
			_fill_missions()
		"login":
			_fill_login()
		"season":
			_fill_season()


## 미션 이벤트 [받기]
func claim_mission(mission_id: String) -> void:
	if _waiting:
		return
	_waiting = true
	Backend.claim_event_mission(selected, mission_id, func(result: Dictionary) -> void:
		_waiting = false
		_finish(result))


## 출석 이벤트 [오늘 보상 받기]
func claim_login() -> void:
	if _waiting or not Profile.event_login_ready(selected):
		return
	_waiting = true
	var at := Profile.event_login_count(selected)
	Backend.claim_event_login(selected, func(result: Dictionary) -> void:
		_waiting = false
		if bool(result["ok"]):
			_pop_at = at
			_pop_t = POP_SEC
		_finish(result))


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
		var chip := Button.new()
		chip.focus_mode = Control.FOCUS_NONE
		chip.text = (T.t("event.soon_tag", [Gacha.days_until(_start(id))]) + " " if soon else "") + card_name(id)
		chip.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
		var text_width := chip.get_theme_font("font").get_string_size(chip.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.SMALL_SIZE).x
		chip.custom_minimum_size = Vector2(maxf(CHIP_MIN_WIDTH, text_width + CHIP_PAD * 2.0), CHIP_HEIGHT)
		var tone := _color(id)
		var look := UiTheme.skin_or("chip_active" if on else "chip", UiTheme.box(tone.darkened(0.2) if on else Color(0.1, 0.1, 0.2, 0.85), tone, 3, 6, 20))
		chip.add_theme_stylebox_override("normal", look)
		chip.add_theme_stylebox_override("hover", look)
		chip.add_theme_stylebox_override("pressed", look)
		chip.add_theme_color_override("font_color", UiTheme.INK if on else (UiTheme.TEXT_DIM if soon else UiTheme.TEXT))
		chip.add_theme_color_override("font_hover_color", chip.get_theme_color("font_color"))
		chip.pressed.connect(select.bind(id))
		var dot := Panel.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.DANGER, Color(0.4, 0.05, 0.05), 2, 0, int(DOT * 0.5)))
		dot.size = Vector2(DOT, DOT)
		dot.position = Vector2(chip.custom_minimum_size.x - DOT - 4, 2)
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
		_desc.text = T.t("event.season_desc", [Gacha.season_sub(season), int(float(season.get("boost", 1.0)))])
	else:
		_desc.text = T.t("event.%s.desc" % selected)


func _fill_missions() -> void:
	for row: Dictionary in GameDB.event_missions.get(selected, []):
		var mission_id := str(row["id"])
		var action := str(row["event"])
		var goal := int(row["goal"])
		var line := RewardUi.mission_row(T.t("mission.%s.name" % mission_id, [goal]), action, Profile.event_progress(selected, action), goal, row, 0,
				mission_state(selected, mission_id), claim_mission.bind(mission_id), func() -> void:
					visible = false
					go_requested.emit(action))
		buttons[mission_id] = line.get_meta("button")
		_body.add_child(line)


func _fill_login() -> void:
	var days: Array = GameDB.event_login.get(selected, [])
	var count := Profile.event_login_count(selected)
	var total := UiTheme.panel_label(T.t("event.login_count", [count, days.size()]), UiTheme.FONT_SIZE - 2, "accent")
	_body.add_child(total)
	_body.add_child(RewardUi.day_grid(days, _cells))
	var ready_today := Profile.event_login_ready(selected)
	for i: int in _cells.size():
		RewardUi.style_day_cell(_cells[i], "later" if card_soon(selected) else RewardUi.day_state(i, count, ready_today, count < days.size()))
	login_button = UiTheme.button("", 80)
	UiTheme.primary(login_button)
	login_button.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE)
	login_button.pressed.connect(claim_login)
	if card_soon(selected):
		login_button.text = T.t("event.soon_button")
	elif count >= days.size():
		login_button.text = T.t("event.login_all")
	elif ready_today:
		login_button.text = T.t("attendance.claim")
	else:
		login_button.text = T.t("attendance.next", [GachaHome.clock_text(Gacha.seconds_to_next_day())])
	login_button.disabled = not ready_today or _waiting
	_body.add_child(login_button)


## 뽑기 시즌: 종류마다 픽업 물건 (그림 · 이름 · 확률 n배) + [뽑으러 가기]
func _fill_season() -> void:
	var season := Gacha.season()
	for pool: String in Gacha.POOLS:
		var item := Gacha.pickup(pool)
		if item == "":
			continue
		var row := PanelContainer.new()
		row.custom_minimum_size = Vector2(0, PICK_HEIGHT)
		row.add_theme_stylebox_override("panel", UiTheme.skin_or("tab_cell", UiTheme.box(Color(0.12, 0.13, 0.3, 0.95), UiTheme.PANEL_EDGE, 3, 10, 14)))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		row.add_child(line)
		var art := TextureRect.new()
		art.texture = Gacha.item_texture(pool, item)
		art.custom_minimum_size = Vector2(PICK_ART, PICK_ART)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(art)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_child(col)
		var kind := UiTheme.label(T.t("gacha.pool." + pool), UiTheme.SMALL_SIZE - 2, UiTheme.TEXT_DIM)
		kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(kind)
		var item_name := UiTheme.label(Gacha.item_name(pool, item), UiTheme.FONT_SIZE, Color.WHITE)
		item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(item_name)
		var boost := UiTheme.label(T.t("event.pickup", [int(float(season.get("boost", 1.0)))]), UiTheme.SMALL_SIZE, Gacha.season_color(season, UiTheme.GOLD))
		boost.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(boost)
		_body.add_child(row)
	var go := UiTheme.button(T.t("event.go_gacha"), 80)
	UiTheme.primary(go)
	go.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE)
	go.pressed.connect(func() -> void:
		visible = false
		go_requested.emit("pull"))
	_body.add_child(go)
	buttons["go_gacha"] = go


func _process(delta: float) -> void:
	if not visible or _cells.is_empty():
		return
	_t = fmod(_t + delta, PULSE_SEC)
	var count := Profile.event_login_count(selected)
	var states: Array[String] = []
	for i: int in _cells.size():
		states.append(RewardUi.day_state(i, count, Profile.event_login_ready(selected), true))
	RewardUi.animate_cells(_cells, states, _t / PULSE_SEC, _pop_at, _pop_t / POP_SEC)
	_pop_t = maxf(0.0, _pop_t - delta)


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
