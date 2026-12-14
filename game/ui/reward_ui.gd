## 보상 화면 공용 부품: 출석 · 일일 미션 · 이벤트가 같은 모양을 쓴다 (한 곳을 고치면 셋이 같이 바뀐다).
##   reward_line  — 코인 · 보석 · 뽑기권 그림 + 수 (+ 미션 점수)
##   mission_row  — 미션 한 줄: 그림 · 이름 · 진행 막대 · 보상 · 단추 [받기] / [이동] / [완료] / (곧 시작)
##   day_grid · style_day_cell — 날짜 칸 (출석): 남색 칸, 오늘은 금테 칸, 받은 칸은 어둡게 + 체크, 큰 보상은 두 칸 너비
##   text         — 받은 보상 한 줄 ("코인 2,000 · 보석 50 · 용사 뽑기권 1장")
## 칸 테두리 규칙: 정보 = 양피지 판(바깥 창), 칸 = 남색 칸(tab_cell), 강조 = 금테 칸(tab_cell_active).
class_name RewardUi
extends RefCounted

const ICON := 28.0
const ROW_HEIGHT := 104.0
const ROW_ICON := 56.0
const BAR_HEIGHT := 16.0
const BUTTON_SIZE := Vector2(116, 60)
const DAY_HEIGHT := 150.0
const DAY_ICON := 54.0
const DAY_CHECK := 46.0
const DAY_UNITS := 4
const GAP := 10
const GEM := Color(0.95, 0.5, 1.0)
const FILL := Color(0.35, 0.85, 0.45)
const POINTS := Color(1.0, 0.78, 0.3)
const TRACK := Color(0.05, 0.05, 0.12, 0.7)
const DONE_TINT := Color(0.6, 0.6, 0.66)
const BIG_TINT := Color(1.0, 0.86, 0.45)
## 금테 칸(받을 줄) 위의 그림 색 (금색 위 금색은 안 보인다)
const ON_GOLD := Color(0.32, 0.18, 0.04)
## 뽑기권 그림: 뽑기 종류 → 아이콘 (하단 탭 그림과 같다)
const TICKET_ICONS := { "character": "character", "weapon": "weapon", "part": "tower" }
## 미션이 세는 것 → 아이콘
const ACTION_ICONS := { "attendance": "attendance", "battle": "battle", "win": "trophy", "kills": "battle", "gold": "coin", "pull": "gacha", "enhance": "weapon" }


## 보상 묶음(표의 한 줄 또는 서버 응답)의 [그림 종류, 색, 수 글자] 들
static func parts(reward: Dictionary) -> Array[Array]:
	var out: Array[Array] = []
	if int(reward.get("coins", 0)) > 0:
		out.append(["coin", UiTheme.GOLD, ShopPage.grouped(int(reward["coins"]))])
	if int(reward.get("gems", 0)) > 0:
		out.append(["gem", GEM, ShopPage.grouped(int(reward["gems"]))])
	var tickets := _tickets(reward)
	for pool: Variant in tickets:
		out.append([str(TICKET_ICONS.get(str(pool), "gacha")), UiTheme.GOLD, "x%d" % int(tickets[pool])])
	for pair: Array in _items(reward):
		out.append([str(TICKET_ICONS.get(str(pair[0]), "gacha")), UiTheme.ACCENT, Gacha.item_name(str(pair[0]), str(pair[1]))])
	return out


static func reward_line(reward: Dictionary, points: int = 0, centered: bool = false) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER if centered else BoxContainer.ALIGNMENT_BEGIN
	line.add_theme_constant_override("separation", 4)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Array in parts(reward):
		var icon := IconView.create(str(part[0]), ICON, part[1])
		line.add_child(icon)
		var amount := UiTheme.label(str(part[2]), UiTheme.SMALL_SIZE - 2, Color.WHITE)
		amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(amount)
	if points > 0:
		var tag := UiTheme.label(T.t("daily.points_reward", [points]), UiTheme.SMALL_SIZE - 2, POINTS)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(tag)
	return line


## 받은 보상 한 줄
static func text(reward: Dictionary) -> String:
	var out: Array[String] = []
	if int(reward.get("coins", 0)) > 0:
		out.append(T.t("shop.coins", [ShopPage.grouped(int(reward["coins"]))]))
	if int(reward.get("gems", 0)) > 0:
		out.append(T.t("shop.gems", [ShopPage.grouped(int(reward["gems"]))]))
	var tickets := _tickets(reward)
	for pool: Variant in tickets:
		out.append(T.t("shop.tickets", [T.t("gacha.pool." + str(pool)), int(tickets[pool])]))
	for pair: Array in _items(reward):
		out.append(Gacha.item_name(str(pair[0]), str(pair[1])))
	return " · ".join(out)


## 미션 한 줄. state: ready(받기) · doing(이동) · claimed(완료) · later(곧 시작 — 단추 잠김).
## 단추는 row.get_meta("button") — 누르면 ready 는 on_claim, doing 은 on_go
static func mission_row(title: String, action: String, have: int, goal: int, reward: Dictionary, points: int, state: String,
		on_claim: Callable, on_go: Callable) -> PanelContainer:
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	var ready_row := state == "ready"
	var fallback := UiTheme.box(Color(0.12, 0.13, 0.3, 0.95), UiTheme.GOLD if ready_row else UiTheme.PANEL_EDGE, 3, 10, 14)
	row.add_theme_stylebox_override("panel", UiTheme.skin_or("tab_cell_active" if ready_row else "tab_cell", fallback))
	row.modulate = DONE_TINT if state == "claimed" else Color.WHITE
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)
	var icon := IconView.create(str(ACTION_ICONS.get(action, "daily")), ROW_ICON, ON_GOLD if ready_row else UiTheme.GOLD)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(icon)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 4)
	line.add_child(mid)
	var name_label := UiTheme.label(title, UiTheme.SMALL_SIZE + 2, Color.WHITE)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.clip_text = true
	mid.add_child(name_label)
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 8)
	mid.add_child(bar_row)
	var bar := Panel.new()
	bar.custom_minimum_size = Vector2(0, BAR_HEIGHT)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("panel", UiTheme.box(TRACK, Color(0, 0, 0, 0.5), 1, 0, int(BAR_HEIGHT * 0.5)))
	bar_row.add_child(bar)
	var shown := mini(have, goal)
	var fill := ColorRect.new()
	fill.color = FILL
	fill.anchor_bottom = 1.0
	fill.anchor_right = float(shown) / maxf(1.0, float(goal))
	fill.offset_left = 2
	fill.offset_top = 2
	fill.offset_bottom = -2
	bar.add_child(fill)
	var count := UiTheme.label("%s / %s" % [ShopPage.grouped(shown), ShopPage.grouped(goal)], UiTheme.SMALL_SIZE - 2, UiTheme.TEXT)
	count.custom_minimum_size.x = 120
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar_row.add_child(count)
	mid.add_child(reward_line(reward, points))
	var b := UiTheme.button("", BUTTON_SIZE.y)
	b.custom_minimum_size = BUTTON_SIZE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	match state:
		"ready":
			b.text = T.t("daily.claim")
			UiTheme.primary(b)
			b.pressed.connect(on_claim)
		"doing":
			b.text = T.t("daily.go")
			b.pressed.connect(on_go)
		"later":
			b.text = T.t("event.soon_button")
			b.disabled = true
		_:
			b.text = T.t("daily.done")
			b.disabled = true
	line.add_child(b)
	row.set_meta("button", b)
	return row


## 날짜 칸들: 4칸씩 줄, 큰 보상(big)은 두 칸 너비. 만든 칸은 cells 에 차례로
static func day_grid(rewards: Array, cells: Array[Control]) -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", GAP)
	var row: HBoxContainer = null
	var units := DAY_UNITS
	for i: int in rewards.size():
		var reward: Dictionary = rewards[i]
		var width := 2 if bool(reward.get("big", false)) else 1
		if row == null or units + width > DAY_UNITS:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", GAP)
			rows.add_child(row)
			units = 0
		units += width
		var cell := day_cell(i, reward)
		cell.size_flags_stretch_ratio = float(width)
		row.add_child(cell)
		cells.append(cell)
	return rows


## 날짜 칸 하나 = 틀(Control) 안에 판(PanelContainer, 틀을 채움) + 체크 도장(판 밖이라 판이 늘리지 않는다)
static func day_cell(index: int, reward: Dictionary) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, DAY_HEIGHT)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.set_meta("big", bool(reward.get("big", false)))
	holder.set_meta("index", index)
	var cell := PanelContainer.new()
	cell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(cell)
	holder.set_meta("panel", cell)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	cell.add_child(col)
	var tag := UiTheme.label(T.t("attendance.day", [index + 1]), UiTheme.SMALL_SIZE, UiTheme.TEXT)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(tag)
	holder.set_meta("tag", tag)
	var icon_px := DAY_ICON * (1.2 if bool(reward.get("big", false)) else 1.0)
	var items := HBoxContainer.new()
	items.alignment = BoxContainer.ALIGNMENT_CENTER
	items.add_theme_constant_override("separation", 14)
	col.add_child(items)
	for part: Array in parts(reward):
		var item := VBoxContainer.new()
		item.add_theme_constant_override("separation", 0)
		var icon := IconView.create(str(part[0]), icon_px, part[1])
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		item.add_child(icon)
		var amount := UiTheme.label(("" if str(part[2]).begins_with("x") else "x") + str(part[2]), UiTheme.SMALL_SIZE, Color.WHITE)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		amount.add_theme_constant_override("outline_size", 6)
		amount.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		item.add_child(amount)
		items.add_child(item)
	var check := IconView.create("check", DAY_CHECK, Color(0.35, 0.95, 0.45))
	check.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	check.offset_left = -DAY_CHECK * 0.5
	check.offset_right = DAY_CHECK * 0.5
	check.offset_top = -DAY_CHECK * 0.5 + 6.0
	check.offset_bottom = DAY_CHECK * 0.5 + 6.0
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check.visible = false
	holder.add_child(check)
	holder.set_meta("check", check)
	return holder


## 날짜 칸 상태: claimed(받음) · today(오늘 받을 칸) · next(내일) · later
static func style_day_cell(cell: Control, state: String) -> void:
	var panel: PanelContainer = cell.get_meta("panel")
	var index := int(cell.get_meta("index"))
	var big := bool(cell.get_meta("big"))
	var fallback := UiTheme.box(Color(0.12, 0.13, 0.3, 0.95), UiTheme.GOLD if state == "today" else UiTheme.PANEL_EDGE, 3, 6, 16)
	panel.add_theme_stylebox_override("panel", UiTheme.skin_or("tab_cell_active" if state == "today" else "tab_cell", fallback, BIG_TINT if big and state != "claimed" else Color.WHITE))
	panel.modulate = DONE_TINT if state == "claimed" else Color.WHITE
	(cell.get_meta("check") as Control).visible = state == "claimed"
	var tag: Label = cell.get_meta("tag")
	tag.text = T.t("attendance.today") if state == "today" else T.t("attendance.tomorrow") if state == "next" else T.t("attendance.day", [index + 1])
	tag.add_theme_color_override("font_color", UiTheme.GOLD if state == "today" else UiTheme.TEXT)


## 날짜 칸 상태를 받은 수 · 오늘 받을 수 있나로: 앞은 받음, 다음 칸은 오늘(또는 내일), 그 뒤는 later
static func day_state(index: int, claimed_count: int, can_claim_today: bool, more_left: bool) -> String:
	if index < claimed_count:
		return "claimed"
	if index == claimed_count and more_left:
		return "today" if can_claim_today else "next"
	return "later"


## 날짜 칸들이 숨 쉬듯 (오늘 칸) · 막 받은 칸이 튀게: 시트의 _process 가 부른다
static func animate_cells(cells: Array[Control], states: Array[String], t: float, pop_at: int, pop: float) -> void:
	for i: int in cells.size():
		var cell := cells[i]
		cell.pivot_offset = cell.size * 0.5
		var s := 1.0
		if states[i] == "today":
			s += sin(t * TAU) * 0.03 + 0.03
		if i == pop_at:
			s += 0.3 * pop
		cell.scale = Vector2(s, s)


## 함께 주는 물건 [[pool, id], …]: 표의 "pool:id;…" 글 또는 서버 응답의 ["pool:id", …]
static func _items(reward: Dictionary) -> Array:
	var raw: Variant = reward.get("items", "")
	if raw is Array:
		var out := []
		for entry: Variant in raw:
			var bits := str(entry).split(":")
			if bits.size() == 2:
				out.append([bits[0], bits[1]])
		return out
	return GameDB.shop_items({ "items": str(raw) })


static func _tickets(reward: Dictionary) -> Dictionary:
	if reward.get("tickets") is Dictionary:
		return reward["tickets"]
	return GameDB.shop_tickets(reward)
