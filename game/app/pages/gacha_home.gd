## 시즌이 열려 있으면 첫 배너가 시즌 배너(이름 · 남은 날), 목록 제목 오른쪽에 시즌 이름 · 남은 날, 줄마다 이번 시즌 픽업, 맨 아래에 다음 시즌 예고.
## 배너 그림: art/gacha/season_<id>.jpg · pool_<묶음>.jpg · free.jpg (없으면 캐러셀이 도형으로 그린다).
## 뽑기 탭의 첫 화면: 위 = 배너 캐러셀(GachaCarousel: 시즌 + 이벤트 + 뽑기마다 한 장), 가운데 = 이벤트(매일 무료 뽑기: 남은 횟수 · 초기화까지 남은 시간 · [받기]),
## 아래 = 뽑기 목록(종류마다 한 줄: 대표 그림 · 이름 · 천장까지 · 값 또는 "무료"). 배너나 줄을 누르면 pool_picked(묶음) → GachaPage 가 그 무대를 연다.
## 테두리 규칙: 이벤트 = 정보라 양피지 판 + 실행 단추, 목록 줄 = 고르는 것이라 남색 칸.
class_name GachaHome
extends Control

signal pool_picked(pool: String)

const FREE_SLIDE := "free"
const SEASON_SLIDE := "season"
const BANNER_ART := "res://art/gacha/%s.jpg"
const HEAD_BACK := Color(0.04, 0.04, 0.12, 0.8)
const NEXT_HEIGHT := 40.0
const HEAD_HEIGHT := 44.0
const CAROUSEL_HEIGHT := 308.0
const FRAME_PAD := 12
const EVENT_HEIGHT := 124.0
const EVENT_BUTTON := Vector2(190, 84)
const ROW_HEIGHT := 108.0
const THUMB := 84.0
const ROW_ICON := 28.0
const ARROW := 44.0
const DOT := 20.0
const TITLE_FONTS: Array[int] = [28, 24, 21, 18]
const DAY_SEC := 86400
const FREE_ART := "res://art/ui/icons/gacha.png"
const FREE_COLOR := Color(1.0, 0.45, 0.5)
const FREE_TEXT := Color(0.45, 1.0, 0.55)

var carousel: GachaCarousel
var free_button: Button
var rows: Dictionary = {}
var _row_parts: Dictionary = {}
var _event_reset: Label
var _clock := 1.0
var _season_tail: Label
var _next: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(0, CAROUSEL_HEIGHT)
	var look := UiTheme.skin_or("tab_cell", UiTheme.box(Color(0.1, 0.1, 0.22), UiTheme.GOLD_DARK, 4, 0, 14))
	look.set_content_margin_all(FRAME_PAD)
	frame.add_theme_stylebox_override("panel", look)
	col.add_child(frame)
	carousel = GachaCarousel.new()
	carousel.picked.connect(_on_slide_picked)
	frame.add_child(carousel)
	col.add_child(_section("gacha.home.events", false))
	col.add_child(_build_event())
	col.add_child(_section("gacha.home.list", true))
	for id: String in Gacha.POOLS:
		col.add_child(_build_row(id))
	_next = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT_DIM)
	_next.custom_minimum_size = Vector2(0, NEXT_HEIGHT)
	_next.add_theme_stylebox_override("normal", UiTheme.box(HEAD_BACK, UiTheme.PANEL_EDGE, 2, 4, 14))
	_next.clip_text = true
	col.add_child(_next)
	refresh()


## 무료가 남은 첫 묶음 ("" = 오늘은 다 씀)
static func free_pool() -> String:
	for id: String in Gacha.POOLS:
		if Gacha.free_ready(id):
			return id
	return ""


static func free_left() -> int:
	return Gacha.POOLS.filter(func(id: String) -> bool: return Gacha.free_ready(id)).size()


## 자정(기기 시각)까지 남은 초
static func seconds_to_reset() -> int:
	var now := Time.get_time_dict_from_system()
	return DAY_SEC - (int(now["hour"]) * 3600 + int(now["minute"]) * 60 + int(now["second"]))


static func banner(banner_name: String) -> Texture2D:
	var path := BANNER_ART % banner_name
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## "종료까지 29일" / 마지막 날은 "오늘 종료"
static func season_left_text(season: Dictionary) -> String:
	var days := Gacha.days_until(str(season.get("end", "")))
	return T.t("gacha.season.left", [days]) if days > 0 else T.t("gacha.season.last")


static func clock_text(seconds: int) -> String:
	@warning_ignore("integer_division")
	return "%02d:%02d:%02d" % [seconds / 3600, seconds / 60 % 60, seconds % 60]


func refresh() -> void:
	if carousel == null:
		return
	var slides: Array[Dictionary] = []
	var season := Gacha.season()
	if not season.is_empty():
		var star := Gacha.pickup(Gacha.POOLS[0])
		slides.append({ "id": SEASON_SLIDE, "kicker": T.t("gacha.season"), "title": Gacha.season_name(season), "sub": Gacha.season_sub(season),
				"tail": season_left_text(season), "color": Gacha.season_color(season, UiTheme.GOLD), "art": banner("season_" + str(season["id"])),
				"texture": Gacha.item_texture(Gacha.POOLS[0], star) if star != "" else null, "free": false })
	if bool(GameDB.bal("gacha.free_daily", false)):
		slides.append({ "id": FREE_SLIDE, "kicker": T.t("gacha.home.events"), "title": T.t("gacha.event.free.title"), "sub": T.t("gacha.event.free.desc"),
				"color": FREE_COLOR, "art": banner("free"), "texture": load(FREE_ART) as Texture2D if ResourceLoader.exists(FREE_ART) else null, "free": free_left() > 0 })
	for id: String in Gacha.POOLS:
		var rates := Gacha.rates(id)
		slides.append({ "id": id, "kicker": T.t("gacha.pool." + id), "title": T.t("gacha.title." + id), "sub": T.t("gacha.sub." + id),
				"color": GachaStage.POOL_COLORS.get(id, Color.WHITE), "art": banner("pool_" + id),
				"texture": Gacha.item_texture(id, str(rates[0]["item"])) if not rates.is_empty() else null, "free": Gacha.free_ready(id) })
	carousel.set_slides(slides)
	_season_tail.text = "%s · %s" % [Gacha.season_name(season), season_left_text(season)] if not season.is_empty() else ""
	_season_tail.add_theme_color_override("font_color", Gacha.season_color(season, UiTheme.TEXT_DIM))
	var coming := Gacha.next_season()
	_next.visible = not coming.is_empty()
	if not coming.is_empty():
		_next.text = T.t("gacha.season.next", [Gacha.season_name(coming), Gacha.days_until(str(coming["start"]))])
	free_button.text = T.t("gacha.event.free.go", [free_left(), Gacha.POOLS.size()])
	free_button.disabled = free_left() == 0
	_tick_clock()
	for id: String in rows:
		var parts: Dictionary = _row_parts[id]
		var free := Gacha.free_ready(id)
		var ticket := not free and Gacha.ticket_ready(id, 1)
		(parts["dot"] as Panel).visible = free
		(parts["icon"] as Control).visible = not free and not ticket
		var cost: Label = parts["cost"]
		cost.text = T.t("gacha.pull.free") if free else T.t("gacha.pull.ticket", [Profile.tickets(id)]) if ticket else str(Gacha.cost(id, 1))
		cost.add_theme_color_override("font_color", FREE_TEXT if free or ticket else UiTheme.TEXT)
		var pity: Label = parts["pity"]
		pity.visible = Gacha.pity_limit(id) > 0
		pity.text = T.t("gacha.pity", [TowerPage.rarity_name(Gacha.top_rarity(id)), Gacha.pity_left(id)])
		var pick := Gacha.pickup(id)
		var up: Label = parts["up"]
		up.visible = pick != ""
		up.text = T.t("gacha.pickup.line", [Gacha.item_name(id, pick)]) if pick != "" else ""
		up.add_theme_color_override("font_color", Gacha.season_color(season, UiTheme.GOLD))
		var rates := Gacha.rates(id)
		(parts["thumb"] as TextureRect).texture = Gacha.item_texture(id, pick if pick != "" else str(rates[0]["item"])) if not rates.is_empty() else null


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	if _clock >= 1.0:
		_clock = 0.0
		_tick_clock()


func _tick_clock() -> void:
	_event_reset.text = T.t("gacha.event.reset", [clock_text(seconds_to_reset())])


func _on_slide_picked(id: String) -> void:
	if id == FREE_SLIDE:
		_go_free()
	else:
		pool_picked.emit(Gacha.POOLS[0] if id == SEASON_SLIDE else id)


func _go_free() -> void:
	var id := free_pool()
	pool_picked.emit(id if id != "" else Gacha.POOLS[0])


## 구역 제목 띠: 어두운 띠 위에 금빛 제목 (배경 그림 위에서도 읽힌다). with_season = 오른쪽에 시즌 이름 · 남은 날
func _section(key: String, with_season: bool) -> Control:
	var band := PanelContainer.new()
	band.custom_minimum_size = Vector2(0, HEAD_HEIGHT)
	var look := UiTheme.box(HEAD_BACK, UiTheme.GOLD_DARK, 2, 4, 12)
	look.content_margin_left = 16
	look.content_margin_right = 16
	band.add_theme_stylebox_override("panel", look)
	var line := HBoxContainer.new()
	band.add_child(line)
	var label := UiTheme.label(T.t(key), UiTheme.FONT_SIZE - 2, UiTheme.GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	if with_season:
		_season_tail = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT_DIM)
		_season_tail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(_season_tail)
	return band


func _build_event() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, EVENT_HEIGHT)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	panel.add_child(line)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 2)
	line.add_child(text)
	for row: Array in [["gacha.event.free.title", UiTheme.FONT_SIZE + 2, "text"], ["gacha.event.free.desc", UiTheme.SMALL_SIZE, "dim"]]:
		var label := UiTheme.panel_label(T.t(str(row[0])), int(row[1]), str(row[2]))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.clip_text = true
		text.add_child(label)
	_event_reset = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "accent")
	_event_reset.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.add_child(_event_reset)
	free_button = UiTheme.button("", EVENT_BUTTON.y)
	free_button.custom_minimum_size.x = EVENT_BUTTON.x
	free_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	free_button.focus_mode = Control.FOCUS_NONE
	UiTheme.primary(free_button)
	free_button.pressed.connect(_go_free)
	line.add_child(free_button)
	return panel


## 목록 한 줄: 대표 그림 · 제목 · 천장까지 · 값(또는 무료) · 화살촉. 무료가 남았으면 빨간 점
func _build_row(id: String) -> Button:
	var row := Button.new()
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.focus_mode = Control.FOCUS_NONE
	var flat := UiTheme.box(Color(0.12, 0.11, 0.14), UiTheme.PANEL_EDGE, 3, 0, 12)
	for state: String in ["normal", "hover"]:
		row.add_theme_stylebox_override(state, UiTheme.skin_or("tab_cell", flat))
	row.add_theme_stylebox_override("pressed", UiTheme.pressed_skin("tab_cell", flat))
	row.pressed.connect(func() -> void: pool_picked.emit(id))
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 22
	line.offset_right = -12
	line.add_theme_constant_override("separation", 14)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var thumb := TextureRect.new()
	var rates := Gacha.rates(id)
	thumb.texture = Gacha.item_texture(id, str(rates[0]["item"])) if not rates.is_empty() else null
	thumb.custom_minimum_size = Vector2(THUMB, THUMB)
	thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(thumb)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(text)
	var title := UiTheme.label(T.t("gacha.title." + id), TITLE_FONTS[0], UiTheme.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.clip_text = true
	text.add_child(title)
	var up := UiTheme.label("", UiTheme.SMALL_SIZE - 2, UiTheme.GOLD)
	up.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	up.clip_text = true
	text.add_child(up)
	var pity := UiTheme.label("", UiTheme.SMALL_SIZE - 4, UiTheme.TEXT_DIM)
	pity.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pity.clip_text = true
	text.add_child(pity)
	var icon := IconView.create(str(GachaPage.CURRENCY_ICONS.get(Gacha.currency(id), "coin")), ROW_ICON)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(icon)
	var cost := UiTheme.label("", UiTheme.FONT_SIZE, UiTheme.TEXT)
	line.add_child(cost)
	var arrow := ArrowMark.new()
	arrow.custom_minimum_size = Vector2(ARROW, ARROW)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(arrow)
	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.DANGER, UiTheme.INK, 3, 0, int(DOT)))
	dot.size = Vector2(DOT, DOT)
	dot.position = Vector2(8, 8)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot)
	rows[id] = row
	_row_parts[id] = { "dot": dot, "icon": icon, "cost": cost, "pity": pity, "title": title, "up": up, "thumb": thumb }
	return row
