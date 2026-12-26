## 소환 홈과 상세 화면. 미리보기와 확률표는 같은 순서를 쓰며 추첨은 Backend에 요청한다.
class_name GachaPage
extends Control

signal notice_requested(text: String)
signal free_changed
signal pulled(pool: String, items: Array[Dictionary])

const SIDE := ShopSkin.SIDE
const SummonSkin := preload("res://game/app/pages/summon_skin.gd")
const BACK_WIDTH := 82.0
const SWITCH_SEC := 0.18
const SWITCH_PX := 60.0
const BANNER_FONTS: Array[int] = [24, 22, 20, 18, 16]
const FRAME_PAD := 6
const TITLE_FONTS: Array[int] = [40, 34, 28]
const NAME_FONTS: Array[int] = [30, 26, 22, 18]
const PULL_HEIGHT := 114.0
const PRICE_ICON := 30.0
const RATES_HEIGHT := 56.0
const RATES_WIDTH := 168.0
const GAUGE_HEIGHT := 18.0
const DOT := 16.0
const SHEET_SIDE := 26.0
const SHEET_ROW := 46.0
const PERCENT_WIDTH := 110.0
const Gilt := preload("res://game/ui/gilt_frame.gd")
const Plate := preload("res://game/ui/gilt_plate.gd")
## 확률 표의 금테: 내용에서 테까지 (좌우, 위 · 아래) · 제목 명판의 가운데와 글 폭
const SHEET_RIM := Vector2(22, 12)
const SHEET_FOOT := 24.0
const SHEET_TITLE_AT := 38.0
const SHEET_TITLE := Vector2(316, 78)
const Action := preload("res://game/app/pages/summon_action.gd")
const NUDGE_PX := 10.0
## 가로 화면의 오른쪽 단: 뒤로 + 세 묶음 탭 + 뽑기 단추
const PANEL_WIDTH := 336.0
const BACK_HEIGHT := 78.0
## 재화 이름(Profile) → 아이콘 이름(IconView)
const CURRENCY_ICONS := { "coins": "coin", "gems": "gem" }

var wide := false
var _inset := float(SIDE)
var _panel := VBoxContainer.new()
var _pulls: BoxContainer
var _paper: PanelContainer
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
var _transition: Tween
var _rng := RandomNumberGenerator.new()
var _dots: Dictionary = {}
var _banner_labels: Dictionary = {}
var _title: Label
var _sub: Label
var _name: Label
var _tag_host: HBoxContainer
var _owned: Label
var _pity: Label
var _gauge: Control
var _strip: BoxContainer
var _step: Label
var _feature_tags: HBoxContainer
var _one_face: Action
var _ten_face: Action
var _sheet: Control
var _detail: BoxContainer
var _sheet_title: Label
var _sheet_rows: VBoxContainer
var _rates_list: ScrollContainer
var _sheet_rule: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	var col := BoxContainer.new()
	col.vertical = true
	col.add_theme_constant_override("separation", 9)
	add_child(col)
	_detail = col
	home = GachaHome.new()
	add_child(home)
	home.pool_picked.connect(open_pool)
	_strip = _build_banners()
	col.add_child(_strip)
	col.add_child(_build_frame())
	_pulls = _build_pull_row()
	col.add_child(_pulls)
	_panel.custom_minimum_size.x = PANEL_WIDTH
	_panel.add_theme_constant_override("separation", 14)
	_panel.hide()
	col.add_child(_panel)
	_sheet = _build_sheet()
	add_child(_sheet)
	reveal = GachaReveal.new()
	add_child(reveal)
	reveal.closed.connect(_refresh)
	reveal.visibility_changed.connect(_sync_stage)
	reveal.again_requested.connect(_on_again)
	Profile.server_state_applied.connect(_refresh)
	Profile.currency_changed.connect(_on_currency)
	home.day_changed.connect(_refresh)
	visibility_changed.connect(_on_shown)
	resized.connect(_fit_detail)
	arrange(false)
	select_pool(Gacha.POOLS[0])
	show_home(false)


## 가로: 무대는 왼쪽에 크게, 고르고 뽑는 것은 오른쪽 단에 모은다
func arrange(on: bool) -> void:
	wide = on
	_inset = 0.0 if on else float(SIDE)
	ShopSkin.pin(home, _inset, 0, -_inset, 0)
	ShopSkin.pin(_detail, _inset, 2, -_inset, -2)
	home.arrange(on)
	_panel.visible = on
	_detail.vertical = not on
	_detail.add_theme_constant_override("separation", 14 if on else 9)
	_strip.vertical = on
	_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL if on else Control.SIZE_FILL
	_pulls.vertical = on
	_strip.reparent(_panel if on else _detail, false)
	_pulls.reparent(_panel if on else _detail, false)
	if not on:
		_detail.move_child(_strip, 0)
		_detail.move_child(_panel, -1)
	back_button.custom_minimum_size = Vector2(0, BACK_HEIGHT) if on else Vector2(BACK_WIDTH, 0)
	for cell: Button in banner_buttons.values():
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL if on else Control.SIZE_FILL
	if on:
		ShopSkin.pin(_paper, -390, SHEET_SIDE, 390, -SHEET_SIDE, Rect2(0.5, 0, 0, 1))
	else:
		ShopSkin.pin(_paper, SHEET_SIDE, SHEET_SIDE, -SHEET_SIDE, -SHEET_SIDE)
	_fit_detail()


func _fit_detail() -> void:
	var tight := size.y < 760 and not wide
	_strip.custom_minimum_size.y = 0 if wide else 76 if tight else 94
	one_button.custom_minimum_size.y = 104.0 if tight else PULL_HEIGHT
	ten_button.custom_minimum_size.y = one_button.custom_minimum_size.y
	var widths: Array[int] = [32, 28, 24]
	if not tight:
		widths = TITLE_FONTS
	BattlePage.fit_font(_title, widths, Vector2(size.x - _inset * 2.0 - RATES_WIDTH - 65 - (PANEL_WIDTH if wide else 0.0), 0))
	ShopSkin.fit_now(_sub, 18 if tight else 21)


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
	if _transition != null and _transition.is_valid():
		_transition.kill()
	from.visible = false
	to.visible = true
	to.modulate.a = 1.0
	to.position.x = _inset
	if not animate or not is_visible_in_tree():
		return
	var rest := to.position.x
	to.position.x = rest + SWITCH_PX * side
	to.modulate.a = 0.0
	_transition = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_transition.tween_property(to, "position:x", rest, SWITCH_SEC)
	_transition.tween_property(to, "modulate:a", 1.0, SWITCH_SEC)


func select_pool(id: String) -> void:
	if _waiting or not (id in Gacha.POOLS):
		return
	_pool = id
	stage.show_pool(id)
	_title.text = T.t("gacha.title." + id)
	var season := Gacha.season()
	_sub.text = "%s · %s" % [Gacha.season_name(season), GachaHome.season_left_text(season)] if not season.is_empty() else T.t("gacha.sub." + id)
	_sub.add_theme_color_override("font_color", Gacha.season_color(season, UiTheme.TEXT_DIM))
	_fit_detail()
	_refresh()


## 뽑는다: Backend 에 요청하고 돌아오면 연출 (연출 중 · 기다리는 중이면 무시).
## 돌려줌: 거절되지 않았으면 true (local 은 바로 끝나므로 값이 모자라면 false)
func _press(face: Action, count: int) -> void:
	if face.sure():
		pull(count)


func pull(count: int) -> bool:
	if _waiting or is_rates_open() or (reveal.is_playing() and not reveal.is_done()):
		return false
	_set_waiting(true)
	_last_ok = true
	Backend.pull(_pool, count, _on_pulled.bind(_pool, count))
	return _last_ok


func waiting() -> bool:
	return _waiting


func _set_waiting(value: bool) -> void:
	_waiting = value
	for cell: Button in banner_buttons.values():
		cell.disabled = value
	for button: Button in [back_button, rates_button, one_button, ten_button]:
		button.disabled = value
		button.modulate = Color("b4b7c7") if value else Color.WHITE


func _on_pulled(result: Dictionary, pool_id: String, count: int) -> void:
	_set_waiting(false)
	if not bool(result["ok"]):
		_last_ok = false
		reveal.close()
		Sfx.play("deny")
		_nudge(_one_face if count <= 1 else _ten_face)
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
	if _waiting or reveal.is_playing():
		return
	_fill_sheet()
	_sheet.visible = true
	_rates_list.scroll_vertical = 0
	_sync_stage()


func close_rates() -> void:
	_sheet.visible = false
	_sync_stage()


func _sync_stage() -> void:
	var active := not _sheet.visible and not reveal.visible
	stage.set_process(active)
	_one_face.set_process(active)
	_ten_face.set_process(active)


func _on_again() -> void:
	pull(_last_count)


func _build_banners() -> BoxContainer:
	var row := BoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	row.add_child(_build_back())
	for id: String in Gacha.POOLS:
		var cell := Button.new()
		SummonSkin.clear_button(cell)
		cell.toggle_mode = true
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.pressed.connect(select_pool.bind(id))
		cell.resized.connect(_fit_banner.bind(id))
		cell.accessibility_name = T.t("gacha.pool." + id)
		var hero := str(Gacha.rates("character")[0]["item"]) if id == "character" and not Gacha.rows("character").is_empty() else ""
		var art := SummonSkin.portrait(hero) if id == "character" else null
		var focus := SummonSkin.eyes(hero) if art != null else Vector2(0.74, 0.4)
		if art == null:
			art = GachaHome.banner("pool_" + id)
		cell.draw.connect(SummonSkin.tab.bind(cell, art, focus, GachaStage.POOL_COLORS[id]))
		row.add_child(cell)
		var label := ShopSkin.text(cell.accessibility_name, 24, ShopSkin.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
		ShopSkin.place(cell, label, 9, -39, -9, -6, Rect2(0, 1, 1, 0))
		var dot := _dot()
		dot.position = Vector2(11, 9)
		cell.add_child(dot)
		banner_buttons[id] = cell
		_banner_labels[id] = label
		_dots[id] = dot
	return row


func _build_back() -> Button:
	back_button = Button.new()
	SummonSkin.clear_button(back_button)
	back_button.custom_minimum_size.x = BACK_WIDTH
	back_button.accessibility_name = T.t("gacha.back")
	back_button.pressed.connect(show_home)
	back_button.draw.connect(SummonSkin.small_button.bind(back_button, true))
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


func _build_frame() -> Control:
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var look := StyleBoxEmpty.new()
	frame.draw.connect(SummonSkin.border.bind(frame))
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
	head.offset_top = 9
	head.offset_right = -(RATES_WIDTH + 24.0)
	head.add_theme_constant_override("separation", 0)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(head)
	_title = UiTheme.label("", TITLE_FONTS[0], UiTheme.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_child(_title)
	_sub = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT_DIM)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_sub.clip_text = true
	_sub.resized.connect(func() -> void: ShopSkin.fit_now(_sub, 18 if size.y < 760 else 21))
	head.add_child(_sub)
	rates_button = Button.new()
	SummonSkin.clear_button(rates_button)
	rates_button.accessibility_name = T.t("gacha.rates")
	rates_button.draw.connect(SummonSkin.small_button.bind(rates_button, false))
	rates_button.pressed.connect(open_rates)
	ShopSkin.place(inner, rates_button, -RATES_WIDTH - 12, 12, -12, 12 + RATES_HEIGHT, Rect2(1, 0, 0, 0))
	var rim := Control.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.draw.connect(SummonSkin.corners.bind(rim))
	ShopSkin.place(inner, rim, 0, 0, 0, 0)
	var foot := VBoxContainer.new()
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.offset_left = 22
	foot.offset_right = -22
	foot.offset_bottom = -9
	foot.add_theme_constant_override("separation", 4)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(foot)
	_tag_host = HBoxContainer.new()
	_tag_host.add_theme_constant_override("separation", 12)
	_tag_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(_tag_host)
	_feature_tags = HBoxContainer.new()
	_tag_host.add_child(_feature_tags)
	_name = ShopSkin.text("", NAME_FONTS[0])
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ShopSkin.fit(_name, NAME_FONTS[0])
	_tag_host.add_child(_name)
	_owned = UiTheme.label("", 20, ShopSkin.MUTED)
	_tag_host.add_child(_owned)
	var stats := HBoxContainer.new()
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(stats)
	_pity = ShopSkin.text("", 22, ShopSkin.GOLD)
	_pity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ShopSkin.fit(_pity, 22)
	stats.add_child(_pity)
	_step = UiTheme.label("", 21, ShopSkin.IVORY)
	stats.add_child(_step)
	_gauge = Control.new()
	_gauge.custom_minimum_size.y = GAUGE_HEIGHT
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.draw.connect(_draw_progress)
	foot.add_child(_gauge)
	return frame


func _draw_progress() -> void:
	var limit := Gacha.pity_limit(_pool)
	SummonSkin.progress(_gauge, limit - Gacha.pity_left(_pool), limit, stage.pool_color())


func _build_pull_row() -> BoxContainer:
	var row := BoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	one_button = UiTheme.button("", PULL_HEIGHT)
	one_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	one_button.pressed.connect(func() -> void: _press(_one_face, 1))
	row.add_child(one_button)
	_one_face = Action.new(one_button, Action.Role.PULL)
	ShopSkin.place(one_button, _one_face, 0, 0, 0, 0)
	ten_button = UiTheme.button("", PULL_HEIGHT)
	ten_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ten_button.pressed.connect(func() -> void: _press(_ten_face, Gacha.ten_count()))
	row.add_child(ten_button)
	_ten_face = Action.new(ten_button, Action.Role.PULL)
	ShopSkin.place(ten_button, _ten_face, 0, 0, 0, 0)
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


func _on_currency(key: String, _amount: int) -> void:
	if not is_visible_in_tree() or _pool.is_empty():
		return
	if is_home():
		home.refresh()
	elif key == Gacha.currency(_pool):
		_refresh_prices()


func _refresh_prices() -> void:
	_one_face.display(_pool, 1)
	_ten_face.display(_pool, Gacha.ten_count())
	if reveal.is_playing():
		reveal.refresh_again()
	_sync_stage()


func _on_featured(_item: String) -> void:
	_refresh_featured()


func _refresh_featured() -> void:
	for old: Node in _feature_tags.get_children():
		_feature_tags.remove_child(old)
		old.queue_free()
	var item := stage.featured()
	if item == "":
		_owned.text = ""
		return
	var rarity := stage.featured_rarity()
	_feature_tags.add_child(TowerPage.tag_label(TowerPage.rarity_name(rarity), TowerPage.RARITY_COLORS.get(rarity, Color.WHITE)))
	if stage.featured_pickup():
		var up := TowerPage.tag_label(T.t("gacha.pickup"), UiTheme.DANGER)
		up.add_theme_color_override("font_color", Color.WHITE)
		_feature_tags.add_child(up)
	_name.text = Gacha.item_name(_pool, item)
	ShopSkin.fit_now(_name, NAME_FONTS[0])
	_owned.text = T.t("gacha.owned", [Profile.owned(_pool, item)])


func _refresh() -> void:
	if stage == null or _pool == "":
		return
	for id: String in banner_buttons:
		var on := id == _pool
		var cell: Button = banner_buttons[id]
		cell.set_pressed_no_signal(on)
		cell.queue_redraw()
		var label: Label = _banner_labels[id]
		label.add_theme_color_override("font_color", ShopSkin.GOLD if on else ShopSkin.IVORY)
		label.add_theme_constant_override("outline_size", 5)
		_fit_banner(id)
		(_dots[id] as Panel).visible = Gacha.free_ready(id)
	_refresh_featured()
	var limit := Gacha.pity_limit(_pool)
	_pity.visible = limit > 0
	_gauge.visible = limit > 0
	_step.visible = limit > 0
	if limit > 0:
		_pity.text = T.t("gacha.pity", [TowerPage.rarity_name(Gacha.top_rarity(_pool)), Gacha.pity_left(_pool)])
		ShopSkin.fit_now(_pity, 22)
		_step.text = "%d / %d" % [limit - Gacha.pity_left(_pool), limit]
		_gauge.queue_redraw()
	_refresh_prices()
	home.refresh()
	free_changed.emit()


## 못 누를 때: 단추가 좌우로 짧게 떨린다
func _nudge(face: Action) -> void:
	var tw := face.create_tween()
	for step: float in [1.0, -0.7, 0.4, 0.0]:
		tw.tween_property(face, "position:x", NUDGE_PX * step, 0.05)


## 확률 표 (로비 창과 같은 금테): 등급마다 합계 줄, 그 아래 물건마다 이름 · 가진 수 · 확률. 아래에 천장 · 무료 규칙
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
	_paper = panel
	root.add_child(panel)
	var inset := StyleBoxEmpty.new()
	inset.set_content_margin_all(32)
	inset.content_margin_top = 20
	panel.add_theme_stylebox_override("panel", inset)
	panel.add_child(Gilt.new(Color("82edff"), false, SHEET_RIM, SHEET_FOOT, SHEET_TITLE_AT))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	_sheet_title = UiTheme.label("", 36, Gilt.IVORY)
	_sheet_title.custom_minimum_size = SHEET_TITLE
	_sheet_title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sheet_title.clip_text = true
	col.add_child(_sheet_title)
	_rates_list = ScrollContainer.new()
	_rates_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rates_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_rates_list)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 14)
	_rates_list.add_child(margin)
	_sheet_rows = VBoxContainer.new()
	_sheet_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_rows.add_theme_constant_override("separation", 4)
	margin.add_child(_sheet_rows)
	_sheet_rule = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT_DIM)
	_sheet_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_sheet_rule)
	var close := Plate.key(T.t("gacha.close"), true, "", 82)
	close.accessibility_name = close.text
	var keys: Array[Button] = [close]
	close.resized.connect(Plate.even.bind(keys, 30, 24, 18))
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
	ShopSkin.fit_now(_sheet_title, 36)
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
	var name_label := UiTheme.label(title, UiTheme.FONT_SIZE - 2, UiTheme.TEXT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.clip_text = false
	line.add_child(name_label)
	if note != "":
		line.add_child(UiTheme.label(note, UiTheme.SMALL_SIZE, UiTheme.TEXT_DIM))
	var value := UiTheme.label(Gacha.percent_text(percent), UiTheme.FONT_SIZE - 2, UiTheme.GOLD if tone == "accent" else UiTheme.TEXT)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size = Vector2(PERCENT_WIDTH, 0)
	line.add_child(value)
	if tone == "accent":
		line.draw.connect(func() -> void:
			Plate.fade(line, Rect2(0, 0, line.size.x, line.size.y - 2), Color(Plate.NIGHT, 0.6))
			Plate.fade(line, Rect2(0, line.size.y - 2, line.size.x, 1.5), Color(Plate.GOLD, 0.55)))
	return line
