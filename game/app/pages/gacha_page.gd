## 로비 [뽑기] 탭. 들어오면 첫 화면(GachaHome: 배너 캐러셀 · 이벤트 · 뽑기 목록)이고, 배너나 목록 줄을 누르면 그 뽑기의 무대로 들어간다 (open_pool).
## 무대 화면: 위 = [목록] 칸 + 종류 칸 셋(캐릭터 · 무기 · 타워 재료 — 고르는 것이라 남색 칸), 가운데 = 무대(GachaStage: 대표 물건 · 제목 · 이름 · 등급 ·
## 가진 수 · 천장 막대 · [확률 보기] 알약), 아래 = [1회 뽑기] · [10회 뽑기] 단추(값과 재화 그림, 오늘 무료가 남았으면 "무료" + 빨간 점).
## 뽑으면 GachaReveal 이 화면 전체에서 연출하고, 결과는 Profile 에 쌓인다 (Gacha.pull). 확률 표는 gacha.csv 를 그대로 보여 준다 (공개 의무).
## 종류 · 값 · 천장은 balance.json gacha, 글자는 texts.csv gacha.*.
class_name GachaPage
extends Control

signal notice_requested(text: String)
signal free_changed
signal pulled(pool: String, items: Array[Dictionary])

const SIDE := 24.0
const BANNER_HEIGHT := 124.0
const BACK_WIDTH := 96.0
const BACK_ARROW := 46.0
const SWITCH_SEC := 0.18
const SWITCH_PX := 60.0
const BANNER_ICON := 62.0
const BANNER_ICONS := { "character": "character", "weapon": "weapon", "part": "tower" }
const BANNER_FONTS: Array[int] = [22, 19, 16, 14]
const FRAME_PAD := 12
const TITLE_FONTS: Array[int] = [40, 34, 28]
const NAME_FONTS: Array[int] = [30, 26, 22, 18]
const PULL_HEIGHT := 116.0
const PRICE_ICON := 30.0
const RATES_HEIGHT := 50.0
const RATES_WIDTH := 168.0
const GAUGE_HEIGHT := 18.0
const DOT := 20.0
const SHEET_SIDE := 26.0
const SHEET_ROW := 46.0
const PERCENT_WIDTH := 110.0
const FREE_COLOR := Color(0.45, 1.0, 0.55)
const NUDGE_PX := 10.0
## 재화 이름(Profile) → 아이콘 이름(IconView)
const CURRENCY_ICONS := { "coins": "coin", "gems": "gem" }

var home: GachaHome
var back_button: Button
var stage: GachaStage
var reveal: GachaReveal
var one_button: Button
var ten_button: Button
var rates_button: Button
var banner_buttons: Dictionary = {}
var _pool := ""
var _last_count := 1
## 뽑기 요청이 Backend 에서 돌아오기를 기다리는 중 (또 누르지 못한다)
var _waiting := false
var _last_ok := false
## 첫 화면 ↔ 무대를 밀어서 바꿀지 (테스트 · 증거 도구는 꺼서 바로 바꾼다)
var animate_switch := true
var _rng := RandomNumberGenerator.new()
var _dots: Dictionary = {}
var _banner_labels: Dictionary = {}
var _title: Label
var _sub: Label
var _name: Label
var _tag_host: HBoxContainer
var _owned: Label
var _pity: Label
var _gauge: GaugeBar
var _one_face: Dictionary = {}
var _ten_face: Dictionary = {}
var _one_dot: Panel
var _sheet: Control
var _detail: Control
var _sheet_title: Label
var _sheet_rows: VBoxContainer
var _sheet_rule: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = SIDE
	col.offset_right = -SIDE
	col.offset_top = 12
	col.offset_bottom = -10
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	_detail = col
	home = GachaHome.new()
	add_child(home)
	home.offset_left = SIDE
	home.offset_right = -SIDE
	home.offset_top = 12
	home.offset_bottom = -10
	home.pool_picked.connect(open_pool)
	col.add_child(_build_banners())
	col.add_child(_build_frame())
	col.add_child(_build_pull_row())
	_sheet = _build_sheet()
	add_child(_sheet)
	reveal = GachaReveal.new()
	add_child(reveal)
	reveal.closed.connect(_refresh)
	reveal.visibility_changed.connect(_sync_stage)
	reveal.again_requested.connect(_on_again)
	visibility_changed.connect(_on_shown)
	select_pool(Gacha.POOLS[0])
	show_home(false)


func pool() -> String:
	return _pool


func is_home() -> bool:
	return home.visible


## 첫 화면(배너 · 이벤트 · 목록)으로
func show_home(animate: bool = true) -> void:
	_switch(home, _detail, -1.0, animate)
	_refresh()


## 그 뽑기의 무대로 들어간다
func open_pool(id: String) -> void:
	if not (id in Gacha.POOLS):
		return
	select_pool(id)
	_switch(_detail, home, 1.0, animate_switch)


## 탭에 다시 들어오면 첫 화면부터
func _on_shown() -> void:
	if is_visible_in_tree() and not reveal.is_playing():
		show_home(false)
	_refresh()


func _switch(to: Control, from: Control, side: float, animate: bool) -> void:
	from.visible = false
	to.visible = true
	to.modulate.a = 1.0
	to.position.x = SIDE
	if not animate or not is_visible_in_tree():
		return
	var rest := to.position.x
	to.position.x = rest + SWITCH_PX * side
	to.modulate.a = 0.0
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(to, "position:x", rest, SWITCH_SEC)
	tw.tween_property(to, "modulate:a", 1.0, SWITCH_SEC)


func select_pool(id: String) -> void:
	if not (id in Gacha.POOLS):
		return
	_pool = id
	stage.show_pool(id)
	_title.text = T.t("gacha.title." + id)
	BattlePage.fit_font(_title, TITLE_FONTS, Vector2(maxf(0.0, size.x - SIDE * 2.0 - RATES_WIDTH - 60.0), 0.0))
	var season := Gacha.season()
	_sub.text = "%s · %s" % [Gacha.season_name(season), GachaHome.season_left_text(season)] if not season.is_empty() else T.t("gacha.sub." + id)
	_sub.add_theme_color_override("font_color", Gacha.season_color(season, UiTheme.TEXT_DIM))
	_gauge.color = stage.pool_color()
	_refresh()


## 뽑는다: Backend 에 요청하고 돌아오면 연출 (연출 중 · 기다리는 중이면 무시).
## 돌려줌: 거절되지 않았으면 true (local 은 바로 끝나므로 값이 모자라면 false)
func pull(count: int) -> bool:
	if _waiting or (reveal.is_playing() and not reveal.is_done()):
		return false
	_waiting = true
	_last_ok = true
	Backend.pull(_pool, count, _on_pulled.bind(_pool, count))
	return _last_ok


func waiting() -> bool:
	return _waiting


func _on_pulled(result: Dictionary, pool_id: String, count: int) -> void:
	_waiting = false
	if not bool(result["ok"]):
		_last_ok = false
		reveal.close()
		Sfx.play("deny")
		_nudge(one_button if count <= 1 else ten_button)
		var error := str(result.get("error", ""))
		notice_requested.emit(T.t("gacha.short." + Gacha.currency(pool_id)) if error == Backend.ERR_SHORT else NetText.error(error))
		_refresh()
		return
	_last_count = count
	var items: Array[Dictionary] = []
	items.assign(result["items"])
	_refresh()
	reveal.play(pool_id, items)
	pulled.emit(pool_id, items)


func is_rates_open() -> bool:
	return _sheet.visible


func open_rates() -> void:
	_fill_sheet()
	_sheet.visible = true
	_sync_stage()


func close_rates() -> void:
	_sheet.visible = false
	_sync_stage()


func _sync_stage() -> void:
	stage.set_process(not _sheet.visible and not reveal.visible)


func _on_again() -> void:
	pull(_last_count)


## 종류 칸 셋: 아이콘 + 이름, 고른 칸은 밝은 칸 그림. 오늘 무료가 남은 종류에는 빨간 점
func _build_banners() -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, BANNER_HEIGHT)
	row.add_theme_constant_override("separation", 10)
	row.add_child(_build_back())
	for id: String in Gacha.POOLS:
		var cell := Button.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.focus_mode = Control.FOCUS_NONE
		cell.pressed.connect(select_pool.bind(id))
		cell.resized.connect(_fit_banner.bind(id))
		row.add_child(cell)
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(box)
		var icon := IconView.create(str(BANNER_ICONS[id]), BANNER_ICON)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(icon)
		var label := UiTheme.label(T.t("gacha.pool." + id), BANNER_FONTS[0], UiTheme.TEXT)
		label.clip_text = true
		box.add_child(label)
		var dot := _dot()
		dot.position = Vector2(8, 8)
		cell.add_child(dot)
		banner_buttons[id] = cell
		_banner_labels[id] = label
		_dots[id] = dot
	return row


## [목록] 칸: 첫 화면으로 돌아간다 (화살촉 + 이름)
func _build_back() -> Button:
	back_button = Button.new()
	back_button.custom_minimum_size = Vector2(BACK_WIDTH, 0)
	back_button.focus_mode = Control.FOCUS_NONE
	var flat := UiTheme.box(Color(0.12, 0.11, 0.14), UiTheme.PANEL_EDGE, 3, 0, 12)
	for state: String in ["normal", "hover"]:
		back_button.add_theme_stylebox_override(state, UiTheme.skin_or("tab_cell", flat))
	back_button.add_theme_stylebox_override("pressed", UiTheme.pressed_skin("tab_cell", flat))
	back_button.pressed.connect(show_home)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back_button.add_child(box)
	var arrow := ArrowMark.new()
	arrow.points_left = true
	arrow.custom_minimum_size = Vector2(BACK_ARROW, BACK_ARROW)
	arrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(arrow)
	var label := UiTheme.label(T.t("gacha.back"), BANNER_FONTS[1], UiTheme.TEXT)
	label.clip_text = true
	box.add_child(label)
	return back_button


func _fit_banner(id: String) -> void:
	var cell: Button = banner_buttons.get(id)
	if cell != null and cell.size.x > 48.0:
		BattlePage.fit_font(_banner_labels[id], BANNER_FONTS, Vector2(cell.size.x - 24.0, 0.0))


func _dot() -> Panel:
	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.DANGER, UiTheme.INK, 3, 0, int(DOT)))
	dot.size = Vector2(DOT, DOT)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.visible = false
	return dot


## 무대 틀: 남색 칸 그림 안에 무대를 끼우고, 그 위에 제목 · [확률 보기] · 이름 · 천장 막대를 얹는다
func _build_frame() -> Control:
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var look := UiTheme.skin_or("tab_cell", UiTheme.box(Color(0.1, 0.1, 0.22), UiTheme.GOLD_DARK, 4, 0, 14))
	look.set_content_margin_all(FRAME_PAD)
	frame.add_theme_stylebox_override("panel", look)
	var inner := Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(inner)
	stage = GachaStage.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.add_child(stage)
	stage.featured_changed.connect(_on_featured)
	var head := VBoxContainer.new()
	head.set_anchors_preset(Control.PRESET_TOP_WIDE)
	head.offset_left = 18
	head.offset_top = 12
	head.offset_right = -(RATES_WIDTH + 24.0)
	head.add_theme_constant_override("separation", 0)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(head)
	_title = UiTheme.label("", TITLE_FONTS[0], UiTheme.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_child(_title)
	_sub = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT_DIM)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(_sub)
	rates_button = Button.new()
	rates_button.text = T.t("gacha.rates")
	rates_button.focus_mode = Control.FOCUS_NONE
	rates_button.clip_text = true
	rates_button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	rates_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rates_button.offset_left = -(RATES_WIDTH + 14.0)
	rates_button.offset_right = -14.0
	rates_button.offset_top = 14.0
	rates_button.offset_bottom = 14.0 + RATES_HEIGHT
	for state: String in ["normal", "hover", "pressed"]:
		rates_button.add_theme_stylebox_override(state, UiTheme.skin_or("chip", UiTheme.box(Color(0, 0, 0, 0.5), UiTheme.PANEL_EDGE, 2, 6, 24),
				UiTheme.PRESSED_TINT if state == "pressed" else Color.WHITE))
	rates_button.pressed.connect(open_rates)
	inner.add_child(rates_button)
	var foot := VBoxContainer.new()
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.offset_left = 22
	foot.offset_right = -22
	foot.offset_bottom = -14
	foot.add_theme_constant_override("separation", 4)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(foot)
	_tag_host = HBoxContainer.new()
	_tag_host.alignment = BoxContainer.ALIGNMENT_CENTER
	_tag_host.add_theme_constant_override("separation", 10)
	_tag_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(_tag_host)
	_name = UiTheme.label("", NAME_FONTS[0], UiTheme.TEXT)
	var stats := HBoxContainer.new()
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(stats)
	_owned = UiTheme.label("", 22, UiTheme.TEXT_DIM)
	_owned.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_owned.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(_owned)
	_pity = UiTheme.label("", 22, UiTheme.GOLD)
	_pity.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stats.add_child(_pity)
	_gauge = GaugeBar.create(Color.WHITE, GAUGE_HEIGHT)
	foot.add_child(_gauge)
	return frame


func _build_pull_row() -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, PULL_HEIGHT)
	row.add_theme_constant_override("separation", 14)
	one_button = UiTheme.button("", PULL_HEIGHT)
	one_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	one_button.focus_mode = Control.FOCUS_NONE
	one_button.pressed.connect(pull.bind(1))
	row.add_child(one_button)
	_one_face = price_face(one_button, false)
	_one_dot = _dot()
	_one_dot.position = Vector2(6, 6)
	one_button.add_child(_one_dot)
	ten_button = UiTheme.button("", PULL_HEIGHT)
	ten_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ten_button.focus_mode = Control.FOCUS_NONE
	UiTheme.primary(ten_button)
	ten_button.pressed.connect(func() -> void: pull(Gacha.ten_count()))
	row.add_child(ten_button)
	_ten_face = price_face(ten_button, true)
	return row


## 값이 적힌 단추 얼굴: 위 줄 = 하는 일, 아래 줄 = 재화 그림 + 값. on_light = 밝은 판 위(진한 글자, 외곽선 없음)
static func price_face(button: Button, on_light: bool) -> Dictionary:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var ink := UiTheme.INK if on_light else UiTheme.TEXT
	var title := UiTheme.label("", UiTheme.FONT_SIZE + 4, ink)
	box.add_child(title)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	var cost := UiTheme.label("", UiTheme.FONT_SIZE, ink)
	line.add_child(cost)
	if on_light:
		title.add_theme_constant_override("outline_size", 0)
		cost.add_theme_constant_override("outline_size", 0)
	return { "title": title, "cost": cost, "line": line, "light": on_light, "currency": "" }


## 단추 얼굴을 채운다. currency "" = 재화 그림 없음(무료). 모자라면 값이 빨갛게
static func set_price(face: Dictionary, title: String, cost_text: String, currency: String, tone: Color) -> void:
	(face["title"] as Label).text = title
	var cost: Label = face["cost"]
	cost.text = cost_text
	cost.add_theme_color_override("font_color", tone)
	if str(face["currency"]) == currency:
		return
	face["currency"] = currency
	var line: HBoxContainer = face["line"]
	if face.get("icon") is IconView:
		(face["icon"] as IconView).queue_free()
		face.erase("icon")
	if currency != "":
		var icon := IconView.create(str(CURRENCY_ICONS.get(currency, currency)), PRICE_ICON)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(icon)
		line.move_child(icon, 0)
		face["icon"] = icon


func _price(face: Dictionary, title: String, count: int) -> void:
	var light := bool(face["light"])
	if count <= 1 and Gacha.free_ready(_pool):
		set_price(face, title, T.t("gacha.pull.free"), "", UiTheme.INK if light else FREE_COLOR)
		return
	if Gacha.ticket_ready(_pool, count):
		set_price(face, title, T.t("gacha.pull.ticket", [Profile.tickets(_pool)]), "", UiTheme.INK if light else FREE_COLOR)
		return
	var currency := Gacha.currency(_pool)
	var cost := Gacha.cost(_pool, count)
	var short := Profile.currency(currency) < cost
	var tone := (UiTheme.DANGER.darkened(0.4) if light else UiTheme.DANGER) if short else (UiTheme.INK if light else UiTheme.TEXT)
	set_price(face, title, str(cost), currency, tone)


func _on_featured(_item: String) -> void:
	_refresh_featured()


func _refresh_featured() -> void:
	for old: Node in _tag_host.get_children():
		_tag_host.remove_child(old)
		if old != _name:
			old.queue_free()
	var item := stage.featured()
	if item == "":
		_owned.text = ""
		return
	var rarity := stage.featured_rarity()
	_tag_host.add_child(TowerPage.tag_label(TowerPage.rarity_name(rarity), TowerPage.RARITY_COLORS.get(rarity, Color.WHITE)))
	if stage.featured_pickup():
		var up := TowerPage.tag_label(T.t("gacha.pickup"), UiTheme.DANGER)
		up.add_theme_color_override("font_color", Color.WHITE)
		_tag_host.add_child(up)
	_name.text = Gacha.item_name(_pool, item)
	BattlePage.fit_font(_name, NAME_FONTS, Vector2(maxf(0.0, size.x - SIDE * 2.0 - 220.0), 0.0))
	_tag_host.add_child(_name)
	_owned.text = T.t("gacha.owned", [Profile.owned(_pool, item)])


func _refresh() -> void:
	if stage == null or _pool == "":
		return
	for id: String in banner_buttons:
		var on := id == _pool
		var cell: Button = banner_buttons[id]
		var flat := UiTheme.box(Color(0.2, 0.18, 0.22) if on else Color(0.12, 0.11, 0.14), UiTheme.GOLD if on else UiTheme.PANEL_EDGE, 4 if on else 3, 0, 12)
		for state: String in ["normal", "hover"]:
			cell.add_theme_stylebox_override(state, UiTheme.skin_or("tab_cell_active" if on else "tab_cell", flat))
		cell.add_theme_stylebox_override("pressed", UiTheme.skin_or("tab_cell_active", flat) if on else UiTheme.pressed_skin("tab_cell", flat))
		var label: Label = _banner_labels[id]
		label.add_theme_color_override("font_color", UiTheme.INK if on else UiTheme.TEXT)
		label.add_theme_constant_override("outline_size", 0 if on else 6)
		_fit_banner(id)
		(_dots[id] as Panel).visible = Gacha.free_ready(id)
	_refresh_featured()
	var limit := Gacha.pity_limit(_pool)
	_pity.visible = limit > 0
	_gauge.visible = limit > 0
	if limit > 0:
		_pity.text = T.t("gacha.pity", [TowerPage.rarity_name(Gacha.top_rarity(_pool)), Gacha.pity_left(_pool)])
		_gauge.max_value = float(limit)
		_gauge.value = float(limit - Gacha.pity_left(_pool))
	_price(_one_face, T.t("gacha.pull.one"), 1)
	_price(_ten_face, T.t("gacha.pull.ten", [Gacha.ten_count()]), Gacha.ten_count())
	_one_dot.visible = Gacha.free_ready(_pool)
	var again_free := _last_count <= 1 and Gacha.free_ready(_pool)
	var again_ticket := not again_free and Gacha.ticket_ready(_pool, _last_count)
	var again_cost := Gacha.cost(_pool, _last_count)
	var again_text := T.t("gacha.pull.free") if again_free else T.t("gacha.pull.ticket", [Profile.tickets(_pool)]) if again_ticket else str(again_cost)
	reveal.set_again(T.t("gacha.result.again"), again_text, "" if again_free or again_ticket else Gacha.currency(_pool),
			again_free or again_ticket or Profile.currency(Gacha.currency(_pool)) >= again_cost)
	home.refresh()
	free_changed.emit()


## 못 누를 때: 단추가 좌우로 짧게 떨린다
func _nudge(button: Button) -> void:
	var tw := button.create_tween()
	var rest := button.position.x
	for step: float in [1.0, -0.7, 0.4, 0.0]:
		tw.tween_property(button, "position:x", rest + NUDGE_PX * step, 0.05)


## 확률 표 (양피지 판 = 정보): 등급마다 합계 줄, 그 아래 물건마다 이름 · 가진 수 · 확률. 아래에 천장 · 무료 규칙
func _build_sheet() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			close_rates())
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = SHEET_SIDE
	panel.offset_right = -SHEET_SIDE
	panel.offset_top = SHEET_SIDE
	panel.offset_bottom = -SHEET_SIDE
	root.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	_sheet_title = UiTheme.panel_label("", UiTheme.HEADING_SIZE)
	col.add_child(_sheet_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_sheet_rows = VBoxContainer.new()
	_sheet_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_rows.add_theme_constant_override("separation", 4)
	scroll.add_child(_sheet_rows)
	_sheet_rule = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "dim")
	_sheet_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_sheet_rule)
	var close := UiTheme.button(T.t("gacha.close"), 84)
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_rates)
	col.add_child(close)
	return root


func rate_row_count() -> int:
	return _sheet_rows.get_child_count()


func _fill_sheet() -> void:
	for old: Node in _sheet_rows.get_children():
		_sheet_rows.remove_child(old)
		old.queue_free()
	_sheet_title.text = T.t("gacha.rates.title", [T.t("gacha.pool." + _pool)])
	var by_rarity := Gacha.rarity_rates(_pool)
	var last := ""
	for row: Dictionary in Gacha.rates(_pool):
		var rarity := str(row["rarity"])
		if rarity != last:
			last = rarity
			_sheet_rows.add_child(_sheet_line(TowerPage.tag_label(TowerPage.rarity_name(rarity), TowerPage.RARITY_COLORS.get(rarity, Color.WHITE)), "", "",
					float(by_rarity[rarity]), "accent"))
		var item := str(row["item"])
		var have := Profile.owned(_pool, item)
		var up: Label = null
		if bool(row["pickup"]):
			up = TowerPage.tag_label(T.t("gacha.pickup"), UiTheme.DANGER)
			up.add_theme_color_override("font_color", Color.WHITE)
		_sheet_rows.add_child(_sheet_line(up, Gacha.item_name(_pool, item), T.t("gacha.owned", [have]) if have > 0 else "", float(row["percent"]), "text"))
	var lines := PackedStringArray()
	if Gacha.pickup(_pool) != "":
		lines.append(T.t("gacha.rates.pickup", [Gacha.item_name(_pool, Gacha.pickup(_pool)), str(snappedf(float(Gacha.season().get("boost", 1.0)), 0.1)).trim_suffix(".0")]))
	if Gacha.pity_limit(_pool) > 0:
		lines.append(T.t("gacha.rates.rule", [TowerPage.rarity_name(Gacha.top_rarity(_pool)), Gacha.pity_limit(_pool)]))
	if bool(GameDB.bal("gacha.free_daily", false)):
		lines.append(T.t("gacha.rates.free"))
	_sheet_rule.text = "\n".join(lines)


func _sheet_line(tag: Label, title: String, note: String, percent: float, tone: String) -> Control:
	var line := HBoxContainer.new()
	line.custom_minimum_size = Vector2(0, SHEET_ROW)
	line.add_theme_constant_override("separation", 10)
	if tag != null:
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(tag)
	var name_label := UiTheme.panel_label(title, UiTheme.FONT_SIZE - 2)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	line.add_child(name_label)
	if note != "":
		line.add_child(UiTheme.panel_label(note, UiTheme.SMALL_SIZE, "dim"))
	var value := UiTheme.panel_label("%.2f%%" % percent, UiTheme.FONT_SIZE - 2, tone)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size = Vector2(PERCENT_WIDTH, 0)
	line.add_child(value)
	return line
